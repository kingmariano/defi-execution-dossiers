# EX-303 calculations (Polygon block 99927663, 2026-12-30T02:17:10Z)

- POL price: $0.053946 (Sushi WPOL/USDC.e pair `0xcd353f79d9fade311fc3119b841e1f456b54e858`); RUM $0.00006962 (DexScreener largest Uniswap pool, $5,911.97 liquidity, $15.33 24h volume); ARRC no DEX pairs across QuickSwap/Sushi/Uniswap V2/V3 vs WPOL/USDC/USDCe/WETH.
- Fresh state: 577 staked Inhabitants, 400 expired, 392 assigned to islands, 105 distinct islands, 102 with resources, total 106503.914814 resource units. Token 487 -> island 3475, 1,555.544267999999999459 units. Island 1088: 5,639.04592533333337036 units.
- Costs per island: hijack fee 0.05 POL = $0.0027; fork gas 7,953,593 * 275 gwei = 2.187238 POL = $0.1180; total $0.1207. All 102 islands gas+fee ≈ $12.31.
- Capital: IslandNft required; OKX page (external) floor 2,039.3 POL = $110.01 (4 listings, no 24h transactions); island 2 capacity = 6,000 units (on-chain). Min capital ≈ $110.19.
- Paper replacement valuation at 2.5 RUM/unit: total 106503.91*2.5 = 266259.79 RUM = $18.54 gross; top island 1088 = $0.9815 gross; 6,000-unit island capacity = $1.0443 gross. This is NOT cash: resources are internal balances, no ERC20, no live TradeManager (registry TRADE_MISSION=0, MARKETPLACE_STORAGE=0), no DEX/ARRC pair, no observable bid for loaded island.
- All 102 islands require ~17.75 islands of 6,000 capacity at floor ask = $1952.78 capital, above $500. Single capital island max paper gross $1.04, net < $1.
- Flashloan: Aave V3 Polygon Pool `0x794a6135...` 5 bps; Balancer V2 Vault `0xBA1222...F2C8` 0% fee, 877,380.20 WPOL; POL leg borrowable but island NFT not flashloanable and no same-tx cash exit to repay, so atomic exploit impossible; non-atomic ETH->POL funding via Relay 0.01 ETH -> 284.305 POL (fee ~$0.0581, 1s).
- Expected net now = $0 realizable; max = $0 realizable. Verdict NO-GO.
