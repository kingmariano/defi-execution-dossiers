# EX-232 exit liquidity, bridges and repatriation (fresh 2026-12-30)

## Exit liquidity (fresh)
- Fresh token prices from DefiLlama coins API (raw in `live_fresh_reads.json.fresh_prices`): ETH $1539.12, BTC $48,235, HEMI $0.002049, METIS $1.6959, BERA $0.06614, FLR $0.003727, WPLS $4.8967e-6, stablecoins ~$0.999.
- Nominal gross across 10 chains $2.8059; exit-adjusted gross $2.1770; on-chain gas $0.1373; net exit-adjusted $2.0397 (optimal skip Linea → $2.1193). Nominal upper bound skipping Linea $2.7482. All < $5 GO floor.
- Flare: nominal $0.8103, but allowlisted UniswapV2Router02 0x4a1E5A90… `getAmountsOut` at block 77987466 for USDC.e 0.139051 returns 31.86004857311844559 WFLR ($0.1189); dossier pin total quote 48.600413160306505598 WFLR = $0.1814 (fresh WETH/USDT getAmountsOut timed out on public RPC; UNVERIFIED fresh). Exit value is ~78% below nominal.
- PulseChain: native 1100 PLS ($0.0054) + DAI 0.5243 ($0.00073 at $0.001392/DAI, PulseChain DAI mark) — DEX exit dust.
- Polygon zkEVM: head frozen at block 33391890 (timestamp 2026-07-03); ATF/stMATIC balances static; ATF fresh price unavailable (dossier mark $0.0504 → $0.1295 nominal, UNVERIFIED; even treating ATF=$0 total stays ~$2.0).
- Other chains are major assets (USDC/USDT/WETH/WBTC/sETHFI/m.USDT) with observable markets; for tiny lots we assume par/DefiLlama mark as an upper bound on exit.

## ETH treasury routes (route names; fees are fixed/structural blockers)
| Chain | ETH → chain | chain → ETH | Blocker vs gross |
|---|---|---|---|
| Hemi 43111 | Hemi canonical bridge (bridge.hemi.network) ETH; fallback Relay/LiFi/CEX; ~minutes | Hemi bridge withdrawal + claim; fallback swap to USDC/ETH + Relay | Bridge/withdraw gas/fixed fee order ≥$0.50; gross $0.98 (only chain that could theoretically pay one-way, but total still <$5 and gas-token funding + exit swap costs) |
| Metis 1088 | Metis Andromeda canonical bridge (bridge.metis.io), ETH/METIS; fallback Relay/Stargate | canonical withdrawal + L1 claim; fallback swap WETH via Relay | Fixed bridge/claim > gross $0.287 |
| Scroll 534352 | Scroll native bridge (scroll.io/bridge), ETH; fallback Across/Relay | Scroll bridge withdrawal (finalization delay) + L1 claim | Fixed/claim > gross $0.057 |
| Manta 169 | Manta Pacific bridge (bridge.manta.network), ETH; fallback Relay/Stargate | bridge withdrawal + claim | > gross $0.212 |
| Taiko 167000 | Taiko official bridge (bridge.taiko.xyz), ETH; fallback Relay | Taiko bridge + L1 claim | > gross $0.176 |
| Linea 59144 | Linea official bridge (bridge.linea.build), ETH; fallback Relay/Across | Linea bridge finalization + L1 claim | Gas alone $0.115 > gross $0.035 (net negative) |
| Berachain 80094 | Berachain bridge/beacon deposit (hub.berachain.com), BERA/ETH; fallback Relay/Stargate | bridge withdrawal + claim | > gross $0.039 |
| Flare 14 | No proven native ETH bridge; use LayerZero/Stargate or CEX deposit/withdraw (UNVERIFIED exact contract) | swap WFLR→USDC/ETH then CEX/Stargate | > DEX exit $0.181 |
| PulseChain 369 | PulseChain Bridge (bridge.pulsechain.com) ETH→PLS; fallback CEX/Relay | PulseChain bridge claim (validator quorum) or CEX | > gross $0.006 |
| Polygon zkEVM 1101 | Polygon zkEVM bridge (portal.polygon.technology), ETH; chain halted since 2026-07-03 | withdrawal claim on L1 | > gross $0.208; chain frozen |

- Gas-token acquisition: bridge native ETH (or chain gas token) from Ethereum per chain; amounts needed are tiny ($0.0000006–$0.115), but each bridge/CEX funding leg has fixed L1 gas/fee ≥ ~$0.50–$2, exceeding every chain's gross except Hemi and exceeding total $2.18. If a wallet already holds gas dust on each chain, avoid funding cost, but total pre-bridge net still only $2.12 — below $5 floor.
- Repatriation: swap each token to ETH/USDC on chain, bridge back; canonical L1 claim gas + swap slippage > each chain gross; many bridges/aggregators enforce minimum amounts >$1 and would return AMOUNT_TOO_LOW for $0.006–$0.98. CEX fixed withdrawal/deposit fees >$1. Net ETH-treasury realizable value ≈ **$0** (negative if bridge/claim gas is counted).
