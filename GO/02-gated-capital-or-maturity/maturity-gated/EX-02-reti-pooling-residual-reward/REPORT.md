# EX-02 — Reti Pooling — Algorand

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH (mechanism/state) / MEDIUM (cross-chain fee estimate) · **State checked at:** 2026-12-22T00:23:00Z / round 68104762
**Dossier:** `extractables/conditional/EX-02-reti-pooling-residual-reward.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is live and unprivileged:** empty Reti staking pools keep unallocated
  ALGO surplus. Anyone can `ValidatorRegistry.addStake()` at a validator's
  `minEntryStake` into an empty pool, wait for an epoch boundary strictly after
  `entryRound = stakeRound + 320`, call permissionless
  `StakingPool.epochBalanceUpdate()` (reward credits the sole staker), then
  `removeStake(attacker,0)` to withdraw principal + reward.
- **Live state at round 68104762:** registry/pool code hashes unchanged
  (`e8f578bc…`, `a1a45e1c…`); targets 130/151/189 are still empty single-pool
  pool-1 with surplus **37.458664 / 46.913135 / 8.714015 ALGO** and minEntry
  **500 / 1,000 / 1,000 ALGO**; beacon==0, gating=0, sunset=0.
- **Expected net now (projected at full capture, primary 3-pool basket):**
  gross net **90.017012 ALGO = $8.6897**; after 4% APY opportunity cost
  (2.6377 ALGO) and Algorand tx fees (1.08 ALGO), and ~$1.50 estimated CEX
  funding/repatriation round trip ⇒ **≈$6.82**. Max with optional target 17
  (WOOF token path UNVERIFIED) ≈ **$7.66**.
- **Minimum all-in capital:** 2,500 ALGO principal + ~0.0741 MBR + ~1.1 ALGO
  fees/min balance + funding fee = **≈$241.76**, fits the **$500 budget**
  (headroom ~$258).
- **Gate/maturity:** first eligible boundary (partial) in ~2.89–4.93 days; full
  capture requires the second boundary in **~12.08 days (2027-01-03 ~02:12Z)**
  for 130/151 (189 full ~5.96 days). Epoch-gated >24 h → **maturity_gated**.
- **Decisive caveat:** profit is thin ($6.82); at retail CEX fees (~0.6% each
  way) net falls to ~$4.4 (<$5) and CEX fee tier / Allbridge quote are UNVERIFIED.
  Use best-tier CEX or a low-fee route.

## 1. Dossier re-derivation against live state

- **Chain/identity:** Algorand mainnet (`gen=mainnet-v1.0`, genesis hash
  `wGHE2Pwdvd7S12BL5FaOP20EGYesN73ktiC1qzkkit8=`), pinned block round
  **68104762** (ts 1797898980 = 2026-12-22T00:23:00Z); live scan checked 289
  pools / 229 validator boxes via algod.
- **Registry:** app **2714516089** (`5Y2WY2NT3XWORLDCN7XXS4IOKXWZHZ2EUWU7DUA65DYCRMLR5NK4KADA6Y`);
  approval 6331 B sha256
  `e8f578bc97e9ba5a4bfdce0a2f446dc438c5a134defb49b94db81cd50773333c` unchanged;
  `poolTemplateApprovalBytes` 4577 B sha256
  `a1a45e1c67c03ee4bcf3c6fe614b4020d70e40516002fb7378d71e4271000f37`; all 289
  pool apps loaded code hash equals that single template hash. Registry global
  state live: `init=0x80`, `numV=229`, `numStakers=9743`, `staked=599,781,225,774,322`
  microAlgo (599,781,225.774322 ALGO). Sum staker-box balances == sum pool
  `staked` == registry `staked`.
- **Target state at pin** (`pool_app`, pool address, surplus = balance −
  minBalance since staked=0, numStakers=0):

| Validator | Pool app | Pool address | Balance / minBal | Surplus ALGO | minEntry ALGO | L rounds | Commission | Net ALGO | lastPayout |
|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 130 | 3070282511 | `E7SRMQHCEIGCSYFSPACDJZAGRN3AAYTMP4GUBHJJJC5BHSALWOSX3MDTOE` | 42,683,964 / 5,225,300 | **37.458664** | 500 | 209,353 | 1% (10,000) | **37.084078** | 68,041,523 |
| 151 | 3103283379 | `TLRYOZHMT4MKYYSQWLG7NNDOTHQLTLSXTKRJJEUHFLGXOZF2MZFEJSGWBE` | 52,138,435 / 5,225,300 | **46.913135** | 1,000 | 209,353 | 5% (50,000) | **44.567479** | 53,175,664 |
| 189 | 3359579899 | `BMZ4A4KIYU4LRCPIJWMQGOZ2M7S7Y5ILD272WXF2EEPMQG5FNTYGRWJCUM` | 13,939,315 / 5,225,300 | **8.714015** | 1,000 | 89,723 | 4% (40,000) | **8.365455** | 56,435,769 |
| 17 (optional) | 2715280153 | `NN765CHHDURWYGPXUN2EEQS5HJVCO7DQG2ZHIVLHKJP5NOLCGRIQVAC3KA` | 15,159,780 / 5,325,300 | 9.834480 | 1,000 | 7,777 | 7% (70,000) | 9.146066 | 48,054,085 |
| 10 (over budget) | 2714944186 | `KWZQQANX5BKPJ5VIZTBVTNEESZNNWNOQL4CQXBSX5VVDK6NZ5AR452XPFU` | 14,750,604 / 5,325,300 | 9.425304 | 33,333 | 33,333 | 3.3333% | 9.111130 | 52,366,145 |

  All three primary targets: `creatorApp=2714516089`, `poolId=1`,
  `numPools=1`, `entryGatingType=0`, `sunsettingOn=0`, `rewardTokenId=0`,
  `stakers` box present 12,800 B, no stakers/staked; target 17/10 have reward
  tokens `2601475944` (WOOF) / `393537671` (ASA Stats).
- **Bug path (deployed source `algorandfoundation/reti` commit 588e5348 matches
  bytecode):** `StakingPool.epochBalanceUpdate()` (permissionless) computes
  `algoRewardAvail = app.balance - totalAlgoStaked - app.minBalance`; pays
  validator commission then distributes remaining pro-rata to current stakers
  with time-in-pool factor; empty pools retain unallocated surplus because no
  sweep exists. `ValidatorRegistry.addStake(pay,validatorId,valueToVerify)`
  requires `amountToStake >= config.minEntryStake` and calls
  `findPoolForStaker` (first pool with room). `StakingPool.removeStake(staker,0)`
  sends the staker's balance (principal + credited reward) back. No role needed
  except attacker's own account; `epochBalanceUpdate` caller is irrelevant.
- **Local AVM proof (exact deployed bytecode):** rerun on Algorand 5.1.2 devnet
  with `DEV_MODE=1`, registry bytes sha `e8f578bc…` and pool template bytes sha
  `a1a45e1c…` (downloaded bytes in dossier evidence): after original staker
  exits and 5 ALGO is donated into the empty pool, attacker stakes 1 ALGO, waits
  320 rounds + epoch, calls `epochBalanceUpdate()` (commission 50,000 microAlgo,
  reward 4,950,000 microAlgo credited), withdraws 5,950,000 microAlgo; measured
  attacker delta **+4,568,900 microAlgo** net of 74,100 MBR and 357,000 tx fees
  (`evidence/local_devnet_poc.log`, rounds 7–722, txids listed). Exact match to
  dossier PoC delta.
- **Live mainnet dry-run:** `reti_stake.py --step stake --dry-run --targets 130`
  simulated the exact live `addStake(pay,uint64,uint64)` group against mainnet
  at round 68,106,077 with a funded public sender address (no signature/broadcast):
  `[dry-run SIM OK] ... txns=4` (`evidence/broadcast_stake_dryrun.log`). Status
  dry-run passes all hard checks (`evidence/broadcast_status_dryrun.log`).
- **Independent live negative controls:** read-only algod simulations (no
  broadcast) show `epochBalanceUpdate()` on pool 3070282511 reverts in the same
  epoch as `lastPayout` (assert pc=2093) and `addStake` to validator 130 with a
  1 ALGO payment reverts at the minimum-entry guard (registry assert pc=3714).
- **Additional live discovery vs dossier:** our full 289-pool scan found large
  surplus in **non-pool-1** empty pools: validator 172 pool 6 = 41,470.812249
  ALGO (minEntry 5,000, 0% commission), validator 45 pool 4 = 4,859.395960
  ALGO (minEntry 100, 10% commission), validator 223 pools 2–6 = 3.98–5.64 ALGO
  each. These are **not extractable** through `addStake`: `findPoolForStaker`
  selects pool 1 first when it has stake room (validators 172/223), and for
  validator 45 pool 1 is selected first and is full (200/200 stakers, MAX=200),
  so a new staker reverts at pool 1 and never reaches pool 4. Expired-sunset
  empty pools (202, 200, 62, 120, 57, 80, 210, 26, 203, … with 5–79 ALGO) revert
  at `addStake` because `sunsettingOn < latestTimestamp`. This confirms dossier's
  pool-1-empty criterion was correct, while revealing/explaining the unavailable
  larger siblings.

### Difference table

| Dossier claim | Live observation @68104762 | Difference / impact |
|---|---|---|
| Pinned round 68074484 | round 68104762 (ts 2026-12-22T00:23:00Z) | state advanced ~30,278 rounds (~0.85 d); all code hashes and target surpluses unchanged |
| Registry numStakers 9,734 / staked 597,747,606.476778 | 9,743 / 599,781,225.774322 | +9 stakers / +2,033.62 ALGO; target pools still empty |
| Top 5 targets table 151/130/17/10/189 | Same surpluses/minEntry/L/commission; target 17/10 have reward tokens | verified live; default excludes 10/17 |
| 12 empty pools? "30 active empty pool-1 pools positive surplus; 5 material >1 ALGO" | 206 empty pools; 120 positive-surplus empty; 45 eligible after gating/sunset; single-pool accessible material targets = 130/151/17/10/189 | broader scan; extra large multi-pool pools unreachable |
| Validator 17/10 listed as direct ALGO capture | Both have non-zero rewardTokenId (WOOF 2601475944 / ASA Stats 393537671); `removeStake` sends reward token requiring ASA opt-in | target 17 optional; token path UNVERIFIED, value $0; target 10 over budget |
| "wait until an epoch boundary... ~99.85% of full reward if staking early in epoch" | At pin entry 68,105,083; first boundary 68,249,078 pays only **68.7%** for 130/151 (mid-epoch); full capture needs second boundary 68,458,431 (~12.08 d). 189 first boundary pays 94.0% at 2.89 d; full at 5.96 d | dossier understated wait for full capture; maturity_gated 12.08 d |
| ~6.79 days epoch (2.8s/round) | L 209,353 rounds; measured block time ~2.95–2.99s/round → 6.8d epoch; full wait 12.08d | ~±hours; updated dates |
| Net top two ≈+80.4 ALGO (~$8.7) with 1500 ALGO; at ALGO $0.1078 | Top two net 81.651557 ALGO ($7.88) + 189 8.365455 = **90.017012 ALGO ($8.69)** gross; ALGO $0.096534; net after fees/opp/cross-chain **≈$6.82** | same ballpark gross; live price/fees lower net; 3-pool basket better capital use |
| Dossier local PoC delta +4,568,900 microAlgo | Rerun exact deployed bytecode: +4,568,900 microAlgo | confirmed |
| Aggregate surplus 60,942.085543 ALGO across 289 pools | Live accessible empty surplus much smaller; large non-pool-1/expired pools inaccessible | total overstated for extraction |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Algorand funding:**
  1. **Primary — CEX:** send native ETH on Ethereum to a CEX ETH deposit address
     (L1 gas ~$0.01 at 0.06 gwei); trade ETH→ALGO (taker/maker **0.1%–0.6%**;
     ~$0.24 at 0.1% on $242); withdraw native ALGO to the Algorand execution
     address (withdrawal fee ~0.001 ALGO, minutes). Minimum trade typically ~$1+;
     KYC/account limits apply. Time: minutes–1 h. Failure modes: withdrawal
     pause, fee tier/spread, KYC/sanctions.
  2. **Fallback — Allbridge Core USDC (non-custodial):** documented Ethereum→
     Algorand same-asset USDC bridge (Ethereum CCTP interface
     `0xb12e04683a4FC4c7c59429aa5150e0713f9B3e40`; service fee typically ~0.1%
     + relayer fee; minutes). **Live quote UNVERIFIED:** on 2026-12-22
     `https://core-rest-api.allbridge.io/chains` returned HTTP 500. After USDC
     arrives, swap USDC→ALGO on Pact USDC/ALGO pool (e.g. app `3662410374`, TVL
     ~$104k, fee 30–36 bps = 0.30–0.36%; at $242 impact <0.3%) or Tinyman v2.
     Fallback if bridge down: CEX.
