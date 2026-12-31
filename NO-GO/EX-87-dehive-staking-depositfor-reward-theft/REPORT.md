# EX-87 — DeHive (StakingDHV / StakingPools) — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:10:00Z / Ethereum block 26702400
**Dossier:** `extractables/executable_now/EX-87-dehive-staking-depositfor-reward-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is live and unprivileged:** legacy Ethereum `StakingDHV`
  (`0x04595f9010F79422a9b411ef963e4dd1F7107704`, impl `0x12916d5a...`) and `StakingPools`
  (`0x4964B3B599B82C3FdDC56e3A9Ffd77d48C6AF0f0`, impl `0xa6c090c5...`) pay a victim's pending
  rewards to `_msgSender()` inside `_updateUserInfo`. `depositFor(0, 0, victim)` needs zero
  capital and resets the victim's debt.
- **But live extractable value is dust:** at pin 26702400 there are 161 all-time stakers and
  100 positive pending balances on StakingDHV totaling **498.594593116986325880 DHV** (top
  victim `0x97b4...` 27.409338 DHV). Fork sweep of all 100 + Uniswap V2 exit yields
  **0.001098224123992837 ETH = $1.678896** gross; gas (~4.05M units at pin 0.1117 gwei) costs
  **$0.6914** -> **net now $0.99** (latest 0.1564 gwei: **$0.71**). Even the zero-gas ceiling
  **$1.679 < $5**, so **NO-GO**.
- **StakingPools whale is unreachable:** `0x93d9...` has **24,219.433940 DHV** pending but the
  contract holds only **0.999999999999914081 DHV**, so `depositFor` reverts; only **4,226 wei**
  of dust (three tiny positive users) is claimable.
- **Dossier errors:** live pending total 498.5946 DHV (+8.2% vs dossier's 460.8152 DHV due to
  continued accrual), top victim 27.4093 DHV (+4.0% vs 26.3478); live pool 82,857.6473 DHV
  (down ~59.8 DHV from dossier's 82,917.4706, claims occurred). StakingPools' ~1 DHV balance
  cannot be drained in full — only 4,226 wei is claimable from positive-pending users.
- **Time/loop:** waiting lets rewards accrue at 61.6438 DHV/day (~$0.209/day), but repeating
  the 100-victim sweep costs ~$0.69-0.96 gas/day (> accrual), and reaching $5 net needs
  ~28.6 days of complete inaction by 161 stakers plus the active live sweeper contract
  `0x409f5c5628d8c11523d2c79367ad8c1c5faebd62`; this is not permissionlessly controllable.
- **Flashloan:** unnecessary (zero principal; gas only). Atomic DHV flashloans exist only via
  the Uniswap V2 pair (1,560,295 DHV, 0.3% fee but cannot amplify victim-keyed pending), Aave
  V3 DHV is not listed (call reverted) and Balancer Vault DHV balance = 0.
- **No bridge needed:** Ethereum mainnet is the ETH treasury chain; output is native ETH via
  Uniswap V2 router `0x7a25...`. Private mempool: Flashbots Protect / MEV Blocker.

## 1. Dossier re-derivation against live state

- **Chain/identity:** Ethereum mainnet chain id 1. Proxies (EIP-1967 impl slot
  `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc`):
  - `StakingDHV` proxy `0x04595f9010F79422a9b411ef963e4dd1F7107704` -> impl
    `0x12916d5a1D7D4143684cbbc7b076Fbe612B89126` (18,758 B runtime, keccak
    `0x49f3c47a0f0f71e322005df091e4101a72a69433d637eb703cd601e4e70bd252`); proxy code
    2,673 B, keccak `0x4a6b5734...`.
  - `StakingPools` proxy `0x4964B3B599B82C3FdDC56e3A9Ffd77d48C6AF0f0` -> impl
    `0xa6c090c5572f54d529b0839b8fd2d50a4afb1e6b` (15,308 B runtime, keccak
    `0x8a13eb8a...`).
  - `DHV` `0x62Dc4817588d53a056cBbD18231d91ffCcd34b2A` (4,944 B, keccak `0x0983091a...`);
    Uniswap V2 pair `0x60c5bf43140d6341bebfe13293567fafbe01d65b` factory
    `0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f`, token0 DHV, token1 WETH.
- **Exact bug path in deployed code (verified source + fork-executed):**
  `depositFor(pid, amount, _user)` loads `UserInfo storage user = userInfo[pid][_user]`;
  `poolAmountBefore = user.amount`; `user.amount += _amount`; then for each reward token
  `_updateUserInfo(pool, user, i, poolAmountBefore)`:
  `if (_amount > 0) { pending = (_amount * accumulatedPerShare)/accuracy - user.rewardsDebts[i]; if (pending > 0) IERC20(rewardsTokens[i]).safeTransfer(_msgSender(), pending); } user.rewardsDebts[i] = (user.amount * accumulatedPerShare)/accuracy;`
  Note `_amount` here is `poolAmountBefore` (the victim's stake), NOT the deposit amount.
  With `_amount = 0` in `depositFor(0,0,victim)`, the caller pays nothing and receives the
  victim's full pending DHV, then the victim's debt is reset so their own claim returns 0.
- **Live state at pin 26702400 (block hash `0xa793d72bf5723c1fb837c683835fe1efb7e1eb38181009526480d6451f4d356e`,
  ts 1798141499 = 2026-12-24T19:44:59Z, `baseFeePerGas` 109,635,478 wei, `gasPrice`
  111,670,716 wei):**
  - StakingDHV: `poolInfo(0)` -> assetToken DHV, lastRewardBlock 26,702,159 (241 blocks before
    pin; recently touched), poolSupply `178791...` decoded from `0x25dc53820edd8ec0aefa`
    = 178,791.8609507898... DHV, paused=false. DHV balance = **82,857.647324728924057155 DHV**.
  - StakingPools: `poolInfo(0)` -> asset LP `0x60c5...`, lastRewardBlock 26,094,223,
    poolSupply 1,999.403391 LP, paused=false; DHV balance = **0.999999999999914081 DHV**.
  - Pending scan (`evidence/pending_all_users_pin.json`): all 46,269 historical `Deposit`
    event rows yield **161 unique stakers** (exactly matching dossier's page-1 set); 100 have
    positive StakingDHV pending totaling **498.594593116986325880 DHV**. Top victim
    `0x97b4a2Ec50036453D8A00424FeB4613E8Bc46775`: pending **27.409338089891973286 DHV**,
    stake 1,944.556959623557984216 DHV. StakingPools: 15 unique stakers, 5 positive, total
    pending `25,595.541578 DHV` dominated by `0x93d9...` 24,219.433940 DHV and `0x2781...`
    1,376.107638 DHV — both exceed the 1 DHV contract balance and revert; remaining three
    positive pending sums **4,226 wei** (dust, claimable).
  - Exit pair reserves: **1,560,295.503346468437903578 DHV / 3.448207994143121421 WETH**;
    implied DHV = 2.21098e-6 ETH ≈ $0.003380 at $1528.736789/ETH (Coingecko DHV $0.003397 at
    20:17Z; updated 21:07Z $0.003414, ETH $1543.04).
- **Fork evidence (deployed bytecode at pin 26702400, BLOCKPI archive):**
  - `test_full_sweep_and_exit_gas`: 100 victims sweep -> **498,594,593,116,986,325,880 wei DHV**
    stolen; Uniswap V2 swap -> **1,098,224,123,992,837 wei ETH**; sweep+exit gas **3,727,961**;
    test total gas **4,008,677** (deploy ~280,716). StakingDHV DHV balance falls from
    82,857.647324728924057155 to 82,359.052731611937731275.
  - `test_single_victim_gas_and_negative_control`: single victim pending 27,409,338,089,891,973,286
    wei paid exactly to caller; second call pays 0 (negative control); single call gas 129,781.
  - `test_stakingpools_whale_reverts_dust_succeeds`: whale claim reverts; dust 2,417 wei paid.
- **Is bug still present/reachable?** Yes: both implementations unchanged old code; no pause.
  Live exploit contract `0x409f5c5628d8c11523d2c79367ad8c1c5faebd62` exists on mainnet and
  StakingDHV lastRewardBlock/DHV balance show ongoing claims (balance down ~59.82 DHV since
  dossier pin 26,691,000).

### Difference table — dossier vs live

| Item | Dossier (pin 26691000) | Live (pin 26702400) | Difference / reconciliation |
|---|---|---|---|
| StakingDHV DHV balance | 82,917.470634887787697444 | **82,857.647324728924057155** | -59.823310 DHV; someone claimed rewards between pins |
| Top victim pending | 26,347,801,587,037,343,367 wei | **27,409,338,089,891,973,286 wei** | +1,061.5 DHV wei? +4.03% (11,400 blocks of accrual) |
| Total pending across all stakers | 460.8151635498229 DHV (161 stakers) | **498.5945931169863 DHV** (100 positive of 161) | +37.78 DHV despite claims; continuous emissions |
| StakingPools claimable | "bounded only by its ~1 DHV reward balance" | contract balance 0.999999999999914081 DHV; whale pending 24,219.43 DHV reverts; only **4,226 wei** dust claimable | dossier implied 1 DHV extractable; in fact max ~4,226 wei (dust) is payable |
| DHV price | 2,203,508,506,305 wei ETH/DHV = $0.003342 at $1519.716 | pair 2.21098e-6 ETH/DHV = **$0.003380** at $1528.736789 | +1.1% price; pair reserves nearly unchanged (1,560,235 -> 1,560,295 DHV) |
| Single-victim net | +0.0000405665 ETH ≈ +$0.06165 (gas 61.33 gwei) | fork: 0.0000603911 ETH=$0.09232 gross; 150k gas at 111.67M wei=$0.02561 -> **+$0.0667** | matches; gas price higher now |
| Total max gross | implied 460.8 DHV × ~$0.0033 ≈ $1.52 | **$1.678896** gross (498.5946 DHV), **$0.99** net at pin gas | still < $5; dossier overstated StakingPools value but understated StakingDHV pending |
| Trigger gate | none | none | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> target chain:** target chain is **Ethereum mainnet**, the treasury chain. No bridge,
  no token acquisition, no funding: gas (~0.00045 ETH ≈ $0.69 at pin) paid from existing ETH.
  If the treasury were on another chain: deBridge/Stargate to Ethereum native ETH (not needed).
- **Target chain -> ETH:** proceeds from the fork exit are already native ETH (Uniswap V2
  `swapExactTokensForETH` via router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`, pair
  `0x60c5...`). No bridge/repatriation cost or delay.
