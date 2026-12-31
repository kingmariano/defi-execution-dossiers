# EX-70 sibling / duplicate table (live at Arbitrum pin 535522070)

All 53 vulnerable non-AI `closePool(uint256)` pools (1 live + 52 ended). Bond values are fork-measured; "fee 0.3%" nominal on allFunds; **all 53 owners are voters** (dispute-capable).

| Pool | State | Version/facet | baseToken | allFunds | bond (measured) | 0.3% fee gross | Owner voter? |
|---|---|---|---|---|---:|---:|---|
| 0x0000ee…86f6f | live (end 2029) | v1 current 0x11525 | USDT | 10.000000 USDT | 10 USDT | early-close profit 4.458062 USDT (with 3 USDT votes) | yes (10M×3) |
| 0x729bf9…d2c7 | ended | v1 current | USDT | 397.649998 USDT | 10 USDT | 1.192948 USDT | yes |
| 0x5969e2…2251 | ended | v2 earlier2 | USDT | 198.000000 USDT | 100 USDT | 0.594000 USDT | yes |
| 0xa7e262…25d0 | ended | v1 current | USDT | 50.000000 USDT | 10 USDT | 0.150000 USDT | yes |
| 0x55f6f5…5bd5 | ended | v1 current | USDT | 9.000000 USDT | 10 USDT | 0.027000 USDT | yes |
| 0x403823…fbc6 / 0x748458…8914 / 0x37fcb3…aa32 / 0x02d233…ae43 | ended (4) | v1 current | USDT | 10.000000 USDT each | 10 USDT each | 0.030000 USDT each | yes |
| 0x64c78a…4f98 | ended | v1 earlier | USDT | 9.000000 USDT | 20 USDT | measured 0 fee to proposer (delta = bond only) | yes |
| 35 v2-earlier USDT pools (0x9ed1…, 0x54e1…, …) | ended | v2 earlier 0x61b09/0x17182 | USDT | mostly 10 USDT (total 358.19 USDT) | 100 USDT each | ~0.03 USDT each (total 1.0746 USDT) | yes |
| 0x373294…df66 | ended | v2 earlier2 | RAIN | 864,148.4064 RAIN | 56,202.0775 RAIN (~$93.4) | 2,592.4452 RAIN (~$4.31 gross / $2.68 net DEX) | yes |
| 0xa6fd82…a5a6 | ended | v2 earlier2 | RAIN | 181,592.3820 RAIN | 56,202.0775 RAIN (~$93.4) | 544.7771 RAIN (~$0.90 gross) | yes |
| 0x3b8aab…3360 | ended | v2 earlier | RAIN | 6,869.6882 RAIN | 56,202.0775 RAIN | 20.6091 RAIN (~$0.034) | yes |
| 0x73c9d1…3824 / 0xdfb503…58d4 / 0x4f3632…989b | ended (3) | v1 current | RAIN | 1,321 / 28 / 24 RAIN | 5,973.8593 RAIN each | 3.963 / 0.084 / 0.072 RAIN | yes |
| 0x10ef16…f044 | ended | v2 current | dust 0x0077… | 99 raw | dust/unusable | ~0 | yes |

**Duplicate/overlap check:** `pocs/INDEX.csv`, `extractables/`, and existing reports contain only EX-70 for Rain. No other EX targets Rain/Rain pools; EX-19 (SHPRD), EX-64 (LIFT), EX-65 (Koala), EX-66 (Aperture) are unrelated protocols/chains. No sibling factory beyond listed v1/v2 pools (totalPools unchanged 2,471 + 381 = 2,852). No zero-voter pool exists (all 53 owners are voters).
