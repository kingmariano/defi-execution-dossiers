# EX-186 — Colors — Sonic (chain 146)

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:58:56Z / Sonic block 84578816
**Dossier:** `extractables/conditional/EX-186-colors-blue-oracle-twap.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The `BlueInThbOracle` fixed-window TWAP reset is live on Sonic and the `Treasury` is **172 epochs behind**
(`epoch=1829`, `nextEpochPoint=1793232000` vs block timestamp `1798143637`), not merely stale for the single
expansion the dossier described. An unprivileged attacker anchors the oracle before the next 8h boundary,
manipulates wS/BLUE for one block interval, then calls `Treasury.allocateSeigniorage()` and walks all **172
stale epochs** (one call per block), minting max 2.4% BLUE per epoch, claiming Boardroom rewards every ≤7
epochs, and dumping ~1,004,488 BLUE across both wS/BLUE pools. Fresh fork at pin `84578816` yields
**+655.431212737760 wS net** (vs dossier's 45.272 wS single-epoch claim). After Shadow V3 wS/USDC roundtrip,
GREEN salary sale, Sonic gas and L1/bridge costs, **expected net now ≈ $15.62** on **~$156.90 minimum
capital** (<$500 budget), no lock >24h; next gate is the next 8h boundary (2026-12-25T00:00:00Z at pin).
GO.

## 1. Dossier re-derivation against live state

- Protocol: Colors (Treasury proxy `0xd8C33f436f3f14E424b3c61043c73c3365De20c2`, implementation
  `0xa588f7806a758d76d64b7f66a3963dea3bec2647`; Boardroom proxy `0x065442DD421D7bC6a1F6a193872882C61d159947`,
  implementation `0x139eaeAAf2A8066F0e86A00C78f730B87C302682`; BlueInThbOracle
  `0x06666C289c6166Dc2EedAA8dB42C4451aCe78238`). Live codehashes at pin `84578816`:
  Treasury proxy/impl `0xd70ce39d...d392` / `0xe98726d5...2ab2`; Boardroom impl `0x6aef813b...be61`;
  BlueInThbOracle `0x3c807479...684e`; BLUE token `0x8a341243...715d`; wS/BLUE DeFive pair
  `0x6571e240...85a6`; old pair `0x195974f0...7df`. All unchanged from dossier lineage; State still stale.
- Bug path (verified in source `Treasury.sol`, `Epoch.sol`, `Oracle.sol`, decompiled oracle):
  1. `BlueInThbOracle.update()` is `external checkEpoch`; when `block.timestamp >= nextEpochPoint` any caller
     passes. `Epoch.checkEpoch` advances `lastEpochTime` to the grid boundary in a loop. At fresh pin oracle
     `lastEpochTime=1793289600`, `nextEpochPoint=1793318400`, period 28800, operator
     `0x14D92AE500e22F7D641277a0B84C8a776aE2C1c1` (pre-epoch only). Oracle stored `consult(BLUE,1e18)=`
     `19,795,612,392,687,828` wei (0.0197956 THB/BLUE) below `priceCeiling=1.0001e18`.
  2. Anchor in last block before 8h boundary `B` resets `price1CumulativeLast`/`blockTimestampLast`; swaps at
     `>=B` push the DeFive pair `0x9624...` spot to ~2.6 wS/BLUE; trigger in later block computes TWAP over
     the short window (~1s old +1s manipulated in ratio 1:1, or 4s/4s at uneven block spacing). With
     THB/wS factor ~0.8087, TWAP = 1.061477742667522815 THB/BLUE > 1.024 saturation.
  3. `Treasury.allocateSeigniorage()` `onlyOneBlock checkEpoch checkOperator nonReentrant`: calls
     `oracle.update()` in try/catch (after first update pre-epoch reverts and stored manipulated price
     persists), mints `2.4% * circulating BLUE` to Boardroom/DAO/collateral/dev each epoch (50% Boardroom).
     `checkEpoch` sets `lastEpochTime = nextEpochPoint` and `epoch_ += 1` (one 28,800s tick per call), NOT now.
     Because `lastEpochTime=1793203200` was 4.94M seconds (~171.5 epochs) stale, **172 calls** each mint 2.4%
     (BLUE supply 387,554 → 3,749,641 BLUE). Attacker owns 85.56% of Boardroom (721,518 RED staked / 843,229
     total after stake) and claims immediate option 1 (55% payout, 45% burn) every ≤7 epochs before the
     8-epoch burn rule triggers; final attacker BLUE = `1,004,487.996101250440398655 BLUE` including 172 BLUE
     salary.
  4. Exit: split BLUE across old pair `0x1c474...` (0.5% fee) and DeFive pair `0x9624...` (0.3% fee)
     proportionally to wS reserves; 655.4312 wS net; pools leave 6.1424 wS (old) + 12.2641 wS (new) residual.
     Unwind RED via `requestWithdraw`/`finalizeWithdraw` (lockups =0), sell RED back for 54.8366 wS. Sell 172
     GREEN salary to GREEN/USDC pool for 0.598145 USDC.
- Live raw state (`evidence/live_reads_pinned_84578816.json`): Treasury `epoch=0x725` (1829),
  `nextEpochPoint=0x6ae28c80` (1793232000), `lastEpochTime=0x6ae21c00` (1793203200), `nextEpochLength=28800`,
  `priceOne=1e18`, `priceCeiling=1000100000000000000`; `pegTokenMaxSupplyExpansionPercent(BLUE)=0x5dc0=24000`
  (2.4%), GREEN=10000 (1.0%); BLUE totalSupply `387,554.178957090504601442`, circulating
  `383,633.532745612322742493`; Boardroom totalSupply `121,711.148734281415059917`; Boardroom locks
  `withdrawLockupEpochs=0`, `rewardLockupEpochs=0`, `claimRewardsBurnEpochs=8`,
  `immediateClaimSacrificePercent=4500`; oracle pair reserves `451.917883186140929227 wS /
  18,457.468444057110280873 BLUE`; old pair `222.083171259297914227 wS / 8,852.992361909554581665 BLUE`;
  wS/RED `53.789492367308968566 wS / 1,429,279.461805321838370797 RED`; GREEN/USDC `31.749208 USDC /
  8,930.781392579460602067 GREEN`; DeFive wS/USDC `227,397.049368080052314520 wS / 5,688.117427 USDC`;
  Shadow V3 wS/USDC fee 2396, liquidity `5.864685537e18`, token0=wS token1=USDC; aggregator
  `0xeb4906...` latestAnswer=3,092,337 / 8 decimals.
- **Dossier difference table**

| Item | Dossier (block 84535478) | Live (block 84578816) | Difference |
|---|---|---|---|
| Treasury epoch / nextEpochPoint | 1829 / 1793232000 | 1829 / 1793232000 | unchanged; 55.7 days stale |
| BLUE oracle price | 0.020226684491031378 THB | 0.019795612392687828 THB | wS/USDC pair moved: factor 0.826109 → ~0.8087 (wS/USDC reserves 224,997/5,747.80 → 227,397/5,688.12) |
| Single-expansion net | +45.272119763607878966 wS | +45.186448958650933231 wS (fresh 2.6-spot spend) | -0.08567 wS; dossier also underspent to reach 2.4% under new factor |
| Treasury backlog | not exploited | 172 stale epochs loopable | **dossier error/omission**; true net +655.4312 wS (~14.5x dossier) |
| wS price | $0.0257493 (DefiLlama narrative) | $0.0250018 (Shadow V3/GeckoTerminal live) | -2.9%; dossier overstated USD |
| BLUE supply / Boardroom staked | 387,554.178957 / 121,711.148734 | 387,554.178957090504601442 / 121,711.148734281415059917 | unchanged |
| Pool reserves | 451.9179/18,457.47 and 222.083/8,852.99 | same | unchanged |
| Oracle epoch stale | 55 days | 55.7 days (lastUpdate 1793307991, next 1793318400) | unchanged / more stale |
| Dossier option1/2 USD | ~$1.17 / ~$2.08 | fresh single expansion ~$1.13; backlog total **+$15.62 net** | dossier missed backlog and used overstated wS price |

- Bug still present, path reachable, no pause/guard: fork tests at pin 84578816 pass:
  `test_canonical_4s_backlog_batch7_option1`, `test_single_expansion_option1`, `test_control_no_manipulation`
  (control mints only 1 BLUE salary = `1e18`, zero expansion). Logs: `evidence/live_state_fork_test.log`.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Sonic:** swap ETH→USDC on Ethereum (0.05% Uniswap fee) or use existing USDC; approve native USDC
  `0xA0b8...` to Circle `TokenMessengerV2 0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`; `depositForBurn`
  destination domain 13, `minFinalityThreshold=2000` (Standard, **0 bps fee**; Fast from Ethereum 1 bps
  ≈$0.0016 if faster attestation wanted); claim native USDC `0x29219dd4...` on Sonic via
  `MessageTransmitterV2 0x81D40F21F12A8F0E3252Bccb954D722d4c464B64.receiveMessage` after Circle
  attestation (~13-19 min Standard; Sonic claim seconds). Buy ~7.7 S gas (~$0.19) via small USDC→wS swap +
  unwrap; buy 6,246.928902807905 wS with **156.441058 USDC** on Shadow V3 wS/USDC `0x324963...`
  (fork-quoted). Fallback: Sonic Gateway UI (also CCTP for USDC), third-party bridge, CEX.
- **Sonic → ETH:** sell final 6,902.36 wS → **171.925389 USDC** on Shadow V3; approve USDC to
  TokenMessengerV2 `0x28b5a0e9...` Sonic domain 13, `depositForBurn` destination domain 0 Standard (0 bps);
  Circle attestation ~8s for Sonic instant finality per Circle docs; `receiveMessage` on Ethereum claims
  native USDC (contract code verified 4,351 bytes at live Ethereum block 26702696; gas 0.132059 gwei).
  Convert USDC→ETH on Ethereum if ETH treasury desired (0.05% fee). Fallbacks: Sonic Gateway UI, Stargate/
  Axelar, CEX. DEX liquidity live: Shadow V3 $118.7k TVL; Beets $44.6k; DeFive $11.4k (DexScreener).
- **Gas-token acquisition:** native S; swap a small USDC amount to wS on Shadow V3 then `wS.withdraw`.
- **Net repatriated value:** 171.925389 + 0.598145 (GREEN) − 156.441058 (wS cost) = $16.082476 gross;
  minus Sonic gas $0.1925 (140M gas conservative × 55 gwei × $0.02500176) minus Ethereum L1 gas +
  Uniswap 0.05% roundtrip $0.2660 = **$15.62 net**. Bridge/detail: `evidence/bridge_and_routes.json`.

## 3. Private mempool / front-running

Sonic has no Flashbots-style public relay. It has **protocol-level Bundled Transactions (v2.2 Brio)**:
RPC methods `sonic_prepareBundle`, `sonic_submitBundle`, `sonic_getBundleInfo`; the live public node exposes
the `sonic` RPC module (`rpc_modules` includes `sonic:1.0`) and answered `sonic_getBundleInfo` (null).
Bundles commit transactions to an execution plan via access-list marker; same-block steps are fate-shared
and cannot be interleaved by external traffic (docs: `docs.soniclabs.com/technology/release-2.2/bundled-transactions.md`).
Exact command pattern:
`curl -H 'Content-Type: application/json' --data '{"jsonrpc":"2.0","id":1,"method":"sonic_prepareBundle","params":[<AllOf proposal>]}' $RPC_URL`
then sign the returned unsigned tx leaves and submit with `sonic_submitBundle`; or use the identical JSON-RPC
calls from `driver.py`/your own client. Our anchor/swap/trigger require **different timestamps/blocks**
(anchor before B, swap at/after B, trigger later), so they cannot be one bundle: bundle the old+new pair swaps
in one block, submit anchor and trigger directly through your own Sonic node/trusted RPC
(`BROADCAST_RPC_URL`), and verify each inclusion immediately. `run.sh`/README documents the live route;
no transactions were submitted during this audit.

Copycat analysis: after the public anchor at B-2, a searcher could call `BlueInThbOracle.update()` at/after B
before our swap block or call `allocateSeigniorage()` first, resetting the oracle/boundary and diluting the
reward; a copycat can also buy RED before our trigger to dilute Boardroom share. Mitigations: private/direct
submission, minimal anchor lead (~7s), bundle old+new swap atomically, watch mempool/blocks, abort and unwind
if ordering is compromised. Once the first allocate lands, each of the 172 calls is permissionless and pays
1 BLUE+1 GREEN salary to caller; a third party calling first takes ~1 BLUE salary and advances one epoch, not
value-destructive (our driver continues remaining epochs), unless they call oracle.update before our swap.

## 4. Flashloan feasibility

Every hypothesis tested with exact live state:

1. **Atomic flashloan of required asset (wS 6,246.93):** Aave V3 Sonic Pool `0x5362dBb1e601abF3a4c14c22ffEdA64042E5eAA3`
   lists wS (`0x6C5E14A212c1C3e4Baf6f871ac9B1a969918c131` aToken); live aToken wS liquidity at pin =
   `37,442,726.590891254323250443 wS` (~$936k), `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps => 3.123 wS = $0.078
   for 6,246.93 wS). **However atomic flashloan is impossible**: the path needs an anchor block with
   timestamp < B, a swap block >= B, a trigger block > swap timestamp, and 172 backlog calls in distinct blocks
   (Sonic `onlyOneBlock` and `Epoch` timestamp logic). A flashloan repaid in the same tx cannot advance
   wall-clock time or keep pool reserves manipulated across blocks. No atomic provider can execute this.
