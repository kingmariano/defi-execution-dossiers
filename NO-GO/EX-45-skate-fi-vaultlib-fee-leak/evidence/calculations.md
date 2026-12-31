# EX-45 calculations (pinned Mantle block 104884369)

Prices (DefiLlama coins API, 2026-12-22): USDT $0.99897, MNT/WMNT $0.1915, ETH $1486.06.

## Live vault state (block 104884369)
- totalSupply = 18,779,244,839 shares
- getUnderlyingBalances = 10,031,104 USDT units (10.031104 USDT) + 146,848,141,073,480,852,269 WMNT wei (146.848141073480852269 WMNT) = **$38.14219097845159**
- getCurrentFees (net of 10% perf fee) = 660,337 USDT units + 1,204,111,740,905,610,563 WMNT wei = **$0.8902442512734244**
- performanceFee = 1000 bps (10%), managingFee = 0, paused = false
- Gross fees reconstructed: X = 733,707 units (perf 73,370); Y = 1,337,901,934,339,567,292 wei (perf 133,790,193,433,956,729)
- Leak at fraction f = f * perfFee/10000 * grossFee. At f = 1/2 (enmint mult=1): 36,685 X units + 66,895,096,716,978,363 Y wei = **$0.049457625471301356** gross (fork-verified).
- Absolute cap as f->1: **$0.09891525094260271** gross (fork at mult=1000 says $0.0988157).

## Fork-verified economics of the broadcast package
Package = deploy SkateFeeLeakExecutor (740,526 gas) + 2 approvals (99,090 gas) + execute atomic mint+burn (720,084 gas) = **1,559,700 gas**.
At Mantle gas price 50,001,000,000 wei: 0.0779814 MNT = **$0.01493442618255** gas (MNT $0.1915).

| mult | capital USD | profit X units | profit Y wei | gross USD | gas USD | net on Mantle USD |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 38.14 | 36,685 | 66,895,096,716,978,363 | 0.049458 | 0.014934 | **0.034523** |
| 2 | 76.28 | 48,913 (dossier) | 89,193,462,289,304,480 | 0.065943 | 0.014934 | 0.051009 |
| 5 | 190.71 | ~61,141 | ~111,491,827,861,630,608 | ~0.082429 | 0.014934 | ~0.067494 |
| 12 | 457.71 | 67,726 | 123,498,631,699,235,607 | 0.091306 | 0.014934 | **0.076372** |
| 1000 (f->1 test, ~$38k) | 38,142 | 73,296 | 133,656,518,234,819,976 | 0.098816 | 0.014934 | 0.083882 |

`mult` = mintAmount / existing totalSupply. f = mult/(1+mult). With $500 capital, max m ~13 (capital $495.85, profit ~$0.0919 gross, $0.0769 net); m=12 is the safe broadcast setting (capital $457.71, leaves buffer for rounding/fees). **No setting reaches $5.**

## Sibling max leak (current accrued fees, f->1, net of no gas; 2026-12-22 snapshot)
Target Mantle 0x9cb6: $0.0989
zkFair 0xe579: $0.0782 (net fees $0.7037)
Ethereum 0xdb30: $0.0500 (net fees $0.4496)
Ethereum 0x97e4: $0.0243 (net fees $0.2191)
Mantle 0x4e8e: $0.0192; Mantle 0xc7c0: $0.0089; Scroll 0xa7a4: $0.0080; Mantle 0xe441: $0.0052; Mantle 0xfe4e: $0.0019; Arbitrum 0x9e62 family: $0 current fees; Zeta 0xd621 unpriced token fees (not included).
**Total across priced live siblings + target = $0.29453 at f->1 with unlimited capital** (excluding target $0.19561). Below $5 threshold even before gas/bridges.

## Bridge / funding arithmetic
- ETH -> Mantle (Relay/LiFi quote, 0.03 ETH ≈ $44.59 -> 0.2312 WMNT): LiFi fixed fee $0.1115 + Relay gas/service $0.1170 = **$0.2285**, L1 gas $0.0714, duration 4 s. For 0.35 ETH (~$520): Squid fee $1.3272 + gas $0.0664, duration 105 s.
- Canonical L1StandardBridge (0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012) deposit: L1 gas only (~$0.06 at 0.087 gwei current base fee for ~700k gas; L2 execution gas ~$0.007), minutes; L2->L1 canonical withdrawal 12 h (docs) + prove/finalize L1 gas; fallback 7-day if ZK pipeline unavailable.
- Mantle -> ETH (LayerSwap/LiFi quote 0.10 USDT): fee $0.0412 + gas $0.0026, 25 s. For the $0.076-$0.09 profit, fixed/percentage fees and L1 gas consume essentially all or more than the profit.
- Net from an Ethereum treasury: one-way funding alone ($0.23 on $44, $1.33 on $520) is > 3-30x the maximum exploit profit ($0.099). All-in net is **negative** (-$1.4 to -$2+ at $500-scale, -$0.25+ at minimum $38 scale) before any return bridge.
