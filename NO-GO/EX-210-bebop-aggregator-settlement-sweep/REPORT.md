# EX-210 — Bebop Aggregator — Base (BebopSettlement & JamSettlement residual sweep)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:59:35Z / Base block 74760000 (`0x5a170295d82d73da37dc850d3723e64b1c031d1682838fb7c60e714a372999a0`)
**Dossier:** `extractables/executable_now/EX-210-bebop-aggregator-settlement-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The BebopSettlement `swapSingleFromContract` and JamSettlement `settle` self-dealing bugs are **still live and fork-proven** on Base at fresh block 74760000 (unchanged bytecode hashes), but the live extractable value has collapsed to **dust: $0.0662 realizable-exit upper bound** (or $0.0749 if you mark the drained MUSE tokens at stale Dexscreener mid) across both Base settlements. Dossier claimed ~$0.215 on Base; the BebopSettlement WETH balance (54,327,369,365 wei, ~$0.0836) is **already 0** and the sole MUSE Aerodrome pool is **empty** (1,993 wei MUSE / 1,194 raw USDC at pin, `liquidity()=0`). Best-case Base net after realistic sweep+swap gas is **~$0.027**; all-in from the ETH treasury after live Relay funding+repatriation fees is **negative ~-$0.0226**. This is decisively below the $5 GO floor. **NO-GO** (bug real, economics fail).

## 1. Dossier re-derivation against live state

- Chain Base (chainId 8453). Fresh pinned block **74760000**, timestamp **1798142375** = 2026-12-24T19:59:35Z, block hash `0x5a170295...999a0`, baseFee 5,000,000 wei; observed RPC `eth_gasPrice` = 6,000,000 wei. ETH/USD Chainlink Base feed `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70` answer **$1533.35** (updatedAt 1798141243), saved raw in `evidence/live_state.json`.
- **BebopSettlement** `0xbbbbbBB520d69a9775E85b458C58c648259FAD5F`: runtime 24,163 bytes, codehash `0x40b1c5637464f23d54cebf5f7a89a31b479a21960237a1976d8c94b0b6a8e970` at dossier pin 74495000, 74512823, and fresh pin 74760000 — unchanged. Sourcify exact-match source confirms `swapSingleFromContract` checks only `msg.sender == order.taker_address`, sets filled amount to `IERC20(order.taker_token).balanceOf(address(this))`, and forces `Commands.TRANSFER_FROM_CONTRACT (0x08)`; `maker_amount=0` passes. No role/oracle/allowlist.
- **JamSettlement** `0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6`: runtime 24,433 bytes, codehash `0x8ce8c382b06d47e6a1a676d8e56cc2fdd8942b23b9e7479ce9557b90d439523b` unchanged at 74495000/74760000. Source confirms `validateOrder` skips signature check when `order.taker == msg.sender && !usingPermit2`; `transferTokensFromContract(..., transferExactAmounts=false)` sets amount to full `balanceOf(this)` and only checks `amount >= minAmounts[i]` (0), then transfers to `order.receiver`.
- Fresh fork tests (`evidence/fork_test.t.sol` + `.log`) execute deployed bytecode at 74760000: Bebop sweeps MUSE 208.7e18, NATO 11e18, SANTA 50e18 exactly to attacker; Jam sweeps MUSE 447.96e18 + NATO 31e18 in one `settle` call. Bebop WETH negative control: WETH balance is **0**; call sweeps 0.
- Fresh token holdings across the dossier's 101 priced Base token list + all 35 Bebop/Jam held tokens (`evidence/fresh_*_balances_all_tokens.json`, `holdings_*_breakdown.json`): see difference table. Code/bug path live; victim approval path not needed for residual sweep.

| Item | Dossier said (pin 74495000) | Live at pin 74760000 | Difference / reconciliation |
|---|---|---|---|
| BebopSettlement WETH | 54,327,369,365 wei (~$0.0836) | **0 wei** | Already swept/removed; −$0.0836 gross |
| BebopSettlement MUSE | 208.7 MUSE | 208.7 MUSE | Same balance, but pool drained → $0 exit |
| BebopSettlement NATO | not counted in summary | 11 NATO (11e18) | +$0.00355 at live Dexscreener price |
| BebopSettlement SANTA / dust | 50 SANTA + dust | 50 SANTA + 1 raw USDC + 15 other nonzero tokens | upper bound $0.03080 excl MUSE |
| JamSettlement MUSE / NATO | 447.96 MUSE / 31 NATO | 447.96 MUSE / 31 NATO | Same balances; MUSE exit drained $0; NATO live price $0.0003224 |
| JamSettlement other tokens | ~$0.077 total (with MUSE) | 26 nonzero tokens, priced upper bound **$0.03543** excl MUSE | MUSE stale mark evidence; total $0.04133 incl stale mark |
| MUSE price / liquidity | $0.0001011, $10.06M liquidity | Dexscreener shows $0.00001318/$1.4M, **but on-chain Aerodrome clone `0x572e0cAE...` holds 1,993 wei MUSE + 1,194 raw USDC, `liquidity()=0`** | Pool held 95,000,617,427,507,040,336,339,814,554 wei MUSE at block 74600000, only 1,993 wei at 74700000 → exit is **$0** |
| Base total | ~$0.215 net $0.20 | **$0.06623 realizable-exit upper bound; $0.07489 incl stale MUSE** | Dossier overstates ~3.2x; live <$5 by >65x |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH (L1) → Base:** Relay intents live quote (`evidence/bridge_quotes.json`): send 0.0001 ETH ($0.153009) → receive 0.000086681876354497 ETH on Base ($0.132631), fee/loss **$0.020378**, ~1 min. Above the tiny needed amount, but fixed relayer fee is ~$0.020. Fallback: official OP-Stack Base bridge `L1StandardBridge 0x3154Cf16ccdb4C6D922629664174b904d80F2C35` `depositETH(uint32,bytes)` (L1 gas only ~$0.01–0.03, 1–3 min, no bridge fee) or CEX (KYC/fixed withdrawal fee > profit).
- **Base → ETH:** Relay intents live quote: 0.00015 ETH ($0.229514) → 0.0001309057606933 ETH ($0.200298), loss **$0.029216**, ~1–4 min. Fallback: official L2StandardBridge `0x4200000000000000000000000000000000000010` + OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` prove/finalize after 7-day challenge (no fee, but not economic for dust); CEX fallback fixed fee/withdrawal minimum exceeds profit.
- **Gas token:** ETH is native on Base; acquire in the same Relay/bridge funding transfer. No separate gas-token swap.
- **All-in economics:** funding + repatriation round-trip costs $0.049594 on a $0.0662 gross upper bound before even gas/swap; after the optimized $0.02703 Base net, net to ETH treasury is **-$0.02257** (you lose money from L1 treasury). If already funded on Base, max net is ~$0.02703. This is well under the $5 GO threshold.

