# EX-246 — WOWMAX Exchange — Linea

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:36:36Z / Linea block 33034443 (hash `0x96c8116cdf0c92545b70ceb82ddad8607b8573d36077ed4f55b6f46b419ed33a`)
**Dossier:** `extractables/executable_now/EX-246-wowmax-exchange-linea-router-native-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The permissionless WOWMAX native-drain path is **still live** on Linea at fresh block 33,034,443: router `0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C` still holds exactly `100,000,000,000,000 wei = 0.0001 ETH`, code 23,105 bytes / hash `0x5848f5d9...16ab`, and a fresh fork test drains it in gas 423,605. **However the absolute value is $0.15418 gross at ETH $1,541.79**, below the $5 threshold; at pinned/observed gas (0.17–0.49 gwei) gas is $0.112–$0.318, so net is at best **~$0.04** and can be **negative (-$0.16)**. Every sibling router is also dust (<0.000002 ETH besides stuck Scroll 0.0012 ETH whose code lacks the branch). Cross-chain fixed fees exceed the entire gross. **NO-GO: gross below $5, net ~$0.04 at low gas / negative at current gas, no repeatable stream.** Expected net now USD: **$0.04 best case, $0 at current gas**; max extractable across family **<$0.16**.

## 1. Dossier re-derivation against live state

- Protocol/chain: WOWMAX Exchange DEX aggregator, Linea chain id 59144. Router `0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C`, 23,105 bytes, keccak `0x5848f5d99c70fce3c2ce0b4bbc1d51f1113f1404f155598fb672073cc07516ab`; contains literal `WRAPPED_NATIVE` family marker. Owner and treasury both `0xBD4a0F12293C54e4E8ad221271CF0d395dd60a71`; `WETH()` = `0xe5D7C2a44FfDDf6b295A15c148167daaAf5Cf34f`; `maxFeePercentage=100`, `maxSlippage=2000`. All unchanged from dossier.
- Bug path in deployed code: `swap(ExchangeRequest)` takes caller-chosen `ExchangeRoute.from` and derives `amountIn = IERC20(from).balanceOf(address(this))`; a `Swap` with `family = bytes32("WRAPPED_NATIVE")` calls `IWETH(WETH).deposit{value: amountIn}()` from the router's own ETH, and output sentinel `0xEeee...` makes `sendTokens` unwrap and forward native ETH to `msg.sender`. Because `amountIn=0`/`msg.value=0`, caller binds no payment; donating `X` worthless ERC20 units to the router lets it wrap `X` wei of its own ETH.
- Live read at pinned block: `eth_getBalance(router, 0x1f7c74b)` = `100000000000000` wei; `eth_getCode` len 23105; `owner()`/`treasury()`/`WETH()` as above. Raw: `evidence/raw_linea_state_33034443.json`.
- Fork proof at fresh block 33034443: `test_poc_linea_router_native_drain` PASS (router 0.0001 ETH -> attacker +0.0001 ETH, router 0), `test_poc_linea_router_erc20_sweep` PASS (dust ERC20 sweep), `test_negative_no_donation_reverts` PASS (no donation -> revert, balances unchanged). Log `evidence/fork_wowmax_fresh_33034443.log`, test `evidence/fork_WowmaxNativeDrain_fresh.t.sol`.
- Difference table:

| Item | Dossier (block 33,012,142) | Live (block 33,034,443) | Difference |
|---|---|---|---|
| Router code / balance | 23,105 B, 100,000,000,000,000 wei | 23,105 B / same hash, same balance | unchanged |
| ETH price | $1,579.12 | $1,541.79 (DefiLlama at 2026-12-30T02:12Z) | -2.4% |
| Gas price | 79,132,333 wei; gas 423,493 | block baseFee 7 wei, eth_gasPrice ranged 171.9M–486.5M wei; gas 423,605 | dossier's gasPrice 2–6x lower than current; net $0.105 overstated; live net ~$0.04 (low gas) or negative at 486M wei |
| Manta sibling | claims branch present | old router `0xDC876a48...` holds 2,000,000,100,000 wei but live bytecode lacks literal `WRAPPED_NATIVE` marker (hash `0x71813c66...`) | contradicted/UNVERIFIED; immaterial ($0.003) |
| Scroll old router | 0.0012 ETH stuck, no branch | 1,200,000,000,000,000 wei; marker False at fresh pin | confirmed not drainable |

## 2. Cross-chain funding and repatriation (ETH treasury)

- ETH → Linea: **Across V3** SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> destination SpokePool `0x7E63A5f1a8F0B4d0934B2f2327DAED3F6bb2ee75`; live quote `eth_to_linea_0.001` (0.001 WETH) relayFee `0.000010393084863878 WETH` (~$0.016), fill ~2s, `isAmountTooLow=false`; 0.01 WETH quote fee `0.000011288959863878 WETH` (~$0.017). Output on Linea is WETH `0xe5D7...f34f`; unwrap to native ETH (Linea gas token) via `WETH.withdraw` or use Relay/LiFi native route. Fallback: Linea canonical bridge / Relay / CEX; minimum/fixed fee dominates any $0.15 gain.
- Linea → ETH: **Across** Linea SpokePool `0x7E63...ee75` -> Ethereum SpokePool `0x5c7B...35C5` WETH route; live quote at 0.0001 WETH returns `AMOUNT_TOO_LOW` (below min ~0.000324 WETH from 0.01 quote limits), 0.01 WETH quote fee `0.000011068432180151 WETH` (~$0.017), ~6s. Fallback: canonical Linea bridge (~hours withdrawal), Relay/LiFi, CEX. The entire 0.0001 ETH gross is **below Across's minimum** and fixed bridge fee > gross.
- Gas-token acquisition: Linea native gas token is ETH. Acquire by bridging ETH/WETH via Across/Relay/canonical bridge or holding ETH on Linea; no wrap needed after unwrapping destination WETH.
- Net repatriated value: gross $0.15418 minus gas $0.112–$0.318 minus bridge fee ≥$0.016 = **negative to ~$-0.29**; no economic repatriation.

## 3. Private mempool / front-running

- Linea is a zk rollup with a centralized sequencer and **no documented Flashbots Protect / MEV-Blocker / Builder relay or public bundle API**. `eth_sendRawTransaction` to a trusted direct RPC (`RPC_URL`, own node or provider endpoint) is the available route; there is no documented private mempool for Linea. Mitigation: single atomic contract-creation tx (helper constructor deploys token + drain + forwards ETH), preflight simulation, no external approvals.
- Copycat analysis: the exploit is permissionless and reads only public router state; a searcher seeing the pending tx could copy the same call first and take the 0.0001 ETH. Worst-case loss is only gas already paid/replaced (~$0.11–$0.32); upside $0.15. Not worth MEV competition; atomicity prevents partial loss.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** not applicable / unnecessary. The attacker supplies **no underlying capital**; required principal is zero. The path funding comes from the router's own `0.0001 ETH` (which the call wraps via WETH.deposit). Gas is ~423,605 * 171.9M wei = 0.00007280 ETH (~$0.112), or at 486.5M wei 0.0002060 ETH (~$0.318). Capital is dust << $500. No lender (Aave/Balancer/Uniswap) is needed, and borrowing would only add fee (e.g., Aave V3 5 bps on ~0.0001 ETH = ~$0.0000008) without helping.
- **Hypothesis 2 — acquisition-only flashloan:** not applicable; the worthless ERC20 is deployed by the helper (`new FakeToken18()`) at ~100k gas already included in the 423,605 measurement; no market acquisition required.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is required or held by the target; the bug consumes only a self-deployed ERC20 balance and router native ETH.
- **Hypothesis 4 — flashloan + collateralized loop:** not applicable; there is no yield/collateral/position, one-shot residual drain only. Loop would just repeat against 0 balance.
- **Hypothesis 5 — cross-chain/non-atomic substitute:** unnecessary; target path is atomic in one tx. No cross-chain borrow can improve a $0.15 one-shot.
- **Final determination:** **unnecessary** — capital is dust (gas only, ~$0.11–$0.32 << $500); no supplier/asset/fee/repayment needed. `flashloan_feasible=false`, `flashloan_provider="none needed (gas-only, principal $0)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum capital (already on Linea): gas 423,605 × current gasPrice 486,475,214 wei = 0.0002060 ETH = **$0.318** (at lower 171.9M wei = 0.0000728 ETH = $0.112). No principal, no token purchase, no bridge needed if gas is already on Linea; if funding from Ethereum add bridge fixed fee ≥$0.016 and minimum constraints. Fits $500 trivially.
- Loopability: **not loopable** (one-shot). Binding constraint: router native balance fixed at 0.0001 ETH; after one successful call router balance is 0 and FakeToken has no value. `loops=0` because there is no positive repeatable stream; repeating reverts/no gain. No carry, epoch, decay, or maturity.
- Cumulative profit curve: single event ≈ gross $0.154 minus gas ≤ $0.042 at best; cannot reach $5 at any loop count against a 0.0001 ETH balance. No way to accrue more unless third parties later send ETH to the router, which is speculative and not live.