2. **Acquisition-only flashloan:** Same blocker; proceeds (BLUE→wS) only exist after multi-block TWAP/backlog
   and cannot repay same-tx. Not needed: required capital is 156.44 USDC ($156.90 all-in) well under $500.
3. **LP/receipt/PT token flashloan:** BLUE pair LP tokens exist/staked in RedRewardPool `0x8252...`; no
   lending/flash source found, and borrowing/removing LP cannot create a multi-block manipulated TWAP that
   is repayable atomically. Not applicable/unhelpful.
4. **Flashloan + collateralized loop:** Aave V3 wS/USDC reserves are marked Frozen for supply/borrow per
   Aave governance/aavescan (live pools still hold liquidity; borrow disabled/frozen), and a collateralized
   loan is non-atomic and needs >$200 collateral. No benefit vs $156 self-funded; no loop.
5. **Cross-chain / non-atomic substitute:** Best funding is pre-funding Sonic with 156.441058 USDC via CCTP V2
   (0 bps Standard) then buying 6,246.93 wS on Shadow V3; non-atomic by nature; maturity/gate is ≤8h to next
   boundary; no flashloan.
- **Final determination:** atomic flashloan **impossible (multi-block/timestamp + 172 distinct blocks)**;
  capital **unnecessary** because 156.44 USDC / $156.90 < $500. `flashloan_feasible=false`,
  `flashloan_provider="none (atomic impossible across multi-block boundary+172 epochs; Aave V3 Sonic wS aToken has 37.44M wS liquidity at 5 bps but cannot be repaid atomically; capital $156.90 < $500 so unnecessary)"`,
  `flashloan_fee_usd=0` (would be $0.078 if atomic were possible).

