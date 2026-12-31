# EX-288 UNVERIFIED / caveats

- **Cronos public RPC dry-run:** `evm.cronos.org` and `cronos.drpc.org` rate-limited
  repeated archive storage reads during `forge script`; the saved dry-run log was
  produced through a local caching/retrying proxy fronting those public endpoints
  (`--fork-url http://127.0.0.1:18546`, never persisted in output). All raw state
  reads in `live_state_fresh.json` were fetched directly at the exact pinned block
  114731770 (`0x6d6aafa`) from `https://evm.cronos.org`; the fresh foundry fork test
  at block 114731770 independently passed on `https://cronos.drpc.org`.
- **Cronos Bridge USDC→Ethereum exact route/minimum:** official Cronos Bridge app
  terms say bridge service fee waived (network gas only), but exact USDC route/min
  and liveness were not live-quoted; Relay quote was used instead (2 USDC →
  1.958611 USDC, ETA 4 min). Treated as UNVERIFIED if using official cronos.org
  bridge.
- **Ethereum L1 submission gas** for the Relay funding/return txs is not included in
  the Relay quote out amounts; including it only lowers net further. Gas token
  acquisition route via Relay was quoted live.
- **Dossier's "26 backend-listed contracts + 86 lineage"** not re-enumerated;
  all contracts on the exploit path were re-verified live.
- **Price source:** DefiLlama marks in dossier were replaced by live VVS
  `getAmountsOut`/fork swap quotes. Live CRO/USD = $0.031262 from VVS WCRO/USDC.
- **All numbers are below $5 regardless of these caveats;** no unverified claim
  changes the NO-GO verdict.
