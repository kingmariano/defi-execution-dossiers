# EX-126 GambleFi — guarded broadcast package (Cronos, chain id 25)

**Verdict: NO-GO (`no_go`).** The bug is live and permissionless, and an optimized fork path extracts gross **$6.68** (pre-bridge net **$5.33**), but after mandatory ETH-treasury funding and repatriation costs the all-in net is **≈$4.00**, below the $5 GO threshold. This package is complete so the path is auditable/reproducible and can be used by an executor who already holds DAI/CRO on Cronos (flip condition).

Pinned live state at Cronos block **113834900** (timestamp `1798142686`, 2026-12-24T20:04:46Z). `Distributor.nextEpochTime` is still `1673575200` (2023-01-12), `epochLength=28800`, recipient Staking rate `2250/1e6` (0.225%/call); 4,325 stale epochs remain. All core code hashes match the dossier pin 113640465 and state values are identical.

## Addresses (live at block 113834900)

| Role | Address | Explorer |
|---|---|---|
| BETIFY | `0xD465b6B4937D768075414D413e981Af0b49349Cc` | https://explorer.cronos.com/address/0xD465b6B4937D768075414D413e981Af0b49349Cc |
| Betslip / sBETIFY | `0x661AeCc6B62497cEad3d06eB4218743d55C5FA10` | https://explorer.cronos.com/address/0x661AeCc6B62497cEad3d06eB4218743d55C5FA10 |
| Staking | `0x335CAC92af7015BE7802170B62Ebc4C74900484d` | https://explorer.cronos.com/address/0x335CAC92af7015BE7802170B62Ebc4C74900484d |
| Distributor | `0x472B99F725A5000FF7d3CF22bc4F11c9Ec099E41` | https://explorer.cronos.com/address/0x472B99F725A5000FF7d3CF22bc4F11c9Ec099E41 |
| Treasury | `0x596a6DFf0CF36fABf75EDeB6aA2992C950Ff14bA` | https://explorer.cronos.com/address/0x596a6DFf0CF36fABf75EDeB6aA2992C950Ff14bA |
| DAI | `0xF2001B145b43032AAF5Ee2884e456CCd805F677D` | https://explorer.cronos.com/address/0xF2001B145b43032AAF5Ee2884e456CCd805F677D |
| MMF | `0x97749c9B61F878a880DfE312d2594AE07AEd7656` | https://explorer.cronos.com/address/0x97749c9B61F878a880DfE312d2594AE07AEd7656 |
| WCRO | `0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` | https://explorer.cronos.com/address/0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23 |
| BETIFY/DAI pair | `0x76F0ADfff61Fd9a542a36a98b96909Ec7D3a8C53` | https://explorer.cronos.com/address/0x76F0ADfff61Fd9a542a36a98b96909Ec7D3a8C53 |
| BETIFY/MMF pair | `0xe2c5275d86D2fB860F19a2CbBED9967d39AA73e8` | https://explorer.cronos.com/address/0xe2c5275d86D2fB860F19a2CbBED9967d39AA73e8 |
| VVS Router | `0x145677FC4d9b8F19B5D56d1820c48e0443049a30` | https://explorer.cronos.com/address/0x145677FC4d9b8F19B5D56d1820c48e0443049a30 |
| StakingWarmup | `0x93c03E7A688328B02668A6a70aAd647B89C6Ce81` | https://explorer.cronos.com/address/0x93c03E7A688328B02668A6a70aAd647B89C6Ce81 |

Code hashes: BETIFY `0x4678795d…ddf5`, Betslip `0xde9c4890…15f7`, Staking `0x73c45352…e9d7`, Distributor `0xbcf327ca…1a9ddf5` (see `evidence/cronos_code_hashes.json` for full hashes), Treasury `0x03ca57c9…0d1b0e`, both VVS pairs `0xfd700653…c8045`.

## Files

- `src/GambleFiAttackHelper.sol` — owner-only staged helper:
  - `stage1(buyDai, slippageBps)`: pulls DAI, buys BETIFY (slippage guard), stakes, calls 3 public rebases, claims sBETIFY.
  - `stage2(count)`: loops `Distributor.distribute()` (`count <= 700` to stay under 60M block gas limit; call twice for 1400).
  - `stage3(mmfFracBps, slippageBps)`: 2 rebases, unstake all sBETIFY, swaps 60% BETIFY→DAI and 40% BETIFY→MMF→WCRO with slippage guards, requires DAI returned > DAI spent, forwards DAI+WCRO to owner.
