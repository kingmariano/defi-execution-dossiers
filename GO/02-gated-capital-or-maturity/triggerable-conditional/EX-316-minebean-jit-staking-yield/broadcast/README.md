# EX-316 broadcast package — MineBean Staking/Treasury JIT + TWAP-manipulated buyback capture (Base 8453)

**Verdict in repository:** GO — `triggerable_conditional` (permissionless, all-in capital ≈ $492.31 at pin, expected net ≈ $26.05 at 0.32 ETH size; see `../REPORT.md`).

## What it does

Base `Treasury.executeBuyback()` is permissionless and spends the entire `vaultedETH` (≥ 0.1 ETH) buying BEAN on the Uniswap v4 BEAN/ETH pool (`poolFee=10000`, 1%), burns 90% and sends 10% to `Staking.distributeYield()`, which instantly raises `accYieldPerShare` using current `totalStaked` with **no lock/cooldown** (`Staking.deposit`/`withdraw` same-tx JIT captures pro-rata staker yield). `Bean`'s pre-buyback price check uses a simple average of the last 5 tick snapshots updated on AMM transfers at `MIN_SNAPSHOT_INTERVAL = 6` blocks; a 0.32 ETH BEAN purchase moves spot tick >100 ticks below the average, blocking `canExecuteBuyback` for everyone (including the live MEV bot 0x4046) until snapshots are refreshed. Three tiny 1e12-wei BEAN buys spaced >=6 blocks update 3 more snapshots (4 new / 1 old -> still blocked); the final atomic tx does the 5th tiny buy (all 5 snapshots new) + JIT stake + `executeBuyback()` + `claimYield()` + `withdraw()` + sells the BEAN position, netting the buyback price impact plus the JIT staker yield.

At pinned Base block `77031193` (2026-12-30T02:10:14Z), fork proof with 0.32 ETH:
- bought `4,293.156... BEAN` (first buy) plus tiny refresh BEAN; buyback at 0.1 ETH yielded `1,133.318698656508990637 BEAN` total, `113.331869865650899064 BEAN` to stakers; attacker `profitBean = 11.555733407140797709 BEAN`; final BEAN sale returned `0.337175230542902655 ETH`
- net strategy profit = **+0.017171230542902655 ETH** (≈ **$26.41 gross**, ≈ **$26.05 net** after Across/L1/Base costs)
- vaultedETH at pin = `0.085071999961311007 ETH` (< 0.1 threshold); `canExecuteBuyback()` = `false` `"Below threshold"`. Last 4 buybacks occurred at 1.43-day average intervals; current accrual projects the next threshold in ≈5.1 h (≈2026-12-30T07:00Z). The trigger can also be manufactured permissionlessly via GridMining `deploy()` (see REPORT §7), but that costs more than waiting.

## Files

- `script/Ex316Attack.s.sol` — standalone (no external libs): `Ex316Executor` (v4 swap + JIT + rescue) and `Ex316Attack` phased runner. Dry-run `PHASE=full` forks at `FORK_BLOCK` (default 77031193), simulates threshold top-up with a local-only `prank GridMining`, runs the full sequence and asserts `netEth >= MIN_NET_WEI` (default 0.005 ETH). Live phases: `deploy`, `buy`, `refresh`, `attack`; reads `PRIVATE_KEY`, `RPC_URL`, `BUY_ETH_WEI`, `EXECUTOR`, `REFRESH_WEI`, `MIN_NET_WEI`, `CONFIRM_BROADCAST` from env. Uses `vm.startBroadcast(uint256)` only when `CONFIRM_BROADCAST=YES`.
- `foundry.toml` — solc 0.8.24, via_ir, no external dependencies.
- `run.sh` — default `--dry-run` (no key required); `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` — guarded broadcast wrapper; requires `PHASE=deploy|buy|refresh|attack`.
- `unsigned_txs.json` — unsigned templates for deploy/buy/refresh/attack.

## Exact commands

