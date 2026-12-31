# EX-403 — FemboyDAO — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:14:32Z / Polygon block 99933180 (hash `0xbde0ffe242acb9c83620b552b477e4cd59951afbc841147254a2e0bf65273f19`, timestamp 1798605306 = 2026-12-30T04:35:06Z); Ethereum block 26740880 (hash `0x1b3564f35a261b5a57a7857e57985367f72f5817e6174e6cd7380b02ecd4b6f4`)
**Dossier:** `extractables/conditional/EX-403-femboydao-polygon-fem-sale-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Polygon FemErecter `0x0e71c6F851C03d0a920097c66d704F6cAC0AAe66` still retains five unauthenticated debug setters (`0xc61318bb`, `0xb0f12370`, `0xb9f08d9b`, `0x52a4fa6e`, `0x2c08e91b`) and holds **1.2 POL** in `FAILURE(4)` with `ethClaimed=false` at fresh block 99933180. A fresh fork reproduces the complete governance takeover and drains 1.2 POL (1,096,505 test gas; 956,726 measured call gas; 12 calls). **But gross is only 1.2 POL × $0.053769 = $0.06452**, net after estimated gas (0.341889 POL = $0.01838) is **$0.04614 pre-bridge**, and live Relay cross-chain fees ($0.033953 in + $0.027687 out = $0.06164) make all-in net about **-$0.01550**. The minimum lock is **2.341 days** (19,636 blocks at measured 1.5 s/block = 8.18 h voting + 172,800 s timelock), so it is also not executable now. **Expected net now = $0; max all-in = $0; min on-chain capital = $0.0211.** NO-GO: gross ~77x below the $5 threshold, bridge-negative, time-gated, and minted FEM has no DEX exit.

## 1. Dossier re-derivation against live state

- Protocol: FemboyDAO, Polygon chain id 137. FemErecter `0x0e71c6F851C03d0a920097c66d704F6cAC0AAe66` runtime **3,257 B**, codehash `0x607287b3c6d8abb0fe509e2b2fd8231adbd150af3d675675f524bda11e234635` — unchanged from dossier. Unverified source, non-proxy (no EIP-1967 slot; code read directly). Owner Timelock `0xd61393A01B1327047dde3027DcEa0B33599d81Dd`; `fem()=0x0f539d2d606a88895020De69E6CE32669f7Adcb2`; `devTokenBips=100`; `devAddress=0xb42aFe0D1f0DCDA8354dd898D6B2BFD1e1E5A57b`.
- Live state at Polygon block 99933180 (raw in `evidence/raw_rpc_reads_polygon.json`, parsed in `evidence/live_state_polygon.json`):
  - `eth_getBalance(FemErecter)=1,200,000,000,000,000,000 wei` (1.2 POL); `state()=4` FAILURE; `ethClaimed()=false`; `saleStartTime=1648184015`; `saleEndTime=1649393615`; `saleDuration=1209600`; `spendDeadline=1651985615`; `minimumEthRaised=1199999999999999999`; storage slots 3..7 confirm the same values packed (`slot3=0x623d4acf`, `slot4=0x624fbfcf`, `slot5=0x127500`, `slot6=0x62774ccf`, `slot7=0x10a741a46277ffff`).
  - FEM: totalSupply `1,200,000,000,000,000,000` (1.2 FEM); owner FemErecter; holders `0xb42a...A57b` = 1.0 FEM and `0x7e38...9282` = 0.2 FEM. **Both holders have `delegates()=0x0` and `getVotes()=0`** at pin (dossier did not check this).
  - Governess `0xdEAd...23B1`: proposalThreshold `type(uint256).max` (not activated); votingDelay 1; votingPeriod 19,636; quorumNumerator 4; timelock = Activator `0xFf99...CC7C`; token = FEM.
  - Activator `0xFf99...CC7C`: `fem=FEM`, `governess=0xdEAd...23B1`, `timelockController=0xd613...81Dd`, `femErecter=0x0e71...Ae66`. Timelock `getMinDelay()=172800`; `hasRole(EXECUTOR_ROLE, address(0))=true` (open executor); `hasRole(PROPOSER_ROLE, Governess)=true`; Timelock POL balance 0.
  - Other contracts code present: FEM 8,177 B hash `0x6b79...2e0`; Governess 11,596 B `0x301b...66c7`; Activator 1,004 B `0x2202...1ef1`; Timelock 6,444 B `0xb16d...70a6`; Debug `0xC6aC...4444` 2,451 B `0x4500...3581`; ScuffedFemboysTEST `0x4d43...57Eb` balance 0.04 POL.
- Bug path (re-verified on fresh fork at block 99933180, `evidence/fresh_fork.log`): five Polygon-only raw setters write slots 3 (saleStartTime), 4 (saleEndTime), 5 (saleDuration), 6 (spendDeadline), 7 (minimumEthRaised) with no owner/role check. Because `state()` derives from these + `ethClaimed` + balance:
  1. `0xc61318bb(0)` and `0xb0f12370(now+1 days)` -> state ACTIVE(1).
  2. `deposit{value:0.051 POL}` -> mints 0.051 FEM, contract balance 1.251 POL.
  3. `fem.delegate(attacker)` -> 0.051 votes (checkpoint next block).
  4. `0xb0f12370(1)`, `0x2c08e91b(0)`, `0x52a4fa6e(now+100 days)` -> state FUNDS_PENDING(2).
  5. `activateGoverness()` permissionless -> proposalThreshold = 1% of 1.251 POL = 0.01251 FEM; Governess timelock = Timelock.
  6. `propose([FemErecter],[0],[claimETH(attacker)],"drain")`; roll 2 blocks; `castVote(id,1)` (0.051 > 4% quorum 0.05004 FEM); roll 19,637 blocks -> Succeeded(4); `queue`; warp +172,800+1s; `execute` (Timelock EXECUTOR_ROLE open) -> `claimETH(attacker)` sends full 1.251 POL to attacker and sets `ethClaimed=true`, mints 1% dev 0.01251 FEM to dev.
  Fork result: PASS, fork_block 99933180, initial contract balance 1.2 POL, attacker deposit 0.051 POL, attacker final 2.2 POL (test started with 1.0), net 1.2 POL before gas, measured call gas 956,726.
- Mainnet Ethereum counterpart (fresh block 26740880; `evidence/live_state_ethereum.json` and raw reads): FemErecter `0x914a4bC879567fEcde2dC81F495a5d8d68187671` 3,605 B, codehash `0x9793da17677cbb88df1e4e440a282d9944d26ad6b320f4d49ac7cd80cd0529d8` (matches dossier), balance 0, `state()=3` SUCCESS, `ethClaimed=true`, `devTokenBips=1000`, `minimumEthRaised=25e18`; all five Polygon setter selectors **revert** (`0x`); Timelock `0xf78A...8206` EXECUTOR_ROLE(0)=false, minDelay 172800, balance 0.00000987908546 ETH ($0.0152 at ETH $1541.64 Chainlink); FEM totalSupply 78,409,792.866994006 FEM, Governess threshold 0.78409792866994 FEM; FEM/WETH pairs exist (UniV2 `0xa326...9D5E`, Sushi `0xA674...10cD7`, fresh addresses unchanged; dossier reported only 0.012 FEM liquidity). Mainnet not vulnerable.
- Difference table:

| Item | Dossier (Polygon 99895932 / ETH 26736149) | Live (Polygon 99933180 / ETH 26740880) | Difference / impact |
|---|---|---|---|
| FemErecter code/hash | 3,257 B / `0x6072...4635` | same | unchanged |
| FemErecter balance / state | 1.2 POL / 4 FAILURE | 1.2 POL / 4 FAILURE, ethClaimed false | unchanged, still vulnerable |
| FEM supply / holders votes | 1.2 FEM / not checked | 1.2 FEM; holders delegates=0, getVotes=0 | holders cannot oppose unless they delegate in snapshot block |
| Dossier block time | assumed 2 s/block -> 10.9 h voting | measured 1.5 s/block (380 blocks / 570 s) | voting = 29,454 s = 8.18 h; total 2.341 days not 2.45 |
| Dossier POL price | $0.05508 | $0.053769 (QuickSwap WPOL/USDC.e) | gross $0.0645 vs $0.0661 |
| Dossier net | $0.047176 net after gas, ignoring bridges | $0.04614 pre-bridge; **-$0.01550 all-in after live Relay bridge fees** | dossier ignored cross-chain costs |
| Mainnet setter selectors | all revert | all 5 revert | confirmed |
| Mainnet Timelock executor | not open | false | confirmed |

**Dossier claim found wrong:** (1) block-time assumption 2 s/block overstated voting duration by ~2.7 h; live measured 1.5 s/block. (2) Net profit ignored ETH<->Polygon bridge funding/repatriation; live Relay quotes make all-in net negative. (3) It did not note that existing FEM holders could delegate and vote Against (1.0 FEM > 0.051 For, defeating the proposal under OZ Governor For>Against); mitigation is depositing 1.21 POL to have 1.21 FEM votes > existing 1.2, with deposit returned in payout. The dossier's headline value $0.066 gross is correct but far below $5.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Polygon gas token (POL)**: live Relay quote: 0.001 ETH ($1.54164) -> **27.933289224263428247 POL**, totalImpact **-$0.033953**, ~1 s; 0.01 ETH ($15.4164) -> **284.367790625380786132 POL**, impact -$0.064207, ~1 s. Fallback: Polygon PoS canonical bridge (7-day exit) or CEX (Binance/OKX POL withdraw). Native POL is the gas token.
- **Polygon -> ETH**: Relay 1 POL -> **0.000017005306647393 ETH**, totalImpact **-$0.027687 (-51.32%)**, ~5 s. The fixed fee (~$0.028) dominates small amounts. Fallback: QuickSwap V2 WPOL/USDC.e pair `0xcd353f79d9fade311fc3119b841e1f456b54e858` (live reserves 630,661.0795 WPOL / 33,910.0246 USDC.e => $0.053769/POL) then Relay USDC->ETH or CEX; still fixed fees.
- **Net repatriated value**: gross 1.2 POL = $0.06452; minus gas $0.01838 = $0.04614; minus bridge impact $0.033953 (in) and $0.027687 (out) = **-$0.01550 all-in**. Even if one already held POL and skipped the inbound bridge, net pre-bridge is $0.04614 < $5; with only outbound bridge ~$0.028, net ~$0.018 < $5. No path to make $5.

## 3. Private mempool / front-running

- Polygon PoS has a public Bor mempool. Exact private route: **bloXroute Cloud API `polygon_private_tx`** at `https://api.blxrbdn.com` (Authorization from env; paid/dedicated) or another private/validator RPC. Note: `https://polygon.rpc.blxrbdn.com` (BSC-style Protect endpoint) failed DNS resolution when tested, so do not rely on it without verifying. No Flashbots Protect on Polygon.
- Copycat/front-running: a searcher sees the permissionless setter txs and `deposit`/`propose`; they could replicate the path with their own deposit/proposal. Value at stake is $0.0645 dust; they would need to pay gas and deposit, and your payout address is hard-coded in your queued proposal. The main ordering risk is a 1.0/0.2 FEM holder delegating and voting Against during the snapshot/voting window (currently delegates=0/votes=0). Mitigation: private submission of stage 1/2 and deposit 1.21 POL (>1.2 existing FEM) so even a full Against vote cannot beat 1.21 For; deposit is returned in the 2.41 POL payout. Worst-case stolen value from copycat is bounded by dust; other risk is locked deposit ~$0.021-$0.083.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (POL/WPOL)**: Live lenders on Polygon: Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (runtime 2,400 B, `FLASHLOAN_PREMIUM_TOTAL()=5` bps) and Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **878,089.636140722958495692 WPOL** and 400,507.012938 USDC.e. However an atomic flashloan is **impossible**: the exploit requires a 4% quorum FEM governance vote over `votingPeriod=19,636` blocks plus `Timelock` minDelay `172800` s (48 h). The 0.051-1.21 POL deposit is locked in FemErecter until `claimETH` ~2.34 days later; no same-block repayment is possible. Any flashloan of 0.051 POL for the deposit would default. Even ignoring time, the entire gross is $0.0645 dust.
2. **Acquisition-only flashloan**: Could borrow 0.051 POL/WPOL on Balancer (0% fee) or Aave (5 bps) and deposit, but cannot repay within the block; non-atomic 2.34-day lock makes any atomic loan impossible. If treated as a 2.34-day loan, fee 0 on Balancer but no atomic repayment path; best non-atomic funding is own capital (0.392 POL / $0.021 = dust) or bridge.
3. **LP/receipt/PT token flashloan**: No receipt/LP/PT token is needed; FEM is minted by `deposit`, not purchased. FEM itself has no DEX market (see siblings); flashloaning FEM would not help and none exists. Not applicable.
4. **Flashloan + collateralized loop**: No profitable loop; the treasury drains once (`ethClaimed=true`), single-shot. Borrowing 0.392 POL against collateral for 2.34 days adds cost with no scalability.
5. **Cross-chain/non-atomic variant**: This is inherently non-atomic across blocks/days. Best non-atomic funding: bridge ETH->Polygon via Relay (0.001 ETH -> 27.93 POL, fee $0.034) or use existing POL; capital needed only 0.392 POL ($0.021) on Polygon. No flashloan can bridge the governance lock.
6. **Final determination: impossible (non-atomic across 2.34 days / multi-block voting + timelock), and unnecessary (capital dust $0.021-$0.083 << $500)**. Providers verified live but cannot repay atomically. `flashloan_feasible=false`; fee $0.

