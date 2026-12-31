# EX-231 — RATS Finance Aggregator — BSC

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:16:28Z / BSC block **142286200**
**Dossier:** `extractables/executable_now/EX-231-rats-finance-aggregator-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The `feeCall` validation bug is **real, live, and re-derived** at fresh BSC block **142286200**:
  `RatsRouter` `0x5aFF…A247` codehash `0x0cc7c7b2…490e6d` is unchanged; `status=Live(0)`, `feeBps=80`,
  `isSwapTarget(OKX)=true`, `isSwapSpender(TokenApprove)=true`. On a local anvil fork at the pin,
  `swap()` with `feeAmountIn=0.08 WBNB` and a no-spend `feeCall` succeeded and refunded the full
  0.08 WBNB (all 10 WBNB returned; router fees unchanged; `swapCount` 2861 → 2862).
- **But this is avoided protocol fee on the caller's own swap, not attacker cash profit.** No victim,
  no protocol custody, and no positive closed cycle: live PancakeSwap V2 quotes at the pin give
  **10 WBNB → 4,560.313273 USDT** and back to **9.935459 WBNB** = **−0.064541 WBNB (−$29.45, −0.6454%)**;
  500 USDT round-trip returns **497.423222 USDT (−$2.58)**. Venue fee/impact (implied 25 bps + impact)
  is strictly positive at every size.
- **Counterfactual fee saved** at the dossier's 10 WBNB size is 0.08 WBNB = **$36.51** (live WBNB
  $456.33 vs dossier $463.53 → $37.08), not received from the protocol. At the **$500 budget** the
  maximum single-swap fee saving is **$4.00 (<$5)**; a $5 saving would need **$625 notional (>budget)**.
- **Flashloan:** Aave V3 BSC Pool `0x6807…e0cB` has **124,923.438 WBNB** liquidity at the pin, 5 bps
  premium; PancakeSwap V2 pair has 13,556.0169 WBNB (25 bps implied); Balancer V2 Vault has only
  0.000435 WBNB (insufficient). A 10 WBNB Aave flashloan needs **10.005 WBNB** repaid, but the bypass
  round-trip leaves **9.935459 WBNB** → repayment shortfall **0.069541 WBNB ($31.73)**, so the cycle
  cannot repay even with a zero-fee lender (shortfall 0.064541 WBNB = $29.45).
- **Dossier error corrected:** the referral proxy address in the dossier markdown
  (`0x625e…D2B7bA…`) is a **typo**; on-chain `router.referral()` is
  **`0x625e3a7dAf4A5f6cc63D2b37A603265DBfCB64EC`** (163-byte proxy, impl `0xfba4…6795`, treasury
  `0xed6a…9c68`). The dossier's "post-pin referral account became empty" anomaly was simply reading the
  typo address; the live referral is present and swaps have continued (`swapCount` 2548 → 2861 at the
  pin, 2867 at latest dry-run).
- **Expected net now $0.00; max realizable $0.00; minimum all-in capital ≈$0.60** (Across min deposit
  0.500378 USDT + gas/swap buffer) — far below $500 but no size is profitable. **NO-GO.**

## 1. Dossier re-derivation against live state

**Pins and chain.** BSC chain id 56. Dossier pin **141871768** (hash
`0xbede6b19112896c5a6a14661e61dff927c35972079dfc1ed4877351dd3eed16c`, timestamp 1798410249 =
2026-12-27T22:24:09Z) vs fresh pin **142286200** (hash
`0x8e7c54bc68f9c5302e77aad6e6a4550745c2fe001aea37ab00bae0a499d3780d`, timestamp 1798596988 =
**2026-12-30T02:16:28Z**, gasPrice 50,000,000 wei = 0.05 gwei, baseFee 0). Delta 414,432 blocks /
2.161 days. Raw RPC calls are in `evidence/raw_live_pin.json`; decoded state in
`evidence/state_summary.json`.

**Deployed code verified unchanged and source-matched.**
- Router `0x5aFF6048F8ab4b8418456664d1c89df785C2A247`: 13,444 bytes, keccak
  **`0x0cc7c7b2538cf2c0592dc97541a43c871745268750eb4693b12a0795d4490e6d`** — exact dossier codehash.
  Etherscan V2 (chainid 56) verified `RatsRouter` solc `v0.8.28+commit.7893614a`, optimizer 200 runs,
  cancun; source matches the dossier local `RatsRouter.sol` byte-for-byte (`evidence/source_verification.json`).
- Referral proxy **correct** `0x625e3a7dAf4A5f6cc63D2b37A603265DBfCB64EC`: 163 bytes, codehash
  `0xcda6a1766d10bfb1c093c22a57d0f659f6c177d90e7951d8d1dd39fd43935fe0`; EIP-1967 impl slot =
  `0xfba4a6841d88fa5bf41e44730a3fc717d89c6795` (11,451 bytes; `RatsReferral` source verified and
  matches local file). `treasuryWallet()` = `0xed6a39fd77f11ea2250b01c30fa739d2e5a89c68`.
  Dossier **typo** address `0x625e3a7dAf4A5f6cc63D2B7bA603265DBfCB64EC` has 0 bytes of code — that is
  the source of the dossier's "empty account" anomaly.
- Config at pin: `owner=0x53Fc32d7310A080336B857563ec30cA2c8637b81`, `status=0 (Live)`, `feeBps=80`,
  `BPS_DENOMINATOR=10000`, `MAX_FEE_BPS=100`, `isSwapTarget(OKX DexRouter
  0x5994814f2C4040b863A0125A45DE152a8c2A4DEc)=true`, `isSwapSpender(TokenApprove
  0x2c34A2Fb1d0b4f55de51E1d0bDEfaDDce6b7cDD6)=true`, `isSwapTarget(spender)=false`,
  `isSwapSpender(OKX)=false`, `isFeeFree(0xBEEF)=false`, WBNB/USDT not blocked.
- Usage/liveness: `swapCount=2861` at pin (dossier block had 2548), `totalFeesBnb=5.935980305642689017 BNB`,
  `totalVolumeBnb=741.997538205337609185 BNB`; at latest dry-run (block ~142286? latest) `swapCount=2867`.
  Swaps are still executing normally after the dossier's typo observation.

**Bug path re-derived in deployed code (`RatsRouter.sol`):**
1. `swap()` `_validate` only checks `status==Live`, deadline, token in/out valid/not blocked,
   `swapCall.target` allowlisted (`isSwapTarget`), `swapCall.spender` allowlisted (`isSwapSpender`, with
   `spender` ignored only for NATIVE tokenIn).
2. `_swapTokenToToken`: `received` is measured balance delta after pulling `quote.amountIn`;
   `spent = swapAmountIn + feeAmountIn <= received`; `_requireFee(msg.sender, spent, feeAmountIn)`
   only checks the quote field `feeAmountIn >= spent * feeBps / 10000`.
3. If `feeAmountIn > 0`: `_callWithApproval(feeCall, tokenIn, feeAmountIn)` approves
   `feeCall.spender` for exactly `feeAmountIn`, calls `feeCall.target` with arbitrary `feeCall.data`,
   resets allowance to 0; `result.feeBnb = address(this).balance - bnbBefore` (actual BNB produced).
4. `_settleFee` forwards `feeBnb` to referral and books it; no check that `feeCall` consumed tokens or
   produced BNB. A no-spend allowlisted call (e.g. OKX `DexRouter.owner()` selector `0x8da5cb5b`)
   yields `feeBnb=0`; untouched `feeAmountIn` is refunded by `_refundLeftoverTokens`.
5. Consequence: caller keeps `feeAmountIn` (0.8% of own input) and pays 0% protocol fee.

**Fresh-pin fork proof** (`evidence/fork_swap_receipt.json`, `evidence/fork_proof.log`): local anvil fork
at block 142286200, attacker wrapped 10 BNB to WBNB, approved router; called
`swap(quote=(WBNB,USDT,10e18,9.92e18,0.08e18,0,2e9), swapCall=(OKX,spender,0x8da5cb5b), feeCall=(OKX,spender,0x8da5cb5b), inviter=0)`.
Result: tx `0x4672dc35…b28c` status **1**, gasUsed **156,587** @ 50,000,000 wei = `7.82935e-6 BNB`
($0.00357); attacker WBNB before 10e18 → after **10e18** (full refund); router WBNB unchanged
`2,817,674,076,715` wei; totalFeesBnb unchanged `5,935,980,305,642,689,017`; `swapCount` 2861→2862;
event logs show approve 0.08e18→0 then approve 0.08e18→0 etc. The dossier historical fork log at block
141871768 (`evidence/dossier_poc_local_fee_bypass.log`) shows honest vs bypass identical output
4,635.292712 USDT with 0.08 WBNB refunded in bypass and treasury paid in honest control; source code
hash unchanged, so that proof remains valid.

**Live liquidity / swap quotes** (`evidence/live_liquidity.json`, `raw_live_pin.json`): PancakeSwap V2
factory `0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73` pair USDT/WBNB =
`0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE`; token0=USDT, token1=WBNB; reserves
**6,202,022.332598605483734634 USDT / 13,556.016865915217279996 WBNB**; implied swap fee **25.0 bps**.
Router `getAmountsOut` at pin: 1 WBNB → **456.3333127625 USDT**; 10 WBNB → **4,560.3132730094 USDT**;
500 USDT → 1.0900508554 WBNB; 4,635 USDT → 10.0980562452 WBNB; exact reverse quotes: 4,560.3132730094
USDT → 9.9354590479 WBNB; 1.0900508554 WBNB → 497.4232221211 USDT.

### Difference table (dossier vs live)

| Item | Dossier claim | Live at pin 142286200 | Difference / assessment |
|---|---|---|---|
| Router codehash / source | `0x0cc7c7b2…490e6d`, solc 0.8.28 | identical; Etherscan verified source matches local | unchanged |
| Referral proxy | `0x625e…D2B7bA603…` (dossier markdown) and "post-pin empty account anomaly" | `router.referral()` = `0x625e3a7dAf4A5f6cc63D2b37A603265DBfCB64EC` (163 B code, impl `0xfba4…6795`); typo address `…D2B7bA…` has 0 code | **dossier typo**; anomaly explained; referral live |
| `swapCount` | 2548 at dossier block | **2861** at pin (2867 at latest dry-run) | +313 swaps since dossier; swap path live |
| `totalFeesBnb` | not stated at pin; PoC treasury increased | **5.935980305642689017 BNB**; router WBNB residual `2.817674076715e12` wei ($0.00129), USDT 0, BNB 0 | no protocol custody |
| `10 WBNB` output | `4,635.292712 USDT` at 141871768; WBNB≈$463.53 | `4,560.313273 USDT` at 142286200; WBNB=$456.333 | BNB price/quote moved −1.6%; normal |
| "Fee saved" | `0.08 WBNB ≈ $37.08`, described as net positive | 0.08 WBNB = **$36.51** counterfactual; **actual closed round-trip −$29.45** on 10 WBNB; **$500 budget max fee saving $4.00** | **dossier conflated relative fee avoidance with absolute profit** |
| Gas | "<$0.40 at 3 gwei"; typical <$0.02 | measured 156,587 gas @50M wei = **$0.00357**; 2M gas hypothetical = $0.0456 | gas cheap, but doesn't cure negative spread |
| Min capital / bridge | not computed | Across min deposit 0.500378 USDT; ETH→BSC fee $0.01264 on 100 USDT (~2s); BSC→ETH fee $0.028198 on 100 / $0.125128 on 1000 (~8s) | **dossier omitted all bridge/exit costs** |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live Across Protocol v3 SpokePool quotes (`evidence/bridge_quotes.json`, collected 1798598699 /
2026-12-30T02:44:59Z; source `https://app.across.to/api/suggested-fees`; BSC USDT/USDC
`allowUnmatchedDecimals=true` required for 6↔18 decimal migration):
- **ETH → BSC (gas token BNB + trade capital):**
  - Across Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → BSC SpokePool
    `0x4e8E101924eDE233C13e2D8622DC8aED2872d505`.
  - Quote 100 USDT Ethereum → 100 USDT-BSC: relayFeeTotal **12,640 raw = $0.01264**, fill **~2 s**,
    minDeposit **0.500378 USDT**, max instant 100,000 USDT.
  - Quote 100 USDC Ethereum → 100 USDC-BSC: fee **12,809 raw = $0.01281**, ~3 s, min **0.500115 USDC**.
  - Quote 0.01 ETH (WETH) → WETH-BSC `0x2170Ed0880ac9A755fd29B2688956BD959F933F8`: fee
    **0.00000270856 WETH ≈ $0.00416** at ETH $1,537.48, ~2 s, min 0.00032489 ETH.
  - **Gas token acquisition:** bridge USDT/WETH to BSC, then swap a small amount to BNB on PancakeSwap V2
    router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (25 bps + gas), or CEX withdraw BNB. Because BNB
    gas is ~$0.0036/swap, a ~$0.10–$0.20 USDT→BNB swap suffices.
  - Fallbacks: CEX Binance/OKX withdraw BNB; BNB Chain native bridge; Stargate/LayerZero (not live-quoted
    in this pass — UNVERIFIED); CEX route has KYC/custody/counterparty risk.
