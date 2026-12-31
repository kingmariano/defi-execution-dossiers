# EX-260 — Injex Finance — Injective (CosmWasm)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:15Z (Injective pin block 198202797, block hash `PeQgex8mDQ66oMryEZRdQXboIOP7D3Q2nnXO8+Egclo=`)
**Dossier:** `extractables/conditional/EX-260-injex-finance-cw20-phantom-order.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Injex limit contract `inj1t6wtlwelwjzej9srwc80u6e7f8mj3j7m0wgqx0` (code id 1082, hash `433250C9…2A82B`) still contains the unauthenticated CW20 `receive` hook → phantom `CreateOrder` → `cancel_order` transfer primitive, and a fresh cosmwasm-vm replay of the exact deployed wasm passes all checks. However, at fresh pin 198202797 the only CW20 ever used by the contract (**DOJO**) has `balanceOf(limit) = 0`; the single 1 DOJO escrow was already drained on-chain, and there is no other open CW20 escrow. The contract's ~4.171 INJ and IBC/token-factory bank balances are fully accounted for by open **native** orders and cannot be moved through the CW20 path. Attack setup costs 0.01 INJ (≈ $0.0492) plus gas versus **$0 realizable value now** (historical 1 DOJO was worth ≈ $0.000262 and had no observable DEX exit). **Expected net now: $0; max: $0; min capital: ≈ $0.050 if already holding INJ.** NO-GO: no live CW20 escrow and fee > any historic value.

## 1. Dossier re-derivation against live state

- **Chain / deployment:** Injective mainnet `injective-1`; pin **198202797** (`2026-12-30T01:14:42.350774432Z`, hash `PeQgex8mDQ66oMryEZRdQXboIOP7D3Q2nnXO8+Egclo=`); contract info confirms `code_id 1082`, creator `inj15arks2ynvufsumdmgkeaqgdxelsgjr3ggwn3dx`, no contract admin (`admin ""`, immutable), label `Injex Limit Orders`. Live `/cosmwasm/wasm/v1/code/1082` returns `data_hash = 433250C91CAD02896B987F0177D4AED282EC570CE15F44E771B7F461F8A2A82B`, identical to dossier and to the replayed `limit_1082.wasm` (sha256 match in `evidence/wasm_sha256_fresh.txt`).
- **Bug path (deployed wasm):** `ExecuteMsg::Receive(Cw20ReceiveMsg{sender, amount, msg})` → inner `Cw20HookMsg::CreateOrder` neither checks `info.sender == offer_denom` nor verifies a CW20 transfer occurred; it stores `Order{user=sender, offer_denom, offer_amount=amount, is_cw20=true, status=opened}` after `pay_fee` credits `fee_paid`. `cancel_order{id}` checks only `order.user == info.sender` and emits `WasmMsg::Execute{contract_addr: offer_denom, msg: Cw20ExecuteMsg::Transfer{recipient: attacker, amount}}`. Fresh cosmwasm-vm replay (`evidence/wasm_harness_replay.log`, `limit_phantom_cw20_demo_fresh.log`) reproduces `pay_fee` → phantom `receive` → `cancel_order` emitting transfer of 500,000,000,000 raw of a mock CW20 to attacker; 2,000-run random fuzz found 0 other outflow paths; 1,500-run router fuzz, 2,000-run staking/vesting/sale fuzz all 0 violations; known positive control still triggers.
- **Fresh live state (raw in `evidence/live_state_fresh.json`):**
  - Contract state: **453 orders** total — 386 `opened`, 58 `canceled`, 9 `fulfilled` (same counts as dossier). **6 CW20 orders**, all `offer_denom = DOJO` (`inj1zdj9kqnknztl2xclm5ssv25yre09f8908d4923`, 18 decimals): 2 canceled, 1 opened legitimate 1 DOJO order (unbacked), plus 3 orders from exploiter `inj1706g78s30w8la7kv3j80wgv3afrmd6k7wka9fn` (2 opened phantom `offer_denom="inj"`/`is_cw20=true` orders of 4.071 and 0.09 raw, and 1 canceled phantom DOJO order of 1e18 raw). Only 3 open CW20 orders; no other CW20 denom exists.
  - `DOJO.balanceOf(limit) = 0` at pin 198202797 (raw smart-query response saved). Open legit DOJO order is unbacked; the exploiter already took the only DOJO.
  - Bank balances (`raw_bank_balances.json`): `inj = 4,171,000,000,000,000,005` raw; sum of open native INJ orders = `4,071,000,000,000,000,000` raw (exact), leaving only `0.100000000000000005 INJ` fee surplus. Every other open native-denom order total exactly equals the contract bank balance for that denom (USDT, WETH, USDC peggy, IBC denoms, PUNK). A stray `shroom` token-factory balance `405,674,608,650,499,145,312` raw has no order record and no public handler that can move bank denoms (tested `create_order` without funds → `No funds sent`; phantom `offer_denom=shroom` creates a `is_cw20=true` order whose `cancel_order` emits a Wasm execute to a non-contract denom → reverts on chain). No public withdraw/return function exists in deployed strings/decomp.
  - Related contracts (pin 198202797, `related_contracts_live.json`): router `inj1wc0…` code 1081 holds 0 balances; staking `inj13t6…` code 1115 holds `35,482,122,251,539` raw INJX + 2 inj; vesting `inj1mrf…` code 1159 holds `2,371,100,000,000` raw INJX (equals total vesting liability per dossier); sale `inj15wp…` code 577 holds `5,347,013,134,750` raw INJX + `1.011301667708466846` INJ, admin-gated and stale Pyth blocks `buy_tokens`. None has an unprivileged fresh-attacker path (fresh replay auth/fuzz PASS).
- **Difference table:**

| Item | Dossier claim at pin 197893432 | Live observation at pin 198202797 | Reconciliation |
|---|---|---|---|
| Block hash/time | 197893432 / 2026-12-27T21:21:31Z | 198202797 / 2026-12-30T01:14:42Z | +309,365 blocks; code/state unchanged |
| Limit code hash | 433250C9…2A82B | 433250C9…2A82B | identical |
| DOJO balance of limit | 0 | 0 | identical; no new CW20 escrow |
| Orders / statuses | 453 (386/58/9) | 453 (386/58/9) | identical |
| Open CW20 orders | 1 enshrined DOJO + phantom inj orders | 1 DOJO + 2 phantom inj (all 3 open) | same state; dossier did not count phantom inj as open CW20 separately |
| Limit INJ bank | 4.171 INJ (4.071 escrow + 0.1 fee) | 4.171000000000000005 INJ | same (precision/attoINJ) |
| Staking INJX balance | 35,982,122,251,539 raw | 35,482,122,251,539 raw | −500,000,000,000 raw consumed by claims/ops; no attacker path |
| Historical 1 DOJO drain | observed at order time 1797435214193619645 | order 453 canceled; DOJO balance 0 | drain predates dossier pin; time is 2026-12-16T15:33:34Z, not 2026-12-27 |
| DOJO live exit | dossier mark $0.0002619 via Helix | DexScreener token endpoint returns `pairs:null` (no observable pair) | live realizable value $0; mark used only for historical reconciliation |

- **Still reachable?** The code path is callable now, but with target CW20 balance 0 `cancel_order` would instruct the CW20 contract to transfer 0 or revert; there is no value to extract. No pause, no upgrade, no role needed.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Injective:** canonical **Injective Peggy** bridge contract on Ethereum `0xF955C57f9EA9Dc8781965FEaE0b6A2acE2BAD6f3` (approve ERC20 + `sendToInjective`; Peggo relayers mint `peggy0x…`/WETH on Injective, ~2 minutes). Withdrawal side `MsgSendToEth` charges a documented **$10 USD** bridge fee plus Ethereum gas, relayer batches. Live quote API unavailable in environment (Relay returns 400 `UNSUPPORTED_CHAIN` for chain 239; exact current quote UNVERIFIED). Fallbacks: Wormhole Gateway / deBridge DLN (fast, minutes) or CEX (Binance INJ/USDT, KYC). Gas token INJ is acquired by bridging WETH/USDC then swapping to INJ on Helix/Dojo, or CEX withdrawal.
- **Injective → ETH:** swap any INJ/DOJO to INJ/WETH, then burn via Peggy `MsgSendToEth` ($10 fee + Ethereum gas, relayer batch; ~30 min per docs) or sell on CEX. DOJO has **no observable DEX pair** at collection, so DOJO realizable value is $0 before any bridge.
- **Net repatriated value:** current extractable is $0; any attempt to fund gas/fee from ETH (0.01 ETH ≈ $15.41 plus bridge fee) is a 100%+ loss. Fixed Peggy $10 fee alone is ~200× the historical 1 DOJO value.

## 3. Private mempool / front-running

- Injective is a Cosmos SDK/CometBFT chain with a public mempool; there is no Flashbots Protect / MEV Blocker / builder private endpoint applicable. Mitigation: preflight with local node, submit via your own node/validator RPC, keep the 3-message sequence in one atomic tx, do not publicize calldata. A copycat seeing a future phantom order tx could copy the `receive`/`cancel_order` with its own `sender` (same fee, same escrow), so private submission or quick inclusion matters.
- Current state: nothing to copy; worst-case loss if attempting a no-op = gas only. No key/principal is exposed.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee / repayment | Verdict / math |
|---|---|---|
| 1. Atomic flashloan of required asset | Required borrowed token principal = **0**. Exploit needs only native `0.01 INJ` fee (`10000000000000000` raw = $0.0492) + gas. Injective Cosmos has no Aave/Balancer/Euler flashloan market and no EVM pool on this chain; no asset exists to borrow for a phantom CW20 order. Even if 0.01 INJ were borrowed, repayment from drain proceeds is $0 → default. | **Impossible/uneconomic**: no lender, no CW20 escrow, no repayment source. |
| 2. Acquisition-only flashloan | No token acquisition needed; DOJO is not bought. | **Not applicable**; zero purchase. |
| 3. LP/receipt/PT token flashloan | No LP/receipt/PT token exists or helps; the target is a CW20 balance held by the limit contract, currently 0. | **Not applicable**. |
| 4. Flashloan + collateralized loop | No lending/loop on Injective for this asset; no collateral position; loan would not create escrow. | **Impossible / not applicable**; loops=0. |
| 5. Cross-chain / non-atomic variant | Multi-block deposit to create escrow requires an external depositor; not a victim-independent action. Cross-chain funding is Peggy/CEX and costs ≥$10, not atomic. | **Not feasible** for attacker; external victim action required. |
| 6. Final determination | **Impossible/unnecessary**: zero token principal; only setup fee 0.01 INJ + gas; current extractable $0; no flashloan can create CW20 escrow. | `flashloan_feasible=false`, `flashloan_provider="unnecessary/impossible: native 0.01 INJ fee only, no Injective flashloan market, 0 CW20 escrow"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **All-in minimum:** 0.01 INJ fee ($0.04922 at INJ $4.922073) + gas (~0.0001–0.00048 INJ ≈ $0.0005–$0.0024; minimum gas price 160,000,000 inj/gas; 3-msg gas limit 3,000,000 reserves 0.00048 INJ) = **≈ $0.050** if user already holds INJ. Fits the $500 budget, but returns **$0** (pure loss). If funding from ETH, Peggy $10 + Ethereum gas makes minimum ≈ $11+.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint: CW20 escrow balance is a one-shot state funded by an external order creator; after a single `cancel_order`, balance is 0 and no permissionless function refills it. There is no time-accruing/epoch/reward/referral stream to compound; future deposits are unsolicited third-party actions, not a live repeatable stream. Stop condition: CW20 balance of limit is 0 (current) or after one successful drain.