## 5. Minimum capital and loopability

- **All-in minimum:** 156.441058 USDC to buy 6,246.928902807905 wS on Shadow V3 + 0.192514 USD Sonic gas
  (140M gas × 55 gwei × $0.02500176) + Ethereum L1 gas + USDC/ETH 0.05% roundtrip ~0.266 USD = **~$156.90**. Fits **$500** budget with ≥$343 headroom. Breakdown: `evidence/calculations.json`.
- **Loopability:** not loopable after one drain. Binding constraint is finite BLUE pool liquidity
  (~674.0 wS initial in both pools; 655.4312 wS extracted, 18.4 wS residual) and the 172-epoch backlog is
  fully consumed (Treasury epoch ends at 2001, nextEpochPoint > now). Post-drain pools hold 1.0M+ BLUE and
  only 18.4 wS, making another manipulation economically impossible; no profit per loop > first run.
- Execution is one-shot, ~174 blocks / ~5-10 min; no capital lock >24h (oracle boundary wait ≤8h).

## 6. Maximum profit and siblings

- **Optimized at live state:** 172 backlog epochs max expansion is optimal (percentage capped at 2.4% per
  epoch; larger BLUE dump reduces residual asymptotically). Measured maximum net wS = **655.431212737760 wS**
  with two-pool exit; only 2.73% of total current wS pool liquidity is left as residual 18.406 wS. Theoretical
  spot value 655.4312 × $0.02500176 = $16.39; realized after DEX roundtrip = $15.48 + $0.598 GREEN salary;
  net after costs **$15.62**; direct-Sonic funding upper bound **$15.89**. No larger loss-based or sibling
  path fits budget; splitting/optimizing RED stake could only capture a fraction of the 18.4 wS residual
  while adding RED roundtrip cost.
