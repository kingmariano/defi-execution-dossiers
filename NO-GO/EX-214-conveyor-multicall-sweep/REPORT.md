# EX-214 — Conveyor `ConveyorMulticall` unauthenticated sweep · Polygon / Optimism

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:09Z / fresh pins below
**Dossier:** `extractables/executable_now/EX-214-conveyor-multicall-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and live**: live `ConveyorRouterV1` `0xd5eC…` returns
  `CONVEYOR_MULTICALL() = 0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293` on all six chains; `executeMulticall`
  (selector `0x9981ac31`) is unauthenticated and has no target validation. A fresh fork sweep at
  Polygon block **99624344** and Optimism block **161271636** passed (6/6 fork tests).
- But the live balances are **dust**: Polygon's optimal two-token sweep is **$0.009614** gross
  (6,928 USDC.e + 1,390,991,766,261 wstETH); Optimism liquid gross is **$0.001770** (miMATIC pools
  have zero DEX liquidity). Total sweep-only net after sweep gas is **+$0.008686**; after Polygon
  exit swaps it is **+$0.003944** — and minimum bridge/repatriation costs are **$0.024–$0.036**.
- **Realizable net to the ETH treasury = $0; expected profit now = $0; max = $0.** Minimum
  capital is ~**$1.55** from ETH via Relay (0.001 ETH → 26.756 POL), or ~$0.007 of gas if
  pre-funded; it fits $500 but is economically negative. **NO-GO** because profit < $5, one-shot,
  and exit/repatriation costs exceed gross value.

## 1. Dossier re-derivation against live state

**Deployed code/state (raw RPC in `evidence/live_state_*.json`):**
- Router `0xd5eC61bCa0Af24Ad06BE431585A0920142C98890`, runtime 6,506 B on all six chains.
  Live code hashes: Ethereum `0x89591c47…` (matches dossier/address index), Polygon `0xe9cf77d3…`,
  Optimism `0xe32c5f85…`, Arbitrum `0x6475b128…`, BSC `0x75a52bd4…`, Base `0xc5695814…`.
- Multicall `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293`: 1,507 B Ethereum/Base, 1,453 B Polygon,
  1,371 B Optimism, 1,420 B Arbitrum, 1,480 B BSC; `executeMulticall` selector `0x9981ac31` present
  in code; `CONVEYOR_MULTICALL()` returns `0x2c11…` on every chain at the pins below.
- Bug path confirmed in live behavior (fork test, not just dossier): `executeMulticall` loops
  over caller-supplied `(target, callData)` and performs `call(gas(), target, 0, …)` with
  `msg.sender = multicall`. Supplying `target = token` and `callData = transfer(attacker,
  balanceOf(multicall))` moves the full ERC-20 balance to any address. No caller/role/allowlist,
  no signature, no deposit.
- Fresh pins (the dossier pins were earlier; balances on Polygon/Optimism unchanged):

| Chain | Pin (dossier → fresh) | Block hash (fresh) | Router / MC sizes | Live MC balances raw |
|---|---:|---|---|---|
| Polygon 137 | 99593371 → **99624344** | `0x93ef82a0d03b95ae8b235b3e4d1fee4b1bfb454673ee7ad711f0d2638b12ca47` | 6506 / 1453 | USDC.e 6,928; wstETH 1,390,991,766,261; LDO 1,143,704,525,607,237; AAVE 2,428,517,618,403; DAI 50,683,605,734,658; miMATIC 8,784,833,356,802; WPOL 62,380,929,859,505; DATA 2,023,429,488,836,157 |
| Optimism 10 | 161248404 → **161271636** | `0x4579a9f359b65a6df1967469961c863338e9f9715855795b69a7298ef30d4f00` | 6506 / 1371 | DAI 1,525,039,920,090,714; LINK 25,590,084,479,178; SNX 269,827,938,193,472; USDC.e 11; wstETH 1,360,200,714; miMATIC 872,378,193,608,072 |
| Arbitrum 42161 | dossier 536210782 → **536381115** | `0xc44ba034495fe4d2aff8b5620b1332a4eef6ef4dc73366e96ab966ec9b66234d` | 6506 / 1420 | WETH 179,530,042,528; USDC 2,714; USDC.e 16; wstETH 10,179,428,172; LINK 176,947,119,527,685 |
| Ethereum 1 | 26698605 → **bracket 26702655** | `0x9b6315eaf87e271646ededd7a15d0818a1ec045f2da5b5463b09634c43c3d761` | 6506 / 1507 | cbBTC 1 sat; USDC 1 raw; wstETH 0; LINK 0; WETH 0 |
| BSC 56 | 141172936 → **141276066** | `0x3edcc53500f6303b072add6704b8cdd0f2cce55a9a6eb93e6df6347df9561e84` | 6506 / 1480 | 6 major tokens queried = 0 (full enumeration **UNVERIFIED**) |
| Base 8453 | 74526216 → **74758374** | `0x1393564cec125497ffb600308271db4415c9d6bcf057970285dd81446c1c09f8` | 6506 / 1507 | 5 major tokens queried = 0 |

- Fork re-derivation at fresh pins (`evidence/fork_fresh_pin_tests.log`, `ConveyorFreshFork.t.sol.txt`):
  - Polygon two-token sweep: PASS, 114,128 in-call gas; balances exact; multicall → 0.
  - Polygon full exit: sweep + QuickSwap USDC.e→WPOL (142,200 gas, out 123,324,452,596,596,418)
    + wstETH→WPOL (114,303 gas, out 47,795,649,289,202,315); total WPOL 171,120,101,885,798,733.
  - Polygon all-8 sweep: PASS, 346,810 gas (suboptimal vs two-token).
  - Optimism 6-token sweep: PASS, 315,990 gas.
  - Negative controls: docs multicall `0xD1F3…` balances 0; router stuck 0.710186622492870364 POL
    cannot be swept — `executeMulticall` calling `router.withdraw()` reverts (owner-only), router
    balance and attacker balance unchanged.
- Prior router `0xd1ee…` still holds 0.002804657310935185 POL (2,804,657,310,935,185 wei),
  owner-only; docs multicall zero; not extractable via this path.

### Difference table (dossier vs live)

| Item | Dossier (pins 99593371 / 161248404) | Live fresh pin | Difference |
|---|---|---|---|
| Polygon MC USDC.e / wstETH / all 8 | 6,928 / 1,390,991,766,261 / total gross $0.01013027 | identical raw balances; live gross $0.010152 × prices | unchanged balances; value +0.2% on prices |
| Optimism 6-token balances | DAI 1,525,039,920,090,714 etc | identical raw balances | unchanged |
| Polygon/Optimism gas | 280 gwei Poly, 1,009,935 wei OP | 280 gwei Poly, 1,007,130 wei OP | essentially unchanged |
| Ethereum MC | dossier snapshot: wstETH $0.002010, cbBTC $0.000472, LINK dust (~$0.002560) | bracket 26702655: wstETH **0**, LINK **0**, cbBTC 1 sat ($0.000485), USDC 1 raw ($0.000001) | **wstETH/LINK moved/swept since dossier snapshot**; live value lower by ~81% |
| Arbitrum | dossier gross $0.004505, gas negative at ETH $2,500 | gross $0.004407; sweep gas $0.004248 at 20,046,000 wei × 137,304 = +$0.000159 sweep-only | slight sweep-only positive at lower live gas/ETH; **negative after exit swaps/bridge**; dossier directionally right for all-in |
| Base/BSC | dust/below gas | 6/5 major tokens zero; gas $0.003147 BSC, $0.001271 Base | consistent; full BSC token list unverified |
| Docs multicall `0xD1F3…` | zero | zero major balances on all checked chains | unchanged; do not target |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → Polygon (gas token POL):**
- **Primary: Relay native ETH→POL.** Live quote (`evidence/relay_quotes.json`): **0.001 ETH**
  ($1.5428) → **26.756320873256788949 POL** ($1.5014; total impact **-$0.034675**, 2.25%;
  fees: gas 0.00000634 ETH + relayer 0.00002405 ETH), estimated **1 s**, deposit step to Relay
  contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` (chain 1, gas 32,416); 0.01 ETH input
  gives 272.6265 POL, fee loss $0.0616. Minimum tested accepted 0.001 ETH; lower UNVERIFIED.
