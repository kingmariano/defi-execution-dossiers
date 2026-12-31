# EX-247 — Xyra Labs Aggregator (KanaDiamond) — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:33:33Z / Polygon block 99928318 (hash `0xf994dc03e4492b86e701ca3f1e0584a8c6ba79ff979dda2a7fdeb9e68d651227`)
**Dossier:** `extractables/executable_now/EX-247-xyra-labs-aggregator-permit2-batch-swap-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The stale unguarded facet is still live: selector `0xf5d29362` on KanaDiamond `0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c` still maps to `0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf` (4,152 B diamond / 7,808 B facet, hashes unchanged at Polygon block 99,928,318), and a fresh fork replay of the 2026-12-20 exploit tx passes (129 transfers from 114 victims, ~$181 already extracted). **But at the fresh pin there is $0 realizable value left:** all 1,548 direct `(token, owner)` approval pairs to the diamond now have either zero balance or zero allowance except one pair — owner `0x3f80...` with 89,000 BLCK balance and 100,000 BLCK allowance — and **BLCK.transferFrom from that owner reverts because token `stor10[owner]=0`** (whitelist guard; live eth_call and fork proof). Even if bypassed, the only QuickSwap BLCK/WMATIC pool holds 18.4065 WMATIC and quote for 89,000 BLCK is 18.4065 WMATIC = **$0.998 gross < $5**. No new approvals occurred after the exploit block; the sibling permissionless Executor `0x26b5810f...` has zero live allowances and zero token/native balances. **NO-GO: live extractable = $0, blocked by token whitelist, hypothetical exit <$1.**

## 1. Dossier re-derivation against live state

- Protocol/chain: Xyra Labs / Kana Labs Aggregator, Polygon chain id 137. Diamond `0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c`, code 4,152 B, keccak `0xb0510167de9b607168264487e958c60421b51dda4187ddbebec1e235c5a9b040`. Stale facet `0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf`, code 7,808 B, keccak `0xb0efb7108b87f6f3eafdff420c8290da599be1b2bb2de4c2a94385bea3a5ffbe`. Owner `0x01E6c37a730be3557CFF6079f59c6Fcf9274b3ba`; diamond WPOL dust `1,464,015,115,691 wei`.
- Live state at fresh pin 99,928,318 (`2026-12-30T02:33:33Z`): `facetAddress(0xf5d29362)` = `0x...3bddfe817b98c35c26376dcb1c1e3517b9e955cf` (still stale facet); diamond/facet code sizes and hashes unchanged; owner unchanged. Raw `evidence/live_polygon_state_99928318.json`.
- Bug path in deployed facet: facet selector `0xf5d29362` accepts caller-supplied PermitSingle/signature (only caller's 1 WPOL to Permit2/diamond) then iterates caller-supplied `LibSwap.SwapData[]` without the `LibAllowList` check. `LibSwap.swap` checks only `callTo` has code, `fromAmount != 0`, and diamond `balanceOf(sendingAssetId) >= fromAmount`, then calls `callTo.call(callData)`. With `callTo` = victim token, `sendingAssetId` = diamond-dust WPOL (>=1), `receivingAssetId` arbitrary, `fromAmount=1`, `requiresDeposit=false`, `callData = transferFrom(victim, attacker, amount)`, the diamond itself calls victim token `transferFrom` and spends victim's standing allowance. No victim signature needed; Permit2 permit is only for attacker's dust.
- Historical exploit re-verified from scratch: tx `0x12c38f19bdb005a2cde736e64fb091806cd5940286692c4c1f8850344413dfdc`, block 99,378,015, status `0x1`, gasUsed 5,062,267, effectiveGasPrice 280 gwei, 382 logs, 129 Transfer logs to attacker `0xC084E9dB...`, 114 unique victims, 16 unique tokens. Fork replay at block 99,378,014 PASS (`evidence/fork_historical_replay_99378014.log`; raw receipt `evidence/raw_historical_receipt.json`).
- Fresh-state scan: all 7,261 Approval logs with spender = diamond across full Polygon history were fetched from Etherscan v2; 1,548 unique `(token, owner)` pairs evaluated live at block 99,928,318 for `balanceOf(owner)` and `allowance(owner, diamond)`:
  - **1 pair with both > 0:** BLCK token `0xb986A63DBB567E2DBB97436ae917cEaB4C50407c`, owner `0x3f80A4947a59406501D0e4216b9D1539DBE38fAd`, balance `89,000e18`, allowance `100,000e18`.
  - 250 pairs with allowance>0 but balance=0; 462 pairs with balance>0 but allowance=0.
  - **0 approvals after exploit block 99,378,015** in the entire log set.
- Attempted live path at fresh pin: built calldata from historical head + one SwapData entry targeting BLCK owner, signed valid Permit2 permit for a fresh EOA, pranked diamond call -> **reverts at BLCK.transferFrom**. Direct eth_call from diamond to BLCK `transferFrom(owner, attacker, 89,000e18)` reverts (empty data). BLCK decompiled code (`evidence/blck_token_decompile.txt`) shows `transferFrom` requires `bool(stor10[address(from)]) == 1`; `evidence/live_polygon_state_99928318.json` records `stor10[owner]` at slot `0xf235b0c1...6aac` = **0**. `addAllow(holder,bool)` requires caller `0x1f490e99657cd08a058c6bb6cd81dd38f59e0e7a` (not diamond/attacker). Fork test `test_direct_transferFrom_from_diamond_reverts` and `test_fresh_blck_drain_reverts` both PASS (`evidence/fork_xyra_fresh_99928318.log`; test `evidence/fork_XyraFreshTest.t.sol`).
- Difference table:

| Item | Dossier (block 99,807,853 / exploit 99,378,015) | Live (block 99,928,318) | Difference |
|---|---|---|---|
| Diamond/facet mapping | selector `f5d29362` -> `0x3bdd...`, 4152/7808 B | identical; owner `0x01E6...` | bug path still live |
| Historical exploit | 129 transfers / 114 victims / 16 tokens / ~$181 | receipt confirmed: 129/114/16, block 99,378,015, gas 5,062,267, fork replay PASS | confirmed; already extracted 2026-12-20 |
| Remaining approvals | not quantified; says further sweeps permissionless | all 1,548 pairs scanned at fresh pin: 1,547 unusable; sole remaining pair is 89,000 BLCK but **transferFrom reverts (`stor10[owner]=0`)**; 0 approvals since exploit | dossier's residual claim is misleading: live usable value $0 |
| Hypothetical BLCK exit | not analyzed | only QuickSwap pair `0xe4b60C0D...` has 18.406545694475351850 WMATIC / 0.000000509562305883 BLCK; quote 89,000 BLCK -> 18.406545694369649 WMATIC (~$0.998) gross | max possible gross <$1, below $5 and not realizable |
| Executor sibling | permissionless, no allowlist, no common balances | 24 unique approval pairs across Polygon/Arbitrum/Ethereum all allowance 0 at pins; Executor token/native balances 0; nonzero user balances have allowance 0 | no extractable value via sibling |

## 2. Cross-chain funding and repatriation (ETH treasury)

- ETH → Polygon: **Across V3** SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`; live quote `eth_to_polygon_0.01` (0.01 WETH) relayFeeTotal `0.000003628419966755 WETH` (~$0.0056), ~2s, `isAmountTooLow=false`. Output is bridged WETH on Polygon `0x7ceB23fD...f619`; to get gas POL swap WETH->POL on QuickSwap/Uniswap or use Relay/LiFi native route. Fallback: Polygon PoS canonical bridge, Relay, CEX.
- Polygon → ETH: profit asset path if value existed: BLCK -> WMATIC (QuickSwap), unwrap to POL, swap POL->WETH/USDC, then **Across** Polygon SpokePool `0x9295ee1d...f096` -> Ethereum SpokePool `0x5c7BCd6E...35C5` WETH route; live quote `polygon_to_eth_weth_0.005` (0.005 WETH) relayFeeTotal `0.000010475450455255 WETH` (~$0.0162), ~6s, `isAmountTooLow=false`. Fallback: canonical PoS bridge (~30 min–hours), Relay/LiFi, CEX. For the ~$1 hypothetical BLCK value, gas+swap+bridge fees (~$0.02+) and fine slippage leave <$1, and no funds can be bridged below minimum/economic size.
- Gas-token acquisition: need POL on Polygon. Bridge ETH/WETH via Across then swap WETH->POL (QuickSwap/Uniswap, ~0.3% pool fee) or use Relay/LiFi/CEX to receive native POL. With no realizable profit, only ~$0.003 gas is needed for a demo attempt.
- Net repatriated value: $0 (no extractable assets).

