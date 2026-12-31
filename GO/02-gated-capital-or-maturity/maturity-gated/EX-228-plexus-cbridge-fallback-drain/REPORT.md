# EX-228 — PLEXUS — PlexusDiamond Hop fallback drain (Arbitrum + Polygon)

**Verdict:** GO · **Category:** maturity_gated  
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T06:02:24Z (pins: BSC 142278107, Arbitrum 537905473, Polygon 99925206, Ethereum 26741047)  
**Dossier:** `extractables/executable_now/EX-228-plexus-cbridge-fallback-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Plexus's old single-hop facets pass a zero-amount swap into the diamond's `LibPlexusUtil._tokenDepositAndSwap` fallback, which returns the diamond's **entire destination-token balance** when no swap delta exists; the facet then bridges that balance out to the caller's recipient address. The dossier's cBridge path is dead live (cBridge governance disabled USDT/USDC on BSC/Arbitrum/Polygon; `minSend=max_uint256`, `maxSend=1`), but the same deployed diamond exposes a live `HopFacet.swapAndBridgeToHop` with the same bug on Arbitrum and Polygon. Fork tests at fresh pins drain **5.924101 USDT** (Arbitrum) + **2.242288 USDT** + **3.609353 USDC.e** (Polygon); after Hop AMM wrap and self-withdraw on L1 the gross is **11.802360 USDC/USDT**. All-in costs at live gas/quotes (L1 claim gas, swaps, Relay gas funding, source gas) are **$2.90**, giving **expected net now ≈ $8.90** to an Ethereum treasury. Capital requirement is **$6.80** (gas float only, no principal; no flashloan needed). The Arbitrum Outbox challenge period (45,818 L1 blocks ≈ 6.36 days; 6.454 days observed) gates the full package to **maturity 2027-01-05T17:00:00Z** (6.45 days); Polygon claims settle in ~18 minutes after commit/checkpoint. BSC's stranded 7.667 USDT + 4.111 BUSD and other sibling deployments are excluded because every tested exit is dead/trapped.

## 1. Dossier re-derivation against live state

**Protocol / pins.** Plexus diamond proxies: BSC current `0xb1b3Ab4327020959D1243536CFEd69fA21B8C0C6`, Arbitrum `0x959AD92eaDD9e166FC98F504524458B9b68e9090`, Polygon `0xE5F17F9dFb6d229619C9B36df5eFE38C439bA509`. Fresh exact pins used for all raw `eth_call`/`eth_getCode` reads are in `evidence/pins.json`; raw RPC bodies in `evidence/raw_rpc_plexus.json`, `evidence/raw_rpc_plexus_calls.json`, `evidence/raw_facets_calls.json`.

**Bug path in deployed code.** `HopFacet.swapAndBridgeToHop(SwapData, HopDescription)` calls `LibPlexusUtil._tokenDepositAndSwap(_swap)`; in the old facet's deployed `LibPlexusUtil`, the fallback branch computes `dstAmount = dstToken.balanceOf(address(this)) - initDstTokenBalance` (returning the full balance when `initDstTokenBalance` is zero and no swap delta is produced), instead of reverting on a zero-delta/no-op swap. In our call `swap.srcToken = native`, `swap.amount = 0`, `swap.swapRouter = 1inch v5`, `swap.callData = owner()` (`0x8da5cb5b`), `swap.dstToken = target stablecoin`; the swap is skipped/no-op and the fallback returns the diamond's whole token balance. `hDesc.amount` therefore becomes the full balance and `HopFacet._hopStart` approves and calls Hop bridge `swapAndSend(dstChainId=1, recipient=attacker, amount, bonderFee=5000, ...)`. Hop's `L2_AmmWrapper` swaps canonical token to hToken through the Hop AMM and sends a Hop L2→L1 transfer. Because the diamond has zero fee (`LibPlexusUtil._fee` returned 0 in traces), 100% of the balance is used.

**Live state at pin.** `swapAndBridgeToHop` is present in the live facets (`evidence/facets_live.json`, selectors + bytecode sizes). Fork tests (`evidence/fork_tests.log`) show:
- Arbitrum pin 537905473, block hash `0x7a40b3b0…`, ts `1798593344`: diamond USDT balance `5,924,101` → `0`; Hop bridge `0x72209Fe68386b37A40d6bCA04f78356fd342491f` `pendingAmountForChainId(1) = 5,947,809` (Hop AMM output).
- Polygon pin 99925206, block hash `0x2cc277e6…`, ts `1798593345`: diamond USDT `2,242,288` → `0`, bridge `0x6c9a1ACF73bd85463A46B0AFc076FBdf602b690B` pending `2,243,236`; diamond USDC.e `3,609,353` → `0`, bridge `0x25D8039bB044dC227f741a9e381CA4cEAE2E6aE8` pending `3,611,315`.
- On Polygon, `L2_PolygonMessengerProxy.commitTransfers(1)` called by an EOA (`msg.sender == tx.origin`) consumes the pending leaf and sets pending to 0; fork test passes (gas 408,884). On Arbitrum, `commitTransfers(1)` is permissionless because `lastCommitTimeForChainId(1)=1797227446`, `minimumForceCommitDelay=14400`; fork trace emits the `TransfersCommitted` root (= single leaf transferId) before Foundry's missing `ArbSys 0x64` precompile limitation (documented under UNVERIFIED; historical live tx confirms behavior).

**Dossier error table.**

| Dossier claim | Live observation (2026-12-30) | Difference / correction |
|---|---|---|
| cBridge USDT path is live on BSC/Arbitrum/Polygon | cBridge `Bridge.minSend[USDT]=max_uint256`, `maxSend[USDT]=1` on BSC/Arb/Polygon; API marks tokens `transfer_disabled/xfer_disabled`; fork call on Arb at pin reverts `amount too small` | **Path dead** due cBridge governance txs Arb blocks 537658818/537658836 (~2026-12-20); cannot be used. |
| Gross ≈ cBridge amounts on BSC/Arb | BSC USDT 7.667 + BUSD 4.111 are stranded; no live bridge; Arb 5.924101 USDT & Polygon 5.851641 USDT/USDC.e extractable via Hop fallback | Switch asset path to **HopFacet**; BSC value excluded. |
| Flashloan/capital framing | No principal needed; exploit is a zero-amount swap call; only gas/funding capital required ($6.80) | Flashloan unnecessary (see §4); correct min capital. |
| Claim timeline unspecified | Arbitrum Outbox challenge `confirmPeriodBlocks=45818` (~6.364 d); observed commit→L1 claim 6.454 d; Polygon checkpoint ~18 min observed | Full maturity 6.45 days from T0. |

**Live guards/limits.** HopFacet is present and callable on Arb/Polygon diamonds; `swapAndBridgeToHop` selector matches the dossier selectors; no pause observed. Diamond balances match pinned values at recheck ~05:31 UTC. The cBridge path, Stargate (`totalWeight()=0` on all three USDT pools → `SafeMath: division by zero`), Hyphen (min caps 10 tokens; destination executors dead/trapped), Multichain (BSC call `FORBIDDEN`, Arb/Poly eth_call succeeds to deprecated router but relay API offline and no recent destination payouts), and Across facets (`RemovedFunction()` selector `0xcbb46e94`) are proven dead/trapped → excluded. Details in `evidence/negative_paths.json` and `evidence/source_excerpts.txt`.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum gas:** Relay native ETH 1→42161 live quote: 0.001 ETH → `0.000986179220855646` native ETH, relayer+gas fee ≈ **$0.132** total (`$0.021815` relayer + `$0.110339` gas est) delivered in ~seconds. Fallback: Across SpokePool 1→42161 native ETH/WETH (0.002 ETH quote fee `4,859,484,605,489` wei ≈ $0.0077, fill ~2s, min deposit 0.00031744 ETH; WETH requires unwrap), canonical Arbitrum Inbox retryable ticket (slow/step), CEX (KYC/fees).
- **ETH → Polygon gas:** Relay native ETH 1→137: 0.001 ETH → `27.910523644214390785` native POL, fee ≈ **$0.150** (`$0.039659` relayer + `$0.110282` gas). Fallback: Across 1→137 WETH (0.002 ETH fee `2,817,351,606,730` wei ≈ $0.0044, min 0.00031744 ETH; swap WETH→POL or use WETH as gas via 4337/bundler is harder), Polygon PoS RootChainManager deposit (slow), CEX fallback.
- **Source → L1 profit asset:** Hop bridge itself is the repatriation route: `swapAndSend` on Arbitrum/Polygon sends canonical USDT/USDC.e via Hop L2 bridge; after commit and (for Arbitrum) Outbox confirmation, `withdraw` on the Hop L1 bridge pays canonical **USDT** (`0x3E4a3a4796d16c0Cd582C382691998f7c06420B6`) or **USDC** (`0x3666f603cc164936c1b87e207f36beba4ac5f18a`) on Ethereum. Polygon uses `L2_PolygonMessengerProxy.commitTransfers` then public proof API and wrapper `receiveMessage(bytes)` (`0x1cd391bd1d915d189de162f0f1963c07e60e4cd6` USDT, `0x1e1607db33d38715544e595a5d8f94557c487dfa` USDC) then L1 `withdraw`. Historically, Polygon commit→L1 claim was 1,108 s (tx `0x6f4d…`, gas 595,848); Arbitrum commit→L1 claim was 557,677 s (Outbox tx `0xde67…` gas 200,547 + withdraw tx `0xcb60…` gas 105,739).
- **L1 → ETH treasury:** Profit is already L1 stablecoin. Optional swap full balance USDT/USDC→WETH via Uniswap V3 fee-100 pools (`USDT/WETH 0xc7bbec68d12a0d1830360f8ec58fa599ba1b0e9b` token balance 178,400.006569 USDT; `USDC/WETH 0xe0554a476a092703abdb3ef35c80e0d76d32939f` USDC balance 921,197.103005) then unwrap WETH→ETH. Pool depth > $178k/$921k → price impact for $11.8 is < 0.01% (≈ negligible), fee 0.01% (~$0.0012) + ~150k gas per swap (~$0.21 at 0.9 gwei/$1,573.96).
- **Net repatriated value:** gross $11.80236 − L1 gas $2.5470 − swap pool fees $0.0012 − gas funding $0.2820 − source gas $0.0700 = **$8.9022 net** (rounded $8.90). No bridge fee on profit beyond Hop's own AMM/pool spread captured in the source-side pending amounts; no bonder (self-withdraw passes `bonderFee=0` to `_fulfillWithdraw`).
- **Risk/limits:** Relay/Across are external quote providers; if unavailable, gas can be sourced via CEX or canonical bridges at higher fixed cost. Hop L1 bridge bonder capacity is currently zero (`credit==debit` for active bonders), so instant bonding is unavailable; self-withdraw after root is the verified path. `claim.py` is resumable across days.

## 3. Private mempool / front-running

- **Arbitrum:** No official private relay/mempool from the sequencer; the sequencer orders by arrival time. Use bloXroute `arbitrum_private_tx` (or Merkle/Blocknative private RPC if available) by setting `ARB_PRIVATE_RPC_URL`; submission command is simply `./run.sh --broadcast --stage source` with that env. A copycat observing the public exploit can replay the same calldata (permissionless, no auth) before inclusion; mitigation = private submission + immediate exploit and commit. Worst-case loss if copied before inclusion = gas only (~$0.05 on Arbitrum). Commits are value-free; front-running a commit cannot steal tokens (the root is fixed and recipient is our address).
- **Polygon:** Use Polygon Private Mempool (PoS validator elect endpoint) or bloXroute `polygon_private_tx` via `POLY_PRIVATE_RPC_URL`; do not expose exploit tx to public mempool. Commit must be from an EOA (`msg.sender == tx.origin` in L2 messenger proxy). Same copycat analysis: exploit calldata is permissionless; private submission + same-tx commit where possible (here commit is a separate EOA tx due to base bridge/proxy design; Polygon commit can follow immediately with tiny gas).
- **Ethereum L1:** Submit Outbox execution / Fx `receiveMessage` / `withdraw` via Flashbots Protect or MEV Blocker (`L1_PRIVATE_RPC_URL`); these calls pay fixed recipient and cannot be redirected by a front-runner. Even public submission is safe from theft, only gas-wasting if someone calls execute first (idempotent? Outbox marks executed per message; attacker cannot change recipient). Use private RPC by default.
- **Atomicity:** exploit is a single tx per chain; claim is non-atomic by protocol design (cross-chain wait). No leverage/loan is at risk during the wait.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** Not applicable/not needed: the exploit transfers no principal from attacker to protocol; `swapAndBridgeToHop` takes the diamond's own token balance and bridges it to attacker's recipient. No asset is borrowed or repaid in the same tx. Flashloan would add a fee and cannot improve extraction (borrowed tokens never enter the call; diamond ignores `msg.value`/attacker balances because `swap.amount=0`).
- **Hypothesis 2 — acquisition-only flashloan:** The only acquisition is native gas tokens (ETH/POL) on Arb/Polygon and L1 ETH for claim gas. Flashloans cannot provide native gas for transaction fees (must be repaid in same tx and gas is paid in native coin). Live gas requirement is ~$6.80 total capital (0.002 ETH funding + 0.0018 ETH L1 claim gas + source gas), which is under the $500 budget; no flashloan beneficial.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** None used; diamond holds idle USDT/USDC.e and does not mint receipt tokens; no LP collateral.
- **Hypothesis 4 — flashloan + collateralized loop:** Not applicable; no loop of principal and no on-chain credit market needed. Loopability of profit is false (see §5).
- **Hypothesis 5 — cross-chain / non-atomic variant:** The only non-atomic component is the Hop commit→L1 claim wait; it requires no borrowed capital (profit is not needed up front). Gas float can be held as ETH/POL; no lender risk.
- **Determination:** `flashloan_feasible=false`; provider **"none needed (zero principal; gas-only)"**, fee **$0**. Exact lender checks are therefore not value-relevant; for completeness, if someone insisted on holding stablecoins, Aave/Uniswap lenders exist on Arb/Polygon, but using them would be strictly worse (fees + repayment) and unnecessary. Minimum capital math: 0.001 ETH Relay fee+gas to Arb ($0.132) + 0.001 ETH to Polygon ($0.150) + L1 claim/swap gas 1,797,982 gas × 0.9 gwei = 0.001618 ETH ($2.547) + buffers/source gas (~$0.17) + price/volatility buffer = **$6.80**. Fits $500 with 73× headroom.

## 5. Minimum capital and loopability

- **All-in minimum capital:** $6.80 (native gas float; zero asset principal; no flashloan fee; no token acquisition of USDT/USDC needed because source pulls from diamond; only minimal ETH on L1 and native gas on Arb/Polygon). Under $500 by ~$493.
- **Worst-case loss:** max ~$6.80 gas/funding if every source tx is front-run/reverts and no profit is claimed; realistically ~$0.05–$0.17 per failed source tx plus L1 claim gas only if claim fails after crossing (still recoverable later via `claim.py` or manual proof).
- **Loopability:** **false / 0 loops.** The diamond's balance is a one-time finite pot; after drain the balance is 0 and the bug has no recurring inflow (users had left dust/stranded funds; balance does not accrue). Cumulative profit curve is a single step at maturity (~$8.90), not a repeating stream. Stop condition: `balanceOf(diamond) == 0` for both USDT and USDC.e. No restart/reset path.

## 6. Maximum profit and siblings

**Max at current state = gross $11.80236 − costs $2.9002 = $8.9022** (current pins; if L1 gas doubles to ~2 gwei, net ≈ $5.9 still > $5; if ETH doubles, cost increases ~$1.7, net ≈ $7.2). Arithmetic shown in `evidence/calculations.json`/`calculations.md`:
- Arb USDT 5,924,101 raw → Hop swap output/pending 5,947,809 raw = 5.947809 USDT.
- Poly USDT 2,242,288 raw → pending 2,243,236 raw = 2.243236 USDT.
- Poly USDC.e 3,609,353 raw → pending 3,611,315 raw = 3.611315 USDC.
- Gross = 11,802,360 raw = $11.802360.
- Costs = L1 gas 1,797,982 × 0.9 gwei × $1,573.96 = $2.5470; pool fee $0.0012; Relay funding $0.282; source chain gas $0.070 (Arb ~650k L2 gas + L1 data, Polygon ~1.1M gas × 280 gwei = 0.000308 POL = $0.017; rounds) → $2.9002. Net $8.9022.

**What caps total:** diamond token balances (one-time), Hop AMM slippage (exact pending quoted from fork state), L1 gas and 6.45d maturity (capital-at-risk/price of ETH for gas, plus target stablecoins are $1). Exit liquidity is not a constraint ($11.8 vs >$178k/$921k Uniswap pools).

**Sibling table:**

| Chain / target | Address | Live value (pinned/current) | Estimated extractable | Status / evidence |
|---|---|---|---|---|
| Arbitrum PlexusDiamond | `0x959AD92eaDD9e166FC98F504524458B9b68e9090` | 5.924101 USDT | $5.69 net of total costs? Included above | **Included** — fork tested |
| Polygon PlexusDiamond | `0xE5F17F9dFb6d229619C9B36df5eFE38C439bA509` | 2.242288 USDT + 3.609353 USDC.e | included above | **Included** — fork tested |
| BSC PlexusDiamond | `0xb1b3Ab4327020959D1243536CFEd69fA21B8C0C6` | 7.667223 USDT + 4.111491 BUSD | $0 | **Excluded/stranded** — cBridge disabled, Stargate `totalWeight=0`, Hyphen min 10 and dead executors, Multichain FORBIDDEN; no live exit |
| zkSync Era PlexusDiamond | `0x7667915530FBF47FF822770d2A4458766ABcCcBC` | 0.003266 WETH (~$5.14) + dust native | $0 proven | **Sibling/unverified** — current `SwapFacet` uses multi-hop selector `0xf6d74337` (subtraction-based `LibPlexusUtil`), no single-hop fallback proven; 1inch v5 absent; excluded |
| BSC legacy diamond | `0xd8b4647c008930ad2da3eb70e34589eefc22112e` | 0.499538 USDT + 555 wei BUSD | $0 | legacy dust; below $1 |
| Polygon legacy | `0xc318aab0f656905dad4185fff77c16d742365c08` | 0.25 POL (~$0.014) | $0 | dust |
| Base/Avalanche/Scroll/Optimism/Fantom diamonds | other Plexus deployments | 0 / dust (Fantom 0.000000000026 WFTM) | $0 | nothing material |
| **Duplicates/overlap** | — | — | — | `pocs/INDEX.csv` only EX-228 mentions Plexus; grep of EX-01..223 reports finds no Plexus target; no duplicate GO. (Unrelated EX-36 mention is not this target.) |

## 7. Timing, locks and maturity

- **T0 (state/package):** 2026-12-30T06:02:24Z (pins at ~01:15Z; current recheck 05:31Z).
- **Best execution window:** immediately — drain Arb + Polygon in separate source txs; commit Polygon via proxy immediately (EOA; checkpoint ~18 min observed, public proof API); Arbitrum commit can be done immediately (permissionless after `lastCommitTime + 4h`; already passed). No external gate/manufacture needed beyond waiting for rollup confirmation.
- **Locks > 24h:** Arbitrum L2→L1 message must wait `confirmPeriodBlocks = 45,818` L1 blocks (× 12 s = 549,816 s = **6.364 days** minimum; historical observed **6.454 days** ≈ 557,677 s from commit to L1 execution). Use 6.45 days maturity → **maturity date 2027-01-05T17:00:00Z**. Profit at maturity ≈ $8.90 (assuming gas/ETH stable). Ways to shorten: none for Arbitrum canonical Outbox (bonder has zero available credit; Hop bonder capacity verified 0). Polygon portion (~$5.85 gross, ~$4.48 net after its share of costs) is claimable ~18 min after commit; could take that partial earlier, but full max carries the Arbitrum wait.
- **Dated calendar:** T0 2026-12-30 06:02Z → source+commit within ~10 min (Polygon claimable ~T0+20–60 min, checkpoint-dependent) → Arbitrum assertion confirmation by ~T0+6.4d → L1 Outbox execute + withdraw + swaps ~T0+6.45d (2027-01-05 17:00Z) → treasury USDT/USDC/WETH/ETH same day. Re-check proof API and RPC before each step.
- **No date-locked vesting/epoch gate**; the only lock is rollup settlement.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Source exploit front-run/copied from public mempool | M | M | Submit via private RPC/bloXroute/private mempool; immediate commit; worst-case loss gas only | Competitor drains diamond first → forgone $8.90, loss <$0.2 gas |
| Arbitrum Outbox/claim delay or proof bug (Foundry lacks ArbSys precompile; live chain works) | L | M | Use historically validated proof path (`claim.py` matches Dec-20 historical tx calldata/proof); verify roots on-chain before send; retry resumable | Funds remain in Hop bridge accounting; recoverable |
| Polygon public proof API outage / checkpoint delay | M | L | Wait/retry (`--wait`), generate payload from checkpoint/FxRootTunnel manually; Polygon portion can be claimed independently | Partial delay; Arbitrum portion unaffected |
| Hop L1 bridge pause/bonder insolvency | L | M | Self-withdraw ignores bonder (`bonderFee=0` in withdraw); verified bridge is canonical Hop L1; monitor pause/root; no funds sent to third party | If Hop governance pauses, wait; canonical bridge retains claim |
| Gas volatility / ETH price rise during 6.45d lock | M | L | Net > $5 even at 2× gas; pre-fund exact gas; don't hold more than needed; stablecoin profit not ETH-denominated | Net could fall ~$1–2; still > $5 |
| Smart-contract bug in Plexus facet changes/upgrade before execution | L | M | Preflight codehash/selector and exact balance checks in run script/test; execute immediately; abort if changed | If upgraded to fix before execution, no drain |
| Dossier wrong cBridge path / live changes (already observed dead) | H | H | Switched to verified HopFacet path; negative controls in fork tests (`cbridge_ok=0`, Stargate totalWeight=0) | Addressed in this report; residual risk that Hop path is also disabled between pin and execution — preflight |
| Token behavior / stablecoin depeg | L | L | USDT/USDC $1; short hold; swap promptly; no exotic tokens | Small depeg loss |
| Regulatory/legal or counterparty | L | L | Permissionless protocol claim, no KYC; private tx route; no counterparty custody | Low |

**Worst-case loss including gas/bridge:** ≤ $6.80 (gas float entirely lost if every tx fails/gets front-run) and no principal at risk; if source succeeds but claims are delayed indefinitely, invested gas ~$2.9–$3.0 until recoverable. No collateral/locked principal.

## 9. Execution package

- **Files:** `broadcast/README.md` (full guide/addresses/commands), `broadcast/run.sh` (dry-run default, guarded broadcast), `broadcast/submit.sh` (`--send` wrapper), `broadcast/script/PlexusActions.s.sol` (Foundry script; reads `PRIVATE_KEY` from env via `vm.startBroadcast`, never prints it), `broadcast/test/PlexusHopFork.t.sol` (6 fork tests at exact pins), `broadcast/claim.py` (dry-run plan default; `--send` signs locally with env key, builds/validates proofs, commits/claims/swaps), `broadcast/unsigned_txs.json`, `broadcast/foundry.toml`. Evidence in `evidence/` (see §11).
- **Dry run (no keys):** `cd execution-campaign/reports/EX-228-plexus-cbridge-fallback-drain/broadcast && ./run.sh --dry-run` → 6/6 tests PASS (logs exact balances/pending, cBridge revert, Stargate totalWeight 0). `python3 claim.py ...` without `--send` prints plans only.
- **Commands:** see `broadcast/README.md` for exact copy-paste sequence: source (Arb/Polygon exploits) → commits → Polygon claims via `claim.py` → Arbitrum claim after 6.45d via `claim.py` → swaps. Env names only: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX228`, `PRIVATE_KEY`, `ARB_RPC`, `POLY_RPC`, `ETH_RPC`, optional `ARB_PRIVATE_RPC_URL`, `POLY_PRIVATE_RPC_URL`, `L1_PRIVATE_RPC_URL`, `CLAIM_WAIT`, tx-hash envs for claim.
- **Preflight/abort conditions:** chain ids 42161/137/1; diamond codehash/source unchanged and balances exactly `5,924,101` / `2,242,288` / `3,609,353` raw at execution; `pendingAmountForChainId(1)==0` before exploit+commit; Arb `activeChainIds[1]` true and `lastCommitTimeForChainId(1)+14400 < now` (or caller bonder); Polygon `minimumForceCommitDelay==0`; Polygon commit from EOA only; Outbox `roots(sendRoot)!=0` and NodeInterface proof root equals confirmed sendRoot; wrapper `processedExits` false; abort if any mismatch.
- **Simulation/fork evidence:** `evidence/fork_tests.log` (all 6 tests PASS; gas used per test), `evidence/claim_plan_arb_historical.log` and `claim_plan_poly_historical.log` (validated against real historical txs: Outbox tx `0xde67…` proof matches, Polygon payload 12,102 hex chars accepted previously), `evidence/claim_validation.json`.
- **Private-mempool submission:** set `ARB_PRIVATE_RPC_URL`/`POLY_PRIVATE_RPC_URL`/`L1_PRIVATE_RPC_URL` to bloXroute/private endpoint before `./run.sh --broadcast`; `claim.py --send` uses env private RPC if set (falls back to read RPC only if absent).
- **Rollback/exit if first tx lands and second fails:** source exploit reverts = no state change (retry after preflight); exploit lands but commit reverts = pending transfer remains, call `commitTransfers(1)` again (permissionless) from any EOA; commit includes other pending leaves = single-leaf proof invalid, wait next cycle or append full Merkle proof (abort in current script); Outbox/wrapper/withdraw reverts = re-check proof/root and retry (resumable via saved tx hashes); never send tokens back to source assets. Profit exit via `claim.py swap` or keep L1 stablecoins.

