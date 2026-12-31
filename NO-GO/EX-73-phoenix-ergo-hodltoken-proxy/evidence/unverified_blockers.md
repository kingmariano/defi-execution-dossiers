# EX-73 UNVERIFIED items and exact blockers

- **COMET real exit liquidity / DEX depth — UNVERIFIED.** DefiLlama gives a COMET price
  (`$1.8754e-7`, confidence 0.9) via `coins.llama.fi`, but no Spectrum/ErgoDEX pool API
  returned pool/depth data (`api.spectrum.fi/v1/...` 404; `api.ergodex.io/v1beta1/...`
  404 at check time). Exact COMET→ERG sell slippage/liquidity is unknown. Blocker:
  public DEX API endpoints unavailable/no pool list found.
- **COMET CEX listing/withdrawal — UNVERIFIED.** No exchange listing or withdrawal
  route for Ergo COMET verified. Blocker: not queried against authenticated exchange APIs.
- **ETH ↔ Ergo cross-chain route live quote — UNVERIFIED.** No canonical Ethereum↔Ergo
  bridge quote was verified; Rosen Bridge is Ergo-centric (Cardano/Bitcoin first) and a
  direct ETH route/quote was not confirmed. CEX fallback (ETH→ERG on Ergo network)
  availability/minimum/KYC was not verified. Blocker: no public bridge quote API reached.
- **USD3 base token value — UNVERIFIED/nominal.** Token `6dc05438…` is named "USD"
  with description "Biggest shitcoin of all", 2 decimals, no DefiLlama price quote.
  Its reserve 60,724 raw ($607.24 if $1) is nominal only; no market.
- **Future victim pending proxy box — unknown.** No unspent hodlToken proxy box exists
  at height 1,943,443 (or preflight recheck 1,943,452). Whether/when a user creates one
  and its size/asset are external, unknowable. Gate cannot be manufactured permissionlessly.
- **Alephium block height/pin — UNVERIFIED.** Alephium full-node `/contracts/.../state`
  and `/addresses/.../balance` were live-fetched, but the responses do not include a
  block height/round; state is a latest-node snapshot without an exact block pin.
- **broadcast live path untested end-to-end.** Because no pending proxy box exists, the
  Scala `live` path could not be signed/broadcast against a real pending UTXO; it was
  compiled with sbt and the exact fixture paths (`simulate`, `negative`) were executed.
  Blocker: zero live pending proxy boxes (the decisive NO-GO gate).