## 3. Private mempool / front-running

- Base has **no public peer-to-peer mempool** (sequencer ordering); no canonical Flashbots/MEV-Blocker relay for Base. Submit through the Base sequencer/private RPC path: direct sequencer endpoint `https://mainnet-sequencer.base.org` (tx submission only) or a trusted private/owned Base RPC; optionally `https://base.merkle.io`. Do not split into public txs.
- Copycat analysis: the JamSettlement sweep needs only one call and no signature; any searcher who sees a publicly submitted tx can copy the order/receiver (but not steal from an already-included tx). Bebop's `swapSingleFromContract` is signed over attacker's chosen `taker_address == msg.sender`, so a copycat cannot reuse the signature from a different sender; front-running would consume balances first. Because the gross value is <$0.08, a priority-fee race is not economically rational, but any copycat kills the dust. Worst-case loss on failed/raced tx is Base gas (~$0.002–0.03), not principal.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** required asset is **none** (principal $0). Attacker self-signs as maker for Bebop (`maker=taker=attacker`, `maker_amount=0`) or calls Jam `settle` as `taker=receiver=attacker` with msg.sender==taker skipping signature. Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` has aWETH `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7` with **18,773,621,425,789,540,962,169 wei WETH** live (and Balancer Vault `0xBA1222...` 21.238 WETH; Uniswap V3 WETH/USDC 500 pool 2,489.05 WETH), so WETH loans are abundant; MUSE/NATO are not Aave reserves. **Unnecessary** — no asset needs borrowing.
- **Hypothesis 2 — acquisition-only flashloan:** not applicable; no token acquisition/position required. Attacker only sends gas.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is required or produced; exploit sweeps residual ERC-20 balances.
- **Hypothesis 4 — flashloan + collateralized loop:** not applicable/uneconomic; zero principal, no market for the swept dust, and gross total $0.06623 cannot service any loop or collateral.
- **Hypothesis 5 — cross-chain/non-atomic:** unnecessary; both contracts are on Base and calls are single-block atomic, no gate, lock, oracle, or victim action. Funding route only needed for Base gas.
- **Final determination:** **unnecessary (capital is dust; principal $0)**. `verdict.json`: `flashloan_feasible=false`, provider empty, fee $0. Exact Max Base net ~$0.02703 after gas/swap assumptions; all-in from ETH treasury −$0.02257.

## 5. Minimum capital and loopability

- **Minimum capital:** principal $0; optimized sweep+swap gas 3,025,000 gas × 6,000,000 wei = 18,150,000,000,000 wei = 0.00001815 ETH = **$0.02783**; L1 fee ~$0.000057; funding Relayer fee ~$0.020378 if coming from L1 → all-in **~$0.04821** (fits $500 trivially). If starting on Base, ~$0.02783 gas only.
- **Loopability:** none. One-shot residual balance sweep; after sweep, BebopSettlement/JamSettlement token balances go to 0 (except free tokens if any sent later) and there is no recurring reward/emission or source of new residuals. `loopable=false`, `loops=0`. Binding constraint: gross value ($0.0662 upper bound, ~$0.055 in sellable subset) < gas+swap costs for most tokens and << $5 floor; no meaningful cumulative scaling.

## 6. Maximum profit and siblings

- **Max extractable now:** Optimized subset (Bebop: SANTA, PEPE, SXC, WCOR, NATO; Jam: NATO, SXC, PEPE, MIRROR, AEON, TRUMP): gross $0.0549149; gas 3,025,000 gas = $0.0278303; Base net **$0.027028**; full priced-token upper bound (all observable pairs, ignoring per-token swap gas) **$0.066232** excluding drained MUSE, or **$0.074886** marking MUSE at stale mid. Neither reaches $5.
- **Sibling table** (full JSON `evidence/sibling_table.json`, live spot checks `evidence/sibling_live_checks.json`):

| Target | Chain | Address | TVL / holdings (live) | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| BebopSettlement | Base | `0xbbbb...FAD5F` | $0.03080 realizable (WETH 0, MUSE exit $0) | ~$0.014 net Base subset | live fork-proven; dust NO-GO |
| JamSettlement | Base | `0xbeb0...F4ea6` | $0.03543 realizable (MUSE exit $0) | ~$0.013 net Base subset | live fork-proven; dust NO-GO |
| BebopRouter | Base | `0xBeb0...a3bf2A` | MUSE 312.18 (drained $0) + airdrops; dossier ~$0.40 | $0 proven | requires routerSigner-supported order; not sweepable via these paths |
| BebopSettlement | BSC | `0xbbbb...FAD5F` | live WBNB ~$0.0216 + USDC ~$0.00145, USDT 0 | <$0.02 | code 24,163 B; dust |
| BebopSettlement | Ethereum | `0xbbbb...FAD5F` | live USDC 35,839 raw ($0.0358) + USDT 100 raw | <$0.03 | dust |
| JamSettlement other chains | OP/Arb/Poly/Avax/Robinhood/etc | `0xbeb0...F4ea6` | dossier: Robinhood ~$0.137, others dust (UNVERIFIED live) | <$0.4 all chains | even combined << $5 |

- **Duplicate/overlap check:** `pocs/INDEX.csv` only contains EX-210 and EX-211 for these protocols; grep of all 223 dossiers and all existing EX report verdicts/reports found no other Bebop/JamSettlement addresses; no overlap with prior reports. Dossier is the only prior write-up.

## 7. Timing, locks and maturity

- No gate, epoch, NAV, oracle, keeper, victim signature, or lock for the residual-balance path. Execution is permissionless and atomic now (fresh fork proof at block 74760000). `maturity_days=0`, `maturity_date=""`.
- Best execution window is immediately before any other sweeper takes residual balances; because value is dust and copycats can zero it, there is no economic reason to race. Dated calendar: T0 (fund Base gas via Relay ~1 min) → T0+~1 min sweep calls → optional exits (DEX swaps) → repatriation via Relay ~1–4 min (or official bridge 7 days, uneconomic). Historical victim-approval drain via Jam interactions is not counted (no valuable approvals found in dossier's event scan; not re-scanned live).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/upgrade/pause/guard changes | L | L | codehash unchanged at pin and dossier pins; fork test executes deployed bytecode; script preflights MUSE balances >0 | L |
| Asset balances swept by another actor before inclusion | H | H | none — permissionless public calls, dust bait; can only race or lose gas | H (value goes to $0) |
| Market: MUSE exit pool already drained; dust token liquidity/prices move | H | H | measured on-chain pool: 1,993 wei MUSE/liquidity 0; exclude MUSE; conservative upper bound includes stale mark | H (realized value $0 for MUSE) |
| Execution: gas spike / RPC / nonce / key handling | L | L | 6 gwei observed; total gas ~0.0278 USD; dry-run first; key only from env; script aborts if preflight fails | L |
| MEV/front-run/copycat on Base | H | M | private sequencer route / direct RPC; single atomic calls; worst-case loss gas only | M |
| Bridge: Relay solver failure/delay or fixed fee > profit | M | M | official Base bridge fallback (7d) / CEX; all-in net negative at dust size → do not execute | M |
| Regulatory/legal: no securities/KYC, public permissionless function | L | L | standard on-chain interaction; no mixer/privacy tooling | L |
| Counterparty/admin: settlement upgrade/pause/withdraw by admin | L | M | no proxy/upgrade observed (runtime immutable address, codehash unchanged); no admin call needed | L |
| Worst-case loss including gas/bridge | M | L | if execute from Base: max loss gas ~$0.03 plus any dust opportunity; if bridge round-trip: ~$0.05 bridge fees + ~$0.03 gas; no principal at risk beyond ~$0.08, and rationale says do not execute | L |

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/Exploit.s.sol`, `unsigned_tx.json`, vendored `lib/forge-std/` (not listed in `verdict.files`). Evidence: `evidence/fork_test.t.sol`/`.log`, `evidence/broadcast_dryrun.log`, raw state JSONs.

