# Package manifest

**Package:** remaining DeFi categories execution campaign — Wave 1 + Wave 2 + Wave 3 + Wave 4 combined (2026-12-31)
**Contents:** 418 EX packages = **94 GO** + **324 NO-GO** (Wave 1 EX-01…EX-83: 14 GO/66 NO-GO, 2026-12-22; Wave 2 EX-84…EX-223: 28 GO/105 NO-GO, 2026-12-24; Wave 3 EX-224…EX-416: 47 GO/139 NO-GO, 2026-12-30; Wave 4 EX-417…EX-435: 5 GO/14 NO-GO, 2026-12-31).
**Status:** preparation only. Nothing was broadcast, signed, approved, transferred or moved.

## Folder structure

```
PACKAGE/
  INDEX.csv                         one row per EX (verdict, bucket, category, economics, primary blocker, package path)
  SUMMARY.md                        headline + all 94 GO ranked + NO-GO summary + key corrections
  MANIFEST.md                       this file
  GO/
    README.md
    01-executable-now-within-500usd/      50 executable_within_budget GO folders
    02-gated-capital-or-maturity/
      README.md
      capital-gated/                       2 GO: EX-25, EX-272
      maturity-gated/                      35 GO
      triggerable-conditional/             7 GO
  NO-GO/
    README.md
    EX-01-... ... EX-435-...             324 full auditable NO-GO folders
```

Each EX folder under `GO/` or `NO-GO/` contains:

- `REPORT.md` — sections 0–11 (live re-derivation, funding/repatriation, private-mempool route, flashloan proof, minimum capital/loopability, max profit/siblings, timing/maturity, risk matrix, execution package, verdict, evidence index)
- `verdict.json` — exact ordered 27-key verdict schema
- `DOSSIER.md` — original source dossier for that EX
- `PACKAGE_META.json` — machine-readable package metadata (`bucket`, `subcategory`, economics, blockers, source_report)
- `broadcast/` — guarded execution package (dry-run default; sign/broadcast only from user's machine with env keys)
- `evidence/` — raw RPC reads, calculations, fork/simulation logs, negative controls, UNVERIFIED notes

Vendored `broadcast/lib/` trees are excluded from `PACKAGE` copies to keep the package compact; each original deliverable folder under `../reports/` retains them where present.

## How to use

1. Read `SUMMARY.md` first, then `GO/README.md` and `INDEX.csv`.
2. Open a GO folder and read `REPORT.md` §0, §1, §5, §6, §7, §8, §9 and `verdict.json`.
3. Run the package's dry-run/preflight locally (never `--broadcast` blindly). Confirm live state matches the pinned block/state in the report.
4. Only then, if the user chooses, broadcast from their own machine with their own key in environment variables — never commit keys.
5. For NO-GOs, read `REPORT.md` §0/§10 and `verdict.json.blockers`; `UNVERIFIED` items are preserved rather than hidden.

## Verification notes

- 418/418 published folders pass `execution-campaign/validate_ex.py` (schema, key order, risk keys, sections 0–11, file-list completeness, no banned artifacts, no secrets).
- Wave 4 (19 dossiers EX-417…EX-435) followed the same strict quality bar: fresh live pin, source/bytecode verification, mandatory multi-hypothesis flashloanability proof, live exit liquidity and all-in bridge/gas economics, private-mempool/ordering analysis, cumulative time-accrual evaluation, calibrated confidence, worst-case loss and risk matrix.
- All 19 Wave 4 folders were validated after completion (19/19 OK); combined 418/418 OK. PACKAGE copies add `DOSSIER.md` and `PACKAGE_META.json` for audit traceability.
- Secret scan (env values + key-bearing URL patterns) clean; no `.env`, keys, build/cache artifacts, or broadcasts are present in `PACKAGE/` or Wave 4 report folders.
- Duplicate/overlap policy: EX-400 is the canonical GO for the shared fan.fun Keys bug; EX-401 is NO-GO duplicate; EX-371 is the fork-proven GBCK sibling of EX-150. EX-296/EX-350 and EX-311/EX-382 are duplicate targets (both NO-GO). Wave 4 overlaps checked against all prior published entries and reports; no duplicate GO.
