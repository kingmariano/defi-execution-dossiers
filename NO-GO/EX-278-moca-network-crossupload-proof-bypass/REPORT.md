# EX-278 — Moca Network — Moca Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:48:32Z / Moca Chain block **39467530**
**Dossier:** `extractables/conditional/EX-278-moca-network-crossupload-proof-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Live `UniversalVerifier` proxy `0xf409D1b4951332eb8AEd487bC0e1cEba8D016a21` (impl `0x337A00B1...`, codehash unchanged `0x48535655...`) still inherits a public `crossUploadStatus(address,uint64)` with **no access control**, and the guarded `crossChainUpdateStatus` wrapper reverts for unprivileged callers. At fresh pin **39467530** all 19 live requests are enabled/owned by `0x9eA05E...`; a fresh fork proves any EOA can forge `isProofVerified=true` in one 121–123k gas call (estimated 122,756). **But direct realizable USD value is $0**: all 410 verified Moca Chain contracts were scanned and only `UniversalVerifier`/`VerifierLib` reference the proof-status API; the 3 `PaymentsController` contracts have `TOTAL_CLAIMED_VERIFICATION_FEES=0`, `TOTAL_PROTOCOL_FEES_UNCLAIMED=0`, `TOTAL_VOTING_FEES_UNCLAIMED=0`; UV has only 35 admin transactions and zero `VCCrossChainPackage` events; AIR credential-fee and verifier-incentive endpoints are retired (410/404). There is no observable on-chain exit or permissionless payout for forged credential status; realization depends entirely on an off-chain relying application honoring it (identity/KYC fraud/legal risk). Verdict **NO-GO / no_go**; attack gas is $0.00000053 on Moca, min capital from ETH treasury ~$1.28 via Base→Moca LayerZero/OFT (1 MOCA quote 0.000818658 ETH fee) — fits $500 but there is nothing to withdraw.

## 1. Dossier re-derivation against live state

### 1.1 Code, pin, and state

| Item | Dossier / pin 39250000 | Fresh live pin **39467530** | Difference |
|---|---|---|---|
| Chain | Moca Chain EVM chainId 2288 (Cosmos `moca_2288-1`) | chainId 2288; block **39467530**, hash `0xab3b8ef1b941f1edc69605c93549d19a75042541a5cdf2c4fd8dd03ebb10cd3c`, ts `1798598912` = 2026-12-30T02:48:32Z, gasLimit 60M, baseFee **1 gwei** | +217,530 blocks |
| Dossier block | 39250000, hash `0x9299ed7f...`, ts 1798418832 = 2026-12-28T00:47:12Z | — | reconciled |
| UniversalVerifier proxy `0xf409D1b4951332eb8AEd487bC0e1cEba8D016a21` | 1,338 bytes, codehash `0x793726...`, impl slot `0x337A...` | same 1,338 bytes; **same codehash `0x793726f71f0c6cf8667068f88acffb5e5d56eb0b13c81e6d3b65b9e5d99b7850`**; impl slot `0x337A00B1B3e6C73B434303DcF5483e102d044CdD` | unchanged |
| UniversalVerifier impl `0x337A00B1...` | 19,254 bytes, codehash `0x48535655...` | 19,254 bytes; **same codehash `0x48535655c45b38ff56034ee8099eeaa1ba3509acc89c8a5550e32222261a189b`** (dossier pin identical) | unchanged |
| State proxy `0xbaBF424E...` | `0x3013c289...` | same address in `getStateAddress()` at pin | unchanged |
| Owner | `0x195A190FCd48e939F0E33A68eDDE28b4269000a2` | same; pendingOwner 0 | unchanged |
| Requests | 19, all enabled, owner `0x9eA05E1447889cF23E20e8306F3A8F481D2F0761` | 19, all `requestIdExists=true`, all `isZKPRequestEnabled=true`, all owner `0x9eA05E...`, validators whitelisted (`0x177F...`, `0x78B71c...`) | unchanged |
| Legacy UV `0xFc04E091...` | uninitialized owner 0, 0 requests | owner `0x0`, `getZKPRequestsCount()=0` | unchanged; no value/no requests |
| MocaNativeAdapter active `0xF944e35f...` | 8,874,320,025.758094 MOCA; lockedTokens 8.888B MOCA | native balance `8874320025758094000000000000` wei = **8,874,320,025.758094 MOCA**; lockedTokens `8888888888000000000000000000` | unchanged |
| Gas/estimate | `cast estimate crossUploadStatus(address,uint64)` 122,756; base fee 1 gwei | `eth_estimateGas` from attacker = **`0x1df84` = 122,756**; baseFee 1 gwei; fork gas 121,314 | unchanged |

Raw RPC block header, code at fresh/dossier pin, 19 request reads, and all `eth_call` results are in `evidence/live_state_pin.json`.

### 1.2 Bug path in deployed code

`ZKPVerifierBase.crossUploadStatus(address userAddress, uint64 requestId)` is `public` and calls `writeProofResultsV3(userAddress, requestId, signals)` with an empty signals array, writing `_proofs[userAddress][requestId].isVerified = true`, `validatorVersion = "default"`, `blockNumber = block.number`, `blockTimestamp = block.timestamp` without checking request existence, enabled state, validator whitelist, or any proof. `UniversalVerifier` does not override it with access control; its own `crossChainUpdateStatus(address,uint64)` has `onlyRole(OPERATOR_ROLE)` and merely calls the public base function. At pin: attacker `0x...bEEF` has `isProofVerified=false` and `hasRole(OPERATOR_ROLE)=false`; `eth_call` of `crossUploadStatus` from the attacker returns `0x` (success) and `eth_estimateGas` returns 122,756; the guarded `crossChainUpdateStatus` call returns AccessControl unauthorized (`0xe2517d3f...`). Secondary issue `UniversalVerifier.emitCrossChainEvent(uint64,address,uint32,uint32)` is also public and emits arbitrary `VCCrossChainPackage(srcChainId,chainId,11,seq,abi.encode(CrossData(requestId,userAddr)))` without proof/role (fork test confirms).

Fresh fork at pin 39467530 (`evidence/fork_test.log`, `MocaFork.t.sol`): 1/1 PASS. Before: attacker unverified/no operator. Guarded `crossChainUpdateStatus` reverts. Public `crossUploadStatus(ATT, RID)` succeeds (121,314 fork gas) and `isProofVerified=true`, `getProofStatus=(true,"default",39467530,1798598912)`. Arbitrary victim + nonexistent requestId `0xDEADBEEF` makes `getProofStatus(...).isVerified=true` (though `isProofVerified` reverts for nonexistent requests). `emitCrossChainEvent(123456,VICTIM,1,30404)` emits `VCCrossChainPackage` topic `0x2f479613...`.

### 1.3 Reconciliation vs dossier

| Dossier claim | Live observation at block 39467530 | Difference / meaning |
|---|---|---|
| Pin 39250000 | pin 39467530; code hashes same | live state unchanged |
| 19 requests enabled, owner `0x9eA0...`, validators whitelisted | verified all 19 via `requestIdExists`, `isZKPRequestEnabled`, `getRequestOwner`; both validators whitelisted | matches |
| Direct USD at pin 0; scan of 243 custom-named verified contracts found no consumer | expanded scan of **all 410 verified** contracts sources + deployed bytecode patterns (selectors `49555fb1`, `8c1da2c9`, `b1eeab4f`, UV address) found only UV proxy/impl, legacy UV, VerifierLib; no reward/vault/points consumer | confirmed, stronger |
| "409 verified Moca contracts; 617 of 1,447 total contracts unverified" | Blockscout live counters: **410 verified**, **1,447 total => 1,037 unverified**; 410 verified list saved | dossier arithmetic/description off (617 unsupported); unverified limitation recorded |
| "direct USD = 0; realization via relying identity applications/off-chain credential gates" | docs show credential-fee/verifier-incentive endpoints **retired** ("Credential fees were already disabled in production... 410. Other retired credential fee and verifier incentive endpoints return 404"); PaymentsControllers all 0 fees/totals; UV has 0 `VCCrossChainPackage` events | off-chain realization even weaker; direct $0 verified |
| Private macro "single unprivileged call, gate none" | confirmed; 122,756 gas; 0 value transfer | bug real; NO-GO economic |
| `gas estimate 122,756` | live estimate 122,756; fork 121,314 | matches |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Moca Chain (gas token MOCA):** Moca Chain uses native MOCA as gas; docs (`https://docs.air3.com/technicals/mocachain/how-to-get-moca`) say bridge MOCA from Ethereum or Base using Stargate (LayerZero), fee paid in source gas token (ETH on Ethereum/Base), arrives a few minutes, daily limits reset 00:00 UTC. Exact live route at pin: buy/hold MOCA, approve Base MocaOFT **`0x2B11834Ed1FeAEd4b4b3a86A6F571315E25A884D`** (Ethereum MocaTokenAdapter same address), `send` to Moca Chain EID **30404** peer MocaNativeAdapter **`0xF944e35f95E819E752f3cCB5Faf40957d311e8c5`**. Live `quoteSend` for **1 MOCA** to EID 30404 returned nativeFee **818,658,252,943,954 wei = 0.000818658 ETH (~$1.2607)**, lzTokenFee 0. Plus 1 MOCA cost ~$0.00433 (CoinGecko `mocaverse` $0.00433349) and Base gas ~$0.01; total min capital ~**$1.28**. Min amount/limit live quote accepted 1 MOCA; daily limits may reduce max transfer; fallback: CEX MOCA withdrawal to Moca Chain or Stargate UI (same OFT adapter).
- **Moca Chain → ETH/MOCA exit:** MocaNativeAdapter `0xF944...` `quoteSend` to Base EID **30184** peer `0x2B11834...`: for 0.1 MOCA nativeFee **281,743,278,683,007,983,816 wei = 281.74 MOCA (~$1.220)** paid in MOCA (destination gas/return fee); quote to Ethereum EID 30101 maps to same peer `0x2B118...` (note LayerZero peer configured for both 30184 and 30101). Fallback: bridge MOCA back via Stargate/LayerZero to Base then swap MOCA→WETH/ETH on Base DEX or sell on CEX. For this NO-GO there is no profit asset to repatriate: the output is forged non-token credential status, not a transferable asset; no DEX/marketplace quotes exist for it.
- **Gas acquisition conclusion:** attack needs only 0.000122756 MOCA (~$0.00000053) of gas; bridging even small MOCA costs ~$1.26 in LayerZero fee, dwarfing the state-write cost, and yields $0 return. If the wallet already holds MOCA dust, execution costs $0.00000053; from ETH treasury min capital $1.28. Fits $500 but uneconomic.

