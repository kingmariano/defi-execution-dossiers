# EX-376 — cross-chain funding/repatriation

Live Relay quotes saved in `bridge_quotes.json` (fetched 2026-12-30):
- ETH->Base (1->8453), 0.01 ETH: output 0.009979961338559926 ETH, relayer fee
  0.000020038661440074 ETH (~$0.031), timeEstimate ~1.
- Base->ETH (8453->1), 0.0001 ETH: output 0.00008098471324591 ETH, relayer fee
  0.00001901528675409 ETH (~$0.030), timeEstimate ~4 (~19% fixed-fee impact at this dust size).
Deposit contract on Ethereum for Relay: 0x4cd00e387622C35bdDB9B4c962c136462338BC31.
Code-verified fallback addresses (`bridge_code.json`):
- Ethereum L1 Base StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35 (2,513 B)
- Ethereum OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e (2,096 B)
- Base L2 StandardBridge 0x4200000000000000000000000000000000000010 (2,055 B)
- Across L1 SpokePool 0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5 (680 B) (Base 0x09aea4b2242abC8bb4BB78D537A67a245A7bC64C had 0 code on Base RPC, so not used)
Fallback canonical bridge: ~10 min deposit, 7-day challenge withdrawal via OptimismPortal.
Gas token is native ETH on Base. No separate gas-token swap needed. Net repatriated profit
$0.0705 all-in after gas/L1/bridge fixed fees and <$5 by a wide margin.
