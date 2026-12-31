# EX-431 UNVERIFIED items

- **Live cross-chain routes:** Harmony One is halted at block 93,624,315 (3 public RPCs
  agree on 2026-12-31); no bridge quote, CEX deposit/withdrawal, or live explorer can be
  obtained for a halted chain. Historical Horizon bridge is compromised/unsupported.
  Marked unusable; not needed for the NO-GO since chain halt and <$5 are both decisive.
- **Historic 1USDC peg / external market:** DefiLlama returns no price entry for Harmony
  1USDC `0x9854…DfAb4`; CoinGecko has no direct bridged-1USDC quote. Valuation tested two
  ways: (a) at par $1 (dossier assumption) gross 0.692 < $5; (b) at actual on-chain DEX
  exit into the only pairs, 3.792 WONE = $0.00334 at live $0.000881/WONE (or $0.687 at
  stale dossier $0.18122/WONE). Neither changes NO-GO.
- **Who holds/controls Harmony family contracts:** FamilyContract 0xdae6… holds 18.124
  1USDC; dossier says its claim path is blocked by halted block / zero FAM balance; we did
  not fully re-audit its 21,937-byte code. Even if extractable, DEX exit depth (370.8 WONE
  total ≈ $0.33 live) cannot realize >$5 while chain is halted.
- **Owner-only sweep selector 0xb148f4ce semantics:** verified live that call from
  non-owner reverts `Ownable: caller is not the owner` on sibling A; exact function name
  not resolved from source (Harmony explorer/ Sourcify unavailable), only owner-gate.
- **Historical WONE price at dossier time ($0.18122):** cannot verify at final block since
  external historical price API not queried. Live sources on 2026-12-31 both give
  WONE $0.00088–$0.00089; using either price leaves max gross < $5 (0.692 1USDC).
