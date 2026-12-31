# EX-323 — Pizza City — Base

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:46:05Z / Base block 77023950 (`0x0b394040101e467f694d4216fb2c571e4c294587fe4d00451b3080711164806f`)
**Dossier:** `extractables/executable_now/EX-323-pizza-city-legacy-treasury-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The legacy generation-1 `PizzaTreasury` at `0x34326eB00bf41db7e98B47AdC0030632F7b9b13C` is **live and still drainable** at fresh pin Base 77023950: it holds **5,056,722,283,131,410 wei WETH (0.0050567228313141 ETH)**; its permissionless `processTreasuryEthEra2With0x` unwraps all WETH and passes the ETH to `zeroExRouter` = 0x AllowanceHolder, whose `exec` forwards callvalue to an arbitrary non-ERC20 target. With `minTokenOut=0`, a contract sink receives and forwards the full ETH to the attacker.
- **Live-state fork proof** at the fresh pin: 5/5 tests PASS, including a **single atomic contract-creation tx** (`PizzaDrainer`) that drains the treasury (gas estimate 296,501; fork test 334,858 incl. test overhead). Negative controls: EOA target reverts (`CheckCall` extcodesize), WETH/ERC20 target reverts (`ConfusedDeputy`), sibling treasuries revert below threshold.
- **Expected net now = $7.757** (gross $7.806 at live Chainlink ETH/USD $1,543.68, minus $0.0489 all-in gas + L1 data fee + Across round-trip fees + L1 funding-tx gas estimate). If Base gas is already funded and only the pot is repatriated, net = **$7.780**. Max = **$7.757** (fixed one-time pot, no sizing optimisation).
- **All-in consumed capital = $0.0489** (temporary 0.006 ETH = $9.26 bridge funding is recoverable); well inside the $500 budget. No flashloan needed (zero principal; only ~$0.0028 Base gas). Not loopable; one-time pot.
- **Dossier error found:** its "~$15.17" gross uses ~$3,000/ETH; live Chainlink ETH/USD is **$1,543.68**, so gross is **$7.806** — still above the $5 floor after all costs. Its $15.17 is not live. **GO**, with confidence MEDIUM because the last ~$0.02 of cost depends on a live Across quote/L1 funding gas estimate (non-decisive).

## 1. Dossier re-derivation against live state

- **Chain/addresses:** Base (chain id 8453). Target legacy `PizzaTreasury` `0x34326eB00bf41db7e98B47AdC0030632F7b9b13C`; `zeroExRouter` `0x0000000000001fF3684f28c67538d4D072C22734` (0x AllowanceHolder); `weth` `0x4200000000000000000000000000000000000006`; legacy `pizzaToken` uuu `0x1eAc1390dB214E3603D9FDf769E7452746E82B07`; `auction` `0x4E2773F0a14E5e0d1d2B9208e1D09e3f9B10B257`; owner EOA `0x1F538bD9a997388251D505557D08A6868b538180`.
- **Bytecode unchanged at pin:** legacy treasury runtime `12,593 B`, codehash `0x0e985f71d691ccd7515eead952e4a565db4cc284245a288fa900ed0cad5a82b3`; AllowanceHolder `1,009 B`, `0x99f5e8edaceacfdd183eb5f1da8a7757b322495b80cf7928db289a1b1a09f799`; WETH `2,041 B`, `0x8a3a1f6a9f9dce633117adee5b458245835a8645a8c8726a26382a4622508b1c`. Verified source is in `evidence/PizzaTreasury_0x34326e.sol` and `evidence/AllowanceHolder_sources.json` (Etherscan V2 verified source; `AllowanceHolder` source matches runtime).
- **Exact bug path:** `PizzaTreasury.processTreasuryEthEra2With0x(bytes swapCalldata, uint256 minTokenOut)` is `external nonReentrant` with **no access control**. It checks `isEraOne()` (legacy source: `getCurrentEra()==1`), `zeroExRouter != 0`, `wethBal >= minProcessWeth`; calls `WETH.withdraw(wethBal)`; snapshots `tokenBefore = pizzaToken.balanceOf(this)`; executes `zeroExRouter.call{value: wethBal}(swapCalldata)` and only checks `success` and `tokenAfter - tokenBefore >= minTokenOut`. With `minTokenOut=0`, a calldata calling AllowanceHolder `exec(operator, token, amount, target, data)` where `target` is a non-ERC20 payable contract succeeds: `AllowanceHolderBase._rejectIfERC20` makes a zero-value `balanceOf(0xdead)` staticcall to the target; the sink's fallback reverts on zero value, `CheckCall` returns false, and no `ConfusedDeputy` revert occurs. `_exec` then calls the target with `callvalue = wethBal`; sink forwards ETH to the attacker. `toBurn=0`, `toStakers=0`; function returns.
  - An **EOA target reverts**: `CheckCall` does `extcodesize(target)==0` → revert (fork test `test_negative_eoa_target_reverts`).
  - An **ERC20 target reverts**: WETH returns 32 bytes for `balanceOf` → `ConfusedDeputy` (fork test `test_negative_erc20_target_rejected`).
  - No token allowance is required because the path forwards native ETH, not ERC20 `transferFrom`; treasury allowances to AllowanceHolder and polManager for uuu/WETH are **0** at pin (`evidence/rpc_state.json` → `allowances`).
- **Live state at 77023950:** `getCurrentEra() = 2`, `isEraOne() = false` (legacy has no `buybackEnabled` getter; Era check is purely auction era), `minProcessWeth = 1,000,000,000,000,000`, `zeroExRouter = AllowanceHolder`, `WETH.balanceOf(treasury) = wethBalance() = 5,056,722,283,131,410`, native ETH = 0, uuu `pizzaBalance() = 1,543,740 wei` (dust). `totalPizzaBurned = 737,957,582,994,711,105,799,241`; `totalEthReceived = 68,766,165,000,000,000`.
- **Still reachable?** Yes. Fork test at pin 77023950 (`broadcast/test/PizzaDrainFork.t.sol`; log `evidence/pizza_fork_test.log`) PASS 5/5; `test_poc_single_tx_drainer_constructor` asserts treasury WETH goes to 0 and attacker receives +5,056,722,283,131,410 wei. Dry-run `forge script` at latest block also showed `wethBal 5056722283131410`, `post WETH balance 0`.
- **Dossier vs live differences:**

| Claim | Dossier (block 76315288) | Live fresh (block 77023950) | Reconciliation |
|---|---|---|---|
| Treasury WETH | 5,056,722,283,131,410 wei | same `5,056,722,283,131,410` | unchanged |
| Era / router / min | era 2, AllowanceHolder, min 1e15 | same (`isEraOne=false`) | unchanged |
| uuu dust balance | 1,543,740 wei | same | unchanged |
| Gross USD | "~$15.17" / "$15 at $3000/ETH" | Chainlink ETH/USD `154368000000/1e8 = $1,543.68` → gross **$7.806** | Dossier used stale ~$3,000 ETH price; live USD is ~half. Still >$5 after costs. |
| Gas | PoC 332,195 (old harness) | exact compiled `PizzaDrainer` creation `eth_estimateGas = 296,501`; test body 334,858; script gasLimit 380,135 | Minor harness/compiler difference; used 296,501 in math and 380,135 as gas-limit headroom |
| Current treasury top-up | "topping up 0.001 ETH and draining 50% nets ~0.000207 ETH" | `0xc6b4` WETH `706,977,053,102,182` < min; `isEraOne=true` so Era2With0x reverts `WrongMode`; top-up + Era1 `processTreasuryEthWith0x` **fork-reverts** (polManager `addLiquidityFullRange(0,5e14,0)`) | Dossier's hypothetical is not executable (and <$5 even if it were); not a sibling extraction |
| Sibling 0x1b3A | WETH 150,820,572,885,816 below min | same; also era=2 but isEraOne=true (buybackEnabled=false) → Era2With0x reverts | unchanged; no extraction |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes in `evidence/bridge_quotes_base.json` (Across V4 `suggested-fees`, collected 2026-12-30T02:55:57Z, quoteTimestamp 1798599179). Base gas token is native ETH.

- **ETH → Base (funding):** Ethereum L1 Across V4 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, native ETH. Quote for 0.006 ETH: fee `2,468,347,752,447 wei` = 0.000002468 ETH ≈ **$0.00381**; output `5,997,531,652,247,553 wei`; estimated fill **2 s**; minDeposit `325,095,415,504,450 wei` (0.000325 ETH); `isAmountTooLow=false`. L1 deposit tx gas: observed Ethereum gasPrice 83,697,424 wei (0.0837 gwei), conservative 150,000 gas = 0.00001255 ETH ≈ **$0.0194** (included in net; not simulated, see §11).
- **Base → ETH (repatriation):** Base Across SpokePool `0x09aea4b2…EC64` → L1 SpokePool `0x5c7BCd6E…35C5`, native ETH. Quote for the actual pot `5,056,722,283,131,410 wei`: fee `14,848,034,289,513 wei` = 0.000014848 ETH ≈ **$0.02292**; output `5,041,874,248,841,897 wei`; fill **6 s**; minDeposit 0.000325 ETH; `isAmountTooLow=false`. No DEX swap/slippage: profit is already native ETH.
- **Fallbacks:** Official Base `L1StandardBridge` `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / `OptimismPortal` `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (code verified on Ethereum, 2514/2097 B; deposit ~L1 gas + L2 execution; withdrawal requires 7-day challenge + L1 claim gas). LiFi/Relay/CEX are alternatives; CEX fixed withdrawal fee could be ~$1+ but still small vs $7.76 if needed (though CEX KYC). Across is best: fast, live quote, low fee.
- **Gas-token acquisition:** Base native ETH is bought/bridged via the same Across route or held from prior activity. A 0.006 ETH bridge output leaves ~0.0059975 ETH on Base; the exploit spends ~0.00000178 ETH and receives 0.0050567 ETH.
- **Net repatriated value:** gross $7.80596 − L2 gas $0.002746 − L1 data fee $0.0000056 − bridge in $0.003811 − bridge out $0.022922 − L1 funding gas est. $0.019383 = **$7.757098**. If Base gas is pre-funded (no funding bridge/L1 tx) and only the pot is bridged out: **$7.780289**.

## 3. Private mempool / front-running

- **Base:** OP-stack single sequencer; **no public pending-tx mempool** (Flashbots Protect is Ethereum-mainnet only, not Base). Submit directly via the official sequencer `https://mainnet.base.org` (or a paid private/sequencer route such as bloXroute Protect Base if provisioned) as `RPC_URL`. `submit.sh` uses `RPC_URL`; it never puts a key-bearing URL in files.
- **Copycat analysis:** The exploit is a single atomic contract-creation tx; a copycat cannot insert a profitable intermediate step. A copycat could only call the same permissionless treasury function first if it sees the tx before inclusion, taking the same 0.0050567 ETH pot. Using the direct sequencer endpoint or a private relay minimizes that window; at risk is the entire pot (0.00506 ETH), bounded by gross. No approvals to front-run.
- **Mitigation:** preflight codehash/balance, submit immediately via `RPC_URL` (private endpoint), single tx, optionally priority fee; do not send to public L1 relays.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Required asset = **none** (zero principal); only Base native ETH for gas ≈ 296,501 × 6e6 wei = `1,779,006,000,000 wei` ≈ $0.00275. Flashloans cannot pay transaction gas outside the loan anyway. Providers checked live at pin anyway:
   - **Aave V3 Base Pool** `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` (`aWETH` `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7`) holds **21,482.478384525456208214 WETH**; premium 5 bps (`FLASHLOAN_PREMIUM_TOTAL` regime). Borrowing 0.000002 ETH would cost 1e-9 ETH (~$0.0000015), if a wrapper were used.
   - **Balancer V2 Vault Base** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **20,978.729499579617208 WETH**; fee 0 bps.
   - **Uniswap V3 Base** factory `0x33128a8fC17869897dcE68Ed026d694621f6FDfD`: WETH/USDC pools hold 2,466.22 / 34,495.18 / 137.22 WETH (500/3000/100 bps); flash fee equals pool fee.
   - **Verdict:** feasible in size but **unnecessary**; a wrapper only adds gas/risk.