## 3. Private mempool / front-running

Moca Chain is a Cosmos/EVM L1 (CometBFT consensus, ~1s/0.83s blocks per docs/observed scan). There is **no known public Flashbots-style MEV relay or private mempool endpoint** on Moca Chain; transactions are broadcast to RPC validators (`https://rpc.mocachain.org` / `https://moca.drpc.org`) and ordered by CometBFT mempool. Mitigation: submit the single atomic `crossUploadStatus` tx directly through a trusted/own RPC; state write is idempotent and has no transferable value, so front-running only produces an equivalent forged status for another address (not stealable). Copycat sees only a public call that writes proof status; there is no on-chain payout to steal. Front-running risk is immaterial for direct value; if an off-chain consumer existed, ordering/identity fraud risk would need separate analysis.

## 4. Flashloan feasibility (all hypotheses tested with numbers)

Required asset is only Moca gas dust for the state write; there is no principal, token, LP, or collateral needed. Gas = 122,756 × 1 gwei = 122,756,000,000,000 wei = 0.000122756 MOCA = **$0.00000053** at $0.00433349. There is no lending venue on Moca Chain among the 410 verified contracts (name/source scan: aave 0, balancer 0, uniswap 0, compound 0, morpho 0, euler 0, lend 0, pool 0; only SwapFacility/Arkada vaults unrelated). Therefore:

1. **Atomic flashloan of required asset:** Not feasible on Moca Chain (no Aave/Balancer/Uniswap/Morpho/Euler/chain-native lender found); also **unnecessary** because required gas is $0.00000053 and not borrowed principal. Even if a lender existed, flashloan fee + wrapper gas would exceed the $0.00000053 gas cost and there is no $ repayment source because the call yields $0.
2. **Acquisition-only flashloan:** Not applicable — no token/position acquisition; the exploit only needs native MOCA gas dust; no recipient asset changes hands. Funding via $1.26 LayerZero bridge is the only acquisition cost, not financeable/needed as a loan because there is $0 revenue.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP token, receipt, or PT represents forged credential status; UV has no share/liquidity token; no DEX pair for "verified status".
4. **Flashloan + collateralized loop:** Not applicable — no lending market on Moca Chain and no productive collateral/loop; state status is not collateral.
5. **Cross-chain / non-atomic variant:** Bridging MOCA from Base/Ethereum via OFT is non-atomic (Stargate/LayerZero message, fee $1.26, few minutes, daily limit). Even if atomicity were possible, payout is $0 on Moca Chain; cross-chain only adds cost. No way to turn forged status into an enforceable on-chain claim across chains (no on-chain relayer consumer; zero VCCrossChainPackage events).
6. **Final determination:** **unnecessary (gas dust $0.00000053; no principal needed; no lender on chain)** and **impossible to profit** (no value asset to repay/borrow against). `flashloan_feasible=false`, provider `""`, fee `$0`.

