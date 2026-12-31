# EX-39 UNVERIFIED / blockers

## Decisive verified blocker (NO-GO)
**No live exit liquidity exists for the extracted assets.** At the 2026-12-22T01:01:16Z venue recheck (`market_liquidity_check.json`):
- OpenSea `the-healing-project`: all five old-vault Episode items and Basket token 0 show `bestListing=null`, `bestOffer=null`, `lastSale=null`; collection stats `totalSupply=5`, `listedItemCount=0`, `ownerCount=0`, `volume=0`, `floorPrice=null`, `topOffer=null`.
- Rarible Basket/Item #31 pages render no buy/offer/bid/price markers; Rarible API returns HTTP 403 (API key required) so its order book was not queried.
- Blur collection URLs return HTTP 404 (no collection page); LooksRare and X2Y2 return HTTP 403 Cloudflare challenge; Reservoir API DNS lookup fails.
- Conclusion: **realizable cash exit now = `$0`**; `expected_profit_now_usd = $0`, `max_profit_usd = $0` (realizable). Extracting costs `$0.134` gas, so attempted monetization is net negative. This is a decisive NO-GO blocker under the campaign rule (profit < $5 / no path to exit).

## Why the previously reported $271/$542k marks are NOT realizable
- The old dossier used `0.0365 ETH` published primary-sale launch price **per fraction** from Canurta's 2022 whitepaper/Rarible marketing. `5 * 0.0365 ETH = 0.1825 ETH` (`$271.35` at ETH `$1486.8244`) is a historical nominal mark, not a bid. `10,000 * 0.0365 ETH = 365 ETH` (`$542,690.91`) is a launch-implied theoretical package extrapolation, not a live valuation. Neither is counted in `expected_profit_now_usd` or `max_profit_usd`; keep them only as non-cash context.
- The project paused in late 2023; current website/relaunch pages do not provide a live order/book for these old-vault 1/1 items. OpenSea shows `ownerCount=0` because the items sit inside Basket contract until withdrawn.

## Other UNVERIFIED / limits
1. **LooksRare/X2Y2/Reservoir/OpenSea API/Rarible API** — inaccessible or key-gated (Cloudflare 403 / DNS / 403 key required). Absence of retrievable bid evidence there is not evidence of a bid; the decisive observed order book (OpenSea HTML, Rarible pages, Blur 404) shows no bid.
2. **Exact future resale price** — cannot be verified until a bidder/listing/sale exists; what flips to GO is a reproducible live bid/order ≥ $5 net after gas/exit fees, pinned on a reachable venue.
3. **V1.0/V1.1 full 7,125-vault live rescan** — live vaultCount unchanged (2509/4616), prior full scan at block 26679203 found zero inactive zero-supply vaults; per-vault live rescan not repeated.
4. **Gas volatility** — min gas `$0.134` at pinned gasPrice `91,405,563 wei`; max-fee dry-run bound `$0.242`. Still negligible relative to NO-GO gas loss.
