# EX-204 — death.fun — Abstract

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:01:31Z / Abstract block 90,371,247 (`0x562f4af`, hash `0x55799ba003c131b0f3133890ec91302265ad75163884a86873d8de2d4bcb2eaa`)
**Dossier:** `extractables/conditional/EX-204-death.fun-increasebet-unpaid-stake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed `DeathFun` implementation still contains the `increaseBet` bug (`msg.value` not checked against signed `amount`; same server signature replayable), and the original fork PoC still passes against deployed runtime at historical block 45,017,868. **But live state is decisively NO-GO:** the proxy holds only **62,423,266,286,571 wei = 0.0000624233 ETH ≈ $0.0955** (max theoretical net even with a live signer ~$0.040 < $5), the bankroll was drained from 17.31 ETH at block 88,000,000 to dust by block 89,000,000, and both `increaseBet` and `cashOut` require off-chain backend ECDSA signatures that are no longer issuable. A historical signature deadline `1773209320` = 2026-03-11T06:08:40Z has expired — fresh `eth_call` at block 90,371,247 reverts **`SignatureExpired`**, game 4191810 is now `status=2` settled, and `death.fun` serves only an Abstract shutdown notice. **Expected net now = $0; max extractable from residual = $0.040 (theoretical) — NO-GO.**

## 1. Dossier re-derivation against live state

- Chain id 2741 (Abstract), fresh pin block **90,371,247**, timestamp `1798142491` = 2026-12-24T20:01:31Z; dossier PoC block 45,017,868 (for `increaseBet` zero-value/replay) and 45,035,600 (historical payout), dossier "current" read ~90,368,771. Raw reads: `evidence/raw_reads.json`.
- Code hashes unchanged: proxy `0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C` 7,200 B `0x0b824fbd6e8d2aa9428e36782745c4341feedaaa2a10d9079d068f93190f747c`; ProxyAdmin `0x054318d34E114840948d93d932AF76a13e19ff2C` 4,512 B `0x00caec87c3435393c4852a47edc20f41d59d9ca14ff94b26bf427884e2cb09eb`; implementation `0x2c133230CFca00b9bf78c46DAe03A97019D96551` 30,624 B `0x776249852c643b542a05cb578cdcd5a7df214d43baafff84962354c8790c7a88`; EIP-1967 implementation slot `0x360894…82bbc` = implementation; ProxyAdmin owner `0x937CddeCf00cD7f1f667f385deDFaE275A0f2Ea7`; legacy `0x0d550766…d03e` 23,968 B `0x9f020692…2ef6aa` holds 0.045173739 native; legacy early `0x337c…e849` 0 ETH; historical implementations 0 ETH.
- Bug path in deployed runtime (test `evidence/fork_poc.log`, 2/2 PASS; selector `0x0b669290 = increaseBet(uint256,uint256,uint256,bytes)` present in implementation bytecode): `increaseBet` is payable, does not require `msg.value == amount` or any minimum, and credits `game.betAmount += amount` (signed parameter), emitting `BetIncrease(gameId, amount, player)`. No nonce/per-game digest consumption. At historical block 45,017,868, zero-value call succeeded on game 4191810 (bet 1e15→2e15) and replay succeeded (→3e15) with contract balance unchanged. Historical game 4192091: base 2e15 + unpaid increase 2e15 → on-chain bet 4e15 → server-signed payout 8e15; game 4193286 similar 1e15+1e15→2e15→payout 4e15; game 4193159 insurance 1e15 base + 0.5e15 increase → payout 1.5e15.
- Fresh live state: proxy balance `62,423,266,286,571` wei (identical at dossier block 90,368,771 and fresh 90,371,247; identical at blocks 89,000,000, 90,000,000; was 17.309762423266286571 ETH at block 88,000,000). Last contract activity block **88,026,900**; owner-only `withdrawFunds(uint256,address)` selector `0x744bfe61` moved 0.01351 ETH in tx `0x70ebf7c3…f4c0`; unprivileged call reverts `OwnableUnauthorizedAccount` (`0x118cdaa7`).
- Game state at fresh pin: 4191810 `betAmount=2e15`, `status=2` (settled/lost; dossier observed status=0 active at historical block — state changed), payout field 0; 4192091 `betAmount=4e15`, `status=1` (Won), payout `8e15`; 4193286 `2e15/status=1/payout 4e15`; 4193159 `1.5e15/status=1/payout 1.5e15`.
- Gate check: replaying historical `increaseBet(4191810, 1e15, 1773209320, 0xc1723b…a11b)` from player `0x9F06…AbBe` with value 0 at fresh pin returns revert **`SignatureExpired`** (data `0x0819bdcd`). Site `https://death.fun` returns HTTP 200 with title "Death.Fun" and meta description "Abstract is shutting down. Move your ETH off Abstract before December 15, 2026. Thanks for playing." No live game backend/API endpoint was found.
- **Difference table**

