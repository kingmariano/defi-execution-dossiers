# EX-215 — Dirol `CoreAggregator.swap` caller-supplied `quotedAmountOut` fee bypass · Monad

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:09Z / fresh pin 133686203
**Dossier:** `extractables/executable_now/EX-215-dirol-quoted-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The 32% surplus-fee bypass is **real and live** at fresh Monad block **133686203**:
  proxy `0x646462…` still points to impl `0x41C5…` (30,052 B, keccak `0xab4c4e43…`), owner/feeReceiver
  unchanged, `feeBps=0`, `surplusShareBps=3200`. Live API route executed on fork with
  `quotedAmountOut=0`: **8,807 raw USDC out, 0 fee**; with `quotedAmountOut=8600`: **fee 66 raw,
  recipient 8,741** (formula `floor((8807−8600)×3200/10000)=66`), all PASS.
- **But this is avoided protocol fee on the caller's own swap, not attacker cash profit.**
  Actual 1 WMON trade: input 1 MON = **$0.0088249**, output 8,807 raw USDC = **$0.0088051**,
  gas 648,609 × 102 gwei = 0.066158 MON = **$0.0005838** → **net −$0.0006036**. At 5,000 WMON
  ($44.12 notional) actual net is **−$0.043963**; every tested size is negative.
- Even under the dossier's counterfactual "fee saved" model, 1 WMON saves at most **$0.002816**
  (net +$0.002233 after gas, **<$5**). Funding 0.001 ETH to MON via Relay costs **$0.04146**;
  Across USDC return requires ≥1 USDC and costs **$0.024252**; realizable value to ETH = **$0**.
- **Expected net now = $0; max realizable = $0; min capital ≈ $1.54** from ETH via Relay (0.001 ETH)
  or ~$0.0094 pre-funded on Monad. Not loopable, no victim/protocol custody. **NO-GO**.

## 1. Dossier re-derivation against live state

**Fresh pins & code (`evidence/live_state_monad.json`):**
- Dossier pin **133500000** (`0x1993f0f5…`, 2026-12-24? timestamp 1798089060) vs fresh pin
  **133686203** (`0x0a1fc078702103fb3a57f18d3d4c125f97765a05ffb2f2ac116431aaaecf3fb9`,
  timestamp 1798145247). Both baseFee **100 gwei**, gasPrice **102 gwei**.
- Proxy `0x646462f4d0168A94fE1884c8ae82148a3618A18d`: 141 B, keccak `0xa71ff4d8…`; EIP-1967 slot
  `0x360894a1…` = `0x41c5f86c0318b857dec0c8d6b973a858f718a17d` (identical at both pins).
- Implementation: 30,052 B, keccak **`0xab4c4e43f46ceba8076a28bd4e8792d4f0092da1964eaad83e744842d8781e6f`** (identical).
- Finalizer `0x3c494B12A6554157Be505E93d899e35e61e8e3cc`: 2,884 B, keccak `0x01bc1143…`,
  implementation code contains `c4718049` delegatecall selector.
- Config live (identical at both pins): owner `0x9603e521…`, feeReceiver Safe
  `0x14F6c3B887d12147B80a0172099Db0E62D368653`, `feeBps()=0`, `surplusShareBps()=3200 (0xc80)`,
  permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3`, poolManager `0x188d586d…`; `paused()`
  selector reverts (no pause function exposed).
- Core balances live: **1 wei MON**, **0 WMON**, **0 USDC** — no persistent custody/victim funds
  (`CoreAggregator` pulls tokenIn from `msg.sender` on each swap).

**Bug re-derived on fork at fresh pin (`evidence/fork_live_route_tests.log`,
`evidence/fork_dossier_route_fresh_pin.log`, `DirolLiveFork.t.sol.txt`):**
- Live API route at pin (`evidence/api_swap_live.json`, decoded `api_swap_live_decoded.json`):
  1 WMON → USDC, `minAmountOut=8541`, routes (router `0x000799…`, type 7, path with 2 legs; router
  `0x3B380e…`, type 12), recipient, deadline, **`quotedAmountOut=0`**.
