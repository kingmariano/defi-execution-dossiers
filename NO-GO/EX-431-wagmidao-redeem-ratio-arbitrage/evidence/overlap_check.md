# EX-431 duplicate / sibling overlap check

- `pocs/INDEX.csv`: only EX-431 (WagmiDAO/Harmony) references the redeem contracts
  `0x0D4db79a…`, `0x5cE6…`, `0x37a2…` and pairs `0x7391…`, `0x14e5…`.
- Existing `execution-campaign/reports/EX-01…EX-416`: no `REPORT.md` or `verdict.json`
  mentions WagmiDAO, GMI, the target addresses, or this bug. `EX-358-circlewarp-…` is
  unrelated Arc protocol CircleWarp, not WagmiDAO.
- Wave-4 peers (EX-417…EX-435): none target WagmiDAO/Harmony redeem contracts; EX-429
  Reverse and EX-431 are both Harmony but different protocols/contracts (no overlap).
- Sibling scan of all 47 deployments from `research/.../addresses/wagmidao.json` at final
  block (`sibling_scan.json`): only non-pair 1USDC holders are the target redeem contract
  (0.692) and FamilyContract 0xdae6… (18.124); all other 1USDC balances belong to LP pairs
  (0x7391 276.207, 0x34b1 181.329, 0x14e5 1.106, 0x4d87 0.001461, 0x4318 0.001004).
  Sibling redeem A/B hold 0 1USDC; owner-only sweep 0xb148f4ce verified reverts for
  non-owner. No additional unprivileged redeem-like path discovered; even if FamilyContract
  18.124 1USDC were extractable, live WONE exit depth (~370.8 WONE ≈ $0.33) cannot realize
  >$5 and the chain is halted. No duplicate GO.
