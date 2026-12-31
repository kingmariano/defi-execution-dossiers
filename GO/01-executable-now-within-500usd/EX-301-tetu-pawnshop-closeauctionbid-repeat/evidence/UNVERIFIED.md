# EX-301 — UNVERIFIED / assumptions

- Bridge quotes (LI.FI/Layerswap ETH->POL; Across USDC Polygon->Ethereum) are live API quotes, not executed as part of the read-only package. Exact fill depends on relayer and destination state; quote files are saved.
- Polygon `bridge_approve_deposit_gas_estimate` = 300,000 gas is an estimate (approve + Across depositV3); actual gas may differ by ±50k (~±$0.0007). Deploy/exit gas are measured in fork test.
- Private mempool access (Polygon Private Mempool or bloXroute `polygon_private_tx`) requires an account/API auth; submission endpoint not tested live (no broadcast performed).
- Optional 0.21 tetuBAL (v1.0.5b + main v1.0.6) is excluded: no DEX pair; NAV via SmartVault.withdraw + Balancer exit ~$0.029, not included in executable path.
- DAI 0.0016 (v1.0.2a) is left unswapped because swap gas exceeds value; treated as dust, not in net.
- Historical/archive archive-state checks were not available (public archive RPCs rate-limited/credentialed); all state claims are from pinned live reads at block 99932161 and fork execution at block 99932975.
