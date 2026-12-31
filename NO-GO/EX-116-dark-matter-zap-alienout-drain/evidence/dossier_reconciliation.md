# EX-116 dossier vs live re-derivation

Fresh pin: Fantom block `124503754`, hash `0x000574da000009d63ea9fbbf4a51a3b5820407e9a1c9d07dfbc661dc2bc4d32b`, timestamp `1798141932` (`2026-12-24T19:52:12Z`).
Old dossier pin: block `124494612`, hash `0x000574d200000a4e91888a45bac01d350823ce1f52111108dee6094e853d1696`, timestamp `1798036303` (`2026-12-23T14:31:43Z`).

| Claim | Dossier said (block 124494612) | Live observation (block 124503754) | Difference / note |
|---|---|---|---|
| Zap address / owner | `0x0027...78d3`, owner feeAddress `0x1173581b...` | same address, owner `0x1173581baCC46453A2E83550C03FA8B996644b1C` | unchanged |
| Zap code | verified Zap.sol solc 0.8.9 | 18,125-byte runtime, codehash `0x718e9230588d04e2b489db8d66a7bab979c1e445dd637f319bd9755a93832d44`, identical at old and fresh pins | unchanged |
| Zap native FTM | `1,997,357,594,596,050,927` wei | `1,997,357,594,596,050,927` wei | exact match |
| Zap DMD | `2,107,452,540,187,603,953,749` wei | `2,107,452,540,187,603,953,749` wei | exact match |
| Zap WETH | `32,869,737,984,977` wei | `32,869,737,984,977` wei | exact match |
| PoC exploit | PASS at 124494612, gas 1,241,263 | PASS at fresh 124503754, gas 1,240,976; new atomic `ZapDrainer` fork test PASS gas 1,071,967 | path still live and unprivileged |
| FTM price | `$0.019718639` | CoinGecko `$0.018409578` (DefiLlama WFTM contract `$0.024990213`) | lower by 6.6%; reported both |
| DMD valuation | `$0.00001593/DMD` -> `$0.03357` for 2,107.45 DMD | live Spooky DMD/WFTM reserves 3,696.04 WFTM / 13,198,293.28 DMD; router `getAmountsOut` for full 2,107.45 DMD = `0.590349768301259227` best via USDC->WFTM (`0.588896` direct) -> `$0.01087` | dossier mark ~3.1x too high; real DEX exit $0.01087 |
| WETH valuation | ETH `$1493.34` -> `$0.04908` for 32,869,737,984,977 wei | Spooky WETH/WFTM pool token0 WFTM 239,856.57 / token1 WETH 727.28 -> WETH ~329.7 WFTM (~$6.07); 32,869,737,984,977 wei WETH -> `0.010818776566684831` WFTM = `$0.000199` | WETH is anyETH-like and depegged vs ETH; dossier ~246x too high on this asset. Even at ETH mark upper bound adds $0.0502 |
| Total gross value | `$0.122043` | live exit gross `$0.047838` (base) / `$0.064938` (upper WFTM price); in-chain net after 1,582,828 gas `$0.047808` base | dossier overstates by 2.55x; corrected live gross $0.04784 |
| Gas | "~1.24M gas ... ~negligible $0.000003" | 1,282,828 dry-run + ~300k swaps = 1,582,828 gas at 1.025000616 gwei = 0.001622 FTM = `$0.0000299` | dossier gas USD understated ~8-10x; still dust |
| Lineage / TVL | DefiLlama TVL `$396.63` excludes Zap; Zap owned by feeAddress created by DMD deployer | DefiLlama TVL now `$401.85`; Zap still excluded; live lineage sibling balances match dossier (lotteries 0.4/6.4/0.2 FTM + 3,928.277/2,984.1/353.92 DMD; Safe 0.25358 FTM + 312,998.37 DMD; legacy staking 48 DMD) | matches |
| Lotteries `fulfillRandomness` | public, drawing owner/alien-gated, no unprivileged payout | not re-fuzzed; balances live; dossier finding is fairness-only | no extraction sibling |