- **Gas token acquisition:** ALGO is native; no DEX needed if bought/withdrawn
  via CEX. Keep ~0.2 ALGO above principal (0.1 ALGO account min balance + tx
  fees). Staker MBR 74,100 microAlgo (0.0741 ALGO) is paid once to registry and
  stays there.
- **Algorand → ETH repatriation:** after `withdraw` returns ~2,590 ALGO:
  1. **Primary — CEX:** send ALGO to CEX (~0.001 ALGO), sell ALGO→ETH/USD
     (0.1%–0.6%, ~$0.26 best-tier on ~$250), withdraw ETH to Ethereum L1
     (fixed withdraw fee ~0.0003–0.001 ETH ≈ $0.45–$1.50; minutes–hours).
     Assumed round-trip total **$1.50**; exact account fee **UNVERIFIED**.
  2. **Fallback — on-chain:** swap ALGO→USDC on Pact/Tinyman (0.30–0.36% ≈
     $0.75), bridge USDC Algorand→Ethereum via Allbridge (quote UNVERIFIED/API
     down; ~0.1% + relayer ~$1), swap USDC→WETH on Uniswap V3 0.05% (gas ~$0.5).
- **Net repatriated value:** gross net 90.017012 ALGO ($8.6897) − opp
  2.63773 ALGO ($0.2546) − Algorand tx fees 1.08 ALGO ($0.1043) − MBR
  $0.0072 − funding/repatriation $1.50 = **≈$6.82**. At 0.6% retail CEX fees
  each way + ~$1 fixed, net ≈$4.4 (<$5): route/fee tier is decisive; use
  best-tier CEX or on-chain low-fee path.

