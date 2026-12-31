# EX-391 dossier vs fresh live state

Pin: fresh Ethereum mainnet block **26740774** (hash `0xedda5a19af23c64ceaa85df3a9a334248c5c524fcbb923c48ee95a80b8b3295a`, timestamp `1798605371` = 2026-12-30T04:36:11Z). Dossier pin 26732081.

| Item | Dossier | Fresh live | Difference |
|---|---:|---:|---|
| p1-p6/main Staking code size/hash | 11,085 B each, hashes in dossier inventory | identical sizes & hashes (p1 `0x9e4230…6ad6c`, p2 `0x44e24b…006`, etc.) | unchanged |
| p1-p6 Bank balances | 179,826.47 / 185,552.36 / 253,205.16 / 7,224.90 / 176,476.24 / 260,498.54 OPEN | identical | 0 |
| main bank balance | 24,761.531163295149004553 OPEN | identical | 0 |
| nextStakeId p1..p6/main | p1 894, p2 891, p3 863, p4 920, p5 862, p6 859, main 43 | identical | no new stakes/claims since dossier pin |
| config1 p1-p6 | isPublic=false, manager per pool, cooldown 0, duration 1d | identical | stake() disabled; permits only manager-signed |
| OPEN totalSupply | 1,000,000,000 | 1,000,000,000 | 0 |
| OPEN price | $0.0757136 from DefiLlama TVL ratio | BSC Pancake V3 spot $0.0736; DexScreener $0.0738; DefiLlama $0.07378 | dossier used TVL ratio; live DEX is BSC, not Ethereum |
| OPEN Ethereum DEX liquidity | not mentioned | **ZERO** (Uniswap V3 WETH/USDC pools liquidity=0, balances dust; V2/Sushi no pairs) | dossier missed zero ETH exit; requires LayerZero OFT bridge to BSC |
| Historical recipients | says attacker is historical recipient or new legitimate permit holder | 4,616 unique recipients: 4,613 EOAs + 3 EIP-7702 Delegator accounts (owner-signed); none permissionless | external attacker cannot be recipient; gate decisive |
| Fork gate control | PoC pranks recipient | fresh fork test: attacker 0xBEEF `attacker_can_consume=0`, Bank unchanged; recipient succeeds for 2 payouts | confirms recipient-only exploit |
