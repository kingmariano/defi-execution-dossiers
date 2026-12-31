# EX-31 — Igra Attestation — Igra

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:02:47Z / Igra block `24820595`
**Dossier:** `extractables/conditional/EX-31-igra-attestation-penalize-missed-inactive-window.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Bug is real: verified Challenger facet `0x3aF8...` checks only current `_isActiveAttester(attester)` and never that the attester was Active at the challenged `l2BlockNumber` (age 257..512), so a PendingExit/PendingActivation attester that becomes Active can be penalized for a missed window (`penalizeMissed`) and the challenger receives `floor(floor(stake/11520)/2)` in IGRA.
- The bug was already exploited live on-chain: tx `0x8408...` at Igra block `23686758` (10 blocks after victim `0x80a6...` cancelled PendingExit at `23686748`) paid challenger `0x97efb8...` **579.294693625795684807 IGRA** and recorded a **1,158.589387251591369614 IGRA** penalty. Live victim `penalties` still reflect that delta.
- At the live pin `24820595` there is **no eligible victim**: 0 `AttesterTreeUpdated`/activation/exit events in the 40,772-block scan after the dossier pin, and all 11 Active attesters have `exitCooldownStartBlock = 0`. The trigger is attester-only (`activate`, `cancelExitRequest`, and `increaseStake` cancel only for `msg.sender == attester`); it cannot be manufactured permissionlessly.
- Even if every staked wei (117,120,198.284597 IGRA) were penalized once with zero costs, the total reward cap is 5,083.341939 IGRA × $0.000914536 = **$4.6489 < $5**. Expected net now is **$0**; max single pending victim is $1.19 gross; historical-scale reward is ~$0.53 gross.
- **NO-GO:** timing/victim-gated trigger + dust profit below the $5 threshold. An incumbent bot (`0x97efb8...`) already captured the only historical transition and is still active.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Igra Attestation / Igra Mainnet (chain ID `38833`, native gas iKAS, IGRA ERC20).
- **Pinned live state:** block `24820595` (`2026-12-22T00:02:47Z`, hash `0xb1474a023cd06e4a79f197f3ac103b913d88a9e009d8bd56e65c5deb421e825e`), obtained via public Igra RPC (`eth_getBlockByNumber`, `eth_call`, `eth_getCode`, `eth_getLogs`). Exact raw responses: `evidence/live_state.json`.
- **Core addresses:** Diamond proxy `0xc24Df70E408739aeF6bF594fd41db4632dF49188` (268-byte proxy, runtime hash `0xe69368...a49e`, same at dossier pin 24779823); active Challenger facet `0x3aF8676BAC6b37382848c7b0e9443e67B625C65D` (13,117 bytes, hash `0x1f8ec26839e7663ad450e06580465b3936e1f1a58847eb87d37503c15ac81c97`, unchanged 24779823→24820595); IGRA `0x093d77d397F8acCbaee0820345E9E700B1233cD1`; L2Oracle `0x7c8edd6eB8959cCcDA63D7A3e956Bb9C00BaD67c`.
- **Missing check in deployed code:** `Challenger.penalizeMissed` (selector `0xd93606ef`) performs `_isActiveAttester(attester)` at the current block only, `requireWithinPenaltyWindow()` (age 257..512), `_enforcePenaltyCooldown`, selection/ISC verification, `_isAttested == false`, then `_applyPenalty` with `stakedAmount * 1 / 11520` and pays half to the challenger from Diamond IGRA balance. No historical status check. Verified source excerpt: `evidence/source_hashes_and_excerpts.md`.
- **Live state read (pinned 24820595):**
  - owner = Governance `0xB3300fcC2F3EF3DeCdF8B1f710c21666f33Cbf18`
  - `getTotalStakedAmount = 117,120,198.284596995307515150 IGRA`
  - `getTotalEffectiveStake = 116,543,530.910785432669220147 IGRA`
  - `getTotalStats`: penalties `576,667.373811562638295003 IGRA`, slashes `0`, score `79,113,668,790`, gasRefunded `1,326,031.270888 iKAS`
  - Diamond IGRA balance = `116,543,977.340225145627499227 IGRA` (surplus over effective stake `446.429439712958279080 IGRA`; solvent; note dossier pin had exact equality, so the dossier's accounting invariant has drifted slightly but is not an insolvency)
  - Diamond native balance = `7,397.864517172868586282 iKAS`
  - Controller `0xF4BF...`: accrued `9,659,712.900320762369596471`, released `8,851,278.088070910899882871`, claimable `808,434.812249851469713600`, balance `14,848,721.911929089100117129 IGRA`
  - 43 registered attesters at pin: 11 Active (67,051,907.228550 IGRA), 11 PendingActivation (45,665,939.904133 IGRA), 6 PendingExit (4,402,351.151914 IGRA), 15 Removed. Detail: `evidence/registered_attesters_live.json`.
- **Is the bug still present / path reachable?** Yes, code unchanged and call path exists, but **no eligible victim exists at pin**. Full lifecycle scan `0..24820595` (`evidence/lifecycle_summary.json`): 309 `AttesterTreeUpdated`, 43 registrations, 122 ExitRequested, 104 ExitCancelled, 25 Activated; last lifecycle status change was block `24047103` (Removed), last Active transition was `23686748` (the historical victim). In `24779824..24820595` (40,772 blocks): **0** TreeUpdated/Activated/ExitRequested/ExitCancelled/Registered; only **3** ordinary Penalized events (challenger `0x97efb8...`, active victims `0xed9b...` and `0x4145...`; all active-status missed attestations).
- **Prior on-chain exploitation (missed by dossier):** tx `0x84081938361693ccb70c69222bb51d4338b9fc7af714f8e6ab5bd992a61f1f61`, block `23686758`, from `0x97efb8a5af10900d0705a41d5bdfd91b4d60901b`, called `penalizeMissed(0x80a6..., l2BlockNumber=23686499, nextWindowDaaScore=612865629, daaScoreDelta=12)`, emitting `Penalized` with penalty `1,158,589,387,251,591,369,614 wei` and challenger reward `579,294,693,625,795,684,807 wei`. This is a different selected window than the dossier's fork example (`23686253 / 612863044 / 8`) but both lie in the victim's PendingExit span `[23653573, 23686748]`. Raw tx/receipt: `evidence/historical_tx_23686758.json`.
- **Live reverts:** old historical window now reverts `PenaltyWindowExpired()` (`0xdedf0736`); PendingExit attester penalization reverts `AttesterNotActive()` (`0x4a717dae`); attacker `cancelExitRequest()` reverts `NoExitPending()` (`0xf9fb990b`); attacker `activate()` reverts `ActivationDelayNotPassed()` (`0xf57f3760`).
- **Post-pin recheck:** latest Igra block `24822766` (`2026-12-22T00:40:47Z`) has 0 lifecycle/penalty logs since pin; total staked/effective unchanged (`evidence/post_pin_recheck.txt`). Still no eligible victim.

### Difference table (dossier vs live pin)
| Item | Dossier claim (pin 24779823 / historical 23686749) | Live observation (pin 24820595) | Difference / assessment |
|---|---|---|---|
| Diamond code hash | EIP-2535 proxy, code size 268 | `0xe69368...a49e`, size 268 | unchanged |
| Challenger facet code hash | verified source, no hash given | `0x1f8ec2...1c97`; unchanged from 24779823 | unchanged; bug still present |
| Total staked IGRA | 116,302,577.560145046469456600 | 117,120,198.284596995307515150 | +817,620.724451948837239550 |
| Total effective IGRA | 115,729,690.493245621624351269 | 116,543,530.910785432669220147 | +813,840.417539811044868878 |
| Total penalties IGRA | 572,887.066899424845105331 | 576,667.373811562638295003 | +3,780.306912137793189672 |
| Diamond IGRA balance | 115,729,690.493245621624351269 (= effective) | 116,543,977.340225145627499227 (= effective + 446.429439712958279080) | surplus appeared; still solvent |
| Diamond native iKAS | 7,079.960851736167809263 | 7,397.864517172868586282 | +317.903665436700777019 |
| Historical victim state | PendingExit at 23686747; Active at 23686748; fork exploit at 23686749 | Active (reg 14099212, exitStart 0); staked 14,288,317.247382645; penalties 63,892.534355815285883405; slashes 0 | Active; penalties include on-chain exploit +1,158.589387251591369614 at block 23686758 |
| Trigger transition after 24779823 | none in 24770000..24779823 | 0 AttesterTreeUpdated/Activate/ExitRequested/ExitCancelled in 24779824..24820595 (40,772 blocks); 3 normal Penalized | still no trigger; 12.6h further elapsed |
| IGRA / iKAS price | IGRA ~$0.0009407; iKAS ~$0.0211 | IGRA $0.000914536 (DefiLlama, ts 1797898086); iKAS $0.02091733 (explorer stats) | IGRA -2.8%, iKAS -0.9% |
| Historical refund/reward | 579.2947 IGRA ≈ $0.545; gas 120–180k | actual on-chain tx gasUsed 204,478 @ 1.5e12 wei = 0.306717 iKAS ($0.0064); reward $0.5298 at live price | gas higher, USD lower; still dust |
| Prior exploitation | not reported (fork only) | actual on-chain exploit tx 0x8408... at block 23686758 | dossier missed prior on-chain execution |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Igra (working capital):**
  1. **Hyperlane warp routes** (Ethereum domain 1 → Igra domain 38833, per Igra docs): USDC via Ethereum router `0xC3f8B34587EB403FC30a161d6A35cB724A3b273E` → Igra router `0xA5b8BF902b2844dA17d4506cc827F7F1681735E7`; WETH via Ethereum `0x4eB3afF1A39a6477CA84b01B8e26B0f7aEEAE9D2` → Igra `0x69790024D44504F05973E127197E6df17e283859`; 0.1% token fee (observed quote: 530,000 → 530,530 micro-USDC) + `quoteGasPayment(1)` = **4.524560555519574 iKAS** (≈$0.0946 at pin), ~2–5 min, 6/9 Ethereum validator threshold. Raw live quotes: `evidence/bridge_and_prices.json`.
  2. **Gas token iKAS acquisition:** native iKAS has no CEX listing (Igra publicly shelved CEX listing Nov 2026); bridge KAS 1:1 from Kaspa L1 via Entry transaction to `kaspa:ppvnxxzm0rr37zpnwux2f2ntvfpr4uqdpm7zsvsztg3en92r7gs0wkmr72q9n` with tx-id prefix `97b1`, ~1 min. Public docs disagree on minimum: KAT Bridge UI says **min 10 KAS (~$0.209)**; Igra protocol skill docs list `IGRA_ENTRY_MIN_AMOUNT = 100 KAS (~$2.09)`. Treat as **UNVERIFIED exact minimum**; budget worst-case 100 KAS. The value is not burned; unused iKAS can be swapped to USDC on Igra and bridged out.
  3. Fallback: CEX ETH→KAS withdrawal to Kaspa then Entry; or synthetic iKAS on Ethereum (router `0xb76Eaa8b8779f377248D1E9ca78550B156F5F7FB`) — no observed DEX liquidity, so not practical. Hyperlane USDC/WETH alone does NOT deliver gas, so a small iKAS balance is still required.
- **Igra → ETH (profit):**
  1. Swap IGRA → WiKAS on Zealous Swap pool `0xe3ec97320ab56f7d4401ba3a5e99ae1a118c25b8` (reserves at pin: 13,265,223.222 IGRA + 579,776.292 WiKAS ≈ $24,259 TVL; Uniswap-V2 style 0.3% fee; even max 5,083 IGRA is 0.038% of reserves, negligible impact). Then WiKAS → USDC on pool `0x7826f5421c324590b1c21d22231c48ad059cbe45` (reserves 61,594.411 WiKAS + 1,281.68 USDC ≈ $2,571 TVL; max $4.65 is ~0.36% of pool, low impact), unwrap/keep iKAS for Hyperlane gas.
  2. Bridge USDC via Hyperlane Igra router `0xA5b8...` → Ethereum router `0xC3f8...`: 0.1% token fee + 4.5246 iKAS native fee (≈$0.0946), ~2–5 min. Pause/registry hooks exist (PausableHook/pause controller `0xDd13...`; IgraRegistryHook; incident registry `0x72fc...`).
  3. **KasExitBridge `0x4bb88C213d3eD9dc4bae694f1bc1bF745903b2d0`** (live `getConfig()`): min exit **10,000 KAS (~$209)**, max 250,000 KAS, fee 0, throttle 25 exits / 1,000,000 KAS per 86,400 blocks; Kaspa release is manual multi-sig guardians, 48–72h, no guaranteed SLA. **Not economic for these rewards.** (Search snippets quoting 1,000–50,000 KAS are stale; live `getConfig()` is authoritative.)
  4. Fallback: keep IGRA/WiKAS and wait for larger accumulation, or sell IGRA→ZEAL→WIKAS? ZEAL pool only $0.5k depth; ignore. No CEX listing.
- **Net repatriated value:** for one historical-scale reward 579.2947 IGRA ($0.5298 gross), after 0.3% swap + USDC pool slip + 4.5246 iKAS Hyperlane fee ($0.0946) + Igra/Ethereum gas (~$0.02), net is ≈ **$0.40**; entry/gas setup can consume most of that unless iKAS is reused/left-over value recovered via a second exit. For the theoretical max $4.6489 gross, net after ~$0.11–$0.15 exit costs is ≈$4.40–$4.45, still <$5. The reward asset is therefore repatriable but only at a meaningful fixed cost and only if the victim transition occurs.

## 3. Private mempool / front-running

- **Igra:** no persistent public mempool, no builder auction, no Flashbots-style private RPC (Igra docs “MEV on Igra”: ordering flows through Kaspa L1 observation/tx submissions; no centralized sequencer/preconfer; sandwich/frontrun materially harder). Use own/trusted RPC or direct submission; there is no “private mempool command” to name because none exists.
- **Copycat / race:** the bottleneck is not sandwitching but the victim's transition transaction. The incumbent challenger `0x97efb8a5af10900d0705a41d5bdfd91b4d60901b` called the historical exploit **10 blocks** after the victim's `ExitCancelled` and is still active (3 live penalties in the last 40,772 blocks). A public activation/cancel will be spotted by this bot; residual risk of losing the race is HIGH. Mitigation is monitoring the lifecycle events (`AttesterTreeUpdated` status 1 / `ExitCancelled` / `Activated`) and submitting a pre-signed, pre-simulated call immediately; no way to guarantee first inclusion.
- **Not a victim-free MEV opportunity:** the challenger cannot force status transitions, so there is no copyable pending exploit tx except at the moment of a third-party transition.

## 4. Flashloan feasibility

- **Not needed (capital is dust):** the only working capital is gas; reward is paid in the same transaction from the Diamond's IGRA balance (`IGRA_TOKEN.sendIgraOrRevert(msg.sender, reward)`). There is no principal at risk beyond gas.
- **Hypotheses tested:**
  - Atomic flashloan of IGRA/asset: **unnecessary**; no principal required. If one wanted one, Aave V3/Balancer etc. on Igra are not evidenced as deployed; no lender needed.
  - Acquisition-only flashloan (flash-buy IGRA/stake): **not needed and harmful** (minStake 400,000 IGRA ≈ $366, activation delay 7,200 blocks ≈2.2h, self-penalty net negative).
  - LP/receipt/PT token flashloan: **not applicable**; reward comes from Diamond principal balance, not AMM/LP.
  - Collateralized loop: **not possible/not economic**; no borrow market for IGRA shown; stakes are locked and self-penalty loses half.
  - Non-atomic / cross-chain: **not needed**; `penalizeMissed` is a single call.
- **Verdict:** `flashloan_feasible = false` (not required, capital dust). The constraint is trigger + race, not liquidity.

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - If iKAS already held: gas only ≈ 204,478 gas × 1e12 wei = **0.204478 iKAS ≈ $0.0043** (historical tx was 204,478 gas; conservative 150k estimate $0.0031).
  - From ETH treasury with no iKAS: native entry minimum (10 KAS ≈ $0.21 per KAT UI, or 100 KAS ≈ $2.09 per protocol docs — **UNVERIFIED exact minimum**) plus gas/swap/slippage; **≈$0.25–$2.15 all-in capital**, far below $500. The capital is mostly recoverable as iKAS/USDC after swaps; the burn cost is gas + Hyperlane fee (~$0.10) + swap fees.
  - Does it fit $500? **Yes** (margin >200×). The verdict is not capital-gated.
- **Loopability:** **none.** Trigger requires a victim status transition; no permissionless manufacture. Self-triggering by registering/staking own attester and canceling exit loses ~50% of the self-penalty plus lock/gas (negative EV). Cooldown 2,700 blocks (~50 min at 1.111s/block) limits to one penalty per victim per 2,700 blocks; and a given inactive window leaves eligibility after ~512 blocks (~9.5 min). Number of live loops = **0**; cumulative profit now = **$0**. Multiple victims would each need their own external transition; 28 transitions would be needed to capture one penalty each from all 43 registered attesters, and even that theoretical aggregate is $4.6489 gross < $5.

## 6. Maximum profit and siblings

- **Optimized size:** reward is fixed by victim stake: `floor(floor(stakedAmount/11520)/2)`; no trade-size optimization. If trigger happens, you always claim the one available selected missed window per victim/transition.
- **Live max single-pending-victim:** `0x8337...` (PendingActivation, 30,008,197.104133 IGRA) → 1,302.439110 IGRA = **$1.1911 gross** before gas/exit. Largest Active `0x4145...` (27,113,068.533941 IGRA) would yield $1.0762 gross only after it requests and cancels exit. Historical victim now (if it transitioned) $0.5672.
- **Live theoretical aggregate cap (all 117,120,198.284597 IGRA staked, one penalty each, zero costs):** 5,083.341939 IGRA = **$4.6489 < $5**. With realistic exit costs (~$0.11–$0.15) net is ≤ ~$4.45. **Arithmetic in `evidence/calculations.md`.** Verdict fields: `expected_profit_now_usd=0` (no eligible victim now), `max_profit_usd=4.45` (theoretical all-in net upper bound after exit fees; zero-cost gross aggregate cap $4.6489).
- **Liquidity cap:** IGRA/WiKAS pool ~$24.3k TVL; max $4.65 sale is 0.038% of IGRA reserves so no liquidity cap. The cap is the $5 threshold and the total stake.
- **Sibling table:**

| Target | Chain | Address | Live balance / stake | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Igra Attestation Diamond (same bug, any attester) | Igra 38833 | `0xc24D...9188` | 117,120,198.285 IGRA total stake; 6 PendingExit (4.40M), 11 PendingActivation (45.67M) | single-transition max $1.19; aggregate cap $4.65 | live bug, **no eligible transition now**; incumbent bot raced prior event | live_state/lifecycle/registered evidence |
| Historical victim `0x80a6...` | Igra | `0x80a6...e814` | 14,288,317.247 IGRA | $0.567 gross if transitioned | Active, exitStart 0; not eligible | live_state.json |
| Other Igra facets / old leaked facets | Igra | 0x481F/0xbc8FD7/0x5bEF/0xe01A/0xa42B/0x8524/0x0512 | 0 IGRA / 0 native (dossier wave-9 registry) | $0 | no value, inactive | dossier evidence / unverified live zero (not re-audited) |
| Cross-chain Igra deployments | other chains | none found | — | $0 | no sibling deployment | docs/address registry, duplicate check |
| Other EX targets | — | — | — | — | no duplicate/overlap in extractables/pocs/INDEX.csv | `evidence/duplicate_sibling_check.md` |

## 7. Timing, locks and maturity

- **Gate:** an attester that is currently PendingActivation (11 addresses, 45.67M IGRA) must call `activate()` (or auto-activate via first attestation after activation delay), or a PendingExit attester (6 addresses, 4.40M IGRA) must call `cancelExitRequest()`/`increaseStake` itself and become Active. There is no third-party trigger. For a victim with ≥512 blocks of inactive status, expected selected-missed windows ≈512/32 = 16 (historical had a usable selected window immediately); if inactive <257 blocks, may have none.
- **Next occurrence:** cannot be predicted from state; **0 transitions in the last 40,772 blocks (~12.6 h)** and no Active transition since block 23686748 (~1.14M blocks ago, months). No on-chain keeper can force it. The DAO could patch the Challenger facet (owner = Governance timelock), which would kill the bug; no patch observed at pin (facet hash unchanged).
- **Lock >24h:** no lock on the reward once earned (same-tx payout). The historical PendingExit cooldown is 8,200 blocks (~2.53h); activation delay 7,200 blocks (~2.22h); neither >24h and neither is attacker-controlled. Cross-chain KasExitBridge would be 48–72h manual, but we use Hyperlane (2–5 min).
- **Dated calendar:** T0 = now (pin 24820595, 2026-12-22T00:02Z) → watch `AttesterTreeUpdated(...,1)`/`ExitCancelled`/`AttesterActivated` events continuously → T1 = external transition (unknown date; none in prior 12.6h) → within same/next block identify selected missed `l2BlockNumber` in `[block-512, block-257]`, `nextWindowDaaScore`, `daaScoreDelta` → T1 + 0..9.5 min submit `penalizeMissed` before incumbent bot / before window ages out → same tx reward paid in IGRA → T+5–10 min swap IGRA→WiKAS→USDC and dispatch Hyperlane to Ethereum → T+~15 min ETH arrival (plus Ethereum swap gas). If no transition by the time DAO patches, expire.
- **Ways to shorten/bypass:** none for the trigger. Could monitor mempool/orderflow on Kaspa L1 for `activate`/`cancelExitRequest` calls; pre-build calldata for likely selected windows; but no permissionless acceleration.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: no eligible victim now; trigger is third-party status transition | H | H (zero profit now) | Monitor lifecycle events; preflight; do not broadcast until `cast call` succeeds | H — cannot manufacture trigger |
| Smart contract: Challenger facet patched/upgraded before transition | M | H (bug gone) | Check facet code hash before every run | M |
| Smart contract: selection window / already-attested / oracle mismatch reverts | M | M (gas only) | Preflight `cast call` exact params; wait for fresh transition | M |
| MEV / competition: incumbent bot `0x97efb8...` front-runs transition (already won historical block 23686758 10 blocks after cancel) | H | H (reward lost) | Low-latency monitoring, pre-signed tx, direct RPC; no private mempool exists | H — likely lose race |
| Market: IGRA price/exit liquidity | M | L (already dust) | Pool depth $24.3k; sell small; no CEX listing | L |
| Bridge: Hyperlane pause/validator failure/underpayment of IGP fee | L | M | Use live `quoteGasPayment`, 6/9 ETH validators, Igra pause hooks; fallback accumulate | M |
| Bridge: KasExitBridge min 10,000 KAS / manual guardians | L (we avoid it) | H if used | Do not use for small rewards; use Hyperlane USDC | L |
| Execution: gas price spikes on Igra / wrong RPC / nonce / key handling | L | L | `cast chain-id`, gas price 1e12, env-only key, dry-run, preflight | L |
| Gas acquisition: 10 vs 100 KAS min ambiguity; KAS market access | M | L | Budget worst-case 100 KAS; recover leftover iKAS via swap; **UNVERIFIED exact live minimum** | M |
| Regulatory/legal: IGRA governance token, no CEX/KYC, DAO sanctions | L | L | Permissionless on-chain claim; small amount; no CEX | L |
| Counterparty: Governance/DAO upgrade; Hyperlane pause controller; oracle/admin | L | H | Code hash checks; small size; avoid holding IGRA | M |
| Token behavior: IGRA standard ERC20; transfer/sell on DEX | L | L | Verified token code; live pool; small sizes | L |

**Worst-case loss:** if broadcasting at an ineligible state, tx reverts, loss ≈ max gas 0.2–0.3 iKAS ≈ **$0.004–$0.006**. If funds were bridged in (10–100 KAS equivalent $0.21–$2.09), principal remains as iKAS and can be recovered via USDC swap+Hyperlane (~$0.10 fee), so true loss ~$0.10–$0.15; no principal is paid to victim. If a valid call reverts because victim transition timing changed, gas only. No scenario with loss > ~$5 from the exploit itself.

## 9. Execution package

- `broadcast/README.md` — addresses, env names only, exact commands, preflight/dry-run/broadcast flow, expected output, abort conditions, explorer links, private-mempool note, bridge/exit notes.
- `broadcast/script/PenalizeMissed.s.sol` — Foundry script, reads `PRIVATE_KEY`, `RPC_URL`, `ATTESTER`, `L2_BLOCK_NUMBER`, `NEXT_WINDOW_DAA_SCORE`, `DAA_SCORE_DELTA`; `vm.startBroadcast()`; pre-asserts chain 38833, Active status, reward >0, Diamond IGRA balance.
- `broadcast/submit.sh` — default dry-run; `--preflight` read-only; `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_38833_IGRA`; chain-id check; sanitizes RPC URLs from errors; never prints `PRIVATE_KEY`.
- `broadcast/run.sh` — thin wrapper with identical CLI.
- `broadcast/unsigned_tx.json` — unsigned legacy tx JSON (historical on-chain exploit calldata at block 23686758 as example; current state reverts `PenaltyWindowExpired`).
- `broadcast/calldata_example.hex` — raw calldata of that historical exploit.
- `broadcast/foundry.toml` — solc 0.8.30, no external libs.

**Exact commands (copy-paste):**
```bash
cd execution-campaign/reports/EX-31-igra-attestation-penalize-missed-inactive-window/broadcast
RPC_URL="https://rpc.igralabs.com:8545" ATTESTER="0x..." L2_BLOCK_NUMBER="..." \
NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." ./submit.sh --preflight
RPC_URL="https://rpc.igralabs.com:8545" PRIVATE_KEY="0x..." ATTESTER="0x..." L2_BLOCK_NUMBER="..." \
NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." ./submit.sh              # dry-run default
RPC_URL="https://rpc.igralabs.com:8545" PRIVATE_KEY="0x..." ATTESTER="0x..." L2_BLOCK_NUMBER="..." \
NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." CONFIRM_BROADCAST="YES_BROADCAST_38833_IGRA" \
./submit.sh --broadcast
```
- **Expected output:** preflight prints chain/block/status; at current pin with the historical example it aborts with `0xdedf0736` (`PenaltyWindowExpired`). In a future eligible state, `cast call` succeeds, dry-run logs simulated success, broadcast emits tx hash.
- **Abort conditions:** wrong chain; attester not Active; `cast call` revert; reward/diamond balance zero; `CONFIRM_BROADCAST` missing/wrong; facet hash changed.
- **Fork/simulation evidence:** `evidence/fork_test_historical.log`, `evidence/fork_test_live.log`, `evidence/fork_test_negative_control.log`, `evidence/fork_test_commands.md`.
- **Private-mempool submission:** none exists on Igra; submit via trusted RPC. Monitor `AttesterTreeUpdated` (status 1), `ExitCancelled`, `AttesterActivated` to race the incumbent bot.
- **Rollback/exit plan:** transaction is single-call; if it reverts, only gas spent. If it succeeds but DEX/bridge fails, reward IGRA remains in attacker EOA; retry swap/bridge later; no lock. If mistakenly bridged iKAS, recover via USDC swap+Hyperlane; KasExitBridge would strand <10,000 KAS.

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH), pinned block `24820595`.

Decisive facts:
1. **No eligible victim at live state:** 0 lifecycle transitions in the 40,772 blocks after the dossier pin (and only 3 normal active-attester penalties); last Active transition was 23686748, already exploited on-chain at 23686758 by `0x97efb8...`.
2. **Trigger is victim-only:** `activate()`, `cancelExitRequest()` and `increaseStake` exit-cancel are `msg.sender == attester`; self-triggering loses half the penalty and requires 7,200-block activation delay; no permissionless manufacture. This is not `triggerable_conditional` (no permissionless trigger found), not `maturity_gated` (no fixed lock/date; it is event-gated), and not `capital_gated` (capital is dust).
3. **Profit strictly below $5:** live theoretical aggregate cap across all 117,120,198.284597 IGRA staked = 5,083.341939 IGRA × $0.000914536 = **$4.6489 gross** (zero costs, impossible without 28 external transitions); single largest pending victim $1.1911 gross; historical-scale reward $0.5298 gross, ~$0.40 net after exit. Even the zero-cost cap is below the $5 NO-GO threshold.
4. **Competition:** incumbent bot already captured the last real transition and remains active; residual race risk HIGH.

**What would flip the verdict:** a new Active transition from a large inactive-stake attester that you win (reward capped at stake/23040), plus IGRA price >~$0.0009837 at current total stake (or total staked ≥126.1M IGRA) so the aggregate cap exceeds $5, and the DAO not patching the facet; or discovery of a permissionless transition trigger (none in verified source). A single PendingActivation of 30M IGRA yields $1.19 max, still far below $5, so one event cannot flip it.

**Residual caveats for parent:** package is complete and guarded but currently not broadcastable because preflight/eth_call reverts; do not broadcast a reverting tx. Exact Igra Entry KAS minimum is inconsistent between public docs (10 vs 100 KAS) and is labeled UNVERIFIED. Prior on-chain exploit tx `0x8408...` should be added to dossier history (dossier only cited the fork).

## 11. Evidence index

- `evidence/live_state.json` — raw JSON-RPC responses at pinned Igra block 24820595 (block header, code, balances, eth_calls, reverts, facet call).
- `evidence/lifecycle_summary.json` — full-history event counts + zero post-pin lifecycle transitions + 3 post-pin ordinary penalties.
- `evidence/registered_attesters_live.json` — 43 registered attesters with live status/stake/penalties at 24820595.
- `evidence/historical_tx_23686758.json` — raw tx/receipt/logs of prior on-chain exploit and decoded `penalizeMissed` parameters.
- `evidence/source_hashes_and_excerpts.md` — code hashes and verified source excerpt proving missing historical-status check and victim-only transition guards.
- `evidence/bridge_and_prices.json` — live prices, gas, Hyperlane quotes, KasExitBridge config/throttle, Zealous pool reserves, route docs.
- `evidence/calculations.md` — reward caps, status stakes, gas/entry/exit arithmetic.
- `evidence/fork_test_live.log`, `evidence/fork_test_historical.log`, `evidence/fork_test_negative_control.log`, `evidence/fork_test_commands.md` — independent Forge fork runs + controls.
- `evidence/duplicate_sibling_check.md` — duplicate/sibling search result.
- `evidence/post_pin_recheck.txt` — latest block check (24822766) with 0 lifecycle logs and unchanged stake/effective stake.
- **UNVERIFIED:** exact live minimum KAS Entry amount (public docs conflict: 10 KAS KAT UI vs 100 KAS protocol skill; not directly queryable from EVM RPC); exact KAS acquisition fee/Cex withdrawal fee from ETH; Igra block time 1.111s average from explorer stats (used for time conversions); exact old leaked-facet balances from dossier registry not re-queried (not relevant to active Diamond); ZEAL pool price/liquidity not deeply audited.
