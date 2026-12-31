# EX-71 — UNVERIFIED items and exact blockers

- **UNVERIFIED — timing/occurrence of future D1-ETH cash inflow.** No on-chain guarantee that any
  borrower repays or new supplier deposits >= 0.149626622228254040 ETH into D1-ETH. Exact blocker:
  D1-ETH `getCash()=8 wei` at block 26682631; the only visible claims on future cash are existing
  cETH holders/bad debt; third-party action cannot be forced by the attacker without circular
  self-supply (fork-proven zero profit minus gas, final ETH delta -321,495,291 wei).
- **UNVERIFIED — CEX/OTC USDT->fiat route.** Not checked; irrelevant to NO-GO because on-chain
  liquid profit is only 1 USDT (~$0.78 net after gas) and USDT is native to Ethereum mainnet.
- All other report numbers are verified at pin 26682631 via read-only RPC, verified source, and
  local fork tests listed in this evidence folder.
