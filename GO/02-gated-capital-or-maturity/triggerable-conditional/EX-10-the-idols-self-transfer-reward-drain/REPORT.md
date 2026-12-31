# EX-10 — The Idols — Ethereum mainnet

**Verdict:** GO · **Category:** triggerable_conditional
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T01:35Z / Ethereum block 26682250 (ts 2026-12-22T00:08:23Z)
**Dossier:** `extractables/conditional/EX-10-the-idols-self-transfer-reward-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`IdolMain._beforeTokenTransfer` still deletes `claimedSnapshots[_from]` when a 1-NFT holder transfers to itself and then calls `_claimEthRewards(_to)` again, paying `rewardPerGod` a second time out of `allocatedStethRewards`; codehash `0x50e83ed5…` is unchanged at block 26682250. **The bug has been exploited live every day since at least 2026-12-07**: the prior exploit tx `0xd174955d…` at block 26678725 (immediately after the Lido oracle report tx in that block) took **0.170095787 stETH ≈ $252 gross / ≈$250.6 net of gas** via 4 self-transfers + one stETH top-up, confirming both the bug and active MEV/backrun competition.

At block 26682250 the contract is **not currently armed**: `allocatedStethRewards = 0.00025 stETH` < `rewardPerGod = 0.0461411 stETH`, and unallocated stETH is only 2 wei. No live listing is buyable now (0/245 owner-matching listings; all seller pending > allocated). The next daily Lido stETH oracle report (expected **2026-12-22T12:22Z**, exact time/amount UNVERIFIED) rebases IdolMain by ≈0.1704 stETH; an atomic constructor helper can then in one tx call `updateRewardPerGod`, buy listing token **521** (0.18 ETH, approved old marketplace), perform 3 self-transfers + one top-up self-transfer, and return stETH + the Idol to the owner. Simulated at last day's delta: **0.146835623 stETH = $217.55 gross**, gas ≈$2.26, conservative NFT round-trip loss ≈$47.58 → **≈$167.7 net realized** (≈$215.3 if NFT held/resold near cost; theoretical zero-seller-pending max ≈$250.5). Minimum capital ≈**$270** (0.18 ETH NFT + gas) — within $500; no stETH/ETH bridge needed on Ethereum mainnet.

**GO / triggerable_conditional**: the dossier's conditional gate is the permissionless `updateRewardPerGod()` after stETH yield accrues; the next oracle report materializes it in ≈11–12 h and the package executes atomically at that block. The gate cannot be profitably manufactured right now: donation-only manipulation is capped by the 0.00025 stETH existing allocated pool minus residual, <$0.37 before gas.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet chain id 1, block **26682250** (`0x11e41d74…`, timestamp `1797898103` = 2026-12-22T00:08:23Z, baseFee 61,693,665 wei). Header in `evidence/block_header.json`.
- **Deployed code:** `IdolMain 0x439cac149B935AE1D726569800972E1669d17094` codehash `0x50e83ed5daa99f894289865080daed9b0361e1f994eb2916f017dbe036180b65` (identical to dossier/current runtime), source `evidence/IdolMain_verified.sol` (solc v0.8.9). Old marketplace `0x0dD5…` codehash current; new `0x4CE4…` current. `allowAllContracts=false`, `updateCallerReward=100` (1%), `totalSupply=9999`, owner Safe `0x82AF…`.
- **Exact bug path (verified source lines 211–240, 340, 406):** OZ ERC721 `_transfer` calls `_beforeTokenTransfer` before balance update and does not reject `from == to`. For a holder with `balanceOf(_from)==1`: `_claimEthRewards(_from)` runs (pays legitimate pending, sets snapshot), then `delete claimedSnapshots[_from]` sets snapshot 0, then `balanceOf(_to)>0` is true (same address pre-transfer balance 1), so `_claimEthRewards(_to)` computes `1*(rewardPerGod-0)` and transfers `rewardPerGod` from `allocatedStethRewards`. Repeat while `allocatedStethRewards >= rewardPerGod`.
- **Live state read (raw in `evidence/live_state.json`):**
  - `allocatedStethRewards = 250000000000003` wei = 0.000250000000000003 stETH.
  - `rewardPerGod = 46141132898289885` wei = 0.046141132898289885 stETH.
  - `stethPrincipalBalance = 2705366353660779708103` wei; `stETH.balanceOf(IdolMain) = 2705366603660779708108` wei; unallocated = **2 wei**. `currentUpdateReward()=0`.
  - stETH shares held `2159684287254074299784`, total shares `7676010074968803207447913`, total pooled `9615489369785478016203158`.
  - `ownerOf(521)=0x05FC9D69A1c7076C7D6089D640B81134FD32204D` (seller), seller balance 1, `claimedSnapshots=22456686531853493`, pending `23684446366436392` wei (0.0236844 stETH); old-marketplace listing `(seller, 180000000000000000, 0x0)`, `isApprovedForAll(seller, old)=true`.
- **Path reachable?** Not at this instant (self-transfer reverts on `allocated < rewardPerGod`; `buyGod(521)` reverts because seller pending 0.02368 > allocated 0.00025). Fork-proven after simulating the next oracle delta (`170378036155484750` wei added to IdolMain stETH): helper buys 521, 3 self-transfers + 1 top-up self-transfer pay attacker `146835623080343715` wei stETH, seller receives `23701315478927034` wei, residual allocated `91097596214002` wei; NFT returned to owner. Logs `evidence/fork_sim_with_topup.log`, `fork_sim_no_topup.log`, `fork_negative_controls.log`.
- **Live exploit history (post-dossier):** the dossier pinned block 26676156 (2026-12-21T03:45:47Z) where allocated 0.00001057 and unallocated 3 wei. At block **26678725** (2026-12-21T12:21:59Z, the Lido report block) tx `0xd174955dbd5157dadfb6f41e38b56fa9c61de83f8545b383a6b05fff6020e5fa` called `updateRewardPerGod` twice and self-transferred token 5339 four times (+ direct stETH top-up `0.016332725056321468 stETH`), taking **0.1700957871022779 stETH** from IdolMain (gross $252.01 at stETH $1481.57; gas 792,760 × 1.187 gwei = 0.00094139 ETH ≈$1.40; net ≈$250.6). `RewardPerGodUpdated` log history has 84 events since block 26,400,000 with daily winners alternating among at least five caller contracts (`0x7ded…`, `0xa0f1…`, `0xc23a…`, `0x12a4…`, `0xc23b…`, `0x840f…`); report tx vs attack tx indices on recent days: 172→174, 169→170, report tx index 0→attack index 1, 177→178. Details in `evidence/prior_exploits.json`, `lido_oracle_schedule.json`.
- **Difference table:**

| Dossier claim | Live at pin | Difference / correction |
|---|---|---|
| Current block 26676156: allocated `10,574,393,975,645` wei, rewardPerGod `46,122,645,623,355,022` wei, unallocated 3 wei | Block 26682250: allocated `250,000,000,000,003` wei, rewardPerGod `46,141,132,898,289,885` wei, unallocated 2 wei | Oracle report at block 26678725 rebased +0.170378 stETH; attacker drained 4× `rewardPerGod` + top-up, leaving 0.00025 stETH. Bug unchanged, state re-armed only at next report |
| "After ~0.047 stETH accrues (~6.5 h) ... one self-transfer pays ~0.046127 stETH (~$69.28)" | Next report expected ≈12.2 h after pin, adds ≈0.1704 stETH; optimized drain pays 0.1468356 stETH (≈$217.55) incl. seller pending/top-up | Dossier's 6.5 h is elapsed time from last report, not from pin; next report is daily ~12:22 UTC and larger yield gives larger payout |
| "Must be EOA or whitelisted contract because allowAllContracts=false" | Prior exploit used ephemeral address `0x7ded…` with zero code after tx; Solidity constructor has extcodesize 0 so `onlyAllowedContracts(_to)` passes during construction; package uses constructor helper | Dossier overlooked contract-under-construction bypass; allows atomic update+buy+claim in one tx |
| "Current state needs ~6.5h yield accrual then permissionless updateRewardPerGod" | Current unallocated=2 wei; no profitable manufacture by donation; next daily oracle report expected 2026-12-22T12:22Z | Confirmed conditional; donation-only manipulation max net ≈allocated0 0.00025 stETH (<$0.37) before gas |
| Historical block 21,494,371 "executable now" / 100.785 stETH / $332k | Not current state; historical block is 5.3M blocks old; current allocated/principal differ (principal 2,705.3664 stETH; allocated 0.00025) | Historical figure is not live; only current-state extraction counts |
| NFT acquisition: "currently floor liquidity is thin" | 245 live owner-matching listings across old/new marketplaces; **0 buyable now** because every seller's pending > allocated; 116 buyable after ≈0.16 stETH update; chosen token 521 price 0.18 ETH, seller balance 1, pending 0.02368 stETH, approved old marketplace | Quantified acquisition gate; atomic buy inside report-block constructor needed |
| Market prices stETH $1,502.12 | ETH $1,486.74, stETH $1,481.57 at 2026-12-22T00:53Z | −1.4% stETH |
| Gas ~$0.02 current base fee 48.6 Mwei | Current base 61.7–95.3 Mwei; measured helper gas 1,011,720; assumed 1.5 gwei incl priority = **$2.26** | Dossier understated gas cost slightly; still negligible vs $217 |
| Snapshot delete/self-transfer code | Codehash identical and fork simulation reproduces exact payouts | Confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none required — **Ethereum mainnet is the treasury chain**. Gas token is native ETH. If starting from an L2, bridge ETH to Ethereum via Across v3 (e.g. Arbitrum SpokePool `0xe35e9842…` → Ethereum SpokePool `0x5c7BCd6E…`; 0.002 ETH quote output 0.0019870827 ETH, fee 0.0000129173 ETH = 0.65%, 6 s, min 0.000338 ETH; Base SpokePool `0x09aea4b2…` → Ethereum; 0.002 ETH output 0.0019859697 ETH, fee 0.0000140303 ETH = 0.70%, 6 s, min 0.000338 ETH) or canonical rollup bridge (~7 days).
- **Target chain → ETH:** none required — proceeds are stETH on Ethereum mainnet. Swap stETH→ETH on Curve stETH/ETH pool `0xDC24316b9AE028F1497c275EB9192a3Ea0f67022` (`coins[0]=ETH`, `coins[1]=stETH`; `get_dy(1,0,0.2 stETH)=0.199764723916618677 ETH` at block 26682250, ~0.12% slippage/fee; pool balances 11,660.19 ETH / 25,056.32 stETH). Alternatives: Uniswap V3 stETH/WETH, Lido withdrawal queue (1–5 days finality); or hold stETH. For 0.14684 stETH Curve impact is <$0.30.
- **Gas token acquisition:** already ETH on mainnet; no swap.
- **Net repatriated value:** attacker simulated stETH gain `0.146835623080343715 stETH` × $1481.5737 = **$217.55**; gas 1,011,720 × 1.5 gwei = 0.00151758 ETH = **$2.26**; Curve swap cost ≈$0.26 (0.12%); conservative NFT roundtrip loss (buy 0.18 ETH, resell 0.16 ETH less 7.5% royalty → 0.148 ETH, loss 0.032 ETH = **$47.58**) → **$167.72 net realized**; if NFT is held/resold at cost, net ≈$215.03; theoretical zero-seller-pending max ≈$250.52. `evidence/calculations.json`, `bridge_and_exit.json`.
- **Fallbacks:** if Curve fails, use Uniswap V3 stETH/WETH or hold stETH; if NFT needs liquidation and 0.16 floor disappears, hold NFT (still a claim on future rewards) — worst-case illiquidity of 0.18 ETH (~$267.61) is larger than stETH gain, detailed in risk.

## 3. Private mempool / front-running

- **Ethereum mainnet private route (mandatory):** do **not** submit to public mempool. Use **Flashbots Protect `REDACTED`** or **MEV Blocker `https://rpc.mevblocker.io`** as `RPC_URL` for the single deploy tx; for a backrun bundle submit to **Flashbots relay `https://relay.flashbots.net`** with `eth_sendBundle` for the report block (signed raw tx generated locally; no key in command). Existing bots are backrunning the daily Lido report in the same block; exact winning priority/builder tip is UNVERIFIED. The attack tx is a single atomic contract creation; it must land after the report tx in the same block (or first tx after rebase in next block before competitors drain). Package `broadcast/README.md` documents exact commands/env names.
- **Copycat/front-run analysis:** the exploit is a single atomic tx that buys the listed Idol, calls update, self-transfers and returns proceeds/NFT to the deployer. A searcher who sees it in public mempool can copy with their own NFT/tx for the same report block; once `allocatedStethRewards` is drained by the first tx, later txs see `< rewardPerGod` and revert/pay 0. There is no victim to sandwich; the race is a pure same-block MEV/PGA auction against existing daily bots (5 distinct callers observed). Private bundle + tip required; package default private RPC. Expected gross prize ~$217; builder tip reduces net; risk H in matrix.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset (stETH / ETH):** not needed; the execution is already a single atomic constructor paid with owner's 0.18 ETH + gas (min capital ~$270). Could a flashloan of 0.18 ETH cover the NFT purchase? The NFT is retained by the owner after the tx (cannot be sold within the same tx without an approved marketplace listing/transfer dance), so ETH cannot be repaid atomically unless you already own the NFT and use a reuse helper; no standard NFT flashloan exists. Not required.
- **Acquisition-only flashloan:** no ERC-721 flashloan venue for this Idol; cost is only 0.18 ETH (~$267.61), under $500. Flashloan unnecessary.
- **LP/receipt/PT token flashloan:** no receipt/LP token involved; Idol is an ERC-721 and reward accounting is inside IdolMain; stETH only exits to attacker. Irrelevant.
- **Flashloan + collateralized loop:** no stETH lending needed; the 0.18 ETH NFT is the only capital and is retained; no leverage improves yield.
- **Non-atomic substitute:** own 0.18 ETH + gas; NFT purchase currently would revert (seller pending > allocated) so the only feasible route is the atomic constructor buying inside the post-update tx. No across-block flashloan needed.
- **Verdict:** flashloan **unnecessary** (capital ~$270 <$500, atomic single tx); `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** NFT purchase 0.18 ETH = **$267.61** (retained/resellable asset, not burned) + gas 1,011,720 @1.5 gwei = 0.00151758 ETH = **$2.26**; total **≈$269.87** (plus optional Curve swap gas ~$0.15 and builder tip). Well under $500. If using token 9138 at 0.16 ETH, purchase cost $237.88 but seller pending 0.0923 stETH leaves only ~0.076 stETH for one self-claim (~$92 net after costs) — token 521 is optimal net.
- **Budget fit:** yes, $269.87 at risk (NFT + gas) < $500; reclaim NFT via resale (conservative ~$220 recoverable) or keep.
- **Loopability:** `loopable=true` in principle daily: Lido rebases every ~24 h, adding ≈0.17 stETH (≈$250 gross) each report; after the helper returns the Idol to owner, owner retains the 1 NFT and snapshot=rewardPerGod. Repeating daily requires either (a) a reuse helper that receives the already-owned NFT (pre-transfer/approve to a fresh helper address; not included in v1 package, conceptual), or (b) fresh EOA/NFT acquisition each day (cost ~0.18 ETH each day, accumulating NFTs). Binding constraint: daily Lido oracle epoch + same-block MEV race with existing bots; stop condition: lose race (`allocated < rewardPerGod` after someone else drains), listing unavailable, or Lido report delayed/slashing. Cumulative: ~$167–215 net per won day; full annual stETH yield on 2,705 stETH at ~2.3% ≈63 stETH/yr (~$93k) if winning every day; not guaranteed due race. `loops=1` per oracle report in verdict.
- **Decay/sensitivity:** payout scales with oracle delta (±10% → ±$21.75), seller pending changes with rpg (seller snapshot fixed until sale), and NFT resale floor/discount varies; gas/priority tip varies; no protocol fee decay.

## 6. Maximum profit and siblings

- **Optimized live-state max at next report (model delta = last observed 0.170378036155484750 stETH):** total new stETH rewards + initial allocated = `0.170628036155484755 stETH`. With live listing token 521 (seller pending 0.0237013 stETH), seller must receive 0.0237013 stETH; top-up captures residual; attacker receives **0.146835623080343715 stETH = $217.55 gross**, net after gas $2.26 = **$215.29** before NFT resale; conservative net after NFT 0.16 ETH resale/royalty = **$167.72**. If a 1-NFT seller with zero pending were available at 0.0 pending, theoretical max attacker = `0.170628 stETH` = $252.79 gross, minus gas = **$250.52**; no such approved live listing exists now (`listings_scan.json`).
- **Arithmetic:** `evidence/calculations.json`: N=delta+2 wei = 170,378,036,155,484,752; caller=1,703,780,361,554,847 wei; newRewards=168,674,255,793,929,905; rpg1=46,158,002,010,780,527; alloc1=168,924,255,793,929,908; sellerPending1=23,701,315,478,927,034; allocAfterSeller=145,222,940,315,002,874; 3 claims pay 138,474,006,032,341,581; residual 6,748,934,282,661,293; top-up D=39,907,139,119,312,357 wei; final attacker stETH 146,835,623,080,343,715 wei; residual 91,097,596,214,002 wei.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| IdolMain rewards | Ethereum | `0x439cac149B935AE1D726569800972E1669d17094` | stETH principal 2,705.37 + allocated 0.00025; daily yield ~0.17 stETH | **$215.29 net before NFT resale / $167.72 conservative realized** at next report (token 521); theoretical $250.52 | LIVE, daily exploited; not armed at pin | `live_state.json`, `calculations.json`, `fork_sim_with_topup.log` |
| Old IdolMarketplace listing token 521 | Ethereum | `0x0dD5A35fe4cd65FE7928c7b923902b43d6ea29E7` | price 0.18 ETH; seller balance 1, pending 0.023684 stETH; approved | acquisition venue, not a separate bug | live at pin; buyable only after update | `listings_scan.json` |
| New IdolMarketplace | Ethereum | `0x4CE4f4c4891876fFc0670BD9a25FCc4597db3bBF` | only live owner-matching listing token 9725 price 0.96 ETH, seller balance 3, pending 0.1383 | worse net (higher price, higher pending) | live, not chosen | `listings_scan.json` |
| Other 245 live listings | Ethereum | old/new marketplaces | 0 buyable now; 116 buyable after update; token 9138 0.16 ETH but seller pending 0.0923 -> lower net; token 334 0.18 ETH pending 0.0319 -> lower net | acquisition siblings, not protocol siblings | scanned at block 26682250 | `listings_scan.json` |
| Historical block 21,494,371 state | Ethereum | same IdolMain codehash | 100.815 stETH allocated at that block in 2024 | not live; historical only | not executable now | dossier; state has since been claimed/re-based |
| Other chains | — | none | only Ethereum lineage 20 contracts; no cross-chain IdolMain found | 0 | no siblings | dossier lineage; no other EX overlap |
| Duplicate/overlap check | — | only EX-10 mentions The Idols/IdolMain in `extractables/` and `pocs/INDEX.csv` | — | — | none | `extractables/README.md`, `pocs/INDEX.csv`, repo grep |

- **Cap:** monthly/daily stETH yield + MEV race + seller pending and listing availability; current daily cap ≈$215 net; not protocol TVL (principal 2,705 stETH is not withdrawable; only allocated/rewards).

## 7. Timing, locks and maturity

- **Gate:** Lido stETH daily oracle report (TokenRebased) increases IdolMain stETH balance; then permissionless `updateRewardPerGod()` allocates 99% and pays caller 1%. Last 10 reports: daily around 12:21–12:23 UTC, intervals ≈86,388–86,460 s (avg 86,400 s). Last report block **26678725** at 2026-12-21T12:21:59Z; next expected **2026-12-22T12:22:00Z** (≈11–12 h after pin; exact time/rebase delta UNVERIFIED — Lido oracle committee quorum). If missed, following report ≈24 h later.
- **Can we manufacture the gate permissionlessly?** `updateRewardPerGod` itself is permissionless, but requires balance > principal+allocated. Direct stETH transfer (donation) increases balance without principal; donation-only exploit is break-even minus residual and captures only pre-existing allocated (0.00025 stETH) at best: fork test with D=0.04735468 stETH got caller reward 0.00047355 stETH and max one claim rpg 0.04614582 stETH = 0.04661937 < D + gas; exact optimum net ≤ allocated0 0.00025 stETH = **$0.37** before gas (~$1.5–2.3), so not profitable. `depositSteth` increases principal and creates no rewards. Thus the gate cannot be profitably manufactured; must wait for oracle report. `evidence/fork_negative_controls.log`.
- **Locks >24 h:** none for attacker funds; NFT is retained/resellable, gas only; no stETH/ETH bridge. Maturity/gate date = next oracle report 2026-12-22T12:22:00Z (0.49 days from pin; mileage <24 h). Daily repeatable.
- **Dated calendar (T0 = 2026-12-22T00:08:23Z pin; actual run shifts):**

| Phase | Time (UTC) | Action |
|---|---|---|
| T0 | 2026-12-22T00:08Z | Preflight (NOT_READY); prepare EOA with 0 Idols, ~0.18 ETH + gas; watch listings/state; no tx needed |
| T-5..1 min | ~2026-12-22T12:17–12:21Z | Re-run preflight; optionally re-verify token 521 listing/approval or rescan cheapest buyable listing |
| Gate | ~2026-12-22T12:22Z (expected) | Lido TokenRebased report tx; IdolMain stETH balance jumps ~0.17 stETH |
| Same block / backrun | ~12:22Z + 0–1 block | Submit atomic constructor tx via Flashbots Protect/MEV Blocker or builder bundle; it calls update, buys token, drains allocated, returns NFT/stETH |
| Exit | minutes | Curve stETH/ETH swap `0xDC24…` (0.147 stETH→~0.1467 ETH), or hold stETH; no bridge |
| Repeat | next daily report ~2026-12-23T12:22Z | Reuse 1 NFT via reuse helper (not in v1) or fresh EOA/NFT acquisition; daily yield ≈$215 gross |

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: IdolMain owner Safe `0x82AF…` (5-of-8) patches/upgrades, adds whitelist/blacklist or changes `allowAllContracts`; no pause/sweep currently | M | H | Preflight codehash + owner + allowAllContracts + listing approval; act quickly at report; monitor Safe | A migration/upgrade could fix bug before/during; locked? no funds in contract except gas/NFT; if tx reverts atomic |
| Smart contract: self-transfer loop reverts if another holder claims/self-transfers between update and our tx; seller pending > allocated; underflow in `_claimEthRewards` | H if public mempool; L with private atomic tx | M | Atomic constructor does update+buy+claims in one tx, no interleaving; preflight checks `alloc1 > pending1 + rpg1`; abort on revert; gas only | If competitor wins report block, idle until next daily report |
| Smart contract: top-up rounding leaves residual; `depositSteth` vs direct transfer misused | L | L | Uses direct stETH transfer (not depositSteth, which does not create rewards); fork-simulated exact D formula; leaves only 0.000091 stETH residual | None material |
| Market: stETH/ETH depeg or Curve slippage on 0.15 stETH | L | M | Small size; Curve deep 11.7k ETH/25k stETH; hold stETH if discount; Uniswap alt | ~0.12% slippage; a 5% depeg costs ~$11 |
| Market: NFT purchase price/floor/resale illiquidity; 0.18 ETH capital tied in Idol | M | M | Retain NFT as yield-bearing asset; resell at ~0.16 ETH with 7.5% royalty loss ~$47.6; choose low-pending single-NFT listing; worst case if Idol worthless lose ~$52 net vs stETH gain | Thin NFT market (245 listings, 0 buyable now); worst-case cash loss ≈$52.3 if NFT worth $0 |
| Execution: gas/base-fee spike, RPC failure, nonce/key handling, bundle not included | M | M | Private RPC; 1.5 gwei conservative gas model; simulation dry-run/preflight; single atomic tx; abort if not READY | Gas loss only on revert; builder tip could exceed modeled $2.26 |
| MEV/front-running: existing daily bots (5 callers observed) drain report rewards first; public mempool copycat; builder censorship | **H** | H | Flashbots Protect/MEV Blocker + backrun bundle; high builder tip up to economical limit; atomic constructor; preflight abort if already drained | Competitor can win block; probability new entrant wins vs established bots UNVERIFIED; expected net may be much lower if tip competes with ~$217 prize |
| Bridge: none on Ethereum mainnet; if funding from L2, Across/canonical bridge risk | L | L | Fund on mainnet ETH directly; Across fallback canonical/CEX | No bridge needed for main path |
| Regulatory/legal: stETH/Idol/ETH treatment, tax, jurisdiction, sanctions | L | M | Unprivileged self-custody; no KYC/allowlist in contracts; record tx; avoid sanctioned addresses | Generic token/securities/tax risk; not protocol-specific |
| Counterparty: Lido oracle report delay/quorum failure or slashing reduces delta; IdolMain owner key compromise | M | M | Monitor Lido report cadence; delta sensitivity ±10%; preflight reads live state; abort if report delay | If slashing/no report, wait next day; principal still accrues yield over time |
| Token behavior: Idol ERC-721 transfer restrictions (allowAllContracts=false, onlyAllowedContracts(_to)) | M | M | Constructor extcodesize=0 bypasses for helper; owner must be EOA/whitelisted and hold 0 Idols; script checks | If owner is contract/smart wallet not whitelisted, transfer back reverts atomically (gas only) |

**Worst-case loss:** if the atomic tx reverts/loses race: gas/builder tip only (~$2–20 depending tip; no NFT state change because revert). If tx succeeds and NFT becomes worthless/unsellable: pay 0.18 ETH + gas $269.87, receive $217.55 stETH → **net cash loss ≈$52.32** plus any builder tip; if stETH depegs 10% additional ~$22 loss; full capital tied up $269.87. No bridge fees on mainnet path.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names (`RPC_URL`, `PRIVATE_KEY`, `CONFIRM`, optional `TOKEN_ID`/`MARKET`), addresses, expected output, abort conditions, Etherscan links, Curve exit, private-mempool route, rollback.
- `broadcast/run.sh` — preflight + dry-run default (runs local fork simulation `PackageSim.t.sol`, no key needed), `watch` polls until READY, `submit` requires `CONFIRM=YES` + `RPC_URL` + `PRIVATE_KEY`, chain-id 1 check, codehash check, checks listing/owner/approval, simulates exact post-update `alloc1 > sellerPending1 + rpg1` before broadcasting.
- `broadcast/submit.sh` — guarded wrapper requiring `CONFIRM=YES`, `RPC_URL`, `PRIVATE_KEY`.
- `broadcast/src/IdolsExploit.sol` — atomic constructor helper (updateRewardPerGod → buyGod → self-transfer loop → optional direct stETH top-up/update/extra claim → transfer stETH + Idol to owner → refund ETH).
- `broadcast/script/IdolsExploit.s.sol` — Foundry script with `vm.startBroadcast(pk)` reading `PRIVATE_KEY` from env; re-checks live listing/condition and deploys helper with `value == listing.minValue`.
- `broadcast/test/PackageSim.t.sol` — dry-run fork simulation (injects next-report delta if not yet armed; proves 0.146835623 stETH gain, 1 Idol retained).
- `broadcast/unsigned_tx.json` — unsigned deployment tx template (chainId 1, placeholder owner, value 0.18 ETH, measured gas ~1.2M, constructor args; use script to encode real owner).
- `broadcast/foundry.toml`, `broadcast/lib/forge-std/` (vendored).
- **Exact commands:** `RPC_URL="${RPC_URL}" ./run.sh dry-run`; `RPC_URL="${RPC_URL}" ./run.sh watch`; after READY `export CONFIRM=YES; export RPC_URL=REDACTED; export PRIVATE_KEY="${PRIVATE_KEY}"; ./run.sh submit`.
- **Simulation/fork evidence:** `evidence/fork_sim_with_topup.log`, `fork_sim_no_topup.log`, `fork_negative_controls.log`; dry-run preflight verified.

## 10. Verdict and reasoning

**GO — category `triggerable_conditional`.** Bug live and daily-exploited; current state blocked only by the daily Lido stETH oracle report (next expected **2026-12-22T12:22Z**; <24 h). The package atomically executes the permissionless `updateRewardPerGod` + NFT purchase + self-transfer loop + top-up in one constructor tx immediately at/after the oracle report, with **no privileged role** and **≤$500 capital** ($269.87 all-in incl. 0.18 ETH retained Idol + gas). At last day's rebase delta, expected gross extraction **0.146835623 stETH = $217.55**; net after gas **$215.29** (or **$167.72** conservative after NFT resale/royalty). Live-liquidity/listing-capped max with current listings ≈$215.29 net before resale; theoretical zero-seller-pending max $250.52. **Why triggerable_conditional and not executable now:** the state is NOT_READY at pin (unallocated 2 wei, allocated < rewardPerGod); profitable donation manufacture was tested and fails (max net ≤0.00025 stETH <$0.37 vs gas $2+). **What would flip to NO-GO:** miss/block the daily oracle report and lose the race indefinitely (existing bots win every day) so expected win probability/tip-adjusted net falls below $5; IdolMain codehash/allowlist/owner patched; no approved single-NFT listing with pending below post-update allocated; NFT resale illiquidity making net cash negative (if Idol worth <0.1468 ETH); stETH depeg >15%. Residual caveats: daily MEV competition is H likelihood and exact winning builder tip is UNVERIFIED; exact next oracle time/delta UNVERIFIED; prior exploit proves daily drain, so speed/private bundle is essential.

## 11. Evidence index

- `evidence/block_header.json` — Ethereum block 26682250 header (`0x11e41d74…`, ts 1797898103).
- `evidence/live_state.json` — raw pinned `cast call` results (IdolMain values, stETH balances/shares, token 521 listing/owner/pending/approval), prices and timestamps.
- `evidence/code_hashes.json` — IdolMain/stETH/marketplace code hashes & sizes; source metadata.
- `evidence/IdolMain_verified.sol` — verified source (solc 0.8.9) with vulnerable `_beforeTokenTransfer`.
- `evidence/prior_exploits.json` — RewardPerGodUpdated history (84 events), last 10 report blocks vs attack tx indices, prior tx `0xd174955d…` detailed stETH flows, 0.170095787 stETH extracted.
- `evidence/lido_oracle_schedule.json` — last 10 TokenRebased reports, intervals, average 86,400 s, expected next report 2026-12-22T12:22Z, computed IdolMain daily gain.
- `evidence/listings_scan.json` — 245 live owner-matching listings, 0 buyable now, 116 buyable after update, token 521 details, marketplace/approval/pending data.
- `evidence/fork_sim_no_topup.log`, `fork_sim_with_topup.log`, `fork_negative_controls.log` — fork tests at block 26682250 (with simulated next rebase delta; negative controls buyGod now reverts, holder self-transfer now reverts, donation manufacture unprofitable).
- `evidence/calculations.json` — exact integer wei arithmetic, USD conversion, gas, NFT resale sensitivity.
- `evidence/bridge_and_exit.json` — Ethereum mainnet no-bridge route, Curve stETH/ETH quote/reserves, NFT resale/royalty assumptions, gas model.
- `evidence/UNVERIFIED.md` — exact blockers: next oracle time/delta; MEV race/tip; NFT listing & resale liveness; prior ephemeral-caller trace; owner patch; off-chain OpenSea listings unavailable.
