# UNVERIFIED items — EX-245

1. **Partner/pack paths not re-executed.** Dossier log reports `swapPartnerV2` self-reported `amountOut` and PACK exact-in bypass; only the main `swap` exact-in path was re-fork-tested at fresh pin 114,734,659. Partner/pack probes are dossier artifacts on disk (`research/.../partner_and_pack_probes.log`) and not independently re-run; core finding and NO-GO do not depend on them.
2. **Blast chain 81457 router 0xb86a6e5702C327c5C051Bf5323Cb2bAb5E628d0c** remains unreadable: RPC/explorer DNS/403/unsupported; not verified live (same blocker as dossier). Other 10 chains read live (`evidence/siblings_live.json`).
3. **Sibling chain exploit behavior not fork-tested per chain.** Live proxy/impl/owner/fee/version confirmed on 10 other chains (versions 0.0.5–0.1.23, fee 50–100 bps, same owner); same fee-bypass pattern not executed on each chain. Regardless of per-chain behavior, fee avoided on caller's own swap is not cash profit; no chain yields extractable value from protocol/victim custody.
4. **Cronos private mempool absence.** No canonical private relay verified; own/private RPC is recommendation; exact private RPC provider performance unverified.
5. **VVS pair flash-swap callback selector verified in bytecode (`0x38d7b3cb` = `vvsCall`) and fork-tested; exact VVS fee formula derived from quotes (~0.30%) and test overpay accepted; no issue.**
6. **Owner/upgrade future action.** Owner EOA `0xFbfF4df52bD43D7AbC1fD9c5a9A29b856C4866c5` can change Fee/FeeCollector/impl via `updateCode`; current state only verified at pin.
