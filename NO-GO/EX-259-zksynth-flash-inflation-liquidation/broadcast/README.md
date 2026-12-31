# EX-259 ZKSynth Arbitrum flash-inflation liquidation — guarded broadcast package

**Verdict: NO-GO · Category `no_go` · Confidence HIGH.**
Pin: Arbitrum One chain id **42161**, block **537924627** (2026-12-30T02:48:29Z; state unchanged across audit block 537930991).
**Do not broadcast for profit:** the bug is live and fork-proven, but the maximum accessible residual collateral is only **$1.9867 gross / ~$1.78 net after gas** — below the $5 execution floor. The larger **$1,682.10** lUSDC collateral in PoolC is blocked by a stale Lodestar/Chainlink oracle (`Price not fresh`). This package is complete/guarded for reproducibility and in case an external oracle/admin fix later unlocks lUSDC. See `../REPORT.md` and `../evidence/`.

## Addresses (Arbitrum One 42161)

| Role | Address | Live codehash (pin) |
|---|---|---|
| Pool C proxy / impl | `0x8d6E834277E4f513BacF83B0A87524c913eF8691` / `0x21992fd2eaaf432f724d6c08eb1c2833fa3c9654` | proxy `0x932cddc5...782c75` (680 B); impl `0x0079867f...d76ce6` (21966 B) |
| Pool F proxy / impl | `0x0546458d110Dff9D394C0F4621423Bc8f009A779` / same impl | proxy `0x932cddc5...782c75` |
| SyntheX proxy | `0x7f7dcda6981e0993852d3cf8641d9f68dfc81659` | `0x932cddc5...782c75` |
| cUSD ERC20X (flash lender) | `0x1F865DEAa119f67d480c1019DA71eD06Fab18cE4` | impl `0x51455aa82577d20eac0b923bc431abfa64f3239c` |
| fUSD ERC20X (flash lender) | `0x8A9e7607635144e89Ca9424ff5B73390843217ab` | impl `0x51455aa82577d20eac0b923bc431abfa64f3239c` |
| PriceOracle C / F | `0x42E67C879DE46086A175eC5C2760DaF78F75045D` / `0x584838dda7A0F6fa6aF680dfc4F58589C0A65E57` | `0xffda4cde...cf8299` / `0xffda4cde...cf8299` |
| lUSDC (Lodestar USD Coin) | `0x7b571111daff9428f7563582242ed29e5949970e` | `0xd5fc835b...f69ee8` |
| lUSDC SytheX price source | `0xD89b12C4C0CD978cD225F21A40bf3Da09b9EbC7d` | `0x3c12d3bb...ca9f427` |
| Lodestar PriceOracleProxyETH | `0xb7723C5259b287E94Fb42bDBdF2c190cdEaF1072` | `0x0dd4a879...698e5a` |

Explorer: https://arbiscan.io/address/0x8d6E834277E4f513BacF83B0A87524c913eF8691 ·
https://arbiscan.io/address/0x0546458d110Dff9D394C0F4621423Bc8f009A779 ·
https://arbiscan.io/address/0xc98F11DAAAC76D3ef368fDF54fbbA34FfD951976

## Files

- `BroadcastZKSynth.s.sol` — `ZKSynthAttacker` (wrap 0.004 WETH; deposit 0.002 WETH in each pool; zero-fee cUSD/fUSD ERC20X flashLoan; liquidates PoolC victims `0x1034` WETH/ARB/USDC and `0x5401` WBTC, and PoolF `0x92ff` WETH and `0x90f8` USDC (0xc98f is blocked because it has a zero-balance lUSDC accountCollaterals entry whose oracle reverts); mints shortfall+0.1% buffer during inflated `totalDebtUSD`; withdraws all collateral leaving 1e7 wei WETH dust per pool; sweeps WETH/ARB/WBTC/USDC to owner) + `ZKSynthScript` (`vm.startBroadcast(pk)` from env, dry-run default).
- `run.sh` / `submit.sh` — guarded launcher; default dry-run; broadcast requires `CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO`; `PRIVATE_RPC_URL` optional else `ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND_NO_PRIVATE_RELAY`.
- `foundry.toml`, `unsigned_txs.json` — build config + tx template. No vendored libs.

## Env vars (names only; never commit or print values)

| Env | Purpose |
|---|---|
| `RPC_URL` | Arbitrum One RPC (chain id 42161) for read/simulation |
| `PRIVATE_KEY` | 0x key of owner EOA (env only; read by Forge `vm.envUint`, never printed) |
| `SEED_WEI` | Optional seed, default `4000000000000000` (0.004 ETH = 0.002 WETH per pool; recovered in same tx) |
| `PRIVATE_RPC_URL` | Optional Arbitrum private/own RPC for broadcast |
| `ALLOW_PUBLIC_RPC` | Must be `YES_I_UNDERSTAND_NO_PRIVATE_RELAY` if no `PRIVATE_RPC_URL` |
| `CONFIRM_BROADCAST` | Must be `YES_ZKSYNTH_NOGO` for live broadcast |

## Exact commands

