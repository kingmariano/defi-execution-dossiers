# EX-61 cross-chain funding / repatriation routes (ETH treasury)

State timestamp: 2026-12-22T01:35Z. Base pin 73,555,784; ETH/USD $1,478.93;
Base gas price 6,000,000 wei (baseFee 5,000,000 wei). Profit asset = Base ETH.
Relay public API quotes saved raw in `bridge_quotes.json`.

## ETH -> Base

| Route | Asset | Amount | Fee / impact | Output | Time | Min amount | Risk / fallback |
|---|---|---:|---|---|---|---|---|
| Relay (live quote) | native ETH | 0.001 ETH ($1.479) | 0.0000144100 ETH relayer + 0.0000037122 ETH L1 gas = $0.0213 (1.44%) | 0.0009855900 ETH | ~1 s | input 0.001 ETH; minOut 0.0009489261 ETH | Relayer contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`; fallback canonical Base bridge / CEX |
| Relay (live quote) | native ETH | 0.01 ETH ($14.79) | 0.0000207100 ETH relayer + 0.0000037122 ETH L1 gas = $0.0306 (0.21%) | 0.0099792900 ETH | ~1 s | minOut 0.0097797042 ETH | same |
| Canonical Base L1StandardBridge (fallback) | native ETH | any > L1 gas | L1 gas only; ~100k L1 gas at 0.061 gwei ≈ 0.0000061 ETH (~$0.009) + L2 gas | 1:1 on Base | minutes (L1→L2) | bridge dust | Centralized sequencer; withdrawal fallback is 7-day challenge. Contracts: L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` -> Base L2StandardBridge `0x4200000000000000000000000000000000000010`; OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`. |
| CEX fallback | ETH | any | withdrawal fee / KYC | ETH on Base | minutes-hours | exchange min | Custody/regulatory/counterparty risk. |

Gas token acquisition: Base native gas token is **ETH** (same asset as treasury and profit);
no swap is needed. Bridge ETH via Relay (~1 s, ~$0.021 fee at 0.001 ETH) or canonical bridge.

## Base -> ETH

| Route | Asset | Amount | Fee / impact | Output | Time | Min amount | Risk / fallback |
|---|---|---:|---|---|---|---|---|
| Relay (live quote) | native ETH | 0.001 ETH ($1.479) | 0.0000170648 ETH relayer + 0.0000002113 ETH Base gas = $0.0252 (1.71%) | 0.0009829352 ETH | ~5 s | minOut 0.0009463700 ETH | Relayer; fallback canonical withdrawal / CEX |
| Relay (live quote) | native ETH | 0.00003 ETH ($0.0444) | 0.0000168708 ETH relayer + 0.0000002113 ETH Base gas = $0.0250 (56.24%) | 0.0000131292 ETH | ~5 s | minOut 0.00001247799 ETH | **fixed fee ~$0.025 makes tiny-profit repatriation value-destroying** |
| Canonical L2→L1 withdrawal | ETH | any | L2 gas + L1 finalization gas; **7-day challenge period** via OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` | ETH on Ethereum | ~7 days | dust | Delay/censorship risk; capital locked >24 h |
| CEX fallback | ETH | any | withdrawal fee/KYC | ETH on Ethereum | minutes-hours | exchange min | KYC/custody |

## Net repatriated value

- Fresh attacker theoretical max gross on Base ≈ $0.0323 (clean formula at pin) and gas alone
  ≈ $0.1775 → net ≈ **-$0.145** before bridging. Bridging a ~$0.03 profit Base→ETH via
  Relay costs ~$0.025 fixed (giving ~$0.005 out), so even ignoring gas the round-trip is
  negative; canonical withdrawal locks the dust for 7 days.
- If the attacker already holds ETH on Base (no bridge), the fresh path is still negative
  on Base; on Ethereum/Arbitrum forks gross is $0.038/$0.0096 against gas $1.175/$0.415.
- Top-ranked-holder path (requires third-party key) yields ~$0.0317 net on Base; bridging
  to Ethereum would leave ~$0.007 before paying gas.

## Conclusion

Bridge/repatriation costs dominate every possible profit. Even with zero gas, total ETH
behind all three WEDT treasuries is 0.0000893549 ETH ≈ **$0.132** (<$5). No economical
ETH->chain->ETH round trip exists.
