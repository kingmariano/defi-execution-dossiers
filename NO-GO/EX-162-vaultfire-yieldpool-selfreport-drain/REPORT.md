# EX-162 — Vaultfire (`AIAccountabilityBondsV2`) — Polygon / Arbitrum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:02Z (fresh pins; see §1)
**Dossier:** `extractables/conditional/EX-162-vaultfire-yieldpool-selfreport-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed `AIAccountabilityBondsV2` still trusts self-reported metrics (`submitMetrics` lets any bond creator set all six scores to 10000) and `_useYieldPool` checks `yieldPool >= minimumYieldPoolBalance` **before** subtracting the distribution, so a self-created bond can consume the whole 10 POL Polygon yield pool. Fresh fork tests at block 99,624,650 reproduce the exact drain: attacker net **1.666666666666666666 POL** before gas (~$0.0941), **$0.0756 local net after gas**; the Arbitrum top-up variant nets **0.000118956032214143 ETH** (~$0.1836 gross) but needs a 7-day timelock. All-in from an ETH treasury (both positive targets, with Relay/Across quotes) nets only **~$0.126**; local best case with gas tokens already held is **~$0.215**. Minimum capital for both targets is ~$4.04 (well under $500), but the 7-day lock, non-atomic path, copycat risk and sub-$5 return make this a **NO-GO**.

## 1. Dossier re-derivation against live state

- **Contracts/code unchanged.** `eth_getCode` at fresh pins returns 23,439 bytes on all four chains, sha256 `6e1353cb6faedcbebeb16ee71535acbad99ce2a03f20d6362479fd59e71a4a21`, keccak `0x6f068aa85dcf81eb2d6fcb2fa0450d96c3786a3d2032c46db9be775379f343d4` (Polygon/Arbitrum/Base/Avalanche). Verified source `AIAccountabilityBondsV2` (solc 0.8.25) matches the deployed behavior: `createBond` is permissionless (`whenNotPaused`, only `msg.value >= 30% quarterlyRevenue`), `submitMetrics` is `onlyAICompany` (the creator), and `calculateBondValue = stake * flourishing * inclusion * time / 50_000_000` yields `4*S` for `10000/10000/10000` scores and age <1 year. `shouldLockProfits` returns false (verification score defaults 5000, no declining trend, inclusion >=4000).
- **Root-cause check.** In `_useYieldPool` (source lines ~1507–1530) the only minimum check is `require(yieldPool >= minimumYieldPoolBalance)` **before** `yieldPool -= amount`; there is no post-subtraction `yieldPool - amount >= minimumYieldPoolBalance`. `requestDistribution` snapshots `appreciation = 3*S`; `distributeBond` is `onlyAICompany` after `DISTRIBUTION_TIMELOCK = 604800 s` (7 days), and crucially `distributeBond` sends 50% to `humanTreasury` (`0xA054f831B562e729F8D268291EBde1B2EDcFb84F`) and 50% to the creator; the creator's stake remains locked (bond becomes inactive; stake is not refunded).
- **Fresh live state (raw in `evidence/vaultfire_live_state.json`, headers in `evidence/pinned_headers.json`).**

| Chain | Pin block / hash | Timestamp | Native balance | yieldPool | minYieldPool | nextBondId | paused / enforced | totalPending |
|---|---:|---:|---:|---:|---:|---:|---|---:|
| Polygon | 99624650 / `0x37faed7c…` | 1798142508 | 13.101 POL | **10 POL** | 10 POL | 6 | false / true | 0 |
| Arbitrum | 536382850 / `0xce845df8…` | 1798142560 | 0.005223748465920540 ETH | 0.004285622698880810 ETH | 0.005 ETH | 5 | false / true | 0 |
| Base | 74760730 / `0x54515bf3…` | 1798142521 | 0.003149829150105756 ETH | **2 wei** | 0.005 ETH | 8 | false / true | 0 |
| Avalanche | 104003440 / `0xd1fd6e77…` | 1798142510 | 0.1651 AVAX | 0.005 AVAX | 0.005 AVAX | 6 | false / true | 0 |

Exact raw examples: Polygon `eth_call yieldPool() -> 0x000…8ac7230489e80000` (1e19), `minimumYieldPoolBalance()` same, `DISTRIBUTION_TIMELOCK() -> 604800`, `humanTreasury() -> 0xa054…b84f`, `owner() -> 0xfa15…813c`; Arbitrum `yieldPool() -> 4285622698880810`, `minimumYieldPoolBalance() -> 5000000000000000`; Base `yieldPool() -> 2`, `minimum -> 5e15`; Avalanche `yieldPool() -> 5e15`. Sibling/legacy reads are in `evidence/vaultfire_siblings.json`: all four current `AIPartnershipBondsV2` instances (`0x83dd…` Polygon, `0xdB54…` Arbitrum, `0x01C4…` Base, `0xDC84…` Avalanche) have `yieldPool=0`, and the eight legacy 18,533/20,576-byte bond builds have `yieldPool=0` with minimum 10 native units (top-up economically negative). The path is still reachable; no pause/upgrade/guard blocks it.
- **Fresh fork proof.** `evidence/fork_polygon_fresh.log`: `forge test --fork-url <dRPC> --fork-block-number 99624650 --match-test test_exploit_drains_yield_pool` passed: stake `3333333333333333333`, aiShare `4999999999999999999`, humanShare `5000000000000000000`, net attacker profit `1666666666666666666` wei, yieldPool before/after `1e19 / 1`, contract balance before/after `13101000000000000000 / 6434333333333333334`, gas `1,082,294`. `evidence/fork_arbitrum_fresh.log` passed at Arbitrum block 536382850 with topup `714377301119190`, stake `1666666666666666`, net `118956032214143` wei, yieldPool after `2`. Negative control `evidence/fork_polygon_control.log`: without metrics, appreciation is 0 and `requestDistribution` reverts `"No appreciation to distribute"` (no empty-bond extraction).

**Dossier reconciliation table**

| Item | Dossier said | Fresh live observation | Difference |
|---|---|---|---|
| Polygon yieldPool / min | 10 POL / 10 POL at 99,566,404 | 10 POL / 10 POL at 99,624,650 | identical; state unchanged (57k blocks later) |
| Arbitrum yieldPool / min | 0.004285622698880810 / 0.005 ETH | identical at 536,382,850 | unchanged |
| Base yieldPool / nextBondId | 2 wei / 6 (inactive bots 6/7) | 2 wei / 8 (inactive 6/7 already drained) | consistent; 2 more bonds created |
| Avalanche yieldPool | 0.005 AVAX | 0.005 AVAX | unchanged |
| Gas estimate Polygon | “~500k actual, 1.08M upper bound” | fork test 1,082,294 incl. all calls; 4 EOA txs ~1,166,294 | use conservative 1,166,294 |
| Polygon net | ~$0.077–$0.086 | **$0.0756 local net; $0.0163 after bridge** | lower because test gas + bridge spread |
| Arbitrum net | ~$0.12–$0.14 | **$0.1395 local; $0.1096 after bridge** | agrees; 7-day lock + bridge spread |
| AIPartnership/legacy | yieldPool=0 | yieldPool=0 verified on all 4 current + 8 legacy | confirmed |
| Code hash | 6e1353cb… (sha256), solc 0.8.25 | exact match, bytes/code unchanged | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

Prices snapshot 2026-12-24T21:07:44Z DefiLlama (`evidence/prices.json`): ETH $1543.04, POL $0.056439, AVAX $5.89648, BNB $458.44. Live quotes raw in `evidence/bridge_quotes.json`.

- **ETH → Polygon:** Relay bridge quote 2026-12-24: `0.00017 ETH` → `4.080647119950945513 POL` (min 3.887224446465270695 POL), ~1–4 s, ETH-side deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`; in/out value spread ~$0.0320 (includes gas + relayer fee). This over-funds the needed `S+gas=3.659895653333333333 POL` by ~0.42 POL, which is returned in the final transfer. Fallbacks: Across only quotes WETH→WETH for Polygon (not native POL), requiring swap through Uniswap V3 WETH/WPOL 0.05% pool `0x86f1d8390222a3691c28938ec7404a1661e618e0` (1.78M WPOL balance; 0.05% fee + price impact) or the official Polygon PoS bridge (slow; ETH withdrawals have long delay). Gas token: POL is delivered natively by Relay; otherwise buy POL on Uniswap V3 (WPOL/USDC.e 0.05% pool `0xa374094527e1673a86de625aa59517c5de346d32`, 1.36M WPOL) or withdraw from a CEX (not economic at $0.20).
- **Polygon → ETH:** Relay 5.8 POL → `0.000193177895702071 ETH` (min `0.000184137170183214`), ~4 s, Polygon deposit contract `0x0729e2a4716d9f7dd17858d5d504426d228697f7`; spread ~$0.029. At the actual returned amount `5.420751466617612179 POL` (leftover + 5 POL payout), output ≈ `0.000180546441628466 ETH`. Fallback: POL→WETH on the Uniswap V3 pool then Across WETH→ETH SpokePool (Across quotes the WETH route; 0.05% pool fee adds ~0.05–0.1%).
- **ETH → Arbitrum / Arbitrum → ETH:** Across SpokePool ETH L1 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arbitrum `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`, ~2–6 s. Quote: `0.00245 ETH` → `0.002445307142123637 ETH` (fee `0.000004692857876363 ETH`); return quote `0.00254 ETH` → `0.002525331332522800 ETH` (fee `0.000014668667747200 ETH`). Fallback: Hop/Stargate or an Arbitrum CEX withdrawal (~$0.10+ fixed, worse at this size); official Arbitrum bridge withdrawal is 7-day class.
- **Net after all bridges:** Polygon all-in net = **$0.0163** (local net $0.0756 − $0.0320 inbound − $0.0274 outbound); Arbitrum all-in = **$0.1096** (local $0.1395 − $0.0072 − $0.0226). Combined **$0.1259**. If the user already holds POL/ETH on each chain, combined local net is **$0.2151**; still far below $5. Recompute with `evidence/calculations.json`.

