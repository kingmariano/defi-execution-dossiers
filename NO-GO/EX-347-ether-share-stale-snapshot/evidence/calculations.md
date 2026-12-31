# EX-347 — all-in arithmetic (latest pinned state Robinhood Chain block 149547922, ts 2026-12-30T04:30:30Z, hash 0x4cfe0e2e...19a44)

Reference prices: ETH/USD **$1,539.52** (Ether Share API `/api/prices` ethUsd, Coinbase at 2026-12-30T04:30:51Z; Relay/LiFi quotes used $1,544). Gas at pin: baseFee `20,050,000 wei` = 0.02005 gwei; L2 gas price `eth_gasPrice` ~0.020 gwei. Robinhood Chain is an Arbitrum Nitro L2 settling on Ethereum; fees include L2 execution + L1 data fee (bundled; ~tiny for these small txs).

## 1. Live state at pin (all old distributor balances)
| Distributor | Family / code | PoolManager token balance (borrowable) | totalRegisteredSupply before | Attacker share after `sync()` | Dist token balance | Dist ETH balance | lastAccountedBalance | Harvest delta now |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| CARDIP `0x185598B2...D525a` | old snapshot, 7,666 B | 99,942,564.727111214145199884 | 1,071.393957370965506474 | **99.9989%** | 0 | 0.000209519960339142 ETH | 0.000209519960339142 | **0** |
| GTI `0x7aa29c73...3468` | old snapshot, 7,666 B | 87,500,594.655391191895081569 | 12,401,068.438928141638974078 | **87.5867%** | 0 | 0.004097637083816286 ETH | 0.004097637083816286 | **0** |
| GRINCH `0x3DdBC1E0...eC92` | old snapshot, 7,666 B | 99,766,634.818987030335996149 | 105,327.206399570337508344 | **99.8945%** | 0 | 0.000761871191494852 ETH | 0.000761871191494852 | **0** |
| FREEZE `0xA6722C7d...8877` | old snapshot, 7,666 B | 16,672,448.019092757580859998 | 3,188,671.080058474046637928 | 83.9452% | 0 | 0 | 0 | **0** |
| V1 GTI `0x492eada6...189C` | old snapshot, 7,666 B | **0** | 7,702,259.660245724985239067 | **0%** | 0 | 0.001636633681467705 ETH | 0.001636633681467705 | **0** |
| AURACAT (new E820) | 8,244 B live accounting | 988,453,494.241992163457608683 | 11,418,113.798012275160086790 | n/a fixed | 0 | 0.000030427046818410 ETH | 0.000030427046818410 | 0 |
| SleepTOKEN (new E820) | 8,244 B live accounting | 989,456,526.350751519142648634 | 10,332,604.176263511240183188 | n/a fixed | 0 | 0 | 0 | 0 |

All five old distributor ETH balances equal `lastAccountedBalance` exactly and token balances are 0; `harvest(0)` simulated by `eth_call` returns `0x0` for every old/new distributor. `sync()` sets `userRewardPerTokenPaid = rewardPerTokenStored`, so a new phantom registrant cannot claim any historical accounted ETH (`claimable = 0`). Fork test also confirms `harvestNowWei = 0` for CARDIP/GTI/GRINCH/FREEZE/V1. **Unharvested fee delta now = $0.**

## 2. Gas / minimum capital
- Measured fork gas (Extended.t.sol at latest fork): deploy `PhantomSnapshot` **457,981** gas; `attack()` **130,525** gas (CARDIP/GTI/GRINCH), FREEZE 110,625, V1 83,720. With 2×21,000 intrinsic + creation calldata allowance ~80,000, total ≈ **700,000 gas** for deploy + one attack.
- Gas cost = 700,000 × 20,050,000 wei = `14,035,000,000,000 wei` = **0.000014035 ETH ≈ $0.0216**. A batch of 3 targets adds ~2×130k gas (~$0.008). Per-trade harvest+claim later ~$0.006.
- **Min capital from ETH treasury:** Relay quote 1→4663 for 0.0005 ETH: input $0.7698 + L1 gas $0.0074 = **$0.777** (output 0.000485913 ETH = $0.7480, plenty for $0.022 L2 gas). LiFi/Across route: $0.7698 input + $0.0456 L1 send gas = **$0.815**. On-L2-only gas if already funded: **$0.022**.
- **Min capital USD = $0.78** all-in (or $0.022 if ETH already on Robinhood Chain). Well below $500.

## 3. Reproducible fork proof at fresh latest state
`forge test --match-test test_attack_old_distributor_phantom_snapshot -vvv` (forked at latest; log timestamp `1798603976` = L2 block **149,538,358**, hash `0xfd1cec31...c236fa`) passes:
- borrowed PoolManager CARDIP balance = `99,942,564,727,111,214,145,199,884`; `totalRegistered before` = `1,071,393,957,370,965,506,474`; after = `99,943,636,121,068,585,110,706,358`; attacker registered balance = borrow; attacker token balance after repayment = **0**; attacker share = 9,999 bps.
- simulated unrelated victim buy of 0.1 ETH → `950,938,045,294,959,672,660,833` CARDIP; `harvest(0)` ethAdded = `984,612,281,618,732 wei`; attacker `claim()` = `984,601,666,357,963 wei` = **0.000984601666 ETH**; attacker token balance remains 0. PoC gas 1,721,881.
- Eth price correction: dossier valued 0.0009846 ETH at $3,000/ETH = $2.95/trade. Live ETH is **$1,539.52** → gross **$1.5158/trade**, net after ~$0.053 PoC gas (or ~$0.007 attacker-only gas) ≈ **$1.46/trade**. This trade does NOT exist now; current unharvested delta = 0.

