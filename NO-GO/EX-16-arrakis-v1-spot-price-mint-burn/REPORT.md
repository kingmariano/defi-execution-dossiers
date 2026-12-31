# EX-16 — Arrakis V1 (G-UNI) — Ethereum / Optimism / Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:50:11Z / Ethereum block 26682458 (OP 161150951, Polygon 99463437)
**Dossier:** `extractables/executable_now/EX-16-arrakis-v1-spot-price-mint-burn.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Arrakis V1/G-UNI `mint()`/`burn()` spot-price valuation bug is real — the 2026-08 ENS/WETH exploit reproduces 1:1 on an Ethereum fork at parent block **25817965** for **2.941350352900037140 WETH**. But **live state does not support a viable extraction**: the ENS/WETH vault now loses 0.559–0.626 WETH under both lower/upper attacks, the two large stablecoin vaults lose ~44–178 DAI, and the only gross-positive live vault found in a full fork scan of 37 ETH + 36 OP + 30/40 Polygon active vulnerable vaults is Optimism vault `0x38b2...` with a **one-shot theoretical gross $5.30** (0.003564 WETH) requiring 109–2,731 WETH flash/own capital, 0 zero-fee flash liquidity (Morpho OP has 0 WETH; Balancer has only 18.08 WETH; Aave/Uni 0.05% fee > profit), and a **second iteration loses $19**. After real costs the live expected profit is **$0**; verdict **NO-GO**. The bug remains live in immutable deployments, so a new large/wide-range vault state or zero-fee liquidity at sufficient depth could flip the verdict.

## 1. Dossier re-derivation against live state

- **Targets/code:** factory proxies and implementations at pinned blocks match dossier/recon: ETH factory `0xEA1aFf9dbFfD1580F6b81A3ad3589E66652dB7D9`, impl `0xb9bb2856...`; OP factory `0x2845c692...`; Polygon factory `0x37265A83...`. Live vault proxies are immutable EIP-173 proxies: sample `proxyAdmin()=0`, EIP-1967 admin slot `0x0`, implementation slot points to expected impl; `factory.manager()=0` on all three chains. Live bytecode sha256: ETH ArrakisVaultV1 impl `0x31aa4c25e615e998245ad37d33be37fe16e0913bf0a00415248f97e54a34bf41`; ETH GUniPool `0xdc4e83fa...`; exit-only `0xdaeda491...`; OP ArrakisVaultV1 `0x44edc2cd...`; OP exit-only `0x7d45f6dd...`; Polygon ArrakisVaultV1 `0x29fc6c26...`; Polygon exit-only `0x2eb2f829...`; all vault proxies share sha256 `0xd6d38a1454855dc4b368feca6d1dd356c2c85040801babe0c037fffbe16d6019` (`evidence/live_code_verify.json`).
- **Bug path in deployed code:** `ArrakisVaultV1.mint()`/`burn()` (and `GUniPool`) price permissionless shares from `pool.slot0()` via `getUnderlyingBalances()` / `getAmountsForLiquidity` boundary pinning plus same-tx `feeGrowthInside` fee credit; `_checkSlippage` TWAP guard only wraps Gelato `rebalance()`. `restrictedMintToggle` live values are 0/100 (never `11111`), so `mint()` is permissionless. Path is still reachable on all active mint-enabled vaults.
- **Historical proof (positive control):** replay at block 25817965 reproduces `2941350352900037140` wei WETH (`historical_replay.log`; broadcast script `script_historical_replay.log`; tx `0x6ae3af4b2f25a56594de99cfb31369150dd9ac059c49efe04b9e3e0163dbc672` at block 25817966).
- **Live state:** At ETH block 26682458, historical ENS/WETH vault `0x7c687f...` has tick 62562 (> upper 60000), totalSupply 324.756646647238033925914e18, underlying `0.566877208581573463 WETH + 10,044.60655704664 ENS`, position liquidity `593371198517766758176`, pool fee 10000 (1%); current holdings ~$29.4k (WETH $8.3e2 + ENS $2.85e4). Live lower attack loses 0.5588–1.566 WETH (k=138170 loss 0.6255587 WETH), upper attack loses 1–16 wei ENS. **Dossier's "current-state unprofitable" observation is confirmed and extended** across sizes, restore amounts, and both directions.
- **Broad scan (live forks):** 37/37 ETH vulnerable active vaults tested (34 top + 3 tiny extras), 36/36 OP tested; Polygon 30/40 tested before time limit (remaining 10 estimated TVL ≤$1.24, `evidence/UNVERIFIED.md`). Only gross-positive live results: OP `0x38b2...` (below), POL `0xc2cd...`/`0xc1df...`/`0xb709...` dust ($0.002–$0.03), ETH alETH/alUSD dust ($0.00024 alETH ≈ $0.34). No economically viable live vault.

**Difference table (dossier vs live):**

| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| Pin / time | ETH 26676659; OP 161116009; Polygon 99416847 | ETH **26682458** (2026-12-22T00:50:11Z), OP **161150951**, Polygon **99463437** | ~5,799 / 34,942 / 46,590 blocks newer |
| Code hash/impl | impl hashes listed; all immutable | live impl sha256 unchanged; factory manager=0; vault admin slot=0; code lengths match | unchanged |
| Active vulnerable pools | 116 active pools (252 vulnerable family) | 105/58/117 factory vaults recon; 52/42/48 active incl. exit-only; tested all active vulnerable in recon | no new profit; exact counts in `live_state_raw.json` |
| Historical ENS/WETH | reproduced 2.9413503529 WETH at 25817965; current MIN_SQRT attempt unprofitable | historical replay exact 2.9413503529 WETH; current lower best loss 0.5588 WETH, upper loss dust | dossier current-state loss confirmed |
| Other large live vaults | not enumerated live | DAI/USDC 0x50379 (−$46), 0xabddaf (−$177), etc. all negative in probe | live scan finds no large winner |
| "Executable now" claim | executable_now, no capital gate | only positive live candidate OP 0x38b2 gross $5.30 one-shot, needs >$81k own capital / unavailable zero-fee flash; repeat −$19 | **NO-GO**; dossier overstated live profitability |
| Flashloan | Morpho Blue 1800 WETH fee 0 (historical) | Morpho OP WETH/USDC balances 0 at pin; ETH Morpho historical works; Balancer OP 18.08 WETH only; Aave/Uni fee 0.05% > profit | no live zero-fee flash path at profitable size |
| Token/exit | WETH/SHARE redeemable; target pools | vault shares redeem via burn; WETH/USDC liquidity exits live; profit capped by vault TVL (~$633 for OP candidate) | real exit exists but too small |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum mainnet:** no bridge for profit; gas = ETH. Profit WETH -> unwrap ETH (`WETH.withdraw`) or swap WETH->USDC on Uniswap V3 (0.05% + gas) into Ethereum treasury. Flash principal: Morpho Blue ETH `0xBBBB...` fee 0 (historical proof); alternatives Aave V3 0.05% or Balancer (check depth), Uniswap V3 flash 0.05%. Live v3 gas cost negligible (~$0.05–$1).
- **Optimism (only near-positive candidate, NO-GO):** ETH -> OP via canonical OptimismPortal deposit (~10 min, L1+L2 gas ~$0.5–2) or Across/Stargate (~1–5 min, ~0.05–0.2%); gas token ETH via bridge/CEX. OP -> ETH via canonical withdrawal (7-day challenge + L1 finalize gas) or fast bridge (~minutes, ~0.05–0.2%) / fallback swap to USDC then CEX withdraw (~$1, 5–30 min). Live quotes UNVERIFIED. For a $5.30 gross profit, any fee/delay is material.
- **Polygon (NO-GO dust):** canonical PoS bridge (~30–60 min) or Across/Stargate (~minutes); profit back same / CEX fallback; live quotes UNVERIFIED.
- Full details `evidence/bridge_routes.md`. Net repatriated value for live candidate after any real fee is ≤$5.30 gross and actually negative with any positive flash fee; no viable cross-chain route changes NO-GO.

## 3. Private mempool / front-running

- **Ethereum:** exact private route **Flashbots Protect RPC `REDACTED`** (or MEV Blocker `https://rpc.mevblocker.io`; bundle/protected tx) with `forge script ... --broadcast --rpc-url REDACTED`; do not submit to public mempool. For dry-run/fork keep read-only RPC. Copycat risk: the historical exploit is atomic in one tx; a searcher seeing the skew/mint/burn sequence could replicate, so private bundle is required for any future profitable state.
- **Optimism:** no public mempool/Flashbots; transactions go directly to the OP stack sequencer (`https://mainnet.optimism.io` or user's private sequencer endpoint) in FCFS order; atomic single-tx required; no private-builder guarantee (sequencer sees tx; copycat can still front-run at sequencer if same block ordering). Mitigation: simulate first, single atomic call, tight slippage/state checks.
- **Polygon:** public mempool exists; use private RPC/builder if available (e.g., Flashbots-style protected endpoint) or atomic tx; no profitable live target found.

## 4. Flashloan feasibility

- **Atomic flashloan of required assets:** historical ETH exploit uses Morpho Blue `0xBBBB...` flashLoan(1800 WETH, 0 fee) — fork-proven at 25817965. For live OP candidate `0x38b2...`: needed assets scale with mint ratio: k=1M bps needs 54.6343397 WETH (0 extra USDC); k=2M needs 109.2686794 WETH + 1,540.68 USDC.e; k=50M needs 2,731.717 WETH + 441,150.22 USDC.e. Providers checked at OP pinned block: **Morpho Blue holds 0 WETH / 0 USDC.e / 0 native USDC** (flashLoan impossible); **Balancer V2 Vault holds 18.080516 WETH / 4,642.992 USDC.e** (zero-fee capacity insufficient for the 54.6 WETH minimum profitable-size route; max profit with 18 WETH <$4.5); **Aave V3 OP / Uniswap V3 pool flash** fee 0.05% => 0.027317 WETH ($40.60) on 54.6 WETH > $4.97 gross profit (impossible); Uniswap V3 WETH/USDC.e pool flash can only borrow its reserves, fee 0.05% kills.
- **Acquisition-only / LP-receipt / collateralized loop / non-atomic:** not applicable/uneconomic; there is no separate acquisition gap (vault shares minted permissionlessly with WETH+USDC), LP/receipt flash cannot avoid the 0.05% pool fee, collateralized loop requires >$81k and adds liquidation risk for $5 gross, non-atomic cannot repay atomic flash and price state reverts. Verdict: **infeasible/uneconomic live; historical ETH flash only.** Exact numbers in `evidence/calculations.md`.

## 5. Minimum capital and loopability

- **Live best candidate OP 0x38b2:** minimum sampled positive gross at k=1,000,000 bps requires **54.6343397 WETH = $81,208.80** own capital (profit $4.97 gross <$5); first point >$5 gross is k=2,000,000 bps requiring **109.2686794 WETH = $162,417.59** (profit $5.18 gross) plus 1,540.68 USDC.e; max sampled gross $5.30 at k=50M bps requiring 2,731.717 WETH (~$4.06M) + 441,150 USDC.e. **Far above $500 budget**; no zero-fee flash available at needed size.
- **Loopability:** one-shot only. Repeat test at k=2M: iteration 0 +0.0034857 WETH; iteration 1 **−0.0127277 WETH**; iteration 2 **−0.0128036 WETH**. Binding constraint = liquidity/vault value ($633) + flash/own capital + no zero-fee provider; stop condition: no live vault state with positive net after actual fees; if executing historical-style fork only, stop after one.
- All-in min capital for ETH historical proof (only fork, not live): 0 attacker capital with Morpho 0-fee 1800 WETH flash; live ETH target unavailable. In verdict.json `min_capital_usd` = 81,208.80 (minimum sampled live positive-gross capital, OP candidate).

## 6. Maximum profit and siblings

- **Live max net after real costs = $0.** Theoretical gross ceiling found live = **$5.30 one-shot** (0.003564196217641736 WETH at $1486.4057) on OP `0x38b2...` with 2,731.7 WETH flash/own capital; this is not net-of-costs (zero-fee provider unavailable, any fee negative, own-capital ROI ≈0.00013% and >$500).
- Historical realized profit (past block) = **2.9413503529 WETH ≈ $4,372.04** at current ETH price, 4,486.6 shares minted, 1,800 WETH flash.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---:|---|
| Arrakis ENS/WETH vault (historical) | Ethereum | vault `0x7c687f775A3b73BBAb0E15832F24caaB5D53bDDe`; pool `0xb9C4a552...37A3` | now ~$29.4k; historical ~$40k | historical 2.9413503529 WETH realized; live negative (0.559–0.626 WETH loss) | live state negative; fork replay positive only at block 25817965 |
| OP WETH/USDC.e vault `0x38b2...` | Optimism | `0x38b26d26e575b70ae37f7390a22711500773a00e`; impl `0x5c00be31...` | ~$633 | gross $5.30 one-shot; net $0; repeat loses $19 | live fork scan best positive gross; NO-GO due costs/capital |
| ETH DAI/USDC `0x50379` | Ethereum | `0x50379f632ca68d36e50cfbc8f78fe16bd1499d1e`; impl `0xb542d5cb...` | ~$453k | live loss $44.87–48.24 DAI | tested all k; negative |
| ETH DAI/USDC `0xabddaf` | Ethereum | `0xabddafb225e10b90d798bb8a886238fb835e2053` | ~$307k | live loss $163.08–178.02 DAI | tested; negative |
| OP wstETH/USDT `0x7f83...` | Optimism | `0x7f832cf4c91d6a1d6f991faf4282f596fe517389` | ~$2.8k | gain 0.000944 wstETH ≈ $1.75 gross (max k) | dust; below $5 net/gas |
| POL FRAX/SOLACE `0x38e7...` | Polygon | `0x38e7e05dfd9fa3de80db0e7ac03ac57fa832c78a` | ~$23 | none positive in lower/upper grid (loss) | tested |
| Remaining ETH/OP/Polygon active vulnerable vaults | 3 chains | all active in recon | see results JSON | all negative/dust | fork-scanned; no other positive except POL dust $0.002–$0.03 |
| Exit-only impl vaults (28) | 3 chains | `0xaf4edbd5...` / `0x2d82c249...` / `0x5fac83c6...` | 26 active | no public `mint()`; not exploitable via this path | source/recon negative control |
| New pools created after recon block | unknown | UNVERIFIED | UNVERIFIED | UNVERIFIED | not enumerated before time limit; see UNVERIFIED.md |

Caps: profit is bounded by vault TVL/withdrawable value and pool depth; historical profit 2.94 WETH was ~7% of vault value; no live vault has both enough TVL and favorable wide-range/high-fee state. Contract `mint`/`burn` permissions checked; `restrictedMintToggle` live 0/100; no unlimited extraction beyond vault value.

## 7. Timing, locks and maturity

- Gate/trigger: unprivileged `mint()`/`burn()` atomic in one transaction; no epoch/oracle print/report required for the bug; `pool.slot0()` manipulable via flash swap; no lock >24h. Live state is ready but unprofitable; no maturity date.
- Execution window: none favorable live; historical block 25817965 is a past positive control. Ways to shorten/bypass: none needed (atomic); cannot create fee credit/TVL that is not there without paying > profit.
- Dated calendar for hypothetical live execution: T0 preflight & flash → T0+same block skew/mint/restore/burn/swap/repay → T0+minutes exit (ETH unwrap/swap) → T0+minutes/hours repatriation; canonical OP withdrawal would be T0+7 days (maturity 7d) if used, fast bridge minutes; no economic trigger at T0 because net ≤0.
- At historical forks/proof: execute atomically at chosen block; historical 2.94 WETH extraction required the particular wide range [32000,60000] + fee 1% + pre-state; no future gate identified that would unlock it.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: mint/burn spot-price bug fixed/changed in live impl | L | H | Verified live code sha256 unchanged, immutable admin slot 0, factory manager=0; historical replay works | codehash method exact match verified; no upgrade path |
| Smart contract: reentrancy/pause/hidden guard/rounding fails live | L | M | Exact deployed code/fork tests; reentrancyGuard present; no pause on vault; positive historical replay; `restrictedMintToggle` 0/100 | rounding math if state changes |
| Market: vault TVL/state changes; current wide-range vault loses | H | H | Live scan at pinned blocks; no live positive; stop if state not historical-like | only new large vault state or historical fork would profit |
| Market: price/slippage in pool swap and exit changes profit | H | M | Bound with live sqrt/tick/liq; exit via same pool; probe covers both boundaries and multiple k; live candidate loss/profit capped | price impact on large size; thin liquidity |
| Execution: gas/RPC/nonce/ordering/key handling failure | M | M | Preflight chain-id check; forge script dry-run default; confirmation env gate; no keys in files; atomic tx; OP gas cheap | RPC key/pruning (pinned blocks verified) |
| MEV/front-running/copycat: searcher sees tx and replicates/sandwiches | M | H | Ethereum Flashbots Protect/MEV Blocker; OP atomic sequencer tx; no public mempool on OP; historical tx atomic | no private mempool on OP; copycat could land first |
| Flashloan/liquidity: no zero-fee provider at required size; fee > profit | H | H | Quantified Morpho/Balancer/Aave/Uni balances and fee; do not execute live; own-capital route capital-gated | provider liquidity changes could flip verdict |
| Bridge: OP/Polygon bridge delay/fee/contract risk; canonical 7d | M | M | Fast bridge fallback/CEX; no bridge needed on ETH; small size means fees dominate | live bridge quotes UNVERIFIED; 7d canonical |
| Regulatory/legal: jurisdiction/sanctions/KYC/securities classification of vault shares/strategies | L | M | No protocol allowlist in contracts; on-chain spot swap; use compliant venues for fiat off-ramp; no securities offering | jurisdiction-dependent, DeFi regulatory uncertainty |
| Counterparty/admin: vault manager/Arakis treasury/owner upgrades or fee skim | L | M | Vaults immutable, manager only affects rebalance params/fees; `withdrawArrakisBalance` is permissionless to treasury, not attacker profit; no admin role needed | manager could reduce fees/TVL but cannot patch impl |
| Scanning gap: untested Polygon dust vaults/new pools | M | L | 30/40 Polygon and all ETH/OP active recon tested; dust TVL ≤$1.24; new pools unlikely profitable | UNVERIFIED exact state for remaining 10/new pools |

**Worst-case loss:** for actual live execution attempt (if user ignores NO-GO) with an unprofitable/state-changed vault: flash loan reverts atomically on repayment (loss = gas only, ~$0.05–$2 ETH / <$0.1 OP) if using flash, or **principal loss up to full deposit** (e.g., $81k–$162k OP own-capital path loses/depreciates if price/state adverse or if attacker cannot exit); historical ETH fork play loses gas only; bridge/CEX fallback can lose fees/KYC delay. Since live net ≤0, expected loss if broadcast with own capital is gas + slippage + opportunity cost; worst-case own-capital route risks six figures for ≤$5 gross upside.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/foundry.toml`, `broadcast/src/ArrakisAttack.sol`, `broadcast/script/Exploit.s.sol`, `broadcast/unsigned_tx.json`, vendored `broadcast/lib/forge-std/` (not listed in verdict files). Evidence files listed below.
- Exact commands/env names only:
```bash
cd execution-campaign/reports/EX-16-arrakis-v1-spot-price-mint-burn/broadcast
chmod +x run.sh
export RPC_URL="<eth-rpc-url-env>"
./run.sh --dry-run                      # live state -> abort/profit guard; no broadcast
./run.sh --dry-run --fork-block 25817965 # historical positive control: WETH profit 2.9413503529
# User-only broadcast (NO-GO; should abort on live state):
export PRIVATE_KEY="<env>"; export CONFIRM_BROADCAST=I_UNDERSTAND_SEND_ETH_TX
./run.sh --broadcast
unset PRIVATE_KEY CONFIRM_BROADCAST
```
- Preflight: chain-id=1 via `cast chain-id`; `RPC_URL` env required; script `vm.startBroadcast()` uses `PRIVATE_KEY` only if set (dry-run simulates without broadcast); `MIN_PROFIT_WEI` default 0.01 ETH guard; live state attack reverts/profit-abort; `run.sh` refuses `--broadcast` without confirmation env and `PRIVATE_KEY`. Expected output at historical fork: `WETH profit wei 2941350352900037140`; at live state: revert/profit below minimum. Abort conditions: wrong chain, missing env, any revert, profit below minimum, any vault state not matching historical positive state.
- Simulation/fork evidence: `evidence/historical_replay.log` (full trace), `evidence/script_historical_replay.log` (package script replay exact 2.941... WETH), `evidence/current_state_negative_controls.md`, `evidence/calculations.md`, `evidence/fork_scan_results_eth.json`, `evidence/fork_scan_results_op.json`, `evidence/polygon_scan_summary.json`, `evidence/extra_eth_tiny_vaults.json`, `evidence/live_code_verify.json`, `evidence/live_state_raw.json`.
- Private-mempool submission: `forge script script/Exploit.s.sol:ExploitScript --rpc-url REDACTED --broadcast -vvvv` for Ethereum; OP use direct sequencer/atomic tx. No keys in files/commands.
- Rollback/exit: attack is atomic in `onMorphoFlashLoan`; any failed mint/burn/swap/repay reverts whole flash tx (no residual). If a non-atomic custom variant lands partially, swap residual tokens back on UniV3 pool and unwrap WETH; for live state do not broadcast (NO-GO).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive facts: (1) the bug is confirmed live and historical exploit reproduced exactly (2.9413503529 WETH at block 25817965), so not a false positive; (2) live state across all tested active vulnerable vaults produces **no economically viable net profit**: primary ENS/WETH vault loses 0.559–0.626 WETH, large stablecoin vaults lose 44–178 DAI, only gross-positive live candidate OP `0x38b2...` has theoretical max gross **$5.30** one-shot, requiring 109–2,731 WETH capital, no zero-fee flash liquidity (Morpho 0, Balancer 18.08 WETH, Aave/Uni 0.05% fee > profit), and second iteration loses $19; (3) after all costs net is **$0/negative** and capital/risk-dominated; (4) bug remains present in immutable deprecated code, so a new vault with large TVL + wide range/high fee (historical-like ENS state) or a zero-fee flash provider with >55 WETH depth plus favorable state would flip to GO (`executable_within_budget` at ≤$500 if flash zero-fee and net >$5; otherwise `capital_gated`). No false-negative dismissal: all active ETH/OP recon vaults and top 30/40 Polygon were fork-tested with both strike directions and 8 mint ratios + debt accounting; historical positive control proves harness works; remaining dust/new-pool gaps documented UNVERIFIED. Residual caveat: Polygon 10 dust rows and post-recon new pools not fork-tested; Aave aToken not fully enumerated (but fee math rules it out); bridge quotes unverified.

## 11. Evidence index

- `evidence/live_state_raw.json` — full live scan at pinned ETH/OP/Polygon blocks (all vault fields, tokens, prices).
- `evidence/live_code_verify.json` — pinned block headers, code hashes/lengths for factory/impls/sample vaults, proxyAdmin/manager/admin/impl slots.
- `evidence/historical_replay.log` — full Foundry trace replay at block 25817965 with `2941350352900037140` wei WETH.
- `evidence/script_historical_replay.log` — broadcast script dry-run historical fork validation exact 2.9413503529 WETH.
- `evidence/fork_scan_results_eth.json` — all 34 top ETH active vulnerable vaults, both directions × 8 k values.
- `evidence/extra_eth_tiny_vaults.json` — 3 additional tiny ETH active vaults.
- `evidence/fork_scan_results_op.json` — all 36 OP active vulnerable vaults, both directions × 8 k values (includes OP 0x38b2 positives/debt).
- `evidence/polygon_scan_summary.json` — 30/40 Polygon scan positives/dust + 10-row UNVERIFIED note.
- `evidence/current_state_negative_controls.md` — live negative controls, repeat-attack loss, flash liquidity balances.
- `evidence/calculations.md` — exact arithmetic and USD conversions.
- `evidence/bridge_routes.md` — ETH↔OP/Polygon routes/fees/time/fallback (quotes UNVERIFIED).
- `evidence/UNVERIFIED.md` — exact blockers: 10 Polygon dust rows, post-recon new pools, Aave aToken enumeration, bridge quotes, exit-only mint-revert fork test.
