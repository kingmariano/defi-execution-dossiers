# Duplicate / sibling check (EX-31)

- `pocs/INDEX.csv` has exactly one Igra row (EX-31) and no other dossier references the Igra chain,
  Diamond `0xc24D...`, IGRA token `0x093d...`, `penalizeMissed`, or attester lifecycle.
- `extractables/README.md` lists EX-31 once; `extractables/conditional/` and `executable_now/` contain no
  other Igra target. No prior execution-campaign report for Igra.
- Sibling search: Igra is a single-chain L2 built on Kaspa (no canonical Igra deployment on Ethereum or
  other EVM chains in the docs/address registry); the same Attestation Diamond code is not deployed elsewhere
  in the campaign inventory. No cross-chain or duplicate target found.
- Same bug within Igra could apply to any of the 43 registered attesters, but extraction requires a
  status transition from an inactive status to Active; all captured/uncaptured attester exposure is covered
  by the per-attester cap table in `calculations.md` (aggregate reward cap $4.6489 < $5).
