# EX-236 calculations (Base pin 77013600, ETH/USD $1,532.95800914)

- Captured ETHx: `15,387,500,000,000,000` wei = `0.0153875 ETHx` (TOREX held
  `15,387,547,075,034,900`; GDA rounding dust `47,075,034,900` < 1e11 unit remains).
- Gross USD: `0.0153875 × 1532.95800914 = $23.5883913656`.
- Gas: deploy `774,989` + sweep `4,664,211` + 2× intrinsic `42,000` = `5,481,200` gas;
  at `6,000,000` wei/gas = `0.0000328872 ETH` = **$0.0504147**.
- L1 data fee bound (`getL1FeeUpperBound(10000)` = `48,788,784,425` wei) =
  `0.000000048789 ETH` = **$0.0000748**.
- SUP acquisition: `1,000,000,000` wei ETH = `0.000000001 ETH` = **$0.00000153**;
  swapped to `1,154,562,020,418,439` wei SUP (leftover returned; value ignored in net).
- Across inbound 0.00033 ETH fee: `1,899,575,616,503` wei = **$0.002912**.
- Across outbound 0.0156765 ETH fee: `15,650,671,284,901` wei = **$0.024000**.
- Total costs: `$0.0504147 + $0.0000748 + $0.0000015 + $0.002912 + $0.024000 = $0.077403`.
- **Net now:** `$23.5883914 − $0.0773948 = $23.5109966 ≈ $23.51`.
- Minimum capital: Across practical inbound minimum `0.00033 ETH × 1532.958 = $0.5059`
  + L1 deposit gas ~$0.0069 = **$0.5128** (official bridge alternative ~$0.16).
- Loopability: 1 one-shot execution; residue `47,075,034,900` wei < 1e11 minimum GDA unit;
  no repeatable accrual. `loops=0`.
- Max profit: capped by the fixed stranded balance = **$23.51** net.