- Dry-run (default, no key, no broadcast; throws no tx):
```bash
cd execution-campaign/reports/EX-210-bebop-aggregator-settlement-sweep/broadcast
export RPC_URL="https://mainnet.base.org"   # or your Base RPC
./run.sh --dry-run
```
Expected output: `chain=8453 pin=74760000 jam_MUSE=447960000000000000000 bebop_MUSE=208700000000000000000`, `jam_tokens_swept 26`, `bebop_tokens_swept 18`, `=== EX-210 DRY RUN COMPLETE: no transaction signed or broadcast ===`.
- Guarded broadcast (NO-GO economics; only for audit reproduction). Reads `PRIVATE_KEY` only from env, never prints it:
```bash
export RPC_URL="<your Base RPC>"
export PRIVATE_KEY="<loaded from secret manager into env, never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-210
./run.sh --broadcast
```
- `unsigned_tx.json`: unsigned template tx to JamSettlement `settle` with MUSE+NATO buyTokens (placeholder receiver `0x...bEEF` must be replaced by your EOA); `submit.sh` only publishes a pre-signed `SIGNED_TX` after `CONFIRM_SUBMIT=YES_SUBMIT_EX-210`, never signs. Private-mempool submission: `cast rpc eth_sendRawTransaction` via `https://mainnet-sequencer.base.org` or private Base RPC; never public mempool.
- Preflight/abort conditions: wrong chain id; MUSE Jam or Bebop settlement balance becomes 0; script requires at least one Jam and Bebop token swept; any revert; missing CONFIRM_BROADCAST/PRIVATE_KEY on broadcast. Rollback/exit plan: sweeps are individual atomic calls; if one reverts, only gas lost; no helper contract, no allowance, no lock; exit any swept tokens via DEX or leave them (dust), then Relay/bridge back if economically worth it (currently not).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The bug is real, live, permissionless, and fork-proven on Base at block 74760000 (unchanged Bebop/Jam bytecode), but economic value is **$0.06623 realizable-exit upper bound** ($0.07489 including invalid MUSE mark), **below the $5 GO floor by >65x**. Best-case Base net after realistic gas/swaps is **$0.02703**; all-in from the ETH treasury after live Relay fees is **-$0.02257**. Dossier overstates Base value ~3.2x because Bebop WETH was already swept and the MUSE pool is drained; dossier's claimed $0.20 net is not realizable now. What would flip the verdict: if the settlement contracts receive >~$5 of new sellable residual tokens (or a useful victim approval exists) and exit liquidity returns; re-run fresh state and scripts before considering. Residual caveats: non-Base sibling values not fully re-derived live (dossier total <$0.5); v4 dust exits unverified; no broadcast performed.

