# EX-233 siblings / duplicates (checked 2026-12-30)

- `pocs/INDEX.csv`: only EX-233 matches Scrooge (no other dossier). Prior reports EX-01..EX-223: no Scrooge report. Similar method (router stranded-balance sweep) in EX-220 Guave — different protocol/chains/contracts, NO-GO; not a duplicate.
- Robinhood siblings (fresh block 149466882): ScroogeMulti 0xCCfDFfA5…, ScroogePartner 0x405AE06D…, ScroogeMultiBuy 0x72F9EE85…, ScroogeSchedules 0xCD594d87…, four CandyRouter legacy contracts (0xC545BB42…, 0xE72d5c19…, 0x3ED61A96…, 0xb5f755F6…): 0 native and 0 of all 53 tokens each; latent same whole-balance bug but zero extractable now.
- Elysium chain 99901: router 0x42645831… identical codehash 0x5b0064a5…0c0d, native 0 at block 33,353,041; dossier said 0 token balances at 32,508,086; token inventory not re-enumerated (UNVERIFIED); no value path found.
- Top token 0xA1e87F50…: live exit quote $0.00366 (not $0.0797); 17/53 tokens (including AGENTCAT 0x79F78d…, several fake USDG variants) have no route to ETH (HTTP 400 "no route") despite API price marks → realizable $0.
- Sibling product contracts ScroogeStaking/ScroogeOTC hold product balances but have no aggregator path to them (dossier checked; outside target custody); not counted.
- Total cap: fixed stranded 53-token pot, gross live-exit $0.1772; not a repeatable emission/epoch.