- **Gas token:** ETH is native on Ethereum; no gas-token swap.

## 3. Private mempool / front-running

- **Ethereum mainnet private relay:** **Flashbots Protect** `REDACTED` or
  **MEV Blocker** `https://rpc.mevblocker.io` (bloXroute Protect/Merkle also possible).
  Submission command after env export:
  `forge script script/DeHiveSweep.s.sol --rpc-url REDACTED --broadcast --slow -vvv`
  or `cast send --rpc-url REDACTED --private-key "$PRIVATE_KEY" "$SWEEPER" "sweepAndExit(address[])" "[...]"`.
- **Copycat/front-run:** all 161 stakers and their pending values are public on-chain; any
  searcher can build the same 100-call sweep. If our tx is public, a copycat can outbid and
  steal the same ~$1.68 gross before our tx lands. Private relay/bundle is required if ever
  attempted; even then, the existing live sweeper contract
  `0x409f5c5628d8c11523d2c79367ad8c1c5faebd62` may claim pending first. Bound worst-case loss:
  gas only (~$0.69-0.97); no principal at risk.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required principal = **0** (call is `depositFor(0,0,victim)`,
   `safeTransferFrom(..., 0)` is a no-op). Borrowing DHV cannot amplify payout: pending is
   `victim.amount * accumulatedPerShare - victim.rewardsDebts`; depositing borrowed DHV sets
   the borrower's own `rewardsDebt` and increases `poolSupply` (dilutes future emissions),
   yielding no retroactive claim. Liquidity checks: **Aave V3 Ethereum Pool**
   `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` `getReserveTokensAddresses(DHV)` **reverted**
   (DHV not listed; raw JSON error `execution reverted`); **Balancer V2 Vault**
   `0xBA12222222228d8Ba445958a75a0704d566BF2C8` DHV balance **0 wei**; **Uniswap V2 DHV/WETH
   pair** holds 1,560,295.503346 DHV flash-swappable with 0.3% fee (borrow 498.5946 DHV costs
   1.4958 DHV fee). Even with fee=0 this adds no revenue and introduces repayment risk.
