# EX-375 RobinFlow / FlowPad `sellFor` — live calculations (Robinhood Chain block 149,575,963, 2026-12-30T05:25:02Z)

ETH/USD = **$1,573.65527278** (Chainlink ETH/USD Base `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70`, answer `0x24a3b762ee`, updatedAt 1798608158).
Gas/fees on Robinhood Chain: base fee 20,000,000 wei = **0.020 gwei**; effective gas price ~20,090,000 wei = **0.02009 gwei**; L1 data fee is bundled per docs (observed live receipts effectiveGasPrice ~20,052,000 wei).

## 1. Exploit gain — exact fork at block 149,575,963
Fork `evidence/fork_SellForFresh.t.sol` (`evidence/fork_fresh.log`):
| Token | Holder | Sold amount | ETH gain (wei) |
|---|---|---:|---:|
| FLOWKY `0x22D2...e7e7` | `0x1F380E...8a55` | 145,056,117,751,061,116,870,414 | 215,622,000,000,000 |
| CHIMPOW `0x2449...9B65` | `0xB2C523...3fA1` | 4,817,184,276,454,186,448,639,629 | 6,858,393,388,960,207 |
| FLOW `0x9335...f643` | `0x583eF0...8B70` | 82,297,455,126,173,399,222,972 | 116,665,371,062,388 |
| **Total** | | | **7,190,680,760,022,595 wei** |
- Factory ETH: 135,900,328,829,281,181 -> 128,709,648,069,258,586 wei.
- Gross USD = 0.007190680760022595 * 1573.65527278 = **$11.31565**.
- Negative control: sellFor with an unapproved holder (WETH balance, zero allowance to factory) reverts at transferFrom (test `test_negative_unapprovedHolderReverts` PASS).
- Full holder/allowance scan at block 149,575,963 (`holder_allowance_scan_149575963.json`): 20/20 launch tokens, 137 candidate addresses; every token's holder sum equals totalSupply 1,000,000,000e18 (10^27), proving full holder coverage; exactly 3 holders have non-zero allowance to factory (all max uint256), same 3 above. Max extractable = 7,190,680,760,022,595 wei, no more.

## 2. All-in costs and net now
- Exploit gas (3 sequential sellFor txs from EOA; per-call gas 81,925/81,883/81,871 + 3*21,000 intrinsic + calldata ~330,000 gas):
  330,000 * 20,090,000 wei = 6.6297e12 wei = 0.0000066297 ETH = **$0.01043**.
- Funding Ethereum -> Robinhood Chain via Relay:
  - input 0.0002 ETH ($0.314731);
  - source Ethereum gas quote `fees.gas` = 0.000055774880259540 ETH = **$0.087770** (quote maxFee 1.755 gwei, 32,433 gas; live Ethereum base fee 0.7945 gwei, so conservative);
  - relayer deposit fee = 0.0002 - 0.000186308368637985 = 0.000013691631362015 ETH = **$0.021546**;
  - output on RH = 0.000186308368637985 ETH ($0.293186).
  - Minimum capital outlay = 0.0002 + 0.0000557749 = 0.0002557749 ETH = **$0.40250**.
- Repatriation Robinhood Chain -> Ethereum via Relay:
  - quote 0.0072 ETH -> 0.007136718773670432 ETH; fee 0.000063281226329568 ETH = **$0.099583** (4-6 s; source RH gas included in quote spread).
- RH ETH after exploit = 0.000186308368637985 - 0.0000066297 + 0.007190680760022595 = **0.00737035942866058 ETH**.
- Final Ethereum ETH = 0.00737035942866058 - 0.000063281226329568 = **0.007307078202331012 ETH** ($11.49948).
- **Net profit = final ETH - initial outlay 0.000255774880259540 ETH = 0.007051303322071472 ETH = $11.09632.**
- Total costs = $0.087770 + $0.021546 + $0.010433 + $0.099583 = **$0.219332**; gross $11.315653 - costs = **$11.09632**.
- Min capital = **$0.40** (0.0002558 ETH), far below $500. Leftover gain is fully repatriated to Ethereum native ETH; no DEX exit slippage required.

## 3. Sizing / max
Fixed by live allowances/balances: no other approved holder; selling more impossible. Factory remaining ETH 128,709,648,069,258,586 wei belongs to curve reserves and cannot be pulled without an approved holder. Max = expected net = **$11.10**.

## 4. Worst case
- Front-run/copycat takes the three balances first: lose exploit gas $0.0104 + funding fee/source gas $0.1093 (deposit output 0.000186 ETH still recoverable minus cheap RH tx to send back; could bridge back ~$0.18 after ~$0.02 fee => loss ~$0.02-0.11) -> worst-case loss <$0.20, bounded by initial outlay $0.40 (all of which is recoverable as ETH minus fees).
- No position/holding risk; exploit does not require token acquisition or holding.