## 6. Maximum profit and siblings

- **Optimized live max:** DOJO balance at limit = `0`, other CW20 escrow = none → **$0**. No size optimization possible. (Historical 1 DOJO = $0.000262 at dossier mark, net ≈ −$0.049 after fee+gas; live DOJO has no DEX pair so $0.)
- **Sibling table:**

| Target | Chain | Address / code | Live balance / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Injex Limit Orders | Injective | `inj1t6wtl…wgqx0`, code 1082 | CW20 DOJO balance 0; bank INJ 4.171 (native orders) | $0 | live + fresh wasm replay; `live_state_fresh.json` |
| Injex router | Injective | `inj1wc0…k2dv`, code 1081 | 0 bank balances | $0 | live read; 1,500-run fuzz no outflow |
| Injex staking | Injective | `inj13t6…qrdc`, code 1115 | 35,482,122,251,539 raw INJX + 2 inj | $0 | live read; 2,000-run fuzz/timeline; stake fresh sets index, claim 0 |
| Injex vesting | Injective | `inj1mrf…elrd`, code 1159 | 2,371,100,000,000 raw INJX = liability | $0 | live read; admin-only vest, valid claims exact |
| Injex sale | Injective | `inj15wp…kvx4`, code 577 | 5,347,013,134,750 raw INJX + 1.0113 INJ | $0 | live read; admin gates; stale Pyth blocks buy |
| Other chains | — | DefiLlama only Injective | none | $0 | no sibling deployment found |