- **BSC → ETH (repatriation of USDT output):**
  - Same Across contracts reversed: BSC `0x4e8E…d505` → Ethereum `0x5c7B…35C5`.
  - 100 USDT-BSC → 100 USDT Ethereum: relayFeeTotal **28,198,000,000,000,000 wei = 0.028198 USDT
    (~$0.0282)**, fill **~8 s**, minDeposit **0.500378786741563363 USDT**.
  - 1,000 USDT-BSC: fee **0.125128 USDT (~$0.125)**, same min, ~8 s.
  - Then Ethereum USDT → WETH/ETH on Uniswap V3 USDT/WETH 0.05% pool `0x4e68Ccd3E89f51C3074ca5072bbAC773960dFa36`
    (or CEX). Fallback: canonical BSC→ETH bridge (slower/challenge), CEX withdraw USDT/USDC.
- **Net repatriated value:** at any size there is no positive extraction to repatriate; a 10 WBNB
  round-trip loses $29.45 before the ~$0.04 bridge round-trip, and at $500 budget the fee saving
  ($4.00) is less than the $5 threshold and less than the absolute venue loss ($2.58 at 500 USDT).
  Fixed bridge/exit minimums ($0.50 each way) make small profits uneconomic. Net = **$0**.

## 3. Private mempool / front-running