- **Alternatives:** Across WETH 1→137 min accepted **0.001 ETH**, fee $0.004370, ~2 s, but
  delivers WETH (not POL gas; still needs POL to swap — chicken-and-egg); Across native USDC
  1→137 min **1 USDC**, fee $0.005049. CEX withdraw POL / Polygon native bridge POL not live-quoted
  (**UNVERIFIED** fallback).
- **Failure modes:** Relay solver liquidity/quote expiry, bridge contract risk, price impact on
  small size; fallback Across WETH + separately fund POL via CEX/own existing POL.

**Polygon → ETH (repatriation):**
- Relay native POL→ETH: live quote for 0.01 ETH-equivalent returned `AMOUNT_TOO_LOW` requiring
  **>0.6475 POL (~$0.0365)**; our entire swept value is 0.171 WPOL (~$0.00966) — **below minimum**.
- Across 137→1: **USDC min 1 USDC**, fee **0.027223 USDC ($0.027217)**, ~6 s; **WETH min 0.001 ETH**,
  fee **0.0000193046 ETH ($0.029794)**, ~6 s. Both minimum sizes and fees exceed gross value.
- **Fallback:** hold WPOL/tokens on Polygon; CEX not helpful at <$0.01.

**ETH → Optimism (gas ETH):**
- Across WETH 1→10 min **0.001 ETH** ($1.543), fee **0.000242739 ETH ($0.000375)**, unwrap WETH→ETH
  free; Across USDC 1→10 min 1 USDC, fee $0.000303. Relay native 0.01 ETH fee $0.027709 (fallback).