## 11. Evidence index

- `evidence/live_state.json` — raw RPC block pin, code hashes, balances fresh/dossier pins, Chainlink raw, flashloan lender raw balances, MUSE pool raw state.
- `evidence/pin_comparison.json` — dossier vs live table values and differences.
- `evidence/dex_pairs_fresh.json`, `evidence/dex_muse_fresh.json` — raw Dexscreener responses (live prices/liquidity; MUSE stale pair evidence).
- `evidence/holdings_bebop_breakdown.json`, `evidence/holdings_jam_breakdown.json`, `evidence/fresh_bebop_balances_all_tokens.json`, `evidence/fresh_jam_balances_all_tokens.json` — per-token fresh balances/exit notes.
- `evidence/fork_test.t.sol`, `evidence/fork_test.log` — Foundry fork tests at 74760000 (PASS, deployed bytecode).
- `evidence/flashloan.json` — all 6 flashloan hypotheses with live lender balances and exact math.
- `evidence/bridge_quotes.json` — Relay live quotes + official Base bridge fallback.
- `evidence/calculations.json`, `evidence/calculations.md` — exact arithmetic.
- `evidence/sibling_table.json`, `evidence/sibling_live_checks.json` — sibling/duplicate checks.
- `evidence/verified_source_excerpts.md` — Sourcify exact-match source for vulnerable functions.
- `evidence/unverified_blockers.md` — explicit UNVERIFIED limits (dust token enumeration, non-Base siblings, v4 exits).
- `evidence/broadcast_dryrun.log` — canonical run.sh dry-run output.