2. **Acquisition-only flashloan:** Not applicable — no token/position acquired; treasury already holds WETH and unwraps it internally.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT token; underlying is native ETH/WETH.
4. **Flashloan + collateralized loop:** Not applicable — fixed one-time pot, no yield/leverage.
5. **Cross-chain / non-atomic variant:** Not applicable — exploit is one atomic Base tx; only gas funding/repatriation cross-chain (Across).
- **Final determination: unnecessary (zero principal; capital is dust ~$0.0489 consumed including bridges; exact provider liquidity/fees recorded in `evidence/flashloan.json` and `evidence/rpc_state.json`). `flashloan_feasible=false` in verdict because not needed/used; fee $0.**

## 5. Minimum capital and loopability

- **All-in consumed minimum capital:** `$0.04886` = L2 gas $0.002746 + L1 data fee $0.0000056 + bridge-in fee $0.003811 + bridge-out fee $0.022922 + L1 funding gas estimate $0.019383. Fits $500 by >10,000×. If funding from an empty Base wallet, temporary bridge principal 0.006 ETH = **$9.26** is required (recoverable; not consumed).
- **Loopability:** **not loopable**. The pot is a fixed historical WETH balance; after one call treasury WETH = 0; no yield/epoch/reward stream. Binding constraint = pot size (0.0050567 ETH), not capital. `loops=0`; `maturity_days=0`. Stop after one call; new value would require external transfers into treasury.