## 5. Minimum capital and loopability

- All-in minimum on Polygon (default deposit 0.051 POL): deposit 0.051 POL ($0.00274) + est gas 1,238,726 (956,726 call gas + 12×21,000 intrinsic = 252,000 + ~30,000 calldata) × 276.0001 gwei = 0.341889 POL ($0.01838) = **0.392889 POL = $0.02113** on-chain. If funding from ETH treasury, live Relay min quote 0.001 ETH = $1.5416 yields 27.93 POL (still under $500, mostly recoverable as POL but repatriation fixed fee). Whale-proof variant deposit 1.21 POL -> on-chain capital 1.5519 POL = $0.0834, still <$500. All-in from ETH with bridge fees ~$0.021+$0.034 = $0.055 (<$500) but net negative.
- Loopability: **not loopable**. After `claimETH`, `ethClaimed=true`, FemErecter balance 0, and total FEM supply increased; there is only one 1.2 POL treasury. No epoch/reward/compounding. Deposit is locked ~2.34 days; principal is returned in the payout, so profit is fixed at 1.2 POL gross once. Cumulative net never reaches $5 at any horizon (max gross $0.0645).

## 6. Maximum profit and siblings

- Optimized size/live state: full drain of the 1.2 POL treasury (no partial strategy improves value; claiming full balance is the only function call). Gross **1.2 POL = $0.06452**; net after gas **0.858111 POL = $0.04614**; all-in after live bridge fees **-$0.01550**; all-in realizable max **$0**.
- Cap: FemErecter balance 1.2 POL; no other value in family. FEM minted 0.051 (or 1.21) has no DEX market.
- Siblings/overlap table (full data `evidence/siblings_and_overlap.json`):