```bash
cd execution-campaign/reports/EX-316-minebean-jit-staking-yield/broadcast
export RPC_URL="<your Base mainnet RPC URL (chainId 8453)>"
# 1) Full local fork proof at pin (no broadcast, no key needed):
./run.sh --dry-run
# expected last events include netEth: 17171230542902655 (0.017171230542902655 ETH)

# 2) Live staged run (only after dry-run passes and after reading REPORT §7):
export PRIVATE_KEY="<your EOA private key from a secret manager>"   # NEVER commit/share
export CONFIRM_BROADCAST=YES
PHASE=deploy ./submit.sh
# wait for receipt; record deployed Ex316Executor address as EXECUTOR and verify owner() == your EOA
export EXECUTOR="0x<deployed Ex316Executor>"
unset CONFIRM_BROADCAST

# Before buy, ensure >=6 blocks elapsed since the last Bean tick snapshot (read getTickHistory block numbers).
PHASE=buy BUY_ETH_WEI=320000000000000000 ./run.sh --dry-run   # optional fork check only if state matches
PHASE=buy CONFIRM_BROADCAST=YES ./submit.sh

# Repeat refresh 3 times; each tx must be mined at least 6 blocks after the prior Bean snapshot update.
# The executor enforces this and reverts "wait for >=6 blocks..." if too early; retry later.
for i in 1 2 3; do
  # poll: cast call $BEAN "getTickHistory()((int24,uint32)[5])" --rpc-url "$RPC_URL" and wait currentBlock >= max(snapshotBlock)+6
  PHASE=refresh CONFIRM_BROADCAST=YES REFRESH_WEI=1000000000000 ./submit.sh
done

# Monitor Treasury.vaultedETH() and canExecuteBuyback() (still false due TWAP deviation until final tx).
# When vaultedETH() >= buybackThreshold() (0.1 ETH), run the atomic final tx. If still below threshold the
# final tx reverts atomically (only gas lost) and can be retried; snapshots are not corrupted by a revert.
PHASE=attack CONFIRM_BROADCAST=YES REFRESH_WEI=1000000000000 ./submit.sh
```

Dry-run uses a local fork and temporary sender `0x...bEEF`; it never broadcasts and does not require `PRIVATE_KEY`. In live mode the script never impersonates anyone; it reads the sender from `PRIVATE_KEY`.

## Expected dry-run / live output

- Dry-run at pin 77031193, 0.32 ETH: `beanBought ≈ 4.293e21`; after 3 refreshes `canExecute_after_3_refreshes = 0` (Price deviation too high); `simulated_vault_topup_wei = 149280000038688993` (threshold − vaulted = 0.014928000038689 ETH); final `profitBean = 11555733407140797709`, `yieldDistributed = 113331869865650899064`, `ethOut = 337175230542902655`, `netEth = 17171230542902655` (0.017171230542902655 ETH).
- Live `buy`: `beanBought` ≈ 4,293 BEAN at current pool state; the purchase should push `canExecuteBuyback()` false (`Price deviation too high`) if vaultedETH were above threshold, blocking competitors.
- Live `refresh` x3: each emits `Refreshed(1000000000000, ~1.9e13 BEAN, block)`; if it reverts with `wait for >=6 blocks...`, wait for the on-chain gap and resubmit (no state changed).
- Live `attack`: succeeds only when `Treasury.vaultedETH() >= 0.1 ETH` and the 5th snapshot makes `canExecuteBuyback() == true`; emits `Attacked(profitBean, yieldDistributed, ethOut)` and forwards all ETH to owner. Profit should be near the dry-run range depending on pool state/price.

## Preflight / abort conditions

- Chain id must be 8453. Code hashes at the pinned state are enforced in the script: Bean `0xf7d8e382...c0d5` (8,617 bytes), Staking `0xde26afe4...5c68` (7,934), Treasury `0x9d1ca581...0c8a` (6,600), GridMining `0x90775b15...d6847` (15,256), v4 PoolManager `0x83b2af6e...f43eb6` (24,009). Any change aborts before broadcast.
- Buy size guard: `BUY_ETH_WEI` must be `>0` and `<=0.33 ETH` in the script; package default 0.32 ETH to keep all-in ≤ $500 (do not exceed 0.324 ETH; check current ETH/USD and bridge fees first).
- Snapshot gate: each buy/refresh/attack requires `block.number >= max(getTickHistory blockNumber) + 6`; otherwise the tx reverts `wait for >=6 blocks...`.
- Threshold gate: `attack()` requires `Treasury.canExecuteBuyback()` true after its tiny 5th refresh swap; if vaultedETH < 0.1 ETH or price deviation too high, it reverts atomically with the reason. Do not retry more often than the snapshot/VM state changes; check `vaultedETH` and `getTickHistory`.
- If `profitBean` would be zero (e.g., another actor already executed the buyback, `totalStaked` changed hugely, or pool state moved), the executor requires `bal > principal` and reverts atomically.
- Gas: Base gas at pin baseFee 0.005 gwei; ~2.4M gas total is < $0.03 plus L1 data fee; if Base base fee spikes >1 gwei or L1 gas spikes, reassess (still likely < gross $26 but check).
- Never leave BEAN in the executor if abandoning: run `rescue()` from owner (not scripted in run.sh; use `cast send` from your own key) or sell manually.

## Explorer / addresses (Base)