- **Optimism → ETH:** Across 10→1 USDC min 1 USDC fee **0.024252 USDC ($0.024247)**; WETH min
  0.001 ETH fee **0.000019641 ETH ($0.030314)**. Proceeds $0.00177 are far below minimum.
- **Net repatriated value after all bridge/swap costs: $0** (negative if attempted). Funding
  0.001 ETH via Relay costs $0.0347+ before any sweep; returning anything costs at least $0.024.

## 3. Private mempool / front-running

- **Polygon (Bor/EVM) and Optimism (OP Stack) have no Flashbots Protect or MEV Blocker support**
  (those are Ethereum-mainnet endpoints). There is no permissionless canonical private mempool;
  transactions are visible to validators/sequencer. If a searcher sees the pending sweep, they can
  copy `executeMulticall` calldata and replace the recipient with their own address (no auth binds
  the recipient) for a higher gas price, stealing the dust.
- **Mitigation:** submit via a private/protected RPC (provider-protected endpoint or own node;
  `PRIVATE_RPC_URL` env in `broadcast/submit.sh`), single atomic tx, no prior approval needed;
  constraining profit is dust so copycat incentive is low but nonzero. Exact protected-tx support
  on Polygon/Optimism is **UNVERIFIED** (provider-dependent); fallback is direct submission.
- Worst-case execution loss is gas (~$0.0022 Polygon / $0.00053 Optimism), plus any funds already
  bridged (~$1.55 if using Relay minimum, mostly recoverable as POL minus fees).

## 4. Flashloan feasibility

**Hypothesis 1 — atomic flashloan of required asset:** Required input principal for the sweep is
**zero** (you only call `executeMulticall` on existing balances); the only required asset is the
native gas token (POL/ETH) to pay transaction gas. A flashloan cannot provide gas before the
transaction starts (gas is charged from the sender/contract balance at tx start), and cannot
increase the fixed balances sitting in the multicall. Even so, live lenders were checked:
- **Balancer V2 Vault** Polygon `0xBA12222222228d8Ba445958a75a0704d566BF2C8` at pin 99624344:
  code 49,026 B; holds **870,233.2776 WPOL**, **398,714.632166 USDC.e**, **264.460943 WETH**,
  **0.064421 wstETH**; `getProtocolFeesCollector()` = `0xce886865…`; `getFlashLoanFeePercentage()`
  = **0** (0% fee) → technically feasible atomic WPOL/USDC.e/WETH flashloan (`flashLoan` callback),
  but unnecessary and cannot bootstrap initial gas.