| Target | Chain | Address | Value / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---|---|
| FemErecter (primary) | Polygon | `0x0e71...Ae66` | 1.2 POL = $0.0645; fresh fork drains 1.2 POL | gross $0.0645; net pre-bridge $0.0461; all-in negative | live bug, dust <$5 |
| FEM token | Polygon | `0x0f53...dCB2` | 1.2 FEM supply; no QuickSwap V2/Sushi V2/Uni V3 pairs (getPair/getPool=0) | $0 realizable; no exit | live; newly minted FEM unsellable |
| ScuffedFemboysTEST | Polygon | `0x4d43...57Eb` | 0.04 POL ($0.00215) | $0 (withdrawETH fixed to saleReceiver, dossier fork) | not extractable |
| FemErecter mainnet | Ethereum | `0x914a...7671` | 0 ETH; state SUCCESS(3), claimed=true; 5 setters revert | $0 | not vulnerable |
| Timelock mainnet | Ethereum | `0xf78A...8206` | 0.000009879 ETH ($0.0152); executor zero=false | role-gated dust | no permissionless path |
| Timelock Polygon | Polygon | `0xd613...81Dd` | 0 POL | $0 | only executes queued proposals |

- Overlap/duplicate check: `pocs/INDEX.csv` (416 rows) contains only EX-403 for FemboyDAO/FemErecter; grep over existing `execution-campaign/reports/*/REPORT.md` found 0 prior reports for this target; no overlap with EX-400/401 (Keys/EX-51), EX-371/EX-150, or other dossiers. Dossier mentions no prior EX number; this is the sole FemboyDAO dossier.

