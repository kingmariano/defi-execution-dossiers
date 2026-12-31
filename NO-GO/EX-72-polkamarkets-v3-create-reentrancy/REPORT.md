# EX-72 — Polkamarkets legacy PredictionMarketV3 `createMarket` reentrancy — Gnosis (also Celo/Arbitrum)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:24:55Z (Gnosis block 49912061)
**Dossier:** `extractables/conditional/EX-72-polkamarkets-v3-create-reentrancy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy `PredictionMarketV3.createMarket` reentrancy is **live and fork-proven** at Gnosis block **49912061** (header `0x279af9016bd4923000332241a58723e65167ab0c18b4df549e3caba166018bac`): a single attacker transaction drains **all five unpaused FantasyERC20 land tokens** from `0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04` — **11,017,738.144826903614220299 tokens** (VOZ 10,659,413.592566...; EPI 283,922.900683...; ALPHA 56,513.262765...; BEAR 14,728.388812...; TEST 3,160), matching the dossier to the wei. PCL `0x1997...` remains paused (253,786.361672 tokens).

However, every drained FantasyERC20 overrides `_transfer` to require `from == tokenManager || to == tokenManager`; the `tokenManager` is the PM itself. A fork negative control confirms transfer to an EOA reverts (`FantasyERC20: token transfer not allowed between the addresses`) and only transfer to the PM succeeds. DexScreener returns **0 pairs** for every token on Gnosis/Celo/Arbitrum, and PTS on Arbitrum is role-gated (`TRANSFER_ROLE`: PM true, zero/attacker false). **Realized USD now = $0**, max $0, min capital ~$0.16 (gas/funding floor; gas itself is ~1.3e-10 xDAI), no flashloan needed, not loopable for profit, maturity 0. **NO-GO**; category `no_go`; flip only if transferability/redemption/listing or a transferable token balance appears in a legacy PM.

## 1. Dossier re-derivation against live state

**Chain/addresses:** Gnosis chain id 100 pinned block **49912061**; raw reads in `evidence/live_state_49912061.json`; code hashes in `evidence/code_hashes.json`; verified sources in `evidence/source_PredictionMarketV3.json`, `evidence/source_FantasyERC20.json`, `evidence/source_TokenERC20_celo_excerpts.json`, `evidence/role_checks.json`.

| Role | Address | Live code hash / source |
|---|---|---|
| Legacy `PredictionMarketV3` main | `0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04` | `0x6c8a2de1...e444` (22350 B); verified source lacks `nonReentrant` on `createMarket`/`_createMarket` and has no `allowedManagers` |
| Legacy `PredictionMarketV3` PM2 | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | `0x6c8a2de1...e444` (same bytecode) |
| Fixed `PredictionMarketV3_4` Gnosis proxy | `0x39E66eE6b2ddaf4DEfDEd3038E0162180dbeF340` | proxy 6284 B; impl `0x537dc41fbb4f9faa4b9d6f8e6c2eb9071274f72b` `0xaf75366c...cc1d` (14650 B); has `nonReentrant` + `allowedManagers` |
| VOZ/EPI/ALPHA/VOZTEST/PCL-Gnosis tokens | see `evidence/role_checks.json` | FantasyERC20 verified source: `_transfer require(from == tokenManager || to == tokenManager)` |
| `tokenManager` of all Gnosis land tokens | `0x503c9f...` for VOZ/EPI/ALPHA/BEAR/TEST/PCL; PM2 for VOZTEST | live calls in `live_state` |
| Celo legacy PM | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | same family; balances/pause live |
| Arbitrum legacy PM | `0x21DFb0a12D77f4e0D2cF9008d0C2643d1e36DA41` | same family; PTS role checks |

**Bug path confirmed in deployed code/source:** `createMarket` is external and calls private `_createMarket`; `marketId = marketIndex`, writes metadata, calls caller-supplied `desc.realitio.askQuestionERC20(...)` **before** `marketIndex = marketIndex + 1`. No `nonReentrant` modifier on `createMarket`; no manager allowlist (legacy `adminResolveMarketOutcome` only calls `market.manager.isAllowedToResolveMarket(market.token,msg.sender)` — attacker controls manager and returns true). Re-entering during the callback uses the same `marketIndex`; inner market sets target token + 1 wei seed; outer `_addLiquidity` credits market with PM's full target-token balance while transferring only attacker-cheap-token (no-op `transferFrom`); attacker resolves and calls `claimLiquidity` -> PM transfers full target balance to attacker contract. Verified by live fork.

**Live state at Gnosis block 49912061 (raw in `evidence/live_state_49912061.json`):**
- `PM_MAIN.marketIndex() = 354` (dossier 354; unchanged).
- `PM_MAIN` balances: VOZ `10659413592566277940616458`; EPI `283922900683034571657852`; ALPHA `56513262765535487191337`; BEAR `14728388812055614754652`; TEST `3160000000000000000000`; PCL `253786361672048055128536` with `paused()=true`; spare spam token `0x4c0a...` 110,000 raw units (`!PEPE`, 0 pairs, worthless).
- PM2 `marketIndex() = 6`; VOZTEST balance `20299000000371033471611`; + 1 raw unit spam token `Allocate debridg.xyz`; same code hash.
- Token `tokenManager()` for VOZ/PCL/VOZTEST = PM (`0x503c...` or PM2); `paused()` false for VOZ/VOZTEST, true for PCL.
- Gnosis `PM_MAIN`/`PM2`/V3_4 native balances = 0 wei (`eth_getBalance` pinned).
- Fixed V3_4 Gnosis proxy code differs and holds no legacy target tokens; source contains `nonReentrant` on trading/create and `allowedManagers`; not vulnerable.

**Fork reproduction (`evidence/fork_tests_49912061.log`, 2/2 pass):**
1. `testDrainAllUnpausedGnosisLandTokens`: for each of VOZ/EPI/ALPHA/BEAR/TEST, `pm_balance_after = 0`; marketIds `354, 356, 358, 360, 362`; attacker balances: VOZ 10,660,413.592566...; EPI 284,922.900683...; ALPHA 57,513.262765...; BEAR 15,728.388812...; TEST 4,160; `grand_total_pm_drained = 11017738144826903614220299`; `grand_total_attacker_final = 11022738144826903614220299`; fork block 49912061.
2. `testNegativeFantasyTransferRestricted`: fresh address claims 1000e18 VOZ; `VOZ.transfer(0xBEEF,1)` reverts with `FantasyERC20: token transfer not allowed between the addresses`; `VOZ.transfer(PM_MAIN,1)` succeeds (only tokenManager transfers allowed).

**Cross-chain sibling live checks (`evidence/sibling_checks.json`, `role_checks.json`):**
- **Celo legacy PM `0xDcBe79...`** at block 86002861 (3 RPCs agree): BEED `183644386027028137346780223` (183,644,386.027028...); PCL active `434413419039038324399874` (434,413,419.039038...); PCL paused `285657532155315754279627` (285,657,532.155315...); spam `$NODECOIN` 8.5e9 units (6 decimals, 0 value). tokenManager = PM for BEED/PCL active; FantasyERC20 restriction identical; DexScreener 0 pairs.
- **Arbitrum legacy PM `0x21DFb0...`** at block 535527843: PTS balance `14289642185064213427122933` (14,289,642.185064...); PTS `TRANSFER_ROLE` `0x8502...`: `hasRole(zero)=false`, `hasRole(PM)=true`, `hasRole(attacker 0xdead)=false`; no DEX pairs; attacker cannot move PTS onward.
- **Celo V3_4 fixed `0x39E66e...`** block 86002861: USDT `46290460` units (46.29046 USDT) + PTS `185423314593540363209178194` (185,423,314.593540...); not vulnerable.
- **Linea V3_4 fixed** block 32957542: old `0x756cc768...` USDC `1408161489` (1,408.161489); new `0x39E66e...` USDC `9178385609` (9,178.385609); not vulnerable.
- **Polygon V2** block 99465536: marketIndex 551 (unchanged), native balance 0; not vulnerable per dossier.
- **Ethereum V1 `0xc24a...`** block 26682722: marketIndex 15, native balance 5.242638642 ETH unchanged; no open future market verified in dossier; outcome shares are non-transferable internal balances (holder-only V1 claimVoided issue not attacker-acquirable).

**Difference table (dossier vs live):**

| Item | Dossier claim (block 49910356) | Live at block 49912061 / siblings | Difference / conclusion |
|---|---|---|---|
| Gnosis PM_MAIN code | legacy V3 22350 B, no nonReentrant | **same code hash `0x6c8a2de1...e444`** | unchanged |
| Gnosis land balances | VOZ 10,659,413.59; EPI 283,922.90; ALPHA 56,513.26; BEAR 14,728.39; TEST 3,160; PCL paused 253,786.36 | **exact same wei amounts** at pin | unchanged; not already drained |
| PM2 VOZTEST | 20,299 VOZTEST | **`20299000000371033471611`** | unchanged |
| Celo balances | BEED 183,644,386.03; PCL 434,413,419.04; PCL paused 285,657,532.16 | **exact same raw amounts via 3 RPCs**; Blockscout API showed higher values (351.9M/597.9M) | Blockscout tokenlist indexer inconsistent with `balanceOf`/raw eth_call; RPC authoritative, dossier correct |
| Arbitrum PTS | 14,289,642.185064 PTS; PM has TRANSFER_ROLE | **`14289642185064213427122933`**; PM role true, zero/attacker false | unchanged |
| Extra tokens | not mentioned | Gnosis `!PEPE` 110000 raw; PM2 spam 1 raw; Celo `$NODECOIN` 8500 tokens | Worthless spam; 0 DEX pairs; no effect on USD |
| DEX liquidity | 0 pairs on checked venues | DexScreener 0 pairs for every token across Gnosis/Celo/Arbitrum; negative control transfer restriction passed | unchanged; zero exit confirmed |
| Fixed V3_4 balances | Celo V3_4 46.29 USDT/185.42M PTS; Linea old 1,408.16 / new 9,178.39 USDC | Celo 46.29046 USDT + 185,423,314.5935 PTS; Linea 1,408.161489 / 9,178.385609 USDC | unchanged; nonReentrant/allowedManagers blocks exploit |
| Dossier confidence | MEDIUM vulnerability, LOW current cash | **vulnerability HIGH, cash exit $0 confirmed** | Re-derived; still NO-GO on exit |

## 2. Cross-chain funding and repatriation (ETH treasury)

Target is Gnosis (chain id 100); Ethereum is the treasury chain. No profit to repatriate now, but required routes are:

- **ETH -> Gnosis:** canonical **OmniBridge** Ethereum ForeignOmnibridge proxy `0x88ad09518695c6c3712AC10a214bE5109a655671` -> Gnosis HomeOmniBridge proxy `0x75Df5AF045d91108662D8080fD1FEFAd6aA0bb59`; send native ETH, receive WETH on Gnosis `0x6A023CCd1ff6F2045C3309768eAd9E68F978f6e1`. Verified ForeignOmnibridge implementation `0x8eB3...` source has no fee deduction/fee fields; protocol fee **0%**; time ~5–15 min (AMB finality), practical minimum 0.0001 ETH, Ethereum deposit gas ~$0.01. Fallback: **Relay (relay.link)** or **Across** bridge aggregator to Gnosis WETH/xDAI; or bridge DAI->xDAI canonical xDAI bridge; or CEX xDAI withdrawal (KYC, UNVERIFIED).
- **Gas-token (xDAI) acquisition:** Gnosis native gas token is xDAI. Swap WETH -> WXDAI on SushiSwap V2 pair `0x8C0C36c85192204c8d782F763fF5a30f5bA0192F` via router `0x1b02dA8Cb0d097eB8D57A175b88c7D8b47997506` (live reserves **6.740804168156582779 WETH / 9,996.727636438752846291 WXDAI**, ~$9.9k/side, deep); 0.3% fee + gas; unwrap WXDAI `0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d` or use native xDAI. For 0.0001 ETH ($0.148): swap fee ~$0.0004, L1 deposit gas ~$0.01; total ~**$0.16** all-in funding floor.
- **Gnosis -> ETH (if value existed):** swap WXDAI -> WETH on same Sushi pair 0.3%; bridge WETH via HomeOmniBridge `0x75Df...` -> ForeignOmnibridge `0x88ad...`; receive WETH on Ethereum and unwrap at `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`. Fee 0% + 0.3% swap + ~$0.2 gas; time ~5–15 min; min practical 0.0001 ETH; fallback Relay/Across or CEX (UNVERIFIED).
- **Net repatriated:** **$0** because drained tokens cannot be transferred to any DEX/EOA/bridge or sold; any bridge funding spent is pure cost. Evidence: `evidence/exit_and_bridge_checks.json`.

## 3. Private mempool / front-running

- **Gnosis has no verified Flashbots Protect / MEV Blocker / builder private endpoint.** Flashbots Protect is Ethereum mainnet; no Gnosis private-mempool RPC is verified here. Mitigation: use an **own/direct trusted RPC or private transaction path if your provider offers one**; submit the **single atomic runner deployment** (`PolkaAttackRunnerE72`) so there is no multi-transaction ordering window; set a modest gas price and verify chain id 100. Do not assume a public Gnosis RPC hides transactions.
- **Submission command:** `RPC_URL="https://rpc.gnosischain.com" EX72_TOKEN=0x8469... CONFIRM_BROADCAST=YES_BROADCAST_EX72 EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT ./run.sh --broadcast` (or set `RPC_URL` to your own node).
- **Copycat analysis:** exploit is permissionless and copyable from mempool calldata, but drained tokens have zero cash exit and are non-transferable outside PM; a copycat only denies the original attacker control/freeze and wastes gas. If tokens later became valuable, public mempool interception would be high-risk; batching/single-tx and own node are the only mitigations until a Gnosis private-mempool route exists.

## 4. Flashloan feasibility

**Conclusion: flashloan unnecessary (capital is dust: 0 principal, seed obtained free via `claimTokens()`, gas ~1.3e-10 xDAI for all five tokens).** Variants tested:

| Hypothesis | Provider/asset/amount/fee | Result |
|---|---|---|
| Atomic flashloan of seed/repay token | Not needed: every attacker contract address can call `FantasyERC20.claimTokens()` once and mint `tokenAmountToClaim = 1000e18` free; exploit only needs 1 wei seed from that balance; cheap outer token is deployed by runner. Any lender (Aave/Balancer/Uni) would add fee (5 bps/0/0.05%) for zero benefit. | **Unnecessary**; if used, cost >0 and repayment would come from non-transferable tokens -> impossible. |
| Acquisition-only flashloan | none | Not needed; 1000e18 free claim seeds all 5 tokens (five fresh attacker contracts / one per token). |
| LP/receipt/PT token flashloan | no LP/receipt token exists for FantasyERC20 (DEX pair count 0) | N/A. |
| Flashloan + collateralized loop | no lending market accepts VOZ/EPI/ALPHA/BEAR/TEST/PTS; no oracle/DEX price (0 pairs) | Impossible. |
| Non-atomic substitute / cross-chain | Celo/Arbitrum same code but drained tokens are equally non-transferable (FantasyERC20 / PTS role-gated) | No cross-chain exit or lender. |

`flashloan_feasible=false`, provider `none`, fee `$0`; no fork lender proof needed because principal is dust.

## 5. Minimum capital and loopability

- **All-in minimum:** principal **0** (1 wei seed from free `claimTokens`, new attacker address per run; note seed deposit is 1 wei of token units); gas measured fork loop all 5 tokens **9,076,221 gas** * live Gnosis gas price **14 wei** = **127,067,094 wei = 0.000000000127067094 xDAI ≈ $1.3e-10**; single-token tx ~1.8M gas < $1e-10. If funding from ETH treasury, practical minimum bridge amount 0.0001 ETH (~$0.148) + 0.3% WETH->xDAI swap (~$0.0004) + L1 gas (~$0.01) = **~$0.16 all-in**; if already holding xDAI, capital is gas dust (<$0.001). Fits **$500** budget trivially.
- **Expected net now:** **$0.00** (gross token value $0; gas cost ~$1e-10; bridge sourcing cost ~$0.16 if not already on Gnosis; no revenue). If broadcast from ETH treasury and abandon, net = **-$0.16**.
- **Loopability:** **not loopable for profit** (`loopable=false`, loops=0 profitable loops; at most 5 one-shot token drains across Gnosis main, plus PM2, Celo BEED/PCL, Arbitrum PTS). Binding constraint = **non-transferability + zero DEX/CEX liquidity**, not gas/capital. Each drain leaves attacker contract holding non-transferable tokens; cumulative profit = $0. Stop condition: no target balance / zero exit.

## 6. Maximum profit and siblings

**Optimized live max = $0** (all drained token amounts have no transferable exit; paper token count 11,017,738.144826903614220299 on Gnosis PM_MAIN + other chains listed below; DEX pairs 0; PTS role-gated; FantasyERC20 transfer restriction fork-negative-control). Max live-liquidity-capped profit = $0; min capital $0.16 from ETH (~$0.001 xDAI if local); 0 loops; maturity 0. Arithmetic in `evidence/calculations.json`.

**Sibling / duplicate table (`evidence/sibling_checks.json`, `role_checks.json`):**

| Target | Chain | Address | TVL / token balances | Estimated extractable USD | Status / evidence |
|---|---|---|---|---|---|
| Legacy `PredictionMarketV3` main | Gnosis | `0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04` | 11,017,738.144826903614220299 unpaused land tokens (VOZ/EPI/ALPHA/BEAR/TEST); PCL 253,786.361672 paused; spam !PEPE 110,000 | **$0** | **Live exploit**; fork 2/2 pass; tokens non-transferable, 0 DEX pairs |
| Legacy `PredictionMarketV3` PM2 | Gnosis | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | 20,299.000000371033471611 VOZTEST; 1 raw spam | $0 | Same exact bytecode; exploit works; VOZTEST non-transferable |
| Legacy `PredictionMarketV3` | Celo | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | BEED 183,644,386.027028...; PCL active 434,413,419.039038...; PCL paused 285,657,532.155315...; spam 8500 | $0 | Same family; FantasyERC20 tokenManager=PM; 0 DEX pairs |
| Legacy `PredictionMarketV3` | Arbitrum | `0x21DFb0a12D77f4e0D2cF9008d0C2643d1e36DA41` | PTS 14,289,642.185064... | $0 | Same family; PTS TRANSFER_ROLE PM true, attacker false; 0 DEX pairs |
| Fixed `PredictionMarketV3_4` | Celo | `0x39E66eE6b2ddaf4DEfDEd3038E0162180dbeF340` | 46.29046 USDT + 185,423,314.593540 PTS | $0 | **Not vulnerable**: `nonReentrant` + `allowedManagers` in impl `0x537dc...` |
| Fixed `PredictionMarketV3_4` old/new | Linea | `0x756cc76895B4b87aE6CFd3cB66F51b97D13131b5` / `0x39E66e...` | 1,408.161489 USDC / 9,178.385609 USDC | $0 | **Not vulnerable**: `nonReentrant` + `allowedManagers` |
| V2 instances | Polygon/Moonbeam/Moonriver | `0x60d795...`, `0xaac006...`, `0x641373...` | Polygon marketIndex 551, bal 0 (live); Moonbeam/Moonriver per dossier no open future markets | $0 | Fixed trusted Realitio/manager; no attacker callback; not exploitable now |
| V1 instances | Ethereum/Moonbeam/Moonriver | `0xc24a02d81dee67fd52cc95b0d04172032971ea10`, `0x21dfb0...`, `0xdcbe79...` | Ethereum V1 marketIndex 15, native 5.242638642 ETH (live) | $0 | `claimVoidedOutcomeShares` guard bug residual holder-only; no open future market / outcome shares non-transferable; no attacker acquisition |
| Other EX dossiers | — | — | — | — | No duplicate/overlap: only EX-72 covers Polkamarkets; Myriad V3_4 audited wave 9 fixed |

**Caps:** zero transferable exit for all land/points tokens; fixed V3_4 contracts not vulnerable; PCL paused; spam tokens worth $0; no CEX/OTC verified. A future transferable token accidentally sent to a legacy PM (or new listing/redemption of land tokens) would change maximum.

## 7. Timing, locks and maturity

- **Best execution window:** immediate/permissionless (no epoch/oracle/victim/deposit needed); no lock (`maturity_days=0`, `maturity_date=""`). One tx per target token (or 5 runner deployments / looped test).
- **Gate:** realization is gated by **future transferability/redemption/listing of the tokens** (off-chain issuer/issuer-controlled roles/listings). No permissionless way to manufacture transferability: FantasyERC20 `tokenManager` is fixed at construction (`0x503c...`/PM2), no setter; PTS `TRANSFER_ROLE` admin role is not attacker and cannot be granted by attacker. Therefore timing is **indefinite/UNVERIFIED**.
- **Dated calendar:**
  - **T0 = 2026-12-22 ~01:24 UTC (Gnosis block 49912061):** run atomic `PolkaAttackRunnerE72` deployment -> drain 11,017,738.1448 land tokens from PM_MAIN (and optionally PM2/Celo/Arb in separate txs); attacker contract holds non-transferable tokens; net -$gas dust (or -$0.16 if funding bridged from ETH); freezes legitimate user claims.
  - **T_exit = UNVERIFIED/undated:** requires token transferability/listing/issuer redemption worth >$5 gross (and > funding/gas). No on-chain event or permissionless trigger exists today. No liquidation/maturity date; tokens cannot be redeemed by design.
  - **T_repatriation:** if transferability appears, DEX/CEX exit on Celo/Gnosis/Arb then WXDAI/WETH -> OmniBridge/Sushi -> Ethereum ETH (~0.3% + bridge 0% + ~$0.2 gas, ~5–15 min); currently no route.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy PM has hidden guard/upgrade/fix; PCL paused seed mismatch | L | M | Fork tests at pin 49912061, codehash guard, tokenManager/paused preflight; PCL rejected | Low; code immutable legacy; no admin path needed |
| Market: drained tokens non-transferable/no DEX/violent price volatility/no issuer redemption | **H** | **H** | Verified source `_transfer`; fork negative control; DexScreener 0 pairs; only report $0 | **High residual; decisive NO-GO** |
| Execution: Gnosis RPC/network failure, gas-price spike, nonce/private-submission absence | L | L | Dry-run default, chain-id/balance guard, single-tx runner, abort on revert, own RPC recommendation | Low; loss = dust gas ($1e-10) or bridge fee ~$0.16 |
| MEV/front-running: copycat sees public mempool tx and copies drain | L (economically) | L | Single atomic tx; own/direct RPC; no verified Gnosis private mempool; copycat gains $0, only denial/freeze | Low value risk; do not use public mempool if tokens ever gain value |
| Bridge: OmniBridge/AMB delay/revert, WETH/WXDAI slippage, bridge pause/upgrade | M | L | Use only if cross-chain funding needed; Sushi reserves deep; fallback Relay/Across/CEX; net $0 so no bridge necessary | Low (no profit to bridge) |
| Regulatory/legal: securities/points classification, sanctions, jurisdiction, token issuer terms | M | M | Public permissionless on-chain contract; no KYC; user confirms jurisdiction; tiny cost; do not market/trade points | Medium; no profit anyway |
| Counterparty: PM admin/owner (manager/owner EOAs), PTS role admin, FantasyERC20 default admin/PAUSER_ROLE can pause or grant roles | M | M | Read-only preflight; cannot prevent admin unpause/upgrade; no attacker reliance on admin | Worst-case loss gas ~$0.00 on Gnosis (or ~$0.16 if bridging) — no principal at risk; user claims frozen on victim side |

**Worst-case loss:** **$0.00** if already on Gnosis (gas 1.3e-10 xDAI), **~$0.16** if bridging 0.0001 ETH for gas; no principal, no flashloan, no slippage. Opportunity/legal risk dominates; the exploit’s harm is to existing user claims (freeze/DoS), not attacker profit.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, env names, addresses, expected output, abort conditions, bridge/private-mempool, rollback); `script/Ex72Polka.s.sol` (Foundry script: `EX72_TOKEN`, codehash/chain/token preflight, `EX72_PREFLIGHT_ONLY`, `vm.startBroadcast(pk)`; single-tx `PolkaAttackRunnerE72`); `test/Ex72Fork.t.sol` (5-token drain + non-transfer negative control); `run.sh` (dry-run default, chain-id 100, codehash/token/paused/tokenManager checks, zero-exit guard, fork-sim); `submit.sh` (confirm + zero-exit gates); `unsigned_tx.json` (unsigned creation template, zero owner placeholder); `foundry.toml` + vendored `lib/forge-std`.
- **Exact commands:**
  - `RPC_URL=https://rpc.gnosischain.com ./run.sh --dry-run`
  - `FORK_URL=https://rpc.gnosischain.com FORK_BLOCK=49912061 ./run.sh --fork-sim`
  - Broadcast (NO-GO override): `export RPC_URL=...; export PRIVATE_KEY=0x...; export EX72_TOKEN=0x8469...; export CONFIRM_BROADCAST=YES_BROADCAST_EX72; export EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT; ./run.sh --broadcast`
  - Alternative target per token: set `EX72_TOKEN` to EPI/ALPHA/BEAR/TEST addresses.
