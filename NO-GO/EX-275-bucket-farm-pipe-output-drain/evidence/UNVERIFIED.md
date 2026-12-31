# Unverified / residual items — EX-275

Verified live: Sui checkpoint **361449745** (2026-12-30T03:45:18Z) for state; fresh simulations and fuzz at checkpoints around 361452274 (2026-12-30T03:55:36Z). Historical attack transaction statuses re-read live via GraphQL. Gate abort 99 reproduced live.

UNVERIFIED / non-blocking:
- **Exact bridge fee/time for re-arm paths:** official Sui Bridge Ethereum contract address and Wormhole/CCTP live quotes were not fetched; only route identities and known contract addresses from published docs are recorded in `bridge_and_funding.json`. This does not affect the NO-GO because current extractable value = $0.
- **Other Bucket&lt;T&gt; collateral vaults beyond vSUI:** not enumerated individually; all are behind the same BucketProtocol `version=8` / Pond v7 linkage gate. Only Bucket&lt;vSUI&gt; was read directly (1,295.780874831 vSUI).
- **Future admin action:** whether Bucket admin publishes a Pond package linked to buck v28 (or rolls back protocol.version / adds test_version) is unknowable; that is the exact re-arm condition and would immediately change the verdict.
- **Full re-arm attack package:** this package contains the gate probe and historical PTB template, not a fresh attacker Move package for a hypothetical future Pond v28 environment (because re-arm requires a target Pond package/type witness that does not exist yet).
- **vSUI Cetus exit depth** verified from GeckoTerminal pool API for pool `0x6c545e...` (~$19.65M FDV/liquidity, price $0.585, active trades) and DefiLlama price; an executed quote was not run because path is gated.
