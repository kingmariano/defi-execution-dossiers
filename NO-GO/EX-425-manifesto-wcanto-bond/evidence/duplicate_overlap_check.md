# EX-425 duplicate / overlap check (2026-12-31)

- `pocs/INDEX.csv`: only line 426 (EX-425, Manifesto) mentions Manifesto. No other dossier targets `0xb6FdEd...`, Staking `0xbE718E...`, or any Manifesto address.
- `execution-campaign/reports/*/verdict.json` + REPORT.md: grep for `manifesto|wcanto` returns no prior EX report.
- Sibling overlap inside EX-425: primary WCANTO bond and secondary JIT staking rebase are distinct paths on the same protocol; both are reported together and the optimized max counts their shared NOTE/MNF exit liquidity once (no double count).
- No earlier `EX-01..EX-416` report covers Canto Manifesto.
- Related Olympus V1 fork reports (e.g., other Reserve Currency forks) target different deployments/chains; none is this Canto deployment.