2. **Acquisition-only flashloan:** no asset acquisition except gas ETH, already native on
   Ethereum; no flashloan needed for gas (tiny balance suffices).
3. **LP/receipt/PT token flashloan:** only LP is the UniV2 pair token itself (not a staking
   receipt); no PT/receipt token exists in StakingDHV/StakingPools. UniV2 pair cannot flash-lend
   its LP token; borrowing underlying DHV confers no extra claim. Not applicable.
4. **Flashloan + collateralized loop:** no lending market for DHV (Aave reserve absent,
   Balancer 0), and donation+claim round-trips (e.g., funding StakingPools 24,219 DHV to make
   the whale claim succeed) return the donation and cost the 0.3%+ flash fee, net negative.
5. **Cross-chain/non-atomic variant:** exploit is a single Ethereum transaction; no cross-chain
   path. Other DeHive deployments (Polygon/BSC/Gnosis) use patched `safeTransfer(_user, pending)`
   (dossier recon sources; confirmed by grep of `src_*.json`: only the two Ethereum impls
   contain `safeTransfer(_msgSender(), pending)`), so no cross-chain copy.
6. **Final determination:** **unnecessary** (zero principal, zero acquisition), and no flashloan
   improves economics (`flashloan_feasible=false`, `flashloan_provider` notes zero-capital +
   lender checks, `flashloan_fee_usd=0`).