```bash
cd execution-campaign/reports/EX-259-zksynth-flash-inflation-liquidation/broadcast
set -a; . ../../../../.env; set +a
# Set in your shell (env only; never put key in a file or command arg):
export RPC_URL="<Arbitrum One RPC chain id 42161>"
# Ensure PRIVATE_KEY is set in env; EOA needs >= ~0.0042 ETH on Arbitrum (seed + gas).

# 1) Dry-run / simulation (default; no transaction sent):
./run.sh --dry-run

# 2) Broadcast (only for auditability/if oracle is later fixed; verdict remains NO-GO now):
export CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO
export ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND_NO_PRIVATE_RELAY   # or export PRIVATE_RPC_URL="<own/private Arbitrum RPC>"
./run.sh --broadcast
```

Direct Forge equivalent:
```bash
forge script BroadcastZKSynth.s.sol:ZKSynthScript --rpc-url "$RPC_URL" -vvvv
forge script BroadcastZKSynth.s.sol:ZKSynthScript --rpc-url "${PRIVATE_RPC_URL:-$RPC_URL}" --broadcast -vvvv
```

## Preflight checks / abort conditions

1. `cast chain-id --rpc-url "$RPC_URL"` == **42161**; broadcast RPC also 42161.
2. `cUSD.flashLoanFee()==0` and `fUSD.flashLoanFee()==0`; else abort (fee changed). `maxFlashLoan` is `type(uint256).max - totalSupply` (effectively unbounded mint); `flashFee(asset,1e30)==0`.
3. Pool C/F `paused()==false`; code hashes match table; victim collateral balances still present; script liquidations will revert if membership/price state changed.
4. Owner EOA has >= 0.004 ETH for `execute{value:0.004 ether}` plus Arbitrum gas (~0.00013 ETH); script sweep returns seed+residuals.
5. Do not broadcast expecting profit: expected net is **~$1.78 < $5** because only $1.9867 accessible collateral exists; lUSDC $1,682.10 remains blocked by `Price not fresh`.
6. No canonical Flashbots Protect on Arbitrum One; direct sequencer RPC or bloXroute/Merkle private relay (paid) can be used; atomic tx; low value means copycat/front-run risk is small (attacker only needs seed within tx, but copying would also only yield $2).

## Expected output (fork at pin 537924627)

- Attacker deployment event/`Result(wethBal,arbBal,wbtcBal,usdcBal)` after sweep to owner:
  - WETH owner delta = **5,220,254,889,400,487 wei = 0.005220254889400487 WETH** total (includes returned 0.004 seed; net profit 1,220,254,889,400,487 wei = 0.001220254889400487 WETH after 2e7 wei dust left in pools)
  - ARB **0.01**
  - WBTC **2 sats**
  - USDC **0.101** (0.001 + 0.022208 from added PoolC 0xc98f + 0.1 PoolF)
  - Gross ≈ **$1.9867**; gas ~$0.20; net ≈ **$1.78** (NO-GO).
- Fork tests: `../evidence/ZKSynthForkTest.t.sol` and `../evidence/BroadcastContractForkTest.t.sol` against archive fork at block 537924627, 5/5 PASS (gas 5,648,981 broadcast contract); log `../evidence/ex259_fork_test.log`; raw state `../evidence/arb_final_pin_raw.json`, `../evidence/arb_account_audit.json`, `../evidence/arb_prices.json`, `../evidence/oracle_lusdc_evidence.json`, economics `../evidence/economics_calculations.json`.

## Cross-chain funding / repatriation

- Target chain is Arbitrum One; seed 0.004 ETH can be held on Arbitrum or bridged from Ethereum mainnet via canonical Arbitrum bridge `0x8315177aB297bA92A06054cE80a67Ed4DbD7Ed3a` (deposit ~10-15 min) or Relay/LiFi instant (~$0.05-$0.3). Any bridge fee makes the already-negative economics worse.
- Repatriation: WETH -> native ETH via `withdraw(uint256)` on Arbitrum (free); ARB/WBTC dust swaps cost more gas than asset value; USDC already liquid on Arbitrum. Arbitrum -> Ethereum mainnet exit via canonical rollup ~7 days or Relay/Withdraw ~$0.1-$1; profit ~$1.78 remains below $5 even before repatriation.
- No token acquisition is required: ERC20X flashLoan mints cUSD/fUSD itself (zero fee) and the seed WETH is recovered in the same transaction.

## Private mempool / rollback

- Arbitrum One has no canonical Flashbots Protect/MEV Blocker; use direct sequencer RPC `https://arb1.arbitrum.io/rpc` or a private relay (bloXroute/Merkle) if available. Explore tx is atomic; worst-case failure loses only gas (~$0.2) with seed recovered on success; on revert seed remains in EOA (only gas spent).
- If `execute()` reverts, no flashloan or pool state changes; re-run dry-run. If broadcast succeeds, WETH/ARB/WBTC/USDC arrive in owner EOA; unwrap WETH via `cast send 0x82aF... "withdraw(uint256)" <amount>` (use key from env only). The only way to flip NO-GO to GO is an external fix of the PoolC lUSDC price source (`0x42E6...` source `0xD89b...`/Lodestar oracle `0xb772...`) or new fresh-priced borrowers; monitor those before re-running.
