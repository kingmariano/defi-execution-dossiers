# EX-236 — SuperBoring — Base

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:11:35Z (Base block 77013600)
**Dossier:** `extractables/executable_now/EX-236-superboring-stranded-outtoken-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`TorexCore._moveLiquidity()` measures the out-token payment as the TOREX's **entire ETHx
balance after the callback** rather than the mover-supplied delta. At Base block **77013600**,
the SUP/ETHx TOREX `0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be` still holds **15,387,547,075,034,900
wei ETHx (0.015387547 ETHx)** with `outTokenDistributionPool.getTotalUnits() = 0` and
`getLiquidityEstimations() = (0,0,500531,0)` (zero in-token liquidity, zero minOut). Creating a
1 wei/sec SUP flow gives 1e11 units, so a zero-outToken callback sweeps
**15,387,500,000,000,000 wei ETHx = $23.588** at the live Chainlink ETH/USD price
$1,532.958. After live Base gas+L1 fee ($0.05049), 1e9 wei SUP acquisition ($0.0000015), and
live Across round-trip bridge fees ($0.0260), **expected net now is $23.51**. Minimum
practical cross-chain capital is **$0.51** (Across 0.00033 ETH inbound practical minimum;
official Base bridge route ~$0.16), well under the $500 budget. The path is permissionless,
atomic in one `sweep()` call, and one-shot (not loopable). **GO — executable within budget.**

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** SuperBoring streaming DEX on Base (chain id `8453`).
  TOREX SUP/ETHx market `0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be`; out-token Super ETH
  (ETHx) `0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93`; out-token distribution pool
  `0x818fFED19191CB7d0514601E8293E7839B165B61`; in-token SUP
  `0xa69f80524381275A7fFdb3AE01c54150644c8792`; SUP/WETH Uniswap V3 pool
  `0xc4838FbEef72Ba0719A4C4F1eFEec68991b74A20`; Superfluid CFA forwarder
  `0xcfA132E353cB4E398080B9700609bb008eceB125`.
- **Fresh pin:** Base block **77013600**, hash
  `0x0ae07d61d3b60ee33b3d5981996dbbe1bb4857696892f39c63ebd644d7773fc9`, timestamp
  `1798593095` (2026-12-30T01:11:35Z). Dossier pin was 76090000 (2026-12-27T21:52:55Z).
- **Deployed code:** TOREX runtime 14,800 bytes, keccak256
  `0xdf4d509babc2ea73f92e15636c87dad024a50fa5dd3cf350ad0b58e5c93397df`, unchanged at the fresh
  pin. Implementation `0x64f2f2cad8011840556fccad147c25b1eeacb0a7` is 23,796 bytes (keccak
  `0x79e0a6caed28f5d71c84e2a33cc56655e5b2c4a50c293921be7cb50b4d055b73`) and the verified
  `TorexCore.sol` source at lines 141-173 contains the exact bug:
  `result.outAmount = _outToken.balanceOf(address(this));` after the mover callback, then
  `if (result.outAmount < result.minOutAmount) revert` and GDA distribution. No pause, role,
  allowlist, or upgrade gate is on `moveLiquidity` (caller only needs to implement
  `moveLiquidityCallback` returning `true`). ETHx proxy
  `0x46fd5cfB...` runtime 1,444 bytes keccak `0xc4adb553f51654f72d7d25956e50b2f19acb0b83729cce7c00bad7e42c1af64a`;
  its `downgradeToETH` redeems 1:1 from the Aave V3-backed yield backend (fresh fork trace).
- **Live state read (raw calls in `evidence/live_state_pin.json`):**
  - `ETHx.balanceOf(TOREX)` = `15387547075034900` wei.
  - `pool.getTotalUnits()` = `0`.
  - `TOREX.getLiquidityEstimations()` = `(0, 0, 500531, 0)`.
  - `TOREX.estimateApprovalRequired(1)` = `500531` wei SUP.
  - `TOREX.outTokenDistributionPool()` = `0x818f...`; `ETHx.totalSupply()` =
    `87699834769858458796`; `ETHx.getUnderlyingToken()` = `0x0`; `ETHx.getHost()` =
    `0x4C073B3baB6d8826b8C5b229f3cfdC1eC6E47E74`.
  - `TOREX.codehash` matches recorded bytecode; `durationSinceLastLME = 500531 != 0`, so the
    same-block guard does not block.
- **Fork proof at fresh pin:** `broadcast/test/EX236FreshPin.t.sol` passes on fork block
  77013600: the sweeper captures exactly `15,387,500,000,000,000` wei ETHx, redeems to ETH,
  leaves `47,075,034,900` wei ETHx dust (below one 1e11-unit GDA unit), and beneficiary gains
  `15,387,499,000,000,000` wei ETH (capture minus 1e9 wei SUP swap dust). Log:
  `evidence/fork_test.log`.
- **Dossier difference table (full JSON in `evidence/dossier_vs_live.json`):**

| Item | Dossier at block 76090000 | Live at block 77013600 | Reconciliation |
|---|---|---|---|
| TOREX ETHx balance | 15,387,547,075,034,900 wei | 15,387,547,075,034,900 wei | unchanged; still live |
| pool totalUnits | 0 | 0 | unchanged |
| durationSinceLastLME | 315,811 | 500,531 | +184,720 s; non-zero guard passes |
| estimateApprovalRequired(1) | 315,811 wei SUP | 500,531 wei SUP | scales with duration; still <1e-12 SUP |
| ETH price | $1,570.99 (DefiLlama, Dec 27) | $1,532.95800914 (Base Chainlink at pin) | −2.42%; gross $24.17 → $23.588 |
| gas | PoC 5,736,963 gas at 0.005 gwei ≈ $0.045 | helper deploy 774,989 + sweep 4,664,211 + 2×21,000 intrinsic = 5,481,200 gas at 6,000,000 wei = $0.05041; L1 fee upper bound $0.000075 | similar; live now includes L1 data fee and deployment |
| SUP funding | 0.0001 WETH (~$0.16) for 110.37 SUP retained | only 1e9 wei WETH ($0.00000153) buys 1,154,562,020,418,439 wei SUP; enough for approval+buffer; leftover returned | dossier PoC overfunded 100,000×; not material |
| net USD | ≈$24.12 after gas | **$23.51** after live gas, L1 fee, SUP dust and live Across round-trip fees | dossier overstated ~$0.61 (ETH price + omitted bridge) |
| other TOREX balances | "dust/non-distributable" | `0xdc6e...` holds 553.599 USDCx but totalUnits 2.321e24 > outBalance 5.536e20 wei; fork proves actualOutAmount=0 even with 1e26 attacker units | wording imprecise; non-extractable verified |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base (funding):** Across V3 SpokePool deposit, Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Live API quote for `0.00033 ETH`
  (`330000000000000` wei, smallest amount tested above the API fee floor): total relay fee
  `1,899,575,616,503` wei (~$0.00291), output `328,100,062,263,433` wei ETH on Base, min
  deposit `324,753,349,830,803` wei, ~2 s fill. Larger `0.0005 ETH` quote: fee
  `1,916,906,263,257` wei, output `498,083,093,736,743` wei. Fallback: canonical Base
  L1StandardBridge `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` `bridgeETHTo` (L1 gas only,
  ~100k gas × 0.045 gwei mainnet base fee = ~$0.007, 1-3 min, no meaningful minimum). Both
  bridge contracts have live bytecode (checked in `evidence/bridge_quotes.json`).
- **Base → Ethereum (repatriation):** Across V3 SpokePool Base → Ethereum. Live quote for
  `0.0156765 ETH` total (captured ETHx plus returned bridge dust): total fee
  `15,650,671,284,901` wei (~$0.0240), output `15,660,849,328,715,099` wei, ~6 s; min deposit
  `324,753,349,830,803` wei. For `0.015387499 ETH`: fee `15,042,880,154,223` wei, output
  `15,372,456,119,845,777` wei. Fallback: canonical Base L2StandardBridge
  `0x4200000000000000000000000000000000000010` + OptimismPortal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (7-day challenge; safe but slow), or retain
  native ETH on Base.
- **Gas token:** Base native gas is ETH; the inbound bridge delivers both gas ETH and the
  1e9 wei swap dust. No separate gas-token purchase.
- **Net repatriated value:** gross `0.0153875 ETH` = **$23.58839**; less gas+L1 `$0.05049`,
  swap dust `$0.0000015`, Across inbound `$0.00291`, Across outbound `$0.0240` →
  **$23.51** net at the ETH treasury. All quotes are live API responses saved in
  `evidence/bridge_quotes.json` (captured 2026-12-30 ~02:20Z).

## 3. Private mempool / front-running

Base is an OP Stack L2 with a single sequencer and **no public pending-transaction mempool**
in the Ethereum sense; there is no canonical Flashbots Protect/MEV Blocker endpoint for Base
(Flashbots Protect is Ethereum-mainnet only). bloXroute Protect/BackRunMe supports Base with a
paid account; otherwise submit directly to the Base sequencer (`https://mainnet.base.org`) or
a private Base RPC through `RPC_URL`/`BROADCAST_RPC_URL`. The exploit itself is one atomic
`sweep()` call; the only separate tx is the helper deployment (no funds at risk). The helper
restricts `sweep()` to `beneficiary`, so a copycat cannot call our helper, but could deploy
their own helper and call TOREX first after seeing the deployment. Worst-case loss on a race
is deployment + gas (~$0.05); no principal is at risk. Recommend back-to-back deployment and
sweep via a private/trusted Base RPC; never submit through a public third-party relay that
broadcasts calldata to a pending pool.

