# EX-137 — LiquiX (RewardTracker) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:51:39Z / block 536392870 (fork proof at block 536385081)
**Dossier:** `extractables/executable_now/EX-137-liquix-reward-round-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and still live** at fresh Arbitrum pin **536392870** (state identical at
  fork pin **536385081**): RewardTracker proxy `0x8d6f...b51f0` is on stale round 93
  (`currentInfoIndex=93`, `lastCalculateTime=1791129908`, `calculateInterval=259200`, stale
  by ~7.01M seconds). Paying the 4-wei minimum WETH fee (`payTradingFee(WETH,4)`) credits
  1 wei of reward, advances the round to 94, and lets the sole WETH payer claim the whole
  round-93 pool `223,778,787,554,896,446` wei after topping up the contract balance.
- **Net value now is only ~$1.90 all-in** (gross exit quote `1.970907 USDC` at the live
  Uniswap V3 fee-100 pool, minus ~`$0.069` gas + bridge round-trip), because the gain is
  capped by the contract's pre-existing WETH balance **`1,278,579,369,099,529` wei
  (0.001278579369099529 WETH)** — the dossier's ~$1.94 at $1,518/WETH is directionally
  right at $1,541.36/WETH. It is **below the $5 GO floor**, decisively NO-GO on economics.
- **Minimum capital** for the simple own-capital path is ~**$343.01** (0.2225002 WETH
  principal + gas/bridge), under the $500 budget; Aave V3 flashloan is feasible and
  fork-proven (`5 bps` = `$0.1715` fee; net ~$1.73), but does not rescue the <$5 floor.
- **Not loopable**: after the round advances 93→94 the RT WETH balance is zero and round-94
  current WETH is only 1 wei; a repeat needs another 3-day interval and fresh fee funding.
- Source of truth: `evidence/live_state.json`, `evidence/archive_pin_reads.json`,
  `evidence/fork_test.log`, `evidence/calculations.json`.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** LiquiX RewardTracker proxy `0x8d6Fd7e2806D6FEb1B18394705b7CC28DcdB51f0`,
  Arbitrum One (chain id 42161). Live `getCurrentRewardTracker()` = current implementation
  `0x3b149Ccc1d5c21a6B0922D8c21998cc5e0fC0B94`; owner `0x03E443DD5932B559A994A20FB89DC68063A5b3CE`.
  Proxy runtime 1420 bytes (keccak `0xb00c409c...7261b08`), implementation runtime 10248 bytes
  (keccak `0x7974b843...6c175`). Raw calls/hashes in `evidence/live_state.json` and
  `evidence/archive_pin_reads.json`; old pin 535942456 had identical values/hashes.
- **Bug path in deployed code:** verified sibling implementation source (0x7cf052..., 19837 B,
  same selectors/logic) shows `payTradingFee(token,paidFee)` is permissionless and computes
  `rewardAmount = paidFee*30000/100000` (=30%). It records `rewardAmount` in
  `allRewardInfoMap[currentInfoIndex].next` and `userPaidMap[msg.sender]`, sets
  `userLastClaimIndexMap[msg.sender]=currentInfoIndex` if zero, then calls public
  `updateRewardInfo()`. Because the current round is stale, `createNextRoundInner()` increments
  `currentInfoIndex` and copies each token's next rewards into new current. `claimReward()`
  pays `myPaid * currentRoundReward / currentAllPaid` per token; choosing WETH (whose round-93
  next reward is zero) makes the attacker the sole WETH payer for round 93.
- **Live reads at fresh pin 536392870 (matching fork pin 536385081):**
  `currentInfoIndex()=93`, `lastCalculateTime()=1791129908`, `calculateInterval()=259200`,
  `bonusRate()=30000`, `offset()=100000`, `block.timestamp=1798145499`;
  `queryRewardInfo(93)` WETH current `223,778,787,554,896,446` wei, next `0`;
  RT WETH balance `1,278,579,369,099,529` wei; all 8 allowed-token pools/balances are in
  `evidence/live_state.json`. No pause/upgrade; owner is the only privileged role and has not
  intervened since dossier.
- **Fork proof (`evidence/fork_test.log`, `evidence/LiquiXFork.t.sol`):** at block 536385081,
  `test_fresh_exploit_all_tokens` PASS: 4-wei fee, top-up `222,500,208,185,796,913` wei,
  claim payout `223,778,787,554,896,446` wei, net **`1,278,579,369,099,529` wei WETH**;
  attacker deltas for all other 7 tokens are **0**. Negative controls PASS: no top-up reverts;
  fresh address claiming without paying a fee reverts. LINK-choice test PASS: choosing LINK
  yields only `60,343,304,640,714,241` wei LINK (smaller than WETH). Aave V3 flashloan test
  PASS: borrow `222,500,208,185,796,917` WETH, premium `111,250,104,092,899` wei (5 bps
  rounded up), net `1,167,329,265,006,630` wei WETH.
- **Difference table:**

| Dossier claim | Live observation @536392870 / fork @536385081 | Difference / impact |
|---|---|---|
| Pin 535942456, idx 93, lastCalc 1791129908, stale | Same at fresh pin; block ts 1798145499, stale 7,015,591s | Unchanged; exploit still live |
| WETH pool 223,778,787,554,896,446 wei; RT balance 1,278,579,369,099,529 wei | Exactly same | Dossier numbers correct |
| Top-up `222,500,208,185,796,913` wei | Fork topup exactly same (pool - balance - 4) | Correct |
| Net ≈$1.94 at WETH $1,518.08 | Gross exit quote `1.970907 USDC`; Chainlink ETH/USD $1,541.3614 → gross $1.970753; all-in net ~$1.90 | Correct direction; live price slightly higher; dossier omitted gas/bridge round-trip |
| "similar live state on Optimism ... exposes next pool" | Optimism stale round 55 has non-zero WETH/OP next rewards from prior payers; immediate capture is diluted; next-round capture needs 3-day wait and ~$1-2 | Dossier sibling note optimistic; not economically viable |
| Polygon round-41 pool only 1 micro-USDC | Same; RT balances large but unaccounted and not payable by `getRewardInfo` | Correct |
| Current implementation address `0x3b149...` | Live proxy `getCurrentRewardTracker()` = `0x3b149...`; Etherscan metadata listed prior impl `0x7cf0...` | Dossier correct on live impl |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** canonical Arbitrum One Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`
  `depositEth()` (verified: `Rollup.inbox()` = that address; code 2092 bytes). Fee: L1 gas only
  (~100k gas at Ethereum gas price 0.1175 gwei = `0.00001175 ETH` ~= $0.018) + small L2 mint
  gas; no protocol fee/minimum; time ~10–15 min. Failure modes: L1 gas spike, proxy upgrade,
  auto-redeem gas limit. Fallback: Relay/Across fast bridge or CEX (live quotes unavailable:
  Relay 429 no key, Across 404; UNVERIFIED).