## 3. Private mempool / front-running

- **Polygon:** no public permissionless Flashbots/MEV Blocker relay exists for Polygon PoS. Use a private/validator-direct RPC (e.g. bloXroute Polygon private RPC with key from env, or own node) as `RPC_URL`; command is the provided `./run.sh stage1 --broadcast` with `RPC_URL=<private endpoint env>`. Never submit stage 1 to the public mempool: the pending request is visible for 7 days, and any searcher can create their own bond with `S = yieldPool/3` and call `requestDistribution`; `_trackPendingDistribution` enforces `yieldPool >= totalPending + amount`, so a copycat's request can consume the entire pool and make the victim's request/distribution revert. The 7-day timelock also means the transaction is not atomic/protectable by a single-tx bundle.
- **Arbitrum:** sequencer RPC is first-come ordered; no public Flashbots relay. Use the direct sequencer/private RPC via `RPC_URL`; same copycat front-run on `requestDistribution` applies. **Ethereum mainnet** (for the ETH bridge leg, if using L1): Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; note those are Ethereum-only and do not protect Polygon/Arbitrum txs.
- Copycat analysis: attacker's `createBond`/`submitMetrics` cannot be stolen directly (only `aiCompany` controls them), but the pending distribution can be preempted by a copycat's larger request, and `requestDistribution` is the irreversible point. Bounded worst-case loss = stake S + top-up D + gas (Polygon ~$0.21; Arbitrum ~$3.78 incl. topup), not the whole contract.

