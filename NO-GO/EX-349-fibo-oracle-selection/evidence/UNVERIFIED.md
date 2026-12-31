# EX-349 UNVERIFIED items

- **External sibling proxies using implementation `0xaa00...`**: no chain-wide proxy indexer was queried; the
  dossier's factory `0xD6c2...` reports `marketCount()=1` and `getMarkets()` returns only `0x2ddF...`.
  Marked UNVERIFIED whether an unrelated factory deployed the same implementation elsewhere; not needed
  for the NO-GO on the target market.
- **Exact composition of 9.409344 USDC non-treasury market balance**: all historical claims/refunds are
  keyed to original `msg.sender`; `claimable(attacker,1)=0` and `withdrawTreasury` is `onlyOwner` (revert
  reproduced). Breakdown by individual historical bettor was not enumerated across all 6,145 rounds.
- **Pyth implementation source**: BaseScan has no verified source for implementation `0x30dc...`; live
  bytecode version `1.4.6` contains both `parsePriceFeedUpdates` (0x4716e9c5) and
  `parsePriceFeedUpdatesUnique` (0xaccca7f9) selectors, and the historical fork test against the deployed
  Pyth proxy passed with real signed blobs. Non-unique first-match semantics are additionally proven by the
  real same-second consecutive Pyth update decoded from Base tx `0x0da8c53c...`.
- **Live bridge quote**: Across quotes for ETH->Base and USDC Base->ETH are saved; exact venue execution
  may vary slightly at broadcast time.
- **Gas/L1 data fee**: varies with Pyth blob size, Base L1 base fee and L2 gas price; report uses measured
  GasPriceOracle and base fee at pin (approx $0.03 total).