- BSC is EVM with a public mempool and validator/MEV builders. Verified live endpoints from this
  environment: **Merkle BSC RPC `https://bsc.merkle.io`** (chain id 0x38 = 56) and **48Club validator
  RPC `https://rpc.48.club`** (0x38); both work as `PRIVATE_RPC_URL`/`RPC_URL` for direct submission.
  bloXroute BSC Protect endpoints did not respond without an account in our probe (UNVERIFIED;
  paid bloXroute/Merkle endpoints exist but not required here). Name: **Merkle BSC** (`https://bsc.merkle.io`);
  submission command `PRIVATE_RPC_URL=https://bsc.merkle.io CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX231 bash ./submit.sh`
  (do not run for this NO-GO). No Flashbots Protect on BSC; 48Club is a validator RPC, not a private bundle relay.
- **Copycat/front-run analysis:** the transaction is `swap()` with caller-supplied `quote`,
  `swapCall`/`feeCall`; a searcher can see the calldata in public mempool. There is no victim balance
  or protocol custody to steal; a copycat reusing your calldata from their own address needs their own
  WBNB and simply executes their own swap (the fee bypass is available to anyone). The only risk is
  sandwiching your DEX leg (you supply `swapCall` calldata with a minAmountOut; use tight `MIN_AMOUNT_OUT`,
  small size, direct/private RPC). Worst-case loss is your own gas + slippage on your own swap; no
  third-party funds are at risk.