- Fork `test_live_api_route_fee_bypass` at block 133686203:
  - `quoted=0`: output **8,807** raw USDC, fee to feeReceiver **0**, gas **648,609**.
  - `quoted=8600`: recipient **8,741**, fee to feeReceiver **66**, gas **676,703**;
    `floor((8807−8600)×3200/10000)=66`; `out0 == out1 + fee1` PASS.
  - (Setting `quoted=100` with the live `minAmountOut=8541` reverts because recipient net
    6,021–6,047 < 8,541; a caller lowering `minAmountOut=0` can do it — dossier's 0.1 test uses
    `minAmountOut=0`.)
- Dossier route re-run at fresh pin (`test_feeBypassProof`): 0.1 WMON, `quoted=0` → out **874**,
  fee **0**; `quoted=100` → out **627**, fee **247** (formula `floor((874−100)×0.32)=247`).
  Dossier had 840/604/236 at block 133500000; state/price moved +4.0%.
- Negative controls at fresh pin: `setFee`, `withdrawStuckTokens`, direct `uniswapV3SwapCallback`
  from non-owner revert; core token balances 0 / native 1 wei; Morpho flashLoan fork test PASS;
  dossier local fuzz artifacts (`DirolFuzzLocal.t.sol`, 1,000 runs each callbacks/admin revert)
  read; our fresh fork tests confirm same.
- Live API quote 1 WMON → **8,806** raw USDC; fork at exact pin **8,807**; live API 10 WMON →
  88,188 raw ($0.088188), 100 WMON → 881,885 raw, 1,000 WMON → 8,819,129 raw ($8.819),
  5,000 WMON → 44,090,906 raw ($44.091); reverse 1 USDC → 113.532 WMON (`api_swap_size_grid.json`).

### Difference table (dossier vs live)

