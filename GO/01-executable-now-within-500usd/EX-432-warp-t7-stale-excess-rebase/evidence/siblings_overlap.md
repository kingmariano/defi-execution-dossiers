# EX-432 siblings and overlap check

## Sibling / family scan (Polygon, fresh pin 99980754)

| Target | Chain / address | TVL / liquidity at pin | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|
| **t7 Treasury 0x278a… + pool C 0x196c… + t7/DAI pair 0x33CE… (primary)** | Polygon | excessReserves 46.230930567 t7; pair 10.339504 DAI / 16.89098 t7; pool C stake 2.526365 t7 | 7.150529 DAI pair drain; 6.899529 DAI net before gas; ~$6.70 target-chain / ~$6.35 full-cycle | **LIVE / GO** | fork_poc.log, fresh_state.json |
| t7 pool A 0x3CF1… (same Treasury/Distributor) | Polygon | 547.82571983 t7 staked (217× pool C), paused=false; rate 1750 | same excess budget; attacker share ~16.88/(564.7)=3% → <2 t7 rewards, uneconomic vs pool C; NOT an independent extra extraction | dead-end sibling, not additive | fresh_state.json (t7_balance_poolA, paused, distributor nextRewardFor) |
| t7 pool B 0xddea… (planet 1) | Polygon | 7.822444155 t7 staked, paused=false; rate 750 | same excess, smaller rate and larger stake than pool C; not additive | dead-end sibling | fresh_state.json |
| t7 pool D 0xe1f0… (planet 3) | Polygon | 4.650135722 t7 staked, paused=false; rate 3000 | same excess/rate, ~1.84× pool C stake → smaller share than pool C; shares same 46.2309 t7 budget (one-shot) | dead-end sibling | fresh_state.json |
| After pool C drain residual excess | t7 Treasury | 392,044,884 raw t7 = 0.3920 t7 | <0.4 t7; cannot repeat the same 7 DAI drain; one-shot cap | exhausted | fork_poc.log |
| Main Warp (WARP 0x3F46…, Treasury 0x64a9…, Staking 0xA828…, Distributor 0x0d69…) | Polygon | main Treasury excessReserves 2,024,536,438,722,066 raw WARP; main WARP/DAI pair 39.18 WARP/39.85 DAI | **0** — distributor nextRewardFor(main staking)=0, distribute() reverts, main staking rebase() mints 0 WARP (supply 8,010,456,503,449 unchanged) | dead protocol, no sibling | main_distributor_check.log, fresh_state.json |
| Alternate WarpTreasury 0x867537… | Polygon | excessReserves() reverts arithmetic underflow | 0 | dead/revert | fresh_state.json |
| Other deployer value contracts (56 non-t7 addresses in research address registry) | Polygon | no additional proof-of-value family found; Battlezone/MarketPlace/old pools admin/value scans from dossier; t7 pools above | 0 found | no additional permissionless path | research address registry; not re-audited line-by-line |
| Cross-chain Warp / t7 | other chains | deployer 0x9AfC… creations and DefiLlama Warp are Polygon-only per lineage registry; no bridge/OFT in t7 code | 0 | none found | address registry; `source` deployments all Polygon |

Sibling conclusion: the 46.2309 t7 stale excess is a single shared budget across t7 pools
A/B/C/D; pool C is the optimal capture because it has the smallest existing stake
(2.526 t7) yet a full 3000 rate, and our package drains 45.838 t7 (99.15%) of it in one tx.
No second independent treasury/asset has extractable stale excess. Total cap = one-shot
7.150529 DAI pair drain; no additive sibling.

## Duplicate / overlap check

- `pocs/INDEX.csv`: contains only EX-431 (WagmiDAO/Harmony) and EX-432 (Warp/Polygon) for
  these targets; no earlier dossier for Warp Earth Test7/t7 or the addresses
  `0x74F2FdE0…`, `0x278a9818…`, `0x196c3dde…`, `0x33CE2f37…`.
- All existing `execution-campaign/reports/EX-01…EX-416` `REPORT.md`/`verdict.json`:
  greps for `warpbond`, `Earth Test7`, `t7`, and the target addresses matched **none**.
  `EX-358-circlewarp-preseed-pair-migration-theft` is an unrelated Arc protocol named
  CircleWarp, not Warp/WarpFinance; no overlap.
- Pending Wave-4 siblings (EX-417…EX-435): none target Warp/Polygon t7 (EX-429 Reverse and
  EX-431 WagmiDAO are Harmony; EX-433 SoarPLS is PulseChain). No double-counting.
- This dossier is the only report covering t7; no duplicate GO.
