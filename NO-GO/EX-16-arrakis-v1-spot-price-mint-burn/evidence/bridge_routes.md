# EX-16 cross-chain funding/repatriation (ETH treasury)

**Ethereum mainnet target (historical package):** no bridge needed. Gas token = ETH (already treasury). Profit is WETH; unwrap WETH->ETH (WETH.withdraw) or swap WETH->USDC on Uniswap V3 (~0.05% fee + gas), then keep on Ethereum treasury. Flash principal: Morpho Blue 1800 WETH fee 0 historically; live Morpho ETH balance large (historical replay succeeded); alternative Aave V3 FlashLoan fee 0.05% (would change net), Balancer V2 Vault 0 fee (may have insufficient 1800 WETH; verify), Uniswap V3 flash 0.05% (worse).

**Optimism candidate (NO-GO):**
- ETH -> Optimism: canonical OptimismPortal deposit (L1StandardBridge) ~$0.5–2 L1+L2 gas, ~10 min (7-day only for withdrawal, deposit ~minutes); fallback Across V3 SpokePool / Stargate (~$0.05–0.5, 1–5 min, ~0.05–0.2%); gas token ETH obtained via bridge or CEX withdrawal to Optimism.
- Optimism -> ETH: canonical withdrawal via OptimismPortal needs 7-day challenge period + L1 finalize gas (~$1–3, maturity 7d); fast bridge Across/Stargate ~minutes at ~0.05–0.2% + gas; fallback swap WETH->USDC via Uniswap V3/Sushiswap on OP then CEX USDC withdrawal to Ethereum (~$1 fee, 5–30 min).
- For the theoretical $5.30 gross profit, any nonzero bridge fee/gas can consume a material fraction; canonical withdrawal takes 7 days. Live bridge quotes UNVERIFIED.

**Polygon candidate (NO-GO):**
- ETH -> Polygon: canonical PoS bridge (~30 min–1 h, gas/fee) or Across/Stargate (~minutes, 0.05–0.2%); gas token POL/WPOL via bridge/swap/CEX.
- Polygon -> ETH: canonical PoS bridge withdraw (~30 min–1 h + finalize gas) or Across/Stargate fast; fallback swap to USDC then CEX withdraw. Live quotes UNVERIFIED.