- **Arbitrum → ETH:** WETH.withdraw → native ETH; call ArbSys precompile
  `0x0000000000000000000000000000000000000064` `withdrawEth(address)` (selector `0x25e16063`);
  wait ~6.4-day challenge period; claim on Ethereum via Outbox
  `0x0B9857ae2D4A3DBe74ffE1d7DF045bb7F96E4840` `executeTransaction(...)` (verified via
  `Rollup.outbox()`). Cost: L2 gas ~150k gas (~$0.001) + L1 claim ~100k gas at 0.1175 gwei
  (~$0.018); no protocol fee/minimum. Failure modes: 6.4-day lock, proof construction, L1 gas
  spike, admin upgrade. Fallback: fast bridge/CEX sale of WETH/USDC (quote UNVERIFIED).
- **Gas token:** ETH is native on Arbitrum; no gas-token swap needed. Wrap ETH 1:1 to WETH
  for the exploit principal/top-up.
- **Exit liquidity:** Uniswap V3 WETH/USDC pools on Arbitrum at fresh read: fee-100 pool
  `0x6f38e884725a116C9C7fBF208e79FE8828a2595F` quotes `1,970,907` USDC units (`$1.970907`)
  for the gross `1,278,579,369,099,529` wei WETH; fee-500 pool quotes `1,969,567`; fee-3000
  quotes `1,962,210` (`evidence/live_state.json`). Pool 500 WETH balance 10,378.13 WETH and
  fee-100 quote shows negligible impact. Net after estimated all-in costs: **$1.901478**
  (`evidence/calculations.json`, `bridge_routes.json`).