| Dossier claim | Live observation (block 90,371,247) | Reconciliation |
|---|---|---|
| Proxy residual `62,423,266,286,571` wei = $0.0950 at ETH $1521.64 | Same wei = **$0.09546** at ETH $1,529.17 | Matches; dust unchanged. |
| Game 4191810 active (`status=0`, bet 1e15) and historical signature replayable | `status=2` settled, `betAmount=2e15`; replay reverts `SignatureExpired` | Dossier PoC was at historical block 45,017,868 with timestamp before deadline 2026-03-11; live timestamp 2026-12-24 is past deadline and game settled. |
| Historical example game 4192091 payout 8e15 | Matches at pin: bet 4e15, Won, payout 8e15 | Bug/behavior confirmed historically, no live value. |
| Current residual ~$0.095; "net ≈ +$0.04 even at depleted balance" | Theoretically +$0.040 if a signer existed and gas 0.8M @45.25M wei/gas ($0.0554); realizable now **$0** because signer/signature gate cannot be satisfied | Dossier understated that the off-chain signer is a hard gate; no live signature path exists. |
| "site announced Abstract's Dec 15, 2026 shutdown" | Abstract announced **Limited Operational Mode** from 2026-12-15 (not full shutdown); block production/RPC/bridge still live on 2026-12-24, final cutoff unannounced; abscan.org discontinued; death.fun shows shutdown notice | Chain live, but game frontend/backend shut; no new signatures. |
| Historical bankroll $251,190 (Abscan 2026-02-08) | On-chain block 88,000,000 balance **17.309762 ETH ($26,474)**; block 89,000,000+ **$0.095** dust; last activity block 88,026,900 | Bankroll mostly gone before current pin (owner withdrawals/users); current residual caps extraction. |
| Legacy `0x0d55…` holds 0.045173739 CORE, owner/server-only | Live native balance 0.045173739 (wei `45173373900000000`); no public withdrawal path in dossier verified source | Not attacker-extractable; wording (CORE vs native ETH) not material. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Abstract native gas token is ETH; ETH can be bridged only via the **Abstract native bridge** (`https://bridge.abs.xyz` / `native-bridge.abs.xyz`; L2→L1 withdrawals take up to **24 h+** in Limited Operational Mode; Ethereum claim requires ETH gas). A secondary route for USDC/PENGU is Stargate V2, but USDC was excluded from any post-cutoff claim plan and limited mode can end with advance notice.
- **ETH → Abstract:** native bridge deposit on Ethereum (limited mode still accepted ETH deposits/bridging per Abstract 2026-12-14 notice). Exact current minimum/fee not quoted live (bridge UI); gas on Ethereum + L1 proof claim cost.
- **Abstract → ETH:** native bridge withdrawal (ETA ~24 h+, final cutoff unannounced, user must claim on Ethereum with ETH gas). No profit exists to repatriate: theoretical residual extraction is $0.040 (< fixed bridge/claim gas ~$0.04+), so **realizable value = $0**.
- Gas token acquisition: ETH is native on both chains; no S-type gas swap needed.

## 3. Private mempool / front-running

- Abstract is a zkSync-stack L2 with a centralized sequencer; **no public mempool and no Flashbots/MEV Blocker/bloXroute-style private relay** exists. Transactions are ordered by the sequencer; direct RPC (`https://api.mainnet.abs.xyz`) is the only submission path. Mitigation if it were ever alive: single direct submission, private handling of signatures, minimal slippage; moot because NO-GO.
- Copycat analysis: `increaseBet` is player-specific and signature-gated; a copycat would need a valid backend-signed signature and active game; no value to steal from $0.0955 dust.

## 4. Flashloan feasibility