## 5. Minimum capital and loopability

- **All-in minimum capital:** no principal; only gas. Fork deploy+sweep+exit ≈ 4,008,677 gas;
  at pin gasPrice 111,670,716 wei = **0.0004476 ETH = $0.6914** (using 4.05M gas incl.
  intrinsic = $0.6914; at latest 156,432,369 wei = $0.9685). No bridge/slippage/token cost.
  Fits $500 trivially.
- **Loopability:** **not economically loopable.** Ongoing emissions are `rewardsPerBlock =
  0.008561643835616438 DHV/block` (from dossier verified source; consistent with pending growth
  +37.78 DHV over ~11,400 blocks minus ~60 DHV claims) × ~7,200 blocks/day = **61.6438 DHV/day
  = $0.209/day** across all stakers. One 100-victim sweep costs ~3.73M gas = **$0.64-0.92**,
  i.e. 3-4× the daily accrual; calling daily loses money. Single-victim sweeps cost 129,781 gas
  (~$0.025) and capture only that victim's tiny accrual (top victim ~0.067 DHV/day ≈ $0.00023).
  Waiting N days without sweeping accumulates only if all 161 stakers and the live sweeper
  abstain; to reach $5 net from today's $0.99 needs ~28.6 days of complete inaction at
  $0.209/day — not permissionlessly manufacturable. `loopable=false, loops=0`.

## 6. Maximum profit and siblings

- **Optimized at live state:** full 100-victim sweep + exit is optimal for a single tx:
  **498.594593 DHV -> 0.001098224 ETH = $1.678896 gross**, net **$0.99** at pin gas (or
  $0.71 at latest gas). Zero-gas theoretical ceiling $1.6789 < $5. Top-1 single victim:
  $0.09232 gross, ~$0.0667 net. StakingPools adds 4,226 wei (dust). No size optimization can
  exceed the total pending; gas per victim (~35-37k gas marginal) makes partial sweeps similar
  or better only marginally (e.g., top 5 pending ≈ 127.9 DHV ≈ $0.432 gross vs ~0.7M gas
  ≈$0.12 net ~$0.31) — still far below $5.
- **Sibling table:**

