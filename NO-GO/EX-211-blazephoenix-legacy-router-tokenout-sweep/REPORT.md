# EX-211 — BlazePhoenix — Base (legacy Router whole-balance `tokenOut` WETH sweep)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:59:35Z / Base block 74760000 (`0x5a170295d82d73da37dc850d3723e64b1c031d1682838fb7c60e714a372999a0`)
**Dossier:** `extractables/executable_now/EX-211-blazephoenix-legacy-router-tokenout-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy BlazePhoenix Router `0xc08Dd989c974e25185907A81394c8a4EE66b195C` still holds **76,749,516,707,846 wei WETH** at fresh Base block 74760000, and its `swapExactIn` whole-balance `tokenOut` accounting bug is **live and fork-proven** (attacker wraps 1e12 wei WETH, sweeps the full preexisting WETH, router ends at 0). But the total gross value is only **$0.11615**, best-case Base net after gas **$0.11339**, and all-in from the ETH treasury after live Relay funding/repatriation fees **$0.06375** — far below the $5 GO floor. **NO-GO** (bug real, dust economics). No flashloan is needed; Aave V3 WETH flashloan was fork-proven feasible with exact 5 bps repayment if leverage were ever wanted.

## 1. Dossier re-derivation against live state

- Chain Base (chainId 8453), fresh pinned block **74760000**, timestamp 1798142375 = 2026-12-24T19:59:35Z, hash `0x5a170295...999a0`, baseFee 5,000,000 wei; observed `eth_gasPrice` 6,000,000 wei (0.006 gwei). Chainlink ETH/USD Base feed `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70` = **$1533.35**.
- Legacy Router `0xc08Dd989c974e25185907A81394c8a4EE66b195C`: runtime **10,410 bytes**, codehash **0x5d5217243b91099036f9f195b5e23694ff143f14aa790fff5702746d86045f06** unchanged at dossier pin 74512823 and fresh pin 74760000; `VERSION() = "1.0.0"` confirmed by run.sh preflight. Source is unverified, so proof is direct execution of deployed runtime bytecode on a fresh fork (not a reimplementation).
- Bug path: `swapExactIn(Route,uint256,uint256,address,uint256)` (selector `0x36457c51`) pulls only `amountIn` WETH, executes a real WETH→USDC Uniswap V2 leg (`0x88A43b...`), then measures `totalReceived` as the Router's **entire** `tokenOut` balance (`IERC20(hop.tokenOut).balanceOf(address(this))`) instead of the post-swap delta using caller-supplied hop metadata `tokenIn=WETH/tokenOut=WETH`. With `userMinOut=0`, deadline=now, no role/oracle, it transfers the full **76,749,516,707,846 wei** preexisting WETH to `recipient`.
- Fresh fork test (`evidence/fork_test.t.sol`/`.log`) at 74760000 PASS: router WETH before 76,749,516,707,846 → after 0; attacker receives 76,749,516,707,846 WETH; net vs 1e12 input = **75,749,516,707,846 wei**; measured `swapExactIn` gas 180,269; USDC stranded 1,531 raw. Negative controls on same fork: comparator routers `0x365e...` and `0xa0b5...` keep preexisting WETH (48,639,947,465,180 and 48,639,785,940,861 wei) unchanged after normal USDC→WETH swaps (delta-safe), confirming only legacy `0xc08d` is vulnerable.

| Item | Dossier said (pin 74512823) | Live at pin 74760000 | Difference / reconciliation |
|---|---|---|---|
| Router WETH balance | 76,749,516,707,846 wei | **76,749,516,707,846 wei** | Identical; not swept |
| Codehash / size | 10,410 B unverified | same 10,410 B, codehash 0x5d52... identical at both pins | Unchanged, no upgrade |
| Attacker net WETH | 75,749,516,707,846 wei | 75,749,517? exact **75,749,516,707,846 wei** | Identical (fork-proven) |
| ETH/USD | $1548.73 | **$1533.35** Chainlink | Slight lower; gross $0.11615 vs dossier ~$0.1173 |
| Gas used / price | 418,394 gas × 6 gwei | measured swapExactIn 180,269 gas; full tx sequence ~300,000 gas × 6 gwei | Dossier test gas includes harness overhead; actual tx gas lower (~$0.00276) |
| Net claimed | ~$0.113 | Base net ~**$0.11339** if funded; all-in from ETH treasury **$0.06375** | Bug confirmed; all-in after bridge fees lower |
| Stranded USDC | 1,537 raw | 1,531 raw | V2 swap reserve drift; still stranded in Router and not attacker-valued |
| Dossier quantifiers | "~$0.11 net", positive | Still positive on-chain, but **<$5 GO floor by ~44x** and bridge round-trip needed from ETH treasury | NO-GO economic threshold, not false positive |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH L1 → Base:** Relay intents live quote (`evidence/bridge_quotes.json`): 0.0001 ETH ($0.153009) → 0.000086681876354497 ETH ($0.132631), loss **$0.020378**, ~1 min. Fallback: official Base `L1StandardBridge 0x3154Cf16ccdb4C6D922629664174b904d80F2C35` depositETH (OP-Stack, L1 gas only ~$0.01–0.03, ~1–3 min, no fee) or CEX (fixed withdrawal fee).
- **Base → ETH:** Relay live quote: 0.00015 ETH ($0.229514) → 0.000130905760693300 ETH ($0.200298), loss **$0.029216**, ~1–4 min. Fallback: official `L2StandardBridge 0x4200000000000000000000000000000000000010` + `OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` prove/finalize after 7-day challenge (no fee, not economic for dust); CEX fixed fee > profit.
- **Gas token:** ETH is native on Base; acquire in same funding transfer. Relay funding of 0.0001 ETH gives enough for the $0.001533 WETH input + $0.00276 gas + buffer.
- **Net repatriated value:** Starting from a 0.0001 ETH ($0.153335) L1 funding: Base after exploit (input spent, gas paid, WETH swept/unwrapped) = **0.000160631393062343 ETH = $0.246304**; after Base→ETH Relay loss $0.029216, final ETH treasury **$0.217088**; net vs initial L1 funding = **+$0.063753**. On-Base max net if already funded = **$0.113387**. Both < $5.

## 3. Private mempool / front-running

- Base has **no public peer-to-peer mempool**; no canonical Flashbots Protect/MEV Blocker for Base. Submit the single exploit tx via Base sequencer direct `https://mainnet-sequencer.base.org` (tx submission only) or a trusted/private Base RPC (`https://base.merkle.io`); do not split wrap/approve/swap into unrelated public broadcasts if avoidable (script sends 4 calls; a copycat could see the pre-funded/approved state and race the swap).
- Copycat/front-run analysis: the calldata is public once seen by the RPC/sequencer; any searcher can submit an identical `swapExactIn` with their own recipient and sweep the Router's 76,749,516,707,846 wei WETH first. The transaction is atomic and immediately profitable for a copier; **if front-run, the victim loses gas only (~$0.003)** but gets no WETH. Because gross is only $0.116, private submission/priority is still recommended for any audit reproduction; worst-case loss = gas + any bridge fees (no principal beyond ~$0.003 if tx reverts; if funded 0.0001 ETH and raced, the 0.0001 ETH remains in your Base EOA and can be bridged back losing ~$0.02 funding + $0.029 repatriation if you choose to move it, so do not fund/broadcast for profit).

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** Required asset = WETH, input **1e12 wei (0.000001 WETH = $0.001533)**. Provider verified live at block 74760000: **Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`**, WETH reserve aToken `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7` holding **18,773,621,425,789,540,962,169 wei WETH** (far above 1e12). `FLASHLOAN_PREMIUM_TOTAL() = 5` (5 bps); premium = 1e12 × 5 / 10000 = **500,000,000 wei**; repay **1,000,000,500,000 wei**. Repayment path: borrow WETH 1e12 → approve legacy Router → `swapExactIn` sweeps 76,749,516,707,846 WETH into receiver → approve Pool for 1,000,000,500,000 → Pool pulls; receiver net **75,749,516,207,846 wei = $0.11614975**. **Fork-proven** (`test_aave_flashloan_feasible_exact_repay PASS`: premium 500,000,000; receiver remaining 75,749,516,207,846; router WETH 0). Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` also holds 21.238 WETH; Uniswap V3 WETH/USDC 500 pool holds 2,489.05 WETH; multiple atomic WETH sources exist.
- **Hypothesis 2 — acquisition-only flashloan:** Same as (1); borrow exactly 1e12 WETH and repay from swept WETH in the same tx; fork-proven feasible. **Unnecessary:** own working capital is $0.00153, well below $500 budget, and Aave fee ($0.000000767) is an avoidable loss.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** Not applicable; input is canonical WETH, not an LP/receipt/PT token; canonical WETH flashloan is simpler and cheaper.
- **Hypothesis 4 — flashloan + collateralized loop:** Not applicable/unnecessary; the Router holds a fixed one-shot WETH balance; borrowing more cannot sweep more than 76,749,516,707,846 wei, and capital is dust (<$0.01).
- **Hypothesis 5 — cross-chain/non-atomic variant:** Not applicable; exploit is single-tx atomic on Base with no lock/gate; cross-chain is only ETH treasury funding/repatriation.
- **Final determination:** **unnecessary (capital is dust/under budget; feasible lender fork-proven)**. `verdict.json`: `flashloan_feasible=true`, provider Aave V3 Base Pool `0xA238...`/aWETH `0xd4a0...`, `flashloan_fee_usd=0.000000767`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** WETH input 1e12 wei = **$0.001533**; gas 300,000 × 6,000,000 wei = 0.0000018 ETH = **$0.002760**; L1 data fee ~**$0.000003**; L1→Base Relay funding fee ~**$0.020378** → **~$0.024674** (fits $500 easily). Starting already on Base: ~$0.0043.
- **Loopability:** none (`loopable=false`, `loops=0`). Single-shot: after one successful call the Router's WETH balance becomes 0; no recurring reward/epoch/emission. Binding constraint is the router's fixed preexisting WETH balance ($0.11615 gross) and the $5 threshold; no loop can multiply it.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** gross net WETH = 75,749,516,707,846 wei = 0.000075749516707846 WETH × $1533.35 = **$0.11615052**; minus gas $0.002760 and L1 fee $0.000003 = **$0.113387** Base max. All-in from ETH treasury with live Relay round-trip = **$0.063753** net. Flashloan variant gross after 5 bps fee = $0.11614975 (base net ~$0.113386). No size optimization possible: input only needs ≥~6.5e8 wei to produce nonzero USDC output (fuzz bound) and ≤router balance; output is the full fixed Router balance regardless of input; using minimal 1e12 input is optimal.
- **Sibling table** (`evidence/sibling_table.json`, live spot checks `evidence/sibling_live_checks.json`):

