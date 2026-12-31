# EX-240 — Swing — Polygon PoS (chain id 137)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (live code/state + fresh fork + full cost/exit proof) · **State checked at:** 2026-12-30T01:24:51Z (Polygon block 99,925,570)
**Dossier:** `extractables/executable_now/EX-240-swing-legacy-switch-balance-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and permissionless at fresh Polygon block **99,925,570** (hash `0xec9864250efffe3191214f6ed4e87da561bda6b9ebf367c38444d9a998977552`): legacy Switch `0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85` still holds exactly **1 MATIC** and `swap(ETH, USDC.e, amount=0, minReturn=0, distribution, 0)` sweeps it into USDC.e to any caller.
- Fresh optimal quote/swap output is **53,946 micro USDC.e = 0.053946 USDC.e** (distribution `[1,0,0,0,0,0]`, QuickSwap route). Fork-verified: contract 1 MATIC -> 0, attacker +53,946 micro USDC.e, second call reverts.
- At live gas price **275 gwei** (base 250 + priority 25), the conservative node `eth_estimateGas` **264,850** gives gas cost **0.07283375 MATIC = $0.003946**; on-chain net now is **$0.0500** (fork gasleft measurement gives $0.0509). This is far below the **$5** GO threshold.
- The sweep is **one-time**, not loopable (after the call contract balance is 0 and a second call reverts `INSUFFICIENT_OUTPUT_AMOUNT`); all other legacy contracts hold only dust, and all v2+ residuals (32.32 USDC.e on Polygon, 2.01 USDC on BSC, 0.2 MATIC/0.00019 ETH) are trapped behind `onlyOwner` (`owner = 0xE5E0…81a3`) and not permissionlessly extractable.
- Repatriation to the ETH treasury costs more than gross: live LI.FI/Squid quote for 0.053946 USDC.e -> USDC Ethereum quotes a **$0.1539 gas-receiver fee**, net ~ **-$0.10**; no economic bridge/CEX route exists. NO-GO on <$5 economics, not on mechanism.

## 1. Dossier re-derivation against live state

- **Chain / pin:** `eth_chainId = 137`. Fresh pin **99,925,570**, timestamp `1798593891` = **2026-12-30T01:24:51Z**, base fee `250,000,000,000` wei, `eth_gasPrice = 275,000,000,000` wei, `eth_maxPriorityFeePerGas = 25,000,000,000` wei. Dossier pin **99,800,000** (2026-12-27T21:05:32Z) also queried live for reconciliation.
- **Code unchanged:** runtime **13,015 bytes**, keccak **`0x8eaca21126763941dae59a0414aa16df41879ffa1bf6dfd6328779d5356c4ed5`** at both pins, matching dossier size/hash. Source unverified on Etherscan (empty). Selector `0xe2a7515e` = `swap(address,address,uint256,uint256,uint256[],uint256)`; `0x085e2c5b` = `getExpectedReturn(...,uint256,uint256)`; no owner/withdraw path in bytecode (calling `owner()` reverts). No pause/admin gate.
- **Live state (raw calls in `evidence/live_state_polygon.json` and `evidence/rpc_raw_calls.json`):** target native balance **1,000,000,000,000,000,000** wei (1 MATIC); target USDC.e/WPOL/WETH/USDC/USDT/DAI balances all **0**. `getExpectedReturn(ETH,USDC.e,1e18,1,0)` returns **53,946** and distribution **`[1,0,0,0,0,0]`**. Raw `eth_call` of `swap` with that distribution returns **53,946** (0xd2ba). `eth_estimateGas` = **264,850**. QuickSwap WMATIC/USDC.e pair `0x6e7a5FAFcec6BB1e78bAE2A1F0B612012BF14827` has deep reserves (~4.16M WMATIC / 225,180 USDC.e); no exit-liquidity constraint at 1 MATIC size.
- **Fresh fork proof (`evidence/FreshSwing.t.sol`, `evidence/fork_fresh_polygon.log`):** `test_sweep_legacy_switch_fresh` at block 99,925,570 passes: quote 53,946, actual swap out 53,946, attacker gain 53,946, `gas_used_in_call = 205,558`, contract native before `1e18` -> after `0`; negative control second call reverts. `test_v2_residual_trapped` passes: v2 `0x851f…f6e8` USDC.e residual `28,390,281` unchanged, `swap(amount=0)` reverts `UniswapV2: INSUFFICIENT_OUTPUT_AMOUNT`, `transferToken` reverts `Only owner can call this function.`
- **Dossier difference table:**

| Item | Dossier claim | Fresh live observation | Difference / reconciliation |
|---|---|---|---|
| Pin / time | block 99,800,000 / 1,798,405,532 (2026-12-27T21:05:32Z) | block 99,925,570 / 1,798,593,891 (2026-12-30T01:24:51Z) | State unchanged (1 MATIC, same code hash), only pool state moved |
| Output at pin | 56,316 micro USDC.e via distribution `[0,0,1,0,0,0]` (Sushi) | 53,946 micro via `[1,0,0,0,0,0]` (QuickSwap); old distribution now returns 53,918 (reverts? no, valid Sushi route) | Optimal distribution switched from Sushi to QuickSwap; gross -4.21% |
| Quote == output | claims equality; at fresh pin `getExpectedReturn` quote with old dist 53,946 vs swap with old dist 53,918 | With returned optimal dist `[1,0,0,0,0,0]` quote == actual swap == 53,946 | Corrected: use distribution returned by live quote, not hardcoded `[0,0,1,0,0,0]` |
| Gas cost | 206,001 gas @250 gwei; wrote `0.00005150025 MATIC` (decimal error) and net `~0.056313` (~$0.056) | `eth_estimateGas` 264,850; live gas price 275 gwei; cost 0.07283375 MATIC = $0.003946; fork gasleft 205,558 | Dossier net arithmetic was inconsistent (should have been 0.056316-0.0029=0.0534 at its own assumptions); fresh net **$0.0500** |
| Capital | "zero capital" | Gas ~0.0728 MATIC ≈ $0.00395 required in EOA; token principal zero | No principal, but gas-token funding required; in MATIC it's dust |
| Siblings | 28 legacy contracts, only `0xf663` positive real; v2+ residuals trapped | Fresh scan all 7 chains: `0xf663` 1 MATIC, `0xb495` 0.000001 MATIC, two OLD_SWITCH WPOL dust (1e-6/2e-6), all other legacy 0; v2+ residuals trapped (see §6) | Confirmed |
| v2+ mechanism | amount-based accounting, onlyOwner withdraw | Verified Etherscan source `SwitchCelerPolygon`: `_swapInternal` uses `amount`, `transferToken` onlyOwner; live owner `0xE5E020DE34A0be71D22dccF7ec3d98e8538181a3`; calls revert as above | Confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Polygon PoS:** live LI.FI quote (`evidence/bridge_routes.json`) for 0.01 ETH ($15.4) -> 284.578 POL via Layerswap, **$0.0466 total fees** (LIFI fixed fee $0.0385 + LayerSwap $0.0081), ~16 s. Alternatives: Polygon PoS Bridge `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` deposit ETH (L1 gas ~$1-5, ~5-10 min), Relay/LI.FI, or CEX withdrawal on Polygon (KYC/withdrawal fee). Gas token is **POL/MATIC** (native); to execute this NO-GO from ETH would require acquiring ≥0.073 MATIC, costing ~$0.04+ in fixed fees alone — already ~0.8x the entire gross and > net.
- **Polygon -> ETH:** live LI.FI quote for 0.053946 USDC.e -> USDC Ethereum via Squid returns 0.054116 USDC but charges **$0.1539 gas-receiver fee (2.87x the input)** and ~97 s; net ≈ **-$0.10**. Alternatives: swap USDC.e -> native USDC (0.01-0.05% + gas) then Circle CCTP / Polygon PoS bridge (L1 gas + checkpoint delay, fixed $1-5), or CEX deposit/withdraw (minimum/withdrawal fee). All fixed costs exceed the $0.054 gross. **Net repatriated to ETH treasury ≤ $0 (realistically negative); on-chain only ~$0.050 if left on Polygon.**
- **Conclusion:** funding/repatriation destroys the already-tiny on-chain value; repatriation is a decisive NO-GO discount, not merely a gas detail.

## 3. Private mempool / front-running

- Polygon PoS is a Bor/Erigon validator network with a **public mempool**; there is no canonical permissionless Flashbots-Protect/MEV-Blocker bundle relay for Polygon (those are Ethereum-mainnet routes). Options for a private submission are an own Bor node / direct validator RPC, or a private endpoint such as bloXroute Protect for Polygon if you hold an enterprise account (`cast send --rpc-url "$PRIVATE_RPC"`), with API keys from env only. Default `run.sh --broadcast` uses the provided `RPC_URL` (public mempool); acceptable only because value is ~$0.05.
- **Copycat analysis:** calldata is fully visible; any searcher can call the same `swap` from their own address, but the transfer goes to `msg.sender`. A front-runner simply sweeps the 1 MATIC first, leaving the victim with a reverted tx and lost gas (~$0.003). There is no way to sandwich or extract more than the same $0.054; value is tiny so rational MEV competition is minimal. Atomic single tx; worst case loss is gas only (no principal, no approvals).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **unnecessary / not applicable — zero external principal.** The exploit calls `swap` with `amount = 0` and `msg.value = 0`; `universalTransferFrom(sender, this, 0)` is a no-op, and the contract itself supplies its 1 MATIC balance. Attacker capital is only gas: `eth_estimateGas 264,850 × 275 gwei = 0.07283375 MATIC` (~$0.00395; fork gasleft 205,558 gas -> $0.00306). Borrowing any asset would require repayment plus fee and cannot increase output; flashloan fee $0.
2. **Acquisition-only flashloan:** not applicable; the attacker never acquires MATIC/USDC.e as input. Output is received directly to `msg.sender`.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is used or accepted by legacy `swap`.
4. **Flashloan + collateralized loop:** not applicable; no collateral, debt position, or repeat loop exists (one-time residual).
5. **Cross-chain / non-atomic variant:** only gas-token funding is cross-chain; execution itself is single-chain atomic. Funding from ETH via bridge costs more than gross (§2).
6. **Final determination:** `unnecessary` — exact zero token principal, gas-only 0.0728 MATIC ($0.00395). No lender needs to exist; any atomic lender (Aave/Balancer/Uniswap) would add fee with no benefit. `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital (target chain):** 0.07283375 MATIC gas at conservative estimate = **$0.003946** (fork measurement $0.003063). Fits the $500 wallet budget by a wide margin. Adding ETH -> Polygon funding fixed cost ($0.047 LI.FI on 0.01 ETH; >$0.04 any route) makes all-in ~$0.05, still fits $500 but exceeds net if accounting from ETH treasury. `min_capital_usd = 0.003946`.
- **Loopability:** **false, loops = 1.** After the call, contract native balance is 0; a second call reverts `INSUFFICIENT_OUTPUT_AMOUNT` (verified). No other target holds meaningful extractable value. Binding constraint is the single 1 MATIC residual; no epoch/claim/vesting stream. Cumulative profit curve is flat one-shot ~$0.050, stop immediately.

