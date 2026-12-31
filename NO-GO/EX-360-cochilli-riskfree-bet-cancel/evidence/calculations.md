# EX-360 calculations (pin Base 77062031, ETH/USD $1539.0018)

- Game old TOSHI balance: 64,219,736.9 TOSHI; new TOSHI 64,219,736.0 stranded (no transfer path).
- Drain schedule: 18 max pairs (5M+5M, +3.5M each) + 2 min pairs (0.7M+0.7M, +0.49M each) = 63.98M TOSHI gain; dust 239,736.9 TOSHI (<minBet round).
- Buy 10M TOSHI quote: 0.000108829720818 WETH = $0.1675; buy 1.4M = 0.000015109457695 WETH = $0.0233.
- Exit simulation selling 73.9758M TOSHI across 8 pools: 0.000771819763386 WETH = $1.1878; selling 64.2197369M conservatively: 0.000670015572976 WETH = $1.0312.
- Net before gas = 0.000771819763386 - 0.000108829720818 = 0.000662990042568 WETH = $1.0203.
- Gas: measured EVM per max round 586,329 + ~94k intrinsic/calldata = 680329 gas; 18 max + 2 min = 13572458 gas; at 6,000,000 wei (0.006 gwei) = 0.000081434748000 ETH = $0.1253. L1 data fee sample 486,688,162 wei/tx; 80 tx estimate 0.000000038935053 ETH = $0.0001. Total gas/L1 ~$0.1254.
- Max net after all costs = $0.8950 (< $5 hard cap because 64.2M TOSHI spot value only ~$1.07 and pools exit <$1.04).
- First max round: sale ~0.000140143585422 WETH - buy 0.000108829720818 WETH = 0.000031313864604 WETH; minus one-round gas $0.0063 = $0.0419.
- Min capital on Base (1.4M min pair + one round gas): $0.0295; from ETH treasury add L1 bridge gas $0.0797 = $0.1093, fits $500.
- Cumulative curve vs $5: never reaches $5; theoretical max token value 64.2M*$1.673e-8=$1.074 (DexScreener) and fork exit total $1.03; net max $0.89. Break-even on gas reached in first max round; $5 unreachable at any number/time of loops.