| Item | Dossier claim (pin 133500000) | Live (pin 133686203) | Difference / assessment |
|---|---|---|---|
| Code/impl/config | impl 30052 B `ab4c4e43…`; owner/feeReceiver; feeBps 0; surplus 3200 | identical hashes/addresses/config | unchanged |
| 0.1 WMON quote output | 840 raw USDC; quoted100 fee 236 / out 604 | **874** raw; quoted100 fee 247 / out 627 | +4.0% output (price/state); formula holds |
| 1 WMON quote / estimated gas | live quote 8,583 raw; gas **488,418** | API **8,806** raw, est gas **1,078,394**; fork out **8,807**, measured swap gas **648,609** | output +2.6%; gas estimate differs; fork gas used for economics |
| Claimed 1 WMON net | `+$0.002295` = fee saved ($0.002714) − gas ($0.000419) | Actual P&L **−$0.000604**; counterfactual fee saved at quoted=1 is **$0.002816** − gas $0.000584 = **+$0.002233** | **Conceptual error:** fee saved is not cash received; actual swap is a market conversion that loses gas/spread; also gas differs |
| Fee formula | `(total−quoted)*3200/10000` | confirmed exact on live route (66) and dossier route (247) | formula true |
| Core custody | dust ~30 SAKURA (~$0.005) + 1 wei | 0 WMON/USDC, **1 wei MON**; no token custody | no victim/protocol funds at risk |
| Funding/exit | Dossier only counts gas on Monad, no bridge | Relay 0.001 ETH→MON fee loss $0.04146; Across USDC return fee $0.024252 (min 1 USDC) | **Dossier omitted all bridge/exit costs (~$0.066 roundtrip)** |
| API calldata `quotedAmountOut` | 0 in sample calldata | 0 in fresh live calldata (word 8 = 0) | The protocol's own API already sets 0 → annotated surplus fee is effectively uncollected, not attacker profit |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Monad (gas token MON) primary: Relay native ETH→MON.** Live quote
  (`evidence/relay_eth_to_monad_quote.json`): **0.001 ETH** ($1.542815) → **169.094431902902918008
  MON** ($1.501352), total fee loss **$0.041463** (gas fee $0.007524 + relayer $0.0339), estimated
  **1 s**, deposit tx to Relay contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` (chain 1,
  gas 32,416); Monad Native Bridge (Wormhole NTT 2/2 + Axelar) exists per Monad docs (fallback
  **UNVERIFIED** without live quote). Monad has a default 10 MON reserve-balance rule for
  accounts with pending tx; bridging 0.001 ETH yields 169 MON, well above.
- **Alternative:** Across native USDC Ethereum→Monad: min accepted **1 USDC**, fee
  **388 raw = $0.000388**, ~2 s (`evidence/across_bridge_quotes.json`, quoteBlock 26702720).
  Delivers USDC but **not MON gas** — would still need MON for gas (Relay/CEX/native bridge).
  Across ETH/WETH not supported on Monad (`inputTokens` = USDC/USDT only). CEX MON withdrawal
  fallback **UNVERIFIED** (no live exchange fee/network check).
- **Monad → ETH (repatriation):** Profit asset after swap is USDC. Across Monad→Ethereum USDC
  min **1 USDC**, fee **24,252 raw = $0.024247**, ~8 s; 0.1 USDC route rejected
  (`isAmountTooLow`); our 1 WMON output is only **0.0088 USDC**, far below minimum and below fee.
  Relay MON→ETH quote was rate-limited (HTTP 429), so Relay MON exit **UNVERIFIED**; Relay chain
  config lists native MON `withdrawalFee=50` (units/interpretation unverified) and USDC Monad
  `withdrawalFee=0.9` (`evidence/relay_chains_fees.json`). Fallback hold MON/USDC on Monad or
  native bridge (UNVERIFIED). **Net repatriated value to ETH = $0.**
- **All-in fixed costs** (~$0.066 roundtrip) are ~30× the dossier's counterfactual 1-WMON fee
  saving ($0.0022) and ~11× the actual 1-WMON gross spread ($0.00002). At 5,000 WMON notional
  $44, bridge roundtrip $0.024 + 0.041 and gas still exceed any actual P&L; actual net is negative.

## 3. Private mempool / front-running

- **Monad is an EVM L1; no Flashbots Protect / MEV Blocker / canonical private mempool exists.**
  Use own/private RPC (`PRIVATE_RPC_URL` env), direct submission, single atomic tx. Front-running
  analysis: `swap` pulls WMON from `msg.sender` and uses exact approval; a copycat copying your
  calldata fails unless they hold/approve their own WMON. The only MEV is AMM-route sandwiching
  / ordering of your price; mitigation tight `MIN_AMOUNT_OUT` for real swaps, split/atomic,
  private RPC. Worst-case loss is gas plus route slippage on your own swap, not theft of your
  principal; no victim funds are touched.
- Submission command: `PRIVATE_RPC_URL="<private RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 ./submit.sh --broadcast`.

## 4. Flashloan feasibility

**Hypothesis 1 — atomic flashloan of required asset (WMON): FEASIBLE, 0 fee, fork-tested, but unnecessary.**
- On-chain lender **Morpho Blue** Monad `0xD5D960E8C380B724a48AC59E2DfF1b2CB4a1eAee` is live
  (15,582 B, keccak `0xb7a6b485…`) and holds **4,439,801.549 WMON** and **7,445,100.916758 USDC**
  at pin 133686203 (`evidence/flashloan_providers_probe.json`).
- Interface `flashLoan(address token,uint256 assets,bytes data)` (callback
  `onMorphoFlashLoan(uint256,bytes)`); fork test at pin (`test_morpho_flashloan_wmon_zero_fee`)
  borrowed 1 WMON, approved exact repayment, and balance returned unchanged 2e18 → 2e18:
  **0 fee**, exact repayment.