## 4. Flashloan feasibility

All hypotheses and live lender reads are in `evidence/flashloan.json`.

1. **Atomic flashloan of required asset (SUP):** required SUP is only **514,931 wei** (approval
   500,531 + Superfluid 4h buffer 14,400) = 5.15e-13 SUP ≈ $6.8e-16. Aave V3 Base
   `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` `getConfiguration(SUP) = 0` (not listed);
   Balancer V2 Vault `0xBA1222...BF2C8` SUP balance = `0`. Uniswap V3 SUP/WETH pool
   `0xc4838F...4A20` holds **14,631,484.716 SUP / 11.163942 WETH**, so `pool.flash()` could
   lend the dust at the 0.30% fee tier (`1,545,000` wei SUP ≈ $2e-9), but the recovery
   callback adds ~50k gas (~$0.00046) versus simply swapping 1e9 wei WETH. **Unnecessary.**
2. **Acquisition-only flashloan of WETH to buy SUP:** only 1e9 wei WETH ($0.00000153) is
   needed. Aave V3 Base WETH aToken `0xD4a0e0b9149BCee3C920d2E00b5dE09138fd8bb7` holds
   **21,467.569 WETH** (liquid); Balancer Vault holds **21.0208 WETH**. Aave V3 5 bps flash
   fee on 1e9 wei = 500,000 wei (~$7.7e-10); gas overhead far exceeds it. **Unnecessary.**
