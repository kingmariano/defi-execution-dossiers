# EX-130 UNVERIFIED / caveats
- L1 data fee is bounded with the conservative 16-gas-per-calldata-byte rule and live mainnet base fee 0.0818 gwei; Arbitrum NodeInterface at the checked latest block returned 9,405 L2-gas units of L1 component for deployment (smaller than the bound). Even doubling the bound (~$0.08) keeps net > $5.
- Mainnet L1 deposit and exit tx gas are estimates (150k gas) at live base fee; actual wallet may use 60k-200k. Variation moves net by <$0.03.
- USDC/DAI/FRAX vaults contain ~$0.001/$66/$0.001 and were not drainable at pin because Aave reserves are frozen. If governance unfreezes them, additional value becomes extractable with the same code (sibling upside).
- All contract state, bytecode hashes, reserves, DEX quotes and fork execution were verified live; no critical blocker is UNVERIFIED.