## 4. Flashloan feasibility

All hypotheses tested with live provider balances at fresh pin heads (raw in `evidence/vaultfire_lender_liquidity.json`, summary in `evidence/lender_liquidity_summary.json`):

1. **Atomic flashloan of required asset — impossible (non-atomic lock), but liquidity exists.** Polygon required POL: Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (2,400 code bytes), `FLASHLOAN_PREMIUM_TOTAL() = 5` bps; WPOL reserve `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`, aToken `0x6d80113e533a2C0fe82EaBD35f1875DcEA89Ea97` holds **28,307,951.58 WPOL** (block 99626511). Borrowing `S=3,333,333,333,333,333,333 wei` would cost `5 bps = 1,666,666,666,666,667 wei` fee (0.0016667 POL, $0.000094), repayment `3,335,000,000,000,000,000 wei`; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **869,775.09 WPOL** (0% fee) + 0.91495 native POL; Uniswap V3 WPOL/WETH 0.05% pool `0x86f1d8390222a3691c28938ec7404a1661e618e0` holds **1,783,531.80 WPOL** (5 bps). Arbitrum required ETH: Aave V3 Pool `0x794a6135…` (5 bps), aWETH `0xe50fa9b3c56ffb159cb0fca61f5c9d750e8128c8` holds **14,853.2566 WETH**; Balancer Vault holds **107.3567 WETH** (0% fee); Uniswap V3 WETH/USDC 0.05% pool `0xc6962004f452be9203591991d15f6b388e09e8d0` holds **10,379.2598 WETH**. Borrowing `D+S=0.002381043967785856 ETH` costs `1,190,521,983,892 wei` Aave fee (repay `0.002382234489769748 ETH`), well within liquidity. **Why impossible atomically:** `distributeBond` requires `block.timestamp >= distributionRequestedAt + 604,800` (7 days); a flashloan must repay in the same tx/block, so it cannot bridge the timelock.
2. **Acquisition-only flashloan — impossible atomic.** Borrowing the stake/top-up and creating the bond leaves the funds locked in the contract until after the 7-day `distributeBond`; repayment cannot come from the same transaction. Even if a lender allowed multi-block debt, there is no collateral/receipt and no guarantee against copycat.
3. **LP/receipt/PT token flashloan — not applicable.** `AIAccountabilityBondsV2` bonds are internal `mapping` entries with no ERC-20/ERC-721 receipt or LP token; only the native stake exists; no tokenized bond market to flash borrow.
4. **Flashloan + collateralized loop — none.** No lending market lists this bond/stake as collateral; the bond cannot be transferred or borrowed against; no recursive loop exists.
5. **Cross-chain / non-atomic substitute.** Best funding is simply own capital: Polygon `S=3.3333 POL` + gas ~0.327 POL = `3.66 POL` (~$0.21); Arbitrum `D+S+gas≈0.00241 ETH` (~$3.72). Both under the $500 wallet budget; no leverage is beneficial at this size. Cross-chain flashloans are not available on these venues and would still hit the 7-day lock.
6. **Final determination: impossible atomically (7-day timelock), unnecessary in capital terms (dust under $500).** `flashloan_feasible=false`; hypothetical Aave fee would be $0.000094 Polygon / $0.00184 Arbitrum, immaterial versus the lock, but it does not create an atomic path. Reported `flashloan_provider` names the tested live venues and `flashloan_fee_usd=0` because no atomic flashloan is used.