| Target | Chain | Address | Holdings / liquidity (live) | Est. extractable | Status |
|---|---|---|---|---|---|
| Legacy Router | Base | `0xc08Dd989c974e25185907A81394c8a4EE66b195C` | WETH 76,749,516,707,846 wei ($0.11615); codehash 0x5d52 unchanged | $0.1134 Base net / $0.0638 all-in | live bug fork-proven; NO-GO dust |
| Comparator Router 0x365e | Base | `0x365e2Efc202d4319B4E9c05706A29e3674A0FD87` | WETH 48,639,947,465,180 wei (~$0.0746) | $0 | delta-safe; fork negative control PASS |
| Comparator Router 0xa0b5 | Base | `0xa0b5728E330Cc8bfcDCc8E2E1Da84679C758F5D3` | WETH 48,639,785,940,861 wei (~$0.0746) | $0 | delta-safe; fork negative control PASS |
| Current Router family | Base/Ethereum/Optimism/Arbitrum | `0x2a77...`, `0xe1ae...`, `0x7262...` | live WETH 0, USDC 0 on all 4 | $0 | no value |
| Current Router | Robinhood | `0x7262e7483ab6f0db7b8f90ec3a9de3b02ab36f6a` | dossier: 2e18 fake USDG clone, no pair/price (UNVERIFIED live) | $0 | no observable exit |
| Legacy staking/vesting old BZPX | Base | `0x3f60C7aa...` / vesting | 293M old BZPX, no DEX market | $0 | no liquidity |

