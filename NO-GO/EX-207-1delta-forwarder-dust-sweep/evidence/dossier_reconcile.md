# EX-207 dossier vs fresh live reconciliation (2026-12-24T21:56:18Z)

| Item | Dossier | Fresh live observation | Difference |
|---|---|---|---|
| Taiko pin | block 15,720,602 | block **15,752,276**, hash `0xb00065c41c0da5c4e9050e03bf97d80ec0ba0c47ce39d4e4076850a057be80dc`, ts 2026-12-24T21:56:17Z | +31,674 blocks; all balances/code unchanged |
| Mantle pin | block 104,977,816 | block **105,009,533**, hash `0x69c02e0bfb3e53076c9175f2b542b3870ca252e2e0ac037eaaf10c74ffe90fbe`, ts 2026-12-24T21:56:18Z | +31,717 blocks; all balances/code unchanged |
| Old forwarder code | 4,237 bytes, keccak `fe64aeac...94f4` | same 4,237 bytes and keccak on Taiko, Mantle, Ethereum, OP, Arbitrum, Polygon | match |
| New forwarder code | 6,548 bytes, keccak `7cd800da...401e` | same 6,548 bytes and keccak on all checked chains | match |
| Selector `0x6a0c90ff` / access control | present, public, no ACL | present; `eth_call` sweep succeeds on both chains; `0xdeadbeef` reverts | match |
| Taiko balances | USDC 173,915; WETH 42,188,298,021,007; M-BTC 17,724,832,930,207 | identical at 15,752,276 | match |
| Mantle old balances | 0.4 MNT; USDT 107,075 | identical at 105,009,533 | match |
| Mantle new balances | WETH 11,504,752,344,717; cmETH 4,529,655,789,133; sUSDe 1,311,851,559,205,904 | identical at 105,009,533 | match |
| M-BTC price | $47,124.10 (DefiLlama ~04:20 UTC) | DefiLlama **$66,112.81**; live iZiSwap pool price **$29,185.02**, reserve $827.89, 24h volume $0 | dossier mark stale; both still <$5 total |
| Taiko gross | $1.073710 | $0.756461 conservative (pool M-BTC) / $1.411000 at current DefiLlama mark | -$0.317 / +$0.337 |
| Mantle gross | old $0.183729 + new $0.026793 = $0.210522 | old $0.186420 + new $0.027127 = $0.213547 | +$0.0030 price drift |
| Total gross | $1.284232 | **$0.970008 conservative** / **$1.624546 at DefiLlama mark** | -$0.314 / +$0.340 |
| Gas | Taiko $0.030255 (137,244 est); Mantle $0.002175 (226,677 est) | Taiko fork 139,337 gas = $0.031058; Mantle fork 71,732+170,138=241,870 gas = $0.002400; Mantle L1 fee 23,680,912,699 wei ≈ $0.000005-0.000037; total $0.033495 | small increase; L1 fee omitted by dossier |
| Net after gas | $1.25180 | **$0.936512 conservative** / **$1.591051 mark** / $0.419212 excluding M-BTC | -$0.315 conservative / +$0.339 mark |
| All-in from ETH treasury | not computed | ~$0.7565 conservative / ~$1.411 mark after ~$0.18 canonical bridge estimate; Mantle exit locks ~7 days | dossier omitted bridge funding/repatriation and Mantle lock |
| Siblings | old on 29 chains, new on 46; OP ~$0.0018, Arbitrum 5 base WBTC, Polygon FishW | fresh verified: OP 1,161,725,732,871 wei; Arbitrum new 5 WBTC base units; Polygon old 1,000,000 FishW raw; Ethereum both zero; other chains UNVERIFIED fresh | match for rechecked chains; negligible value |
| Verdict | EXTRACTABLE / positive net | **NO-GO**: max on-chain net $0.9365 < $5 floor, one-shot, all-in ~$0.756; dossier promoted dust under old positive-net rule | execution brief mandates NO-GO when profit < $5 and no trivial loop |
