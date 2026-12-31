# EX-270 calculations (exact)

- Pin: Ethereum 26740262 (2026-12-30T02:53:23Z), fork test pin 26740453 (2026-12-30T03:31:47Z)
- ETH = $1539.3380 (DefiLlama 1798602896); gas price sample = 40287658 wei = 0.040287658 gwei
- All 2,706 tokens ever sent to collector scanned; 34 tokens with diff>0; priced mark total = **$0.182312** (Ethereum) + Base top-8 mark = **$0.247044** = $0.429357 combined (even if every mark were liquid).
- STRCx (only marginally liquid token): diff 1,298,072,091,814,627 raw = 0.001298072091814627 STRCx; Uniswap V2 getAmountsOut -> **57,133 raw USDC = $0.057133**; fork swap confirmed exact output.
- Gas: sweep tx 128,888 + approve 46,000 + swap 207,056 = **381,944 gas**; cost = 0.00001539 ETH = **$0.0237**
- Max net realizable (STRCx sweep+approve+swap to USDC on Ethereum) = $0.057133 - $0.0237 = **$0.0334**. ETH-only after USDC→WETH swap ~$0.0215.
- Every other token has value <=$0.0129 and costs ~$0.025–$0.038 to sweep+exit, so all other sweeps are net-negative; iDoge has no V2/V3 pair and realizable $0.
- Historical live exploit: tx 0x4cde... at block 26659371 swept 18,701.9704932 BASE; one-off; recent 25 incoming logs since Oct 20; last real inflow WETH 0.0225 on Dec 16 now tracked (diff 0).