- **Why it does not help:** required input at tested size is 1 WMON = **$0.008825** (dust << $500),
  and borrowing WMON does not create profit — to repay X WMON you must sell it for USDC
  (output ≈ X×0.008805) and buy X WMON back (reverse route 113.532 WMON per USDC ⇒ cost ≈
  X×0.008808), losing spread + gas on a roundtrip; at 1 WMON actual net is already −$0.000604.
  Even a flashloan of USDC (7.45M available) to buy WMON and swap back is the same negative
  roundtrip. Flashloan fee 0 is real but irrelevant.
- **Aave V3 Monad** Pool `0x69a5F9AD4f96ebf0a0C792dD42a01cC5C0102fef` (1,863 B, keccak `0x7395…`):
  `FLASHLOAN_PREMIUM_TOTAL()=5` (0.05%); `getReserveTokensAddresses(WMON)` reverted and Pool
  holds **0 WMON** — WMON is not a verifiable Aave reserve on Monad; cannot flashloan WMON there.
  (Other lenders Euler V2/Curvance exist on Monad per DefiLlama but WMON liquidity was not
  individually verified — **UNVERIFIED**; Morpho alone proves feasibility.)
- **Hypothesis 2 — acquisition-only flashloan:** borrow USDC/WMON to acquire the input, swap,
  repay same tx. Repayment requires returning principal in borrowed asset; swap output is USDC
  at market minus route fee and gas, reverse quote implies ~0.008808 USDC per 1 WMON vs sale
  output 0.008805 → negative before gas; **not profitable**.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable; target has no LP/receipt/PT
  custody; `CoreAggregator` holds 0 WMON/USDC and 1 wei MON.
- **Hypothesis 4 — flashloan + collateralized loop:** would require supplying/borrowing against
  volatile MON/WMON with no directional/price edge in the fee bypass; interest/liquidation risk
  and no extraction of third-party value; not applicable/negative.
- **Hypothesis 5 — cross-chain/non-atomic:** unnecessary; exploit is a single atomic swap on
  Monad; cross-chain funding/exit fees ($0.0415 in, $0.0243 out) exceed any actual gain; no
  lock/epoch/multi-block condition.

**Final determination:** atomic flashloan is **feasible** (Morpho Blue, WMON/USDC, 0 fee, amounts
up to 4.44M WMON / 7.45M USDC, fork-proved) but **unnecessary/unhelpful** — input capital is
dust ($0.0094 local, $1.54 all-in), every roundtrip loses gas/spread, and there is no positive
net to lever. `flashloan_feasible=true` records feasibility, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Pre-funded on Monad:** 1 WMON input ($0.0088249) + gas 648,609×102 gwei = 0.066158 MON
  ($0.0005838) = **$0.00941**. Fits $500.
- **All-in from ETH treasury:** Relay 0.001 ETH → 169.094 MON costs **$1.542815** (fee loss
  $0.041463); min entry tested/observed **$1.5428**, call it **$1.54**; shortfall vs $500 = $0.
- **Loopability: none.** Every swap converts MON/WMON to USDC at market; there is no claim,
  epoch or replenishing pool. Repeating loses gas + route fee each loop; borrowed/flash capital
  cannot repay with profit. Binding constraint: no positive edge (spread ≈ 0.0006 negative after
  gas); stop after 0 profitable loops. Cumulative max $0.

## 6. Maximum profit and siblings

**Actual economics at live pin (`evidence/calculations.json`, `prices.json`):**
- 1 WMON input = 1 MON = $0.008824856; fork output 8,807 raw USDC = $0.008805104; gross
  **−$0.00001975**; gas 648,609×102 gwei = 0.066158118 MON = **$0.00058384**;
  **actual net −$0.00060359**. Using API estimated gas 1,078,394 ⇒ gas $0.0009707, worse.
- Size grid (API outputs; gas = API estimatedGas × 102 gwei × $0.0088249):

