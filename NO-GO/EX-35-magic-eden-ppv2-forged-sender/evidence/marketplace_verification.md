# EX-35 follow-up: live public marketplace verification (read-only, 2026-12-22 UTC)

All checks read-only; no signing/broadcast. Ownership/approval re-checked at Ethereum block **26682799** via public RPC (`followup_ownership_and_royalties.json`): all 9 target token IDs are still owned by the original victims and each victim still returns `isApprovedForAll(victim, PPv2) == true`.

## Live public marketplace data observed

Public OpenSea pages (`opensea.io/collection/<slug>`, rendered via the site's public llms view) and the public OpenSea stats endpoint where available (no API key; the configured `OPENSEA_API_KEY` returns "Invalid API key" for gated v2 endpoints such as listings/offers/search):

| Collection | OpenSea page / query | Live floor shown | 24h / 7d volume | Recent sales evidence | Royalty / fee |
|---|---|---|---|---|---|
| Game of Thrones: The North Series I Hero Box | `opensea.io/collection/game-of-thrones-the-north-series-i-hero-box`; `api.opensea.io/api/v2/collections/game-of-thrones-the-north-series-i-hero-box/stats` (saved `opensea_got_stats.json`) | **0.0008399 ETH** | 24h $0; 7d $3.61 (8 sales) | 7d: 8 sales / 0.00236001 ETH (avg 0.000295 ETH); 30d: 19 sales / 0.00472991 ETH (**avg 0.000249 ETH**, ~30% of floor ask) | On-chain ERC2981 royalty **6%** (`royaltyInfo` returns 0.06 ETH per 1 ETH); OpenSea marketplace fee assumed 2.5% |
| X Rabbits Club (XRC) | `opensea.io/collection/xrc` | **0.0009444 ETH** | 24h $0; **7d $0** | No 7d sales; CoinStats 24h volume 0.002 ETH with no sales; no live bids verified (offers/listing endpoints gated) | `royaltyInfo` call reverts (no ERC2981 data); OpenSea marketplace fee assumed 2.5% |
| The Merge NFT Official | `opensea.io/collection/the-merge-nft-official` | **No floor displayed** (no active listing shown) | 24h $0; **7d $0** | No 7d sales; prior 0.00025 ETH figure was a Mintify mint reference, not a live marketplace floor/bid; CoinStats creator fee 10% | Creator fee assumed 10%; marketplace fee 2.5% assumed |
| The Escher Edition | `opensea.io/collection/the-escher-edition-1` | **0.0002 ETH** | 24h $0; **7d $0** | No 7d sales; OpenSea item pages for token 11849/11850 show stale/wrong owner `0x010101010101` vs live chain owner `0x38da...`, showing marketplace index/liquidity staleness | On-chain ERC2981 royalty **0.5%** (`royaltyInfo` returns 0.005 ETH per 1 ETH); marketplace fee 2.5% assumed |

## Attempts to verify live bids/offers

- `api.opensea.io/api/v2/offers/collection/<slug>`, `.../listings/collection/<slug>/best`, `.../search?...`, and collection stats for XRC/Merge/Escher all return HTTP 401 "Missing an API Key" (public unauthenticated access gated); the configured API key returns "Invalid API key" (HTTP 401).
- Reservoir API (`api.reservoir.tools/collections/v7`) and LooksRare API endpoint returned fetch/404 errors; LooksRare/Blur public collection pages failed to fetch/rendered no numeric bid data.
- OpenSea public collection pages (`?tab=offers`) expose floor and 7d USD volume only, not top-offer values.
- Conclusion: **no live public bid or recent sale could be verified for any of the 9 exact tokens**, and 3 of 4 collections show $0 7d volume; GoT's realized 30d average sale price is ~0.000249 ETH, only ~30% of its 0.0008399 ETH floor ask.

## Revised economic calculation

ETH price at original pin $1,486.8244; gas 9 single txs ~1.44M gas × 0.0572 gwei = $0.122.

- GoT 1 token at actual 30d average sale 0.00024894 ETH; less 6% royalty + 2.5% marketplace fee → 0.00022778 ETH = **$0.339**.
- XRC 2 tokens at asking floor 0.0009444 ETH each, 2.5% fee → 0.00184158 ETH = $2.738 (zero 7d volume; not a verified executable bid).
- Merge 3 tokens at old Mintify reference 0.00025 ETH, 10% creator fee → 0.000675 ETH = $1.004 (no live OpenSea floor, zero 7d volume).
- Escher 3 tokens at asking floor 0.0002 ETH, 0.5% royalty + 2.5% fee → 0.000582 ETH = $0.865 (zero 7d volume).
- Best case using those evidence inputs (GoT recent sale avg, others at floor/reference asks, no illiquidity haircut): **$4.946 gross − $0.122 gas = $4.82 net (<$5)**.
- Conservative case applying a 50% illiquidity haircut to the three zero-volume collections: **$2.52 net**.
- At $0 verified bids/sales for XRC/Merge/Escher, immediate realizable value is only GoT ~$0.34 (minus gas), or $0 if no buyer.

Conclusion: expected net cannot be verified above $5; previous $5.86 GO relied on stale CoinMarketCap/Coin360/Mintify floors (GoT 0.001 ETH vs live floor 0.0008399 and actual 30d sales avg 0.000249 ETH; Merge 0.00025 not a live floor) and omitted GoT's 6% royalty and zero recent volume in XRC/Merge/Escher. Revised verdict: **NO-GO / no_go**.
