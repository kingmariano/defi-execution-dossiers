# EX-323 — all arithmetic (fresh pin Base 77023950, ts 2026-12-30T01:46:05Z)

Inputs (from `rpc_state.json`, `bridge_quotes_base.json`, `gas_estimate.json`):
- ETH/USD Chainlink (Base `0x71041d…Bb70`, block 77023950, round answer `154368000000` / 1e8) = **$1,543.68**
- Gross WETH in legacy treasury `0x3432…B13C` = `5,056,722,283,131,410 wei` = **0.0050567228313141 ETH**
  → gross USD = 0.0050567228313141 × 1543.68 = **$7.805961**
- `eth_estimateGas` for compiled `PizzaDrainer` creation tx at block 77023950 = **296,501 gas**
  (script/forge gasLimit 380,135; measured fork test gas 334,858 including test overhead)
- Base baseFee at pin = 5,000,000 wei; priority = 1,000,000 wei → effective gas price 6,000,000 wei
- L1 data fee `GasPriceOracle.getL1Fee(creation bytecode 1,129 B)` at pin = `3,633,824,819 wei`
- Across V4 quote timestamp 1798599179 (`bridge_quotes_base.json` collected 2026-12-30T02:55:57Z):
  - ETH→Base 0.006 ETH: relay fee `2,468,347,752,447 wei`, output `5,997,531,652,247,553 wei`, fill 2 s, minDeposit `325,095,415,504,450 wei`
  - Base→ETH 0.0050567228313141 ETH: relay fee `14,848,034,289,513 wei`, output `5,041,874,248,841,897 wei`, fill 6 s
- Ethereum L1 funding-tx gas estimate (conservative) = 150,000 gas × 83,697,424 wei = `12,554,613,600,000 wei`

Cost build-up:
| Item | wei | ETH | USD @ $1,543.68 |
|---|---:|---:|---:|
| L2 execution gas (296,501 × 6e6) | 1,779,006,000,000 | 0.000001779006 | $0.002746 |
| L1 data fee | 3,633,824,819 | 0.0000000036338 | $0.0000056 |
| Bridge ETH→Base fee | 2,468,347,752,447 | 0.000002468348 | $0.003811 |
| Bridge Base→ETH fee | 14,848,034,289,513 | 0.000014848034 | $0.022922 |
| L1 funding-tx gas (estimate) | 12,554,613,600,000 | 0.000012554614 | $0.019383 |
| **Total costs** | **31,654,123,966,779** | **0.000031654124** | **$0.048863** |

Net:
- Net now = 5,056,722,283,131,410 − 31,654,123,966,779 = **5,025,068,159,164,631 wei = 0.005025068159 ETH = $7.757098**
- Net if Base gas is already funded (no L1 funding tx) = 0.00503883 ETH × 1543.68 = **$7.780289**
- Max extractable = fixed pot; no size optimization other than whole balance. **$7.757** net now.
- Min capital consumed = gas + L1 data + bridge fees = **$0.04886**; temporary bridge principal 0.006 ETH = **$9.262** (recoverable) if funding from an empty Base wallet.
- Worst-case loss if tx reverts: gas consumed (~$0.0028 L2 + L1 fee negligible) + bridge round trip if abandoned (~$0.0267) ≈ **$0.03**; principal not at risk except bridge counterparty risk (~$9.26 temporary).

Sibling arithmetic:
- Current treasury `0xc6b4…84ec`: WETH `706,977,053,102,182 wei` (0.000706977 ETH) < min `1,000,000,000,000,000`. Era2With0x reverts `WrongMode` because `isEraOne()==true` (buybackEnabled=false). Top-up shortfall `293,022,946,897,818 wei`; hypothetical 50% drain 0.0005 ETH − top-up 0.000293023 ETH = +0.000206977 ETH ($0.3195) before gas, and in fork the Era1 path reverts in polManager `addLiquidityFullRange(0, 5e14, 0)` (`test_siblings_below_threshold_revert` / top-up test), so $0.
- Legacy `0x1b3A…00eE7`: WETH `150,820,572,885,816 wei` (0.000150821 ETH); shortfall to min `849,179,427,114,184 wei`; Era2With0x reverts `WrongMode` (isEraOne true); top-up would lose money (`0.0005 − 0.00084918 < 0`); $0.
- Legacy `0x69F8…764F`: WETH 0; $0.
- Legacy treasury uuu balance `1,543,740 wei` (1.54e-12 uuu) is dust; all allowances to AllowanceHolder and polManager are 0; not movable.