## 7. Timing, locks and maturity

- Gate: none privileged. Any unprivileged EOA can call the five raw setters, `deposit`, `activateGoverness`, `propose`. But governance itself imposes a **time lock**: votingDelay=1 block, votingPeriod=19,636 blocks, timelock minDelay=172,800 s.
- Live Polygon block time measured from fresh blocks 99932800 -> 99933180: 380 blocks / 570 s = **1.5 s/block** (Block 99933000 vs 99933180: 180 blocks / 270 s = 1.5 s). Thus voting = 29,454 s = **8.18 h** (dossier assumed 2 s/block -> 10.9 h); plus 48 h timelock; plus ~1.5 s delay = **202,255.5 s = 2.3409 days**.
- Dated calendar (assumes T0 = 2026-12-30T05:30:00Z; start immediately):
  - T0 2026-12-30T05:30Z: Stage 1 setters + deposit (0.051 POL or 1.21 POL) + delegate; Stage 2 after snapshot (>=2 blocks) activate + propose.
  - 2026-12-30T05:35Z (approx): castVote For.
  - **2026-12-30T13:40:55Z**: votingPeriod ends (T0 + 29,454 s + 1 block); queue proposal.
  - **2027-01-01T13:40:55Z**: timelock expires (T0 + 202,255.5 s = 2.3409 days); execute claimETH -> payout to attacker; exit POL via QuickSwap/Relay same day.
