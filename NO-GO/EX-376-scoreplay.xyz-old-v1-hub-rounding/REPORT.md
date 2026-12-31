# EX-376 — ScorePlay.xyz old Base V1 LBC hub — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:30:30Z / Base block 77073274 (`0x160e49b9f4edb054c7ef108c8c135c2e8b54f79c3abcfc88f665a5d48a700599`)
**Dossier:** `extractables/executable_now/EX-376-scoreplay.xyz-old-v1-hub-rounding.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The bug is real and still live** at fresh Base pin 77073274: old V1 LBC hub `0x8aCe76Ce…fBD0D` prices `buyTokens(kasd2, lots)` with a 1e18 truncation in delegate library `0x8896…`, so two `buyTokens(kasd2, 5e17)` calls with `msg.value=0` mint `1e18 kasd2` free; `sellTokens(kasd2,1e18)` then pays native ETH net of 2.5% fee. Fresh fork test PASS: 17 cycles extract `118,511,250,000,000` wei = `0.00011851125 ETH`.
- **Live state is unchanged from the dossier pin** (hub WETH `408,402,250,089,996` wei; `lbcs(kasd2).ethBalance` `124,000,000,000,000` wei; `kasd2` totalSupply `41e18`; hub not paused; two LBCs; WETH/ETH unchanged).
- **Corrected live economics:** gross `$0.18437` at $1,555.72/ETH; measured Base L2 gas `$0.05304` + L1 data fee `$0.00004`; net **$0.1313** with Base gas pre-funded, or **$0.0705** all-in from the ETH treasury after Relay round-trip fixed fees (~$0.0608). The **gross ceiling $0.184 is below $5 even at zero gas/bridge**, so the verdict is decisively **NO-GO**.
- **Flashloan:** unnecessary (principal is exactly 0 wei; gas ~$0.053). No capital lock, no loop (one-time 124e12 bucket; 18th sell reverts; 2.45e12 dust remains). Max profit = $0.1313 optimistic / $0.0705 all-in; min capital ~$0.053 gas-only or ~$0.114 all-in with Relay bridge fixed fees.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** ScorePlay.xyz old Base V1 LBC hub family, Base (chain id 8453). Target hub `0x8aCe76Ce99032d3F74a12b1258aa645D889fBD0D` (runtime **21,888 B**, codehash `0x4cc633878e0d5b5eb4b2f5f9468a5d34cb7c9a41ec8a965c1da1ce686d480da3`), child `kasd2` `0x73a373609e0E74cF01CbA0071e89dF86C3254f28` (5,550 B, codehash `0x481f2ddc3780494929ef432c80eb38299801fd44adbef4d6970c305bc5c1a8b5`, name `kasd2`, symbol `fkjds`, 18 decimals, totalSupply `41e18`), pricing delegate library `0x88962780c28F04ac9442A4C33910C99afAfBFec1` (3,023 B, codehash `0xff7ce5e18f77ead59bf4fd871158a29c25a581345f997bff7214b114ee13fbe8`), WETH `0x4200000000000000000000000000000000000006`, tax wallet `0x2b9eBaedE84f9C3F56327905b2e9189721cEe11f` (EOA, 0 WETH at pin).
- **Exact bug path in deployed code (fork trace at pin):** `buyTokens(kasd2, 5e17)` reads `kasd2.totalSupply()=41e18`, `delegatecall 0x8896::calculatePurchaseCost(61e18, 5e17)` returns `0` (1e18 whole-token truncation), `WETH.deposit{value:0}()`, `kasd2.mint(attacker, 5e17)`, `WETH.transfer(taxWallet, 0)`. Two calls mint `1e18 kasd2` for 0 ETH. `sellTokens(kasd2,1e18)` calls `delegatecall 0x8896::0x76e2a4b3` -> gross `7,150,000,000,000` wei, burns `1e18` kasd2 from caller, pays `178,750,000,000` wei WETH (2.5%) to taxWallet, unwraps and sends `6,971,250,000,000` wei native ETH to caller. 17 cycles succeed; the 18th reverts when `lbcs(kasd2).ethBalance` would go negative.
- **Live state read (raw in `evidence/rpc_state.json`, decoded `evidence/calculations.json`):** `hub.getTotalLBCs()=2`; `getLBCs()=[kasd, kasd2]`; `lbcs(kasd2)`: id=1, `ethBalance=124,000,000,000,000`, initMcap=1, boughtBack=20e18, liquidityDeployed=false, eliminated=false, paused=false; `lbcs(kasd)`: id=0, `ethBalance=408,000,000,000,000`, liquidityDeployed=true (buy/sell blocked); `hub.paused()=false`; `WETH.balanceOf(hub)=408,402,250,089,996`; `ruggedEthBalances(kasd)=284,402,250,089,996` (role-gated); `WETH.balanceOf(taxWallet)=0`; `kasd2.balanceOf(hub)=0`.
- **Is the bug still present / path reachable?** Yes. Fresh fork test `test_exploit_old_v1_hub_zero_cost_buy_rounding` PASS at block 77073274 (`evidence/fork_test.log`): cycles=17, `attacker_eth_net_wei=118,511,250,000,000`, hub WETH `408,402,250,089,996 -> 286,852,250,089,996`, `lbc ethBalance 124,000,000,000,000 -> 2,450,000,000,000`. No proxy/admin pause; no guard added.
- **Dossier vs live difference table:**

| Claim | Dossier (pin 76546500, ts 1798499675) | Live fresh (pin 77073274, ts 1798605030) | Reconciliation |
|---|---|---|---|
| Hub runtime codehash | `0x7c1ce46481e9...` (21,888 B) | **`0x4cc633878e0d...`** (21,888 B) | Dossier codehash prefix not reproducible on-chain; length matches and same 17-cycle path executes on live bytecode (fork PASS). Dossier hash error, not a state change. |
| Hub WETH / lbc ethBalance | 408,402,250,089,996 / 124,000,000,000,000 wei | identical | unchanged |
| kasd2 totalSupply / flags | 41e18; liq=false, elim=false, paused=false | identical | unchanged |
| ETH price | $1,560.1426628 -> net $0.1849 | $1,555.72 (Coinbase) / $1,554.64 (DefiLlama) -> gross **$0.18437** | price difference only |
| Gas vs gain | "gas may approach or exceed $0.18" | measured fork gas 5,681,721 * 6,000,000 wei = **$0.05304** + L1 $0.00004 | Dossier overstated gas at current Base gas; net still tiny ($0.07 all-in / $0.13 gas-pre-funded) and <$5 |
| Sibling hubs | 0xad83 WETH 1.1e12; 0xfcab 0 WETH | identical (`siblings.json`) | unchanged |
| Extractable conclusion | ~$0.1849, gas risk | **gross ceiling $0.18437 < $5; NO-GO** | economic ceiling decisive |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Base:** Live Relay quote (2026-12-30, `evidence/bridge_quotes.json`): 0.01 ETH -> `0.009979961338559926` ETH on Base, relayer fee `0.000020038661440074` ETH (~$0.0311), time estimate ~1 s; Ethereum deposit contract `0x4cd00e387622C35bdDB9B4c962c136462338BC31`. Fallback: official Base L1 StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (2,513 B) / OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (2,096 B) to Base L2 StandardBridge `0x4200000000000000000000000000000000000010` (2,055 B); deposit ~10 min, withdrawal 7-day challenge (`evidence/bridge_code.json`).
- **Base -> ETH:** Relay live quote: 0.0001 ETH -> `0.00008098471324591` ETH on Ethereum, relayer fee `0.00001901528675409` ETH (~$0.0295), time estimate ~4 s; ~19% fixed-fee impact at this dust size. Fallback: canonical Base bridge + OptimismPortal proveWithdrawal (~7 days).
- **Gas-token acquisition:** Base native ETH is the gas token; bridge ETH directly (Relay/canonical). No WETH swap needed.
- **Fallbacks:** Relay is fast and live-quoted; canonical Base bridge is trust-minimized but 7-day withdrawal; CEX withdrawal/another bridge possible but fixed fees exceed the $0.184 gross.
- **Net repatriated value:** gross `$0.18437` - L2 gas `$0.05304` - L1 data `$0.000044` - Relay round-trip fixed fees `$0.06076` = **$0.07053 all-in** (or $0.13129 if Base gas is already pre-funded). Fixed bridge fees are 33% of gross; no route turns $0.184 into >=$5.

## 3. Private mempool / front-running

- **Base (OP Stack):** centralized sequencer; no public pending-transaction mempool documented. Use the official direct RPC `https://mainnet.base.org` (or an own node / private RPC env var); no Flashbots Protect/bloXroute/Merkle/Titan private relay was verified for Base. No submission should go to a public third-party broadcaster.
- **Submission command (if ever needed):** `forge script script/ScorePlayExploit.s.sol:ScorePlayExploit --rpc-url "$RPC_URL" --broadcast ...` (guarded by `CONFIRM_BROADCAST=YES` and `ACK_DUST_ONLY=YES`); README documents it. Not recommended (NO-GO).
- **Copycat/front-running:** a searcher sees the first `sellTokens` transfer only after inclusion (Base has no public mempool), but the sequencer/operator or a copycat monitoring the hub can replay the two-buy/one-sell cycle and take the remaining `lbcs(kasd2).ethBalance` (124e12 wei total). The 51-tx sequential script is therefore front-runnable between cycles; wrapping all 17 cycles in one atomic contract call removes ordering risk. Worst-case MEV loss is <= the remaining $0.18 dust; not worth private-bundle fees.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required attacker principal is **0 wei** (`buyTokens` uses `msg.value=0`; cost truncates to 0). Live Base lenders checked at block 77079848 (`evidence/lenders.json`): Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` code 1,933 B, WETH balance `171,659,052,948,867` wei; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` code 24,512 B, WETH balance `20,977,164,630,998,647,636` wei; Uniswap V3 factory `0x33128a8fC17869897dcE68Ed026d694621f6FDfD` code 24,535 B. Borrowing any positive notional adds fee (e.g. Aave 0.05%) and repayment risk for zero benefit; exact fee on 0 is 0. Feasible but unnecessary.
2. **Acquisition-only flashloan:** not applicable; kasd2 is minted free in the same tx, no token acquisition or collateral needed.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT position exists for this path; hub holds WETH directly and pays native ETH.
4. **Flashloan + collateralized loop:** not applicable; no lender loop, no collateral, no yield; extraction is a one-time bounded bucket (124e12 wei), not a loopable stream.
5. **Cross-chain / non-atomic variant:** the exploit cycles are atomic per tx on Base; only gas funding is cross-chain (Relay/canonical bridge). No non-atomic variant improves economics.
- **Final determination: unnecessary — capital is dust/zero principal (exact gas $0.053, gross ceiling $0.184), no flashloan fee.** `flashloan_feasible=false`, `flashloan_provider=none/unnecessary`, `flashloan_fee_usd=0` (`evidence/flashloan.json`).