## 3. Private mempool / front-running

- Polygon PoS has a public pending-transaction mempool and **no Flashbots Protect deployment** (mainnet Ethereum only). No canonical builder bundle API on Polygon; available private routes are a trusted/own node or provider private-tx relay such as bloXroute Protect Polygon (availability/credentials UNVERIFIED). Mitigation: preflight, single atomic diamond call, keep transaction private/unbroadcast when no value.
- Copycat/front-run analysis: selector `0xf5d29362` + `transferFrom(victim, attacker, amount)` is fully visible in pending calldata; any searcher can copy/replace and redirect the stolen tokens to themselves. For any live victim allowance this is trivially stealable by copycats, and the historical attacker appears to have done such a sweep. For current state, the single remaining allowance path reverts at token level, so there is nothing for copycats to steal; if a future allowance/whitelist changes, front-running risk is H and must use private ordering.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** not applicable / unnecessary. The exploit requires no upfront token or principal; it spends the victim's existing allowance, and the diamond's `sendingAssetId` balance check is satisfied by existing WPOL dust (`1,464,015,115,691 wei` in diamond). Gas only ~300k * 275 gwei = 0.0825 POL (~$0.0045). Capital is dust << $500. A flashloan of BLCK would not help: BLCK is not the victim-allowance path, and there is no BLCK lender liquidity (QuickSwap pair reserve only 0.000000509562305883 BLCK; no Aave/Balancer BLCK market verified/likely; borrowing impossible at needed 89,000 scale). No lender/fee/repayment needed.
- **Hypothesis 2 — acquisition-only flashloan:** not applicable; no token acquisition is needed to call the facet (attacker only needs a fresh EOA and ~$0.003 gas; Permit2 permit is for 1 unit of attacker's own WPOL, and facet's Permit2 permit does not require attacker WPOL transfer—permit call succeeds with allowance signature; historical exploit used this exact design). Attacker can hold 1 wei WPOL if needed, cost dust; no flashloan.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is required or useful; the only pool is a one-sided BLCK/WMATIC QuickSwap pair with 18.4 WMATIC and dust BLCK; borrowing it does not unlock the whitelisted victim balance.
- **Hypothesis 4 — flashloan + collateralized loop:** not applicable; no collateral/position/yield loop; the path is a one-shot allowance sweep and transferFrom reverts, so loop cannot start.
- **Hypothesis 5 — cross-chain/non-atomic substitute:** not applicable; the call is atomic on Polygon; no cross-chain state or victim signature is needed. Non-atomic substitute cannot bypass BLCK `stor10[from]==1`; acquiring BLCK via QuickSwap does not change `stor10[owner]` (whitelist set only by `0x1f490e...`).
- **Final determination:** **unnecessary** — capital is dust (gas only ~$0.0045 << $500), exploit borrows nothing from lenders; flashloan cannot change token whitelist block. `flashloan_feasible=false`, `flashloan_provider="none needed (gas-only, principal $0)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum capital: gas only. Historical exploit used 5,062,267 gas * 280 gwei = 1.417 POL (~$0.0769 at POL $0.05424); a single-target call at fresh pin ~300k gas * 275 gwei = 0.0825 POL (~$0.0045); plus optional 1 wei WPOL dust (attacker can hold). Fits $500 easily. Bridging from Ethereum adds fixed fees ≥$0.0056 (Across 0.01 WETH) and minimum sizes, which would dominate gas.
- Loopability: **not loopable** at current state because sole remaining candidate reverts; even in hypothetical world with token whitelist open, there is only one pair (89,000 BLCK) and its entire QuickSwap WMATIC reserve is 18.4065 WMATIC (~$0.998 gross, ~$0.994 after gas) — below $5; no repeatable stream/epoch/reward and no other approvals. `loops=0`. Binding constraint: no live usable allowances; token whitelist; exit pool depth; no time accrual. Cumulative profit curve max ~$0.994 total if two blockers vanished, never reaches $5. `maturity_days=0`, `maturity_date=""`.
- No lock, no capital >$500; if a live path existed it would be <$5 gross, so NO-GO not maturity_gated/capital_gated.

## 6. Maximum profit and siblings

- Live max extractable: **$0** (remaining allowance path reverts). Historical extraction already occurred: ~$180.99 priced at block (129 transfers, 114 victims, 16 tokens; dossier estimate ~$181; receipt confirms counts/status). Not available now.
- Hypothetical upper bound if BLCK whitelist were open and pool could be drained: 89,000 BLCK -> 18.406545694369649 WMATIC (quoted via QuickSwap router at pin) = **$0.99845** gross; less ~$0.0045 gas = ~$0.994 net, still <$5 and only by draining one-sided pair almost entirely (reserve WMATIC 18.406545694475351850; BLCK in pair 0.000000509562305883).
- Sibling table (fresh live reads; `evidence/executor_sibling_scan.json`, `evidence/live_polygon_state_99928318.json`):

| Target | Chain | Address | TVL/liquidity / allowances at pin | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| KanaDiamond facet `f5d29362` | Polygon | `0xA1BB807f...3fb25c` -> `0x3bddfe81...955cf` | 1,548 pairs scanned; 1 remaining BLCK pair 89,000 BLCK / 100,000 allow; transferFrom blocked; 0 approvals after exploit | $0 (hypothetical $0.998 <$5) | live bug, blocked; fork tests PASS |
| Executor (periphery) | Polygon | `0x26b5810f...ee3876` | 10 unique approval pairs; all allowances 0 at block 99,928,318; Executor balances 0 | $0 | permissionless but no allowances/balances; raw scan |
| Executor | Arbitrum | `0x26b5810f...ee3876` | 12 unique pairs; all allowances 0 at block 537,921,487; balances 0 | $0 | raw scan |
| Executor | Ethereum | `0x26b5810f...ee3876` | 2 pairs; allowances 0 at block 26,740,164; balances 0 | $0 | raw scan |
| StargateReceiver | Arbitrum/Polygon | `0xd1eff191...0af20b` | small stranded USDC/ARB/ETH noted in dossier; public `swapAndCompleteBridgeTokens` requires `allowance(msg.sender, receiver)`, not victim; no permissionless path verified | $0 | not exploited; UNVERIFIED secondary (owner-only pullToken) |
| Other active no-allowlist facets (Base Wormhole `0x18227e6a...`, Base Stargate `0x81d2c190...`, Arb/Poly `0x30e37594...`/`0x63166ab9...`) | Base/Arb/Poly | see dossier | same diamond token allowances already drained; they spend the same diamond approvals; no new allowances at pin (Poly scan; other chains not re-scanned exhaustively) | $0 expected | sibling risk flagged; no distinct value found |
- Overlaps/dupes: grep of all 416 `pocs/INDEX.csv` rows and 223 prior EX reports finds only EX-247 for Xyra/Kana (`0xA1BB807f...`, `0x3bddfe81...`, selector `f5d29362`); no other EX target overlaps. Not a duplicate GO.

## 7. Timing, locks and maturity

- No time lock, epoch, oracle, report, keeper, or victim action gate; execution is permissionless at any block while selector remains mapped. Next gate: none; only owner `diamondCut` can remove selector (owner EOA can fix at any time — risk to any future allowance).
- Locks >24h: none (`maturity_days=0`, `maturity_date=""`). No way to manufacture an unblocked token flag: BLCK `addAllow` requires caller `0x1f490e99657cd08a058c6bb6cd81dd38f59e0e7a`; not attacker-controllable. No secondary market for the 89,000 BLCK with meaningful depth (single pair holds 18.4 WMATIC and dust BLCK).
- Calendar: T0 now → permissionless call/attempt reverts at transferFrom (no state change); no maturity/exit; historical exploit already completed 2026-12-20 13:15:47 UTC. To become viable, either owner/whitelist changes (`stor10[owner]=1`) or a new >$5 victim allowance/balance appears; even then exit depth caps at ~$1 for BLCK. None are live.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (facet/stale code, diamond owner upgrade/remove selector) | M (owner can cut anytime; selector live now) | H (kills path) | Preflight mapping/code sizes/owner; fork tests; no broadcast in current state | Owner single EOA can fix; path already unusable |
| Market (BLCK has no real exit; one-sided pair 18.4 WMATIC / 0.0000005 BLCK) | H | H | Live pool reserves/quote; do not value at oracle/NAV; realizable value $0 | Max hypothetical gross $0.998 <$5 |
| Execution (RPC/revert/gas/nonce/Permit2 signature) | M | L | Dry-run default, preflight, atomic diamond call; script aborts on stor10 owner !=1 | Gas loss ~$0.003–0.005 if attempted |
| MEV/front-running (public calldata, copycats) | H if live allowance | H | Private/trusted RPC or own node; atomic single tx; currently no live value so no theft | Any future allowance could be stolen by copycats; use private ordering |
| Bridge (Across fixed fee/minimum, canonical delay, wrapped asset) | M | M | Live Across quotes (ETH->Polygon 0.01 WETH fee ~$0.0056, 2s; Polygon->ETH WETH 0.005 fee ~$0.0162, 6s); fallback canonical/Relay/CEX | Fixed fees > any $1 hypothetical gain; $0 now |
| Regulatory/legal (draining user approvals, sanctions/KYC) | M | H | This package is read-only/NO-GO; do not execute; user jurisdictional review required | Legal/ethical risk dominates any marginal value |
| Counterparty/admin (single owner EOA `0x01E6...` controls diamond/facets) | M | H | Treat owner as trust boundary; selector can be removed anytime | No privilege available to attacker |
| Token behavior (BLCK custom whitelist `stor10`, `addAllow` restricted) | H (confirmed blocked) | H | Live stor10[owner]=0 and eth_call/fork revert proof; do not assume ERC20 default | Decisive blocker |

- Worst-case loss: gas for a failed attempt ~300k * 275 gwei = 0.0825 POL (~$0.0045), plus bridge funding fixed fees if coming from Ethereum (~$0.006+ and slippage). Historical exploit gas was 1.417 POL (~$0.077). Locked/collateral exposure $0; no approvals needed from attacker. Worst-case downside is ~$0.01–$0.10, not large, but upside is $0.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/XyraDrainDemo.s.sol`, `broadcast/prefix_f5d29362.hex`, `broadcast/tx_unsigned.json`; evidence in §11.
- Commands: `cd broadcast && export RPC_URL=... && bash run.sh` (dry-run default; sends nothing). Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX247_NO_GO` and `PRIVATE_KEY` env via `bash submit.sh`; script additionally requires on-chain `stor10[owner]==1` and sufficient balance/allowance, so it **aborts at current state**.
- Preflight checks (run.sh and script): chain id 137; diamond code size 4,152; facet code size 7,808; `facetAddress(0xf5d29362)==0x3bddfe81...`; owner `0x01E6...`; BLCK owner balance/allowance and `stor10[owner]` storage read. Expected dry-run output: preflight line + `stor10[owner]=0x...0` + `EX-247 NO-GO...`; no tx sent. Evidence: `evidence/broadcast_dryrun.log`.
- Private-mempool submission command: none executable for NO-GO; if state changes, use trusted/private RPC/own node or bloXroute Protect Polygon (unverified) rather than public mempool; script supports `--broadcast` only after guards pass.
- Rollback/exit plan: diamond call atomic; revert leaves no state/Permit2 nonce consumed. If a future state passed guard, tokens land at broadcaster EOA, script approves QuickSwap and swaps BLCK->WMATIC; unwrap/swap/bridge back to ETH via Across/fallback; no positions to unwind on revert.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The exploit class is real and still permissionlessly reachable on the stale facet (fresh historical fork PASS; selector still mapped at block 99,928,318), and the dossier's historical drain (~$181 on 2026-12-20) is confirmed. However, **live extractable value at the fresh pin is $0**: exhaustive 1,548-pair approval/balance scan finds one remaining pair (owner `0x3f80...`, 89,000 BLCK, 100,000 BLCK allowance), and BLCK.transferFrom reverts because token whitelist `stor10[owner]=0` (decompiled guard + eth_call + fork revert). Second independent blocker: even if open, the only QuickSwap pair has 18.4065 WMATIC / 0.0000005 BLCK and 89,000 BLCK quotes to 18.4065 WMATIC = **$0.998 gross < $5**; the sibling Executor has zero live allowances/balances. No repeatable stream, lock, or permissionless trigger exists. What would change verdict: new victim allowances above ~$5 with real exit liquidity or token whitelist + deeper BLCK market (or another sibling facet with own approvals); re-verify live. Residual caveats: other chains' facets/Receivers not exhaustively re-scanned (Base BSC APIs unavailable on free tier; polygon/arbitrum/ethereum Executor scanned) and dossier's Stranded receiver balance secondary is UNVERIFIED; no effect on this Polygon stale-facet NO-GO.

## 11. Evidence index

- `evidence/live_polygon_state_99928318.json` — pinned block/hash/time, code sizes/hashes, facet mapping, owner, diamond WPOL dust, BLCK balance/allowance/stor10, transferFrom revert, QuickSwap reserves/quote, historical receipt summary, approval counts.
- `evidence/approval_scan_nonzero_99928318.json` — all pairs with nonzero balance/allowance (713 rows) and counts from 1,548-pair live scan.
- `evidence/executor_sibling_scan.json` — Executor approvals scan across Polygon/Arbitrum/Ethereum with all allowances 0 and balances 0.
- `evidence/fork_historical_replay_99378014.log` + `evidence/raw_historical_receipt.json` — fresh replay PASS at block 99,378,014 and raw receipt (129/114/16).
- `evidence/fork_xyra_fresh_99928318.log` + `evidence/fork_XyraFreshTest.t.sol` + `evidence/prefix_f5d29362.hex` — 3 fresh tests PASS at block 99,928,318 (state/quote, diamond call reverts, direct transferFrom reverts).
- `evidence/blck_token_decompile.txt` — BLCK decompiled code showing `stor10[from]==1` guard in transferFrom and restricted `addAllow`.
- `evidence/calculations.json` — historical gas/value, scan counts, hypothetical quote/gross/net, max realizable $0, min capital, flashloan note.
- `evidence/bridge_quotes.json` — live Across quotes ETH->Polygon and Polygon->ETH WETH.
- `evidence/broadcast_dryrun.log` — default dry-run output (no tx sent).
- `evidence/reconciliation.json` — dossier vs live differences.
- UNVERIFIED: Base/BSC/Avalanche allowance scans not run (Etherscan free-tier chain restriction) for additional facet siblings/Receivers; flagged in §6, no evidence of additional live value; StargateReceiver stranded balances owner-gated per dossier not independently exploited.