- **Aave V3 Polygon Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (proxy, 2,400 B):
  `FLASHLOAN_PREMIUM_TOTAL()` = **5** (0.05%); `FLASHLOAN_PREMIUM_TO_PROTOCOL()` = 10,000;
  direct Pool token balances read: WPOL 3.634256, USDC.e 2.008502, WETH 0.000748, wstETH 0
  (aToken reserve lookup reverted via `getReserveTokensAddresses` on this proxy — reserve-liquidity
  method **UNVERIFIED**; premium verified).
- **Uniswap V3 Polygon pools:** WPOL/USDC.e 0.01% pool has liquidity 301,399,915,537,916 and
  2,651.94 WPOL; WPOL/WETH 0.05% pool has liquidity 655,180,830,759,156,526,946,18 and 1,780,928.13 WPOL;
  fee 0.01–0.05% depending pool.
- **Balancer V2 Vault Optimism** `0xBA122…` at pin 161271636: WETH 17.6911, USDC 5,173.021071,
  USDC.e 4,703.551833, DAI 269.0696; flash fee **0**.

**Hypothesis 2 — acquisition-only flashloan:** No token acquisition is needed; all tokens are
already in the multicall. Borrowing WPOL to unwrap for gas still requires pre-existing gas to
open the flashloan, repayment in WPOL must come from swapping swept dust, and the added flashloan
call gas (~100k+; ≈$0.0015) exceeds the net. **Infeasible/negative vs simply holding ~0.006 POL.**

**Hypothesis 3 — LP/receipt/PT token flashloan:** Not applicable; the target holds plain ERC-20
dust (USDC.e, wstETH, etc.), no LP/receipt/PT token position or share accounting to flashloan.

**Hypothesis 4 — flashloan + collateralized loop:** No lending market/position/oracle in the
router or multicall; looping borrowed capital cannot change the fixed token balances held by the
multicall and only adds gas/fees. Not applicable.

**Hypothesis 5 — cross-chain/non-atomic:** Sweep is atomic and permissionless per chain; no lock
or epoch. Cross-chain funding costs ($0.0347 Relay, or $0.0044 Across + gas-token issue) exceed
the $0.0096 gross, so non-atomic cross-chain funding is strictly worse.

**Final determination: unnecessary (capital is dust).** Sweep needs no principal; gas is
~$0.00695 for the full Polygon exit path (or $0.00217 sweep-only), far below $500. Live Balancer 0-fee WPOL flashloan exists but cannot pay tx gas upfront, cannot increase fixed
balances, and adds cost; no flashloan is used or needed. `flashloan_feasible=false` in the sense
of a required-asset flashloan; provider detail recorded.

## 5. Minimum capital and loopability

- **On-chain dust if already funded:** Polygon sweep+exit tx gas 370,631 in-call + 3×23,176
  intrinsic ≈ 440,159 gas × 280 gwei ≈ **0.1232 POL = $0.00695**; Optimism sweep gas
  ≈ $0.000527. Fits **$500** with huge margin.
- **All-in from ETH treasury (primary Polygon path):** 0.001 ETH via Relay ($1.5428, fee loss
  $0.0347) yields 26.756 POL, covering gas and repatriation minimum; plus Ethereum L1 tx gas
  included in Relay quote; **min_capital ≈ $1.55** (shortfall vs $500 = $0; fits budget).
- **Loopability: none.** Balances are fixed dust in `0x2c11…`; after one sweep the balance is 0.
  There is no per-loop replenishment, no claim/epoch to repeat, no scale variable. Binding
  constraint is fixed live multicall balance + exit gas + bridge minimum. Layers/loops = 0;
  cumulative profit after bridge negative. Stop condition: never execute for profit; if
  reproducing, one tx per chain.

## 6. Maximum profit and siblings

**Arithmetic (live prices 2026-12-24T21:09Z; `evidence/calculations.json`):**
- Polygon main2 gross: 6,928 USDC.e = $0.0069265 + 1.390991766261e-6 wstETH × $1,932.034 = $0.0026876
  → **$0.009614**. All8 gross = **$0.010152**.
