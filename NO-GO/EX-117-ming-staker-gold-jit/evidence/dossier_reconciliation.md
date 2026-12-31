# EX-117 dossier vs live re-derivation

Fresh pin: BSC block `141275823`, hash `0x317ac485ce7782797033c89d2b3fbcbd8b9a913e601ccb2e20c4f345ab5e6ff5`, timestamp `1798141940` (`2026-12-24T19:52:20Z`).
Old dossier pin: block `141042287`, hash `0x91d1c7b25dfa1fd44c323f60e92dabfdd9c9f35565ff7b575fbc94215ff7f88f`, timestamp `1798036796` (`2026-12-23T14:39:56Z`), 29.21 h earlier.

| Claim | Dossier said (block 141042287) | Live observation (block 141275823) | Difference / note |
|---|---|---|---|
| `Treasury.stakerGoldHeld` | 344 XAUT units | 344 units; Treasury XAUT balance 344 | unchanged |
| `Staking.totalStaked` | 1.177948242172761597 MING | 1,177,948,242,172,761,597 wei | exact match |
| `Staking` XAUT balance | 1,608 units | 1,608 units | exact match |
| MING total supply | 1,000,000 MING | 1,000,000,000,000,000,000,000,000 wei | exact match |
| MING/WBNB pair reserves | 20,410.9 MING / 10.6506 WBNB | 20,410.943909671503290254 MING / 10.650609189505644519 WBNB | exact match old/new |
| Treasury native BNB | 0.013010 BNB | 0.021920251396647598 BNB (old pin 0.013010251396647598) | +0.00891 BNB fee inflow since old pin; stakerGoldHeld unchanged 344 |
| Codehashes | verified sources / sizes 17,577 / 13,344 / 45 / 14,981 etc. | Treasury 17,577 `0x84b948...`; Staking 13,344 `0xf80c9d...`; MING 45 `0x2ce360...`; XAUT 2,227 `0x4d9be6...`; pair 14,981 `0x60e4bc...`; GridMining 23,029 `0x5777bd...`; Vault 82 | identical old vs fresh |
| PoC deterministic | stakedMing 5,561,251,385,863,521,006; bnbDelta -472,144,216,789,542; xautGain 283 units | fresh fork same exact numbers: stakedMing 5,561,251,385,863,521,006, bnbDelta -472,144,216,789,542, xautGain 283; new atomic MingJitDrainer fork PASS gas 855,301; dry-run gas 988,349 | path and outputs reproduced |
| Prices | BNB `$446.6969`, XAUT `$3564.0858875` | BNB `$456.3049322`, XAUT `$3617.9618826`, ETH `$1527.87` | +2.15% BNB, +1.51% XAUT |
| Profit | `$0.797731` before gas, net after gas `≈$0.77` | fresh `$0.808441` before gas; net in-chain after 1,138,349 gas + 0.05% XAUT exit fee `$0.781958`; all-in ETH treasury after bridge funding/repatriation `$0.683250` | close; fresh slightly higher on prices; still <$5 |
| Gas | 1,210,535 gas × 0.05 gwei = 0.0000605 BNB ($0.0270) | dry-run 988,349 gas / fork test 855,301 gas; +150k exit swap = 1,138,349 gas × 0.05 gwei = 0.000056917 BNB = `$0.02597` | atomic path slightly lower gas than dossier estimate |
| Capital | ~0.003 BNB ≈ $1.34 | 0.003 BNB = `$1.368915` + gas `$0.02597`; all-in ETH funding `$1.44764` | fits $500 |
| Flashloan | "no flash loan required" | verified Aave V3 BSC WBNB aWBNB liquidity 124,833.26 WBNB, premium 5 bps ($0.000684 for 0.003 WBNB); Pancake V2 pair 10.6506 WBNB at 25 bps; Balancer V2 0.000435 WBNB insufficient | feasible but unnecessary (own capital dust $1.37). Dossier "no flashloan required" correct; now quantified. |
| Siblings / duplicates | legacy GNIM/DONTBUY stacks dust/zero; GridMining vault reserve not directly drainable | legacy staking XAUT residual 8/0/0/54/0/0 units, all Treasury legacy stakerGoldHeld=0; current only 344; no other EX dossier overlap | consistent |