## 3. Private mempool / front-running

- **Arbitrum One has no public Flashbots-style mempool:** transactions are ordered by the
  centralized sequencer and submitted to `https://arb1.arbitrum.io/rpc` (or sequencer endpoint
  `https://arb1-sequencer.arbitrum.io/rpc`); the sequencer feed streams pending transactions.
  Exact submission command in `broadcast/run.sh`:
  `RPC_URL=https://arb1.arbitrum.io/rpc CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY ./run.sh --broadcast`.
  No verified Flashbots Protect/Merkle/Titan private relay was available for Arbitrum in this
  session; any claim of such would be UNVERIFIED.
- **Copycat analysis:** the stale state is public, but exploit is a single 5-call atomic
  sequence (wrap/approve/fee/topup/claim). A copycat observing pending `payTradingFee` in
  the sequencer feed could race only before inclusion; once first fee advances the round,
  the opportunity disappears. Profit ~$1.9 is small; mitigation is atomicity, pre-signed
  exact gas, direct submission, and not publishing calldata ahead of time. No public
  mempool submission is advised.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (WETH): FEASIBLE, fork-proven.** Aave V3 Arbitrum
   Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`, WETH aToken
   `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8`. Live WETH liquidity at aToken
   **14,853.256590528008278427 WETH** at pin (14,847.89 WETH at fork pin). Premium
   `FLASHLOAN_PREMIUM_TOTAL()=5` bps. Borrow `222,500,208,185,796,917` wei WETH
   (`topup+4 wei`); fee = ceil(borrow*5/10000) = **`111,250,104,092,899` wei WETH**
   (`$0.17148` at $1,541.36); repay `222,611,458,289,889,816` wei; after claim returns
   `223,778,787,554,896,446` wei, net **`1,167,329,265,006,630` wei WETH** (`~$1.799` gross,
   `~$1.73` after target gas; below $5). `test_fresh_exploit_aave_flashloan` PASS.
   Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **107.356680108790724737
   WETH** at pin and `getFlashLoanFeePercentage()=0` (zero fee); feasible, would yield full
   own-capital net `~$1.90` (standard Vault flashLoan interface; not separately fork-tested
   because Aave fork-proof plus exact zero-fee state suffices). Uniswap V3 WETH/USDC 500 pool
   holds 10,378.13 WETH, 0.05% fee — alternative ERC20 flash swap.
2. **Acquisition-only flashloan:** the required traded asset is WETH itself, not a separate
   position token; borrowing exactly `topup+4` WETH is the atomic flashloan above. No
   acquisition of another token is needed (wrap not required under flashloan; repay in WETH).
   Feasible with Aave/Balancer; net after Aave fee ~$1.73, after Balancer ~$1.90.
3. **LP/receipt/PT token flashloan:** not applicable — no LP or receipt token is required;
   the reward token is canonical WETH and directly flashloanable on Arbitrum. Attempting to
   flash-borrow an LP token would add unnecessary swap/redemption steps and fees.
4. **Flashloan + collateralized loop:** not viable/useful. No collateral or leverage is
   needed for a one-shot reward capture; after round advances to 94, `queryRewardInfo(94)`
   current WETH is 1 wei and RT WETH balance 0. A collateralized loop cannot multiply a fixed
   one-time balance.
5. **Cross-chain / non-atomic substitute:** unnecessary because the entire exploit is atomic
   on Arbitrum; own-capital path requires `0.222500208185796917 WETH` (`~$342.95`) which is
   under the $500 budget anyway. No cross-chain borrow is needed.
- **Final determination:** `feasible` via Aave V3 (5 bps, fork-proven) and Balancer V2
  (zero fee, liquidity verified). Flashloan does not make the net reach $5: Aave net
  `~$1.73`, Balancer/own capital net `~$1.90`. `verdict.json`: `flashloan_feasible=true`,
  `flashloan_provider="Aave V3 Arbitrum Pool WETH (Balancer V2 zero-fee alternative)"`,
  `flashloan_fee_usd=0.1715`.

## 5. Minimum capital and loopability

- **Own-capital path:** principal `222,500,208,185,796,913` wei WETH + 4 wei fee =
  `0.222500208185796921 WETH` ≈ **`$342.95`** at `$1,541.3614/WETH`; target L2 gas ~600k gas
  at base fee `20,082,000 wei` = `$0.0186`; ETH→Arbitrum L1 deposit gas `$0.0181`;
  Arbitrum→ETH L1 claim gas `$0.0181`; L2 bridge gas `$0.0046`; plus L1 data fee buffer
  `$0.01` → **all-in minimum capital ~`$343.01`**, below the $500 budget.
- **Flashloan path:** upfront principal `$0`; only gas ~`$0.02–0.05` (plus receiver contract
  deployment), but Aave fee `$0.1715` is repaid from proceeds. Still positive, still <$5.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint is the
  contract's pre-existing WETH balance (`1,278,579,369,099,529` wei) and single stale round 93;
  round advance sets `currentInfoIndex=94`, `userLastClaimIndex=94`, RT WETH balance 0,
  current WETH 1 wei. No repeat until another 3-day interval with new fee-funded pool.
- **Stop condition:** stop after one claim; any second attempt reverts / pays 0. No cumulative
  loop curve.

## 6. Maximum profit and siblings

- **Optimized size:** profit is **fixed** at the pre-existing RT WETH balance
  `1,278,579,369,099,529` wei = `0.001278579369099529 WETH`; increasing size does not help
  because the 4-wei fee plus exact top-up is returned via the pool payout. Choosing another
  token is worse: LINK yields `0.0603433 LINK` (pool `60,343,304,640,714,245` wei vs RT balance
  `354,003,402,850,612,924` wei; fork-proven); WETH `$1.9709` gross beats LINK, which was the
  largest alternative pool. Max live net after all-in costs = **~`$1.90`** (own/Balancer),
  `~$1.73` via Aave. No larger size exists.
- **Sibling table** (full detail `evidence/siblings_dupes.json`):

| Target | Chain | Address | Live liquidity / state | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| LiquiX RT target | Arbitrum | `0x8d6Fd7e2...b51f0` | RT WETH 0.00127858 WETH, stale idx93, next=0 | $1.90 net | LIVE fork-proven | `live_state.json`, `fork_test.log` |
| Optimism RT | Optimism | `0x3f28b470...084Ae` | idx55 stale, round55 WETH current 49.9e12 / next 617.3e12, OP current 103.4e15 / next 918.5e15 | immediate diluted; after 3-day next round ~0.000617 WETH+0.918 OP (<$2) | LIVE stale, not viable | live read in session |
| Polygon RT | Polygon | `0xb8C9f8Ee...C0E00` | idx41 stale, pools ~0 except 1 micro-USDC; next all 0 | ~$0.000001 | LIVE stale, zero | live read in session |
| Other Arbitrum RewardProxy instances | Arbitrum | `0x9f1d...`, `0x5c9b...`, `0xe695...` | idx 2/3/0 legacy; decode rate-limited | UNVERIFIED | UNVERIFIED legacy | partial reads |
| Cross-chain family | OP/Polygon | proxy family | no >$5 verifiable | — | checked | `siblings_dupes.json` |

- **Duplicates/overlap:** `pocs/INDEX.csv` line 138 only EX-137 for LiquiX; no prior
  execution report contains LiquiX/RewardTracker; no overlap found.

## 7. Timing, locks and maturity

- **Gate:** round must be stale (`block.timestamp - lastCalculateTime >= calculateInterval
  = 259200 s`). Already stale by `7,015,591 s` at fresh read; trigger is permissionless via
  public `payTradingFee`/`updateRewardInfo`.
- **Execution window:** now; the only race is another payer using WETH in round 93 before
  your tx (would dilute or advance). WETH next reward is currently zero, so no competing
  WETH payer as of pin.
- **Locks:** none (no `maturity_days`, `maturity_date` empty). Native repatriation adds
  ~6.4-day bridge challenge period only for the returned ETH, not exploit availability.
- **Calendar:** T0 now (preflight/fork) → atomic Arbitrum tx (fee → round 94 → topup →
  claim) → unwrap/swap WETH on Arbitrum → native withdraw or fast bridge → ETH treasury
  after challenge/bridge. No dated lock.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner upgrades implementation or pauses (owner EOA `0x03E4...`) | L | H | Preflight `getCurrentRewardTracker`, codehash; submit immediately; monitor owner tx | Owner can upgrade anytime; no pause function verified but owner privileged |
| Smart contract: round already advanced/diluted by another WETH fee payer | M | H | Preflight `currentInfoIndex==93`, WETH next=0; atomic single tx; private submission | Copycat/front-run can consume opportunity |
| Smart contract: top-up sent but claim reverts (insufficient gas/state change) → WETH top-up stuck | L | M | Exact fork simulation, estimate gas, sequential preflight, abort if state mismatch | No non-owner rescue if step 4 lands and claim fails |
| Market: WETH price falls / exit slippage on WETH→USDC | L | L | Exit via deep Uni V3 fee-100 pool; quote at pin; size tiny | Price move during 6.4-day bridge only if holding ETH; proceeds ~$1.9 |
| Execution: RPC failure, nonce/ordering, wrong chain, key mishandling | M | M | Env-only keys, chain-id check, dry-run, explicit `CONFIRM_BROADCAST=YES`, local simulation | Failed tx gas cost; key theft if env compromised |
| MEV/front-running: sequencer feed copycat | M | M | Atomic sequence, direct sequencer, no public bundle; low profit | Arbitrum has no private Flashbots-style relay verified |
| Bridge: canonical Inbox/Outbox delay or L1 gas spike; fast-bridge contract risk | M | L | Canonical contracts verified; wait 6.4d or small buffered L1 gas; fallback fast bridge | Delay/lock and bridge contract risk; L1 data fee UNVERIFIED |
| Regulatory/legal: WETH/USDC activity, sanctions/KYC if CEX fallback used | L | M | On-chain only, no CEX; self-custody; legal review if size scaled | Jurisdiction restrictions |
| Counterparty/admin: proxy owner upgrades, reward token blacklist/upgrade | L | H | Preflight codehash/implementation; exit quickly | Privileged owner risk non-zero |
| Token behavior: WETH standard but nonstandard fee-on-transfer not present; USDC blacklist on exit pool | L | L | Use canonical WETH, direct wrap/unwrap or Uniswap V3; verify balances | USDC blacklist/upgrade risk if USDC exit |

- **Worst-case loss:** if the top-up is sent but `claimReward()` fails/reverts afterward,
  attacker can lose the `0.2225 WETH` top-up (~$343) plus gas; with flashloan, borrower must
  repay principal+fee from own funds if claim fails. With own-capital key custody/approval,
  worst-case is full principal loss plus gas/bridge (~$343); do not broadcast if preflight
  mismatches. Normal success worst-case is gas/failed tx cost (~$0.02) because top-up and
  claim are sequential and state is verified.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, addresses, abort conditions, explorer/route
  notes), `broadcast/run.sh` (dry-run default, `--broadcast` guarded), `broadcast/submit.sh`
  (guarded wrapper), `broadcast/script/LiquiXExploit.s.sol` (Foundry Script with preflight
  checks, `vm.startBroadcast` only when `CONFIRM_BROADCAST=YES`, env-only `PRIVATE_KEY`),
  `broadcast/unsigned_txs.json` (exact 5-call unsigned sequence), `broadcast/foundry.toml`,
  `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted).
