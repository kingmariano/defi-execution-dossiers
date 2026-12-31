# EX-222 — Calculations (Base pin 74761656, 2026-12-24T20:05:06Z)

Prices (DefiLlama coins API at 1798142909): ETH = $1,530.77, USDC = $0.999779664.

## 1. Fee-bypass arithmetic (real, but a discount on own swap)
- Published API config (`feeTiers.defaultBps=25`, `maxBps=25`) vs v1.6 on-chain
  `minFeeBps()=3`: relative saving = 25 − 3 = **22 bps**.
- For `amountIn = 100,000 USDC` (100,000e6 raw):
  - honest 25 bps fee = 250.00 USDC; bypass 3 bps fee = 30.00 USDC;
  - relative fee saving = **220.00 USDC** (not cash profit: the swap still converts USDC to
    another asset at a loss from venue fee + slippage).
- v1.6 fee is charged on input (`inputFee = amountIn * feeBps / 10000`); `feeFromInput` must be
  true and `inputFee == 0` reverts `FeeRoundsToZero`. Smallest USDC (6 dp) amount with nonzero
  fee = ceil(10000/3) = **3,334 raw = 0.003334 USDC**.

## 2. Fork round-trip at dossier scale (proof absolute net is negative)
Test `test_roundTrip_bypass3bps_vs_honest25bps` on Base fork at block **74761656**
(`evidence/fork_roundtrip_100k.log`):
- Start: 100,000.000000 USDC (100,000,000,000 raw).
- Route both legs through Helm v1.6 + Uniswap V3 USDC/WETH 0.05% pool
  `0x6c561B446416E1A00E8E93E221854d6eA4171372` (recipient router, fee taken from input each leg).
- `feeBps = 3` both legs: end = **99,840.531638 USDC** (99,840,531,638 raw)
  - absolute net = **−159.468362 USDC** = **−$159.4332** at USDC $0.999779664
  - including ~3,624,939 gas at 6,000,000 wei = 0.000021749634 ETH = $0.03329 → **−$159.4665**.
- `feeBps = 25` both legs: end = **99,402.778927 USDC** (99,402,778,927 raw)
  - absolute net = **−597.221073 USDC** = **−$597.0895**.
- Relative saving of bypass vs honest in this cycle = **437.752711 USDC** ($437.6563) —
  positive relative number, but both absolute outcomes are losses.
- Single-leg output with `feeBps=3`: 64.906024796078511594 WETH for 100,000 USDC
  (the input is converted to another asset worth less than start at live market; not USD profit).
- General proof: for any venue fee/impact factor `v < 1` and protocol fee factor `p < 1`,
  one leg gives `V·p·v < V`; a closed cycle gives `V·p²·v₂ < V`. With `p=0.9997` (3 bps) and
  `v=0.9995` (0.05% pool), `p·v = 0.9992 < 1`; with `p=0.9975` (25 bps) still `<1`.
  No positive loop exists; max extractable USD = **$0**.

## 3. All-in minimum capital (fits $500, but trade is loss-making)
- Minimum non-reverting v1.6 swap: 0.003334 USDC = $0.003333.
- Across ETH→Base funding fixed fee (0.01 ETH quote, fee 2.866607466526e-6 ETH): **$0.004388**.
- One-leg L2 gas ~1.8M gas × 6,000,000 wei = 1.08e10 wei = 0.0000000108 ETH ≈ **$0.01653**.
- All-in practical dust minimum ≈ **$0.02425**; round to **$0.03** in verdict. Fits $500 easily.
- Any size remains absolute-negative: at 100k, net −$159.47; at 1k, net ≈ −$1.59
  (0.1595% loss), before funding/bridge.

## 4. Flashloan arithmetic (why it cannot help)
- Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` exists; `FLASHLOAN_PREMIUM_TOTAL()=5`
  (5 bps). aUSDC `0x4e65fE4DbA92790696d040Ac24Aa414708F5c0AB` holds 24,104,012.297633 USDC.
  Flash-borrowing 100,000 USDC costs 50 USDC → net becomes −159.47 − 50 = **−$209.47**.
- Uniswap V3 USDC/WETH 0.05% pool holds 24,079,275.972863 USDC + 31,277.449628 WETH at pin;
  flash fee 5 bps = 50 USDC on 100k → same negative direction.
- Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds 52,161.371297 USDC;
  fee cannot turn a negative venue-fee cycle positive.
- Acquisition-only flashloan, LP/receipt/PT-token flashloan, collateralized loop: none creates
  a positive-carry asset (no yield/reward stream; only fee discount on own notional).
- Conclusion: flashloan unnecessary/impossible to profit; `flashloan_feasible=false`,
  `flashloan_fee_usd=0` (not used). Capital is dust and a lender fee only worsens negative net.

## 5. Residual balance check
- All four Base routers and all four executors: ETH = 0.
- 14 common tokens (USDC, USDbC, WETH, cbBTC, USDT, cbETH, wstETH, EURC, DAI, DEGEN, BRETT,
  TOSHI, HIGHER) + all 14 Base-deployed addresses from live `helmswap.com/api/config`
  `feeTiers.majors`: all `balanceOf` = **0** at pin/live (`evidence/base_token_residual_scan.json`).
- So the `leftoverIn` sweep behavior has no live value to capture on Base.

## 6. Bridge quotes (live, `evidence/bridge_quotes.json`)
- Across Ethereum→Base 0.01 ETH: output 0.009997133392533474 ETH; total fee 2.866607466526e-6 ETH
  (~$0.00439); fill ~2s; `isAmountTooLow=false`.
- Across Base→Ethereum 1,000 USDC: output 999.873251 USDC; fee 0.126749 USDC (0.0127%); fill ~7s.
- At 100k round-trip the realized 99,840.53 USDC bridged back loses ~$12.66 Across fee plus
  mainnet USDC→ETH 0.05% (~$50) and gas; still decisively negative.