## 5. Minimum capital and loopability

- **All-in minimum:** If MOCA dust is already on Moca Chain: gas 0.000122756 MOCA = **$0.00000053**. From Ethereum treasury: acquire/bridge ≥1 MOCA via Base MocaOFT (live quote fee 0.000818658 ETH = $1.2607 + 1 MOCA $0.00433 + Base gas ~$0.01) ≈ **$1.28**; plus bridge back if ever needed ~$1.22 (281.74 MOCA fee) — total round trip ~$2.50. Fits $500 with huge margin; capital is not the constraint.
- **Loopability / time-accrual:** **Not loopable** (`loopable=false`, `loops=0`, no epoch/stream/referral/compound mechanism). A forged proof status persists in storage for that (user, requestId); attacker can forge for any address/requestId at will, but each write yields no transferable reward and no on-chain consumer exists to pay per-verification. Repeatable state writes do not accumulate value; cumulative reward curve is $0 for all epochs/loops. No capital lock or maturity; can execute at any block; no time when cumulative net reaches $5 unless an external relying app pays. Not a maturity_gated stream because no permissionless payout exists and no known app obligation.
- **Stop condition:** do not execute; if a future on-chain consumer appears, re-evaluate with its payout/claim cap and gas/bridge economics.

## 6. Maximum profit and siblings

- **Maximum extractable value at current state = $0.** Forged status grants no token, no withdrawable balance, no fee claim (all PaymentsController fee totals 0; fees/verifier incentives retired), no DEX/LP exit ("credential status" has no observable market). All 410 verified contracts sources scanned; hits only UV proxy/impl/legacy + VerifierLib; no reward/vault/Points/Airdrop consumer references `isProofVerified`/`getProofStatus`/UV. UV transaction history 35 txs = 30 `setZKPRequest`, 3 `addValidatorToWhitelist`, 1 `transferOwnership`, 1 `acceptOwnership`; UV logs 46 = 19 request sets, 18 `ZKPResponseSubmitted`, ownership/roles/upgrade, zero `VCCrossChainPackage` — no relayer calls/events. Token/position liquidation: none. Therefore max profit $0.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| UniversalVerifier proxy (live) | Moca Chain 2288 | `0xf409...` → impl `0x337A...` | no token TVL; 19 requests | $0 directly; relies on off-chain app | live vulnerable; fork-tested; `live_state_pin.json` |
| Legacy UniversalVerifier | Moca Chain 2288 | `0xFc04E091...` | 0 requests; owner 0/uninitialized | $0 | no working requests; not a live duplicate target |
| VerifierLib | Moca Chain 2288 | `0x0f972e8c...` | library only | $0 | source library for proof storage; no custody |
| State proxy | Moca Chain 2288 | `0xbaBF...` → `0x3013...` | identity state, no token/reward APIs | $0 | no proof-status consumer discovered |
| PaymentsController ×3 | Moca Chain 2288 | `0x306ef...`, `0x7d3Fb...`, `0x01Da...` | native balance 0; totals 0; paused false, frozen 0 | $0 | `payments_controllers_pin.json`; no UV status check |
| Moca token/OFT adapters | Ethereum/Base/Moca | `0xF944...` (native adapter; 8,874,320,025.76 MOCA), Base `0x2B118...` | large bridge TVL, unrelated | $0 via this bug | no unprivileged drain found; not a sibling path for status forgery |
| Other chains | — | no Moca UniversalVerifier deployment found | — | $0 | Moca Chain-specific AIR contracts |

