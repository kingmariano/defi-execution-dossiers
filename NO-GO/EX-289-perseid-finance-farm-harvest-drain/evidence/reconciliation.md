# EX-289 dossier vs fresh live state reconciliation

| Item | Dossier (block 37304000, 2026-12-28T05:05:38Z) | Fresh live (block 37384070, 2026-12-30T01:35:15Z) | Difference |
|---|---|---|---|
| Chain / pin | Scroll 534352 / 37304000 | Scroll 534352 / 37384070 | +80,070 blocks; same chain |
| `pocs/INDEX.csv` chain | says **BSC** | live farm code on Scroll (2227 B); BSC `0xC692...` code = 0 | **INDEX metadata error; chain is Scroll** |
| Farm proxy codehash | 0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e | same | unchanged |
| Farm impl codehash | 0x1f5ec69ecb33afbaf53c97313923e8cbd9672f08e9b6cba8a0fd3c21b4c7ba19 | same | unchanged |
| EIP-1967 impl slot | 0x55fc34... | 0x55fc34... | unchanged |
| PED codehash | 0x3b03e14832b8f09c6b2288b82eccf18269146e398e85713bc2b6331f6855d3aa | same | unchanged |
| Farm PED balance | 18,480,744.311445967855686808 | 18,480,744.311445967855686808 | unchanged |
| Staker amount/rewardDebt | 896,381.299124309029192989 / 6,324,111.880639282821553116 | same | unchanged |
| Pending first call | 92,300.103446639784131891 | 92,300.103446639784131891 | unchanged |
| tokenPerBlock / pools | 0 / 8 | 0 / 8 | unchanged |
| iZi pool PED/USDT | 9,959,121.466 PED / 4.817651 USDT | 9,959,121.466009116056447461 PED / 4.817651 USDT | unchanged |
| iZi state liquidity/liquidityX | 0 / 0 | 0 / 0 (raw state words 6,7 = 0) | unchanged |
| Payout recipient | dossier says permissionless harvest(1,staker) drains to staker; precondition requires staker control | confirmed: **caller receives 0; to=staker receives**; fresh deposit/withdraw revert | **headline "permissionless drain" is attacker-inaccessible; NO-GO blocker** |
| Realizable USD | dossier notes only ~4.82 USDT in pool | confirmed max gross 4.817651 USDT; <$5 before gas/bridge | unchanged; decisive second blocker |
| Gas | ~0.43M + L1 data fee | first harvest 91,590; 5 calls ≤460k L2 + 751k gwei L1 ≈ $0.0012 | consistent |