- **Sibling table** (`evidence/siblings.json`, `evidence/pairs_scan.json`):

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Colors BLUE oracle/Treasury (this EX) | Sonic | `0x0666...`, `0xd8C3...` | pools 674 wS + 27.3k BLUE (~$17) | +$15.62 net | LIVE exploited | fresh fork |
| Colors GREEN oracle sibling | Sonic | GreenOracle `0xe1234...`; pair `0x9f3e...` | 31.75 USDC / 8,930.78 GREEN (~$62 TVL; $31.75 USDC side) | ≤~$31 USDC, needs ~$500-$750 upfront to push GREEN $0.00356→>$1 (>$500 budget) | live same Epoch reset bug, **capital_gated >$500** | live reads + `GreenOracle.sol` |
| Old wS/BLUE pair | Sonic | `0x1c474...` | 222.083 wS / 8,852.99 BLUE | included ~222 wS liquidity drained in main exit | included | live reads |
| Other GREEN pairs (DeFive/old factory) | Sonic | `0x52ef...`, `0x1c5e85...`, `0x82ce...`, `0x88a2...`, `0xddf8...` | all dust ≤$0.30 | ~0 | dust | pairs_scan |
| Colors on other chains / other pools | — | — | none found | 0 | no cross-chain sibling | DefiLlama + factory scans |