- **Duplicate/overlap:** `pocs/INDEX.csv` has only EX-278 for Moca Network; no existing report matches; legacy UV is same protocol code but no requests/value. Global overlap families EX-400/401 vs EX-51 and EX-371 vs EX-150 do not share contracts/chains with EX-278. No duplicate GO.
- **What caps total:** zero monetizable value/exit, not liquidity; if an off-chain relying app existed, its caps/KYC/allowlist are unobservable and not permissionless.

## 7. Timing, locks and maturity

- Gate: **none** — any EOA can call `crossUploadStatus` in any block; no victim signature/role/oracle/epoch. Can be atomic single tx; no lock or maturity (`maturity_days=0`, `maturity_date=""`).
- Dated calendar: T0 2026-12-30T02:48:32Z (pin) → 0.000122756 MOCA gas ready (if funded; $1.26 bridge from Base/ETH ~few minutes) → submit `crossUploadStatus(user,rid)` (~123k gas, 1 gwei next block) → forged status persists → no on-chain exit/repatriation event (value $0). If a future consumer appears, re-check at that block; no existing window to miss.
- No way/need to shorten lock; no investor maturity.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hidden consumer / unverified contract consumes status | L | M (if it pays) | Scanned all 410 verified sources; only UV/VerifierLib; no token/reward path; monitor new deployments/verified contracts; if found, reassess | 1,037 unverified contracts not individually source-scanned; no observable value flow/logs |
| Smart contract: owner upgrades/fixes public function | M | L (no profit anyway) | Owner is EOA `0x195A...`; upgrade can happen anytime; no funds at risk for us | Bug could be fixed; irrelevant to NO-GO |
| Market: off-chain AIR apps honor forged credential and pay rewards | L (unquantified) | H (legal/reputation) | No on-chain evidence/observable market; would require identity fraud; do not pursue | Off-chain partner enforcement/legal action; not permissionless |
| Execution: Moca RPC timeout/rate limit (observed 403 bursts) | M | L | Use alternate RPC `moca.drpc.org`/`rpc.mocachain.org`; atomic tx; gas dust | RPC availability; wasted $0.0000005 gas |
| MEV/front-run: another caller forges status first | L | L | No value to front-run; state write idempotent; direct RPC | none material |
| Bridge: LayerZero/Stargate delay or daily limit; $1.26 fee | M | L | Bridge only if funds needed; already-held MOCA dust avoids bridge; fallback CEX/stargate UI | Could lose ~$1.26 bridge fee + $0.004 token on failed bridge; no profit |
| Regulatory/legal: forging KYC/identity/credential verification status used to deceive apps or access gated services | M | H (civil/criminal/ToS) | Do not use; NO-GO; only reproducible audit proof of bug; disclose to Moca | Legal/regulatory risk dominates any off-chain attempt |
| Counterparty: AIR/Moca team disables/allowlists relying apps; reliance on operator private repo/maintainers | M | M | Only exploit target is public state write; no admin key/public action available | Off-chain apps can ignore status or require additional proofs |
| Token behavior: MOCA gas price/chain halt; Moca token price | L | L | Gas fixed 1 gwei observed; if chain halted no tx, no loss beyond time; MOCA price $0.00433 only affects $1.26 bridge | Chain availability/admin pause (PaymentsController pause irrelevant to UV); no token custody in exploit |