- `script/Attack.s.sol` — Foundry script: chain 25, codehash/flag/reward-manager/stale-epoch/liquidity checks; reads `PRIVATE_KEY`, optional `BUY_DAI_WEI` (default 20e18), `LOOP_COUNT` (default 1400), `MMF_FRAC_BPS` (default 4000), `SLIPPAGE_BPS` (default 100), `SIM_FUND` (dry-run only). Deploys helper, approves DAI, runs stage1 → stage2 (700+700) → stage3.
- `run.sh` — guarded launcher; **dry-run default** at pinned fork block 113834900 with locally funded simulator sender; live requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_RPC_URL`, and sender DAI balance ≥ `BUY_DAI_WEI`.
- `submit.sh` — alias wrapper to `run.sh`.
- `unsigned_txs.json` — helper deploy bytecode and calldata for stage1/stage2/stage3 (no signatures/keys).
- `lib/forge-std/` — vendored, unlisted build dependency (not authored here).

## Environment variables (names only; never store values in files)

- `RPC_URL` — Cronos RPC for preflight/dry-run (chain id must be **25**).
- `PRIVATE_KEY` — executor key (local only; never commit/echo; dry-run uses it only to derive a local simulator sender and funds it with `SIM_FUND=true`).
- `PRIVATE_RPC_URL` — broadcast only: own Cronos node/private endpoint (chain id 25). No public private relay exists for Cronos (UNVERIFIED); never submit stage1/stage3 to a shared public RPC/mempool.
- `CONFIRM_BROADCAST` — must equal `YES` for live broadcast.
- `BUY_DAI_WEI` — default `20000000000000000000` (20 DAI). On live run the sender needs this DAI plus ≥ ~45 CRO for gas (~41.3 CRO at 378.75 gwei for 109.1M gas, plus buffer).
- `LOOP_COUNT` — default `1400` (must be ≤4325 remaining stale epochs; script splits into ≤700 calls/tx automatically; script caps at 1400 for the optimized package).
- `MMF_FRAC_BPS` — default `4000` (40% to MMF/WCRO leg; 60% to DAI).
- `SLIPPAGE_BPS` — default `100` (1% max slippage per swap).

## Exact commands

```sh
cd execution-campaign/reports/EX-126-gamblefi-distributor-epoch-amplification/broadcast

# Export env in your shell (do not write secrets to files/commands):
# export RPC_URL=...              # Cronos RPC, chain id 25
# export PRIVATE_KEY=...          # executor key

# 1) DRY-RUN (default): full fork simulation at pinned block 113834900, no broadcast.
./run.sh