- **Env names only:** `RPC_URL`, `PRIVATE_KEY`, `FORK_URL`, `FORK_BLOCK`, `EX72_TOKEN`, `CONFIRM_BROADCAST`, `EX72_ACK_ZERO_EXIT`. No key/key-bearing RPC URL in any file.
- **Preflight/expected output:** chain 100, PM codehash OK, marketIndex 354, tokenManager=PM, paused false, PM balance 10,659,413.592566..., realizable USD 0; dry-run preflight-only OK; fork-sim 2/2 pass with grand_total_pm_drained 11017738144826903614220299 and negative transfer restriction.
- **Abort conditions:** chain != 100; PM codehash mismatch; token code missing/paused (PCL); tokenManager != PM; PM balance 0; missing `CONFIRM_BROADCAST` or `EX72_ACK_ZERO_EXIT`; sender xDAI balance <=0.0001 xDAI; runner `drained < pmBalanceBefore` or PM balance after not 0.
- **Simulation evidence:** `../evidence/fork_tests_49912061.log`, `../evidence/broadcast_dryrun_preflight.log`.
- **Rollback/exit plan:** if deployment/drain reverts -> atomic revert, only gas lost; if drain lands -> tokens are inside attacker contract and can only be sent back to PM (`transfer(PM, amt)`); they cannot be recovered to an EOA or sold. No follow-up attempts; do not send more funds. If targeting PCL while paused, preflight aborts; seed `claimTokens()` reverts.

