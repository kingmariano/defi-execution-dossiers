# EX-223 — Calculations (World Chain pin 39404207, 2026-12-24T20:27:33Z)

Prices (DefiLlama coins API at 1798144045): ETH = $1,536.68, USDC = $0.999789645, WLD = $0.259.

## 1. Live fee-bypass arithmetic (real, but discount on own swap)
- Published fee: 0.6% (`6/1000`), SDK `defaultFee=0.6`; on-chain implementation enforces no minimum.
- 1,000 USDC.e swap: honest fee = 6.00 USDC.e; zero-fee call pays 0; relative saving = 6.00 USDC.e.
- 100 USDC.e swap: relative saving = 0.60 USDC.e.
- Real txs in raw receipts (`evidence/raw_rpc_world.json`):
  - `0xa30e...bc5` block 39223827: `fillQuoteTokenToEth`, sellAmount 1,500,000 raw (1.5 USDC),
    feePercentage = 0; success; no feeReceiver transfer / no `FeeDistributed`; expected 0.6% = 9,000 raw.
  - `0x8550...46a` block 39223953: `fillQuoteTokenToToken`, sellAmount 3,000,000 raw (3 USDC),
    feeToken 0, partnerData low bits = 180 raw; success; USDC Transfer log to feeReceiver = 180 raw
    (0.00018 USDC) vs expected 18,000 raw (0.018 USDC): **99% under-collected** (100× below schedule).
  - `0x4b25...e99` block 37191483: `fillQuoteTokenToEth`, feePercentage 0; success; no FeeDistributed.

## 2. Fork round-trip on deep venue (proof absolute net negative)
Test `test_roundTrip_zeroFee_bothLegs_negativeAbsolute` at block **39404207**
(`evidence/fork_roundtrip.log`), real deployed proxy/impl + Permit2 + real Uniswap V2 router,
mock 18-dp pair seeded 100,000,000:100,000,000 to emulate a deep venue:
- Start 1,000.000000000000000000 token A.
- Zero Holdstation fee on both legs: end = **994.009059550487252796 A**
  - absolute PnL = **−5.990940449512747204 A** = **−0.599094%** (exactly ≈ 2 × 0.3% Uniswap V2 LP fee).
- Honest 0.6% fee each leg (6e18 each): end = **982.063003946111274150 A**
  - absolute PnL = **−17.936996053888725850 A** = **−1.7937%**.
- Relative saving from bypass vs honest = **11.946055604375978646 A** (+1.1946% of start) — but
  absolute outcome is still a loss on both.
- On $1,000 notional analog: bypass roundtrip ≈ **−$5.99**; honest ≈ **−$17.94**.
- Math: any venue swap loses `f_venue + impact > 0`; protocol fee `0 ≤ f ≤ 0.6%`. One leg value
  `V·(1−f)·(1−f_venue−impact) < V`; a closed cycle multiplies by <1 factors again → `< V`.
  Zero fee cannot create cash profit; max extractable USD = **$0**.

## 3. All-in minimum capital (dust vs $500 budget)
- No minimum fee; any non-zero ETH/token amount works. `fillQuoteEthToToken` wrap path needs only
  msg.value > 0 + gas.
- World Chain gas observed ~1,500,000 wei (0.0015 gwei); ~400k gas = 6e11 wei = 0.0000006 ETH
  = **$0.000922**.
- Across ETH→World 0.01 ETH fixed fee = 1.280142522066e-6 ETH ≈ **$0.001967**.
- All-in dust minimum ≈ **$0.01**; fits $500 trivially.
- Dossier's "break-even ≈ $1.67 at conservative $0.01 gas" for avoided fee > gas: at actual
  measured $0.001 gas, break-even avoided-fee size is ≈0.19 USDC.e, still absolute-negative.
- Even if bridge/mainnet swap costs (~$0.03) are added, minimum << $500; capital gate irrelevant.