- **Exact commands:**
  - Dry-run: `cd broadcast && export RPC_URL=https://arb1.arbitrum.io/rpc && ./run.sh --dry-run`
    → expected logs `dry_run_round 93`, `dry_run_topup_wei 222500208185796913`,
    `dry_run_net_weth_wei 1278579369099529` (captured in `evidence/broadcast_dryrun.log`).
  - Broadcast (NO-GO, not recommended): `export PRIVATE_KEY=...; export CONFIRM_BROADCAST=YES;
    export RPC_URL=https://arb1.arbitrum.io/rpc; ./submit.sh` (script requires sender holds
    ~0.22250021 ETH + gas on Arbitrum).
- **Preflight checks / abort conditions:** chain id 42161; implementation equals
  `0x3b149...`; `currentInfoIndex()==93`; stale; pool > RT WETH balance; exact top-up/delta;
  any mismatch aborts. `unsigned_txs.json` includes step calldata and expected values.
- **Simulation evidence:** `evidence/fork_test.log` (6 tests PASS at 536385081); dry-run
  script log `evidence/broadcast_dryrun.log` PASS at latest; raw reads `live_state.json`.
- **Private-mempool submission:** no public Flashbots-style relay verified for Arbitrum;
  direct sequencer RPC command in `README.md`; never use public mempool on mainnet L2 without
  explaining front-run risk. Rollback/exit plan: if step 4 lands and claim fails, no rescue;
  stop and do not retry after round 94; if claim succeeds, unwrap/swap and bridge back via
  canonical Outbox or fallback.