- **Overlap/duplicates:** scanned all 223 `pocs/INDEX.csv`, `extractables/`, prior `execution-campaign/reports/`;
  only EX-186 targets Colors/BlueInThbOracle. No duplicate target; bug class overlaps Harvest/Indexed
  TWAP-reset (FARM-14/U-06) per dossier but distinct Sonic deployment.

## 7. Timing, locks and maturity

- **Gate:** next 8h boundary `B = ceil(timestamp/28800)*28800`. At pin timestamp 1798143637, B=**1798156800 =
  2026-12-25T00:00:00Z** (13,163s ≈3.66h after pin). Anyone can call `BlueInThbOracle.update()` after the
  stale `nextEpochPoint`; no role, no keeper, no victim. We can anchor in the last block before B (~last 7s)
  and trigger after B; no capital lock, wait ≤8h.
- **Dated calendar (from pin 2026-12-24T20:58:56Z / block 84578816):**
  * T0 now → fund Sonic with ~156.44 USDC via CCTP (15-20 min) + swap to 6,247 wS + obtain ~8 S gas.
  * T0→B (~2026-12-24T23:59:53Z anchor window): approve tokens, buy RED (55 wS) + stake; send anchor
    `oracle.update()` in last block before B.
  * B=2026-12-25T00:00:00Z (first block ≥B): execute old+new BLUE pair buys to spot ~2.6 wS/BLUE.
  * B+~4-8s (next block > swap timestamp): trigger `allocateSeigniorage()`; then 171 backlog calls one per
    block (~174 blocks × ~1.5s avg ≈4-5 min) with `claimReward()` every 7 epochs.
  * ~2026-12-25T00:06Z: sell BLUE across both pools, GREEN salary→USDC, unwind RED, sell final wS→USDC on
    Shadow V3, bridge USDC→ETH via CCTP Standard (~8s attestation + Ethereum claim). Total exit same hour.