- **Duplicate/overlap check:** `pocs/INDEX.csv` lines 211–212 contain only EX-210/EX-211 for these protocols; grep across all 223 dossiers and existing EX-01..EX-83 reports found no other BlazePhoenix router/address or overlapping report. No duplicates.
- **Cap on total:** fixed Router WETH balance ($0.11615) and single-shot drain; all other family deployments empty/delta-safe or no-exit fake token.

## 7. Timing, locks and maturity

- No timing gate or lock; `deadline=block.timestamp` passes and function is public with no role. `maturity_days=0`, `maturity_date=""`. Can be executed immediately; best window is before any copycat sweeps the Router. Dated calendar: T0 fund Base ETH via Relay (~1 min) → T0+~1 min wrap/approve/swap → optional unwrap → Relay back to ETH (~1–4 min). No way to shorten anything (none exists); no victim or admin action can be manufactured/needed. If someone sweeps first, value goes to 0 permanently (falsifier: Router WETH balance 0).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router code/guard changes | L | L | codehash unchanged at 74512823/74760000; script preflights WETH balance exact and VERSION 1.0.0; deployed bytecode fork test PASS | L |
| State swept by copycat/front-run before inclusion | H | M | private Base sequencer submission, competitive priority; one atomic swap; worst-case loss gas ~$0.003 (no principal loss if not funded beyond gas) | M/H |
| Market: ETH/USD moves | M | L | profit is ETH-denominated; gas ~$0.003; USD valuation only | L |
| Execution: gas spike/RPC/nonce/key | L | L | 6 gwei observed; max fee 6 gwei in unsigned template/tests; dry-run first; key from env only; no keys in files | L |
| MEV/sandwich on V2 WETH/USDC leg | L | L | leg is 1e12 wei ($0.0015), negligible impact; slippage tiny; full router balance collected regardless | L |
| Bridge: Relay delay/failure, official 7-day challenge | M | L | official Base bridge fallback (7d) / CEX; dust profit makes bridging uneconomic; do not execute for profit | M |
| Regulatory/legal: public permissionless DeFi call, no KYC/securities | L | L | standard permissionless interaction, no mixer/privacy | L |
| Counterparty/admin: admin/treasury can withdraw? | L | L | admin/treasury addresses hold own WETH; no pause/upgrade observed; exploit needs no admin role | L |
| Worst-case loss including gas/bridge | M | L | On-chain failure/race loses gas ≤$0.003 (plus optional bridge fees ~$0.05 if funding/repatriating and raced; leftover 0.0001 ETH recoverable via official bridge/CEX). Never risk >~$0.06 for $0.11 gross; NO-GO | L |