## 4. Flashloan feasibility

**Hypothesis 1 — atomic flashloan of required asset (WBNB), live providers verified at pin 142286200
(`evidence/flashloan_providers.json`):**
- **Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB`** (code 1,933 B — proxy; codehash
  `0xa2aac6…`; WBNB reserve aToken `0x9B00a09492a626678E5A3009982191586C444Df9`, underlying verified
  by `UNDERLYING_ASSET_ADDRESS()` = WBNB): aToken holds **124,923.438006220968044661 WBNB** at pin
  (~$57.0M), `FLASHLOAN_PREMIUM_TOTAL()` = **5 bps (0.05%)**.
  - Interface: `IPool.flashLoanSimple(address receiverAddress,address asset,uint256 amount,bytes params,uint16 referralCode)`;
    callback `executeOperation(address asset,uint256 amount,uint256 premium,address initiator,bytes params)`.
  - Repayment for 10 WBNB: premium **0.005 WBNB ($2.2817)**, repay **10.005 WBNB**.
  - Path after swap: bypass WBNB→USDT at live route leaves 4,560.313 USDT; to repay WBNB you must buy
    WBNB back: 4,560.313 USDT → **9.935459 WBNB** (exact live Pancake quote). **Shortfall vs 10.005 =
    0.069541 WBNB = $31.73.** Even at zero lender fee shortfall = 0.064541 WBNB = $29.45. Atomic
    flashloan cannot be repaid; net after fee would be **−$31.73** at 10 WBNB. The loss scales linearly;
    no size repays because the venue round-trip multiplier is <1.
- **PancakeSwap V2 WBNB/USDT pair** `0x16b9…0daE`: reserves **13,556.0169 WBNB / 6,202,022.33 USDT**;
  flash swap via `swap(amount0Out,amount1Out,to,data)` + `pancakeCall` callback; implied fee **25 bps**
  (0.2506% repayment on same-asset loan). For 10 WBNB borrow repayment ≈ 10.02506 WBNB; shortfall vs
  9.935459 = 0.08960 WBNB ($40.88). Cannot repay/profit.
- **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (24,512 B, codehash `0x53be49…`):
  WBNB balance only **435,286,748,097,377 wei = 0.000435 WBNB (~$0.20)** → insufficient liquidity.
- **Other BSC lenders** (Venus native market etc.) are collateralized lending, not atomic flashloan;
  no need to enumerate for a mechanism that cannot repay.

**Hypothesis 2 — acquisition-only flashloan (borrow USDT, buy WBNB, bypass swap back, repay USDT):**
Using exact live quotes, 500 USDT → 1.0900508554 WBNB → 497.4232221211 USDT; loss **$2.5768**;
plus Aave 5 bps 0.25 USDT → repay 500.25 USDT, shortfall **$2.8268**. Cannot profit.

**Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable. Required asset is underlying WBNB;
no LP/receipt/PT token avoids the WBNB principal or its repayment. Aave lends WBNB directly via
`flashLoanSimple`; wrapping/unwrapping adds no value.

**Hypothesis 4 — flashloan + collateralized loop:** not applicable. The protocol pays nothing to the
caller; there is no yield/rebate loop, and borrowing against collateral adds interest while the closed
swap cycle has negative venue spread. No positive-carry loop exists.

**Hypothesis 5 — cross-chain / non-atomic substitute:** possible to acquire WBNB/USDT from ETH via
Across and swap via Rats, but all-in negative and capital >$500 for any $5 counterfactual fee saving;
requires no atomicity because the bug is a normal swap parameter check. Best non-atomic funding is
Across USDT/USDT-BSC ($0.01264 fee on $100) + PancakeSwap to WBNB, but no profit.

**Final determination:** **feasible lenders exist**, but atomic flashloan **cannot be repaid** from
the bypass cycle (10 WBNB Aave shortfall $31.73; zero-fee shortfall $29.45; Pancake shortfall $40.88);
for mechanics, **flashloan is unnecessary** — attacker needs only owned `tokenIn`/dust gas and the
maximum fee saving at the $500 budget is **$4.00 < $5**. Recorded `flashloan_feasible=false` for the
exploit path (lender liquidity exists but cycle cannot repay), provider detail in `verdict.json`.

## 5. Minimum capital and loopability

- **Minimum all-in capital:** to execute any swap from an ETH treasury, Across min deposit is
  **0.500378 USDT-BSC** (~$0.50), plus BNB gas conversion dust/buffer (~$0.10) → **≈$0.60**. At that
  size the counterfactual fee saved is ~$0.8% × $0.50 = **$0.004** and venue round-trip loss ~$0.0026;
  no profit. For the dossier's 10 WBNB trade, capital = 10 WBNB + gas = **$4,563.33 + $0.0036**,
  far above the $500 wallet budget. Even the minimum to *save $5* in one swap is **$625 notional**
  (0.8% × $625 = $5), which exceeds the $500 budget; at $500 budget max fee save is **$4.00**.
- **Loopability:** **not loopable profitably.** Each closed loop multiplies value by venue
  `(1 − 25 bps − price impact)` twice (<1); 10 WBNB cycle loses 0.6454% ($29.45), 500 USDT cycle loses
  0.5154% ($2.58). Repeating loops compounds losses; stop condition is immediate (never positive). No
  staking/epoch/weekly distribution/referral/reinvest mechanism; no time-accruing stream. `loopable=false`,
  `loops=0`, `maturity_days=0`.

## 6. Maximum profit and siblings

- **Optimized size / max extractable:** **$0.00**. The only "benefit" is relative fee avoidance on the
  caller's own notional; it does not transfer any protocol/third-party value. Optimizing against live
  pair liquidity (13,556 WBNB / 6.2M USDT) doesn't change the sign: venue fee/impact is positive for any
  size. Router residual custody: WBNB `2,817,674,076,715` wei = **$0.00129**, USDT 0, BNB 0 — nothing
  to sweep. The dossier's $37.08 is counterfactual, not realizable.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity (live) | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| RatsRouter (primary target) | BSC | `0x5aFF6048F8ab4b8418456664d1c89df785C2A247` | Router dust $0.0013; pair $6.18M WBNB + $6.19M USDT backing route | $0 | Live; fee bypass confirmed; own-swap only | `raw_live_pin.json`, `fork_swap_receipt.json` |
| RatsReferral proxy | BSC | `0x625e3a7dAf4A5f6cc63D2b37A603265DBfCB64EC` | 163 B proxy, impl `0xfba4…6795`; treasury `0xed6a…9c68` | $0 | Live; fee settlement only; owner-gated | `raw_live_pin.json`, `source_verification.json` |
| Retired RatsRouter | BSC | `0x7efDEFDBB853cC59D77efa605f7AE004C32718F4` | code 10,021 B; balance 0; status Shutdown per dossier | $0 | Dead (`NotLive`, `swap` reverts) | dossier audit + live code/balance 0 |
| RatsStaking | BSC | `0x3e4245d041751B9bd0367D309D0d181EA7BC034b` | holds ~97,842 RATS per dossier (~$0.00017 at dossier price); code 14,945 B, BNB 0 | $0 (no unprivileged path; admin owner-only) | Live; not re-priced | dossier §Impact; code live in `state_summary.json`; RATS balance/pool **UNVERIFIED** live |
| RatsLiquidity proxy | BSC | `0x10a0Fe4b3802Dc0141C45928ee6b7eA10f23521D` | 163 B proxy, owner-only rescue/pause; holds 0 tokens per dossier | $0 | Live; no public path | dossier + live code |
| Other BSC/EVM deployments | — | — | No other RatsRouter deployment found in dossier/factory search; RATS is BSC-native | $0 | No sibling found | dossier + pocs search |
| Family overlap: EX-215/EX-222/EX-223 etc. | diverse | — | Prior fee-bypass NO-GOs (own-swap discount) | $0 | Same economic class, different protocols | prior reports; no same target |

- **What caps the total:** no third-party funds; own-swap relative fee avoidance; DEX venue fee
  (25 bps) + price impact; bridge fixed minimums; $500 budget limits single-swap fee saving to $4.00.
- **Duplicate/overlap checks:** `pocs/INDEX.csv` has only EX-231 for Rats Finance; searches of
  `execution-campaign/reports/` (EX-01..EX-223) found no Rats/RatsRouter report and no duplicate target
  (only incidental `rainbow` string in an unrelated EX-88 evidence file). No sibling GO needed.

## 7. Timing, locks and maturity

- No lock, epoch, weekly distribution, vesting or maturity; `swap()` is executable in any block while
  `status==Live`, quote deadline not expired, and allowed targets/spenders remain. The only timing
  constraint is the user-supplied quote deadline and OKX swap calldata deadline; a fresh quote can be
  requested permissionlessly (Rats API / OKX route) and executed atomically in one tx.
- Gate: owner can `pause()`/`shutdown()` (`onlyOwner`); currently Live, owner EOA `0x53Fc…7b81`.
  No permissionless trigger needed; no maturity date. Dated calendar: T0 = any time (no gate);
  T+0 = approve tokenIn & call `swap()` in one tx; T+0 = receive tokenOut + feeAmountIn refund; no
  T+lock; T+8s = optional Across USDT→ETH repatriation. Because expected net is negative, no execution
  calendar is recommended.
- **Locks >24h:** none. `maturity_days=0`, `maturity_date=""`. Ways to shorten/bypass not applicable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| **Economic — own-swap fee avoidance is not profit; closed cycle loses venue fee/impact (0.645% on 10 WBNB; −$29.45; −$2.58 on $500)** | H | H | Do not execute; verdict NO-GO; only a third-party payer/rebate or negative-fee route would flip | H — the bug creates no absolute profit |
| **Market — DEX price impact/slippage on exit or round-trip** | H | M | Tight `MIN_AMOUNT_OUT`, split, live quote; but any swap pays 25 bps + impact | M |
| **Smart contract — OKX allowlisted route/calldata expiry, stale quote, revert** | M | M | Fresh quote from Rats/OKX; preflight checks; atomic revert only costs gas | L–M |
| **Smart contract/admin — owner can pause/shutdown or change allowlists; referral proxy upgradeable UUPS** | M | H | Live `status=Live`; monitor owner/allowlist before signing; owner is EOA `0x53Fc…7b81` | M |
| **Execution — wrong gas/nonce/RPC, key handling, deadline expiry** | L | M | Env-only key, dry-run default, simulated on fork; `DEADLINE` 1h; direct RPC | L |
| **MEV/front-running — public BSC mempool sandwich/copycat** | M | M | Use `PRIVATE_RPC_URL=https://bsc.merkle.io` or 48Club, tight minOut, split; copycat cannot steal protocol funds (none) | L–M |
| **Bridge — Across relayer/SpokePool risk, USDT 6↔18 decimal migration, solver liquidity, min deposit $0.50** | L | M | Live quotes verified; use `allowUnmatchedDecimals=true`; fallback CEX/BSC native bridge; small amount | L–M |
| **Token behavior — WBNB/USDT standard; any unexpected pause/blacklist/fee** | L | M | Mainstream WBNB/USDT; test tiny amount; on-chain balances checked | L |
| **Legal/regulatory — ToS/fee avoidance, jurisdiction, KYC for bridge/CEX** | L | L | Own-trade parameter choice only; no victim funds; no sanctions exposure; if using CEX comply KYC | L |
| **Counterparty — referral/treasury wallet can change; no protocol custody anyway** | L | L | No funds left in protocol; no dependency for own swap | L |