- **Locks >24h:** none. (Option 2 14-day vest exists but unnecessary; option 1 immediate payout captures
  essentially the same pool drain and avoids 14-day lock.)

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pause/upgrade/admin changes Treasury/oracle/Boardroom between pin and tx | L | H | preflight codehash + state check; abort if changed | L |
| Market: BLUE/GREEN pool liquidity moved or sandwich/front-run | M | M | bundle old+new swaps atomically; use private/direct Sonic bundle; monitor reserves; minOut guards | M |
| Execution: block timestamp gap anchor→swap increases TWAP window beyond spend; tx lands after B | M | M | anchor ~7s before B; dynamic spend computed from A/S; abort & unwind if post-swap window insufficient; re-anchor next 8h boundary | M |
| MEV/ordering: copycat sees anchor/swap and calls oracle.update or dilutes RED/claim | M | M | private/direct submission, Sonic bundles; no public mempool; proceed only on verified inclusion; salary loss trivial | M |
| Oracle/epoch: wrong B/timezone/grid or trigger same timestamp as swap (elapsed 0) | L | H | verify oracle/Treasury nextEpochPoint on-chain; wait block.timestamp > swap timestamp before trigger; if fails, unwind & wait next boundary | L |
| Liquidity/exit: BLUE dump residual 18.4 wS; unknown third pool/arb pressure | L | L | two-pool exit proportional to wS reserves, 0.5%/0.3% fees accounted; pools verified | L |
| Flashloan/funding: bridge delay/CCTP pause/Ethereum gas spike | L | L | Standard CCTP fee 0; fallback Sonic Gateway/Stargate/CEX; capital $157 <$500; ETH gas ~0.132 gwei | L |
| Smart contract: Boardroom 8-epoch burn if claims missed; onlyOneBlock collision | L | M | claim every ≤7 epochs; one tx per block for allocations; monitor receipts | L |
| Bridge/counterparty: CCTP/Sonic Gateway smart-contract risk, USDC blacklist/upgrade | L | M | bridge only $156-172; fallback CEX/other bridge; current contract code verified | L |
| Regulatory/legal: unlicensed exploit, sanctions/AML, token sale | M | H | permissionless DeFi bug but front-end exploit framing; user responsible for jurisdiction; keep profit small/local | M |
| Token behavior: BLUE/GREEN standard ERC20 burn/mint only operator; no fee-on-transfer observed | L | L | verified source and fork behavior; GREEN salary dust | L |
| Counterparty admin: Timelock/owner could fix/upgrade | L | H | live check before tx; state unchanged 55 days; if changed abort | L |

**Worst-case loss:** all-in capital at risk ≈ **$157** (6,247 wS + S gas + L1/bridge gas) if pools/window
fail adversarially after swaps and unwind losses/slippage; typical failed-timing unwind loses only swap
fees/slippage ~0.6% of manipulation spend (~$0.4-$1) plus RED roundtrip (~$0.004) and gas (~$0.20).
No borrowing/flashloan liquidation risk.

## 9. Execution package

- Files: `broadcast/README.md` (exact commands, env names, addresses, abort conditions, explorer links,
  private route/rollback), `broadcast/run.sh` (dry-run default; broadcast double-gated), `broadcast/submit.sh`,
  `broadcast/driver.py` (full multi-block orchestrator; keys from env only; never prints keys),
  `broadcast/script/EX186Phases.s.sol` (Foundry `vm.startBroadcast` per-phase script reading `PRIVATE_KEY`
  and `RPC_URL` from env), `broadcast/src/EX186ShadowSwapper.sol` (stateless V3/V2 swap helper),
  `broadcast/test/EX186Fork.t.sol` + `EX186Swaps.t.sol` (fork reproduction/swap quotes),
  `broadcast/unsigned_tx.json`, `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/`.
