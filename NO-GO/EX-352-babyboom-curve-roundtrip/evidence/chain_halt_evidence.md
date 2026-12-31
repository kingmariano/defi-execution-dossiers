# BounceBit Chain halt / sunset evidence (captured 2026-12-30)

## Live chain reads (`explorer.bouncebit.io/api/eth-rpc`, raw in block_header_raw.json / explorer_stats.json)
- `eth_chainId` = 6001 (`0x1771`).
- `eth_getBlockByNumber("latest")` returns height **20697260**, hash
  `0x7090edc20d9393163919549f1391c792a11eea50a21097db477d2cdbcffe163b`, timestamp
  **1787173355 = 2026-08-19T21:02:35Z**, gasUsed 0, 0 transactions.
- Explorer `/api/v2/stats` `total_blocks` = **20697260**, `average_block_time` = 3576,
  `coin_price` = 0.0032313 (captured 2026-12-30T04:45Z; earlier read 0.00318855).
- Explorer `/api/v2/blocks?limit=5` newest block = 20697260 (same timestamp); no later block exists.
- Third-party endpoint `fullnode-mainnet.bouncebitapi.com` returns rate-limit or does not
  advance; public RPC/explorer state is fixed at the reissuance snapshot block 20697260.

## Public announcements (web search, 2026-12-30)
- BounceBit official update (2026-08-21), https://x.com/bouncebit/article/2090785561800061430:
  "Block production halted at height 20,702,857 at 02:36:37 UTC on 20 August ... The network has
  not produced blocks since ... we have decided to permanently sunset BounceBit Chain. BB will
  be reissued as a BEP-20 token on BNB Chain using a snapshot taken immediately before the first
  unauthorized transfer." Snapshot for staked/unbonding balances cited at block 20,697,260.
- Bybit announcement (2026-09-03): BounceBit network support terminated; deposits/withdrawals
  via native BounceBit network suspended; BB migrated 1:1 to BNB Chain BEP-20
  `0xe0620aBeA429A66Ba69d9a0cdE9aB93dc15bB9c4`.
- Binance announcement (2026-08-31): deposits/withdrawals via BounceBit mainnet suspended
  2026-08-20 02:00 UTC; BNB Smart Chain BEP-20 BB opened 2026-09-02 07:00 UTC; no longer supports
  BounceBit mainnet.
- Crypto Briefing / The Block / BlackHart (2026-08-21 / 2026-11-15): chain retired, never
  restarted; public RPC and explorer now end at snapshot block 20,697,260; permanent sunset.
- Docs: https://docs.bouncebit.io/llms-full.txt labels BounceBit Chain "[Deprecated]".

## Consequence
No sequencer produces blocks; no transaction (including this exploit) can be included. Deposit
and withdrawal bridges are closed. BNB Chain has no BabyBoom deployment (BSC code at factory
`0x0dB9...`, beacon `0x8E46...`, pair `0x0EE6...` = 0 bytes; see extra_checks.json).