- **Worst-case loss (not only upside):** with no broadcast, **$0**. If a user ignored NO-GO and executed a
  10 WBNB cycle, realistic loss = venue/impact **$29.45** + bridge round-trip ≈$0.04 + gas $0.0036 ≈
  **$29.50** (0.65%); at $500 notional ≈$2.58 + bridge ≈$0.04 + gas ≈ **$2.62**. Extreme smart-contract/
  route failure or stuck bridge could expose the full deployed principal (up to 10 WBNB $4,563 or $500
  budget slice) plus gas; this is not upside.

## 9. Execution package

- `broadcast/README.md` — exact addresses, env names, commands, expected output, abort conditions,
  explorer links, private-mempool route, rollback/exit plan.
- `broadcast/script/RatsFeeBypass.s.sol` — Foundry script: preflight reads `status/feeBps/owner/
  isSwapTarget/isSwapSpender/isBlockedToken`; reads `RPC_URL` env; constructs default 10 WBNB quote
  with no-op `feeCall`/`swapCall` (`0x8da5cb5b`); **default dry-run returns before any key read**;
  only if `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX231` reads `PRIVATE_KEY` from env, `vm.startBroadcast(pk)`,
  calls `swap`, `vm.stopBroadcast()`.
- `broadcast/run.sh` — default dry-run `bash run.sh` (requires `RPC_URL`); broadcast branch requires
  `CONFIRM_BROADCAST` + `PRIVATE_KEY` env; optional `PRIVATE_RPC_URL`; never prints keys.