## 6. Maximum profit and siblings

- **Maximum extractable now:** the whole pot 0.0050567228313141 ETH = **$7.80596 gross / $7.75710 net** (if Base gas pre-funded: $7.78029). No trade-size optimisation possible (withdraw-all logic); no DEX liquidity cap; no exit market needed (native ETH).
- **Sibling table (live at pin 77023950; `evidence/siblings.json`):**

| Target | Chain | Address | WETH / TVL | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Legacy PizzaTreasury gen1 | Base | `0x34326e…B13C` | 0.0050567228313141 WETH | **$7.757 net** | **LIVE DRAINABLE**; fork 5/5 PASS at 77023950 |
| Current PizzaTreasury | Base | `0xc6b469…84ec` | 0.000706977 WETH + 169.7M PIZZA | $0 | WETH < min 1e15; Era2With0x reverts `WrongMode` (isEraOne true); top-up + Era1With0x fork-reverts in polManager; all allowances 0 |
| Legacy PizzaTreasury gen2 | Base | `0x1b3A94…0eE7` | 0.000150821 WETH + 2.284M www | $0 | below min; Era2With0x reverts `WrongMode`; top-up loses money |
| Legacy PizzaTreasury gen3a | Base | `0x69F86D…764F` | 0 WETH | $0 | empty |

