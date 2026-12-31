# EX-239 UNVERIFIED notes

- **Fresh ETH↔BSC/Polygon bridge quotes:** Relay API returned HTTP 429 on 2026-12-30; prior live-campaign quotes (EX-101 BSC, EX-133 BSC) are cited. Fixed fees ($1–$4 round-trip) exceed the $0.50 max fee saving at the $500 budget, so the NO-GO is unaffected.
- **Ethereum old core second affiliate state:** `affiliates(0x4BcB…)` on Ethereum old core `0x649A…6c80` hit RPC 429; `affiliates(0x1EF0…)` returned `(0,0,false)` live. Not material to BSC/Polygon target.
- **Historical old-Polygon swap activity (dossier: 219 SwapExecuted logs):** not re-counted in this run; live codehash/quote/swap fork proof confirms the core is live and callable.
- **Other old cores with non-19,070-byte runtime:** deployer enumeration lists many old cores on BSC/Polygon/ETH/Base/Arbitrum; only the 19,070-byte v3 `SwapWizardCore` family was audited for the exactOut fee bypass. Other sizes were not exhaustively source-reviewed for this bug.
- **Aave/Balancer flashloan fork test:** lender liquidity and fee were read live via `eth_call` (BSC aWBNB 124,924.075 WBNB; Polygon aWPOL 28,369,289.705 WPOL; premium 5 bps), not full fork-executed end-to-end because the round-trip is mathematically value-destroying regardless of gas (AMM fee/spread on reverse leg exceeds the 10 bps fee saving and there is no external price edge).