- Exact commands:
  * Dry-run: `cd .../EX-186-colors-blue-oracle-twap/broadcast && RPC_URL=https://sonic-rpc.publicnode.com ./run.sh --dry-run`
  * Deploy swapper: `DRY_RUN=0 PHASE=deploySwapper RPC_URL=$RPC_URL PRIVATE_KEY=$PRIVATE_KEY forge script script/EX186Phases.s.sol:EX186Phases --rpc-url $RPC_URL --broadcast -vv`
  * Broadcast full: export `RPC_URL`, `PRIVATE_KEY`, `SWAPPER_ADDRESS`,
    `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186`, `ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186`; `./run.sh --broadcast`
    (or `./submit.sh`).
- Preflight/expected output: chain 146, codehashes match, Treasury stale, `next_8h_boundary_B`, fork tests
  PASS: `test_canonical_4s_backlog_batch7_option1` net `655431212737760109972` wS,
  `test_single_expansion_option1` net `45186448958650933231` wS, `test_control_no_manipulation` mint
  `1000000000000000000`; swap tests USDC 156,441,058 → wS 6,246.928902807905; wS 6,902.36 → USDC 171.925389.
- Abort conditions: wrong chain/codehash; Treasury not stale; insufficient wS/S; anchor lands ≥B; swap
  window exceeds spend; trigger same timestamp as swap; oracle price ≤1e18+1e14 or epoch unchanged; any
  revert. Rollback/exit: sell acquired BLUE back across both pools, unwind RED, sweep dust via helper;
  failed timing generally costs only ~0.6% swap fees + gas; do not leave rewards unclaimed >8 epochs.
- **No secrets/MNEMONIC/PRIVATE_KEY literal in any file; no broadcast performed during audit.**

## 10. Verdict and reasoning

**GO — category `executable_within_budget`.** Decisive numbers: permissionless oracle reset
+ Treasury 172-epoch backlog at live pin `84578816`; fork-proven net **655.431212737760 wS**; realized after
Shadow V3 roundtrip + GREEN salary + Sonic gas + L1/bridge/ETH swap costs = **+$15.62 expected net now**
(max direct Sonic funding +$15.89), **min capital $156.90 (<$500)**, no >24h lock; next boundary
2026-12-25T00:00:00Z from pin. Not a false positive: control mints only 1 BLUE salary; dossier's own single
expansion reproduces positive at fresh state (45.186 wS). Residual caveats for parent: multi-block ordering
and timestamp risk require operator discipline (private/direct Sonic bundle submission; no public mempool);
CCTP attestation latency/fee details are from official docs + live contract code, not a live transfer;
Sonic gas budget conservative estimate; exact live block timestamps around boundary vary (1-4s) — driver
computes dynamic spend and aborts if insufficient. Do not submit on public mempool.

## 11. Evidence index

- `evidence/live_reads_pinned_84578816.json` — raw eth_call/eth_getCode at pin 84578816 (block hash
  `0x8c430a25...bdf79b`, timestamp 1798143637, gas 55 gwei), codehashes for 25 addresses, all state.
- `evidence/dossier_pin_reads_84535478.json` — raw dossier-pin reads (block hash, timestamp 1798074156).
- `evidence/extra_reads_pinned_84578816.json` — Aave wS aToken liquidity 37,442,726.59 wS, aggregator
  3,092,337/8d, aToken name/supply.
- `evidence/live_state_fork_test.log` — forge test at pin 84578816 (3 tests PASS, full numbers).
- `evidence/shadow_v3_swap_quotes.log` — exact Shadow V3 swap tests at pin 84578816.
- `evidence/calculations.json` — full arithmetic (gross/net, gas, min capital, max, controls).
- `evidence/bridge_and_routes.json` — CCTP V2 routes/addresses/fees/time, L1 gas, DEX liquidity, prices.
- `evidence/siblings.json`, `evidence/pairs_scan.json` — sibling table/factory scan/duplicate check.
- `evidence/negative_controls.json` — control mint 1 BLUE, single expansion vs dossier delta.
- `evidence/ethereum_l1_live_state.json` — Ethereum block 26702696, gas 0.132 gwei, CCTP contract code sizes.
- `evidence/prices_snapshot.json` — ETH/S/Sonic prices and timestamps.
- `evidence/UNVERIFIED.md` — explicit unverified items (future block timing, bundle RPC inclusion,
  CCTP live attestation time, LiFi 429, live execution reserve movement).