## 10. Verdict and reasoning

**GO / `maturity_gated`** with **expected net now $8.9022** (≈$8.90), **max $8.9022**, **min capital $6.80**, **maturity 6.45 days (2027-01-05T17:00:00Z)**, **loopable=false (0 loops)**, **flashloan_feasible=false (none needed)**. The dossier's cBridge path is conclusively dead live; the same vulnerability remains exploitable through the live single-hop `HopFacet` on Arbitrum and Polygon with fork-proven extraction of 11.80236 stablecoins. After all-in L1/source gas, gas funding, and swap costs, net exceeds the $5 GO threshold with 1.8× margin; capital is < $500 by 73×; the only delay is Arbitrum's 6.36-day challenge period (plus observed ~0.09d overhead).

**Residual caveats for parent:** (1) end-to-end live claim not broadcast (read-only rule); proof path validated against real historical Arb/Polygon claim txs and a live latest-confirmed assertion dry-run; (2) Polygon public proof API is an external dependency with documented manual fallback; (3) Hop L1 bonders currently zero available credit — self-withdraw path assumes no bonder; (4) `UNVERIFIED`: Foundry fork cannot emulate ArbSys precompile for `commitTransfers` root event (live chain behavior confirmed via historical tx + trace), and swap gas units are estimates (300k each) — sensitivity checked (net > $5 at 2× gas/fees). (5) zkSync sibling WETH ~$5.14 not included.