## 5. Minimum capital and loopability

- **All-in minimum:** principal **0 ETH**; Base L2 gas at pin `5,681,721 gas * 6,000,000 wei = 0.000034090326 ETH = $0.05304`; L1 data fee `51 * 560,143,156 wei = 0.0000000285673 ETH = $0.000044`; token acquisition $0; approvals $0; lock $0. Total gas-only ~$0.0531. If funding from Ethereum treasury, Relay round-trip fixed fees ~$0.0608 (bridge 0.01 ETH test quote; minimum input ~$0.06 fees) -> ~$0.114 total cost. Fits the $500 budget trivially, but gross $0.184 < $5.
- **Loopability:** **not loopable as a stream.** Binding constraint = one-time `lbcs(kasd2).ethBalance` bucket of 124e12 wei, which produces 17 successful cycles and then leaves `2,450,000,000,000` wei (< a 1e18 sell payout; 18th sell reverts on insufficient WETH/subtraction). Profit per cycle is `6,971,250,000,000` wei net (~$0.0108) and **declines not by time but terminates** after 17 cycles; cumulative curve reaches `$0.184` gross and stays flat forever (dust cannot be sold in 1e18 units). Stop condition: first revert of `sellTokens(kasd2,1e18)` or `lbc.ethBalance < gross`. No epoch/time accrual; `loops=0`, `loopable=false`, maturity 0.
- Capital comparison: min capital $0.053 << $500; if wallet has no Base ETH, cross-chain funding fixed fees ~$0.06 (Relay) or canonical bridge gas; still << $500.

