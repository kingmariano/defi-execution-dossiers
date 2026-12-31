# EX-101 — BNBMiner Finance — BSC (chain id 56)

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:04:23Z / BSC block **141277430**
**Dossier:** `extractables/conditional/EX-101-bnbminer-finance-perpetual-miner-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug/path live and unprivileged:** BNBMiner `0xce93F9827813761665CE348e33768Cb1875a9704` `buyEggs(0x0)` converts 95% of bought eggs into `hatcheryMiners[msg.sender]`; `sellEggs()` pays the curve value of accrued eggs, resets `lastHatch` and **keeps the miners**, so the same miners re-accrue the same eggs every 30 days (`EGGS_TO_HATCH_1MINERS=2,592,000`). No role/allowlist/oracle/upgrade needed; payouts come from the pre-existing BNB pool.
- **Live state at fresh pin 141277430 (hash `0x987c…c397c3`, ts 2026-12-24T20:04:23Z):** contract balance **1.498067846649482489 BNB**, `marketEggs=17,835,769,146,103,047,919,486,723,342,535,840,282,334`, `initialized=true`, codehash `0x49537a3b…8722fda` (2,495 B) unchanged; source compiles byte-for-byte to runtime (only CBOR metadata hash differs). Deployer `0x5ce4…` still code=0x, nonce 2578; creation receipt valid.
- **Economics (live fork at pin):** optimal 2-cycle size **0.329 BNB** gives gross profit **0.098589821469643494 BNB = $45.05** after 60 days. Net after ETH↔BSC Relay bridge (0.69% in / 0.45% out), live gas 0.05 gwei and 3 txs = **$43.10 to ETH treasury**, all-in min capital **$151.31** (fits $500). Optimal 5-cycle (150 d, 0.679 BNB) nets **$227.49** (capital $312.28); 12-cycle (360 d, 0.763 BNB) nets **$401.19** (capital $350.93) — used as `max_profit_usd`.
- **Gate/maturity:** each sell needs ≥30 days since `lastHatch`; immediate `sellEggs` reverts (fork negative control), so atomic flashloans are impossible. First profitable exit is cycle 2 at **2027-02-22T20:04:23Z** (60 d) -> **maturity_gated**. No permissionless way to shorten block-time gate.
- **Why GO:** real unprivileged path, live state/pool, net ≥$5 after all costs, capital ≤$500, asset/exits liquid. Main risk is other miners draining/decaying the finite 1.498 BNB pool during the 60-day lock (active balance history: 1.5259 BNB at dossier pin -> 1.4981 BNB now; worst-case loss = locked principal ~$150 + ~$2 costs).
- **Dust sibling:** GooseFarmFinance `0x3f54…` holds **0.001584924997511474 BNB ($0.724)** total; 2-cycle 0.00037 BNB fork profit 0.000110220256512667 BNB ($0.050) — excluded from GO (pool worth <$5).

## 1. Dossier re-derivation against live state

**Pins / raw calls:** dossier pin `141010400` (header hash `0xe8696e55…389d53`, ts 1798022436 = 2026-12-23T00:00:36Z) and fresh pin **141277430** (`0x86bb8f6`, header hash `0x987c767342589baba88e139c7b8abda023ecee8f5761349c9e51d9f0b4c397c3`, ts 1798142663 = 2026-12-24T20:04:23Z). Raw RPC responses and calls saved in `evidence/bsc_live_rpc_reads.json`. Gas price at pin `eth_gasPrice = 50,000,000 wei = 0.05 gwei`.

| Role | Address | Live at block 141277430 | Dossier check |
|---|---|---|---|
| BNBMiner (core) | `0xce93F9827813761665CE348e33768Cb1875a9704` | runtime 2,495 B, keccak `0x49537a3bd202d29c6a826116734fbd183e10dee1e4684efdf3c3612e38722fda`, balance **1,498,067,846,649,482,489 wei**; `initialized()=true`; `marketEggs()=17,835,769,146,103,047,919,486,723,342,535,840,282,334`; `ceoAddress=ceoAddress2=0x5ce4c97c4ab2de8698a5ca2c277f8e2cb468e71a`; `EGGS_TO_HATCH_1MINERS()=2,592,000` | codehash/bytecode/deployer unchanged; balance −0.027781599 BNB, `marketEggs` +679.1e36 vs dossier pin (normal other-miner sells/buy) |
| GooseFarmFinance (sibling) | `0x3f542935598ca932A4a7279e30d797aca1e110b1` | runtime 2,495 B, keccak `0xb9e5fa3a48e8bcc0b96b1cdce894ce971ca017e070c42678a3c7f924a53a7151`, balance **1,584,924,997,511,474 wei**; `initialized()=true`; `marketEggs()=2,592,480,647,362,330,865,068,919`; `EGGS_TO_HATCH_1GOOSE()=86,400` | unchanged vs dossier; dust <$5 |
| Unverified peripheral (nonce 2535) | `0x364f7a2bd832947b442f8a891b0ff7641d1eae5b` | 13,696 B, codehash `0x1774ff86…8f95e47`, balance **0** | unchanged; no value |
| Deployer EOA | `0x5ce4c97c4ab2de8698a5ca2c277f8e2cb468e71a` | code `0x`, nonce **2578**, balance 0.016784 BNB | matches dossier; creation tx `0x4ef9c46f…ca5341` receipt block 5,913,143 -> BNBMiner |

- **Source/code verification:** Etherscan V2 `getsourcecode` live returns verified `BNBMiner`/`GooseFarmFinance` solc **v0.4.26+commit.4563c3fc**, optimizer 1 runs 200 (`evidence/etherscan_BNBMiner_getsourcecode.json`, `etherscan_GooseFarmFinance_getsourcecode.json`). Compiling saved source with solc 0.4.26 `--bin-runtime --optimize` produces 2,495-byte runtime matching deployed bytecode except the final CBOR metadata hash (first diff at byte 2462 of 2495; executable opcodes identical). Bug code path exact: `buyEggs` computes `eggsBought = calculateEggBuy(msg.value, address(this).balance - msg.value) * 95/100`, credits `claimedEggs[msg.sender]`, calls `hatchEggs(ref)` -> `newMiners = eggsUsed / EGGS_TO_HATCH_1MINERS`; `sellEggs` computes `hasEggs = getMyEggs()` (capped at 30 days * miners), pays `eggValue * 95/100` to sender plus 5% to ceoAddress/ceoAddress2, sets `claimedEggs=0`, `lastHatch=now`, adds `hasEggs` to `marketEggs`, **does not reduce `hatcheryMiners`**. No owner sweep/pause/upgrade path; 5% fee only.
- **Fork proof at fresh pin 141277430 (6/6 pass; `evidence/fork_test_fresh.log`):** immediate `sellEggs` after buy reverts (`immediate_sell_success=false`, `getMyEggs_immediate=0`); buy 0.329 BNB + 2×30-day sells -> **+0.098589821469643494 BNB**; dossier size 0.5 BNB 2-cycle -> +0.085169347626438676 BNB (fresh state; dossier pin was +0.08804938196); 0.679 BNB 5-cycle -> +0.508163672064402131 BNB; 0.763 BNB 12-cycle -> +0.891215850162156015 BNB; Goose 0.00037 BNB 2-cycle -> +0.000110220256512667 BNB.
- **State history (`bnbtminer_state_history` in raw JSON):** block 141010400 1.525884447 BNB; 141080000 1.489013535 BNB; 141220000 1.488606951 BNB; 141277430 1.498067847 BNB -> pool is active/declining on net, not frozen; still 1.498 BNB at pin.

### Difference table

| Dossier claim | Live observation at 141277430 | Difference / correction |
|---|---|---|
| Pin 141010400; BNBMiner balance 1.525884447073161909 BNB; marketEggs 17,104,663,943,805,769,519,176,235,030,854,467,984,282 | Balance 1,498,067,846,649,482,489 wei; marketEggs 17,835,769,146,103,047,919,486,723,342,535,840,282,334 | State advanced 267,030 blocks (~1.39 d); balance −0.0278166 BNB, marketEggs rose; bug/code unchanged |
| 2-cycle 0.5 BNB profit 0.088049381960897713 BNB | 0.085169347626438676 BNB at fresh pin (exact model matches dossier value on dossier state) | −0.00288 BNB ($−1.32) due state change; optimized fresh x=0.329 gives 0.098589821469643494 BNB |
| 5-cycle 0.5 BNB profit 0.504152302042020419 BNB | fork 5-cycle optimal x=0.679 at fresh pin = 0.508163672064402131 BNB; 0.5 BNB at fresh state would be slightly lower | Confirms mechanism; optimized size/state differs |
| GooseFarmFinance 2-cycle 0.00037 BNB profit 0.000110220256512667 BNB; balance 0.001584925 BNB | Exact same balances/marketEggs/code; fork profit 110,220,256,512,667 wei | No change; total pool $0.724 < $5 |
| "gas negligible (~0.0002–0.0005 BNB total)" | Measured call gas: buy 133,284, each sell 72,448; modeled txs 155k + 94k/sell; 2-cycle total 343,000 gas × 0.05 gwei = 1.715e-5 BNB = $0.0078 | Live gas is ~10–30x cheaper than dossier bound; still material only in extreme spike |
| Source verified solc 0.4.26 | Verified source + compiled runtime matches deployed code except metadata hash; codehash identical | Confirmed |
| 0.5 BNB "optimal" | Live optimization: 2-cycle optimum 0.329 BNB ($45.05 gross), 5-cycle optimum 0.679 BNB ($232.18 gross), 12-cycle optimum 0.763 BNB ($407.20 gross) | Dossier did not optimize; use live sizes |
| Dossier BNB $450.82676705 | Live BNB **$456.9045182** (ETH $1530.243403) at 2026-12-24T20:10Z | Price +1.35% |

**Still present/reachable?** Yes at fresh pin: initialized, codehash unchanged, no proxy/admin/pause, public `buyEggs`/`sellEggs` callable by any EOA; fork test drained exact BNB to `0xA11CE`.

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes saved in `evidence/relay_bridge_quotes.json` (Relay quote/v2, read-only dummy user):
- **ETH → BSC (BNB gas + principal):** Relay native ETH → native BNB, live sample **0.15 ETH ($229.42) → 0.499103776225697567 BNB ($227.84)**, `totalImpact -0.69%`, time estimate **1 s**, deposit contract on Ethereum `0x4cd00e387622c35bddb9b4c962c136462338bc31` (chain id 1); 0.25 ETH quote 0.831922876983261257 BNB, impact -0.68%, 1 s. Use ~0.10 ETH input for 0.329 BNB + gas. This obtains the **BNB gas token directly** (also principal). Failure modes: solver/quote expiry/refund, source gas spike. Fallback: Stargate (LayerZero) ETH/USDC→BNB, CEX (Binance) ETH→BNB withdrawal (KYC/minimum), or canonical bridges; exact fallback quotes UNVERIFIED.
- **BSC → ETH (repatriate BNB principal + profit):** Relay native BNB → native ETH, live sample **0.4 BNB ($182.60) → 0.118853190826674959 ETH ($181.78)**, `totalImpact -0.45%`, time estimate **4 s**, deposit contract on BSC `0x4cd00e387622c35bddb9b4c962c136462338bc31` (chain id 56). For 2-cycle exit 0.4275726714696435 BNB → **0.12704594078613185 ETH = $194.41**. Fallback: Stargate BSC→Ethereum, CEX BNB deposit/ETH withdrawal, or hold BNB; exact fallback quotes UNVERIFIED.
- **Net repatriated value:** 2-cycle gross $45.05 − entry cost $0.98 − exit cost $0.95 − gas $0.008 = **$43.10 net to ETH treasury**. 5-cycle: $232.18 − $2.03 − $2.63 − $0.014 = **$227.49**. 12-cycle: $407.20 − $2.28 − $3.67 − $0.029 = **$401.19**. No wrapped-asset exposure beyond bridge quote; BNB/ETH are canonical assets.

## 3. Private mempool / front-running

- **Private route (BSC):** submit through a private/low-latency BSC endpoint, not a public mempool: bloXroute BSC Protect/BDN (subscription), 48Club validator RPC/private route, NodeReal MegaNode private mempool, or your own BSC node; set env `PRIVATE_RPC_URL` (chain id 56 checked) and run `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<...> ./run.sh buy --broadcast` (and `sell --broadcast`). No private endpoint URL/key is hardcoded. If no private RPC is available, wait for low activity / split tx / own node; BSC has validator-visible mempool/FCFS risks.
- **Copycat/front-run analysis:** calls are public, no secret/signature. A copycat seeing `buyEggs` can buy the same curve, but that mostly pays the pool/CEO fees and shares the already-finite 1.498 BNB pool. The real competition is other existing miners calling `sellEggs` during the 30-day lock, moving balance/marketEggs and reducing your later payouts (balance changed −0.028 BNB over 1.39 d before pin). The buy/sell sequence is non-atomic and cannot be stolen in one tx. Worst-case loss is the locked buy principal (0.329 BNB ≈ $150.35) plus ~$2 bridge/gas, not only foregone profit.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee / live pin read | Result / math |
|---|---|---|
| 1. Atomic flashloan of required asset | BSC EVM lender checked live: **PancakeSwap V2 WBNB/USDT pair `0x16b9a82891338f9ba80e2d6970fdda79d1eb0dae`** (code 14,981 B, verified PancakePair v0.5.16) holds **13,550.041251531744 WBNB** ($6.19M) at pin; pair source fee = `25/10000 = 0.25%` (verified source, `etherscan_pancake_pair_getsourcecode.json`); token0=USDT, token1=WBNB. Borrowing 0.33 WBNB costs ~0.000825 WBNB ($0.38) fee + needs 0.330825 WBNB repayment in same tx. | **Impossible**: `buyEggs` converts all BNB into internal miners and sends 5% fees; `getEggsSinceLastHatch` is `min(2,592,000, now-lastHatch)*miners`, so immediately after buy `getMyEggs()=0`; `sellEggs` at 0 accrued eggs reverts in `calculateTrade` (div by rt=0). Fork negative control confirms revert. No same-tx repayment path; fee math irrelevant because principal cannot be recovered atomically. |
| 2. Acquisition-only flashloan | Borrow 0.329 WBNB -> unwrap to BNB -> `buyEggs`; repay from exit proceeds same tx | **Impossible**: no same-tx exit; 30-day time gate (`block.timestamp` cannot be advanced within a tx); would need flashloan to span 60 days. |
| 3. LP/receipt/PT token flashloan | No LP/receipt/PT token exists; `hatcheryMiners` is a non-transferable internal mapping with no transfer function/market | **Not applicable**: cannot borrow or sell a miner position token; only the same EOA's `sellEggs` after time accrual. |
| 4. Flashloan + collateralized loop | BSC money markets could lend against collateral but exploit requires holding 0.329 BNB for 60 days with no atomic loop; budget $500 already covers $151.31 all-in | **Unnecessary/impossible atomically**: no atomic loop; own capital fits budget; borrowed-collateral funding adds interest/liquidation risk and cannot change 30-day gate. |
| 5. Cross-chain / non-atomic substitute | Own BNB funded via Relay ETH→BSC (live 0.69%, 1 s) or CEX; hold 60 days; sell every 30 days; exit BNB→ETH via Relay (0.45%, 4 s) | **Best funding = own capital $151.31** (2-cycle optimal) from ETH treasury via Relay; fits $500 with $348 headroom. |
| **Final determination** | — | **Impossible atomically; flashloan unnecessary for capital because min capital $151.31 < $500; flashloan_feasible=false, fee avoided $0.** For 5/12-cycle strategies min capital $312.28/$350.93 also fits $500. |

## 5. Minimum capital and loopability

- **All-in minimum capital (2-cycle optimized, recommended):** principal 0.329 BNB ($150.32) + live gas 1.715e-5 BNB ($0.008) + ETH→BNB Relay impact 0.69% ($0.985, included in $151.314 input) -> **$151.31** upfront (including entry fee; exit fee $0.95 expected paid from proceeds). Fits **$500** with ~$348 headroom. 5-cycle min capital **$312.28**; 12-cycle **$350.93**; all fit $500.
- **Loopability:** **true** — after buy, `sellEggs` can be called once per ≥30 days indefinitely while keeping the same miners. Each sell increases `marketEggs` and decreases balance, so payout/loop decays; fork-verified series for x=0.763 BNB over 12 cycles: cumulative profit 0.891215850162156 BNB (exact per-cycle model in `calculations.json`; 2-cycle optimum x=0.329 has a loss on cycle 1 paid from the same miners and turns cumulatively positive at cycle 2). Stop condition: stop when next payout net < tx gas (<~0.00005 BNB) or pool balance falls below useful amount/competitor drains it. Binding constraint is **time (30-day accrual)** and finite pool 1.498 BNB, not capital.
- **Strategy table (live state, price $456.9045182, ETH $1530.243403; all costs incl entry/exit Relay quote impacts & live gas):**

| Strategy | Buy BNB | Cycles / maturity | Fork gross profit BNB | Gross USD | Entry+exit costs+gas | **Net USD to ETH treasury** | Min capital USD |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2-cycle optimal | 0.329 | 2 / 60 d | 0.098589821469643494 | $45.05 | $1.94 | **$43.10** | **$151.31** |
| 2-cycle dossier size | 0.500 | 2 / 60 d | 0.085169347626438676 | $38.91 | $2.80 | $36.10 | $229.96 |
| 5-cycle optimal | 0.679 | 5 / 150 d | 0.508163672064402131 | $232.18 | $4.68 | **$227.49** | $312.28 |
| 12-cycle optimal | 0.763 | 12 / 360 d | 0.891215850162156015 | $407.20 | $5.98 | **$401.19** | $350.93 |

## 6. Maximum profit and siblings

- **Optimized max (12-cycle test, 360-day horizon):** x=0.763 BNB, gross 0.891215850162156015 BNB = $407.20; net after entry bridge $2.28 + exit bridge $3.67 + gas $0.03 = **$401.19**, min capital $350.93 (<$500). Arithmetic: fork profit from `BnbMinerFreshFork.t.sol::testForkFresh_Optimal12Cycles`; exact model in `evidence/calculations.json`; exit 1.654151700162156 BNB × 0.297132977 ETH/BNB = 0.491503019 ETH.
- **Theoretical ceiling / caps:** contract balance at pin is **1.498067846649482489 BNB** ($684.5); with optimal tiny buy and infinite time the attacker could approach ~0.95×pool minus fees (~$650), but that requires extremely long time and assumes competitors never drain; practical/verified 12-cycle cap **$401.19** is used for `max_profit_usd`. Exit liquidity is not a cap (BNB native, Relay 0.4 BNB quote deep; BSC DEX/centralized liquidity abundant). Cap = finite pool 1.498 BNB and 30-day decay/competition.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity at pin | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| BNBMiner (primary) | BSC | `0xce93F9827813761665CE348e33768Cb1875a9704` | 1.498067846649482489 BNB ($684.5); `marketEggs` 1.7836e40 | 2-cycle $43.10 net; 12-cycle max $401.19 net | LIVE, codehash unchanged, initialized, no admin sweep; GO maturity_gated | `bsc_live_rpc_reads.json`, `fork_test_fresh.log`, `calculations.json` |
| GooseFarmFinance | BSC | `0x3f542935598ca932A4a7279e30d797aca1e110b1` | 0.001584924997511474 BNB ($0.724) | max pool <$0.72; 2-cycle fork profit $0.050 | LIVE, same deployer nonce 0, 1-day cycles, dust | `bsc_live_rpc_reads.json`, `fork_test_fresh.log` |
| Peripheral nonce 2535 | BSC | `0x364f7a2bd832947b442f8a891b0ff7641d1eae5b` | 0 BNB; 13,696 B unverified | 0 | no value; not BNBMiner family | `bsc_live_rpc_reads.json` |
| Other chains / factories / same code | — | — | — | 0 discovered | deployer is EOA, direct CREATE nonce 67 & 0; no factory/proxy; dossier nonce sweep 0..2577 covered | `siblings_overlap.json` |
| Duplicate/overlap checks | all 223 dossiers + prior EX-01..83 | — | — | — | Only EX-101 for BNBMiner/Goose; EX-165 cites EX-101 only as same class (Quantum Unit separate protocol); no prior report duplicate | `siblings_overlap.json` |

## 7. Timing, locks and maturity

- **Gate:** `getEggsSinceLastHatch` caps accrual at `EGGS_TO_HATCH_1MINERS=2,592,000 s` (30 days) after each `lastHatch`; not permissionlessly triggerable faster. First cycle pays 0.3467 BNB on 0.329 buy (below principal: net −0.153 BNB at cycle 1 for x=0.5; x=0.329 cycle1 recovers only part). Profitable cumulative exit requires **2 cycles = 60 days**.
- **Exact maturity:** buy at T0 pin 2026-12-24T20:04:23Z; cycle-1 sell earliest 2027-01-23T20:04:23Z; cycle-2/breakeven-profit sell earliest **2027-02-22T20:04:23Z** (`maturity_days=60`). 5-cycle maturity 2027-05-23T20:04:23Z; 12-cycle 2027-12-19T20:04:23Z.
- **Dated calendar:** T0: fund signer via Relay ETH→BSC (~1 s) to 0.329+ BNB; preflight `./run.sh status`; `./run.sh buy --broadcast` (buyEggs, ~155k gas). T0+30 d: `./run.sh sell --broadcast` (allowed once `getMyEggs()>0`; ~94k gas). T0+60 d: second `sell --broadcast` -> cumulative +0.098589821 BNB; then Relay BNB→ETH (~4 s) to treasury. T0+90/120/150 d for 5-cycle; etc.
- **Shorten/bypass:** none: no early-withdraw/borrow against miners, `hatcheryMiners` internal/non-transferable, no secondary market; only option is smaller slice (smaller x reduces principal but also requires same 60-day minimum to profit). Can exit earlier at a loss if needed.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgraded/fixed/paused, hidden guard, reentrancy | L | H | Verified source/runtime match; codehash fixed at pin; no proxy/admin; fork 6/6 pass; immutable 0.4.26 contract | Immutable code; no upgrade risk; only EOA ceo receives 5% fee |
| Market: BNB price moves during 60-360 d lock; finite pool drained by other miners | H (pool activity) | M | Track balance/marketEggs; choose shorter 2-cycle; worst-case loss bounded by principal $150; monitor and exit after cycle 2 | Pool 1.498 BNB finite; other miners actively sell (−0.028 BNB/1.39 d observed); profit may shrink or fail if drained |
| Execution: gas spike, RPC error, nonce/order, wrong chain, key handling | L/M | L | run.sh chain id 56 checks, preflight balance/state, dry-run default, CONFIRM_BROADCAST + PRIVATE_RPC_URL gate, keys from env only | Gas even 60× live (3 gwei) <$0.50; key handling user responsibility |
| MEV/front-running/copycat: public calls seen; others buy/sell same curve; copycat | M | L | Private BSC route env; buy/sell separated by 30 days; copycat cannot steal existing miners; low absolute pool | Copycats/other miners dilute pool and increase marketEggs; no secret protection |
| Bridge: Relay solver/quote failure, minimum, wrapped asset, fallback | L | M | Live 0.15 ETH→BNB and 0.4 BNB→ETH quotes; fallback Stargate/CEX; principal small; do not bridge all at once if nervous | Relay dependent on solver/quote; fallback fees not quoted; refund/retry needed |
| Regulatory/legal: exploiting insolvent Ponzi; KYC/AML/sanctions; jurisdiction | L/M | M | Authorized security research; no fabricated identity; comply with local law/disclosure; avoid CEX if KYC constraints | Legal/ethical review; protocol is a 2021 Ponzi with no recourse |
| Counterparty/admin: ceoAddress/ceoAddress2, deployer, no admin sweep | L | L | Both ceo addresses are same EOA `0x5ce4…` with code 0; functions only pay 5% fee; no sweep function; verify state preflight | No admin action can pause/fix but dev fee reduces payout 5% (already in model) |
| Token behavior: BNB native (no transfer fee/blacklist); BSC gas token | L | L | Native BNB only; exact balance deltas verified in fork; TVL/limit check | None material |

- **Worst-case loss:** if buy lands and pool is drained/price crashes, principal 0.329 BNB ($150.35) can be partially/fully lost plus gas $0.008 + entry bridge cost ~$0.98 + failed exit/retry ~$1 => **≈$152.3** for 2-cycle strategy (all-in capital); for 12-cycle strategy worst case ≈$352. Do not risk funds beyond budget.

## 9. Execution package

`broadcast/` files:
- `README.md` — exact addresses, env var names only, commands, expected output, abort conditions, bridge/private-mempool routes, rollback/exit.
- `run.sh` — guarded runner: default status read-only; `buy`/`sell` dry-run via `forge script` simulation; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL`; checks RPC chain id 56; `PRIVATE_KEY` only from env, never echoed; checks initialized/marketEggs/balance/getMyEggs.
- `submit.sh` — wrapper to `run.sh`.
- `foundry.toml` — standalone Foundry config (no vendored libs).
- `script/Buy.s.sol` — `vm.startBroadcast(pk)` + `buyEggs{value: BUY_AMOUNT_WEI}(0x0)`; reads `PRIVATE_KEY`, `BUY_AMOUNT_WEI` from env; checks chain 56 & initialized.
- `script/Sell.s.sol` — `vm.startBroadcast(pk)` + `sellEggs()`; reads `PRIVATE_KEY` from env; checks chain 56 & initialized.
- `unsigned_txs.json` — chainId 56 unsigned calldata templates for buy (`0xdb663865…` value 0.329 BNB) and cycle1/2 sells (`0x3955f0fe`), placeholders for from/nonce.