## 3. Private mempool / front-running

- **Algorand is non-EVM: there is no private mempool, Flashbots-style relay, or
  sequencer private endpoint.** Transactions gossip publicly before inclusion
  (~2.95s rounds).
- **Mitigation:** run your own algod node (set `ALGOD_URL` to it) and submit
  directly with low latency; prepare unsigned/signed group offline via `--dry-run`,
  then submit immediately; do not preannounce target/pool; stake early in the
  window before boundary; split across 3 pools; monitor `stakers` box and
  validator config.
- **Copycat/front-run analysis:** a copycat who sees the `addStake` tx can stake
  the same validator/pool before/after; reward is shared pro-rata by stake
  balance and time in pool. If copycat stakes first, the attacker's share falls
  (or attacker can withdraw principal before boundary if EV turns negative; only
  gas/opportunity lost). Because `epochBalanceUpdate()` pays whoever is the
  current staker regardless of caller, there is no caller race at the boundary;
  the only race is being first to stake the empty pool. Validator owner/manager
  can call `removeStake(attacker,0)` to refund principal and deny bonus (no
  principal theft); percentToValidator is fixed (no setter), gating/sunsetting
  changes don't affect existing stake except new entries.

## 4. Flashloan feasibility

- **Conclusion: unnecessary (capital ≈$242 is within budget); atomic flashloan
  impossible.**