## 5. Minimum capital and loopability

- **Minimum capital (all-in):** full two-target package (Polygon bridge-funded 0.00017 ETH = $0.262 + Arbitrum bridge-funded 0.00245 ETH = $3.780) = **$4.04** total; under the $500 budget by ~$496. Per-target: Polygon ~$0.26, Arbitrum ~$3.78 (of which Arbitrum top-up `D=714377301119190 wei` is permanently contributed to the pool; stake `S=0.001666… ETH` is also stranded after distribution).
- **Binding constraint:** capital is not binding; the **7-day timelock** and sub-$5 profit are. **Loopability:** not repeatable on the same contract — after one distribution `yieldPool` is drained to 1 wei (Polygon) or 2 wei (Arbitrum top-up), and each new attack needs a fresh bond and another 7-day wait; no loops (`loopable=false`, `loops=0`). One can split stake into multiple bonds but total attacker profit is capped at `0.5*S` with `3S <= yieldPool + topups`, max `yieldPool/6`; splitting does not increase total. Stop condition: do not execute (NO-GO).

## 6. Maximum profit and siblings

**Optimized arithmetic (Polygon):** `S=floor(10 POL/3)=3333333333333333333 wei`; appreciation `3S=9999999999999999999`; human `(3S+1)/2=5000000000000000000`; ai `4999999999999999999`; gross net `ai-S=1666666666666666666 wei` = $0.09407. Gas `1,166,294 × 280 gwei = 326,562,320,000,000,000 wei` = 0.32656 POL ($0.01843) → local net **$0.07563**. Arbitrum: topup `D=0.000714377301119190 ETH`, `S=floor(0.005/3)=1666666666666666`, appreciation `4999999999999998`, ai `2499999999999999`, gross net `118956032214143 wei` ($0.18355); gas `1,171,311 × 0.020118 gwei = 0.0000235644 ETH` plus L1 data estimate `0.000005 ETH` → local net **$0.13948**; after Across costs **$0.10964**. Max **extractable net** = **$0.2151 local / $0.1259 all-in** (not the dossier's per-chain gross numbers). No size optimization can exceed `yieldPool/6` on Polygon or `(0.005/6)-D` on Arbitrum.

| Sibling / target | Chain | Address | Live value / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| `AIAccountabilityBondsV2` primary | Polygon | `0xdB54…5a5F` | yieldPool 10 POL, balance 13.101 POL | gross 1.6667 POL; local net $0.0756; all-in $0.0163 | LIVE, fork-proven at 99,624,650 |
| `AIAccountabilityBondsV2` top-up | Arbitrum | `0xef3A…D9B6F0` | yieldPool 0.0042856 ETH < min 0.005; balance 0.0052237 ETH | gross 0.000118956 ETH; local net $0.1395; all-in $0.1096 | LIVE, fork-proven at 536,382,850 |
| `AIAccountabilityBondsV2` | Base | `0x6750…3dfE` | yieldPool 2 wei, min 0.005 ETH; need top-up 0.004999999999999998 ETH | top-up 0.005 ETH vs max ai 0.0025 ETH → **−0.0025 ETH gross** | latent negative; excluded |
| `AIAccountabilityBondsV2` | Avalanche | `0x3768…C066` | yieldPool 0.005 AVAX | gross 0.0008333 AVAX ($0.0049); gas 0.0233 AVAX ($0.1375) → net −$0.133 | live but gas-negative; excluded |
| `AIPartnershipBondsV2` current | Polygon/Arb/Base/Avax | `0x83dd…`, `0xdB54…`, `0x01C4…`, `0xDC84…` | native balances up to 4.1 POL / 0.7 ETH but `yieldPool=0`, min 10 | 0 (distribution reverts) | verified live, no extraction |
| Legacy `AIAccountabilityBondsV2` old builds (20,576 B) | 4 chains | `0xfddd…` Polygon/Arb, `0xf92b…` Base, `0xaefe…` Avax | balances 0.9 POL / 0.0009 ETH / 0.00065 ETH / 0.00045 AVAX; `yieldPool=0`, min 10 | 0 (top-up 10 native units for ≤1.67 return) | verified live |
| Legacy `AIPartnershipBondsV2` old builds (18,533 B) | 4 chains | `0x0e77…` Polygon/Arb, `0xc574…` Base, `0xea6b…` Avax | balances 0.4001 POL / 0.0005 ETH / 0.0004 ETH / 0.0004 AVAX; `yieldPool=0` | 0 | verified live |
| Other Vaultfire registry contracts | 4 chains | 134-contract registry scan (dossier `addresses/vaultfire.json`) | no unprivileged yield-pool path found; no pause/upgrade on current bonds | 0 | prior wave scan; not re-audited line-by-line |
| Duplicate/overlap | — | grep of 223 dossiers/prior EX reports | only own EX-162 mentions Vaultfire/AIAccountabilityBonds | n/a | no overlap |

What caps total: `yieldPool` minus minimum (0 available on Base, tiny on Arbitrum), Polygon `10 POL/6`, base/Avalanche gas, 7-day lock, and bridge fixed costs. No secondary/OTC market exists for the internal bond.

## 7. Timing, locks and maturity

- **Gate:** `requestDistribution` requires `appreciation != 0` and `yieldPool >= totalPending + appreciation`; after stage 1 the 7-day `DISTRIBUTION_TIMELOCK = 604800 s` is hard-coded. If stage 1 is broadcast at T0 = 2026-12-24T21:10Z, earliest stage 2 is **2026-12-31T21:10Z** (maturity 7 days). No permissionless shortcut: `distributeBond` checks `block.timestamp >= distributionRequestedAt + 604800`; no function bypasses it (depreciation branch does not pay the creator; only `distributeBond` pays). Owner can pause but cannot shorten; no early-exit market for the bond.
- **Dated calendar:** T0 (2026-12-24 21:10Z) fund bridge and broadcast stage 1 on Polygon (and Arbitrum with topup) → T0+7 days (2026-12-31 21:10Z) stage 2 `distributeBond` → receive 5 POL (Polygon) / 0.0025 ETH (Arbitrum) → swap/bridge to ETH (Relay/Across, minutes) → ETH lands on Ethereum. Profit $0.126 at today's prices; capital locked for 7 days (opportunity cost tiny, $4 capital). If the user already holds gas tokens, only ~$0.075 (Polygon) and ~$0.14 (Arbitrum) local net, still <$5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner pauses / changes minimum or enforcement before stage 2 | L | H | Preflight reads `paused`, `yieldPoolEnforced`, `yieldPool`, `minimum`; retry/abort on mismatch; no upgrade proxy on these implementations | Owner can still pause at any time; stake stranded |
| Smart contract: copycat creates rival bond/request consumes yieldPool | H | H | Private RPC/validator-direct submission; verify `totalPendingDistributions==0` immediately before stage 1; monitor; no public mempool | Non-atomic 7-day window cannot be fully protected |
| Smart contract: integer/rounding edge in `S=yieldPool/3` | L | L | Fork tests at exact pin (10e18/3) and `yieldPool` after =1 wei; script asserts expected net >0 | 1 wei remains; no material loss |
| Market: POL/ETH price moves during 7-day lock; USD value of 5 POL small | M | L | Size fixed by pool; value is ~$0.28; no leverage; treat as dust | Profit may fall below gas/bridge; $0.13 expected |
| Execution: gas spike, nonce/order, RPC failure, partial 3-step stage 1 | M | M | `--slow`, preflight chainid/paused/yieldPool, dry-run; schedule off-peak; EOA nonce management; retry stage 2 only | Stage 1 partial state can strand stake; worst-case loss S+D+gas |
| MEV/front-running: copycat/validator ordering of requestDistribution | H | H | Private submission, stage 1 as early as possible, monitor pending; cannot use Flashbots on Polygon | Copycat may win; loss limited to stake/topup |
| Bridge: Relay/Across outage, refund delay, destination token mismatch (Across gives WETH not POL on Polygon; Across BSC gives WETH not BNB) | M | M | Use Relay native route or explicit WETH→POL/BNB swap fallback; keep amounts small; verify quote min out; refund to depositor if unfilled | Bridge fees ~$0.06; stuck funds can delay >1h |
| Regulatory/legal: token/security classification of internal bond yield, jurisdiction | L | M | Self-custody, small size, no marketing; legal review if scaling | Low at $0.13; not legal advice |
| Counterparty/admin: owner/humanTreasury keys; `humanTreasury` gets 50% permanently | M | L | Verified owner is EOA; only EOA controls pause; no admin in attacker path; accept human share as cost | Owner can pause; human treasury is not attacker controlled |
| Oracle/self-report: metrics are self-reported by design | H | H | This is the exploit; `shouldLockProfits` bypass verified; no external oracle required | Protocol design risk, no external keeper |
| Worst-case loss: stake S (Polygon 3.33 POL ~$0.19; Arbitrum D+S ~0.002381 ETH ~$3.67) + gas + bridge (~$0.06) | M | M | Do not broadcast; if attempted, keep only one target and private route; bound capital at ~$4.04; abort on any mismatch | Up to ~$4.0 loss if copycat/paused; expected net $0.13 |

Residual risk summary: the contract path is deterministic and live, but economics are decisively below the $5 GO floor and the 7-day non-atomic timelock plus copycat exposure make execution irrational even before bridge risk.

## 9. Execution package

Files in `broadcast/`:
- `README.md` — exact env vars, commands, addresses, expected output, abort conditions, explorer links, private-mempool route, bridge routes, rollback.
- `script/Stage1CreateAndRequest.s.sol` — `vm.startBroadcast()` reads `PRIVATE_KEY`/`RPC_URL` from env (dummy simulated sender when no key); preflight reads `paused`, `yieldPoolEnforced`, `yieldPool`, `minimumYieldPoolBalance`, `nextBondId`, checks `aiShare - S - topup > 0` and sender balance; sends optional `fundYieldPool`, `createBond("VaultfireYieldPoolExit",0)` with `S`, `submitMetrics(10000 x6)`, `requestDistribution`.
- `script/Stage2Distribute.s.sol` — preflight `paused=false`, `bonds(BOND_ID).distributionPending`, `aiCompany==sender`, timelock expired (`DISTRIBUTION_TIMELOCK==7 days`); then `distributeBond(BOND_ID)`.
- `run.sh` — dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`; optional `FORK_BLOCK`, `BONDS_ADDRESS`, `BOND_ID`, `SIM_WARP_TO_TIMELOCK`; never prints key.
- `submit.sh` — explicit wrapper, still requires `CONFIRM_BROADCAST=YES`.
- `unsigned_txs.json` — unsigned calldata templates for Polygon and Arbitrum stage 1/2 plus Base/Avalanche abort controls.
- `foundry.toml`, `remappings.txt`, `lib/forge-std/` (vendored, not listed in `verdict.json.files`).

Exact commands, env names and expected output are in `broadcast/README.md`. Evidence: `evidence/script_stage1_dryrun.log` shows a fork simulation at Polygon block 99,624,650 with no key: `yieldPool=1e19`, `minimum=1e19`, `stakeS=3333333333333333333`, expected `aiShare=4999999999999999999`, `expectedNetNative=1666666666666666666`, `nextBondId=6`, `BOND_ID_TO_USE_AFTER_7_DAYS=6`, exit 0, no broadcast. Abstraction boxes: `run.sh stage1 --broadcast` refuses without `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY`; `run.sh stage2` refuses before timelock and if signer is not `aiCompany`. Rollback/exit plan: no cancel function; if stage 1 lands, wait/complete stage 2; worst case lose stake/topup + gas as quantified; if bridge deposit fails, Relay/Across refunds/recovers on origin per order policy; never reuse same bond.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The vulnerability is real and live (fresh fork proof at block 99,624,650; state unchanged), but the decisive blocker is **economic plus lock/ordering**:
1. Maximum attacker gross profit across all live positive chains is only ~$0.278 (1.6667 POL + 0.000118956 ETH); after gas and bridge costs from an ETH treasury, all-in net is **~$0.126**, and even local best case is **~$0.215** — far below the $5 GO floor.
2. The 7-day `DISTRIBUTION_TIMELOCK` forces a non-atomic lock of ~$4.04 capital and gives copycats a 7-day/public window; no flashloan or receipt-token path exists; an atomic flashloan is impossible by code, and private funding is dust-level capital.
3. Base/Avalanche siblings are negative after top-up/gas; legacy/current AIPartnership yieldPools are 0; no duplicate dossier.

**What would flip the verdict:** a new chain/deployment with `yieldPool/6` net >$5 after gas/bridge (e.g., a yieldPool >~53 POL/$3 at current POL price on a low-gas chain), or a protocol change to `minimumYieldPoolBalance`/distribution mechanics making a larger pool accessible, plus a private submission route; absent that, do not execute. Residual caveats for parent: figures use fresh prices snapshot at 21:07Z and live bridge quotes; if prices move >20% re-run `evidence/calculations.json`; Arbitrum L1 data fee is an estimate (0.000005 ETH) and fork gas units include 21k/tx intrinsic; source line numbers refer to verified `AIAccountabilityBondsV2` artifact; no broadcast/sign/transfer was performed.

## 11. Evidence index

- `evidence/pinned_headers.json` — raw `eth_getBlockByNumber` headers for Polygon 99624650, Arbitrum 536382850, Base 74760730, BSC 141277100, Ethereum 26702475, Avalanche 104003440, Optimism 161216000 with hashes/timestamps.
- `evidence/vaultfire_live_state.json` — raw `eth_getCode`, `eth_getBalance`, `eth_call` and `eth_gasPrice` results and decoded values for all four `AIAccountabilityBondsV2` deployments plus gas prices.
- `evidence/vaultfire_siblings.json` — live reads for 8 legacy bond builds and 4 current `AIPartnershipBondsV2` deployments (all yieldPool=0).
- `evidence/vaultfire_lender_liquidity.json`, `evidence/lender_liquidity_summary.json` — provider balances at pin/head (Aave V3 aTokens, Balancer V2 Vault, Uniswap V3 pools) and 5 bps premium.
- `evidence/fork_polygon_fresh.log`, `evidence/fork_arbitrum_fresh.log`, `evidence/fork_polygon_control.log` — fork PoC/negative control outputs at fresh pins.
- `evidence/bridge_quotes.json` — raw Relay/Across live quotes (Polygon/Arbitrum routes); `evidence/prices.json` raw DefiLlama snapshot; `evidence/calculations.json` exact arithmetic/all-in numbers.
- `evidence/script_stage1_dryrun.log` — guarded Foundry stage-1 simulation (exit 0, no key, no broadcast).
- `evidence/unverified.md` notes — UNVERIFIED items (Arbitrum L1 data fee estimate; bridge quotes are indicative and may change; no other Vaultfire contract line-by-line re-audit). All state calls are reproducible from the exact JSON-RPC params stored in the evidence files.