- Bean: `https://basescan.org/address/0x5c72992b83E74c4D5200A8E8920fB946214a5A5D`
- Staking: `https://basescan.org/address/0xfe177128Df8d336cAf99F787b72183D1E68Ff9c2`
- Treasury: `https://basescan.org/address/0x38F6E74148D6904286131e190d879A699fE3Aeb3`
- GridMining: `https://basescan.org/address/0x9632495bDb93FD6B0740Ab69cc6c71C9c01da4f0`
- Uniswap v4 PoolManager: `https://basescan.org/address/0x498581fF718922c3f8e6A244956aF099B2652b2b` (PoolId `0xd7e5522c9cc3682c960afada6adde0f8116580f2ad2cef08c197faf625e53842`)
- Morpho Blue (flashloan proof only): `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`
- Live competitor bot that executed the last 3 buybacks: `0x404643B19d799dD45883Cb694E76319813630Beb`

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; live quote for 0.3200296 ETH sent = 0.319999979820959340 WETH delivered Base (~2s), fee 0.000029620179040660 ETH (~$0.0456); unwrap WETH→ETH on Base (WETH `0x4200000000000000000000000000000000000006`). Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH` (~1-5 min) or CEX. Base gas token is ETH; same bridge transfer covers gas.
- **Base → ETH:** Across Base SpokePool → Ethereum SpokePool for 0.337172305429026550 ETH: output 0.337001884824265303 WETH (~6s), fee 0.000170420604761247 ETH (~$0.262); unwrap WETH to ETH on L1 (~$0.005 gas). Fallback: Base L2StandardBridge `0x4200000000000000000000000000000000000010` (7-day challenge) or CEX. Net after all funding/exit costs ≈ **$26.05** at 0.32 ETH (costs ≈ $0.365 including L1 deposit gas ≈ $0.020, Base attack gas/L1 data ≈ $0.032, L1 unwrap ≈ $0.005).

## Private mempool / ordering

- Base is an OP Stack L2 with a single sequencer; there is **no public mempool** and no verified Flashbots Protect / MEV Blocker private relay for Base. Submit directly to the Base RPC/sequencer (`RPC_URL`).
- The buy and refresh transactions are observable on-chain, but they deliberately keep TWAP deviation >100 ticks so `canExecuteBuyback()` is false for everyone else until the final atomic tx. A copycat can see the BEAN purchase and position but cannot call `executeBuyback()` until TWAP is refreshed; they could mirror the snapshot refresh or front-run the final tx only if they also hold BEAN and understand the setup. Mitigation: do not announce intent, run the 3 refresh txs quickly (Base ~0.2s blocks; 6-block gaps ≈ 1.2s) and submit the final `attack` immediately once `vaultedETH >= 0.1 ETH`; use a low-latency/direct Base RPC; keep the final attack atomic (5th snapshot + JIT + buyback + sell). If a competitor triggers the buyback anyway after their own snapshot refresh, your held BEAN still appreciates and you can sell it via a manual v4 sell (or let `rescue()` recover BEAN; do not call `attack()` after `totalBuybacks`/vault reset because it will revert atomically).
- Existing actor 0x4046 (owner `0x609B...`) executes buybacks using a Morpho WETH flashloan of 0.0124 ETH + small v4 sandwich (~$2.11 profit); it cannot call `executeBuyback()` while spot vs TWAP is >100 ticks deviated. Watch its tx; if it triggers after a refresh before your final tx, sell the BEAN position (buyback price impact is still favorable to your BEAN).

## Rollback / exit plan

- `buy` succeeds, later steps fail/abandoned: you hold BEAN in the executor (owner can call `rescue()` to withdraw BEAN+ETH, or sell via a manual v4 swap). Selling immediately without a buyback loses ~2% fee + price impact (measured 0.31 ETH roundtrip loss 0.006378 ETH ≈ $9.81; 0.32 ETH similar ~$10.1). Wait for a buyback or sell when convenient; worst-case is BEAN price decline plus the ~2% swap fee.
- `refresh` reverts: no state change; wait >=6 blocks since last Bean snapshot update and retry.
- `attack` reverts: atomic; your BEAN stays in executor, snapshots unchanged (the tiny refresh reverted too). Retry once `vaultedETH >= 0.1 ETH` and snapshot spacing satisfied.
- If vault threshold is crossed and `attack` lands but the final sale slippage is bad: the v4 swap has no oracle min-out; you can set `MIN_NET_WEI` guard only for dry-run; live script does not enforce min profit (it does enforce `bal > principal`). Worst-case live loss: gas (~$0.03) + bridge roundtrip (~$0.31) + BEAN price decline (~$X) + AMM fees (~$10 on 0.32 ETH roundtrip). Do not run if you cannot tolerate holding BEAN for several hours before the threshold.
