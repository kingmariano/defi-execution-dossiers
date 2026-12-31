# EX-74 UNVERIFIED items / blockers

- **No economic blocker is unverified** for the decisive NO-GO: live state, exact
  capture outputs, gas, and bridge/exit quotes were observed on-chain/API at pinned block
  99465144 and cross-checked at 99453000.
- **LiFi quote route — UNVERIFIED/rate-limited.** `https://li.quest/v1/quote` returned
  HTTP 429 (`Rate limit exceeded, retry in 42 minutes`) for all queries; applied routes
  use live Relay and Across API quotes instead (`evidence/exit_liquidity_and_bridges.json`).
- **Canonical Polygon PoS bridge quote — UNVERIFIED.** Deposit/withdraw route not fetched
  live; estimated L1 gas ~$0.01–$0.02 at 71.769M wei/gas, ~5–30 min; CEX fallback KYC/min
  not verified.
- **Exact DEX swap quote for DAI+USDT0→USDC on Polygon — UNVERIFIED.** Only ~$1.9 dust;
  modeled as 0.05% fee + 150k gas; negligible to verdict. Deep bridged stablecoins and
  CAT-LP reserves verified on-chain.
- **Dossier MasterChef address error noted:** dossier `0x0895196562C7868C5Be92459FaE7f877ED450452`
  has 0 bytes code at pin/head; live strategy `farmPool()` is `0x4ce9Ae2f5983e19AebF5b8Bae4460f2B9EcE811a`
  with userInfo matching. Not a blocker; corrected in report/evidence.
- **Dossier USDT symbol:** live token `0xc2132D…` returns `symbol()=USDT0` / `name()=USDT0`
  (not "USDT"); same address/decimals 6; report/evidence label USDT0 (dossier: USDT).
- **Dossier gas assumption stale:** dossier used 100 gwei/POL $0.50 → ~$0.075; live
  275 gwei/POL $0.055 → ~$0.023 measured; net still <$5.