3. **LP / receipt / PT token flashloan:** not applicable. The exploit needs no LP shares,
   receipt tokens, or principal; the value is TOREX's pre-existing ETHx, distributed through
   GDA units created by a SUP flow.
4. **Flashloan + collateralized loop:** no loop/leverage; one-time stranded balance. All-in
   in-chain pre-capital <$0.06; flashloan cannot increase the capped 15,387,500,000,000,000 wei
   ETHx gross.
5. **Cross-chain / non-atomic variant:** none needed; entire exploit is atomic on Base.
   Bridge is only treasury funding/repatriation.
6. **Final determination:** **unnecessary** — capital is dust (gas ~$0.0505, swap 1e9 wei,
   SUP 514,931 wei; min cross-chain ticket $0.51). `flashloan_feasible=false`,
   `flashloan_provider` records none/unnecessary, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** in-chain execution needs ~$0.0505 gas + $0.00000153 swap
  dust + 514,931 wei SUP (~$0). From an Ethereum treasury, Across's practical inbound
  minimum is `0.00033 ETH` = **$0.5059** plus ~$0.007 L1 deposit gas → **$0.513 minimum**;
  official L1StandardBridge can lower this to ~$0.16 by sending 0.0001 ETH (L1 gas ~$0.007).
  Principal is returned; the bridge ticket is the binding floor. **Fits $500 comfortably**
  (shortfall $0).