Exact commands:
```sh
cd execution-campaign/reports/EX-101-bnbminer-finance-perpetual-miner-drain/broadcast
export RPC_URL=<BSC_READ_RPC>            # env only; no key in URL/file
./run.sh status                          # read-only preflight
export PRIVATE_KEY=<YOUR_KEY>            # env only
export BUY_AMOUNT_WEI=329000000000000000 # optional default
./run.sh buy                             # dry-run simulation only
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=<PRIVATE_BSC_RPC> # private route
./run.sh buy --broadcast                 # real broadcast only when ready
# wait >=30 days; ./run.sh sell --broadcast; wait >=30 days; ./run.sh sell --broadcast
```
- **Preflight/expected output:** `run.sh status` live test printed `chain=56 contract=0xce93… initialized=true marketEggs=<uint> contractBalanceWei=<uint>` (`evidence/broadcast_status_dryrun.log`). Buy broadcast emits receipt; signer `hatcheryMiners` increases; after 2 sells signer BNB +0.098589821 BNB at fork state. `run.sh buy` without `PRIVATE_KEY` aborts (`evidence/broadcast_guard_abort.log`).
- **Simulation evidence:** `evidence/fork_test_fresh.log` (6/6 tests at block 141277430), `evidence/broadcast_build.log` (standalone Forge compile success).
- **Abort conditions:** wrong chain id (RPC or private RPC), unset key/confirm/private RPC, `initialized=false`, `marketEggs=0`, sender balance ≤ buy amount, `getMyEggs()==0` on sell, Forge revert, contract codehash/state changed.
- **Rollback/exit:** no contract rollback; if buy lands but later sell fails, wait for accrual/check `lastHatch`; if pool drained accept residual; exit BNB via Relay or hold; if bridge fails funds remain at source/refund and retry/fallback. Never call sell immediately after buy (reverts).

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Decisive numbers: live unprivileged `buyEggs`/`sellEggs` path on immutable verified contract holding **1.498067846649482489 BNB**; fork-proven 2-cycle optimized x=0.329 BNB yields **0.098589821469643494 BNB gross ($45.05)**, **$43.10 net to ETH treasury** after live Relay bridge/gas; all-in min capital **$151.31** ≤ $500; asset liquid and exit verified (Relay BNB→ETH 0.45%, 4 s). It is **not** `executable_within_budget` because the first profitable exit requires **60 days** (cycle 2; cycle 1 loses principal) and the 30-day accrual cannot be shortened or flashloaned; hence `maturity_gated`, maturity **2027-02-22T20:04:23Z**. Max 12-cycle net **$401.19**. What would flip to NO-GO: pool drained below ~0.1 BNB / balance decline makes 2-cycle net <$5; BNB price collapse or bridge route loss/fees > profit; contract state changes (`initialized=false`, codehash change). What would change to `executable_within_budget`: none without a time travel/permissionless timestamp bypass (none exists in contract).

