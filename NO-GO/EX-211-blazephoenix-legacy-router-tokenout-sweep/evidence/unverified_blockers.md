# UNVERIFIED items / limits (EX-211)

- Legacy Router source is unverified; proof is direct execution of deployed 10,410-byte runtime bytecode at pin 74760000 (fork test + dry-run script), not source-level verification.
- L1 data fee is modeled via GasPriceOracle l1BaseFee and getL1FeeUpperBound (~$0.000003 per normal tx) — negligible vs $0.116 gross.
- Sibling current-family routers were live-checked for WETH/USDC on Base, Ethereum, Optimism, Arbitrum (all 0); Robinhood current Router's 2e18 fake USDG and other chains' dust were not re-read live (UNVERIFIED, dossier priced at $0/no pair). None can change the <$5 verdict.
- Exact Base priority fee may vary by a few hundred thousand wei; we used observed RPC eth_gasPrice 6,000,000 wei (0.006 gwei) matching dossier assumption.
