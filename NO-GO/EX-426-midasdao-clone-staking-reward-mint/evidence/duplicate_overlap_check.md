# EX-426 duplicate / overlap check (2026-12-31)

- `pocs/INDEX.csv`: only line 427 (EX-426, MidasDAO) mentions MidasDAO; no other dossier targets E3 `0xe752ed...`, DC `0xe46317...`, T2 `0x6d9cfb...`, CROWN V2 `0x39912d...`, or E1/S2B/DB.
- `execution-campaign/reports/*/verdict.json` and REPORT.md: no prior EX report mentions MidasDAO/CROWN/E3/DC.
- Prior campaign archives: no MidasDAO overlap verified in local tree.
- Within EX-426: E3/DC and E1/S2B/DB are same-family sibling clones; E1/S2B is reported in the sibling table and excluded from separate extractable count because both share the same $0.099 CROWN exit liquidity; no double counting.