- **Loopability:** **not loopable; 1 one-shot execution**. After `sweep()`, the TOREX ETHx
  balance is `47,075,034,900` wei, below the minimum GDA unit of `1e11` (flowRate 1 × scaler
  1e11); with `totalUnits = 0` and no way to make a sub-1e11 unit, the residue cannot be
  distributed. There is no per-epoch accrual or repeatable reward; only if a third party
  later sends additional ETHx above 1e11 could a new sweep occur. `loopable=false`, `loops=0`.

## 6. Maximum profit and siblings

- **Optimized size:** the captured amount is fixed by the TOREX's stranded balance; no size
  optimization possible beyond taking all of it. Gross `15,387,500,000,000,000` wei ETHx =
  **$23.58839** at live Chainlink $1,532.95800914/ETH (Uniswap V3 WETH/USDC 0.05% spot
  confirms $1,533.993). The 1 wei/sec flow is optimal: flowRate=1 yields units `1e11`; higher
  flow rates raise units and, if units exceed `outAmount`, GDA rounding drives
  `actualOutAmount` to 0 (and increase the SUP back-adjustment cost). `max_profit_usd = $23.51`
  after all live costs.
- **Sibling scan (`evidence/siblings.json`):** all **42 Base + 4 Optimism (pin 161498216) +
  10 Arbitrum (pin 537911915)** TOREX markets were read fresh:
  - **Target `0xfdf3...`:** 15,387,547,075,034,900 wei ETHx, 0 units → extractable $23.59.
  - `0xdc6ed4fe...` (SUP/USDCx): 553.599 USDCx outBalance, but totalUnits 2.321e24 ≫
    5.536e20 wei; fork test (`evidence/sibling_dc6e_extraction_test.log`) with attacker
    flowRate=1e15 giving 1e26 units yields `moveLiquidity` `outAmount=553599445611730906293`
    but `actualOutAmount=0`, claimed 0 USDCx. Not extractable via this bug.
  - All other zero-unit Base balances are dust: largest are ~$0.0023 (ETHx at `0x3692...`),
    ~$0.0010 (weETHx at `0x0320...`), ~$0.00014 HIGHERx; combined <$0.01. Optimism/Arbitrum
    zero-unit balances are <$0.0001 (22.48e9 wei ETHx = $0.000034 on OP). No other sibling
    reaches $5.
- **Duplicate/overlap check:** grep of all 416 rows of `pocs/INDEX.csv` and all prior
  `EX-01..EX-223` reports found only the current EX-236 dossier referencing SuperBoring /
  `0xfDF3e44...` / `0xdc6ed4f...`; no previous report duplicates this target. The related
  known overlap candidates in this batch (EX-400/401 vs EX-51; EX-371 vs EX-150) are unrelated
  protocols; no duplicate-GO issue.

## 7. Timing, locks and maturity