## 6. Maximum profit and siblings

- Optimized size: X must equal router native balance; the PoC drains all 100,000,000,000,000 wei. Gross = $0.15418; net at low gas $0.04194, at latest gas -$0.164. Max profit capped by 0.0001 ETH; no larger size possible.
- Sibling table (fresh live reads; raw `evidence/sibling_balances.json`):

| Target chain / address | Code / marker | Native balance | Est. gross USD | Status / evidence |
|---|---|---|---|---|
| Linea router `0x2532527F...7F6C` | 23,105 B, marker yes | 100,000,000,000,000 wei (0.0001 ETH) | $0.154 | live drain, fork PASS at 33,034,443; NO-GO <$5 |
| Soneium old `0x2539100f...8450` | 22,285 B, marker yes | 1,100,000,262,259 wei (0.0000011 ETH) | $0.00170 | live balance, same code family; dust |
| Manta old `0xDC876a48...a0f` | 21,178 B, marker **no** | 2,000,000,100,000 wei (0.000002 ETH) | $0.00308 (hypothetical) | marker absent live; dossier claim contradicted; not proven |
| Scroll old `0x2c33ff94...8075` | 19,750 B, marker no | 1,200,000,000,000,000 wei (0.0012 ETH) | $1.85 if vulnerable | marker absent; not drainable via WRAPPED_NATIVE; stuck |
| Base `0x12F28c27...2688` / `0xE6aB1BA4...D9bD` | 22,285 / 13,518 B, marker yes | 0 / 0 wei | $0 | no value |
| Ethereum `0xb0367bf5...4cd4`, Arbitrum `0x6bb07337...83cd`, BSC `0x7761fdc9...8500`, HyperEVM `0xCfC1EF36...e572`, Cronos old/new, Metis `0x03C98421...b706`, XLayer `0xca63f155...3fd0`, 0G `0xa5111c3f...44da` | markers yes/no | all 0 wei | $0 | no value |
- Total vulnerable-family native balance excluding stuck Scroll: 0.000101105 ETH ≈ **$0.156**. Caps total <$0.16.
- Overlaps/dupes: `pocs/INDEX.csv` contains only EX-246 for WOWMAX (`wowmax-exchange` unique); grep of all 416 pocs/INDEX and 223 prior EX reports finds no other WOWMAX address/report. No sibling campaign overlap.