- `broadcast/submit.sh` — guarded wrapper refusing unless exact confirmation token present, then execs
  `run.sh`.
- `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/` (unlisted vendor).
- `broadcast/tx_unsigned.json` — unsigned chain-56 template calldata (sample 10 WBNB quote, no-op calls);
  contains no key/signature.
- Exact dry-run command verified at pin: `RPC_URL=https://bsc.publicnode.com bash ./run.sh` → exit 0,
  logs "EX231 preflight OK… status(Live=0): 0 feeBps: 80 swapCount: 2861 totalFeesBnb:
  5935980305642689017 … EX231 DRY RUN: no transaction built/signed/broadcast." (`evidence/broadcast_dryrun.log`).
- Broadcast command (do NOT run for NO-GO): `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX231 RPC_URL=… PRIVATE_KEY=…
  PRIVATE_RPC_URL=https://bsc.merkle.io bash ./submit.sh`. Abort if RPC missing, status !=0, feeBps !=80,
  target/spender not allowed, token blocked, or confirmation token absent.
- Simulation/fork evidence: `evidence/fork_swap_receipt.json`, `evidence/fork_proof.log`,
  `evidence/dossier_poc_local_fee_bypass.log`, `evidence/broadcast_dryrun.log`. No broadcast/sign/
  transfer performed by this package author.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The code defect is confirmed live (router codehash unchanged; source verified;
fork at 142286200 shows feeCall no-op accepted and full 0.08 WBNB refunded), but it is a **relative
fee waiver on the caller's own swap**, not extraction of third-party/protocol value:
- Absolute closed cycle loses **0.6454% / $29.45 on 10 WBNB** and **$2.58 on 500 USDT**; venue fee/impact
  (25 bps implied + impact) is strictly positive at all sizes. No positive loop.