- **Atomic flashloan:** Algorand has no EVM-style flashloan lender for ALGO;
  even if an atomic group borrowed ALGO from a lending protocol, the position
  must remain staked past `entryRound = stakeRound + 320` and across an epoch
  boundary (up to ~12 days for full reward), so repayment cannot happen in the
  same atomic group. No flashloan provider/asset/fee exists for this path;
  would be impossible even at 0 bps.
- **Acquisition-only / LP / receipt / PT flashloan:** no staked-position receipt
  token; stake is an account ledger entry in pool `stakers` box; no LP/receipt
  token to flash borrow; acquisition-only loan still cannot repay after epoch
  wait.
- **Collateralized loop / non-atomic substitute:** borrow ALGO/USDC against
  collateral (e.g. Folks Finance/CEX margin) adds interest and overcollateralized
  capital; strictly worse than using own 2,500 ALGO (~$241) which fits $500.
  Non-atomic own-capital funding is the best route.

## 5. Minimum capital and loopability

- **All-in minimum capital (primary 3-pool basket):**

| Item | ALGO | USD @ $0.09653408 |
|---|---:|---:|
| Principal (500 + 1,000 + 1,000) | 2,500.000000 | $241.3352 |
| addStakerMbr (once per account; stays in registry) | 0.074100 | $0.0072 |
| Account min balance (0.1 ALGO) | 0.100000 | $0.0097 |
| Tx fee budget (3 pools × ~0.36 ALGO incl. 0.1 ALGO app-call fees) | 1.080000 | $0.1043 |
| Funding trade/withdraw cost (CEX ~0.1% + fixed, assumed) | — | $0.3000 |
| **All-in minimum** | **2,501.25 ALGO + $0.30** | **≈$241.76** |
| **$500 budget headroom** | — | **+$258.24** |