| WMON size | API USDC raw | Output USD | Gas USD | Actual net USD | Max fee avoided (quoted=1) USD | Fee-model net USD |
|---:|---:|---:|---:|---:|---:|---:|
| 0.1 | 885 | $0.0008848 | $0.0004391 | −$0.0004369 | $0.0002829 | −$0.0001562 |
| 1 | 8,827 | $0.0088251 | $0.0006644 | −$0.0006641 | $0.0028234 | +$0.0021590 |
| 10 | 88,188 | $0.088169 | $0.0003840 | −$0.0004636 | $0.028213 | +$0.027829 |
| 100 | 881,885 | $0.881695 | $0.0003839 | −$0.0011746 | $0.282141 | +$0.281757 |
| 1,000 | 8,819,129 | $8.817230 | $0.0030408 | −$0.010666 | $2.821512 | +$2.818472 |
| 5,000 | 44,090,906 | $44.081413 | $0.001093 | −$0.043963 | $14.106051 | +$14.104958 |

- The last column is **not cash profit**: it is the fee the protocol *would* have charged if the
  caller had voluntarily used a nonzero quote; actual net is negative at every size because input
  is acquired at market and output is sold at market minus spread/gas. At 5,000 WMON actual net is
  **−$0.043963**; reaching $5 "fee saved" requires ~1,780 WMON (~$15.7) notional, still actual net
  negative and input >$15. Exit to ETH would add Relay/Across costs; realizable = **$0**.
- **Sibling search:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status/evidence |
|---|---|---|---:|---:|---|
| Dirol `CoreAggregator` | Monad 143 | `0x6464…8A18d` proxy → impl `0x41C5…A17d` | core balance 1 wei MON, 0 WMON/USDC; 2,884 B finalizer | $0 actual; fee bypass only | Live; primary; `live_state_monad.json` |
| Dirol `OneClickModule` | Monad | `0x452Ab…` proxy | owner/keeper gated | $0 | Dossier/address index; no public fee-bypass path |
| Dirol `LimitOrderModuleV2` | Monad | `0x1932…` proxy | fixed `FEE_BPS=10`, keeper-gated | $0 | No caller-quoted surplus finalizer; not same bug |
| Dirol other chains | — | — | Monad-only deployment per DefiLlama/address index | $0 | No cross-chain siblings |
| Other fee-bypass EX | Base/Monad/HyperEVM | EX-222 Helm, EX-223 Holdstation, EX-209 ApStation | different protocols/addresses | $0 | No duplicate/overlap (`pocs/INDEX.csv` 223 rows only EX-215 Dirol; reports EX-222/EX-223 cite Dirol only as class comparison) |

Cap: no protocol/victim custody; actual swap P&L negative; bridge/exit minimums exceed value.

## 7. Timing, locks and maturity

- Gate: **none**; permissionless `swap` open now; no oracle/epoch/keeper/victim/liquidation gate.
- Locks: none; swap atomic; deadline in route 600 s; token output USDC immediately liquid (though
  economic exit below Across 1 USDC minimum).
- Dated calendar: T0 preflight (chain id 143, impl slot/config, MON balance) → T0+1 block private
  single tx: wrap MON→WMON, approve exact, `swap` with `quotedAmountOut=0` → immediate USDC receipt
  → exit/repatriate uneconomic ($0.0088 < 1 USDC Across min); hold on Monad. Maturity = 0 days.
  Best window: no timing edge; API route/price refreshed at execution; gas base fee 100 gwei.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgraded / owner changes config / finalizer changed | L | H | Preflight verifies EIP-1967 impl, owner, feeReceiver, feeBps, surplusShareBps; abort on mismatch; route fork-tested | Upgradeable proxy/owner could change later; low at pin |