## 6. Maximum profit and siblings

- **Optimized size:** fixed by the bug (free buys <1e18 lots; sell exactly 1e18). Increasing `lots` to >=1e18 makes `cost>0` and destroys the free-mint; decreasing `lots` still needs two buys to reach 1e18. Max cycles = floor((124e12 - dust)/gross 7.15e12) = 17. **Max gross = 118,511,250,000,000 wei = $0.184370; max net with pre-funded Base gas = $0.13129; all-in from ETH treasury = $0.07053.** `max_profit_usd=0.1313`, `expected_profit_now_usd=0.0705` (documented both; both << $5). Arithmetic shown in `evidence/calculations.md`.
- **Sibling table (fresh at pin; `evidence/siblings.json`):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Old V1 hub 0x8ace (target) | Base 8453 | `0x8aCe76Ce…fBD0D` | 408.4e12 wei WETH; 124e12 kasd2 bucket | $0.184 gross / $0.07-$0.13 net | bug live (fork PASS); NO-GO dust |
| Old V1 hub 0xad83 | Base 8453 | `0xad8367b7…17b4` | 1.1e12 wei WETH (0.0000011 ETH) | <= **$0.00171** absolute ceiling even if fully drained | 19,486 B, 1 LBC TEST; zero-cost buys work but sell reverts insufficient WETH; immaterial |
| V1 hub 0xfcab | Base 8453 | `0xFcab8B76…DE12` | 0 WETH / 0 ETH, 24 LBCs | $0 | 23,143 B; no custody value |
| Current fixed EnhancedSportsPrediction | Base 8453 | `0x5985c695…22b9` | USDC 357,970,497 raw (~$358) but protocol fees/escrow | $0 unprivileged | 6,480 B; source-verified fixed; no LBC hub bug; no path found |
| Legacy prediction | Base 8453 | `0x98504d69…ef0` | USDC 0 | $0 | 6,244 B; 0 balance/volume |
| Other chains (Sophon/Avalanche) | Sophon/Avalanche | see dossier | small USDC balances | $0 | fixed EnhancedSportsPrediction code; separately probed in dossier; no old LBC hub code found |

