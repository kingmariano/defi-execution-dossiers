# DeFi Execution Dossiers — public release

This repository contains **418 self-contained, live-verified execution dossiers** from the `remaining-defi-categories` campaign (**94 GO / 324 NO-GO**), split into:

- **`GO/`** — findings that survived live verification and economic/security review, organized by execution bucket.
- **`NO-GO/`** — full auditable negative findings with the same live re-derivation, evidence, and reasoning.

Each EX folder typically contains:

- `DOSSIER.md` — original research dossier
- `REPORT.md` — live re-derivation, economics, timing, risks, execution plan, and verdict
- `verdict.json` — machine-readable verdict and blockers
- `PACKAGE_META.json` — package metadata
- `broadcast/` — guarded transaction builders/scripts (reference only; no keys)
- `evidence/` — raw reads, simulations, fork logs, and calculations

Start with:

1. `SUMMARY.md` — headline counts and ranked GO overview
2. `GO/README.md` — all GO findings by bucket
3. `NO-GO/README.md` — full negative findings
4. `INDEX.csv` — one row per dossier

## Important use notes

- Everything here is **point-in-time research**. Live state changes quickly; always run your own read-only preflight and fork test before signing or broadcasting anything.
- Nothing in this repository is financial, legal, or tax advice, and no outcome is guaranteed.
- No private keys, mnemonics, API credentials, `.env` files, or funded-wallet secrets are included.
- The guarded scripts are reference implementations; use only with your own reviewed keys, RPCs, and risk controls.