- At the **$500 budget**, maximum counterfactual fee saving is **$4.00 (<$5)**; $5 needs $625 notional.
- Protocol/router holds only **$0.00129 WBNB dust**, no USDT/BNB; no victim funds.
- Flashloan lenders exist (Aave V3 BSC 124,923 WBNB @5 bps; Pancake pair 13,556 WBNB @~25 bps) but a
  10 WBNB flashloan cannot be repaid: leaves 9.935459 WBNB vs 10.005 owed → **−$31.73**; even zero-fee
  leaves shortfall $29.45. Cross-chain bridge costs make small savings worse.
- **Single blocking fact:** own-swap fee avoidance only; no third-party value and negative absolute
  cycle. **What would change the verdict:** a path where a third party (referrer/treasury/user) pays the
  fee leg into an attacker-controlled address, a protocol rebate/yield exceeding venue cost, or any
  positive-carry loop — none exists in the deployed code. Confidence **HIGH**; residual caveat is the
  live OKX aggregator quote was not fetched (API requires key) but live Pancake V2 quotes and fork/source
  proof are sufficient, and no verdict depends on OKX API.

## 11. Evidence index

- `evidence/raw_live_pin.json` — all raw BSC RPC responses at pinned block **142286200** (block hash/timestamp,
  gasPrice, code/balance/codehash for router, correct + typo referral, impl, OKX, spender, WBNB/USDT,
  Aave/ Balancer/Pancake contracts, router view calls, Pancake quotes).
