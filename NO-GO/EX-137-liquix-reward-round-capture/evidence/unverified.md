{
  "unverified": [
    "L1 data fee exact component for the Arbitrum exploit tx was not isolated; conservative $0.01 buffer is included and cannot change the verdict (net is ~$1.90 vs $5 floor).",
    "Live third-party bridge quotes (Relay/Across) were unavailable: Relay /quote returned HTTP 429 without API key, Across /api/suggested-fees returned HTTP 404. Canonical Arbitrum Delayed Inbox / Outbox route addresses and gas estimates were verified on-chain; fast-bridge fallback fee is UNVERIFIED.",
    "LINK/USD and OP/USD values for sibling comparison were not fetched; even an optimistic OP price cannot make the Optimism sibling exceed $5 because max next-round payout is 0.000617 WETH + 0.918 OP.",
    "Additional Arbitrum RewardProxyContract instances (0x9f1d..., 0x5c9b..., 0xe695...) were only partially queried due RPC rate limiting; they are legacy/uninitialized and not required for exact target verdict.",
    "Claim of exact finalized 7-day/6.4-day challenge period duration is protocol-doc based; exact live challenge period was not read from Rollup config.",
    "Flashloan via Balancer V2 was verified by fee=0 and WETH balance=107.36 WETH at pin, but only Aave V3 path was fork-executed; Balancer interface path is standard ERC3156-style and not separately fork-proven."
  ]
}
