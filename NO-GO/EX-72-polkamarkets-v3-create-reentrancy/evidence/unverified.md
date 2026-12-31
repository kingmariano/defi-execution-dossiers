# EX-72 — UNVERIFIED items and exact blockers

- **UNVERIFIED — future transferability/redemption/listing of drained land tokens and PTS.**
  No on-chain permissionless mechanism exists to change `FantasyERC20.tokenManager` (fixed in
  constructor; currently PM) or to grant an attacker `TRANSFER_ROLE` on PTS (live roles: zero false,
  PM true / Celo PM false, attacker false; only admin can grant). Exact blocker: current on-chain
  `_transfer` restriction and no role; realization depends on an off-chain/issuer decision that
  cannot be manufactured by an attacker.
- **UNVERIFIED — future CEX/OTC utility or off-chain value of VOZ/EPI/ALPHA/BEAR/TEST/PCL/BEED/PTS.**
  DexScreener returns 0 pairs for every token across Gnosis/Celo/Arbitrum; docs/dossier describe
  points/land tokens as non-cash; no CEX listing verified. Exact blocker: no live bid/ask venue.
- **UNVERIFIED — Moonbeam/Moonriver/Polygon/Ethereum V1/V2 legacy deployments beyond dossier state
  notes.** Main affected chains Gnosis/Celo/Arbitrum and fixed V3_4 Linea/Celo were re-pinned live;
  V1/V2 had no open future-close markets per dossier and outcome shares are internal/non-transferable
  (holder-only), not an attacker-acquirable path. Exact blocker: no verified acquisition path for
  existing outcome shares and no open future market identified.
- All other report numbers (balances, code hashes, role checks, reentrancy drain, non-transfer
  negative control, cross-chain balances) are verified at pinned blocks via read-only RPC and fork.