- **What caps total:** the 124e12 wei kasd2 accounting bucket; 284.4e12 wei ruggedEthBalances(kasd) is role-gated (`buyLBCWithRuggedEth`/`rugLiquidity` only), `kasd` buy/sell blocked by `liquidityDeployed=true`; sibling 0xad83 max 0.0000011 ETH; 0xfcab empty; fixed contracts have no unprivileged path.
- **Duplicate/overlap:** `pocs/INDEX.csv` (416 rows) has only EX-376 for ScorePlay.xyz; no address hits for hub/kasd2; no prior EX-01..EX-223 report references ScorePlay/hub addresses; no overlap with EX-400/401/51 or EX-371/150 (`evidence/duplicates_check.json`).

## 7. Timing, locks and maturity

- **Gate:** none — permissionless deterministic extraction immediately at any Base block while hub/lbc state is live. No oracle print, epoch, keeper, victim, or role.
- **Best window:** none economically meaningful; gas price variance (baseFee 5M wei at pin) can shift gas by <$0.02 but gross ceiling remains $0.184.
- **Locks >24h:** none; no approvals, no lock. Maturity 0 days; `maturity_date=""`; loops 0.
- **Dated calendar:** T0 (any block) → 17 cycles in one/few txs (~seconds) → native ETH held on Base → Relay to Ethereum (~4 s) if ever repatriated. No future event or waiting period.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hub/delegate upgraded/fixed/state drained before execution | L (immutable bytecode, bytecode hash checked; state unchanged 2 days) | H (to dust gain) | Preflight codehashes, `lbc.ethBalance`, WETH balance, paused flags; fork test at fresh pin | Low; if state changes preflight reverts |
| Market: ETH price moves | L | L | Gross $0.184 at $1,555; would need ETH price > $42,000 to reach $5 from 0.0001185 ETH | Still NO-GO across plausible prices |
| Execution: Base gas spike / 51 tx nonce failure | M (gas variance) | L (gas cost ~$0.053; could exceed gross) | Measure gas; wrap cycles atomically; abort if preflight or gas cap fails | Could turn net slightly negative; no principal at risk |
| MEV/front-running: copycat/sequencer takes remaining bucket between sell txs | M (51 sequential txs) | L ($0.18 max) | Single atomic contract tx; no public mempool on Base; private RPC | Dust value at risk |
| Bridge: Relay/canonical delay or fixed fee > profit | H (fixed fees ~$0.061 vs gross $0.184) | M (erases 33% of gross) | Pre-funded Base gas avoids bridge; otherwise canonical fallback | Net reduced to ~$0.07; still not >=$5 |
| Regulatory/legal: none material (unaudited old contract bug, no victim, tiny) | L | L | Read-only/N/A; do not execute for dust | None |
| Counterparty/admin: hub owner/taxWallet or admin role changes state | L (no proxy; owner roles irrelevant to drain path) | M (could drain bucket) | Preflight live state; fork proof | No admin action at pin |
| Token behavior: kasd2 ERC20 mint/burn standard; `sellTokens` burn uses owner/minter privilege | L | L | Fork test executes exact deployed token bytecode; verify balances | Low |