## 7. Timing, locks and maturity

- No lock, epoch, oracle, keeper, or victim action. The path is permissionless and immediate (T0 = next Linea block). Router balance is static dust; no new funds pending.
- Dated calendar: T0 (now) → single tx drains 0.0001 ETH → no maturity/lock → immediate; if executed, profit <=$0.04 best case. No gate to manufacture; no wait strategy could increase live value except speculative future ETH donations (not a live stream and not permissionless to trigger). `maturity_days=0`, `maturity_date=""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (router upgraded/path fixed, WETH/owner changed) | L | M | Preflight code length/owner/treasury/WETH checks; fork proof at 33034443 | Owner EOA could upgrade; low value anyway |
| Market (ETH price, Linea gas spike) | H | H | ETH price move doesn't reach $5; gas variance flips net negative (at 486M wei net -$0.16) | No economic margin; no trade |
| Execution (RPC failure, nonce, revert, helper deploy) | M | L | Dry-run default, atomic constructor, preflight abort conditions, trusted RPC | Gas loss if tx reverts ~$0.11–$0.32 |
| MEV/front-running (copycat takes dust first) | M | L | Atomic tx, private/trusted RPC (no Linea private relay documented), value dust | Loss capped at gas |
| Bridge (Across min amount/failure, canonical delay) | H | M | 0.0001 ETH is below Across Linea->ETH minimum; fallback canonical/Relay/CEX | Fixed fees exceed gross; can't repatriate economically |
| Regulatory/legal (exploiting protocol dust) | L | L | Read-only/demo; no sanction/allowlist issue identified; user responsibility | Low |
| Counterparty/admin (owner EOA `0xBD4a...60a71` controls router) | M | H | Owner could withdraw/upgrade; no privilege used | Trust boundary outside attacker control |
| Token behavior (FakeToken deployment/transfer) | L | L | Simple standard ERC20 deployed in constructor; fork tested | None material |

- Worst-case loss: gas + failed tx ~$0.11–$0.32 (plus any bridge fee if funding from Ethereum, ~$0.02–$1 fixed). Locked/collateral exposure $0; no approvals. Worst-case is a small negative, not a large loss.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/WowmaxDrainDemo.s.sol`, `broadcast/tx_unsigned.json`; evidence files listed in §11.
- Commands: `cd broadcast && export RPC_URL=... && bash run.sh` (dry-run default; sends nothing). Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX246_NO_GO` and `PRIVATE_KEY` from env via `bash submit.sh`. Never commit keys; no secret in files.
- Preflight: chain id 59144; router code length 23105; owner/treasury `0xBD4a...60a71`; WETH `0xe5D7...f34f`; router balance >0; abort otherwise. Expected dry-run output: preflight line + `DRY_RUN preflight OK ... 100000000000000` + `DRY_RUN: no tx sent ... NO-GO`. Dry-run evidence `evidence/broadcast_dryrun.log`.
- Private mempool submission: no documented private relay on Linea; use trusted RPC; single atomic transaction; see §3.
- Rollback/exit plan: single contract creation is atomic; on revert no state change. If landed, ETH is forwarded to broadcaster; no approvals/locks to revoke. Do not execute as profit; NO-GO.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blocker: absolute extractable value at fresh live state is **0.0001 ETH = $0.15418 gross** (net ~$0.04 at low gas, negative at current gas), far below the $5 GO threshold, and every sibling router adds only dust (<$0.16 total vulnerable). The path is real and permissionless (fresh fork PASS at block 33034443), but one-shot, non-loopable, non-accruing, and not economically bridgeable/repatriable (Linea->ETH quote at 0.0001 WETH is below Across minimum; even 0.01 WETH fee ~$0.017). No repeatable stream, lock, or future gate exists to reach $5. What would change verdict: sustained router balance ≥ ~0.0033 ETH (~$5+ gross simultaneously on Linea/siblings) or a new stream/donation; re-check live balance before any future action. Residual caveats: Linea gas price volatile; owner can withdraw/upgrade at any time.

## 11. Evidence index

- `evidence/raw_linea_state_33034443.json` — pinned block hash/time, code hash/len, balance, owner/treasury/WETH/maxFee/maxSlippage, gas price note, marker.
- `evidence/sibling_balances.json` — fresh reads across Ethereum/Arbitrum/Base/BSC/Linea/Scroll/Soneium/XLayer/HyperEVM/Cronos/Manta/Metis/0G.
- `evidence/fork_wowmax_fresh_33034443.log` + `evidence/fork_WowmaxNativeDrain_fresh.t.sol` — 3 tests PASS including negative control.
- `evidence/calculations.json` — ETH/POL prices, gross/gas/net arithmetic, sibling totals, min capital.
- `evidence/bridge_quotes.json` — Across live quotes ETH->Linea and Linea->ETH (0.0001 below min; 0.001/0.01 fees/limits).
- `evidence/broadcast_dryrun.log` — default dry-run output (no tx sent).
- `evidence/reconciliation.json` — dossier vs live differences table.
- UNVERIFIED: Manta old router vulnerability marker absent in live code (dossier claim); immaterial to verdict. No unverified dependency affects the NO-GO.