- Other reviewed lineage contracts (staking/vault/auction/POL/rewards) are different code families without `processTreasuryEthEra2With0x`; not same-bug targets. Legacy uuu `1,543,740 wei` dust is unmovable (allowance 0); current treasury's 169.7M PIZZA allowances to AllowanceHolder/PolManager/Staking/Permit2 are 0.
- **Duplicates/overlap:** `pocs/INDEX.csv` (416 dossiers) has only EX-323 for Pizza City / `0x34326e`; EX-173 is unrelated `PizzaX` on BSC. No EX-01…EX-223 report or other extractable references the target; no overlap with EX-400/401 or EX-371. `evidence/duplicates_check.json`.

## 7. Timing, locks and maturity

- **Gate:** none. `processTreasuryEthEra2With0x` is permissionless now (`era=2`, `minProcessWeth` met). Best execution window is immediately at any block; pot has been static and remained unchanged through both dossier pin and fresh pin/dry-run. No lock; no epoch/oracle/keeper/victim. `maturity_days=0`.
- **Dated calendar:** T0 (now) read preflight → sign & submit single creation tx via Base sequencer → same block/tx: treasury unwraps WETH, AllowanceHolder forwards ETH to Sink → EOA receives 0.0050567228313141 ETH → immediately submit Across Base→ETH deposit (~6 s fill) → ETH in L1 treasury. No maturity step. If funding from L1, precede T0 with Across ETH→Base (~2 s fill + L1 tx confirmation) and allow 0.006 ETH.
- **Can it be manufactured?** Already available; no gate to manufacture. Owner could rescue WETH at any time (race risk), so execute immediately after preflight.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy treasury source/behavior changed or another actor drains first | L | H | Preflight codehash `0x0e985f71…a82b3`, WETH balance == expected, router/era checks in script + submit.sh; abort if mismatch | Low; race possible |
| Smart contract: AllowanceHolder guard rejects target / changes | L | H | Verified source + runtime codehash at pin; fork test reproduces single-tx drain; Sink staticcall-revert bypass tested | Low |
| Counterparty/admin: owner EOA can call `emergencyRescueToken(WETH, owner, bal)` before our tx | L | H | Execute immediately via direct sequencer; monitor mempool (Base no public mempool); accept bounded pot loss | Medium residual; owner inactive historically |
| Market: ETH/USD price moves; USD profit falls below $5 | L | M | Profit is 0.0050567 ETH; at $1,543.68 net $7.76; requires ETH < ~$994 to drop below $5 (after costs) | Low; ETH price risk 35%+ move |
| Execution: gas spike / L1 data fee / nonce or RPC failure | M | L | Preflight, gasLimit 380,135 vs 296,501 estimate; use fresh gas; dry-run; retry with fresh nonce | Low; gas would need >100× to matter |
| MEV/front-running: copycat calls treasury first | M | M | Single atomic tx; direct Base sequencer / private route via `RPC_URL`; no public mempool | Pot (~$7.8) at risk if leaked |
| Bridge: Across relayer delay/failure, quote drift, bridge contract issue | L | M | Live Across quote; native ETH output; fallback official Base bridge (7-day) or CEX/LiFi; only ~$0.02 fees | Medium time delay; principal stays as ETH on Base if bridge fails |
| Regulatory/legal: characterization of draining abandoned contract; tax | L | M | Permissionless on-chain action on public contract; no KYC; keep records; legal review if needed | Low–Medium |
| Token/token behavior: WETH unwrap standard; uuu dust not touched | L | L | WETH codehash/source verified; only WETH path; uuu allowance 0; sink receives native ETH | Low |