| Target | Chain | Address / impl | TVL / pending | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| StakingDHV pool 0 | Ethereum | proxy `0x04595f...`, impl `0x12916d5a...` | 82,857.65 DHV balance; 498.5946 DHV pending (100 users) | $1.679 gross / $0.99 net | LIVE, vulnerable, fork-executed | `evidence/live_raw_pin.json`, `pending_all_users_pin.json`, `fork_test.log` |
| StakingPools pool 0 | Ethereum | proxy `0x4964B3...`, impl `0xa6c090...` | 1.0 DHV balance; 25,595.54 DHV pending (whale reverts) | 4,226 wei dust | LIVE, vulnerable but insolvent for whale pending | `fork_test.log` `test_stakingpools_whale_reverts_dust_succeeds` |
| Other DeHive pools | Ethereum | pid >= 1 | `poolExist(1..3)=false` | — | none | raw `poolExist` calls |
| DeHive Polygon/BSC/Gnosis | Polygon/BSC/Gnosis | patched impls (`0x1ad459...`/`0x7f4300...`/`0xb030f1...`, BSC..., Gnosis...) | — | 0 (transfer to `_user`) | PATCHED | dossier recon `src_*.json` grep only Ethereum impls contain `_msgSender()` |
| Other proxies `0xE806Db...`, `0xE45713...` | Ethereum | impls `0xebf6a542...`, `0xb32e05f1...` | 0 DHV | 0 | unrelated implementations / no DHV | live reads |

- **What caps total:** total pending 498.5946 DHV; exit pair depth (1.56M DHV) is not a limit
  (impact <0.04%); gas (~$0.69) and $5 minimum threshold dominate.
- **Duplicate/overlap check:** grep of `extractables/` and `execution-campaign/reports/` shows
  DeHive/addresses only in `EX-87-dehive-staking-depositfor-reward-theft.md` and
  `extractables/README.md`; no overlap with other EX dossiers.

## 7. Timing, locks and maturity

- **No lock/maturity gate:** victim rewards accrue continuously each block; callable any time.
  No oracle/keeper/epoch requirement. `maturity_days=0, maturity_date=""`.
- **Best window:** as soon as possible after a pending read because any of the 161 stakers can
  call `claimRewards`/`withdraw` (which pays their pending to themselves and resets debt), and
  the live attacker contract has been active. There is no way to manufacture accumulation or
  freeze victims' pending; waiting only increases exposure to claim races.
- **Dated calendar:** T0 pin 2026-12-24T19:44:59Z -> read pending & build batch -> T0+minutes
  submit private tx -> same tx swap DHV->ETH via UniV2 -> done; no maturity/repatriation stage.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert, pause, upgrade/patch, whale pending > balance | M | L | Verified source/fork; check paused=false and pending<=balance before each call; skip StakingPools whale | Low (target reverts caught) |
| Market: DHV price/liquidity collapse, exit slippage | L | L | Exit in same tx via UniV2 pair; pair depth 1.56M DHV >> 499 DHV; slippage <0.04% | Low |
| Execution: gas spike, revert on one victim, nonce/RPC error | M | L | Preflight pending scan; batch; gas price cap; private RPC; worst-case loss only gas ~$0.7-1.0 | Medium (gas erases profit) |
| MEV/front-run/copycat of public calldata or live sweeper | H | H | Flashbots Protect/MEV Blocker private bundle; but existing `0x409f5c...` and stakers can claim pending before tx | High (decisive for viability) |
| Bridge | L | L | No bridge: Ethereum mainnet, native ETH exit | None |
| Regulatory/legal: exploit of user rewards, jurisdiction | L | M | Self-custody, no KYC; legal review if pursued | Low |
| Counterparty: proxy admin/upgrade or owner pause | L | M | Admin `0x5a33C008FC80afE089eF5C7390eF3e17BfCA0645` could upgrade/pause at any time; execute atomically, monitor | Low |
| Token behavior: DHV standard ERC20; pair swap fee 0.3% | L | L | Fork-verified swap output; approve exact balance | Low |

- **Worst-case loss:** gas only — ~0.00045-0.00064 ETH (**$0.69-0.97**) if the transaction
  reverts or pending is claimed before landing; no principal, no bridge, no lock.

## 9. Execution package

- **Files:** `broadcast/src/DeHiveSweeper.sol` (owner-only `sweepDHV`, `sweepPoolsTiny`,
  `exitDHV`, `sweepAndExit`), `broadcast/script/DeHiveSweep.s.sol` (100 embedded positive
  victims at pin 26702400), `broadcast/test/DeHiveFork.t.sol` (4 fork tests incl. negative
  control), `broadcast/run.sh` (dry-run only), `broadcast/submit.sh` (guarded broadcast),
  `broadcast/unsigned_tx.json` (deploy bytecode + `sweepAndExit(address[])` calldata),
  `broadcast/README.md`, `broadcast/foundry.toml`; `evidence/` raw pin RPC, pending scan,
  economics, fork log, code hashes.