- Polygon gas: sweep 114,128 + 23,176 intrinsic = 137,304 gas × 280 gwei = 0.038445 POL = **$0.002170**.
  Exit swaps (QuickSwap USDC.e & wstETH→WPOL): 142,200/114,303 + intrinsic; total gas 327,806 ×
  280 gwei = 0.09178 POL = **$0.004786**; output 0.171120 WPOL × $0.05644 = **$0.009658**.
  Net after sweep+exit swaps = **+$0.002702**. (Before exit swaps, sweep-only net +$0.007444.)
- Optimism: liquid gross DAI $0.001525 + LINK $0.000199 + SNX $0.000031 + USDC.e $0.000011 +
  wstETH $0.000002 = **$0.001770** (miMATIC 0.000872 × $0.997 oracle mark ignored because its
  Uniswap V3 WETH/USDC pools have liquidity 0; oracle-all-in $0.002640); sweep gas 315,990 +23,176
  = 339,166 × 1,007,130 wei = 0.0000003416 ETH = **$0.000527**; net **+$0.001242**.
- Combined sweep-only net: **+$0.008686**. Combined after Polygon exit swaps: **+$0.003944**.
- **Minimum bridge/repatriation cost > $0.024** (USDC) / **$0.0298** (WETH) / **$0.0365** (Relay
  POL), and proceeds below all bridge minimum sizes. **Realizable net now = $0; max = $0.**
- **Sibling table:**

| Target | Chain | Address | Live value/liquidity | Net after sweep gas | Status/evidence |
|---|---|---|---|---:|---|
| ConveyorMulticall | Polygon 137 | `0x2c11…1293` | 8 tokens gross $0.010152; USDC.e/wstETH exit via QuickSwap | +$0.007444 sweep-only; +$0.002702 after exit swaps | **Primary dust; NO-GO after bridge** (`live_state_polygon.json`, fork log) |
| ConveyorMulticall | Optimism 10 | `0x2c11…1293` | 6 tokens liquid $0.001770 (miMATIC $0 exit) | +$0.001242 | Dust; bridge min $0.024; NO-GO |
| ConveyorMulticall | Arbitrum 42161 | `0x2c11…1293` | WETH/USDC/USDC.e/wstETH/LINK gross $0.004407 | +$0.000159 (gas $0.004248) | Negative after exit swaps/bridge; dust |
| ConveyorMulticall | Ethereum 1 | `0x2c11…1293` | cbBTC 1 sat + USDC 1 raw = $0.000486 | -$0.039165 (gas $0.0392) | Negative; wstETH/LINK now 0 |
| ConveyorMulticall | BSC 56 | `0x2c11…1293` | 6 majors 0; full scan UNVERIFIED | gas $0.003147 | No positive value; dust |
| ConveyorMulticall | Base 8453 | `0x2c11…1293` | 5 majors 0 | gas $0.001271 | No value; dust |
| Docs multicall | all checked | `0xD1F383…15ba8` | 0 token balances (major check) | n/a | Not live target; zero |
| Prior router | eth/poly/arb/bsc | `0xd1ee…e913` | 0.0028046573 POL stuck Polygon, owner-only | n/a | `withdraw()` owner-only; excluded |
| Legacy SandboxLimitOrderBook etc. | Polygon/others | 118 legacy code addrs | ~0 active order tokenIn; fees exceed value | n/a | Dossier/difference; not extracted |
| Other EX dossiers | — | — | `pocs/INDEX.csv` 223 rows: only EX-214 is Conveyor | — | No duplicate/overlap |

Cap: fixed dust balance, exit gas, and $0.024–$0.036 minimum bridge fees. No size optimization can
exceed the fixed $0.0096/$0.0018 holdings.

## 7. Timing, locks and maturity