## 6. Maximum profit and siblings

- **Optimized live max:** 1 MATIC is fixed at 1e18 wei; the only optimization is route distribution. Live optimal `[1,0,0,0,0,0]` yields 53,946 micro USDC.e. Gross $0.053946; gas $0.003946 (conservative); **max on-chain net = $0.0500** (fork gas measurement $0.0509). Even with zero gas, max gross is **$0.0539** — absolute ceiling far below $5. No pricing sensitivity can reach $5 (would require POL ~100x).
- **Sibling table (fresh scan at Polygon block 99,925,570; other chains as pinned in `evidence/siblings_scan.json`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| Legacy Switch residual | Polygon | `0xf663…7D85` | 1 MATIC (no real ERC20) | $0.050 net (gross $0.054) | LIVE; fork-verified sweep, one-time |
| Legacy Switch dust | Polygon | `0xb495…a346` | 0.000001 MATIC | ~$0.00000005 | sweepable dust but output likely rounds to 0; below gas |
| Legacy Switch WPOL dust | Polygon | `0xdd30…48dc`, `0xf389…23e49` | 1e-6 / 2e-6 WPOL | ~$0.00000016 | negligible; only spam tokens otherwise |
| v2+ Switch residual USDC.e | Polygon | `0x851f…f6e8` | 28.390281 USDC.e (+others 3.456372, 0.477067 = 32.3237 USDC.e total) | **$0 unprivileged** | owner `0xE5E0…81a3`; swap(0) reverts, transferToken onlyOwner |
| v2+ Switch residual USDC | BSC | `0x2e70…4bd8` | 2.012951 USDC (18d) | **$0 unprivileged** | owner `0xE5E0…81a3`; swap(0) reverts Pancake, onlyOwner |
| v2+ Switch residual | Ethereum | `0x03bc…a38a` | 0.000189816 ETH + 0.2 MATIC on Polygon `0xe38f…` | **$0 unprivileged** | owner `0xE5E0…81a3`; onlyOwner |
| Other 28 legacy contracts across 7 chains | ETH/BSC/AVAX/Gnosis/Arb/OP | see `evidence/siblings_scan.json` | all 0 native/major tokens except above | $0 | fresh scan; no path |
| Duplicate/overlap | all 416 dossiers + EX-01..223 | `pocs/INDEX.csv` | — | — | only EX-240 for Swing; out of scope shared family has no unprivileged path |

- **Cap:** single 1 MATIC residual + one-time sweep + <$5 economics; trapped v2+ funds cannot be counted.

## 7. Timing, locks and maturity

- **Gate:** none. Permissionless, atomic, no oracle/epoch/victim/keeper. Best execution is immediately while balance is 1 MATIC; risk is a copycat sweeping first. No lock, no maturity; `maturity_days=0`, `maturity_date=""`.
- **Calendar:** T0 fund ~0.073 MATIC gas -> single tx `swap` (quote distribution live) -> receive 53,946 USDC.e -> stop (contract 0). No date gate; if not executed today, re-check balance/code before any action.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy code upgraded/fixed or target balance changed/swept | L | H | Live pin code hash `0x8eac…c4ed5`, balance >0 preflight; abort if 0 | If front-run, gas only lost |
| Market/liquidity: USDC.e exit depth or price moves | L | L | Deep QuickSwap/Sushi/Balanced liquidity; 1 MATIC size tiny; quote live | Output may vary ±0.05%; still <$0.06 |
| Execution: RPC failure/rate-limit, wrong chain, gas spike, revert on 0-amount second call | M | L | chain id 137 check, dry-run default, 0.06 MATIC gas guard, alternate RPC; no second call | Lose ~$0.004 gas |
| MEV/front-running: copycat sees calldata and sweeps first | M | L | Atomic call; private/own node if desired; value too small for rational MEV | Lose gas only; target dead after sweep |
| Bridge: funding/repatriation fixed fee > value; bridge delay/failure | H | M | Do not bridge for $0.05; live LI.FI quote shows -$0.10; leave/abandon | Net to ETH treasury $0/negative |
| Regulatory/legal: exploiting third-party residual; disclosure/tax | L | L | Authorized research, no broadcast, disclose; tiny amount | Reputational only |
| Counterparty/admin: no admin exists on legacy; owner of v2+ contracts unrelated | L | H | No dependency on owner; verify target code has no owner | None |
| Token behavior: USDC.e blacklist/pause; WMATIC wrap normal | L | L | Standard bridged USDC.e; small size; verify transfer succeeded on-chain | Minimal |

- **Worst-case loss:** gas of one reverted/front-run tx ≈ **0.0728 MATIC = $0.00395** (plus any unnecessary $0.05 ETH bridge fee if attempting funding), no principal/debt/lock.

## 9. Execution package

- Files: `broadcast/script/EX240Sweep.s.sol` (Foundry script, chain id 137, reads `PRIVATE_KEY` from env only in broadcast; queries live `getExpectedReturn` for contract balance then calls `swap(...,0,0,dist,0)` and asserts balances), `broadcast/run.sh` (dry-run default; chain/balance/quote preflight; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` + ≥0.06 MATIC), `broadcast/submit.sh` alias, `broadcast/unsigned_txs.json` template with `[1,0,0,0,0,0]`, `broadcast/README.md`, `broadcast/foundry.toml`, vendored `lib/forge-std` (unlisted).
- Commands: `export RPC_URL=<Polygon RPC>; cd broadcast; ./run.sh` (dry-run); `export CONFIRM_BROADCAST=YES; export PRIVATE_KEY=<env>; ./run.sh --broadcast` only if deliberately reproducing NO-GO.
- Expected output: quote/balance = 1 MATIC, quote ~53,946-53,959 micro USDC.e, swap output equals quote, contract balance 0, sender USDC.e gain equals output.
- Abort conditions: wrong chain, target balance 0, quote 0 or < `MIN_OUT_USDC6`, sender <0.06 MATIC, missing env confirmation/key, swap revert, output mismatch, residual balance remains.
- Simulation/fork evidence: `evidence/fork_fresh_polygon.log`, `evidence/broadcast_dryrun.log` (exit 0 at latest state, quote 53,959).
- Private submit: optional `cast send` via own node/private RPC; no key on CLI. Rollback/exit: atomic, no approvals; if tx lands keep USDC.e on Polygon (do not bridge economically); if front-run do not retry.

## 10. Verdict and reasoning

- **NO-GO (`no_go`), confidence HIGH.** Decisive numbers: fresh gross **53,946 micro USDC.e ($0.053946)**, conservative gas **0.072834 MATIC ($0.003946)**, **net on-chain $0.0500**, **net repatriated to ETH treasury ≤$0 / ~-$0.10 via live LI.FI quote**; absolute ceiling <$0.06 << **$5**; one-time non-loopable; all other residual balances either dust or onlyOwner-trapped. Mechanism is live and permissionless (would flip only if contract held ≥~$5 equivalent, or POL/market conditions made 1 MATIC worth >$5 net, or another accessible legacy/v2 residual appeared).
- Residual caveats: quote/distribution varies slightly with pool state; re-query live at execution; v2+ owner could recover its trapped funds but that is privileged and excluded.

## 11. Evidence index

- `evidence/live_state_polygon.json` — pin block 99,925,570 header/hash/basefee/timestamp, gas prices, code hash/len, native/token balances, quote/raw eth_call/estimate, v2 controls, dossier pin reconciliation.
- `evidence/rpc_raw_calls.json` — raw JSON-RPC request/response archive for all pinned reads.
- `evidence/FreshSwing.t.sol`, `evidence/fork_fresh_polygon.log` — fork PoC at block 99,925,570 (sweep + negative control + v2 trap control).
- `evidence/calculations.json` — all-in arithmetic, dossier corrections, min capital, bridge/repatriation math.
- `evidence/siblings_scan.json`, `evidence/siblings_scan.log`, `evidence/scan_siblings.py` — fresh balance scan across 407 classified Swing contracts on 7 chains.
- `evidence/v2_source_verification.json` — Etherscan verified `SwitchCelerPolygon` source hash and code excerpts proving amount-based swap + onlyOwner withdraw.
- `evidence/bridge_routes.json` — live LI.FI quotes ETH->Polygon and USDC.e Polygon->ETH; route details.
- `evidence/broadcast_dryrun.log` — `run.sh` dry-run output (exit 0; quote 53,959 at later block; no broadcast).
- **UNVERIFIED:** none material. Polygon PoS private bundle endpoint availability (bloXroute/validator) not live-tested; public submission mitigation suffices for a $0.05 NO-GO. Other-chain archive state beyond fresh scan pins not individually re-proved (all zero except listed).
