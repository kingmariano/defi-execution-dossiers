# EX-210 calculations (Base pin 74760000, ETH/USD $1533.35 Chainlink)

- Gas: Base block baseFee 5,000,000 wei + observed RPC eth_gasPrice 6,000,000 wei = 0.006 gwei; USD per gas = 6e6/1e18*1533.35 = $9.2001e-9.
- Fresh holdings: BebopSettlement 0xbbbb... has MUSE 208.7, NATO 11, SANTA 50, USDC 1 raw, WETH 0, native 0.
  JamSettlement 0xbeb0... has MUSE 447.96, NATO 31, WETH 0, native 0.
- MUSE exit: only Dexscreener Aerodrome pair 0x572e... held 95,000,617,427,507,040,336,339,814,554 wei MUSE at block 74600000 but only 1,993 wei MUSE and 1,194 raw USDC at block 74760000; liquidity() = 0. Realizable MUSE value = $0.
- Priced-token gross upper bound (excluding drained MUSE): Bebop $0.0308026 + Jam $0.0354289 = $0.0662315. Including stale MUSE mark: +$0.008655 = $0.074886. Both << $5.
- Optimized liquidation subset (tokens worth more than ~$0.0028 sweep+swap gas):
  - Bebop top 5 (SANTA, PEPE, SXC, WCOR, NATO): $0.0286088; 5 sweeps x 100k + 5 swaps x 200k = 1.5M gas.
  - Jam top 6 (NATO, SXC, PEPE, MIRROR, AEON, TRUMP): $0.0263061; one 6-token settle ~325k + 6 swaps x 200k = 1.525M gas.
  - Gross $0.0549149; gas 3.025M x $9.2001e-9 = $0.0278303; L1 data fee ~$0.000057; Base net = $0.0270276.
- Bridge round trip (Relay live quotes): ETH L1 -> Base 0.0001 ETH ($0.153009) -> 0.0000866819 ETH ($0.132631), loss $0.020378; Base -> ETH 0.00015 ETH ($0.229514) -> 0.0001309058 ETH ($0.200298), loss $0.029216. Round-trip loss $0.049594.
- All-in from ETH treasury: $0.0270276 - $0.049594 = -$0.022566. If already funded on Base, max net ~$0.02703.
- Min capital: Base gas $0.02783 + funding fee ~$0.020378 = $0.04821 (principal $0).
- Flashloan: required asset none ($0 capital). Aave aWETH liquidity 0x3f9b855a3d8a80f0f79 wei; Balancer Vault 21,238,274,913,136,012,703 wei WETH; Uniswap V3 WETH/USDC pool 2,489,054,341,919,109,359,342 wei WETH; no flashloan needed. MUSE/NATO are not Aave Base reserves.
