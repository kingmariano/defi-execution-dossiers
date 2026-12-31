# EX-318 web evidence (retrieved 2026-12-30)

All URLs below are public; no API keys or key-bearing URLs are stored.

## Official NFPrompt wind-down notice

- Source: `https://nfprompt.io/` (direct fetch returned HTTP 403 to a scripted client; indexed
  page text retrieved via web search on 2026-12-30).
- Quoted notice: "After careful consideration of the current industry landscape, evolving
  market dynamics, and the long-term sustainability of our operations, we have made the
  difficult decision to wind down NFPrompt... All AI models have been suspended. All minted
  NFTs remain on-chain and are unaffected by this decision."
- Implication: the minting/marketplace front end and AI product are wound down; remaining
  supply is legacy art with no protocol-driven demand.

## NFP token collapse / exchange delistings

- CoinGecko live data saved in `nfp_market.json` (fetched 2026-12-30): NFP ~$0.00012,
  market cap ~$1.2e5, 24h volume ~$6.2k, 1-year change -99.49%, ATH $1.18 (2024).
- Binance announcement `https://www.binance.com/en/square/post/338220111324882`
  (2026-06-26): Binance delisted NFP spot on 2026-07-10, stopped deposits 2026-07-11,
  withdrawals 2026-09-09.
- KuCoin announcement `https://www.kucoin.com/announcement/en-kucoin-will-delist-venom-and-NFP-on-20261014`
  (2026-10-12): delisted NFP on 2026-10-14, deposits/withdrawals closed, buyback at
  0.00025 USDT/NFP capped at 100 USDT.
- DexScreener token lookup for NFP `0x551897f8203bd131b350601D3aC0679Ba0Fc0136` returned
  `{"schemaVersion":"1.0.0","pairs":null}` on 2026-12-30 (no indexed BSC DEX pair).

## Marketplace / collection status

- OKX Wallet collection page for NFPrompt Badge (`0xa348e35f84493b081af9087df536d627ac6e8f50`):
  "No transactions occurred ... within the last 24 hours. There are no active listing orders
  for this collection." (https://web3.okx.com/nft/collection/bsc/nfprompt-badge).
- Element collection page search result for NFPrompt (opBNB, `0x7002...1283`): 24h volume
  `-`, 24h sales `-`, 549,546 items, floor 0.0007 (https://main.element.market/collections/nfprompt-b5477e).
  This is opBNB, not the legacy BSC NFT; it confirms the collection family is inactive.
- On-chain (strongest evidence): current BSC marketplace v2 has active asks 0.03–0.06 BNB
  from the original owners for tokens 1–5 and 9, all still unsold at block 142281351; the
  patched legacy market still shows token 7 at 0.01 BNB from the same owner (unsold). No
  observable bid exists; NFPrompt uses an ask-only marketplace, and no external bid/order book
  for `0x4cb6...` was found.

## Caveat

BscScan/Binance announcements and Element/OKX pages are third-party web pages; exact excerpts
are quoted above and on-chain reads in `live_state_parsed.json`/`listing_samples.json` are the
primary evidence for market state.
