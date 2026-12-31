# EX-280 calculations (pin PulseChain 28435178, 2026-12-30T01:37:45Z)

- WETH/WPLS pair `0x42Abd...1609`: 1 WETH = 309,732,188.11 WPLS, WETH = $1,536.60 => **1 WPLS = $0.0000049611**.
- Fork full-sequence net (all captured tokens sold to WPLS): **11,044,245.206531 WPLS = $54.79** before target gas & bridge.
- Broadcast dry-run net: **11,043,966.591128 PLS = $54.79** (matches fork within 0.003%; RHINO sweep buffer accounts for difference).
- Target gas: 53,011,340 gas x 633,850,597,560,465 wei = 33,601.27 PLS = **$0.1667**.
- Bridge/funding/repatriation: 0.018 ETH min = $27.66 (recoverable principal); L1 gas est $0.0459; funding swap 0.2% ~$0.0505; return swap 0.2% ~$0.1096; bridge out 0.3% ~$0.1643.
- Total overhead (target gas + bridge/swap/L1): **$0.5370**.
- **Expected net now = $54.25**; max pre-bridge fork net = **$54.79**.
- Minimum working capital: 5.05M WPLS (initial EMIT) + 2,000 PLS msg.value + 33,601 PLS gas = 5,085,601 PLS = **$25.23**. All-in upfront from Ethereum = 0.018 ETH bridge minimum ≈ $27.76 (well under $500).
- Unreachable stranded value: UFO `0x49eD` $4.83 (no EMISSIONS pool), RHPEPE $0.0099, VDO $0.0033, MOST $0.00065; excluded.
- Remaining Zap WPLS after sweep: 2,469.38 WPLS ($0.0123) not captured.