- **Env vars (names only):** `RPC_URL`, `PRIVATE_RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`,
  `PIN`.
- **Dry-run command:** `cd broadcast && RPC_URL="$BLOCKPI_RPC_URL" PIN=26702400 ./run.sh`
  (runs 4 fork tests; no key needed). Optional script simulation requires user PRIVATE_KEY.
- **Preflight/abort:** sum pending of selected victims must exceed ~1,500 DHV for a $5 gross
  target (currently 498.59 -> abort); `paused` must be false; contract DHV balance ≥ sum pending;
  DHV/WETH reserves and min-out check; gas price cap so gas cost < gross; skip StakingPools
  whale (reverts). Exact commands in `broadcast/README.md`.
- **Rollback/exit plan:** `sweepAndExit` atomically sweeps and swaps in one tx; if it reverts,
  no state change and only gas is lost; if the swap leg fails inside the same tx, whole tx
  reverts (atomic). If a subset sweep is used, independent per-victim calls can be stopped at
  any time and any received DHV sold immediately.
- **Private-mempool submission:** Flashbots Protect `REDACTED` or MEV Blocker
  `https://rpc.mevblocker.io` via `PRIVATE_RPC_URL` in `submit.sh` (documented in README).

## 10. Verdict and reasoning

- **NO-GO / no_go.** The bug is real, live, unprivileged and fork-reproduced, but the absolute
  live ceiling is **498.594593 DHV = $1.678896 gross** (after the only exit pool and 0.3% fee);
  with pin gas **$0.6914** the expected net now is **$0.99** (latest gas $0.71). Both gross and
  net are below the **$5** GO floor; `max_profit_usd=$1.68` even with zero gas. StakingPools'
  large nominal pending (24,219 DHV whale) cannot be claimed because the contract holds only
  ~1 DHV and the claim reverts; only 4,226 wei dust is claimable.
- **Single blocking fact:** total positive pending on the paying contract = 498.5946 DHV
  ≈ $1.68 gross < $5, and harvesting it consumes ~$0.69 gas at pin. Secondary: continuous
  accrual (~$0.209/day) cannot be captured profitably (daily sweep gas $0.64-0.92 > accrual)
  and requires 161 stakers + active sweeper `0x409f5c...` to stay idle ~29 days.
- **What would change the verdict:** pending total ≥ ~1,500 DHV at the same DHV price with no
  competing sweeper, or gas price near 0 with pending ≥ ~1,500 DHV; or a finding that lets the
  caller claim victim principal/LP (not present: `user.amount` untouched, only rewards paid).
- **Residual caveats:** live pending grows every block; re-run the pending scan before any
  action. Dossier's "460.815 DHV" is stale (+8.2% now) and its "~1 DHV" StakingPools claim is
  overstated (only 4,226 wei claimable). No broadcast performed.

## 11. Evidence index

- `evidence/live_raw_pin.json` — raw JSON-RPC at Ethereum block 26702400 (block hash/time,
  chain id, code bytes/hashes for proxies/impls/DHV/pair/Aave pool, EIP-1967 impl+admin slots,
  DHV balances, pair reserves, poolInfo, top-victim pending, StakingPools whale pending,
  Aave `getReserveTokensAddresses` revert, Balancer Vault DHV balance 0, gas price).
- `evidence/code_hashes.json` — deployed runtime sizes + keccak hashes.
- `evidence/pending_all_users_pin.json` — per-address pending for all 161 stakers on
  StakingDHV and 15 on StakingPools at pin (100 positive on StakingDHV).
- `evidence/fork_test.log` / `evidence/run_dryrun.log` — Foundry fork output at pin 26702400,
  4/4 tests PASS (full sweep+exit, single+negative control, StakingPools revert/dust).
- `evidence/economics.json` — exact arithmetic for gross/net, gas at pin/latest, single victim,
  accrual/day, days to $5, flashloan checks.
- `UNVERIFIED`: StakingPools `rewardsPerBlock` storage not directly decoded (emissions inferred
  from pending deltas + dossier verified source; does not affect NO-GO since gross ceiling
  already <$5); historical live-attacker tx `0xc7aae96e...` not re-fetched (dossier evidence;
  current balance/lastRewardBlock change confirms ongoing claims independently).