## 10. Verdict and reasoning

**NO-GO — category `no_go` (decisive, verified).**
- **Numbers:** expected net now **$0.00**; max live-liquidity-capped **$0.00**; min capital **$0.16** from ETH (~$0.001 xDAI if local, gas ~1.3e-10 xDAI); flashloan unnecessary; not loopable; maturity 0; confidence HIGH.
- **Blocking facts:** (1) all drained assets are non-transferable FantasyERC20 land tokens (`from==tokenManager || to==tokenManager`, `tokenManager` fixed to PM) or role-gated PTS (`TRANSFER_ROLE` not attacker); (2) DexScreener 0 pairs for every token across Gnosis/Celo/Arbitrum; no CEX/issuer redemption; verified fork negative control reverts transfer to EOA; (3) zero realizable USD (<$5 threshold); (4) PCL paused; fixed V3_4/Myriad versions not vulnerable; (5) no permissionless trigger can manufacture future liquidity/transferability.
- **What flips to GO:** (a) any one of VOZ/EPI/ALPHA/BEAR/TEST/PCL/BEED/PTS/VOZTEST becomes transferable to EOAs/DEX/CEX/issuer redeemable at ≥$5 total value (e.g., tokenManager redeploy/issuer redemption/listing) -> immediate atomic drain, `triggerable_conditional` or `executable_within_budget` if already listed; or (b) a transferable valuable ERC20 (USDC/USDT/WETH etc.) is accidentally sent to any legacy PM (`0x503c...`, `0xDcBe...` Gnosis/Celo, `0x21DF...` Arbitrum) — same reentrancy drains that token's entire PM balance permissionlessly, flipping to GO with gas-only capital; or (c) an attacker obtains `TRANSFER_ROLE`/admin (privileged, not current).
- **Residual caveats for parent:** vulnerability is genuine/high-confidence and dossier's PoC reproduces exactly; NO-GO is purely on non-transferability/zero exit (and future liquidity is UNVERIFIED), not on bug validity.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/live_state_49912061.json` | Raw JSON-RPC block header (hash `0x279af901...8bac`, ts 1797902695), code/hash reads, pinned eth_calls for PM/tokens/tokenManager/paused/balances/native balances, live gasPrice (14 wei) / head |
| `evidence/code_hashes.json` | Code size/hash for PM_MAIN, PM2, V3_4 proxy/impl, all Gnosis tokens (VOZ/EPI/ALPHA/BEAR/TEST/PCL/VOZTEST/spam) at pin |
| `evidence/source_PredictionMarketV3.json`, `source_FantasyERC20.json`, `source_TokenERC20_celo_excerpts.json` | Verified deployed source/ABI; `_transfer` restriction, legacy createMarket missing nonReentrant/allowedManagers, PTS TRANSFER_ROLE excerpts |
| `evidence/role_checks.json` | Live tokenManager/paused on Gnosis; Celo/Arb PTS `hasRole(TRANSFER_ROLE, ...)` and balances |
| `evidence/fork_tests_49912061.log` | `forge test` 2/2 pass: 5-token drain logs match dossier + FantasyERC20 transfer negative control |
| `evidence/broadcast_dryrun_preflight.log` | `./run.sh --dry-run` preflight-only output (block 49912183; same state, preflight + script trace) |
| `evidence/calculations.json` | Exact drained token balances, paper tokens across chains, USD $0, gas/capital arithmetic, min capital |
| `evidence/sibling_checks.json` | Live cross-chain sibling balances/marketIndex/code status, fixed V3_4 holdings, DexScreener 0-pair map |
| `evidence/exit_and_bridge_checks.json` | ETH<->Gnosis OmniBridge/Sushi route details, fees/time/min/fallback, exit liquidity $0 |
| `evidence/liveness.json` | Pin and live heads (ETHereum 26682631/26682704, Gnosis 49912061/49912235) |
| `evidence/unverified.md` | UNVERIFIED future transferability/listing/redemption (exact blockers), CEX/OTC, legacy V1/V2 residual |

**UNVERIFIED blockers:** future transferability/redemption/listing of drained tokens and PTS, and future off-chain utility/value (exact blocker: no on-chain mechanism for attacker to change `tokenManager` or grant `TRANSFER_ROLE`; 0 DEX pairs; no CEX listing verified). No other claim is unverified for the NO-GO verdict.