| Smart contract: route/market paused, token blacklisted, swap reverts | L | M | Fork/dry-run simulation; per-call deadline 600s; abort on revert; exact approval | Route API can change; revert loses gas only |
| Market: route output/price moves, slippage, price impact, WMON peg/wrap | M | M | Use live route quote and tight minOut for real trades; don't broadcast for profit; actual net negative even at priceImpact 0 | Price/spread risk; no edge to extract |
| Execution: wrong chain/RPC, nonce, insufficient MON, 10 MON reserve rule | L | M | chain id 143/impl check; sender balance preflight ≥ amountIn; keep MON cushion; private RPC; dry-run first | Monad 10 MON reserve can revert low-balance tx; bridge 169 MON avoids |
| MEV/front-run/sandwich: no private mempool on Monad; AMM route sandwich/ordering | M | L | Private/own RPC; single atomic tx; exact approval so copycat can't pull your WMON; tight minOut | Sandwich on route price possible; value/notional tiny in reproduction |
| Bridge/funding: Relay/Across fee, min amount, solver/bridge failure, rate limits | H | M | Live quotes captured; min 0.001 ETH Relay inbound, 1 USDC Across outbound; fallback native bridge/CEX UNVERIFIED | Fixed costs $0.0415 in + $0.0243 out exceed gain; funds can stick as USDC/MON |
| Regulatory/legal: jurisdiction, sanctions, CEX terms if using CEX for MON | L | L | Self-custody/Relay/private RPC only; lawful jurisdiction; no CEX needed in primary route | Minimal; no victim/token offering |
| Counterparty/admin: owner EOA + Gnosis Safe 3/4 feeReceiver; immutable? no, upgradeable proxy | M | M | Preflight owner/feeReceiver/impl; no reliance on feeReceiver payout; core holds no funds | Admin can upgrade/fee-set; our path reads only swap logic; residual low for reproduction |
| Token behavior: WMON deposit/withdraw, USDC standard; non-standard tokens not involved | L | L | Only WMON/USDC; exact 1:1 wrap; approve exact; decimal checks 18/6 | Minimal |
| Worst-case loss: gas + funding fee if broadcast/abandoned; swap slippage | M | H | Never broadcast for profit; dry-run first; if funded 0.001 ETH Relay, 169 MON remains recoverable (minus $0.0415 fee); actual swap loses $0.0006 | Up to ~$0.042 fee + gas ~$0.0006 on attempted path; $1.54 principal mostly recoverable as MON |

## 9. Execution package

- `broadcast/README.md` — commands, env names, addresses, expected output, explorer link, abort
  conditions, private-mempool route, rollback/exit plan.
- `broadcast/run.sh` — preflight chain id 143, code, EIP-1967 impl, owner/feeReceiver/feeBps/
  surplusShareBps, sender MON balance; default dry-run (`forge script … -vv`); broadcast only with
  `--broadcast` and `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215`; key from `PRIVATE_KEY` env only.
- `broadcast/submit.sh` — guarded broadcast wrapper.
- `broadcast/script/FeeBypass.s.sol` — `vm.startBroadcast(pk)`, live route from block 133686203,
  wraps `AMOUNT_IN` MON to WMON, exact approve, `swap` with `quotedAmountOut` env (default 0).
- `broadcast/foundry.toml`, `broadcast/lib/forge-std/` (vendored, unlisted), `broadcast/unsigned_txs.json`.
- Dry-run evidence: `evidence/broadcast_dryrun.log` (anvil local fork at 133686203, sender funded
  locally; logs `recipient USDC out (raw) 8807`, simulation complete, no broadcast).
- **Exact commands:** `cd …/EX-215-dirol-quoted-fee-bypass/broadcast; export RPC_URL="https://rpc.monad.xyz"; export PRIVATE_KEY="<env-only>"; ./run.sh` (dry-run);
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 ./run.sh --broadcast` (guarded).
- Preflight expected: chain 143, block, sender, owner `0x9603…`, feeReceiver `0x14f6…`, feeBps 0,
  surplusShareBps 3200; dry-run logs `amountIn (WMON) 1000000000000000000`, `quotedAmountOut 0`,
  `recipient USDC out (raw) 8807`, estimated total gas ~1,025,708 (dry-run anvil; fork swap gas
  648,609).
- Private-mempool submission: `PRIVATE_RPC_URL="<private RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 ./submit.sh --broadcast`.
- Rollback/exit: atomic swap; revert leaves state unchanged (gas only); if landed, USDC is in EOA
  (no lock); exit via Across min 1 USDC fee $0.02425 makes 0.0088 USDC repatriation uneconomic —
  hold on Monad; exact approval leaves no residual allowance.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** Decisive verified facts:
1. Live code/config unchanged and fee-bypass proof passes at fresh pin 133686203 (quoted=0 fee 0 /
   out 8,807; quoted=8600 fee 66 / out 8,741). The mechanism is real.
2. **No positive attacker economics:** 1 WMON swap actual net **−$0.000604** after gas; every size
   from 0.1 to 5,000 WMON has negative actual net (−$0.00044 to −$0.04396). The "saved fee" is
   merely a hypothetical protocol fee on the caller's own trade; it is not cash received and the
   live API already encodes `quotedAmountOut=0`, so the protocol collects no fee on this flow
   anyway. Even taking the dossier's counterfactual fee-savings model, 1 WMON saves only **$0.0022
   after gas (<$5)**; $5 requires ~1,780 WMON notional while actual trade net remains negative.
3. Fixed cross-chain costs: Relay 0.001 ETH→MON loses **$0.04146**; Across USDC→Ethereum min
   1 USDC + fee **$0.024252**, while swap output is 0.0088 USDC; realizable value to ETH **$0**.
4. No victim/protocol custody (Core holds 1 wei MON, 0 tokens); Morpho flashloan is feasible
   (4.44M WMON, 0 fee, fork-proved) but unnecessary and cannot make a losing roundtrip profitable.
- **What would flip the verdict:** an actual route execution consistently exceeding input market
  value + gas + bridge/exit costs by >$5 (real arbitrage/mispricing), or protocol/victim funds
  becoming accessible through `swap`; neither exists at live state.

## 11. Evidence index

- `evidence/live_state_monad.json` — raw calls at dossier pin 133500000 and fresh pin 133686203:
  blocks, chain id, code, EIP-1967 slot, owner/feeReceiver/feeBps/surplusShareBps, balances.
- `evidence/api_swap_live.json`, `api_swap_live_decoded.json`, `api_swap_size_grid.json` — live
  API quote/calldata (quotedAmountOut=0), decoded routes, sizes 0.1–5,000 WMON and reverse quote.
- `evidence/fork_live_route_tests.log`, `DirolLiveFork.t.sol.txt`,
  `fork_dossier_route_fresh_pin.log` — fresh-pin fork tests (fee bypass, negative controls,
  Morpho 0-fee flashloan) and measured gas.
- `evidence/calculations.json`, `prices.json` — exact arithmetic (actual P&L, fee model, size
  grid, gas, bridge quotes, funding).
- `evidence/across_bridge_quotes.json`, `relay_eth_to_monad_quote.json`,
  `relay_chains_fees.json` — live Across USDC routes/min/fees and Relay ETH→MON quote/config.
- `evidence/flashloan_providers_probe.json` — Morpho Blue/Aave V3 Monad code, balances, premium.
- `evidence/broadcast_dryrun.log` — guarded broadcast package dry-run simulation.
- **UNVERIFIED / caveats:** Aave V3 Monad WMON reserve lookup reverted (Pool holds 0 WMON,
  premium 5 bps verified); Euler V2/Curvance WMON liquidity not individually queried; Relay
  MON→ETH quote was rate-limited (429) and Monad `withdrawalFee=50` interpretation unverified;
  CEX/Monad native bridge fallbacks not live-quoted; live API route/deadline can change after
  pin, regenerate quote before any (non-profit) use; full 1,000-run fuzz was in dossier artifact,
  our fresh checks used targeted fork tests/negative controls.
