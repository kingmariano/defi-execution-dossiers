# EX-319 web evidence (retrieved 2026-12-30)

All URLs are public; no keys/key-bearing URLs are stored.

## TON/GRAM rename and bridge status (for cross-chain funding)

- TON's native coin was renamed Toncoin -> Gram (GRAM / ticker GRAM) on 2026-06-15; chain,
  addresses and balances unchanged. Source: Symbiosis guide and shironeko.gg TON bridge
  guide (both dated 2026); CoinGecko id `the-open-network` price ~$0.677.
- Legacy TON Foundation Token Bridge (`bridge-v3.ton.org`) closed permanently 2026-09-01;
  `bridge.ton.org` redirects to ton.org. Do not use 2021–2023 official bridges; wrapped
  Toncoin/j-tokens must not be used.
- Live Binance public network table (`bridge_fees_binance.json`): native TON deposit and
  withdraw are currently **disabled**; **USDT on TON** withdraw is enabled:
  withdrawFee 0.30 USDT, withdrawMin 3 USDT, 1 confirmation, contract
  `EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs`.
- Working routes from Ethereum to TON in late 2026: (a) exchange withdrawal on TON network
  (USDT/GRAM; cheapest for small amounts if you already have CEX account; KYC), (b)
  Symbiosis / STON.fi Omniston / Layerswap / Stargate-LayerZero cross-chain swaps delivering
  native USD₮/GRAM. Symbiosis published a 0.4 ETH -> ~711.9 GRAM quote on 2026-10-07: fee+gas
  $2.81, ~73s; at $7 size the fixed/percentage fee is estimated >$0.30 but exact quote was not
  fetched. Fallback: STON.fi Omniston (Ethereum->TON USDT/GRAM, per-tx caps), or Stargate
  (confirm live TON USDT OFT route before relying); official bridge is dead.

## Domain / NFT liquidity

- `satoshifriends88.ton` (TON DNS domain, NFT `EQAmMaf...4boDi`) has `sale = None` in
  TonAPI `nfts/{address}` at fresh state; owner is the victim Master contract. No active
  marketplace listing/order is observable.
- Search result for the related `@satoshifriends` collection showed a historical auction
  purchase of the domain/username family around Feb-2025 for ~2.7 TON; that is a past trade,
  not a live bid, and is excluded from realizable value. Even if realised at that old price,
  total (~0.066 TON residual + 2.7 TON) ≈ $1.87, still <$5 and unverified.

## Caveat

Exact Symbiosis/Layerswap/Omniston quote for a ~$7 transfer was not available via API in this
pass (rate limits/UNVERIFIED). The decisive GO/NO-GO blocker does not depend on it: even with
zero bridge cost, on-chain net is only $0.0449 (<$5), and the round-trip fixed CEX/swap costs
already exceed it.