Residual caveats for parent: (1) state is active — balance/marketEggs moved slightly after our pin; re-run `status` and replan size if executing; (2) fallback bridge quotes (Stargate/CEX) and full nonce sweep not re-run (UNVERIFIED) — not verdict-decisive; (3) 12-cycle max depends on 360-day horizon; theoretical infinite-time ceiling ~$650 not claimed; (4) legal/ethical review of extracting from a 2021 Ponzi with no users' consent.

## 11. Evidence index

- `evidence/bsc_live_rpc_reads.json` — raw BSC RPC reads at dossier pin 141010400 and fresh pin 141277430: block headers, code/codehash/size, balances, eth_calls (initialized, marketEggs, ceos, EGGS_TO_HATCH, getBalance), creation tx/receipt, deployer nonce, lender pair balance/reserves, 5-point balance history.
- `evidence/fork_test_fresh.log` — 6/6 Forge fork tests at block 141277430 (immediate sell revert; 0.329/0.5 BNB 2-cycle; 0.679 BNB 5-cycle; 0.763 BNB 12-cycle; Goose dust) with exact profits and gas.
- `evidence/BnbMinerFreshFork.t.sol` — authored fork test source.
- `evidence/calculations.json` — exact integer/float arithmetic, strategy table, bridge rates, gas, flashloan math.
- `evidence/prices_llama.json` — DefiLlama prices at 2026-12-24T20:10Z (BNB $456.9045182, ETH $1530.243403).
- `evidence/relay_bridge_quotes.json` — raw Relay ETH→BNB (0.15/0.21/0.25 ETH) and BNB→ETH (0.4 BNB) quote responses (later no-key throttle responses retained).
- `evidence/etherscan_BNBMiner_getsourcecode.json`, `etherscan_GooseFarmFinance_getsourcecode.json`, `etherscan_pancake_pair_getsourcecode.json` — live verified sources (including pair 25/10000 fee proof).
- `evidence/pancake_v2_pair_read.json` — pair/reserve read snapshot.
- `evidence/siblings_overlap.json` — grep results for exact addresses/names/family/duplicates across dossiers/reports.
- `evidence/broadcast_build.log`, `evidence/broadcast_status_dryrun.log`, `evidence/broadcast_guard_abort.log` — standalone compile, status read-only dry-run, and guard abort logs.
- **UNVERIFIED:** fallback Stargate/CEX bridge quotes (only Relay live quotes captured); full deployer nonce sweep 0..2577 (dossier evidence; we verified deployer code=0, nonce 2578, creation receipt for BNBMiner, Goose balance/codehash, peripheral 0 value); exact future gas price (live 0.05 gwei used, sensitivity noted); theoretical infinite-cycle ceiling.