- **Open now**, no oracle/epoch/keeper/victim gate and no lock; permissionless EOA call per chain.
- Execution calendar: T0 preflight (chain id, `CONVEYOR_MULTICALL()`, live balances) → T0+1 block:
  private submission of `executeMulticall` → T0+1 block: optional QuickSwap exit (2 swaps on
  Polygon) → bridge back not economical (below minimums) → hold on chain or ignore. Maturity = 0
  days. Best window: when gas is low and if you already have gas token; still all-in negative.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgrade/guard added or `executeMulticall` behavior changed | L | H | Preflight verifies router `CONVEYOR_MULTICALL()` + code presence and fork-tested bytecode; abort on mismatch | No proxy on router/multicall; immutable behavior observed; low |
| Smart contract: sweep reverts for one token (blacklist/paused ERC20) or zero transfer | L | M | Script filters `balanceOf>0`; skips zero; simulate dry-run first; abort if revert | Some tokens could revert; sweep of other tokens in same call would revert too; low value |
| Market/exit: dust token has no DEX exit (miMATIC Optimism) or slippage/fees; exit swap gas > value | H | H | Only count live-quote liquid tokens; treated miMATIC $0; verified QuickSwap exits; still negative all-in | Decisive; realizable to ETH $0 |
| Execution: gas spike on Polygon/Optimism, RPC failure, nonce/ordering, wrong chain | M | M | Preflight chain id/balances; low gas price check; private RPC; cap gas; abort if gas > gross | Worst-case gas loss ~$0.01–$0.05; no capital lock |
| MEV/front-running: public mempool copycat copies `executeMulticall` with own recipient | M | H | No Flashbots on Polygon/OP; use private/protected RPC or direct submission; single atomic tx | Copycat can outbid if sees public tx; value dust limits incentive; residual competition risk |
| Bridge/funding: Relay/Across minimums, route not enabled, solver/bridge failure, ETH stuck as POL/WETH | H | H | Live quotes captured; min 0.001 ETH; verify quote at execution; fallback CEX/native bridge (UNVERIFIED) | Fixed fees $0.024–$0.062 exceed gross; funds can be left as POL on Polygon |
| Regulatory/legal: jurisdiction/CEX KYC/terms if using CEX; no securities/allowlist in sweep contract | L | L | Self-custody/DEX only, no CEX required; lawful jurisdiction; no token promises | Minimal; small dust, no victim funds |
| Counterparty/admin: router owner `withdraw()` controls stuck native; docs multicall is wrong address | L | M | Do not target router native; target live `0x2c11…` only; preflight checks storage; owner-only stuck excluded | Router native 0.71 POL inaccessible; no other admin in path |
| Token behavior: fee-on-transfer / rebasing / blacklist tokens among dust | L | L | Known tokens (USDC.e, wstETH, DAI, LINK, SNX) standard; balance moved exact; simulate | Non-standard dust could differ; negligible value |
| Worst-case loss: gas for failed/landed sweep + exit swaps + funding fees | M | M | Dry-run first; never broadcast for profit; if funding via Relay 0.001 ETH ($1.54), recoverable POL minus $0.035 fee; if copycatted, lose gas only | Up to ~$0.01 gas on-chain; if bridging and abandoning, ~$0.07 fees locked; principal mostly recoverable as POL |

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, explorer links,
  abort conditions, private-mempool route, rollback/exit plan.
- `broadcast/run.sh` — chain-id/code/`CONVEYOR_MULTICALL()`/balance preflight; default dry-run
  (`forge script … --rpc-url "$RPC_URL" -vv`); broadcast only with `--broadcast` and
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214`; keys from `PRIVATE_KEY` env only.
- `broadcast/submit.sh` — guarded broadcast wrapper.
- `broadcast/script/Sweep.s.sol` — Foundry script with `vm.startBroadcast(pk)`, reads
  `PRIVATE_KEY`/`RPC_URL` env, verifies router/multicall, sweeps nonzero balances on 137/10.
- `broadcast/foundry.toml`, `broadcast/lib/forge-std/` (vendored, unlisted), `broadcast/unsigned_txs.json`.
- Dry-run evidence: `evidence/broadcast_dryrun.log` (Polygon preflight exact balances, script
  simulated successfully, no broadcast). Fork proof: `evidence/fork_fresh_pin_tests.log`.
- **Exact commands** (env names only):
  ```bash
  cd execution-campaign/reports/EX-214-conveyor-multicall-sweep/broadcast
  export RPC_URL="https://polygon-bor-rpc.publicnode.com"
  export PRIVATE_KEY="<env-only key>"
  ./run.sh                  # dry-run simulation
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214 ./run.sh --broadcast
  ```
- Preflight expected at pin 99624344: chain 137, block, sender, `multicall=0x2c11…`, USDC.e 6928,
  wstETH 1390991766261; script logs `calls 2`, estimated gas ~139,699 and simulation complete.
- **Private-mempool submission command:** `PRIVATE_RPC_URL="<private RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214 ./submit.sh --broadcast`
  (native private mempool unavailable on Polygon/OP; submit via protected/own RPC; see README).