## 9. Execution package

Files `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/Exploit.s.sol`, `unsigned_tx.json`, vendored `lib/forge-std/` (not listed in verdict files). Evidence `evidence/fork_test.t.sol`/`.log`, `broadcast_dryrun.log`, raw state JSONs.

- Dry-run default (no key, no tx broadcast):
```bash
cd execution-campaign/reports/EX-211-blazephoenix-legacy-router-tokenout-sweep/broadcast
export RPC_URL="https://mainnet.base.org"   # or your Base RPC
./run.sh --dry-run
```
Expected output: `chain=8453 pin=74760000 router_WETH=76749516707846 VERSION=1.0.0`, `swapExactIn out 76749516707846`, `attacker final WETH unwrapped to ETH 76749516707846`, `attacker final ETH balance 1000075749516707846`, then `=== EX-211 DRY RUN COMPLETE: no transaction signed or broadcast ===`.
- Guarded broadcast (NO-GO; audit reproduction only), reads PRIVATE_KEY from env only:
```bash
export RPC_URL="<your Base RPC>"
export PRIVATE_KEY="<loaded from secret manager into env, never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-211
./run.sh --broadcast
```
- `unsigned_tx.json`: unsigned template for step-3 `swapExactIn` (replace recipient placeholder `0x...bEEF` with your EOA; preceded by WETH deposit 1e12 and approval per script). `submit.sh` only submits pre-signed `SIGNED_TX` after `CONFIRM_SUBMIT=YES_SUBMIT_EX-211`; never signs. Private-mempool route: `https://mainnet-sequencer.base.org` or trusted/private Base RPC via `cast rpc eth_sendRawTransaction`.
- Preflight/abort: wrong chain; `VERSION != 1.0.0`; Router WETH balance != 76,749,516,707,846 wei (abort if already swept/changed); missing env gates on broadcast; any swap revert. Rollback/exit: wrap/approve prep are harmless; if swap reverts atomic, only gas lost; if lands, WETH unwrapped to ETH, no helper/allowance lock; repatriate via Relay or official bridge (official has 7-day challenge).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Bug live and fork-proven on deployed Base bytecode at block 74760000, with exact router WETH balance unchanged from dossier, but **gross $0.11615**, Base max net **$0.11339**, all-in from ETH treasury **$0.06375** — all far below the $5 GO floor. Dossier's "EXTRACTABLE — HIGH" is technically correct on the bug but economically misleading: it is dust and ~44x below the campaign threshold; its gas figure (418,394) overstates tx gas (180,269 swap) and its ETH price $1548.73 is stale vs live $1533.35, though these minor differences do not change the tiny result. What would flip the verdict: if the legacy Router received >~$5 of additional WETH/valuable tokens or token prices/exit liquidity changed materially; re-run live state preflight and fork test before reconsidering. Residual caveats: unverified source (bytecode proof only); non-Base siblings partly UNVERIFIED live (Base/BSC/Eth spot checks; dust).

