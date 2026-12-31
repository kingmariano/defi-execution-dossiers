# EX-30 — UNVERIFIED items and exact blockers

1. **Victim trader order exists (decisive blocker):** at pinned block 73543256 all **60** order books
   have `orderCount()==0` (and were rechecked at latest). No active order exists to expire. Posting
   for another trader requires that trader's ECDSA signature (or the trader themself posting with
   a whitelisted broker's broker signature); an attacker cannot manufacture a victim signature.
   This is the reason for NO-GO.
2. **Oracle freshness / market closed (second decisive blocker):** every one of the 60 perps has
   `isPerpMarketClosed()==true` at pin. Perp 100000 `getOracleUpdateTime()==1797272364` vs block
   timestamp `1797899026` (age **626,662 s**, > `MAX_ORACLE_AGE_SEC=3`). Across all 60 perps oracle
   ages range 6,572–1,588,414 s, all > 3 s. Live fork call to
   `PerpetualLimitTradeManager.tradeViaOrderBook` from the order book reverts with `"market is closed"`
   before the expiry-rebate branch. Whether/when an authorised oracle updater will refresh feeds
   and reopen markets is off-chain (Pyth/oracle publisher).
3. **Identity of the single whitelisted broker:** `LimitOrderBookFactory.brokerCount()==1` at pin and
   latest, and `isBrokerAllowed(address(0))==false`. The sole approved broker address was not
   enumerated because the free Etherscan V2 logs/account endpoints reject Base (`"Free API access
   is not supported for this chain"`), Blockscout API is Cloudflare-gated, and scanning 28.5M
   blocks at the RPC 10k-block `eth_getLogs` limit would require ~2,853 calls. This does not affect
   the NO-GO: zero orders exist and any order needs either the trader's own tx or a whitelisted
   broker's broker signature.
4. **Exact L1 data fee per executeOrders tx:** L2 execution gas (`375,216`) was measured exactly on
   the historical fork at block 70410122; L1 data fee was estimated from Base GasPriceOracle sample
   (`600,339,811 wei`). Exact signed payload L1 fee not measured; impact < $0.005 and cannot flip
   the verdict.
5. **Off-chain orderflow / future trader activity:** PredictEX frontend/broker may route future
   orders; not observable from chain state. If a real trader posts an order and lets it expire
   while markets are open, the 0.1 USDC rebate path is fork-proven, but off-chain intent/orderflow
   is unknowable.
6. **Pyth/oracle update permissioning:** whether a public caller can refresh the oracle with a
   valid Pyth VAA/update data, and whether doing so reopens closed markets, was not proven; the
   source `OracleConstants.MAX_ORACLE_AGE_SEC=3` and the live stale/closed state were verified.
   Even if permissionlessly refreshable, a victim order still does not exist.
