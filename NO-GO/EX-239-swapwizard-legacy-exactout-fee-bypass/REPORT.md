# EX-239 — SwapWizard legacy v3 core `swapExactOut` zero-fee affiliate bypass — BSC / Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:20:40Z BSC block 142278764 (hash `0xe3843b8bc8c98da240fababc7e06133f4ceb6fcaabbb1eb95b3c8b1f7de0881d`), Polygon block 99925746 (hash `0xfa76a150cda2b8681913c20ef0f38ea652e154f0f935baacf77352e8d9586a06`, 2026-12-30T01:29:15Z)
**Dossier:** `extractables/executable_now/EX-239-swapwizard-legacy-exactout-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy v3 `SwapWizardCore` exact-output path on BSC (`0x22E5…1aEC`) and Polygon (`0xc140…f2c9`) is live and still omits the zero-fee-affiliate `tx.origin` check: passing `0x1EF0…867F` as `affiliateCode` avoids the 10 bps treasury fee on the caller's own exact-output swap. Fresh fork runs at pinned blocks reproduce the bypass exactly (BSC 1000 USDT exact-out: honest 2.192072635595706486 WBNB vs bypass 2.189880562960110779 WBNB; fee saved **0.002192072635595707 WBNB ≈ $0.9990**; Polygon 1000 USDC exact-out: fee saved **18.766221139587693688 WPOL ≈ $1.0145**; new cores revert `R2`). **However this is not value extraction:** no victim or protocol balance is transferred; the caller still pays AMM price/fees on their own swap and can only avoid up to 10 bps of their own input. At the **$500 wallet budget the maximum fee saving is ~$0.50 (< $5)**; reaching $5 of fee saving needs **≥$5,000 notional (> $500 budget)** and still yields **$0 net profit** (a round-trip loses AMM fee/spread and gas; a flashloan cannot repay). **NO-GO.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** SwapWizard (swapwizard.xyz / DeFiRe Labs), BSC chain id 56 and Polygon chain id 137. Legacy v3 cores: BSC `0x22E51c8090086502227a66D2A2E1335D7A5B1aEC`, Polygon `0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9`. New cores (control): BSC `0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9`, Polygon `0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3`. Treasury `0x573f6bE97A306E8C2DE51890Bfc25Ad239703995`.
- **Deployed code (fresh `eth_getCode` at pins):** BSC old core 19,070 bytes, keccak `0x4ebae7144ccddd2a37efdd8bb6fa8e0d956af1577e0d80b8366391170d2b9046`; Polygon old core 19,070 bytes, keccak `0x9d91958b9de2d8f9c4350df00d2b1673995bde80f4d4d4ec0a303b293cfea0b4`. Both match dossier byte counts/verified `SwapWizardCore` family and are unchanged from dossier pins (BSC 141880134 / Polygon 99805677). New cores are 21,240 bytes (`0x9cbc…687b`, `0x2ac9…baf4`).
- **Bug path in deployed logic (re-derived by fork execution, not write-up):** old core `affiliates(0x1EF0573871C5E074C7b17cB562A40576987A867F)` returns `(ourFee=0, theirFee=0, exists=true)` live at both pins; BSC old also returns `(0,0,true)` for second code `0x4BcB390B3306d31B8a7820b65D130c94e6E09A91`; Polygon old returns `(0,0,false)` for the second code. `treasuryFeeBps()=10` on both old cores. Fork run: `quoteExactOut(tokenIn,tokenOut,amountOut,dexIdx=0,affiliate=0)` returns `(quotedIn, routeData)`; `rate=quotedIn*1e18/amountOut`, `execData=abi.encode(rate,routeData)`. `swapExactOut(...,affiliateCode=0)` spends `quotedIn` (honest includes 10 bps fee); with `affiliateCode=0x1EF0…` the old core resolves fee 0, skips the fee gross-up/distribution, spends `quotedIn/1.001` (exactly 10 bps less), delivers exact `amountOut`, and sends **0** to treasury. The new core with same `execData` and exempt affiliate reverts **`R2`** (`test_new_core_exactOut_feetExempt_reverts_R2`, `test_polygon_new_core_blocks_fee_exempt_R2`).
- **Live state raw (`evidence/live_state_bsc_pin.json`, `evidence/live_state_polygon_pin.json`):**
  - BSC old core: codehash above; `treasuryFeeBps=10`; `treasuryAddress=0x573f…3995`; `affiliates(0x1EF0)=(0,0,true)`; `affiliates(0x4BcB)=(0,0,true)`; token balances WBNB/USDT/USDC = **0**. `quoteExactOut(WBNB,USDT,1000e18,0,0)=2,192,072,635,595,706,486`.
  - Polygon old core: codehash above; `treasuryFeeBps=10`; `treasuryAddress=0x573f…3995`; `affiliates(0x1EF0)=(0,0,true)`; `affiliates(0x4BcB)=(0,0,false)`; token balances WPOL/USDC/USDT = **0**. `quoteExactOut(WPOL,USDC,1000e6,0,0)=18,766,221,139,587,693,687,429`.
  - New cores live: `treasuryFeeBps=10`, `treasuryAddress=0x573f…3995`; `affiliates(0x1EF0)=(0,1,true)` on both BSC and Polygon, and fork proves both revert `R2` when the exempt code is passed. Old cores have no pause function and remain directly callable.
- **Difference table (dossier vs fresh live):**

| Claim | Dossier | Fresh live | Difference |
|---|---|---|---|
| Pinned blocks | BSC 141,880,134; Polygon 99,805,677 | BSC 142,278,764; Polygon 99,925,746 | fresh pins ~7k BSC / ~120k Polygon blocks later |
| Old core codehashes/size | 19,070 B; verified `SwapWizardCore` | unchanged (BSC `0x4ebae7…9046`, Polygon `0x9d9195…a0b4`) | no change |
| Exempt code `0x1EF0` on old cores | `(0,0,true)` | `(0,0,true)` both | unchanged |
| Exempt code on new cores | "also on the new cores, where the check is correctly enforced" | live `affiliates(0x1EF0)=(0,1,true)` on both; still reverts `R2` | theirFee=1 live (not (0,0,true)); exploit still blocked |
| BSC 1000 USDT fee saved | 2.160065937319599450 WBNB (~$1.40 at ~$650/BNB) | **2.192072635595707 WBNB** = **$0.9990** at $455.7487/BNB | fee saved up with pool price but USD value ~$1.00; dossier USD used stale ~$650 BNB price |
| Polygon 1000 USDC fee saved | 18.337389933126996592 WPOL | **18.766221139587693688 WPOL** = **$1.0145** at QuickSwap WPOL/USDC $0.05406 | updated for fresh pool state/price |
| Profit characterization | "Net positive for any swap size where 10 bps exceeds gas (~$20–$50 notional)" | Fee discount on **caller's own swap**, not attacker profit; $0 net economic profit; $500 budget max saving $0.50; $5 saving needs ≥$5,000 notional | material correction: no victim, no cash inflow, no extraction |
| Old Polygon activity claim | 219 SwapExecuted logs in prior recon | not re-counted; quote/swap fork works live | UNVERIFIED historical log count |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC / Polygon (gas and swap principal):** Relay (`relay.link`) native ETH→BNB/POL route (deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`; prior live BSC sample in EX-101: 0.15 ETH → 0.4991 BNB, ~0.69% impact, ~1 s; smaller ~0.10 ETH). Fallback: deBridge DLN `DlnSource 0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (ETH input flat **0.001 ETH** + ~4 bps + solver margin, prior EX-133 live quote), Stargate (LayerZero) pools, or CEX (Binance ETH→BNB/POL withdrawal, KYC/min). For Polygon, native POL is the gas token; the route must deliver POL or swap USDC→POL on QuickSwap/Uniswap. Relay/deBridge API returned HTTP 429 during this 2026-12-30 run, so fresh quotes are **UNVERIFIED**; prior live fixed fees are cited and fixed costs exceed the entire fee-saving economics at budget size.
- **BSC → ETH / Polygon → ETH:** sell output token to USDT/USDC on the DEX pair (BSC Pancake V2 WBNB/USDT `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE`; Polygon QuickSwap V2 WPOL/USDC `0x6D9e8dbB2779853db00418D4DcF96F3987CFC9D2`), then Relay/deBridge to ETH. Prior fixed BSC→ETH fee **0.005 BNB** (~$2.28) + 4 bps; Polygon→ETH fixed fee comparable (deBridge/Relay); fallback Stargate pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` (BSC) or CEX. Any bridge round-trip fixed fee ($1-$4) exceeds the $0.50 maximum fee saving at the $500 budget; expected net repatriated value is **negative / $0**.
- **Gas-token acquisition:** BNB (BSC) or POL (Polygon) obtained directly via the same Relay/deBridge route or swapped from bridged USDC/USDT; minimum economic bridge amount ~$1-$2, already larger than the $0.50 budget fee saving.
- **Net repatriated value:** **$0** at budget size; even at $5,000 notional the fee saving ($5) is a discount on one's own swap, not a payout, and bridge costs consume it.

