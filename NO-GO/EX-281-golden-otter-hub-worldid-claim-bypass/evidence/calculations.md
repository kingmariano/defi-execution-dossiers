# EX-281 calculations (pin World Chain 39629520, 2026-12-30T01:37:59Z)

- BOTR/WLD pair `0x22181A...3E05`: reserves 14,517,761.7356 BOTR / 112.0184 WLD; WLD $0.2386 => **1 BOTR = $0.000001841** (Dexscreener $0.000001850).
- Claim mints exactly `1e18` BOTR per eligible sender; cooldown 86,400 s; global daily cap `20,000e18` BOTR. Fresh pin state: `dailyMinted=15e18` stale from day 20808; current day 20817 resets to 1e18 on first claim.
- Gas: World Chain `gasPrice=1,500,000 wei`; claim fresh `130,079` gas (first new-day claim measured `136,449` gas), 388-byte calldata `getL1Fee=905,227,438 wei`.
- Per-claim cost (fresh best case): L2 195,118,500,000 wei + L1 905,227,438 wei = 0.000000196024 ETH × $1542.79 = **$0.000302**; first claim **$0.000317**.
- Per-claim net at DEX price: **$-0.000301** (first claim $-0.000315); cost/revenue = **164.3× negative**.
- Daily cap 20,000 BOTR: revenue **$0.0368/day**, gas+L1 **$6.0485/day**, net **$-6.0116/day** (30 days $-180.35; 1 year $-2194.25). Never reaches +$5; cumulative monotonically negative.
- Break-even requires BOTR price **$0.000302** (164.3× current AMM price; at dossier marketplace rate $3.17e-06, still 95.4× negative). Gas break-even: L2 gas price <= **2,215 wei** at the current L1 fee (vs 1,500,000 wei live, 678× lower), or <= **9,174 wei** (164× lower) even if L1 fee were zero.
- Even with zero gas, selling enough BOTR into the only liquid pool to net $5 (constant-product, 0.3% fee) requires ~3.35M BOTR = **167.5 days at 20k/day cap**, and minting that many would cost ~$1,013 in gas at current rate. Selling one full reserve of BOTR (14.52M) maxes out at ~$13.34 while minting 14.52M BOTR costs ~$4,391 gas. No maturity date yields >=$5 net.
- Other BOTR pairs: BOTR/USDC quote raw 7,896 units (dust); BOTR/WETH WETH reserve 4,572,714,031 wei (~$0.00000705); other pairs uninitialized/no reserves.