- **Fits $500? Yes** (shortfall $0). Optional target 17 adds 1,000 ALGO
  principal (~$96.53) + 0.1 ALGO ASA opt-in → ~$338 all-in, still <$500.
- **Loopability:** `false` / `loops=0`. Each empty pool surplus is one-shot;
  after epoch payout + withdraw pool returns to ~5.2253 ALGO MBR dust. Three
  pools are run in parallel (not loops). Binding constraint: available empty-pool
  surplus + minEntry capital + epoch time; no recurring fee stream. Decay: after
  capture, surplus = 0; copycat dilution reduces share; unreachable pools cannot
  be reached by looping/cycling because pool selection always returns pool 1.
- If capture at first boundary instead of full boundary: primary 3 pools yield
  68.7% of 130/151 (25.48 + 30.62 ALGO) + 94.0% of 189 (7.86 ALGO) = 63.96 ALGO
  gross ≈ $6.17, less fees/opp/cross-chain ≈ $4.4–$5.0; waiting to B2 is better.

## 6. Maximum profit and siblings

- **Live-liquidity-capped optimized max within $500:** primary 3 pools
  **90.017012 ALGO gross ($8.6897) / $6.82 net** with 2,500 ALGO ($241.3)
  principal; optional target 17 adds ~$0.83 net after fees/opt-in/opp → max
  **~$7.66** with 3,500 ALGO ($337.9) principal, if WOOF ASA workflow is
  accepted (token value $0, UNVERIFIED). Target 10 cannot fit ($3,218 min entry).
  No other accessible empty single-pool pool has >0.025 ALGO surplus.
- **Caps:** empty-pool surplus (37/47/8.7 ALGO), epoch boundary wait, cross-chain
  fee tier, copycat dilution; not ALGO liquidity on Algorand (Pact USDC/ALGO
  pools total ~$250k TVL; $338 swap impact <0.3%).

### Sibling/duplicate table

