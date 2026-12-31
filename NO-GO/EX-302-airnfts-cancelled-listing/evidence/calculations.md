# EX-302 calculations (BSC block 142284175, 2026-12-30T02:01:16Z)

- BNB price: $456.2232 (PancakeSwap WBNB/USDT pair `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE`).
- Fresh listing state: invCount=2529; status 1/2/3 = 2072/279/178; fillable cancelled=81; stale same-token pairs=47 (13 positive spread).
- Legacy NFT `0xF5db...` active asks: 1704, min ask 0.0001 BNB ($0.0456), median ask 0.2 BNB.
- Fork gas for buy path: 338,907 gas; at 0.1 gwei = 0.0000339 BNB = $0.01546.
- id 816: stale price 0.031 BNB = $14.1429; seller active ask 11.3 BNB (paper only, not a bid); on-chain floor ask 0.0001 BNB = $0.0456; realizable bid = 0.
- id 63: stale price 0.001 BNB = $0.4562; active ask 0.1 BNB; realizable bid = 0.
- Cheapest fillable cancellation id 2264: 0.0001 BNB = $0.0456, already equal to min ask; even optimistic 0.001 BNB NFTScan floor sale after 2.5% fee = $0.3837 < $5; no buyer exists.
- External NFTScan page: floor 0.001 BNB, 24h sales 0, 24h volume $0. Recent 5000-block logs on legacy NFT and market: 0 events.
- Bridge (Relay live quote 2026-12-30): 0.001 ETH -> 0.00331749 BNB, fee 0.00002090 ETH = $0.0323, ~1s; reverse 0.1 BNB -> 0.02939514 ETH, fee ~$0.1202, ~4.5s.
- Aave V3 BSC Pool `0x6807dc...e0cB`, premium 5 bps, 124,925.96 WBNB liquidity; Balancer V2 Vault `0xBA1222...F2C8`, 0% fee, 0.000435 WBNB. No atomic NFT resale/repayment path; capital is dust so flashloan unnecessary.
- Minimum capital (cheapest id2264): buy $0.0456 + gas $0.0155 + bridge fee $0.0323 = $0.0934. Headline id816 capital ~$14.19.
- Expected net now = $0; max realizable = $0. Verdict NO-GO.