- **Worst-case loss:** gas only ~**$0.053** (plus up to ~$0.06 bridge fixed fees if funding from L1) = ~$0.11 max; no principal, no approvals, no lock. No upside beyond $0.184 gross; risk/reward fails the $5 bar.
- Also covers smart contract, market, execution, MEV, bridge, regulatory/legal, counterparty/admin, and token behavior rows above.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/ScorePlayExploit.s.sol`, `broadcast/unsigned_txs.json`, `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted). Evidence: `rpc_state.json`, `fork_test.log`, `ScorePlayExploit.t.sol`, `calculations.json`, `calculations.md`, `flashloan.json`, `lenders.json`, `siblings.json`, `duplicates_check.json`, `price.json`, `bridge_quotes.json`, `bridge_code.json`, `bridge_notes.md`, `broadcast_dryrun.log`, `source_notes.md`, `unverified.md`.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-376-scoreplay.xyz-old-v1-hub-rounding/broadcast
  export RPC_URL="https://base-rpc.publicnode.com"
  ./run.sh          # dry-run preflight only (dummy key 1, no tx)
  ./submit.sh       # same dry-run default
  # NOT RECOMMENDED: CONFIRM_BROADCAST=YES ACK_DUST_ONLY=YES PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh --broadcast
  ```
- **Env var names only:** `RPC_URL`, `PRIVATE_KEY` (broadcast only), `CONFIRM_BROADCAST=YES`, `ACK_DUST_ONLY=YES`. No keys or key-bearing URLs in files.
- **Preflight checks / expected output:** chain 8453; exact codehashes; hub not paused; total LBCs=2; lbc ethBalance >=124e12; WETH >=408402250089996; flags false; dry-run prints state + NO-GO note and exits 0 (`evidence/broadcast_dryrun.log`). Abort conditions: any mismatch, missing confirmations, missing `PRIVATE_KEY`.
- **Simulation/fork evidence:** `evidence/fork_test.log` PASS at pinned block 77073274 (exact 17 cycles, net 118,511,250,000,000 wei).
- **Private-mempool submission:** none verified for Base; use direct official RPC; single atomic bundle recommended over 51 sequential txs.
- **Rollback/exit plan:** if a sell fails after buys, sender holds 1e18 kasd2 (no approval/lock) and can retry `sellTokens` or abandon; worst-case loss gas only. No allowance to revoke.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. **Economic ceiling below $5:** maximum gross extraction is 118,511,250,000,000 wei = **$0.18437** at live $1,555.72/ETH; even with zero gas/bridge it cannot reach the $5 threshold. Corrected live net is **$0.13129** with pre-funded Base gas or **$0.07053** all-in after measured gas/L1 ($0.05308) and Relay round-trip fixed fees ($0.06076).
  2. **Not loopable / not time-accruing:** one-time `lbcs(kasd2).ethBalance` bucket of 124e12 wei yields 17 cycles and then 2.45e12 dust remains unsellable; cumulative curve terminates, no epoch/reinvest/compounding.
  3. **Siblings immaterial:** 0xad83 max WETH 1.1e12 wei ($0.0017); 0xfcab 0; fixed contracts no unprivileged path.
  4. **Flashloan unnecessary:** 0 principal, gas ~$0.053; no lender needed; no atomicity constraint.
- **What would change the verdict:** a material increase in the reachable accounting bucket (e.g., >3000x more ETH in a still-vulnerable unpatched hub/LBC without role gating) or ETH price >~$42,000; neither exists at pin. Even then gas/bridge/MEV would have to be checked.
- **Residual caveats for parent:** dossier codehash prefix error (`0x7c1ce464…` vs live `0x4cc63387…`) and gas-overstatement; both do not affect the NO-GO. This package is audit-reproducibility only; do not broadcast.
- **Numbers:** `expected_profit_now_usd=0.0705`, `max_profit_usd=0.1313`, `min_capital_usd=0.114` (gas-only $0.0531), `flashloan_feasible=false`, `loopable=false`, `loops=0`, `maturity_days=0`, `pinned_block=77073274`.

## 11. Evidence index

- `evidence/rpc_state.json` — fresh pin 77073274 header/hash/timestamp/baseFee/gasPrice; raw code/codehash/balances for hub, kasd2, kasd, delegate library, WETH, taxWallet, siblings; all raw eth_calls (`weth`, `getTotalLBCs`, `getLBCs`, `lbcs(kasd2/kasd)`, `ruggedEthBalances`, `totalSupply`, `paused`, L1 fee oracle) and decoded `lbcs`.
- `evidence/fork_test.log` — fresh Foundry fork PASS at block 77073274 (17 cycles, exact wei values); `evidence/ScorePlayExploit.t.sol` — harness source copied from wave_50.
- `evidence/calculations.json` / `evidence/calculations.md` — exact gross/gas/L1/bridge/net arithmetic and min capital.
- `evidence/flashloan.json`, `evidence/lenders.json` — all 5 flashloan hypotheses with live Base lender code/balances.
- `evidence/siblings.json`, `evidence/duplicates_check.json` — sibling balances/code and 416-index/prior-report duplicate check.
- `evidence/price.json`, `evidence/bridge_quotes.json`, `evidence/bridge_code.json`, `evidence/bridge_notes.md` — live ETH price and Relay quotes + canonical Base bridge addresses code-verified.
- `evidence/broadcast_dryrun.log` — guarded Foundry dry-run output (preflight only, no tx sent).
- `evidence/source_notes.md`, `evidence/unverified.md` — code anchors, dossier codehash discrepancy, UNVERIFIED notes (old hub verified source not fetched; bytecode/fork behavior verified).
- **UNVERIFIED:** old hub verified Solidity source not fetched (bytecode hash + fork trace used); future ETH price volatility irrelevant to ceiling; dossier `0x7c1ce464…` hash provenance unknown. None changes NO-GO.
