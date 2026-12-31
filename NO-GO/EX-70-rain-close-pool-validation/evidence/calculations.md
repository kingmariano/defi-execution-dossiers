# EX-70 Rain exact arithmetic (pinned Arbitrum block 535522070, ts 1797901879, ETH $1,477.86, RAIN $0.0016619)

## Live state
- 2,852 pools total (v1 factory 2,471 + v2 factory 381); 219 unfinalized pools.
- **53 vulnerable non-AI `closePool(uint256)` pools** (1 live + 52 ended), reproducing the dossier aggregate exactly at this pin: ended USDT balances 1,117,839,998 raw, ended RAIN balances 4,957,585.895925878418338602 RAIN, dust 100 raw. (Dossier's 4.96M RAIN figure is the pool **balance**, not `allFunds`; nominal 0.3% fee is on `allFunds`: ended USDT `1,071,839,998` raw, ended RAIN `1,053,983,476,616,001,374,884,582` wei.)
- **53/53 pool owners are voters** (`userVotes(option, owner) > 0`); e.g. 0x729b owner has 10M on each option; big RAIN owner holds 299,923 / 149,923 / 299,923 (of 299,923 / 894,313 / 299,923) votes; live pool owner has 10M on each option. Every one can call `openDispute()` during `endTime + DISPUTE_WINDOW` (7200 s) after `closePool`.

## Measured bonds (not dossier's uniform 10 USDT)
- v1 current USDT pools: **10 USDT** each (7 ended selected + live).
- v1 current RAIN pools: **5,973.859306789635797407 RAIN** (~$9.93).
- v1 earlier USDT 0x64c78a: **20 USDT**; pays **0 fee** to resolutionProposer (`claim` delta = bond only), excluded.
- v2 earlier USDT (35 pools) / v2 earlier2 USDT 0x5969: **100 USDT** each.
- v2 earlier2 RAIN (0x373294, 0xa6fd): **56,202.077502644738819929 RAIN** (~$93.4).
- Total parallel bond capital for all 52 ended pools: **3,790 USDT + 186,527.810428 RAIN (~$310) ≈ $4,100**, not ~$520; over $500 budget. Dossier's "10 USDT bond each" is wrong for v2/v1-earlier/RAIN pools.

## Best under-$500 selection (10 pools: 9 ended + live) — fork-measured
| Target | Bond/working | Profit (fork-measured) |
|---|---:|---:|
| Live pool 0x0000ee early-close + 3 USDT option-3 votes | 13 USDT (10 bond + 3 votes) | **4.458062 USDT** |
| 7 v1-current ended USDT pools (729b, a7e2, 55f6, 4038, 7484, 37fc, 02d2) | 70 USDT | **1.489948 USDT** |
| v2-earlier2 ended USDT 0x5969 | 100 USDT | **0.594000 USDT** |
| v2-earlier2 big RAIN 0x373294 invalid winner 999 | 56,202.0775 RAIN = 94.3158 USDT | **2,592.445219 RAIN** |
| **Gross best-case** | **183 USDT + 56,202.0775 RAIN** | **6.542010 USDT + 2,592.445219 RAIN** |

- RAIN conversion (Uniswap V3 0.3% RAIN/USDT `0x12A46…A20e`, `$49.6k` liquidity): to buy the 56,202.0775 RAIN bond costs `~94.3158 USDT`; selling bond + profit `58,794.5227 RAIN` returns `96.991408 USDT`; **net RAIN DEX round-trip `+2.675608 USDT`**. Combined gross best-case `6.542010 + 2.675608 = 9.217618 USDT`.
- Total L2 gas measured in fork bundle (`RainBundleFinal`): close `4,179,666` + claim/sweep `5,044,705` = `9,224,371`; with deployment/transfers test total `9,770,746` gas; at Arbitrum base fee `20,079,648 wei` (`0.02008 gwei`) = `0.000196 ETH` (`$0.29`); with L1 data fee ~`$0.32` total gas.
- Cross-chain (Relay live): fund `0.20 ETH` (`$295.57`) → `0.199885891733 ETH` on Arbitrum (relayer `0.000114108 ETH`, gas `0.000004081 ETH`); return `~0.2055 ETH` → `~0.2054 ETH` on Ethereum (relayer ~`0.0001206 ETH`, gas `0.000000721 ETH`). DEX ETH→USDT: `0.199386 WETH → 294.789902 USDT`; final `304.00932 USDT → 0.205357793 WETH` (0.05% pool); total DEX/fee/impact ~`$0.38`.
- **Net all-in best-case (no disputes): `~$8.18` (`0.005534 ETH` net gain vs 0.20 ETH funding, minus funding gas).**
- **Min all-in capital for selected set: `~$277.82`** (183 USDT bonds/votes + 94.316 USDT RAIN bond acquisition + $0.32 gas + $0.18 funding quote fee) ≤ `$500`; peak at risk includes all bonds `~$277`.

## Single-target and risk math
- Best single target < $5: live pool `$4.458` gross; big RAIN `$2.676` net after bond round-trip; 0x729b `$1.193`; 0x5969 `$0.594`.
- **Dispute fork proof (`RainDispute.t.sol`):** after `closePool(999)`, pool owner calls `openDispute()` (owner holds votes in all 53 pools), resolver calls `chooseWinner(1)`, attacker claims:
  - 0x729b ended USDT: attacker PnL **`-10.000000 USDT`** (bond gone);
  - big RAIN 0x373294: attacker PnL **`-56,202.077502644738819929 RAIN`** (~`-$93.4`);
  - live pool 0x0000ee: attacker PnL **`-13.000000 USDT`** (10 bond + 3 votes).
- Dispute thresholds for positive per-pool EV (`p* < profit/(profit+bond)`): 0x729b `p < 10.66%`; live `p < 25.56%`; 0x5969 `p < 0.59%`; big RAIN `p < 2.79%` (against net $2.676 on $94.3 bond + purchase cost). At illustrative 5% per-pool dispute probability, total selected-set EV ≈ **`-$5`** (live `+$3.59`; 7 USDT pools `-$2.09`; 0x5969 `-$4.44`; big RAIN `-$2.12`); at 10% ≈ **`-$19`**. Any single dispute wipes total profit; 2h window cannot be shortened and owner is a voter with real funds at stake.
- If only "safe" targets (no live pool) are combined: gross `2.083948 + 2.675608 = $4.76`; after gas/DEX/bridge `~$3.9 < $5`. >$5 requires including the live pool and multiple owner-voter pools, all assuming zero disputes.
- Maturity: `closePool` overwrites `endTime = block.timestamp`; `claim()` requires `block.timestamp > endTime + 7200`, so **2 h (`0.0833 d`)** lock per batch, earliest claim `2026-12-22T03:11:19Z`; not >24 h, but cannot be bypassed.