# 2) LIVE BROADCAST (only if you accept the NO-GO economics or already hold DAI/CRO on Cronos):
CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<your-cronos-private-endpoint> ./run.sh --broadcast
```

## Expected output

- Preflight: `Preflight: chain=25 nextEpochTime=1673575200 now=... staleEpochs=... LOOP_COUNT=1400 BUY_DAI_WEI=20000000000000000000 MMF_FRAC_BPS=4000 SLIPPAGE_BPS=100`.
- Dry-run produces 6 transactions: deploy helper, DAI approve, stage1, stage2(700), stage2(700), stage3(4000,100); helper fork test (`evidence/helper_fork_test.log`) logs `profit_dai = 4194653749311519821` and `final_wcro = 76005952214327127353`.
- Economics at pinned state: gross **$6.677** (DAI profit 4.19465 + 76.00595 WCRO at live prices), gas **$1.349** (109,092,843 gas × 378.75 gwei), pre-bridge net **$5.328**. ETH treasury all-in: fund `0.015 ETH ($23.057)` → 692.101 WCRO via Relay, keep 41.32 WCRO as CRO gas, swap WCRO→USDC→DAI (≈20.94 DAI for a 20 DAI buy), execute attack, then DAI→USDC→WCRO and bridge 843 WCRO→ETH (Relay 680 WCRO→0.0141357 ETH, 1.73% loss) ⇒ **≈$4.00 net** (shortfall ~$1.00 vs $5).
- Baseline dossier reproduction at fresh pin: 0.2 DAI + 3000 calls gives 4.422841315443174321 DAI gross (gas 230,193,270) before any MMF leg; confirms state/bytecode unchanged.

## Abort conditions (any one → stop; never force-broadcast)

- Chain id of `RPC_URL` or `PRIVATE_RPC_URL` is not **25**.
- Any core bytecode hash differs from the pinned values in `run.sh`/`script/Attack.s.sol` (BETIFY, Betslip, Staking, Distributor, Treasury, both VVS pairs).
- `Distributor.nextEpochTime() > block.timestamp` or remaining stale epochs `< LOOP_COUNT` or `epochLength != 28800` or `Treasury.isRewardManager(Distributor) != true`.
- DAI pair reserve < 4 DAI or MMF pair reserve < 40,000 MMF; helper simulation reverts (`NOT_ENOUGH_STALE_EPOCHS`, `PAIR_DAI_LIQUIDITY`, `NO_DAI_PROFIT`, `NO_SBET`, slippage revert).
- Stage2 count > 700 (block gas limit 60M; 1400 calls = ~106.2M gas, must be two transactions); stage2/3 state changed or someone consumed all stale epochs.
- At live broadcast sender DAI < `BUY_DAI_WEI` or no CRO for gas (~41.3 CRO+); `CONFIRM_BROADCAST != YES` or `PRIVATE_RPC_URL` unset.
- Gas price materially above ~115 gwei or CRO/DAI prices moved against the spread; all-in net falls further below $5.

## Private mempool / front-running route

Cronos EVM has a public mempool/RPC path; **no Flashbots Protect, MEV Blocker, or verified chain-native private relay exists for Cronos** (UNVERIFIED exhaustive check; canonical Aave/UniV3/Morpho addresses have no code and the Balancer-like `0xBA1222…` address is not a Vault and holds 0). Use your own Cronos node / a private RPC as `PRIVATE_RPC_URL` for broadcast; never submit stage1/stage3 to a shared public mempool. Atomicity: the helper is owner-only and holds the staked position between transactions; stage2 is permissionless `distribute()` (copycats cannot steal rewards already staked to the helper, but a griefer can burn remaining epochs before stage1, and a competing staker dilutes share). Front-run/copycat mitigation: execute stage1 quickly, monitor `nextEpochTime()` and pair reserves, use tight slippage guards, do not leave the helper funded unattended. Worst-case loss if front-run/aborted: ~0.6–1.0 USD funding swap/bridge cost plus ~0.01–1.35 USD gas; if stage1 lands and stage3 is delayed, principal is exposed in BETIFY/MMF until completion.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Cronos:** Relay intent bridge; live quote 2026-12-24: `0.015 ETH ($22.9499 at quote / $23.057 live) → 692.101459892 WCRO ($22.4891 quote; $22.602 live)`, loss `$0.4608` quote (~2.0%), ~1 s, deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum. Larger 0.02 ETH quote: 0.02 ETH → 924.873466 WCRO, loss $0.6048. On Cronos unwrap ~41.3 WCRO→CRO for gas; swap remainder WCRO→USDC (deep WCRO/USDC pair 3.44M WCRO/112,072 USDC) then USDC→DAI (DAI/USDC pair 5,865.7 USDC/5,844.0 DAI), yielding ~20.94 DAI for the 20 DAI buy. Fallbacks: CEX (Crypto.com/Binance CRO/DAI withdrawal; KYC/fees) or other Cronos bridge (UNVERIFIED live quote).
- **Cronos → Ethereum:** after stage3 the owner holds DAI profit + WCRO; route DAI→USDC→WCRO (deep pools) and bridge WCRO→ETH via Relay. Live quote: `680 WCRO ($22.1184) → 0.014135742405758726 ETH ($21.7348)`, loss `$0.3835` (1.73%), ~5 s. Relay rejects <1.539 WCRO (~$0.05) as too small. Fallbacks: CEX CRO/DAI deposit (KYC/fees) or hold WCRO/DAI on Cronos.
- **All-in net:** ≈**$4.00** from $23.06 ETH in, after gas $1.349, funding/swap cost ~$0.66, and return swap+bridge cost ~$0.59; **below $5**.

## Rollback / exit

- If stage2 lands partially/fails, the helper keeps the staked position and owner can resume remaining loops (state is on-chain); if gas/parameters make the path uneconomic, call `stage3` to unwind to DAI/WCRO and return funds, or `sweep(token)` after stage3 for accidentally held tokens. If stage1 reverts, DAI remains with sender (after approve is unused; revoke `DAI.approve(helper,0)`).
- Never use `sweep(BETIFY/BETSLIP)` between stage1 and stage3—it would forfeit the position; only owner can call it.
- If another actor consumes the 4,325 stale epochs (or `Treasury.excessReserves` is exhausted / owner changes roles), abort; the pool edge may be gone and the residual position can only be sold at market.
- If a swap leg reverts due to slippage, stage3 reverts atomically preserving sBETIFY in the helper; re-run stage3 with updated `MMF_FRAC_BPS`/`SLIPPAGE_BPS` after preflight.

## Evidence

See `../evidence/`: `fork_test_output.log` (baseline 0.2 DAI/3000 calls exact, optimized 20 DAI/1400 calls/40% MMF, loop gas >60M, negative no-stake), `GambleFiFresh.t.sol`, `helper_fork_test.log`/`GambleFiHelperFork.t.sol` (actual helper full path), `cronos_live_and_dossier_pin_raw.json`, `cronos_pinned_block_header.json`, `cronos_code_hashes.json`, `cronos_markets_and_lenders.json`, `cronos_value_holders.json`, `bridge_quotes.json`, `prices.json`, `calculations.json`, `broadcast_dryrun.log`, `unverified_blockers.md`. All fork tests at Cronos block 113834900; no keys/secrets in any file.