## 10. Verdict and reasoning

- **NO-GO / `no_go`** — bug is live and fork-proven, but maximum all-in net now is
  **~$1.90** (own capital / zero-fee Balancer), or **~$1.73** with Aave V3 5 bps flashloan,
  far below the **$5** GO profitability floor. Whereas the dossier reported `+$1.94` at
  WETH $1,518, it did not include gas/bridge round-trip and did not treat the <$5 threshold;
  live exit quote and costs leave ~$1.90.
- **Minimum capital:** ~$343.01 own-capital (principal $342.95 + gas/bridge), fits $500;
  flashloan removes upfront principal (gas ~$0.02–0.05) but adds $0.1715 fee.
- **What would change verdict:** if the pre-existing RT WETH balance were >~`0.0033 WETH`
  (or another token pool >$5 net existed), or if an unclaimed/undrained reward pool with
  larger **existing balance** remained; current `1,278,579,369,099,529` wei caps everything.
  If gas/bridge costs were zero and price >$3,900/WETH, gross would still need >3.3x current
  balance; not present. Sibling Optimism next-round capture is only ~$1–2 after 3-day wait.
- **Residual caveats:** L1 data fee exact component and fast-bridge quotes are UNVERIFIED
  (`evidence/unverified.md`); neither can change <$5 result. No broadcast/sign/transfer was
  performed; all tests were fork/simulation.

