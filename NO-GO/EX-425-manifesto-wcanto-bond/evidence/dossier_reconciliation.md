# EX-425 — dossier vs live state reconciliation

Pin: dossier block **21975909**; live `eth_blockNumber` still **21975909** (hash `0x74c6a8fa...`, timestamp 1786373424 / 2026-08-10T14:50:24Z). Canto has produced no blocks since.

| Claim | Dossier | Live at pin | Difference / note |
|---|---|---|---|
| WCANTO address | `0x826551890Dc65655aAceca109aB11AbDbD7a07B` (39 hex chars in dossier text) | `0x826551890Dc65655a0Aceca109aB11AbDbD7a07B` (verified bond.principle(), symbol WCANTO, decimals 18) | dossier typo dropped a `0`; PoC contract used the correct 40-char address |
| MNF totalSupply | 20,552,951,138,248 raw | 20552951138248 | match |
| Treasury totalReserves / excessReserves | 72,022,719,821,921 / 51,469,768,683,673 raw | same | match |
| Bond available / terms | true; control=5, minimumPrice=271740, controlVariable=1000, fee=10000, maxDebt=1e24, vestingTerm=259200 | available=1; terms decoded exactly 5, 271740, 1000, 10000, 1e24, 259200 | match |
| bondPrice / assetPrice / bondPriceInUSD | 271,740 / 73,599,700 / 19.999982478e18 | 271740 / 73599700 / 19999982478000000000 | match |
| Deposit payout for 200 WCANTO | 7,359,976,448 raw MNF | fork deposit return 7359976448; totalSupply +14,719,952,896 raw | match |
| 400 WCANTO acquisition cost | 0.517852868769322080 NOTE (linear spot) | live NOTE/WCANTO swap costs 1.073251267210254321 NOTE | dossier understated cost by ~2.07x because 400 WCANTO is 51.6% of the 775.13 WCANTO pool; corrected one-pool net 14.197633748 NOTE, not 14.753032 |
| NOTE/WCANTO pair | 1.003513798064756787 / 775.134296696749718849 | same | match |
| NOTE/MNF pair | 27.064185816156962593 / 5.666863499 | 27064185816156962593 / 5666863499 | match |
| NOTE/USDC pair | 1,149.267426704960457958 / 1,150.361177 | same | match |
| Staking | MNF 632,306,529,675; sMNF circ 535,616,632,398; available; epoch 14; distribute 29,019,961,036; endTime 1,686,192,029; warmup 2 | exact match | match |
| JIT result | profit 578,929,487 raw MNF / 2,495,765,703,821,262,558 raw NOTE | fork test exact match | match |
| Canto halt | halted at block 21975909 | still halted 143 days later; block 21975910 null; explorer/DefiLlama deprecated | blocker persists |
| Max extraction | ~27 NOTE pool cap; only one deposit demonstrated 14.75 NOTE | optimizer over all verified WCANTO pools + JIT gives 18.34 NOTE net if live; pool cap 27.06 NOTE | max corrected; now $0 while halted |

No claim that changes the bug existence failed; the only dossier errors are the WCANTO address typo and the linear price-impact-free acquisition cost.
