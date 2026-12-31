# EX-374 Reppo — live calculations (Base block 77,089,636, 2026-12-30T05:25:02Z)

ETH/USD = **$1,573.65527278** (Chainlink ETH/USD Base `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70`, `latestRoundData` answer `0x24a3b762ee` = 1573.65527278, updatedAt 1798608158).

## 1. Epoch 201 (current) result — exact fork outputs (block 77,089,636)
Fork test `evidence/fork_ReppoFresh.t.sol` at block 77,089,636 (log `evidence/fork_reppo_fresh.log`):
- Acquired 0.094283661 REPPO with 1e12 wei ETH ($0.0015737).
- Seeded 1 wei REPPO into subnets 13, 17, 18, 21, 22.
- Warped to `epochEnd(201)+1` = timestamp 1,798,637,162 (2026-12-30T13:26:02Z); currentEpoch -> 202.
- Claimed: +175.5 REPPO, +780 EXY, +1,950 LBM (total 175.594283661 REPPO including acquired dust).
- Sold all REPPO -> 2.857211 USDC; 780 EXY -> 0.000198351479552253 WETH -> 0.311503 USDC; 1,950 LBM -> 0.018815 USDC.
- **Final USDC = 3.187529 USDC** (fork log `usdc_final: 3187529`).
Breakdown (epoch 201):
| Leg | Tokens | Realized USDC |
|---|---:|---:|
| REPPO (3 subnets) | 175.5 REPPO | 2.857211 |
| EXY (subnet 21) | 780 EXY | 0.311503 |
| LBM (subnet 22) | 1,950 LBM | 0.018815 |
| **Total** | | **3.187529** |

Costs/gas for epoch 201 flow (conservative, separate tx per call):
- Acquisition ETH: 1e12 wei = $0.001574; gas: ~3.00M gas * 6.0 gwei = 0.0000180 ETH = $0.0283; L1 data fee ~21 tx * 6.16e9 wei = $0.0002 -> **gas $0.0285**.
- Funding: Relay ETH->Base 0.0002 ETH deposit (tx `0x4cd00e387622c35bddb9b4c962c136462338bc31`, Ethereum):
  deposit value 0.0002 ETH = $0.314731; source L1 gas quote `fees.gas` = 0.000056925 ETH = $0.089381; relayer fee = 0.0000130557 ETH = $0.020545; output on Base 0.000186944 ETH.
  Initial outlay = $0.314731 + $0.089381 = **$0.404112**.
- Leftover Base ETH after acquisition + gas = $0.000186944*1573.655 - 0.001574 - 0.0285 = $0.264112.
- Base assets now = 3.187529 + 0.264112 = **$3.451641**.
- If bridge back now (Across USDC Base->Ethereum, fee ~$0.155 at ~$3.45): net = 3.451641 - 0.155 - 0.404112 = **$2.8925** (<$5). **Honest single-epoch net now = $2.89.**
(This corrects the dossier's $2.97: dossier included only the REPPO leg and missed the live EXY $0.3115 + LBM $0.0188 exits, but also ignored bridge/gas costs.)

## 2. Time-accruing stream / cumulative curve
Historical scan `evidence/historical_epochs_1_201.json`: 201 epochs, enabled subnets {10,13,17,18,21,22,23,24,25}; zero-external-seeding filter (21 external-seeding entries in epochs 88-144, none >=145). Capturable seeder value using live exit prices (REPPO $0.01627166 net/token; EXY $0.00039936/token; LBM $0.0000096487/token):
- Active (non-zero capturable) epochs: **50 / 201** (24.88%).
- Total 201-epoch gross capturable = **$152.384**; active 50 epochs.
- Last-50 (epochs 152-201) gross = **$11.753**, active 5 epochs (163 $6.03, 167 $0.635, 174 $0.635, 184 $1.27, 201 $3.188).
- Conservative forward gross average excluding the current spike: last 49 epochs (152-200) = **$0.174837/epoch**.
- Cost model per epoch: 5 seed txs = ~855k gas -> **$0.00807**; active epoch claims+sells = ~1.7M gas + 0.3% DEX fee -> **$0.01520**; active probability 50/201 = 0.2488 -> expected cost/epoch = 0.00807 + 0.2488*0.01520 = **$0.01185**; net expected/epoch = 0.174837 - 0.01185 = **$0.16299**.
- Projection from current Base assets $3.451641 + n net epochs, less final Across fee ($0.155) and initial outlay ($0.404112):
| Epoch claim | UTC date | Cumulative projected net USD |
|---|---|---:|
| 201 | 2026-12-30T13:26:01Z | 2.89 |
| 202 | 2027-01-01T13:26:01Z | 3.06 |
| 205 | 2027-01-07T13:26:01Z | 3.54 |
| 210 | 2027-01-17T13:26:01Z | 4.36 |
| 213 | 2027-01-23T13:26:01Z | 4.89 |
| **214** | **2027-01-25T13:26:01Z** | **5.01** |
| 215 | 2027-01-27T13:26:01Z | 5.18 |
- **Exact expected crossing (conservative last-49 average): epoch 214 claim, 2027-01-25T13:26:01Z, expected net $5.01**; `maturity_days` = (1800883561-1798608302)/86400 = **26.334 days**.
- Earliest conditional crossing: epoch 202 claim **2027-01-01T13:26:01Z** if epoch 202 accrues >= ~$1.90 capturable (needs >=~111 REPPO or equivalent); not guaranteed.
- Worst case: all future epochs zero earnings -> stop at $2.89 net now; ongoing cost of seeding every epoch ~$0.0081/epoch (~$0.11/month) plus gas, optional; stop-loss after e.g. 30 dry epochs (60 days, cost $0.24).
- Long-run historical replay (all 201 epochs) net = 152.384 - 201*0.00807 - 50*0.01520 - 0.404 = **$149.60** (max_profit_usd; requires 402 days + organic fees repeat history; not guaranteed).

## 3. Risk-free floating checks
- Unclaimed past-epoch balances in SubnetManager cannot be claimed by attacker: claim requires `callerSeedings > 0` for non-owner and seed writes only `currentEpoch` (see `PodManagerV2.seedREPPOEmissionsExternal` lines 566-587 and `SubnetManager.claimReppoEarnings` lines 350-403). No retroactive seeding.
- Admin capabilities: SubnetManager owner `0x7aD1d65f005EB3366A6B55cF65E0E49119232fc4` can call `setSeedingEnabled`/`setSeederFeeShare`/`setTaxRate` via roles; no pause/sweep found in source; monitor before claim.
