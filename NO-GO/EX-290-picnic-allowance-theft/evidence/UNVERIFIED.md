# EX-290 — UNVERIFIED / limitations

1. **CCTP fast vs standard fee and attestation latency:** Circle standard transfer is documented 0 protocol fee; fast transfer fee is variable and not live-quoted here. Standard attestation time (~15–30 min) is from Circle docs/typical measurements, not measured in this session. Contract code at TokenMessengerV2 is verified live on both chains. Does not affect NO-GO because profit is <$5 before bridge.
2. **POL gas-token swap route/slippage:** specific Polygon DEX quote for a ~$0.05 USDC→POL swap not live-quoted; amount is tiny and any route costs < $0.01. Fallback CEX not verified.
3. **NZDS price:** DefiLlama has no price for `0xeafe31cd9e8e01c8f0073a2c974f728fb80e9dce` (NZDS); 4 raw units (0.000004 token) valued at $0; immaterial.
4. **Source recompilation:** Etherscan V2 reports verified source for DeFiBasket; we read the verified source and confirmed deployed bytecode hash is stable across pins, and fork-tested the exploit. We did not recompile Solidity 0.8.6 to byte-for-byte compare metadata-stripped runtime; behaviour was directly fork-verified.
5. **bloXroute Protect endpoint:** public RPC DNS is documented by bloXroute; we did not send a test transaction to it (read-only rule). No private endpoint latency/uptime measured.
