# EX-432 dossier reconciliation — Warp Earth Test7 (t7), Polygon

Primary source: `extractables/conditional/EX-432-warp-t7-stale-excess-rebase.md`.
Fresh pin: **block 99980754**, hash `0xe676bd476f6038d3221701ceb918360308c3337053bcbf3e72ce1007a1f4fdb6`,
timestamp `1798676667` = **2026-12-31T00:24:27Z** (`fresh_state.json`, `live_checks.py`).
Dossier pin: **block 99975560**, timestamp `1798668876` = 2026-12-30T22:14:36Z.
Re-read at block 99981512 (2026-12-31T00:43:24Z): identical vulnerable state (`state_recheck.json`).

## Live-verified state vs dossier

| Item | Dossier at 99975560 | Live at 99980754 | Match / difference |
|---|---|---|---|
| chain / chainId | Polygon 137 | Polygon 137 (`eth_chainId=0x89`) | match |
| t7 proxy | 0x74F2FdE0…D2141e | same, code 2141 B, sha256 `f493237b…cfcb`, impl slot = `0x60e2dd…7337`, admin `0xee06b8…329c` | match |
| t7 totalSupply | 614,972,919,440 raw | 614,972,919,440 | match (no one exploited yet) |
| Treasury proxy | 0x278a9818…4C0E | same, impl `0xd35beccd…4018f`, admin `0xee06…` | match |
| Treasury totalReserves | 661,203,850,007 | 661,203,850,007 | match |
| Treasury excessReserves | 46,230,930,567 | 46,230,930,567 | match |
| Treasury DAI balance | 10.17 DAI | 10,170,000,000,000,000,000 raw = 10.17 DAI | match (miMATIC not re-read; irrelevant to mint path) |
| Distributor proxy | 0xE9adfB86…F3d1 | same, impl `0x8ffcd9…432e` | match |
| Distributor nextRewardAt(1) / recipients | rates 1750/750/3000/3000 | nextRewardAt(1)=614,972; nextRewardFor(A/B/C/D)=1,076,202,609 / 461,229,689 / 1,844,918,758 / 1,844,918,758 (exact 1750/750/3000/3000 × 614,972 rounding) | match, live-derived |
| Staking pool C | 0x196c3dde…123a | same, impl `0x05cc552f…808f`, paused=false, owner=deployer 0x9AfC2B…D983, t7 balance 2,526,365,882 | match |
| sWARP C | 0xdE189130…4b05 | same, totalSupply 28,107,700,824,323,569 raw | match |
| t7/DAI Sushi pair | 0x33CE2f37…A6c1; 16,890,980,373 t7 / 10,339,504,370,826,661,345 DAI | same token0=t7, token1=DAI; reserves exact same | match |
| Planets / Marketplace / PartsSeller | 0x11066d…aedB / 0xa7349c…5309 / 0x67b6f0…a8e8 | same; impls live-verified; paused=false | match |
| Marketplace listings | ship 28 listed at 0.25 DAI (4 ships) | numberOfListedShips=4; getShips(0,4) decodes ships 8@1 DAI, 7@1 DAI, 5@0.5 DAI, 28@0.25 DAI | match |
| Ship 28 initial dock | Earth (planet 0), fuel 0 | getDockedInfo(28)=(0,0,0) (default planet 0) | match |
| Main Warp protocol | dead, rates 0 | main distributor nextRewardFor(main staking 0xA828)=0; distribute() reverts; main staking rebase() mints 0; WARP supply 8,010,456,503,449 unchanged; main treasury excess 2,024,536,438,722,066 but unmintable | match, independently re-proved |
| Alternate treasury 0x867537… | excess underflow / gated | excessReserves() reverts arithmetic underflow | match |

## Dossier errors / corrections

1. **Travel wait is not 1 hour with the dossier/PoC fuel purchase.**
   Dossier says "buy ship 28 (0.25 DAI), fuel, 1-hour travelTo planet 2" and prices fuel at
   `0.0001 DAI` (`buyPart(1e14,DAI,3)` → 1000 fuel units). Live/fork measured
   `getDockedInfo(28).arrival - block.timestamp` after that exact setup is **36,000 seconds
   (10 hours)**, because travel time is `(250*86400*2)/1000/1.2 = 36,000s` for engine
   integrity 1000. `minTravelTime=3600` is only a floor, not the resulting duration.
   Correction in this package: buy 10 cheapest FUEL parts (`10 × 0.0001 DAI = 0.001 DAI`),
   inject all 10,000 fuel units (`fuelUp` per part), which yields exactly **3,600 s (1 hour)**
   travel (`fork_poc.log`: partsBought=10, fuelAdded=10000, travelWaitSec=3600). Setup cost is
   **0.251 DAI**, not 0.2501 DAI. (A single 0.05 DAI part can also give 13,000 fuel, but costs
   ~50× more; 10 cheap parts is cheaper on gas+DAI.)

2. **Dossier headline profit is low by 0.0144 DAI before gas, and omitted costs.**
   Dossier: net 6.885152555652973835 DAI after 0.2501 setup (gross pair drain
   7.135252555652973835 DAI), using borrow x=16 t7. Optimized live flash-borrow is
   **x=16.88 t7** (99.94% of pair reserve): fork test drains **7.150529248625628018 DAI**,
   minting 45,839,785,683 raw t7 and leaving excess 392,044,884 raw t7; net before gas
   **6.899529248625628018 DAI** after the 0.251 DAI setup. This is +0.01438 DAI vs dossier.

3. **Dossier gas/net USD understated.**
   Dossier counts 7,708,293 gas at 250 gwei (`1.92707325 POL ≈ $0.1105`), then says net ≈
   $6.775. Fresh measured package gas: deploy+DAI-fund+setup 6,234,764; attackAndSell
   5,547,260; DEX wrap/swap gas ≈400,000; total **≈12,182,024 gas**. At live pin
   `eth_gasPrice=280 gwei` (base 250 + 30 priority) = **3.41097 POL ≈ $0.1966**. Target-chain
   net after gas = **$6.7030**. Dossier also ignored the 0.35M extra gas from a 10-part
   1-hour setup and the exit/funding bridge costs.
   Full ETH-treasury round trip (LiFi Relay 0.001 ETH→POL, QuickSwap POL→DAI, exploit,
   QuickSwap leftover POL→DAI, LiFi Relay DAI→Ethereum): estimates **≈$6.35 net** after
   ~$0.194 funding bridge+L1 gas and ~1.72% exit bridge fee (see `economics_calc.json`).

4. **Dossier price / asset claims otherwise consistent.** DAI live $1.00002; POL live
   $0.05765 (DefiLlama; CoinGecko $0.057915); ETH $1614.11 (LiFi quote). All addresses and
   code versions unchanged. The dossier's 45.84 t7 supply delta is confirmed exactly
   (`660,812,705,123 - 614,972,919,440 = 45,839,785,683`).

## Still-live proof

`fork_poc.log` (Foundry, fresh pin 99980754): `test_Exploit_T7_Rebase` PASS, gas 10,806,377;
profit vs 1 DAI modeled capital = 6.899529248625628018 DAI; pair DAI drained
7.150529248625628018; `test_Control_NoPlanetStakeReverts` PASS. At block 99981512 the state
remained identical, so no copycat executed first as of 2026-12-31T00:43Z.