## 4. Residual balances and live exit liquidity (not extractable but valuable if sweep existed)
- Router holds:
  - WLD 77,871,075,336,120,266,330 raw = **77.871075336120266330 WLD × $0.259 = $20.168609**
  - USDC.e 24,368,866 raw = **24.368866 USDC.e × $0.999789645 = $24.363740**
  - total router residual value = **$44.532348**
- Legacy router `0x297e...a8e9C` holds 739 raw USDC.e ($0.000739) + 162,017,002,035 wei ETH
  (0.000000162017 ETH = $0.000249); total dust ≈ $0.000988.
- WLD exit liquidity at pin (live_liquidity.json + earlier pin queries):
  - V3 WLD/USDC.e 0.3% pool `0xC19BC89ac024426F5A23c5bb8bc91D8017c90684`: 388,213.708 WLD +
    47,677.732 USDC.e; V3 1% `0x610E319b...`: 397,874.293 WLD + 82,755.592 USDC.e; V3 0.05%
    `0x02371d...`: 12,514.918 WLD + 403.552 USDC.e; WLD/WETH V3 0.3% pool
    `0x494D68...`: 363,686.072 WLD + 18.714 WETH. 77.87 WLD is <0.03% of deep WLD reserves,
    so IF sweepable it would realize ≈$20.17 minus ~0.3% pool fee (~$20.11).
  - V2 WLD/USDC.e pair `0xbD4Fa...` only 13.20 WLD + 3.43 USDC.e; V2 WLD/WETH only 11.83 WLD
    + 0.001997 WETH — tiny.
- **No unprivileged sweep path**: 6/6 fork tests at both block 39404207 and pin 39380847 PASS:
  - `fillQuoteEthToToken` buyToken=WLD sends only balance delta (`router WLD before/after =
    77,871,075,336,120,266,330`), no sweep.
  - `fillQuoteTokenToToken` buyToken=USDC.e sends exact delta 1,463,840 raw, router USDC.e
    unchanged at 24,368,866.
  - Overpull attempts (sellToken=WLD or USDC.e with calldata amountIn = routerBalance+sellAmount)
    revert (`call ok: no`), owner-only `withdrawToken` reverts for non-owner. Held balances unchanged.
  - `fillQuoteEthToToken` with buyToken WLD etc. held WLD unchanged.
- Conclusion: $44.53 residual is owner-only; unprivileged extractable = **$0**.

## 5. Flashloan arithmetic
- World Chain Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` has **no code** (`0x`).
- Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` exists but holds **0 USDC.e and
  0 WLD**.
- Uniswap V3 WLD/USDC.e 0.3% pool holds 47,677.73 USDC.e + 388,213.71 WLD (flash fee 0.3%);
  1% pool holds 82,755.59 USDC.e + 397,874.29 WLD (flash fee 1%); 0.05% pool has 403.55 USDC.e.
- Required capital is dust (~$0.01–$1.67), so flashloan is **unnecessary**. If used, a 0.3%–1%
  flash fee on 1,000 USDC.e = $3–$10 worsens the already-negative absolute round-trip (−$5.99).
- Acquisition-only, LP/receipt/PT token, collateralized loop: no receipt/LP token is required or
  minted by the router and no positive-carry stream exists; all loops add venue+fee cost <1 factor.
- Conclusion: flashloan unnecessary/impossible to turn positive; `flashloan_feasible=false`,
  `flashloan_fee_usd=0`.

## 6. Bridge quotes (live, `evidence/bridge_quotes.json`)
- Across Ethereum→World 0.01 ETH: output 0.009998719857477934 ETH; fee 1.280142522066e-6 ETH
  (~$0.001967); fill ~2s.
- Across World→Ethereum 10 USDC.e: output 9.972251 USDC; fee 0.027749 USDC (0.2775% at $10 due
  fixed gas component 26,749 raw = $0.0267 + capital fee 1,000 raw = $0.001); fill ~7s.
  For 24.37 USDC.e residual (not extractable), fee ≈ $0.027 → ~$24.34 output.