| Target | Chain | Address/app | TVL / surplus | Est. extractable (net ALGO / USD) | Status | Evidence |
|---|---|---:|---:|---:|---|---|
| Validator 130 pool 1 | Algorand | app 3070282511 | 37.458664 ALGO surplus; min 500 ALGO | 37.084078 ALGO / $3.58 gross; part of $6.82 net basket | LIVE, accessible | live_pool_scan.json, block_and_registry.json |
| Validator 151 pool 1 | Algorand | app 3103283379 | 46.913135 ALGO surplus; min 1000 ALGO | 44.567479 ALGO / $4.30 gross | LIVE, accessible | same |
| Validator 189 pool 1 | Algorand | app 3359579899 | 8.714015 ALGO surplus; min 1000 ALGO | 8.365455 ALGO / $0.81 gross | LIVE, accessible | same |
| Validator 17 pool 1 (optional) | Algorand | app 2715280153 | 9.834480 ALGO surplus; min 1000 ALGO; rtok WOOF 2601475944 | 9.146066 ALGO / $0.883 gross (token path UNVERIFIED) | LIVE, accessible; opt-in needed | same |
| Validator 10 pool 1 | Algorand | app 2714944186 | 9.425304 ALGO surplus; min 33,333 ALGO ($3,218) | 9.111130 ALGO / $0.879 gross; over $500 | LIVE, capital-gated outside budget | same |
| Validator 172 pool 6 | Algorand | app 3234062102 | 41,470.812249 ALGO; min 5,000; 0% comm | would be ~$4,003; **unreachable** | pool 1 selected first (926,749 ALGO staked, room) | live_pool_scan.json, calculations.md |
| Validator 45 pool 4 | Algorand | app 2750465690 | 4,859.395960 ALGO; min 100; 10% comm (net 4,373.456) | would be ~$422; **unreachable** | pool 1 selected first and full 200/200 stakers → revert | same |
| Validator 223 pools 2–6 | Algorand | apps 3644970041/793/1003/1442/1841 | 3.98–5.64 ALGO each; min 100; 10% | would be ~$0.35–$0.49 each; **unreachable** | pool 1 has 10 stakers and room → selected first | same |
| Expired-sunset empty pools (202, 200, 62, 120, 57, 80, 210, 26, 203, …) | Algorand | 3398014452, 3388527395, … | 5.6–79.1 ALGO surplus | 0 | `sunsettingOn` in past → addStake reverts | live_pool_scan.json |
| Abandoned duplicate registry | Algorand | 2714515461 | code same, `init=false`, 0 boxes, 0 value | 0 | unusable | dossier + live check; no other chains (Reti is Algorand-only) | 
| Other EX dossiers | all | `extractables/` | n/a | no duplicate | Reti only EX-02; no prior reports | README/INDEX grep |

## 7. Timing, locks and maturity

- **Gate:** epoch boundary for the target validator's `epochRoundLength` L:
  staking at round R sets `entryRound = R + 1 (confirmation) + 320`. Staker is
  eligible only when `entryRound < thisEpochBegin = round - round % L`; first
  eligible boundary `B = (entryRound//L + 1)*L`. Permissionless
  `epochBalanceUpdate()` can be called by anyone after B; if a third party calls
  at B it still credits the sole staker. Cannot manufacture the boundary or
  speed it up; no admin/role bypass. `epochBalanceUpdate` also reverts if called
  in same epoch as `lastPayout` (for target 130 at pin, `lastPayout=68,041,523`
  is in current epoch 68,039,725 — first call must wait for next boundary anyway).
- **Partial vs full:** at B, `timePercentage = floor((B-entryRound)*1000/L)`
  tenths of percent. At pin: 130/151 B=68,249,078 (144,316 rounds ≈ 4.93 d)
  pays 68.7% and leaves remainder; 189 B=68,189,480 (84,718 r ≈ 2.89 d) pays
  94.0%. Full 100% requires B2=B+L: 130/151 **68,458,431 ≈ 12.08 d
  = 2027-01-03 ~02:12Z**; 189 **68,279,203 ≈ 5.96 d = 2026-12-27 ~23:20Z**.
  Calling at B then again at B2 collects remainder but pays a second commission
  (slightly worse than one call at B2). Full reward path is profit-maximising.
- **Ways to shorten/share:** none; `removeStake` before payout returns principal
  but forfeits reward; no secondary market/receipt token for staked position;
  smaller slices don't shorten wait; waiting to stake later only lowers
  `timePercentage` at B.