**Worst-case loss:** if funded from Moca dust, **$0.00000053** gas; if bridging from Ethereum/Base, round-trip bridge/token costs **~$2.50** (in $1.26 + out $1.22 + MOCA $0.004 + Base gas) plus gas, with $0 revenue. Legal/reputational exposure from actually using forged KYC/identity status is the dominant potential loss; do not execute for off-chain fraud. No principal locked.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/CrossUpload.s.sol`, `broadcast/unsigned_tx.json`. Guarded: default `./run.sh --dry-run` simulates via `forge script` without `--broadcast`; broadcast requires `PRIVATE_KEY` in env and `CONFIRM_BROADCAST=YES` via `./submit.sh`/`./run.sh --broadcast`; no keys/secrets in files. Exact commands:
```bash
cd execution-campaign/reports/EX-278-moca-network-crossupload-proof-bypass/broadcast
export RPC_URL=https://moca.drpc.org
./run.sh --dry-run        # simulation only
# broadcast (NO-GO financially; only for audit reproduction):
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=<from-env>   # never commit
./submit.sh
```
Script preflight reads `requestIdExists` and `isProofVerified`; calls `crossUploadStatus(TARGET_USER,REQUEST_ID)` (default target = sender; default requestId 1797564050861386345); postcondition `isProofVerified == true`. Expected output: Preflight event with existedBefore true / verifiedBefore false; postcondition true; gas ~122,756. Abort conditions: revert on call, postcondition false, wrong chain (script targets proxy on 2288; verify `cast chain-id --rpc-url "$RPC_URL" = 2288`). Simulation evidence: `evidence/fork_test.log`, `MocaFork.t.sol`, `fork_measurements.json`. Rollback/exit: state write is atomic; no token/value moved; there is no exit/repatriation of value. Private-mempool note: no private relay on Moca; direct RPC; atomic single tx; no value to front-run.

## 10. Verdict and reasoning

**NO-GO — `no_go`**, confidence **MEDIUM**. Decisive verified blockers: (1) forged `isProofVerified`/`getProofStatus` status has **no on-chain value-bearing consumer** among all 410 verified contracts, no reward/vault/points contract references UV, and UV has no `VCCrossChainPackage` events or relayer; (2) direct realizable USD = **$0** and no exit/market exists, so the attack cannot recover even $1.28 bridge capital or reach $5; (3) `PaymentsController` verification/protocol/voting fee totals are all 0 and AIR credential/verifier incentive endpoints are retired (410/404); (4) any value path requires an off-chain relying application to honor a forged KYC/identity credential — not permissionless, not verifiable here, and dominated by legal/regulatory risk. What would flip: a live on-chain contract with a callable, permissionless payout/claim gated by `isProofVerified`/`getProofStatus` (or a live cross-chain relayer consuming `VCCrossChainPackage`) with >$5 net of gas and $1.28+ bridge/entry cost, verified live and fork-tested. Dossier's bug is real but its `EXTRACTABLE / MEDIUM` label should be read as vulnerability-only; execution verdict is NO-GO.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw block header at pin 39467530 (`0xab3b8ef1...`, 2026-12-30T02:48:32Z), code hashes at fresh and dossier pin, impl slot, all 19 request state reads, owner/role/validator calls, crossUploadStatus `eth_call` success + `eth_estimateGas=122,756`, guarded `crossChainUpdateStatus` revert, legacy UV count 0, adapter balances.
- `evidence/payments_controllers_pin.json`, `uv_transactions.json` (35 admin txs), `uv_logs.json` (46 logs, zero VCCrossChainPackage), `verified_contracts_410.json`, `consumer_scan_hits.json`, `consumer_scan_summary.json`.
- `evidence/calculations.json` — gas math 122,756×1 gwei=$0.00000053, Moca price $0.00433349, LayerZero Base→Moca quote 0.000818658 ETH ($1.2607) for 1 MOCA, return quote 281.743 MOCA ($1.220), min capital $1.28, direct realizable $0.
- `evidence/external_quotes.json` — CoinGecko, LayerZero quoteSend, docs excerpts (Stargate bridge, gas token, retired fee/incentive endpoints).
- `evidence/fork_test.log`, `MocaFork.t.sol`, `fork_measurements.json` — fresh fork pin 39467530, 1/1 PASS (121,314 gas, forged status, guarded revert, emit event).
- `evidence/overlap_check.json`, `unverified.json`, `src/UniversalVerifier.sol`, `src/ZKPVerifierBase.sol`, `src/PaymentsController.sol`. **UNVERIFIED:** off-chain AIR relying apps / hypothetical unverified contract consumers; exact blocker in `unverified.json`.
