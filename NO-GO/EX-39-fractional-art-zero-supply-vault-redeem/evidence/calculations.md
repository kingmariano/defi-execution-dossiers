# EX-39 calculations (2026-12-22, pinned block 26682390)

## Live inputs
- ETH/USD Chainlink latestRoundData at block 26682390: `1486.8244` USD.
- Pinned block timestamp `2026-12-22T00:36:23Z`, baseFee `89,289,802 wei`, `eth_gasPrice` at pin `91,405,563 wei`.
- Forge dry-run gas for atomic helper deployment + redeem + 5 withdrawals: `986,776` gas.
- Gas cost at pinned gasPrice: `0.0000901968 ETH` = **`$0.1341`** (max-fee dry-run bound `$0.2423`).

## Capital
- Principal `0 ETH`; gas `$0.1341` (min) to `$0.2423` (max-fee); bridge `$0`; lock `$0`.
- All-in minimum attempt cost: **`$0.1341`** — fits `$500`.

## Exit liquidity / realizable value (DECISIVE NO-GO BLOCKER)
- OpenSea (`market_liquidity_check.json`, rechecked `2026-12-22T01:01:16Z`): collection `the-healing-project` 5 items, `listedItemCount=0`, `ownerCount=0`, `volume=0`, `floorPrice=null`, `topOffer=null`; every old-vault item has `bestListing=null`, `bestOffer=null`, `lastSale=null`; Basket token 0 same `null`s.
- Rarible: token pages render no buy/offer/bid/price markers; Rarible API 403 requires key. Blur: HTTP 404 collection page. LooksRare/X2Y2: HTTP 403 Cloudflare challenge (no bid evidence retrievable). Reservoir API unreachable (DNS).
- **Realizable cash exit now = `$0`; expected profit now = `$0`; max realizable profit = `$0`.** Attempting extraction spends `$0.134` gas for assets with no current cash exit, so expected net now is `-$0.134` if treated as realized cash; report/verdict use expected_profit_now_usd `$0` and max_profit_usd `$0` realizable (no live exit).
- Non-realizable context only (not bids, not max): historical primary launch quote `0.0365 ETH/fraction`; `5 * 0.0365 ETH = 0.1825 ETH` nominal mark (`$271.35` at ETH `$1486.8244`); launch-implied package `10,000 * 0.0365 ETH = 365 ETH` (`$542,690.91`). These are not live liquidity and not used as expected/max.

## Loopability
- One-shot vault state transition (`auctionState 0 -> 3`); `loopable=false`, `loops=1`; binding constraint sole zero-supply inactive vault.
- Realizable profit per execution `$0`; stop condition state redeemed / no exit buyer.

## Flashloan
- Unnecessary: no principal; gas `$0.134`. All hypotheses add fee/repay complexity with zero benefit; `flashloan_feasible=false`, fee `$0`.
