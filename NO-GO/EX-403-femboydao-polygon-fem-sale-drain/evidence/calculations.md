# EX-403 calculations (pinned Polygon block 99933180; ETH block 26740880)

- POL/USD from QuickSwap WPOL/USDC.e pair `0xcd353f79...e858`: reserves 630,661.079516579986207309 WPOL / 33,910.024558 USDC.e = **$0.053769014/POL**.
- ETH/USD Chainlink `0x5f4eC3Df...8419`: 1541.64000000 USD.
- Gross treasury: 1.2 POL = **$0.06452282**.
- Gas: measured call gas 956,726 across 12 calls + 12x21,000 intrinsic 252,000 + ~30,000 calldata = 1,238,726 gas. Pinned gas price 276,000,100,203 wei -> 0.341888500 POL = **$0.01838301**. (Dry-run at 280 gwei gives ~0.3468 POL; still dust.)
- Net after gas pre-bridge: 1.2 - 0.3418885 = 0.8581115 POL = **$0.04613981**.
- Bridge (Relay live): ETH->Polygon 0.001 ETH ($1.54164) -> 27.933289224 POL, impact **-$0.033953**; Polygon->ETH 1 POL -> 0.000017005306647 ETH, impact **-$0.027687 (-51.32%)**. Roundtrip impact **$0.06164**.
- All-in net: $0.06452282 - $0.01838301 - $0.033953 - $0.027687 = **-$0.01550**. Realizable all-in max = $0.
- Minimum on-chain capital (default deposit): 0.051 POL deposit + 0.3418885 POL gas = 0.3928885 POL = **$0.021125**. Whale-proof deposit 1.21 POL -> 1.5519 POL = $0.08344.
- Timing: votingDelay 1 block; votingPeriod 19,636 blocks; measured block time 380 blocks/570 s = 1.5 s/block -> 29,454 s (8.18 h); timelock 172,800 s (48 h); total 202,255.5 s = **2.3409 days**. T0=2026-12-30T05:30:00Z -> vote ends 2026-12-30T13:40:55.5Z, execute/maturity **2027-01-01T13:40:55.5Z**.
- Max all-in net = $0; expected net now = $0.