- Caps: no CW20 escrow, fee cost, no DOJO exit. **Duplicates/overlap:** `pocs/INDEX.csv` has only EX-260 for Injex; EX-118 CALC is same CW20-receive-sender-spoof bug class on Osmosis but a different protocol/chain/contract, no duplicate GO. No other EX report mentions Injex.

## 7. Timing, locks and maturity

- No epoch/oracle/keeper/victim/role gate for the on-chain call (`pay_fee` permissionless, `receive` permissionless, `cancel_order` owner-only for the attacker-created order). The only gate is **economic**: a positive CW20 balance must exist at the limit contract; it does not now and cannot be manufactured permissionlessly.
- No lock >24h for the exploit itself; `maturity_days=0`, no maturity date. **Calendar:** T0 preflight (code hash 1082, DOJO balanceOf(limit)=0) → **abort** (no tx). If an external depositor later creates a CW20 escrow, T+same block: `pay_fee` + phantom `receive` + `cancel_order` can execute atomically in one tx, then exit DOJO (if any liquidity) and repatriate via Peggy/CEX. No way to shorten because there is no lock; no reason to wait because no escrow.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgrade/admin, wasm change, hidden guard | L | H | No contract admin (admin ""), code id 1082 immutable; verify code hash `433250C9…` and fresh wasm replay before any future use | Immutable code; no upgrade path |
| Smart contract: reverts from CW20 inset balance/zero transfer | H | H | Preflight balanceOf(limit); current 0 → abort; never spend fee when balance 0 | Current expected loss avoided ($0) |
| Market: DOJO illiquid/no exit; mark not cash | H | H | DexScreener token endpoint `pairs:null`; treat realizable DOJO value $0; verify live DEX quote before any future attempt | Draining future DOJO may yield $0 |
| Execution: wrong chain / fee / nonce / RPC | M | L | Chain id `injective-1`, LCD preflight, dry-run default, broadcast flags + env key only; fixed 3-msg gas limit | Gas loss ~$0.001; fee loss $0.049 if broadcast |
| MEV/front-running: copycat copies future phantom order | M | M | Own-node/private RPC; single atomic 3-msg tx; low profile; no public calldata | Copycat could steal future escrow; current no target |
| Bridge/repatriation: Peggy $10 fee + Ethereum gas, relayer delay | H | M | Do not bridge for $0; use CEX/DeFi only if value > costs; exact live quote UNVERIFIED | Funding/conversion fixed cost ≥$10 exceeds any current value |
| Regulatory/legal: token classification/sanctions/KYC | L | M | Permissionless on-chain self-custody; user confirms jurisdiction; no KYC contract path | Small notional; not legal advice |
| Counterparty/admin: exploit actor/whitehat already drained DOJO; admin keys | L | M | Live state read; no reliance on admin; no keys in package | Historical loss already realized by third party |
| Token behavior: non-standard CW20 / blacklist / no liquidity | M | M | Verify token contract, balanceOf, transfer return, and DEX pair before any future call | DOJO no DEX pair; realizable $0 |
| Worst-case loss (incl. gas/bridge): if user still attempts current path or bridges funds, 0.01 INJ + gas ≈ $0.05, or ≥$10 Peggy fee + ETH gas if cross-chain funded; if future escrow is drained and token is illiquid, $0 recovery | M | M | Do not broadcast current NO-GO; preflight aborts; never fund from ETH treasury for zero-value escrow | Loss capped to gas/fee if irrational attempt; no principal |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/execute.py`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_msgs.json`.
- Exact commands (copy-paste, env names only):
  - Dry-run: `cd execution-campaign/reports/EX-260-injex-finance-cw20-phantom-order/broadcast && INJECTIVE_LCD="${INJECTIVE_LCD}" ./run.sh --dry-run` (default endpoint publicnode if unset; no key loaded; expects `NO LIVE CW20 ESCROW (target balance 0)` and `DRY-RUN complete`).
  - Broadcast (not advised): requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX260`, `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_ESCROW`, `PRIVATE_KEY` or `MNEMONIC` env; `./submit.sh`. `execute.py --broadcast` aborts with exit 2 if DOJO balanceOf(limit)=0.
- Preflight checks: chain_id `injective-1`, limit code hash match, bank balances, state order count/next order id (454 at pin), target CW20 balanceOf(limit). Expected output recorded in `evidence/broadcast_dryrun.log`; fresh wasm replay in `evidence/wasm_harness_replay.log`.
- Private-mempool route: own Injective node/validator RPC; no EVM private builder on Cosmos; keep 3 messages one atomic tx.
- Rollback/exit plan: all three execute messages are in one tx; failure reverts atomically (only gas). After a future successful cancel, exit DOJO on a live DEX (none observed), then INJ/WETH via Peggy `0xF955…` or CEX; do not bridge current $0.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence HIGH. Decisive verified facts: (1) deployed code id 1082 hash matches dossier and fresh wasm replay proves the phantom CW20 path; (2) live `DOJO.balanceOf(limit)=0` at pin 198202797 and there is no other open CW20 escrow; all 453 order records inspected; the only 6 CW20 orders are DOJO and 3 phantom `inj` orders that cannot move bank funds; (3) the contract's 4.171 INJ and IBC/factory balances exactly match open native-order liabilities and cannot be moved through the CW20 `cancel_order` Wasm execute path; (4) attack setup fee 0.01 INJ ≈ $0.0492 plus gas exceeds historical 1 DOJO value ($0.000262; live DEX exit none), so expected net now is **$0**. **What would flip:** a live CW20 token with observable liquid exit and balance at `inj1t6wt…wgqx0` exceeding fee+gas by ≥$5 (new escrow), with an executable DEX exit; monitor `balanceOf(limit)` for DOJO and any other CW20 token plus DEX liquidity. Residual caveats: unsolicited future CW20 transfers not reflected in order state cannot be enumerated now; stranded shroom bank balance has no public handler and no verified exit.

## 11. Evidence index

- `evidence/live_state_fresh.json` — fresh pin 198202797 block header/hash/time, contract info, code hash, bank balances, DOJO queries, order records/statuses, CW20 orders, bank/order reconciliation.
- `evidence/raw_block_198202797.json`, `raw_code_1082_meta.json`, `raw_contract_info.json`, `raw_bank_balances.json`, `raw_contract_state.json`, `raw_dojo_queries.json`, `raw_dojo_contract_info.json`, `parsed_state_summary.json` — raw reads.
- `evidence/related_contracts_live.json` — router/staking/vesting/sale balances + code ids at pin.
- `evidence/wasm_harness_replay.log`, `evidence/limit_phantom_cw20_demo_fresh.log`, `evidence/wasm_sha256_fresh.txt` — fresh cosmwasm-vm replay against deployed wasm hashes (positive control, auth/fuzz, phantom demo, router/staking/vesting/sale).
- `evidence/calculations.json`, `evidence/prices.json`, `evidence/dojo_dex_check.json`, `evidence/bridge_and_node_config.json` — arithmetic, live prices, no DOJO exit pair, min gas price/Peggy config.
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` output (NO LIVE CW20 ESCROW, no key, no broadcast).
- `evidence/UNVERIFIED.md` — exact blockers: DOJO live price/no exit, future unsolicited CW20 inflows, stranded shroom bank balance, Peggy live quote.