Every hypothesis tested with numbers:
1. **Atomic flashloan of required asset (ETH for stake/gas):** **impossible** — the exploit has two separate off-chain server-signed actions (`increaseBet` and later `cashOut` after game outcome); no flashloan can forge the backend ECDSA signature or hold a loan across signing/outcome. Live provider check: DefiLlama lists no Aave V3/Balancer/Euler on Abstract; canonical Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` has `code size 0` (not deployed); no verified flash lender found.
2. **Acquisition-only flashloan:** not applicable — no token purchase; ETH is native stake and gas; min capital 0.001 ETH base bet + ~$0.055 gas = **$1.58 dust**.
3. **LP/receipt/PT token flashloan:** not applicable — games are structs in mapping, not tokenized positions.
4. **Flashloan + collateralized loop:** not applicable — no lending market accepts DeathFun positions as collateral.
5. **Cross-chain / non-atomic variant:** cannot manufacture the server signature non-atomically; best non-atomic funding if signer existed is native ETH bridge (~24 h), irrelevant because residual $0.0955 gross < gas + $5 floor.
6. **Final determination:** **impossible (off-chain signer gate) and unnecessary/unextractable (residual dust)**; `verdict.json` `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.001 ETH base bet (smallest observed `GameCreated` stake, e.g. games 4193286/4191810/4192091) + 0.8M gas × 45.25M wei = 0.0000362 ETH gas = **0.0010362 ETH = $1.5846** at ETH $1,529.17. Fits $500, but contract bankroll is only $0.0955 and cannot pay a 2× payout of $3.06; max payout from existing balance is $0.0955.
- **Loopability:** `loopable=false`, `loops=0`; one game per signature; no repeatable value source; residual dust drained after one hypothetical payout.

## 6. Maximum profit and siblings

- **Optimized max profit:** gross extractable from proxy balance capped at **0.0000624233 ETH = $0.09546**; subtract gas 0.6–0.8M × 45.25M wei = 0.00002715–0.0000362 ETH = **$0.0415–$0.0554**, giving theoretical max net **$0.0401** (if signer were live) — **$4.96 below the $5 floor**. With current dead signer/expired signature, **expected/realizable net now = $0**.
- **Sibling table**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| DeathFun proxy (current) | Abstract | `0x27EDd16e…B20C` | 0.0000624 ETH ($0.0955) | ≤$0.040 theoretical; $0 now | NO-GO: dust + signer dead | raw_reads balance, eth_call revert |
| Legacy DeathRaceGame | Abstract | `0x0d550766…d03e` | 0.045173739 native ETH | $0 (owner/server-only cashOut) | not attacker-extractable | verified source/dossier; live balance |
| Legacy early | Abstract | `0x337c3796…e849` | 0 | 0 | no value | live balance/code |
| Implementations v1–v3 | Abstract | `0xa0ce…`, `0xaa2f…`, `0x403e…` | 0 ETH each | 0 | no value | live balances |
| Self-destructed legacy | Abstract | `0x3ed668c2…1a76` | 0, no code | 0 | dead | dossier/reads |
| Other chains | — | — | — | 0 | DefiLlama/lineage only Abstract | deployer sweep |
- **Duplicates/overlap:** `pocs/INDEX.csv` only EX-204 for death.fun; no other EX dossier/prior EX-01…EX-83 report targets death.fun. No overlap.

## 7. Timing, locks and maturity