## 3. Private mempool / front-running

- **BSC:** no canonical Flashbots Protect default; use **bloXroute BSC Protect/BDN**, **48Club validator private RPC**, **NodeReal private mempool**, or own BSC node. Command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT PRIVATE_KEY=… PRIVATE_RPC_URL=<private-bsc-rpc> ./run.sh --broadcast`.
- **Polygon:** PoS uses a centralized Bor/Heimdall sequencer with **no public mempool** (transactions go directly to sequencer/RPC); no Ethereum-style Flashbots Protect. Mitigation: direct sequencer/own node or private RPC (bloXroute Polygon), single tx, low slippage (code uses user-supplied `slippageBps=50`), avoid public third-party RPC ordering. Exact package command: same with `PRIVATE_RPC_URL=<polygon-sequencer/private-rpc>` and `RPC_URL=<polygon-rpc>`.
- **Copycat/front-run analysis:** This is an ordinary public swap; there is no secret, victim, or one-time gap to steal. A searcher copying the tx sees only a caller buying an output token at market; they cannot extract the protocol fee discount from the caller beyond normal sandwich risk on the user's swap. Using private/sequencer routing avoids sandwiching; worst-case loss is normal swap slippage/gas, not a stolen balance.

## 4. Flashloan feasibility

1. **Atomic flashloan of the required asset (WBNB/WPOL):** Technically borrowable live: **Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979A7e0cB`**, WBNB aToken `0x9B00a09492a626678E5A3009982191586C444Df9` holds **124,924.075229197952093129 WBNB**; `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps = 0.05%). **Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`**, WPOL aToken `0x6d80113e533a2C0fe82EaBD35f1875DcEA89Ea97` holds **28,369,289.705529222031941296 WPOL**; premium 5 bps. Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` also has code (24,512 B) and holds 0.000435286748097377 WBNB (BSC) / 877,599.506632527158700283 WPOL (Polygon), 0% fee. Interface: `flashLoanSimple(receiver, asset, amount, data, referralCode=0)`, repayment = amount × 1.0005. **Exact math:** to obtain 1000 USDT exact-out on BSC borrow B ≈ 2.192072635595706486 WBNB (~$999); Aave fee = B×0.0005 = **0.001096036317797853 WBNB (~$0.4995)**; total owed 2.193168671913504339 WBNB. Reverse-selling 1000 USDT back to WBNB on the same market pays AMM pool fee/spread on the second leg (Pancake V3 0.01%-0.25% or V2 0.25%) and price impact, yielding **< B** (at least ~0.0002-0.005 WBNB less), so you cannot even return principal, let alone B+fee. The bypass's $1 fee saving is not extra WBNB received — it only reduces input cost of a swap whose output must be reversed; there is no external buyer at a higher price. Same math on Polygon (borrow ~18,766 WPOL ~$1,014; Aave fee ~$0.51; reverse leg loses pool fee/spread). **No profitable flashloan path.**
2. **Acquisition-only flashloan:** Identical to (1); borrowing the input token to acquire the output and repay from exit proceeds in the same tx fails because the exit is the reverse AMM leg, which returns less than borrowed principal after pool fees/spread; no price dislocation exists.
3. **LP/receipt/PT token flashloan:** Not applicable — old cores hold **0** WBNB/USDT/USDC (BSC) and 0 WPOL/USDC/USDT (Polygon) at pin; no LP/PT/receipt token is used or redeemable; the bypass touches only caller funds and transient route data.
4. **Flashloan + collateralized loop:** Not applicable — no lending/loop or yield mechanism; looping swaps only compounds AMM losses.
5. **Cross-chain / non-atomic variant:** Both chains have the same own-swap fee discount; no cross-chain arbitrage/price gap. Native/ETH bridging costs exceed savings. No non-atomic value.
6. **Final determination:** **Impossible to profit / not value extraction.** Aave/Balancer liquidity is ample and technically borrowable, but every flashloan round-trip loses AMM fees/spread and cannot repay principal+fee; max fee saving at the $500 budget is **$0.50 (< $5)** and net profit is **$0**. `verdict.json` records `flashloan_feasible=false` (no economically feasible exploit financing), provider details, and fee reference $0.50 per ~$1,000 borrow.

## 5. Minimum capital and loopability

- **All-in minimum to execute one bypass swap on BSC/Polygon:** the swap principal itself (e.g., **$500.01** including ~$0.01 gas for a $500 swap at $500 budget) saves only **$0.50** at 10 bps and still leaves you holding the swapped asset, not profit; on BSC gas ~150k × 0.05 gwei = 0.0000075 BNB ≈ $0.0034; Polygon gas ~150k × 275 gwei = 0.04125 POL ≈ $0.0022 plus small L1 data fee. There is no free capital path.
- **Minimum capital to reach the $5 fee-saving floor:** **$5,000 notional** (10 bps × $5,000 = $5.00), i.e. **$4,500 above the $500 budget**. Even then net economic profit is $0 (you paid $5,000 for an asset and saved $5 vs the new core; no victim pays you). `verdict.json` uses `min_capital_usd = 5000` as the threshold to reach $5 of fee saving.
- **Fits $500?** Execution of a $500 swap fits, but max fee saving **$0.50 < $5**; reaching $5 requires $5,000 (> $500 budget). No amount fits both budget and $5 floor.
- **Loopability:** **not loopable** (`loops = 0`). Repeated swaps/round-trips decay wealth by AMM fees/spread + gas each cycle; no time accrual, epoch, referral payout, or compounding. Binding constraint is that the only effect is a call-private discount on an already wealth-losing swap. Stop condition: never loop.

## 6. Maximum profit and siblings

- **Optimized size against liquidity/exit:** There is no positive-profit size; the "saving" is linear 10 bps on caller notional. At the **$500 budget**, max gross fee saving = **$0.5000**; on the live 1000-USDT benchmark, saving = **$0.9990** (BSC, 0.002192072635595707 WBNB at $455.7487) / **$1.0145** (Polygon, 18.766221139587693688 WPOL at $0.05406). Max realizable **net profit = $0** at every size because you are swapping your own funds and can only recover market value minus AMM fees/spread/gas. Optimal attacker action: do not execute for "profit"; if you were going to swap anyway, using the old core saves 10 bps vs new core.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Legacy v3 core exactOut bypass | BSC | old `0x22E5…1aEC`; new `0xf877…2aE9` | ledger balances 0; DEX liquidity deep (Pancake V3 etc.); fee 10 bps | $0 profit; $0.50 max fee saving at $500 budget; $1.00 at 1000 USDT | LIVE, fork-proven at 142278764; new core reverts R2 | `evidence/live_state_bsc_pin.json`, `evidence/fork_poc_fresh.log` |
| Legacy v3 core exactOut bypass | Polygon | old `0xc140…f2c9`; new `0xCfd2…Ebc3` | ledger balances 0; DEX liquidity deep (UniV3/QuickSwap); fee 10 bps | $0 profit; $0.50 max fee saving at $500 budget; $1.01 at 1000 USDC | LIVE, fork-proven at 99925746; new core reverts R2 | `evidence/live_state_polygon_pin.json`, `evidence/fork_poc_fresh.log` |
| Same 19,070-byte v3 core | Ethereum | old `0x649A…6c80` | fee-exempt affiliate `0x1EF0` returns `(0,0,false)` live | $0 (bypass not armed; other fixeds not known) | not vulnerable via listed affiliate; fee2 UNVERIFIED (RPC 429) | `evidence/siblings.json` |
| Same 19,070-byte v3 core | Base | old `0xA2ae…2A4d` | `affiliates(0x1EF0)=(0,0,false)`, `affiliates(0x4BcB)=(0,0,false)`; `quoteExactOut` works | $0 (bypass not armed) | not vulnerable via listed affiliates | `evidence/siblings.json` |
| Other old cores (BSC/Polygon/ETH/Base/Arb) | multi | different runtime sizes per deployer enum | not 19,070-byte v3 core | not this bug family | not exhaustively reviewed | `evidence/siblings.json` |

- **What caps total:** No value transfer exists; total extractable = **$0**. The protocol loses only its own 10 bps fee revenue when a user chooses the legacy core; users lose nothing relative to DEX execution except normal swap costs.
- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-239 for SwapWizard; none of EX-01…EX-223 execution reports covers SwapWizard/legacy exactOut fee bypass; no overlap with EX-238 (Sushi). No duplicate GO.

## 7. Timing, locks and maturity

- **Best execution window / gate:** permissionless immediate call; no oracle, epoch, keeper, report, victim, or signature gate. Old cores have no pause; codehash and exempt affiliate registration are live at pins. First-mover advantage is irrelevant because there is no profit pool.
- **Locks > 24 h:** none (`maturity_days = 0`, `maturity_date = ""`). No time accrue or maturity; no way to shorten/bypass a lock because none exists.
- **Dated calendar:** T0 now → quoteExactOut off-chain → approve + swapExactOut (same block/seconds) → receive output token; if selling, swap output to USD/Treasury asset and bridge (fees > any saving). No maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old core upgraded/fixed, pause added, or exempt affiliate removed | L | L | Preflight codehash `0x4ebae7…` / `0x9d9195…`, `treasuryFeeBps()==10`, `affiliates(FEE_EXEMPT)==(0,0,true)`; abort on change | Old core immutable/no pause; admin could remove affiliate or deprecate off-chain |
| Smart contract: quote/execData mismatch or slippage revert | M | L | Build `execData=abi.encode(quoteIn*1e18/amountOut, routeData)` live; 50 bps slippage; fork dry-run | Normal swap revert loses gas only |
| Market: AMM price impact/spread erases fee saving; output asset depeg | H | M | This is why net profit is $0; cannot treat fee saving as profit; no size is profitable | Any round trip loses fees/spread; holding output has market risk |
| Execution: gas/RPC/nonce/key handling; failed bridge | M | L | Dry-run fork; chain-id/codehash preflight; private RPC; keys env only | Worst-case loss gas ~$0.003-$0.01 on failed swap; bridge fee loss if bridged |
| MEV/front-run: sandwiching public swap on BSC/Polygon | M | M | Private BSC route (bloXroute/48Club/NodeReal) or Polygon sequencer/direct/private RPC; slippage 50 bps | Sequencer/validator ordering risk remains; private route reduces it |
| Bridge/cross-chain: ETH↔BSC/Polygon fixed fees/delay/failure | H | M | Not economically viable for ≤$5 saving; avoid bridging; if used, Relay/deBridge with Stargate/CEX fallback | Fixed fees $1-$4 exceed budget saving $0.50; funds can stick if bridge fails |
| Regulatory/legal: token classification/sanctions/KYC | L | L | Lawful venue, self-custody; no victim/exploit funds | Minimal for a normal swap; tax reporting on trades |
| Counterparty/admin: treasury/affiliate admin changes, old core deprecation | L | L | Preflight live state; no admin cooperation required | Admin can remove fee-exempt affiliate (would change finding) |
| Token behavior: WBNB/WPOL wrap, USDT/USDC standard; no fee-on-transfer issue in tested path | L | L | Fork tests show exact amountOut delivered; approve standard ERC20 | None observed |
| Worst-case loss | — | — | No principal is required to test; on swap execution worst case is gas + slippage/price move on your own trade; bridging adds fixed fee loss | Gas ~$0.003-$0.01 per attempt; do not bridge for this finding |

## 9. Execution package

- `broadcast/README.md` — commands, addresses, env names, expected output, abort conditions, explorer links, private route, rollback, cross-chain info.
- `broadcast/run.sh` — guarded runner for chain 56 or 137: default `--dry-run` (local fork, no key); `status` checks chain id, old core codehash, treasury fee 10, exempt affiliate `(0,0,true)`; `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` on same chain.
- `broadcast/submit.sh` — wrapper for `--broadcast` with identical gates.
- `broadcast/script/Exec239.s.sol` — no-dependency Foundry script; `DRY_RUN=1` forks RPC_URL, locally funds prank actor, runs honest vs bypass swaps on identical snapshot and emits `FeeBypassRun`; `DRY_RUN=0` uses `vm.startBroadcast(PRIVATE_KEY)` and sends approve + one `swapExactOut` with the exempt affiliate (explicitly a discount on caller's own swap, not profit).
- `broadcast/unsigned_tx.json` — unsigned template for both chains with live quotes/values, selectors, no key/signature/nonce/gas.
- **Exact commands:**
  ```sh
  cd execution-campaign/reports/EX-239-swapwizard-legacy-exactout-fee-bypass/broadcast
  export RPC_URL=<bsc-or-polygon-rpc>       # env name only; chain id 56 or 137
  ./run.sh status
  ./run.sh --dry-run                         # no key; expects preflight + FeeBypassRun
  export AMOUNT_OUT=<raw-output-units>       # optional; default 1000e18 BSC / 1000e6 Polygon
  # NOT RECOMMENDED (NO-GO; double-gated):
  export PRIVATE_KEY=<signer-key-in-env>
  export PRIVATE_RPC_URL=<private-rpc-in-env>
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND
  export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT
  ./run.sh --broadcast
  ```
- **Expected dry-run output (validation run at BSC block 142286131 / Polygon block 99927619):**
  - preflight shows `old_core=0x22E5…` (BSC) / `0xc140…` (Polygon), `codehash` matching, `treasuryFeeBps=10`, `affiliates=(0,0,true)`, token addresses and default `AMOUNT_OUT=1000000000000000000000` (BSC) / `1000000000` (Polygon).
  - BSC event `FeeBypassRun(... quotedIn: 2190202547844007745, honestSpent: 2190202547844007745, bypassSpent: 2188012345296163737, feeSaved: 2190202547844008, receivedOut: 1000000000000000000000, dryRun: true)`.
  - Polygon event `FeeBypassRun(... quotedIn: 18921734525313839582699, honestSpent: 18921734525313839582699, bypassSpent: 18902812790788525743116, feeSaved: 18921734525313839583, receivedOut: 1000000000, dryRun: true)`.
  - Ends `Script ran successfully.` (values move slightly with block/pool state; pinned-fork proof values are in `evidence/fork_poc_fresh.log`).
- **Abort conditions:** missing RPC_URL; chain id not 56/137; old core codehash mismatch; treasuryFeeBps ≠ 10; `affiliates(FEE_EXEMPT)` ≠ `(0,0,true)`; `PRIVATE_KEY` set during dry-run; missing/incorrect broadcast acks; missing PRIVATE_KEY/PRIVATE_RPC_URL; private RPC chain id mismatch; signer token balance ≤ quoted input; forge simulation revert; `AMOUNT_OUT=0`.
- **Simulation/fork evidence:** `evidence/fork_poc_fresh.log` (4/4 tests PASS at pinned blocks: old core bypass BSC/Polygon, new core R2 controls), `evidence/dry_run_bsc.log`, `evidence/dry_run_polygon.log`.
- **Explorer links:** BSC old https://bscscan.com/address/0x22E51c8090086502227a66D2A2E1335D7A5B1aEC ; BSC new https://bscscan.com/address/0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9 ; Polygon old https://polygonscan.com/address/0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9 ; Polygon new https://polygonscan.com/address/0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3 ; treasury https://bscscan.com/address/0x573f6bE97A306E8C2DE51890Bfc25Ad239703995 .
- **Private-mempool submission:** BSC: bloXroute BSC Protect/BDN, 48Club, NodeReal, own node; Polygon: direct sequencer/own node or private RPC (no public mempool). Use `CONFIRM_BROADCAST=… ./run.sh --broadcast` with `PRIVATE_RPC_URL` set; never public mempool.
- **Rollback/exit plan:** approve lands but swap fails → gas lost; allowance remains, reset allowance to 0 if desired. Swap lands → caller holds output token (USDT/USDC); sell to USD on DEX/bridge if desired, accepting normal fees; no stuck contract state, no lock. No protocol funds or victim positions to unwind.

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH). The legacy v3 exactOut zero-fee affiliate bypass is **live and fork-proven** at fresh BSC/Polygon pins, and new cores correctly revert `R2`. But it is **not an extractable value bug**: no victim/protocol funds move; the caller only avoids 10 bps of the protocol fee on their own swap input, while still bearing AMM price/spread and gas and holding the swapped asset. At the **$500 wallet budget the maximum fee saving is ~$0.50 (< $5)**; reaching $5 fee saving requires **$5,000 notional (> $500 budget)** and still gives **$0 net profit**; flashloan round-trips cannot repay principal after AMM fees and the reverse leg; cross-chain fixed fees exceed any saving. Decisive blockers: (1) no value extraction/net profit is $0 at every size; (2) $500 budget caps fee saving at ~$0.50; (3) $5 fee saving needs ≥$5,000 > budget and is not profit. What would flip the verdict: a discoverable way to capture the 10 bps as cash from a third party/victim (no such flow exists in the verified code) — a mere fee-discount bug alone does not meet the extraction floor.

## 11. Evidence index

- `evidence/live_state_bsc_pin.json` — BSC block 142278764 header/hash/timestamp/gas, old/new codehash, treasury fee, affiliate states, token balances, quoteExactOut raw, Pair reserves.
- `evidence/live_state_polygon_pin.json` — Polygon block 99925746 header/hash/timestamp/gas, old/new codehash, treasury fee, affiliate states, token balances, quoteExactOut raw, WPOL/USDC pair reserves.
- `evidence/fork_poc_fresh.log` — Foundry fork replay at pinned blocks: BSC old-core bypass + R2 control; Polygon old-core bypass + R2 control (4/4 PASS) with exact token deltas.
- `evidence/dry_run_bsc.log`, `evidence/dry_run_polygon.log` — broadcast package dry-run outputs + `FeeBypassRun` events.
- `evidence/siblings.json` — same 19,070-byte v3 cores on Ethereum/Base affiliate checks, other cores note, duplicate check.
- `evidence/calculations.json` — exact fee-saved values/prices, bridge/budget math, flashloan lender balances and repayment arithmetic.
- `evidence/unverified.md` — fresh bridge quote API 429, historical Polygon swap-log count not re-counted, Ethereum fee2 affiliate RPC 429, non-exhaustive other-old-core review.
