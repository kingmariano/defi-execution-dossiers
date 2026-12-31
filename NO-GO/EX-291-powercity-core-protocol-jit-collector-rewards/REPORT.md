# EX-291 — POWERCITY Core Protocol — PulseChain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:58:25Z / PulseChain block 28435298
**Dossier:** `extractables/conditional/EX-291-powercity-core-protocol-jit-collector-rewards.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`CollectorHelper.collect()` is permissionless and calls `distributeFees()` on 5 collectors, which
push accrued fees into `Staker.distributeReward()`. `Staker` credits the whole amount to current
`ampShares` with no time-weighting/lock, while `createStakeWithWatt`/`withdraw` have no lock, so a
same-tx PulseX WATT flash swap → stake → `collect()` → claim → withdraw inflates `ampShares` and
captures ~3.7–4.1% of the distribution for a 0.29% flash fee. The bug is real and fork-verified
(reproducing the dossier's historical +$36.8 net at block 28074945), **but at fresh pin 28435298
pending claimable fees are only $17.31**, below the **$298.16** exact break-even; a 90% borrow
yields $0.64 rewards vs **$11.60** fee (**−$10.96 net**). Net ≥ $5 requires pending ≈ **$439.57**.
**NO-GO (no_go)** today; the gate is event-driven fee accrual, not a scheduled maturity, and the
dossier missed the $13.54–$17.31 of pending LQTYStaking gains behind its zero collector balances.

## 1. Dossier re-derivation against live state

- **Chain/addresses:** PulseChain chain id 369. Staker
  `0xa42BadB71271e9A460ED93C501308ECaab770c37` (13,354 B, keccak
  `0x57a83872fffb3835bed1b8b2d67e0c2985cc0439405b0f78be59f5f5ae61aa28`; verified Solidity 0.8.18
  source). WATT `0xDfdc2836FD2E63Bba9f0eE07901aD465Bff4DE71` (3,202 B). PulseX WATT/WPLS pair
  `0x956f097E055Fa16Aad35c339E17ACcbF42782DE6` (11,374 B, keccak
  `0x4d65271e337c3dbadc69a005b2aa77df8eb7025ab1b5ab3dddb13585b87f4aa5`; token0 WPLS, token1
  WATT, 0.29% fee = 29/10000 in verified `PulseXPair`). CollectorHelper
  `0xc66E6c80273de9596651CD953c0221FbaFA190Aa` (1,718 B, keccak
  `0x2c87fd574d3700e2ac3a1f3bc8bf04e8d836c7b5b609e7e56c0eaeefbafa7808`; verified source:
  `collect()` loops `collectorList` and calls `Collector(c).distributeFees()` with no access
  control). Operator is 2-of-4 Safe `0x7aaCD6CCBD3EBA71B8078B0C2429fa4c8F2d080D`;
  `queueSeconds()=0`.
- **Bug path in deployed code:** `Staker.distributeReward` (external nonReentrant, reward asset
  must be whitelisted) does `_rewardDistributed += amount; _rewardIndex += amount*1e18/ampShares;`
  with no duration/snapshot. `createStakeWithWatt` calls `SafeTransferLib.safeTransferFrom(watt)`,
  increments `_tokenId/stakeCount`, mints NFT, computes `_ampValue = wattToAmp(wattValue)`
  (`sqrt(2e18*(wattValue+wattReserve)) - ampSupply`), adds `_ampValue` to `ampSupply` and
  `ampShares`, and `_depositFor` sets `_rewardIndexOf` to the current index (so no past rewards).
  `withdraw` returns `wattBalance` and subtracts `ampToWatt(ampBalance)` from `wattReserve`, so the
  principal is fully returned; the attacker only needs the flash fee in WATT. `claimAllRewards`
  transfers `ampBalance * (index-indexOf)/1e18` of every reward asset to `msg.sender`.
- **Fresh live state at block 28435298:** `ampSupply=82708481524678782947865`,
  `ampShares=70666572525147356192040`, `wattReserve=3420346458059065788190593652`,
  `stakeCount=2858`, all **identical** to dossier snapshot block 28419668. Pair reserves:
  WPLS `899,277,213.9700351` / WATT `252,510,083.7495812` / LP totalSupply
  `458,003,149.414` (vs dossier pin WPLS 899,325,971.40 / WATT 252,496,018.19; −$48.8k WPLS
  raw? i.e. −0.0054% WPLS, +0.0056% WATT — effectively unchanged).
- **Fresh fork evidence (`evidence/fork_tests.log`):**
  - Historical block **28074945**: PASS, reproduces dossier exactly—attacker receives PLSX
    `14,442,692.140178733`, PXDC `2.407063745514898945`, HEXDC `0.39969729` (8d), HEX
    `1043.43358461` (8d); pays fee `786,368.9044373607 WATT`. At current prices rewards $50.63,
    fee $13.80, **net +$36.83** (dossier said $49.04/$13.70/+$35.34 at older prices).
  - Fresh block **28435298**: PASS; full JIT loop (borrow 90% = 227,259,075.3746 WATT, stake,
    `collect()`, claim, withdraw, repay ceil(B×10000/9971)=227,920,043.500... WATT, fee
    660,968.126 WATT) returns PLSX `94,028.048758297321254437`, PXDC `0.095131763618932106`,
    HEXDC `0.09565075`, HEX `112.10422896` = **$0.638** gross vs **$11.602** fee = **−$10.964**.
- **Major dossier error:** the dossier checked collector *spot* token balances (zero) and
  concluded pending fees = 0. In fact the collector contracts have staked positions in two
  `LQTYStaking` contracts: `0xd92DF13b6cd9eA8fc116b1865D2d72Be41d74B1a` (pulseX=PLSX,
  lusdToken=PXDC) for collector1 `0xf7f49...`, and `0xCeC2c718ceFdb3A515D3CC22e430b46933922CE4`
  (pulseX=HEX, lusdToken=HEXDC) for distributor `0x6845...`. Live view calls at pin:
  `getPendingETHGain(collector1)=2,551,795.937007041279523458 PLSX`, `getPendingLUSDGain=2.581749287461259775 PXDC`,
  `getPendingETHGain(0x6845)=3,042.35938157 HEX`, `getPendingLUSDGain=2.59609128 HEXDC`; total
  **$17.3125**. At dossier snapshot 28419668 pending was already **$13.54**. Calling `collect()`
  on fork moved exactly those amounts into Staker. Dossier's `collector balances zero` statement
  is technically true but incomplete; its conclusion no immediate profit is still true because
  $17.31 ≪ break-even $298.16, not because pending=0.

| Dossier claim | Fresh live observation | Difference |
|---|---|---|
| PoC at 28074945: 2/2 PASS, $49.04 rewards, $13.70 fee, +$35.34 | exact raw balances reproduced; current-price $50.63 rewards, $13.80 fee, **+$36.83** | prices changed; mechanism exact |
| At 28419668 pending = 0 (collector token balances zero) | spot balances 0 but LQTYStaking pending = **$13.54** at 28419668 and **$17.31** at 28435298 | **dossier missed staked LQTYStaking gains**; 10.36 days since last collect (block 28348758, 2026-12-19 17:15Z) accrued $17.31 |
| State at 28419668: ampSupply/ampShares/wattReserve/stakeCount | identical at 28435298 | unchanged |
| Pair reserves at 28419668: WPLS 899,325,971.40 / WATT 252,496,018.19 | 899,277,213.97 / 252,510,083.75 | ~0.005% drift |
| Break-even ~$230–$320 at 90% | exact 90% break-even **$314.86**; optimal-borrow break-even **$298.16**; net ≥$5 needs **$439.57** | agrees with range, adds $5 threshold |
| Historical: 1,975 txs, 121 >$260, 15 >$1,100, largest $3,984 | recent window (27M→28435298, Jul15–Dec19): 49 distribution blocks, total $4,305.05; **3** ≥$298.16 (Sep15 $1265.93, Nov5 $364.32, Nov16 $1150.98); last 30d 6 collects $194.15 max $108.59; last qualifying 43.3 days ago | all-time counts UNVERIFIED; recent flow mostly below threshold |
| Pending fees accrue for next collect | **event-driven, not time-linear**: rolling/warping 1–180 days on fork changes pending by 0; pending jumps at `increaseF_*` events ($0 at 28348759 → $6.64 at 28380000 → $13.54 at 28419668 → $17.31 at 28435298) | no deterministic epoch/time schedule |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → PulseChain:** Official PulseChain Bridge (OmniBridge+AMB), code present on both chains
  at pins (1,222 B): Ethereum token mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D` →
  PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`; Ethereum PLS mediator
  `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF` → PulseChain PLS mediator
  `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996`. Recommended: bridge **DAI** (PulseChain DAI
  `0xefD766cCb38EaF1dfd701853BFCe31359239F305`); published **0% inbound**, min **0.018 DAI**,
  ~**14–19 min**, Ethereum gas ~$0.02 (live 57.4m wei); failure: validator/admin upgrade, relay
  delay, wrong domain; fallback CEX (no LiFi/Relay chain 369 per EX-27 2026-12-22).
- **Gas token PLS + WATT fee:** bridge ~$14 DAI; swap ~$0.05 to PLS/WPLS for gas; swap ~$11.6 to
  WATT on PulseX pair `0x956f...` (0.29% fee + <0.3% slippage on the $4.4k/side pool). Minimum
  DAI bridge 0.018 is trivial; PLS-via-ETH mediator minimum 0.018 ETH (~$27.72) is avoidable by
  bridging DAI and swapping. At current NO-GO nothing is sent.
- **PulseChain → ETH:** swap PLSX→WPLS on `0x1b45b9...` (~$1.35M), PXDC→PLSX on `0xabb365...`
  (~$1.4k; 9mm PXDC/DAI ~$3.8k fallback), HEXDC→HEX on `0x9756F0...` (~$12.6k), HEX→WPLS on
  `0x19BB45...` (~$451k), WPLS→DAI on `0xE56043...` (~$631k); bridge DAI via PulseChain token
  mediator `0x4fD0...` → Ethereum `0x1715...`; published **0.30% outbound**, min **0.018 DAI**,
  ~**12–16 min** + Ethereum claim tx (~$0.02); fallback CEX/WPLS route. Live exit pool reads in
  `evidence/exit_pools_onchain.json`.
- **Net repatriated value:** at current pending, attack net is −$10.96 before any bridge.
  For a future qualifying event (pending ≥$439.57), gross reward share ≈$18 at max borrow; exit
  swap fees ≈$0.05–0.10, bridge 0.30% ≈$0.05, Ethereum claim gas ≈$0.02 → net still >$5. A single
  large PXDC component needs staged/9mm exit due to shallow $1.4k pool. Details:
  `evidence/cross_chain_routes.md`.

## 3. Private mempool / front-running

- **No private mempool on PulseChain:** no Flashbots Protect, MEV Blocker, bloXroute Protect,
  Merkle/Titan or documented sequencer private endpoint found. Mitigation: submit through direct
  RPC/own node/validator with no public announcement, tight timing after fee accrual; attack tx is
  atomic (flash swap + stake + collect + claim + withdraw + repay in one `uniswapV2Call`).
- **Copycat/race:** `collect()` is permissionless; any bot can call it and take the ~4% JIT share
  first. If another `collect()` lands before ours, `claimAllRewards` yields ~0; the on-chain
  `MIN_REWARD` guard reverts the whole flash swap, limiting loss to gas (~$0.007). Without the
  guard, a copycat could cause us to lose the entire flash fee (~$11.60 at 90% borrow). Because
  `collect()` can be called at any time, there is no exclusivity on accrued fees; race risk is
  material near the threshold. Details: `evidence/private_mempool.md`.

## 4. Flashloan feasibility

**Final determination: feasible (PulseX V2 WATT/WPLS flash swap), but not profitable at current
pending; no other lender holds WATT.** Tested hypotheses with exact numbers:

1. **Atomic flashloan of required asset (WATT):** PulseX V2 pair `0x956f097E...` (`swap`, 0.29%
   fee = 29/10000, verified source). Live reserves at pin: `899,277,213.9700351 WPLS` /
   `252,510,083.7495812 WATT`; max borrow `r1-1` WATT; repayment
   `ceil(B*10000/9971)` WATT inside `uniswapV2Call`; principal returned by `Staker.withdraw`.
   90% borrow `227,259,075.3746 WATT` → fee `660,968.126152 WATT` = **$11.602** at live WATT
   $1.7553e-5 (pair-derived $1.7459e-5 → $11.54). Fork-tested at both pins in
   `evidence/fork_tests.log` (borrow, stake, collect, claim, withdraw, repay exact).
   - No Aave V3 Pool code at `0x794a6135...` on PulseChain (code 0); Morpho Blue
     `0xBBBB...` code 0; canonical Balancer V2 Vault `0xBA1222...` has code (24,512 B) but
     `WATT.balanceOf(Vault)=0` → no WATT liquidity; only PulseX WATT/WPLS pair (plus tiny
     WATT/DAI $53 and WATT/COM $3 pools, unusable as flash lenders). So PulseX pair is the
     feasible lender.
2. **Acquisition-only flashloan:** unnecessary/harmful — the pair flash swap directly borrows
   WATT; borrowing WPLS and swapping to WATT adds a second 0.29% fee + slippage; the flash fee
   WATT (~$11.60) is the only working capital and must be pre-supplied by the attacker.
3. **LP/receipt/PT token flashloan:** LP token is the pair itself (`totalSupply 458,003,149.41`);
   no external LP flash lender exists, and mint/burn inside `swap` callback is blocked by the
   pair's `lock` modifier (`UniswapV2: LOCKED`). A non-flash solution with own $500 WPLS/WATT
   inventory minted into LP (1.5× `wattEquivalent` bonus) captures 0.7273% of pending =
   **$0.1259 gross**, gas 2.5M ≈ $0.0077 → **$0.118 net if inventory is sunk/free**; but acquiring
   $500 of WATT/WPLS from scratch loses ~$14 on a $250 WATT buy (5.6% one-way; ~$28 round trip)
   and ~$25–30 on exit, far above $0.12 (negative all-in).
4. **Flashloan + collateralized loop:** not applicable — no collateral market or recursive loop;
   principal is fully returned by `withdraw`; no leverage benefit beyond one JIT stake.
5. **Cross-chain / non-atomic variant:** no; attack is atomic on PulseChain and needs no bridge
   in the exploit tx. Non-atomic alternative (hold WATT/LP across accrual) is just being a normal
   staker and requires capital/price risk; not a better route.
6. **Final:** **feasible** (`flashloan_feasible=true`, provider PulseX WATT/WPLS pair, asset WATT,
   amount up to 252,510,083.75 WATT, fee 0.29%, repayment ceil(B×10000/9971) WATT, fee at 90%
   $11.60). Net at current pending is negative; break-even pending **$298.16**, net≥$5 pending
   **$439.57**.

## 5. Minimum capital and loopability

- **All-in minimum capital:** flash-swap fee WATT at 90% borrow `660,968.126 WATT` =
  **$11.602** + gas ~2.19M × 6.25004e14 wei/gas = 1,368.75 PLS ≈ **$0.0067** → **$11.61** on
  PulseChain. Onboarding from Ethereum via DAI bridge adds Ethereum gas ~$0.02 + bridge 0% +
  DAI→WATT swap ~0.3% (~$0.04) → ~$11.7 all-in; far below the $500 budget. (If using max borrow
  fee $12.89 + gas = $12.90.)
- **Loopability:** not loopable in one state: after one `collect()`, pending resets to zero and
  the same flash fee produces zero reward. **loops=0** profitable cycles now. The fee stream is
  repeatable only at future organic fee-accrual events (`increaseF_*` calls), which are
  event-driven; rolling 1/7/30/90/180 days on a fork yields identical pending (zero time accrual).
- **Cumulative profit curve / time to $5:** at current pending $17.31, 90% borrow net −$10.96;
  optimal borrow is 0 (max net $0). Break-even pending **$298.16** (tiny optimal B; $314.86 at
  90%); net ≥$5 needs pending **$439.57**. Historical window Jul 15–Dec 19 2026: 49 distributions
  totaling $4,305.05; 3 events exceeded $298.16 (Sep 15 $1,265.93 → net ~$38.6; Nov 5 $364.32 →
  net ~$1.94; Nov 16 $1,150.98 → net ~$33.9; using current state). Last 30 days: 6 events
  $4.63–$108.59, all below break-even. Last qualifying event was **2026-11-16** (43.3 days before
  pin); last collect Dec 19 17:15Z; pending grew to $17.31 by Dec 30 (≈$1.67/day indicative, but
  accrual is jumpy and last 10 days had no collect). At that indicative rate $439.57 would take
  ~253 days (~2027-09-09), but this is **not a stated maturity** and historical flow is declining;
  no exact maturity date can be derived from live state. **No deterministic loop/maturity.**

## 6. Maximum profit and siblings

- **Optimized trade size:** exact `wattToAmp` integer optimizer over B ∈ (0, r1):
  | pending D (USD) | optimal B (WATT) | share | fee USD | max net USD |
  |---:|---:|---:|---:|---:|
  | 17.31 (live) | 0 | 0% | 0 | **$0.00** (90% borrow: −$10.96) |
  | 298.16 | ~small | ~0 | ~0 | $0.00 (break-even) |
  | 364.32 | ~99.9% reserve | 4.069% | $12.89 | **$1.94** |
  | 439.57 | ~99.9% reserve | 4.069% | $12.89 | **$5.00** |
  | 1150.98 | ~99.9% reserve | 4.069% | $12.89 | **$33.95** (dossier event; +$36.83 at 28074945 old state) |
  | 1265.93 | ~99.9% reserve | 4.069% | $12.89 | **$38.62** |
  Current pending $17.31 gives $0 positive net with flash or fresh capital; maximum extractable
  at current state is **$0.00 all-in** (best alternative: $500 sunk LP inventory nets $0.118
  gross of acquisition, or $0.00 after acquisition slippage). `max_profit_usd` in verdict records
  the $0.12 sunk-inventory ceiling; expected profit now is $0.
- **Sibling table:**
  | target | chain | address | liquidity/TVL | est. extractable | status | evidence |
  |---|---|---|---|---:|---|---|
  | Staker JIT fee capture (all 9 reward assets) | PulseChain | `0xa42Bad...` | pending $17.31; WATT pair $8.8k; distributions historical | $0 now; $5+ only when pending ≥$439.57 | live, fork-verified | `evidence/live_state.json`, `calculations.json` |
  | Collector1/LQTYStaking PLSX/PXDC | PulseChain | `0xf7f4...`/`0xd92D...` | pending $11.02 | included above | live | `pending_rewards.json` |
  | Collector2/dist/ LQTYStaking HEX/HEXDC | PulseChain | `0xc4D6...`/`0x6845...`/`0xCeC2...` | pending $6.29 | included above | live | same |
  | Other chains / clones | — | — | none | $0 | single Staker deployment; DefiLlama PulseChain only | result JSON/dossier |
- **Cap:** WATT pair depth $8.8k caps flash borrow at 252.5M WATT; pending fee accrual cap is
  organic fee flow; exit PXDC/PLSX pool $1.4k caps large PXDC rewards. No other Staker/reward
  contract siblings.
- **Overlap:** `pocs/INDEX.csv` only EX-291 names POWERCITY/these addresses; no EX-01…EX-223
  report references them; known EX-400/401 vs EX-51 and EX-371 vs EX-150 duplicates are unrelated.
  `evidence/siblings_overlap.md`.

## 7. Timing, locks and maturity

- **Width of gate:** no lock on stake; the gate is **pending fees in LQTYStaking > $439.57**
  (net≥$5) or >$298.16 (break-even), and being first to call `collect()`. `collect()` is
  permissionless and can be triggered by anyone; it cannot be manufactured profitably (depositing
  own rewards gives attacker ~4% of what it deposits and splits/keeps the rest, losing ~96%).
- **Next accrual date:** **no deterministic date** — `LQTYStaking` gains only change when
  external contracts call `increaseF_ETH`/`increaseF_LUSD` (event-driven protocol fee
  distributions). Fork roll/warp 1/7/30/90/180 days produces zero change in pending. Historical
  events and pending jumps are in `evidence/accrual_history.log` and
  `evidence/dist_summary.json`: $0 at 28348759 (Dec 19) → $6.64 at 28380000 → $13.54 at 28419668
  (Dec 28) → $17.31 at 28435298 (Dec 30); last distribution Dec 19; last qualifying Nov 16.
- **Dated calendar:** T0 now (Dec 30 2026, pending $17.31) → monitor LQTYStaking pending / transfer
  logs; when pending ≥$439.57 and not yet collected → same-block/atomic flash attack (or sandwich
  a pending collect tx) → claim rewards → swap to DAI → bridge ~12–16 min to ETH → claim on
  Ethereum. Current indicative extrapolation at observed ~$1.67/day would be ~8–9 months, but flow
  is irregular/declining and the last qualifying event was 43 days ago; no exact maturity.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Staker/pair code upgrade or pause; unverified wrapper collectors | L | H | codehash checks at pin; verified Staker/Pair/Helper/LQTYStaking; fork-tested exact path; wrapper bytecode unchanged since PoC | MEDIUM (wrapper sources unverified) |
| Market: WATT price rises (flash fee cost rises), reward token price/slippage, PXDC pool shallow | M | H | live price reads; optimize B; exit pools read; PXDC cap | M |
| Execution: flash fee WATT missing/insufficient; tx reverts; gas spike | M | L | `FEE_WATT`/`revert` guard; pre-fund fee; gas $0.0067; preflight checks | low |
| MEV/front-run/copycat: permissionless `collect()` front-run drains pending; public mempool | H | M | no private mempool on PulseChain; atomic tx + `MIN_REWARD` guard reverts (loss ≤ gas ~$0.007); direct RPC submission | M (race prevents capture) |
| Timing/fee accrual: pending never reaches $440 or decays/owner changes flows | H | H | only execute when live pending > threshold; monitor; current NO-GO | H |
| Bridge: OmniBridge upgradeable 5-of-8 validators, relay delay, outbound 0.30%, DAI liquidity | L | M | bridge only small profit; verify fee live; fallback CEX/other route | M |
| Regulatory/legal: PulseChain jurisdiction, bridged assets, stablecoin/securities/sanctions | L | M | clean wallet, no mixer, tiny size, own legal review | M |
| Counterparty: operator 2-of-4 Safe; `queueSeconds=0` allows instant toggle/disable reward assets or change operator; could stop distributions; LQTYStaking reward flow controlled externally | M | H | codehash/queueSeconds monitor; attack only on live pending; no funds locked | M |
| Token behavior: reward tokens PLSX/PXDC/HEX/HEXDC standard ERC20, no fee-on-transfer found; WATT staking/withdraw exact; Staker nonReentrant | L | L | balances/decimals verified in fork; ensure token transfers succeed | low |

- **Worst-case loss:** with guard, gas only ≈ **$0.0067** per reverted attack (plus ~$0.02
  Ethereum gas if a bridge leg was initiated by mistake; bridge is separate from atomic attack).
  If fee WATT is pre-funded and attack reverts, fee WATT (~$11.60) sits in the attacker contract;
  `rescue(WATT, EOA)` recovers it (only recipient) — no protocol loss. Without guard, copycat
  could cause loss of the $11.60 flash fee; guard is mandatory. No principal is locked at risk.

## 9. Execution package

`broadcast/`:

- `PulseJitExploit.s.sol` — standalone Foundry script (solc 0.8.18); `PulseJitAttacker` holds
  constants, `setGuard(tokens,minAmounts,recipient)`, `attack(borrowWatt)`:
  pair.swap → `uniswapV2Call` approver/stake/collect/claim/guard/withdraw/repay; post-swap sweeps
  rewards to recipient; `rescue(token,to)` only recipient. `PulseJitScript.run()` reads
  `PRIVATE_KEY`, `BORROW_WATT`, optional `MIN_*` envs (default 0), validates reserves, starts
  broadcast, deploys, sets guard, checks/transfers fee WATT from EOA to attacker, calls attack.
- `run.sh` — [1] chain 369; [2] codehash Staker/Pair/Helper; [3] live state + LQTYStaking pending
  view reads; [4] exact integer optimizer computes pending USD, optimal B, net; gate
  `MIN_PROFIT_USD=5` (live net 0 aborts); [5] computes 90% anti-copycat `MIN_*` reward guards;
  [6] dry-run default / broadcast gate; [7] sender fee WATT balance check; [8] broadcast with
  `--hardfork cancun` only if `CONFIRM_BROADCAST=YES`. Supports forced `BORROW_WATT` for
  inspection.
- `README.md`, `addresses.json`, `foundry.toml` (optimizer 200), `unsigned_txs.json` (unsigned
  attack calldata template + `setGuard`/`rescue`).

**Commands (env names only):**
```bash
cd execution-campaign/reports/EX-291-powercity-core-protocol-jit-collector-rewards/broadcast
export RPC_URL=https://rpc.pulsechain.com PRIVATE_KEY=<funded-pulsechain-eoa-key>
./run.sh    # preflight -> computes PENDING_USD=17.31 NET_USD=0 -> aborts at $5 gate
# inspect forced 90% simulation (requires sender fee WATT; see README):
MIN_PROFIT_USD=-100 BORROW_WATT=227259075374623034205638176 MIN_REWARD_SCALE=0 ./run.sh
# only if pending fees grow > ~$440 and run.sh preflight passes:
CONFIRM_BROADCAST=YES ./run.sh
```
- **Expected output at current state:** preflight prints codehashes OK, `ampSupply=...`,
  `pending PLSX=2551795937007041279523458 PXDC=2581749287461259775 HEX=304235938157
  HEXDC=259609128`, `PENDING_USD=17.312473`, `NET_USD=0.000000`, `BORROW_WATT=0`, then
  `ABORT ... < MIN_PROFIT_USD $5`. Fork proof (`evidence/fork_tests.log`): fresh 28435298
  rewards $0.638, fee $11.602, net −$10.964; historical 28074945 rewards $50.63, fee $13.80,
  net +$36.83.
- **Abort conditions:** all in run.sh + script (`FEE_WATT`, `BORROW_OUT_OF_RANGE`, `MIN_REWARD`,
  `ONLY_PAIR`, `AMOUNTS`, `WATT_SHORTFALL`); broadcast refused if all min guards zero, sender
  lacks fee WATT/PLS, or `CONFIRM_BROADCAST≠YES`. Script fails if fee transfer fails.
- **Simulation/fork evidence:** `evidence/fork_tests.log`, `fork_trace_fresh.log`,
  `accrual_history.log`, `accrual_horizons.log`.
- **Private-mempool submission:** none on PulseChain; run.sh broadcasts via `RPC_URL` (use direct
  RPC/own node); there is no private endpoint to name.
- **Rollback/exit:** attack tx atomic; if revert, only gas lost. If fee WATT transfer lands in
  attacker contract and attack reverts, call `rescue(WATT, EOA)` (only recipient). If attack
  succeeds, rewards in EOA; swap/bridge route in §2; no lock, no admin withdrawal.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — confidence MEDIUM** (auxiliary collector/distributor sources unverified and
future fee accrual is event-driven; live Staker/Pair/Helper/LQTYStaking state, codehashes, fork
math and current economics fully verified). Decisive blockers: (1) current pending claimable fees
are **$17.31** vs exact break-even **$298.16**; 90% flash attack nets **−$10.96**, optimal borrow
is 0; net ≥$5 needs pending **$439.57**; (2) accrual is event-driven (rolling 1–180 days yields
zero), not a scheduled epoch, so no deterministic maturity date; recent window has only 3/49
events ≥break-even and none in last 43 days, last 30 days max $108.59; (3) trigger cannot be
manufactured profitably (self-funding returns ~4% of deposited fees, ~96% loss) and
permissionless `collect()` is copycat-raceable. The dossier's "pending=0" was wrong (missed
$13.54–$17.31 staked in LQTYStaking) though its no-profit conclusion at snapshot was right for a
different reason. What would flip to GO: live pending claimable rewards ≥ **$439.57** (or WATT
fee cost falling ~≥3× / pair depth growing such that threshold drops) with no competing collect,
making a single atomic flash-swap attack net ≥$5 within budget; monitor `getPendingETHGain`/
`getPendingLUSDGain` and `collect()` events. Residual caveat: wrapper collector sources
unverified; bridge fee/time published not live-quoted.

## 11. Evidence index

- `evidence/pinned_block.json` — PulseChain pin 28435298 hash/timestamp, historical pins.
- `evidence/live_state.json` — code hashes, Staker state (ampSupply/ampShares/wattReserve/
  stakeCount/rewardTokens), pair reserves, collector list/token lists/zero spot balances.
- `evidence/pending_rewards.json` — LQTYStaking view calls (both contracts, exact pending),
  fork-measured distribution at pin ($17.3125), dossier-pin pending ($13.54).
- `evidence/calculations.json` — exact optimizer, break-even $298.16, net≥$5 $439.57, 90%/−$10.96,
  historical event nets, $500 LP inventory math, fee/slippage, dossier historical attack.
- `evidence/fork_tests.log` — fork tests at fresh 28435298 and historical 28074945 (2 PASS).
- `evidence/fork_trace_fresh.log` — full call trace of `collect()` at fresh pin showing LQTYStaking
  `unstake(0)` sources and Staker `RewardDistribution` transfers.
- `evidence/accrual_history.log`, `accrual_horizons.log` — pending at historical blocks and
  roll/warp horizon proof (no time-linear accrual).
- `evidence/dist_history_since_27m.json`, `dist_summary.json` — 49 distribution blocks, $4,305.05,
  3 qualifying events, last 12.
- `evidence/exit_pools_onchain.json`, `prices.json`, `code_hashes.txt`.
- `evidence/cross_chain_routes.md`, `private_mempool.md`, `siblings_overlap.md`,
  `dossier_reconciliation.md`, `UNVERIFIED.md`.
- **UNVERIFIED:** wrapper collector/distributor source (bytecode stable + fork traced);
  OmniBridge live fee/time (published measurement; code verified both chains); all-time historical
  stats (only 27M→pin re-derived); future fee accrual schedule; large PXDC exit slippage;
  private RPC latency (no tx sent).