- Ways to shorten: none; no pause/shortcut. Secondary market for FEM nonexistent. Smaller deposit shortens nothing (vote period fixed). Maturity date field: `2027-01-01T13:40:55Z`; maturity_days 2.34.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (hidden guard/revert) | M | M | Fresh fork at 99933180 reproduces entire path; codehash/size/balance/state preflight; abort on mismatch | L — path fork-PASS |
| Market (POL price collapse/rise; exit depth) | H | H | Live QuickSwap reserves read; POL $0.05377; even at 10x price gross <$1 | H — dust dominates verdict |
| Execution (gas/RPC/nonce/key) | M | L | Dry-run default, env-only key, per-stage preflight, gas 276 gwei; stop if state mismatch | L |
| MEV/front-running (copycat replicates; holder opposes) | M | M | Private polygon_private_tx / private RPC; deposit 1.21 POL > 1.2 existing FEM; beneficiary hard-coded in proposal | M — whale could still race if deposit default |
| Bridge (fee/delay/bridge failure) | H | H | Live Relay quotes; fallback QuickSwap WPOL/USDC.e + CEX; fixed fee $0.06 > gross | H — all-in negative |
| Regulatory/legal (sanctions/governance terms) | L | L | Permissionless on-chain calls; no KYC gate; comply laws/ToS | L |
| Counterparty/admin (owner pause/cancel/upgrade) | L | M | No upgrade path; owner is Timelock without pause; Governess no guardian observed; proposer-only cancel; execute open to zero | L |
| Token behavior (FEM delegate checkpoint, quorum math) | M | M | Delegated votes checkpoint next block; quorum 4% of final supply; deposit chosen >=0.051, 1.21 whale-proof | L — stage timing enforced by script |
| Time lock / capital lock (2.34 days) | H | M | Dated calendar; deposit returned at claim; capital $0.021-$0.083 only | M — opportunity cost |
| Accounting false positive (ignoring bridge/gas, FEM value) | H | H | Corrected gross $0.0645; FEM DEX pairs all zero; bridge fees subtracted; max all-in $0 | H — dossier corrected |

- **Worst-case loss**: deposit 0.051 POL ($0.00274) or 1.21 POL ($0.0651) locked forever if governance proposal fails/whale defeats + all stage gas 0.3419 POL ($0.0184 on-chain; ~$0.05 if gas spikes 2-3x) + bridge fee ~$0.034 (and return fee ~$0.028) = **~$0.083 at default, ~$0.145 whale-proof, or ~$0.20 if all stages run and proposal fails at 600 gwei / bridge roundtrip**. No leverage; worst-case is fully bounded.

## 9. Execution package

