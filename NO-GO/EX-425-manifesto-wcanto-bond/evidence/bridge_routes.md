# EX-425 Manifesto — ETH treasury <-> Canto funding and repatriation

## Current liveness (decisive)
- Canto mainnet chain id 7700 latest block = **21,975,909**, hash `0x74c6a8fa31659533e1ca1e5e806583cc5ca67709cb15bf2dd8814787d71abf72`, timestamp **1786373424** = **2026-08-10T14:50:24Z** (checked live 2026-12-31; `eth_getBlockByNumber(0x14f5366)` returns `null`; repeated `eth_blockNumber` unchanged).
- DTEAM Canto explorer confirms latest block 2026-08-10 (4-5 months stale). DefiLlama marks Canto **Deprecated** with TVL $0 and CANTO price $0.00061 (2026-12-30). NFTs2Me retired Canto after 2026-11-06; LayerZero's support update (2026-07-24) lists Canto offchain/Stargate support ending **2026-07-31**.

## ETH -> Canto (historical routes, currently unavailable)
1. **LayerZero / app.canto.io (CANTO, cNOTE)**: historical canonical route, ~20 min; LayerZero offchain/DVN/Stargate support for Canto ended 2026-07-31; no delivery while block production is halted. No live quote available.
2. **Gravity Bridge (WETH/USDC/USDT/wstETH)**: Canto docs route via Gravity Bridge (bridge.blockscape.network) ~several minutes; requires Canto consensus/IBC relaying; halted chain means no settlement; no live quote.
3. **Celer cBridge**: Canto Bridge contract `0xD46F8E428A06789B5884df54E029e738277388D1` / OriginalTokenVault `0xD33289644740eF5F488b0270f812F7B18B500935` listed historically for WBTC/BNB/BUSD/IBEX; no live liquidity/quote verified and chain halt blocks mint/release.
4. **Synapse**: historically listed; no live route verified.
- Gas token acquisition: need CANTO for gas (~0.0001 CANTO per tx; DEX implied $0.00130/CANTO, DefiLlama $0.00061); no live bridge/CEX deposit while halted.

## Canto -> ETH (profit repatriation)
- Profit asset is NOTE (18 dp). Exit NOTE -> USDC via the on-chain NOTE/USDC pair `0x74f29Af6525839f18ff6f03280005664D869F547` (1,149.267426704960457958 NOTE / 1,150.361177 USDC, $1.00095/NOTE); then USDC -> Ethereum via Gravity Bridge or Celer cBridge historically, or NOTE -> WCANTO -> CANTO via LayerZero. All routes require Canto block production and a live bridge; **no live route exists at check**.
- Fixed bridge fees + L1 gas (~$0.50-$2.00 historically) would still leave the optimized ~$18.36 max positive if the chain and bridge were live, but **no bridge quote can be obtained while halted** (UNVERIFIED/live quote unavailable). Small basic 14.2 NOTE (~$14.21) path also remains positive after ~$1 bridge cost if live.
- Fallback: CEX CANTO/NOTE listing not verified; none usable now.
- Net repatriated value today: **$0** (no blocks, no bridge settlement).