No lock, epoch, oracle, victim or privileged trigger. `durationSinceLastLME = 500531`
(non-zero) already satisfies the only timing check (`LIQUIDITY_MOVER_NO_SAME_BLOCK`); the
same-block guard prohibits calling `moveLiquidity` in the same block as a checkpoint only,
and our helper creates the flow and then moves in one tx after the existing 500,531 s gap.
Best execution: immediate at next Base block with fresh preflight (balance ≥ 0.015 ETHx,
totalUnits 0, duration != 0). No >24h lock; maturity_days=0, maturity_date="".
Dated calendar: **2026-12-30T02:20Z** live quote captured → submit deployment + atomic sweep
immediately → ETH received on Base same tx (~2 s) → Across output on Ethereum ~6 s (or
official 7-day bridge fallback) → repatriate, D+0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: TOREX upgrade/pause/code change | L | H | Preflight codehash `0xdf4d509b...` and live balance/units in run.sh and script; fresh fork test passes | Low |
| Market: ETH price moves before/after | M | L | $23.59 at $1,532.96; even −20% ETH price still ~$18.9 > $5; execute quickly and bridge quote at execution | Low |
| Exit liquidity: ETHx downgrade 1:1 to ETH | L | L | Fork trace proves `downgradeToETH` pulls 15.3875e15 wei WETH from Aave V3 (21,467 WETH liquid) and unwraps to ETH; ETHx totalSupply 87.7 ETH | Very low |
| Execution: gas spike/RPC/nonce/key | L | L | Base gas 6e6 wei; total 5.481M gas = $0.0504; L1 fee bound $0.000075; guarded run.sh, key from env only | Low |
| MEV/front-run: copycat sweeps TOREX first | M | M | Base no public mempool; private RPC/bloXroute; beneficiary-only sweep; worst-case loss ~$0.05 gas; race value small but possible | Medium |
| Bridge/funding: Across quote drifts/fails | L | L | Live quote fee $0.026 total; fallback official Base bridge (7-day) or hold Base ETH; min ticket $0.51 | Low |
| Regulatory/legal: permissionless public call | L | L | No KYC/securities/mixing; standard permissionless contract interaction on public DeFi | Low |
| Counterparty/admin: Superfluid/GDA pool admin or Aave upgrade | L | L | No admin call in path; pool admin cannot block `claimAll`; TOREX immutable per market; preflight catches changes | Low |
| Token behavior: SUP/ETHx rebase or transfer hooks | L | L | Superfluid SuperTokens standard; fork test at fresh pin proves exact balances/transfers | Low |
| **Worst-case loss including gas/bridge** | L | L | Atomic sweep reverts on failure → lose only ~$0.05 Base gas; optional bridge round-trip ~$0.026; no principal/lock at risk; worst-case ~$0.08 (plus bridge dust if abandoned) | Low |

## 9. Execution package

- `broadcast/src/SuperBoringSweeper.sol` — helper contract: wraps `msg.value` ETH to WETH,
  swaps to SUP on Uniswap V3, approves TOREX, opens 1 wei/sec SUP flow, calls
  `moveLiquidity("")` (callback returns true with zero outToken), claims GDA pool, deletes
  flow, redeems ETHx via `downgradeToETH`, returns leftover SUP and all ETH to beneficiary.
- `broadcast/script/EX236Sweep.s.sol` — Foundry script; reads `PRIVATE_KEY`/`RPC_URL` from env;
  `DRY_RUN` default true (local prank simulation with dummy key + `vm.deal`); broadcast branch
  uses `vm.startBroadcast(pk)` and requires `CONFIRM_BROADCAST=YES_SWEEP_EX236`.
- `broadcast/run.sh` — guarded launcher (dry-run default; preflights chain id, codehash,
  TOREX ETHx ≥ 15e15 wei, totalUnits == 0, duration != 0; broadcast requires env confirmation).
- `broadcast/submit.sh` — raw-tx submitter; never signs; requires `SIGNED_TX` +
  `CONFIRM_SUBMIT=YES_SUBMIT_EX236` on chain 8453.