- Files: `broadcast/script/FemboyDaoExploitDemo.s.sol` (preflight + STAGE=1..5 guarded broadcaster; raw setters, deposit/delegate, activate/propose, castVote, queue, execute), `broadcast/foundry.toml`, `broadcast/run.sh` (preflight + dry-run default), `broadcast/submit.sh` (confirm+key+stage gate), `broadcast/tx_unsigned.json` (unsigned calldata templates per stage, placeholder beneficiary; not signed), `broadcast/README.md`, `evidence/broadcast_dryrun.log`.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-403-femboydao-polygon-fem-sale-drain/broadcast
  export RPC_URL="https://polygon.gateway.tenderly.co"   # public preflight; private route for broadcast
  bash run.sh                                             # dry-run simulation only
  export PRIVATE_KEY="<env>"                              # never commit/echo
  STAGE=1 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
  # then STAGE=2 after >=2 blocks; STAGE=3 when Active; STAGE=4 after 19636 blocks;
  # STAGE=5 after 172800s timelock. Optional DEPOSIT_WEI=1210000000000000000 whale-proof.
  ```
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `STAGE`, `DEPOSIT_WEI`.
- Preflight checks: chain id 137; FemErecter size 3,257 B and codehash `0x6072...4635`; balance 1.2 POL; state 4; ethClaimed false; owner Timelock; FEM supply 1.2e18 and owner FemErecter; Governess timelock Activator; Timelock EXECUTOR_ROLE(0) true; proposal state matches stage; deposit in [0.050000001,2] POL. Abort on any change.
- Expected dry-run output in `evidence/broadcast_dryrun.log`: `Preflight OK: chain=137 FemErecter=0x0e71...Ae66 size=3257 codehash=0x6072...4635 balanceWei=1200000000000000000 state=4(FAILURE) ethClaimed=false gasPriceWei=...` then `DRY_RUN: preflight OK... VERDICT NO-GO ... maturity 2.34d.`
- Private-mempool submission: bloXroute Cloud API `polygon_private_tx` (`https://api.blxrbdn.com`, Authorization from env) or private/validator RPC; do not use public Bor mempool if avoidable.
- Rollback/exit: stages are irreversible; if stage 2/3 fails or proposal defeated, deposit stays locked in FemErecter (no withdraw/pause) and gas is spent; worst-case bounded above. If stage 5 lands, `claimETH(attacker)` transfers full 1.251+ POL to attacker atomically; exit via QuickSwap POL/USDC.e or Relay POL->ETH (dust). Do not broadcast for profit.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**. Decisive verified blockers: (1) gross extractable is only **1.2 POL = $0.06452**, ~77x below the $5 GO threshold; no loop/time accrual exists; (2) net after gas is $0.04614 pre-bridge; live Relay bridge funding+repatriation fees alone are $0.06164, making **all-in net ~-$0.01550**; (3) minimum lock is **2.3409 days** (voting 8.18h at measured 1.5s/block + timelock 48h) so not executable now and maturity 2027-01-01T13:40:55Z; (4) minted FEM has no DEX market (`getPair/getPool=0` on QuickSwap, Sushi, Uniswap V3 all fee tiers) and existing holders have 0 delegated votes but could delegate and oppose unless deposit >=1.21 POL; (5) mainnet counterpart is immutable SUCCESS/claimed with 0 balance and all 5 selectors revert; other family balances are dust/non-extractable. What would flip: POL price rising ~77x (to >$4.17) with same 1.2 POL treasury, or a new FEM market and larger treasury — not present. Residual caveat: FemErecter bytecode is unverified (decompilation/path proven on fork); off-chain frontend not audited; bridge quotes are API quotes.

## 11. Evidence index

- `evidence/raw_rpc_reads_polygon.json` — raw JSON-RPC calls/responses at Polygon block 99933180 (codehash/size, balance, storage slots, 20+ eth_calls, lenders, DEX pairs).
- `evidence/raw_rpc_reads_ethereum.json` — raw mainnet reads at block 26740880 (FemErecter, setters reverts, FEM, Governess, Timelock, Chainlink ETH/USD, DEX pairs).
- `evidence/live_state_polygon.json`, `evidence/live_state_ethereum.json` — parsed live state, market prices, timing, lenders, dossier comparison.
- `evidence/fresh_fork.log` — fresh fork at block 99933180: `test_pinned_state`, `test_exploit_unauthenticated_setters_governance_drain` PASS, net 1.2 POL, measured 956,726 call gas.
- `evidence/siblings_and_overlap.json` — family targets/values, FEM market absence, overlap check.
- `evidence/calculations.json` + `evidence/calculations.md` — exact gross/gas/bridge/timing arithmetic.
- `evidence/bridge_quotes.json` — raw live Relay quotes ETH->Polygon and Polygon->ETH.
- `evidence/negative_controls.json` — fresh fork results, mainnet setter reverts, FEM market zero, atomic flashloan impossibility, cross-chain net, governance opposition risk.
- `evidence/broadcast_dryrun.log` — dry-run of broadcast package at fresh state; no tx sent.
- **UNVERIFIED:** FemErecter source is unverified (behaviour proven by deployment bytecode + fork + storage slots; exact source not recovered); Timelock/Governess sources not independently verified on-chain beyond interface reads; EVM exit liquidity for large POL not tested (irrelevant at 1.2 POL); Relay quotes are off-chain API observations. None of these block the NO-GO (gross $0.0645 < $5 is decisive by itself).