- **Dated calendar (from pin round 68104762, ~2.95 s/round):**
  - 2026-12-22 00:23Z — T0 status/preflight, fund Algorand account with ≥2,501
    ALGO (principal 2,500 + fees/MBR) via CEX/Pact; `stake` all 3 targets now
    (entryRound ≈ 68,105,083).
  - 2026-12-24 ~21:50Z — 189 first boundary B1 (optional partial 94%.
  - 2026-12-26 ~22:40Z — 130/151 first boundary B1 (optional partial 68.7%).
  - 2026-12-27 ~23:20Z — 189 full boundary B2 (call epoch for full reward).
  - **2027-01-03 ~02:12Z — 130/151 full boundary B2 (call epoch for full reward;
    maturity date).**
  - 2027-01-03+ — `withdraw` all 3 pools; swap/CEX ALGO→USDC→ETH; repatriate to
    Ethereum L1. Total lock ~12.1 days >24h → `maturity_gated`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: validator owner/manager calls `removeStake(attacker,0)` before payout, refunding principal but denying bonus | L | M | choose low-activity validators; monitor; principal recovered; no percent commission change setter | L–M (lost profit only) |
| Smart contract: bug fixed/state changed (pool filled/became non-empty, gating/sunset set) | L | M | `status`/preflight re-check code hash, empty, gating, sunset before each tx; abort on mismatch | L |
| Market: ALGO price moves during ~12 d lock; principal is ALGO-denominated ($241; 10% drop = $24 > $9 profit) | H | M | hedge/short ALGO on CEX futures or borrow/convert; otherwise accept; residual price risk | M |
| Market/DEX: ALGO/USDC price impact/slippage/fee on $242–$338 swap | L | L | Pact/Tinyman pools ~$100k TVL, fee 0.30–0.36%, $338 impact <0.3%; split if needed | L |
| Execution: resource/box packing, opcode budget, fee, round timing, key handling | M | L | dry-run simulation, preflight, own node, fee budget 0.1 ALGO app calls, wait until boundary | L |
| MEV/front-running: copycat stakes same empty pool first; no private mempool on Algorand | M | M | own node/low latency, stake immediately, split 3 pools, withdraw principal if EV negative | M |
| Bridge: Allbridge API down (HTTP 500) / bridge pause / wrapped-asset mismatch | M | M | CEX primary; fallback CEX if bridge fails; test small | M |
| Regulatory/legal: CEX KYC/sanctions/withdrawal freeze, tax on ALGO/ETH trade | M | M | compliant CEX, jurisdiction review; on-chain fallback if available | M |
| Counterparty: CEX custody during funding/repatriation; validator owner; cross-chain relayer | M | M | keep CEX exposure minutes–hours; own node; multiple validators | M–L |
| Timing: missing full boundary forces wait another epoch; calling early wastes commission | L | L | script prechecks eligibility and prints WAIT; wait B2 for full | L |

**Worst-case loss:** contract bug/compromise = principal **2,500 ALGO ≈ $241.3**
plus fees ~$1.5; unhedged ALGO 50% price drop ≈ −$120.7 (can exceed profit);
validator kick/extraction state change = lose only gas/opp (~$0.5–$1.5) with
principal refunded; CEX insolvency/freeze during transfer = up to ~$242
transiently. Full all-in capital at risk in absolute worst case ≈ **$242–$245**.

## 9. Execution package

- `broadcast/reti_stake.py` — chain-native Algorand Python (algosdk) script with
  steps `status`, `stake`, `epoch`, `withdraw`, `optin`; chain genesis hash +
  registry/template hash verification; full target preflight; resource discovery
  by algod simulation; local signing from `ALGORAND_MNEMONIC`; default dry-run;
  `--broadcast` requires `CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET`;
  prints expected reward/timePct/WAIT; skips already-staked pools; aborts if ASA
  opt-in missing for reward tokens.
- `broadcast/submit.sh` — guarded launcher: default dry-run, checks algosdk,
  enforces confirm env + mnemonic for `--broadcast`, invokes Python.
- `broadcast/README.md` — exact commands, env names, addresses, expected output,
  abort conditions, explorer/calendar, bridge routes, non-EVM front-running
  mitigation, rollback.
- Verification: `status --targets 130` live passed all checks
  (`evidence/broadcast_status_dryrun.log`); `stake --dry-run --targets 130` live
  simulation passed `[dry-run SIM OK]` (`evidence/broadcast_stake_dryrun.log`);
  exact-bytecode local devnet exploit log `evidence/local_devnet_poc.log`;
  calculations/siblings `evidence/calculations.md`.
- No private mempool exists on Algorand; recommended route is own algod node
  (`ALGOD_URL`) + prepared offline signed group submitted immediately (README
  §Private mempool).
- Rollback/exit: if stake lands and conditions change, `withdraw` (as sender)
  returns principal + any credited reward; if epoch fails/wait, retry after
  boundary; if withdraw fails on optional target 17, opt in ASA 2601475944 then
  retry.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Bug live, unprivileged, code hashes unchanged,
targets empty with 93.085814 ALGO gross surplus (90.017012 ALGO net after
commission) across 130/151/189; min all-in capital **$241.76 < $500**; expected
net at full maturity **≈$6.82** (gross $8.69 minus opp $0.25, tx fees $0.10,
MBR/funding/exit ~$1.51). Max with optional target 17 ≈ **$7.66** (UNVERIFIED
token path). Maturity **12.08 days**, date **2027-01-03T02:12:00Z** (full
capture for 130/151; 189 2026-12-27; first partials 2.89–4.93 days). Capital is
locked in ALGO for the epoch; category `maturity_gated` (not executable now).
Dossier called it conditional and estimated $4–$9 per top pool; live state
confirms targets and adds live price/fee/timing corrections; net is positive
but thin.

Residual caveats parent must know: (1) CEX fee tier / Allbridge quote are
UNVERIFIED; at retail 0.6% fees net falls below $5; (2) ALGO price exposure over
12 days should be hedged or accepted; (3) validator owner can kick and deny
bonus (principal refunded); (4) Algorand has no private mempool; copycat can
dilute share; (5) optional target 17 WOOF opt-in path UNVERIFIED/excluded by
default; (6) no mainnet time-travel simulation; local exact-bytecode devnet PoC
+ live dry-run simulation support the mechanism.

## 11. Evidence index

- `evidence/block_and_registry.json` — pinned block 68104762 header, status,
  supply, registry app/global state/code hashes, pool template hash, raw pool
  app/account/stakers-box reads and validator boxes for targets, market/Pact/
  Allbridge/Tinyman raw checks.
- `evidence/live_pool_scan.json` — full live scan of 289 pools and 229 validators
  (code hashes, balances, min balances, global states, validator configs).
- `evidence/local_devnet_poc.log` — our rerun of exact deployed registry/pool
  bytecode on local Algorand 5.1.2 devnet (`DEV_MODE=1`): rounds 7–722, txids,
  commission 50,000 / reward 4,950,000, attacker delta **+4,568,900 microAlgo**.
- `evidence/broadcast_status_dryrun.log` — live `reti_stake.py status` run with
  all preconditions/checks true.
- `evidence/broadcast_stake_dryrun.log` — live mainnet dry-run simulation
  `[dry-run SIM OK]` for validator 130.
- `evidence/negative_control_epoch_same_epoch.log` — live read-only algod
  simulation calling `epochBalanceUpdate()` on pool 3070282511 in the same
  epoch as its `lastPayout`: fails at assert pc=2093 (contract guard).
- `evidence/negative_control_below_min_stake.log` — live read-only simulation
  of `addStake` to validator 130 with a 1 ALGO payment (<500 ALGO minEntry):
  fails at registry assert pc=3714 (minimum entry guard).
- `evidence/local_devnet_reproduction.md` — environment/command/round-by-round
  notes for the exact-bytecode devnet rerun.
- `evidence/markets_and_routes.json` — ALGO price, Pact USDC/ALGO pools/fees,
  Tinyman assets, Allbridge HTTP 500 status, CEX route assumptions/sensitivity.
- `evidence/calculations.md` — full scan/sibling tables, epoch math, capital/net
  arithmetic, min capital, loopability.
- `evidence/unverified.md` — exact UNVERIFIED blockers:
  1. Allbridge Core REST quote (HTTP 500 on 2026-12-22).
  2. CEX account-specific fee tier / withdrawal time / KYC limits (0.1%–0.6%).
  3. Optional target 17 WOOF reward-token ASA opt-in/payout path.
  4. No mainnet epoch time-travel; local exact-bytecode devnet + live dry-run
     used instead.
  5. Maturity dates ±hours from measured 2.95–2.99 s/round.
  6. Algorand tx fee budget conservative (100,000 microAlgo app-call fee);
     actual fee may be lower (slightly better net).