## 4. Future fee stream — cumulative curve (not a time-accruing stream)
Source: live Ether Share fee-trace API (`asOf` 1798602783910 = 2026-12-30T03:53:03Z) + `/api/prices` 24h volumes:
| Pool | holder fee bps | 24h volume ETH | 24h holder fee ETH | 24h holder fee USD | Attacker share | Attacker USD/day at 24h pace | Days to $5 if repeated daily |
|---|---:|---:|---:|---:|---:|---:|---:|
| GTI | 150 (1.5%) | 0.007512 | 0.00011268 | $0.1735 | 87.5867% | $0.1519 | 32.9 d |
| CARDIP | 100 (1.0%) | 0 | 0 | $0 | 99.9989% | $0 | never at current |
| GRINCH | 150 (1.5%) | 0 | 0 | $0 | 99.8945% | $0 | never at current |
| FREEZE | **0 (0%)** | 0.028619 | 0 | $0 | 83.9452% | $0 | never (fee=0) |
| V1 GTI | 200 (2.0%) | 0 | 0 | $0 | 0% (PM balance 0) | $0 | never |
Trailing windows for GTI (the only pool with 24h activity): 7d holder fee 0.00040865 ETH ($0.6291) → attacker $0.551/week = **$0.0787/day → 63.5 days to $5**; 14d $0.00284098 ETH ($4.3737) → attacker $3.8305/14d = $0.2736/day → **18.3 days**; 30d $0.00804885 ETH → $0.3617/day → 13.8 days; lifetime 41d $0.05988 ETH → $1.969/day → 2.54 days. GRINCH had zero trades in the last 7 days (last trade 2026-12-22); CARDIP last trade 2026-12-04; V1 last trade 2026-11-12.
Aggregate recent attacker-capturable pace: **24h $0.152/day** (33d to $5 if repeated); **7d $0.551/week = $0.0787/day** (63.5d); **14d $0.906/day** (5.5d, only because of the 2026-12-20/22 GRINCH spike which has not repeated in 7 days). **This is not a deterministic per-block/epoch accrual, has no lock or scheduled emission, and 7 of the last 14 days had zero trades.** At current live state expected net now = $0. Wash-trading to manufacture fees is net-negative: each round-trip pays creator + platform slices (GTI 1%+1%; CARDIP 0.5%+1%; GRINCH 0%+1%) plus price impact immediately while the attacker recovers only ≤1.5%×share through the holder slice.

## 5. Bridge / repatriation (fresh quotes in `evidence/bridge_quotes.json`)
- 1→4663 Relay 0.0005 ETH → 0.000485912959675462 ETH, relayer fee 0.000014087 ETH ($0.0217) + L1 gas $0.0074, ~1s, total impact -$0.0217 (plus gas). LiFi/Across 0.0005 ETH → 0.000494130296440274 ETH, $0.0019 fixed + $0.0071 relayer gas + $0.0456 L1 gas, ~2s. Canonical Arbitrum: Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D.depositEth()`, Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, ~10 min, L1 gas only; withdrawal 7-day challenge via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`.
- 4663→1 Relay 0.0005 ETH → 0.000482248776003 ETH (fee $0.0274, ~4s); 0.01 ETH → 0.009972748248776 ETH (fee $0.0421, ~0.27%, ~4s). LiFi/Layerswap 0.0005 → 0.00049562 ETH (fee $0.0067 + L2 gas $0.0152, ~20s); 0.01 → 0.0099695 ETH. Repatriating $5 profit (~0.00325 ETH) costs ~$0.03 fixed Relay fee (~0.6–0.8%), acceptable if it existed.
- **Repatriation of current profit:** $0 gross now; any future fee ETH would require harvest+claim then bridge. Net realizable now = **$0**.

## 6. Verdict arithmetic
**Expected profit now = $0.00** (attack alone net −$0.022 gas; no unharvested fee delta). **Max at current state = $0.00**; conditional per 0.1 ETH trade ~$1.46 net but no trade exists. **NO-GO** because there is no current extractable value and the future stream is speculative, non-accruing third-party volume (3 of 5 old pools zero for 7–47 days; FREEZE fee=0; V1 PM balance 0).
What would flip the verdict: verifiable real ongoing fee inflow ≥ ~$5/day net (e.g., ≥0.00325 ETH/day holder fees captured) or any unaccounted token/ETH fee delta ≥ $5 harvestable at pin, or a contract/amm volume program committed on-chain; then register + harvest/claim.