- `evidence/state_summary.json` — decoded state, codehashes, permissions, referral correction.
- `evidence/live_liquidity.json` — pair reserves, token0/1, exact quotes, implied 25 bps fee.
- `evidence/flashloan_providers.json` — Aave V3 pool/aToken balance & 5 bps premium, Pancake pair
  liquidity, Balancer dust, repayment math for 10 WBNB and 500 USDT, all five hypotheses + final determination.
- `evidence/prices.json` — raw DefiLlama price read (ETH $1537.48, BNB $454.40, TON/GRAM $0.6742, USDT $0.99897 at timestamp 1798599015).
- `evidence/economics.json` — prices (WBNB $456.33, USDT $0.99897, ETH $1537.48, BNB $454.40), live quotes,
  counterfactual fee saved, exact absolute round-trips, gas, bridge costs, min capital $0.60,
  expected $0, max $0.
- `evidence/bridge_quotes.json` — Across live quotes ETH→BSC/BSC→ETH (USDT/USDC/WETH), fees, fill times,
  min deposits, routes, fallbacks, raw API responses.
- `evidence/source_verification.json` — Etherscan V2 verified source metadata for `RatsRouter` and
  `RatsReferral`, compiler/settings, matches local dossier source.
- `evidence/fork_swap_receipt.json`, `evidence/fork_proof.log` — anvil local fork at block 142286200
  (swap success, gasUsed 156,587, full 10 WBNB refund, fees unchanged, swapCount+1); no mainnet broadcast.
- `evidence/dossier_poc_local_fee_bypass.log`, `evidence/dossier_fuzz_referral_local.log` — dossier
  historical fork/fuzz logs read and reconciled.
- `evidence/broadcast_dryrun.log` — verified dry-run of `broadcast/run.sh` at live RPC (no key read).
- **UNVERIFIED blockers/notes:** live OKX aggregator quote API required `OK-ACCESS-KEY` (we used live
  Pancake V2 venue quotes and dossier historical OKX fork log); public archive at dossier block
  141871768 was unavailable on free RPCs (dossier pin header fetched; fresh-pin fork + unchanged codehash
  + dossier PoC log stand); bloXroute BSC endpoint requires account (Merkle/48Club verified instead);
  RatsStaking RATS balance/price not re-priced live (no unprivileged drain path in verified source).
  None changes the NO-GO.