- **Worst-case loss:** if tx reverts/someone front-runs: L2 gas ~$0.0028 + L1 data ~$0.000006 + bridge round-trip if abandoned ~$0.0267 + L1 funding gas ~$0.019 ≈ **$0.05** (plus temporary bridge principal $9.26 subject to bridge failure/delay; not lost in normal failure). If bridge fails after exploit, profit remains safe as native ETH on Base.

## 9. Execution package

- Files:
  - `broadcast/README.md` — commands, addresses, expected outputs, abort conditions, private route, rollback.
  - `broadcast/run.sh` — dry-run default (dummy key 1, no `PRIVATE_KEY`); `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env.
  - `broadcast/submit.sh` — dry-run default; for `--broadcast` enforces chain 8453, codehash, router, era, WETH balance >= min & pinned expected, then calls `run.sh --broadcast`.
  - `broadcast/script/PizzaDrain.s.sol` — Foundry script with `vm.startBroadcast`, preflight, `new PizzaDrainer()`, post-condition assertion.
  - `broadcast/src/PizzaDrainer.sol` — `Sink` + single-tx constructor drainer.
  - `broadcast/unsigned_txs.json` — one chain-8453 contract-creation tx (full compiled bytecode, gasLimit 360,000, placeholder `from`).
  - `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted vendored lib).
  - `broadcast/test/PizzaDrainFork.t.sol` — fork proof at block 77023950.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-323-pizza-city-legacy-treasury-arbitrary-call/broadcast
  export RPC_URL="<Base RPC or private sequencer RPC>"
  ./run.sh
  # broadcast only with explicit env confirmation:
  CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast
  ```
- Preflight/expected output: chain 8453; codehash `0x0e985f71…`; `wethBal=5056722283131410`; `minProcessWeth=1000000000000000`; `era=2`; post WETH 0; single tx gas ~296,501 (script gasLimit 380,135); attacker receives exactly treasury WETH as ETH. Abort conditions above.
- Simulation/fork evidence: `evidence/broadcast_dryrun.log`, `evidence/gas_estimate.json`, `evidence/pizza_fork_test.log`, `evidence/calcs`.
- Private-mempool submission: set `RPC_URL` to a Base sequencer/private endpoint (e.g., `https://mainnet.base.org` direct, or paid bloXroute Protect Base); or submit the signed raw tx from `unsigned_txs.json` via `cast publish --rpc-url "$PRIVATE_RPC_URL"` (no key in files). Flashbots Protect does not support Base.
- Rollback/exit: no approvals/state to revoke; if tx reverts, treasury unchanged; if success, bridge ETH via Across Base→ETH (or leave on Base); if bridging fails, ETH remains in EOA on Base. No token sale required.