- `broadcast/unsigned_tx.json` — unsigned deployment + `sweep()` templates (placeholder
  beneficiary `0x...bEEF`); replace with your EOA/deployment address.
- `broadcast/test/EX236FreshPin.t.sol` — fork proof at block 77013600.
- `broadcast/README.md` — full commands, env names, expected output, abort conditions,
  explorer links, private-mempool guidance, rollback.

Exact dry-run command (copy-paste):
```bash
cd broadcast
RPC_URL="https://mainnet.base.org" ./run.sh --dry-run
# expected: TOREX ETHx 15387547075034900 -> 47075034900; sender +0.015387499 ETH; no broadcast
```
Broadcast (user's machine, keys only in env):
```bash
export PRIVATE_KEY="<your-key>"
export RPC_URL="https://mainnet.base.org"   # or private Base RPC
export CONFIRM_BROADCAST="YES_SWEEP_EX236"
./run.sh --broadcast
```
Private mempool: Base sequencer direct / private Base RPC (bloXroute Protect/BackRunMe if
paid account); no public mempool. Rollback: deployment tx has no funds; if sweep reverts or
copycat wins, abort and only gas (~$0.05) is lost; no approvals from victim, no principal.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Live state at Base block 77013600 still has the exact
vulnerable balance and zero units; deployed bytecode/codehash unchanged; fresh fork proves
capture of 15,387,500,000,000,000 wei ETHx and 1:1 ETH redemption. Gross $23.588; all-in net
after gas+L1 ($0.0505), SUP dust ($0.0000015), and live Across round-trip fees ($0.0260) is
**$23.51**. Minimum capital **$0.51** (Across) / ~$0.16 (official bridge), well under $500.
Confidence **HIGH**: live state, code, fork execution, exit redemption, price, gas and bridge
quotes all verified at/around the pin; the only residual is execution timing/MEV and small
bridge quote drift, quantified above. No loop/maturity: one-shot.

## 11. Evidence index

- `evidence/live_state_pin.json` — 35 raw JSON-RPC calls at Base block 77013600 (block header,
  TOREX/ETHx/SUP/pool reads, Chainlink ETH/USD, Uniswap pools, Aave/Balancer balances,
  GasPriceOracle L1 fee bound) and code hash/size verification.
- `evidence/torex_runtime.hex`, `evidence/ethx_runtime.hex` — raw runtime bytecode saved.
- `evidence/dossier_vs_live.json` — full dossier reconciliation table.
- `evidence/fork_test.log` — fresh-pin Foundry test output (`test_sweep_fresh` PASS; exact
  gain, remaining dust, deployment runtime).
- `evidence/SiblingDc6e.t.sol`, `evidence/sibling_dc6e_extraction_test.log` — negative
  sibling proof (`actualOut=0`).
- `evidence/siblings.json` — full 42 Base / 4 OP / 10 Arbitrum TOREX scan and valuations.
- `evidence/calculations.json` — exact arithmetic (gross, gas, L1, swap, bridge, net, min
  capital, loopability, flashloan).
- `evidence/flashloan.json` — tested flashloan hypotheses and live lender reads.
- `evidence/bridge_quotes.json` — raw Across V3 quotes (inbound 0.00033/0.0005 ETH, outbound
  0.015387499/0.0156765 ETH), min-deposit rejection below floor, mainnet base fee, code
  presence checks for L1/L2 bridges and SpokePools.
- `evidence/broadcast_dryrun.log` — `./run.sh --dry-run` output at pin (no broadcast).

**UNVERIFIED blockers:** none material. TOREX internal implementation source is corroborated
by the verified implementation `0x64f2...` and fresh fork execution; live 2026-12-30 bridge
quotes are time-sensitive and must be refreshed at execution; L1 fee uses the live
`getL1FeeUpperBound(10000)` bound. No sign/broadcast/transfer was performed.