## 11. Evidence index

- `evidence/pins.json` — exact block numbers/hashes/timestamps and gas price/prices per chain; `state_checked_at`.
- `evidence/raw_rpc_plexus.json`, `evidence/raw_rpc_plexus_calls.json`, `evidence/raw_facets_calls.json`, `evidence/facets_live.json` — raw `eth_call`/`eth_getCode` responses for diamond/facets at pins; selectors, code sizes, balances, config (cBridge min/max etc.).
- `evidence/facet_sources_meta_trimmed.json` — verified facet metadata/ABIs/addresses (source text stripped for size); `evidence/source_excerpts.txt` — bug-path and negative-path source/decompile excerpts.
- `evidence/fork_tests.log` — Foundry fork run at exact pins: 6/6 PASS, logs balances and Hop pending amounts, cBridge disabled revert, Stargate totalWeight=0; `claim.py` plan logs (`claim_plan_arb_historical.log`, `claim_plan_poly_historical.log`).
- `evidence/claim_validation.json` — historical claim tx validation (Arbitrum Outbox/withdraw, Polygon wrapper/withdraw, proof API, event/transferId encodings, pending=0 single-leaf assumption).
- `evidence/negative_paths.json` — cBridge disabled evidence (minSend/maxSend, disable txs, API flags), Stargate totalWeight=0, Hyphen caps/executor status, Multichain forbidden/offline, staleness/abandoned status of all alternatives; sibling balances/status; duplicates check.
- `evidence/stargate_mappings.json` — Stargate chain/pool mappings and pinned `totalWeight` reads.
- `evidence/exit_liquidity.json` — Uniswap V3 L1 pool depths/balances, source Hop AMM quotes, prices, stranded BSC liquidity.
- `evidence/bridge_quotes.json` — live Across and Relay quotes (ETH→Arb/Poly), funding/repatriation routes and fallbacks.
- `evidence/calculations.json`, `evidence/calculations.md` — exact raw amounts, cost line items, net/max/min capital, maturity arithmetic.
- `evidence/unverified.json` — UNVERIFIED items and exact blockers (end-to-end broadcast not done, proof API future availability, bonder credit zero, gas estimate units, zkSync sibling unproven).
- `evidence/bridge_quotes.json` timestamps `2026-12-30T06:00Z`; all raw numeric values stored as strings/ints exactly as RPC returned.