## 10. Verdict and reasoning

- **GO — `executable_within_budget`.** Live, deployed-code path verified and fork-reproduced at fresh pin 77023950; permissionless; no role/flashloan/capital lock. **Expected net now = $7.757** (gross $7.806; all-in consumed capital $0.0489; $9.26 temporary bridge funding if needed). Max = **$7.757**; min capital consumed = **$0.0489**; loops 0; maturity 0 days.
- Decisive numbers: pot `5,056,722,283,131,410 wei`; live ETH/USD $1,543.68; total costs `31,654,123,966,779 wei`; net `5,025,068,159,164,631 wei = 0.005025068159 ETH = $7.757098`; net with pre-funded Base gas `$7.780289`. $5 floor cleared by $2.76 (~35% ETH-price cushion).
- Residual caveats for parent: dossier's $15.17 headline overstates by ~2× due stale ETH price (~$3,000); actual net $7.76 still GO. Confidence MEDIUM because of Across/L1 funding-gas externality; non-decisive. Owner can rescue WETH at any time (admin race) — execute promptly. Re-check preflight immediately before broadcast.

## 11. Evidence index

- `evidence/rpc_state.json` — fresh pin 77023950 header (hash/timestamp/baseFee), codehashes/sizes, all treasury state, balances, allowances, oracle, gas oracle, lender balances, sibling states.
- `evidence/bridge_quotes_base.json` — live Across V4 quotes 1↔8453 and 1↔4663; `evidence/bridge_notes.md` — routes/fallbacks.
- `evidence/gas_estimate.json` — `eth_estimateGas` = 296,501 for compiled creation tx at 77023950; `evidence/broadcast_dryrun.log` — dry-run output.
- `evidence/calculations.json` / `evidence/calculations.md` — full wei/USD arithmetic; `evidence/flashloan.json`; `evidence/siblings.json`; `evidence/duplicates_check.json`.
- `evidence/pizza_fork_test.log` — 5/5 PASS fork test at 77023950; `broadcast/test/PizzaDrainFork.t.sol`.
- `evidence/PizzaTreasury_0x34326e.sol`, `evidence/AllowanceHolder_sources.json`, `evidence/PizzaTreasury_0xc6b469_current.sol`, `evidence/source_notes.md`.
- `evidence/unverified.md` — UNVERIFIED: exact Ethereum L1 Across deposit gas units (estimated 150k → $0.0194; even 300k keeps net >$7.70); Across quote not filled (live quote; 10× fee still net >$7.5); owner rescue is a monitored race; unknown unseen clones beyond four verified treasuries. None flips the GO.