- Gate: off-chain backend signer issuance for `increaseBet` and `cashOut` (plus game outcome). Not permissionless, cannot be manufactured on-chain; no live backend at pin. Historical signature expired 2026-03-11T06:08:40Z (deadline 1773209320); game 4191810 settled status 2.
- Chain gate: Abstract Limited Operational Mode since 2026-12-15; final service cutoff unannounced; once cutoff occurs block production stops and frozen state cannot transact. No lock maturity profit; **no dated profit calendar** because no viable trigger. If signer unexpectedly returned while chain runs: T0 request signatures/create game → increaseBet with msg.value=0 → cashOut signed → receive ≤$0.0955 gross; Ethereum bridge claim 24 h+; still <$5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `increaseBet` missing msg.value check and signature replay remains in code | H (code live) | L (dust only) | Do not execute; codehash guard; no value | L |
| Access/off-chain gate: backend signer dead/shutdown; historical sig expired; game settled | H | H | Cannot manufacture signature; fresh eth_call guard; abort | H |
| Economic: residual $0.0955 < $5 floor and gas $0.041–$0.055 | H | H | Cap by on-chain balance; NO-GO | H |
| Execution: zkSync L2 gas/nonce/RPC error, frozen chain during tx | M | L | Direct RPC, preflight codehash/balance; no broadcast | L |
| MEV/front-running: centralized sequencer ordering, no private mempool | L | L | No value to front-run; direct RPC | L |
| Bridge/exit: Abstract limited mode, 24h+ withdrawal, final cutoff, no USDC rescue | H | H | No profit to bridge; do not fund | H |
| Regulatory/legal: unauthorized exploit/audit; sanctions/jurisdiction | M | H | Read-only analysis; NO-GO | M |
| Counterparty/admin: owner `withdrawFunds` can sweep; owner EOA can withdraw | H (observed) | H | Admin can drain dust; no attacker edge | H |
| Token behavior: ETH native gas; legacy "CORE" ambiguity | L | L | No token acquisition; no exit | L |
| **Worst-case loss** | — | — | If attempted with a fresh signed game: 0.001 ETH stake ($1.53) + gas ($0.055) = **$1.58**, payout capped at $0.0955; if broadcast historical tx it reverts SignatureExpired costing only gas (~$0.05) | **$1.58 max / ~$0.05 for expired replay** |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/DeathFunOps.s.sol`, `broadcast/unsigned_tx.json`.
- **Dry-run (default, no key):** `cd execution-campaign/reports/EX-204-death.fun-increasebet-unpaid-stake/broadcast && RPC_URL="https://api.mainnet.abs.xyz" ./run.sh --dry-run`. Expected logs: `proxy_balance_wei: 62423266286571`, hashes, `status: NO-GO…`, `mode: DRY_RUN_PREFLIGHT_ONLY_NO_BROADCAST`.
- **Audit-only broadcast template (NOT recommended; will revert):** requires `CONFIRM_BROADCAST=YES`, `OVERRIDE_NOGO=YES`, `PRIVATE_KEY`, `OP=increaseBet`, `GAME_ID=4191810`, `AMOUNT=1000000000000000`, `DEADLINE=1773209320`, `SIG=<historical sig>`, `RPC_URL`. `submit.sh` submits `unsigned_tx.json` with same gates; dry-run estimate reverts `SignatureExpired`.
- **Preflight/abort:** chain id must be 2741; proxy/implementation codehash must match; residual balance < $5 logs NO-GO; missing env gates refuse; key-bearing URLs refused; expected revert on expired signature aborts.
- **Private-mempool:** none exists (centralized sequencer); direct RPC only.
- **Rollback/exit:** do not broadcast; no rollback possible on-chain; exit route native bridge 24h+ but zero profit; worst-case ~$0.05 gas if expired replay attempted, ~$1.58 if a valid game existed.
- **Simulation evidence:** `evidence/fork_poc.log` (our fresh run of dossier harness: 2/2 PASS at historical block 45,017,868); `evidence/raw_reads.json`; `evidence/calculations.json`.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers: (1) live proxy bankroll is only **0.0000624 ETH = $0.0955**, theoretical max net **$0.040 < $5** and realizable now **$0**; (2) both actions require off-chain backend signatures that are not permissionlessly manufacturable — site is a shutdown notice, historical signature deadline expired 2026-03-11 (fresh `eth_call` reverts `SignatureExpired`), game 4191810 is settled (`status=2`); (3) bankroll fell from 17.309762 ETH at block 88,000,000 to dust by block 89,000,000, last activity block 88,026,900, owner-only `withdrawFunds` observed; chain is in Abstract Limited Operational Mode with final cutoff unannounced and bridge withdrawals 24h+. Bug itself still present in bytecode and historically real; **what would flip the verdict:** a live backend signer with valid new signed games on a funded proxy/contract with ≥$5 net extractable balance (and chain still operational), or a new deployment with a funded bankroll — none exists at pin.

## 11. Evidence index

- `evidence/raw_reads.json` — Abstract headers (fresh 90,371,247, dossier PoC 45,017,868, payout 45,035,600), code/hashes/sizes, impl/admin slots, ProxyAdmin owner, proxy balance history blocks 88M–90,371,247, legacy balances, decoded games 4191810/4192091/4193286/4193159, fresh `eth_call` replay revert `SignatureExpired`, `withdrawFunds` unauthorized revert, last owner tx/receipt, death.fun site snippet.
- `evidence/fork_poc.log` — fresh execution of `DeathFunPoC.t.sol` with zksolc/zk-evm-interpreter: 2/2 PASS against deployed runtime at block 45,017,868 (zero-value increase + replay; historical payout 8e15).
- `evidence/calculations.json` — dust value, historical bankroll, gas/min capital/max net, gate checks, flashloan hypotheses, loopability.
- **UNVERIFIED:** exact live backend signer key liveness cannot be queried directly (site is static shutdown notice, no API; independent off-chain check only shows no new signed transactions since block 88M); Abstract final cutoff date not published; exact native bridge deposit/withdrawal fee quote not fetched (bridge UI not API-scanned) — none changes NO-GO because residual dust < $5 and fixed costs exceed it.