## 11. Evidence index

- `evidence/live_state.json` — fresh raw reads at block 536392870 (header, state, code
  hashes, 8-token pools/balances, Chainlink ETH/USD, Uniswap V3 pools/quotes, Aave/Balancer
  liquidity, Ethereum gas).
- `evidence/archive_pin_reads.json` — old dossier pin 535942456 reads via Blast archive
  (header, raw eth_call, queryRewardInfo93, code).
- `evidence/fork_test.log` — full Foundry fork output 6/6 PASS at block 536385081.
- `evidence/LiquiXFork.t.sol` — fork harness (exploit, all-token delta, LINK choice, Aave
  flashloan, negative controls).
- `evidence/broadcast_dryrun.log` — `broadcast/run.sh --dry-run` output proving package works.
- `evidence/calculations.json` — all arithmetic: profit, top-up, exit quotes, gas, bridge,
  flashloan fee, minimum capital, max profit, loopability.
- `evidence/bridge_routes.json` — ETH↔Arbitrum exact contracts/functions/fees/times/fallbacks.
- `evidence/siblings_dupes.json` — sibling table and overlap check.
- `evidence/decompiled_summary.md` — verified proxy/sibling source + implementation decompile
  and fork behavior summary.
- `evidence/unverified.md` — explicit UNVERIFIED items and blockers.
- `broadcast/` — `README.md`, `run.sh`, `submit.sh`, `script/LiquiXExploit.s.sol`,
  `unsigned_txs.json`, `foundry.toml`, `remappings.txt` (vendored `lib/forge-std/` excluded
  from files list).