- **Rollback/exit:** single atomic tx; revert leaves state unchanged (gas only). If landed, tokens
  in sender EOA; exit via QuickSwap (verified fork) or hold; no approvals/roles; no lock.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** Decisive verified numbers:
1. Total live extractable multicall value on the only positive chains: Polygon main2 **$0.009614**
   + Optimism liquid **$0.001770**; combined sweep-only after gas **+$0.008686**, after Polygon
   exit swaps **+$0.003944** — far below the $5 GO threshold and not loopable (one-shot dust).
2. Minimum repatriation cost is **$0.024–$0.030** per chain (Across min 1 USDC / 0.001 ETH; Relay
   POL min 0.6475 POL ≈ $0.0365) and proceeds are below every bridge minimum; realizable value to
   ETH = **$0**. Funding from ETH via Relay alone costs **$0.0347** on 0.001 ETH before any sweep.
3. No flashloan/leverage can change the fixed dust holdings; Balancer's 0-fee WPOL flashloan is
   unnecessary and cannot pay upfront gas; capital is dust (~$0.007 gas, ~$1.55 all-in from ETH),
   well within $500 but economically negative.
4. Bug itself is real and live (fresh fork 6/6 PASS), and code is unchanged; the blocker is
   economics/dust + bridge minimums, not a false positive.
- **What would flip the verdict:** multicall balances growing to >$5 net of exit gas plus
  repatriation spread (e.g. >~$5.5–$6 given $0.03+ bridge), and multiple repeatable deposits
  (loop), or a regime with negligible exit/bridge minimum fees and >$5 value. Until then, do not
  broadcast for profit.

## 11. Evidence index

- `evidence/live_state_polygon.json`, `live_state_optimism.json`, `live_state_arbitrum.json`,
  `live_state_bsc.json`, `live_state_base.json` — raw pinned RPC block/code/calls/balances.
- `evidence/live_state_ethereum_latest.json` — fresh Ethereum bracket 26702655 raw calls/balances.
- `evidence/fork_fresh_pin_tests.log`, `ConveyorFreshFork.t.sol.txt` — fresh-pin fork tests
  (sweeps, exit swaps, negative controls) and measured gas.
- `evidence/calculations.json`, `prices.json` — exact input prices, gas, values, bridge fees.
- `evidence/polygon_token_exit_quotes.json` — QuickSwap live exit quotes for all 8 Polygon tokens.
- `evidence/across_bridge_quotes.json`, `relay_quotes.json` — live bridge funding/repatriation
  quotes, minimum thresholds, fees, times.
- `evidence/flashloan_providers_probe.json`, `flashloan_providers_polygon_extra.json`,
  `flashloan_providers_optimism.json` — Aave V3/Balancer/Uniswap liquidity and fees at pins.
- `evidence/broadcast_dryrun.log` — guarded broadcast package dry-run simulation.
- **UNVERIFIED / caveats:** BSC full token enumeration (no token-index API; checked 6 majors = 0,
  dossier says tiny); Ethereum dossier-pin state could not be re-queried on archive providers
  (403/429) — fresh bracket 26702655 used, difference noted; Aave V3 Polygon aToken reserve
  lookup reverted (`getReserveTokensAddresses`) so only premium/direct balances verified, Balancer
  verified as feasible lender; Relay/Across protected private-mempool availability on Polygon/OP
  provider-dependent; CEX/native-bridge fallbacks not live-quoted.