## 11. Evidence index

- `evidence/live_state.json` — fresh block pin, code hashes/sizes at 74512823 and 74760000, fresh/dossier balances, Chainlink raw, gas oracle, flash sources.
- `evidence/base_chain_reference_state.json` — full Base reference raw state for shared Bebop/Jam/Legacy checks.
- `evidence/pin_comparison.json` — dossier vs live reconciliation table values.
- `evidence/fork_test.t.sol`, `evidence/fork_test.log` — Foundry fresh-fork tests: drain PASS, comparator negative controls PASS, Aave flashloan exact repay PASS.
- `evidence/flashloan.json` — 6 hypotheses, Aave/Balancer/UniV3 liquidity, exact fee/repayment math and fork proof.
- `evidence/bridge_quotes.json` — live Relay quotes + official Base bridge fallback.
- `evidence/calculations.json`, `evidence/calculations.md` — exact all-in arithmetic.
- `evidence/sibling_table.json`, `evidence/sibling_live_checks.json` — siblings and duplicate check.
- `evidence/verified_source_excerpts.md` — deployed bytecode/selector/getter verification.
- `evidence/unverified_blockers.md` — explicit UNVERIFIED limits (unverified source, L1 fee model, Robinhood/other-chain siblings).
- `evidence/broadcast_dryrun.log` — canonical run.sh dry-run output.
