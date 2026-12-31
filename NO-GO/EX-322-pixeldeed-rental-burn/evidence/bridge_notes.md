# EX-322 cross-chain funding / repatriation (ETH treasury)

Live Across V4 quotes in `bridge_quotes.json` (collected 2026-12-30T02:55:57Z, quoteTimestamp 1798599179).

- **ETH (Ethereum) → Robinhood Chain (4663):**
  - Across V4: L1 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood SpokePool
    `0xD29C85F15DF544bA632C9E25829fd29d767d7978`; native ETH; 0.01 ETH quote fee
    `5,294,872,664,491 wei` (≈$0.00817); output `9,994,705,127,335,509 wei`; fill ~2 s;
    minDeposit `325,095,415,504,450 wei`. Destination spoke pool code exists on 4663 (225 B proxy).
  - L1 deposit tx gas at observed 83,697,424 wei (~$0.02 conservative 150k gas).
  - Fallback: Arbitrum canonical bridge (Robinhood Chain docs): Ethereum Delayed Inbox
    `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`
    (code verified on Ethereum, 2202 B each); deposit ~10 min. Withdraw L2→L1 ~7-day challenge via
    Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, Rollup `0x23A19d23e89166adedbDcB432518AB01e4272D94`
    (code verified). Also Relay, LiFi, 0x, CEX. Gas token is native ETH.
- **Robinhood Chain → Ethereum:**
  - Across V4 4663→1: native ETH; 0.01 ETH quote fee `21,570,147,742,325 wei` (≈$0.0333);
    output `9,978,429,852,257,675 wei`; fill ~6 s; minDeposit `325,095,415,504,450 wei`.
  - Fallback: ArbSys precompile `0x0000000000000000000000000000000000000064` `sendTxToL1` + wait 7 days
    + Outbox claim on Ethereum (L1 gas); or CEX if supported.
- Economic impact: if a victim ever paid 0.01 ETH, bridge round trip ≈ $0.041 + $0.02 L1 gas; nominal
  $15.04 net would survive, but **no victim exists**, so realized profit is $0.
