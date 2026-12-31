# EX-377 — cross-chain funding/repatriation

Live Relay quotes saved in `bridge_quotes.json` (fetched 2026-12-30):
- ETH->Robinhood 4663 (1->4663), 0.01 ETH: output 0.009980418768097383 ETH, relayer fee
  0.000019581231902617 ETH (~$0.030), timeEstimate ~1.
- Robinhood 4663->ETH (4663->1), 0.0001 ETH: output 0.000080914141885764 ETH, relayer fee
  0.000019085858114236 ETH (~$0.030), timeEstimate ~4 (~19% fixed-fee impact at dust size).
Relay deposit contract on origin: 0x4cd00e387622C35bdDB9B4c962c136462338BC31.
Fallbacks (`bridge_code.json`): Across V4 L1 SpokePool 0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5
(680 B) -> Robinhood SpokePool 0xD29C85F15DF544bA632C9E25829fd29d767d7978 (225 B); canonical
Arbitrum Nitro Robinhood bridge 0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3 / Delayed Inbox
0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D on Ethereum (code 2,201 B), deposit ~10 min,
withdrawal ~7-day challenge via Outbox 0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9.
Gas token is native ETH on 4663. No live victim payment exists now, so net repatriated value is
$0. If a victim ever armed a valuable token, swap/bridge costs would depend on the token; ETH
proceeds could be repatriated via Relay/Across (~$0.03 fixed + slippage).
