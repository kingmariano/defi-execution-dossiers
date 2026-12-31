# UNVERIFIED items — EX-133 Doppi Finance

1. **Exact live bridge quote via aggregator (LiFi)**: `https://li.quest/v1/quote` returned
   `{"message":"Rate limit exceeded","code":1005}` on 2026-12-24. On-chain deBridge
   `globalFixedNativeFee()` (0.001 ETH on Ethereum, 0.005 BNB on BSC) and
   `globalTransferFeeBps()` (4 bps) were read live and verified; solver margin (~4 bps per
   deBridge docs) and exact Stargate V2/LayerZero fee quote for BSC USDT pool
   `0x138EB30f...` are NOT live-quoted. Blocker: no live quote API access; fall back to
   on-chain deBridge flat fees which already exceed the $0.0814 gross ceiling, so the
   NO-GO conclusion does not depend on the unverified component.
2. **Other BSC flashloan venues (DODO, Venus, other DEX flash swaps)**: not individually
   liquidity-scanned. Aave V3 (26.44M USDT, 5 bps, fork-tested loss −$0.46123 on 1,000
   USDT), Balancer V2 (0% fee, 500,461 wei ~5e-13 USDT liquidity), and Pancake V3 pool
   (2.268M USDT, 5 bps) were verified. Any hypothetical zero-fee unlimited lender still
   cannot exceed the LP's total BTCB basis ceiling $0.0814 gross / $0.0621 fork-observed
   gross, below $5 and below bridge fixed costs. UNVERIFIED exact DODO/Venus liquidity; it
   cannot flip the verdict.
3. **Older Doppi LP generation `0x2Deb22F6fCfE371c5024b52045850d9B32d33Bcd` full source/routers**:
   live calls confirm code size 16,022, `getPrice()` same feed, `totalSupply` 0.037974594815886767,
   `totalAssetsInAssetA` 0.031783751706168767 USDT, USDT 0.027191190323574720 and BTCB
   0.000000095022843095 (~$0.0046), no meaningful value; its router/entrypoints were not
   fully enumerated. UNVERIFIED exact redemption path; ceiling value <$0.04 total, cannot
   affect NO-GO.
4. **Historical Doppi core initializer takeover**: dossier claims old core `0x13073F...`
   initialized by `0xc484...`; not re-derived in this wave (only current-generation LP/router
   re-derived). No value remains in old core (0 USDT/0 BNB per dossier/recon). UNVERIFIED
   historical tx, not part of live extraction path.
