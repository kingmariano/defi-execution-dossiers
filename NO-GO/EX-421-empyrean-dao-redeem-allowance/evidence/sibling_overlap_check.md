# EX-421 siblings and duplicate/overlap check

| Target | Chain | Address | Live balance / TVL at pin 231435955 | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| RD4 redeem (primary) | Aurora | `0x134DADF075cB331f22934D318D5D463C9c0Fb932` | deployer USDC 69,978 raw ($0.069978) with allowance 999,107,354,379,646 raw + TLP 78,806 raw USDC / 1,211,775,817,488 raw EMPYR | gross max 69,974 raw net of swap = **$0.06996** ($0.02774 net on Aurora after fresh gas) | LIVE, fork-proven at pin 231435955; `fork_test.log`, `swap_math_fresh.json` |
| RD3 redeem (same code, zero-address burn) | Aurora | `0xE3dEcE49F7474234F8a6F87cF12DC90676Bd536C` | USDC 0; slot4 enabled 1.400142e18 | $0 | dead: EMPYR.transferFrom to address(0) reverts; fork test_negative_controls PASS |
| RD1 / RD2 redeem | Aurora | `0xf1f5F2292dE7D51Ce0a3a9Ac1C116E53B07a1Ecc` / `0xcA1789B31CdF4536c49E5c82963236387c5D7488` | USDC 0; slot4=0 | $0 | disabled (`not enabled yet`); fork test reverts |
| EMPYR token contract custody | Aurora | `0xE9F226a228Eb58d408FdB94c3ED5A18AF6968fE1` | 915,000,000 raw USDC.e ($915) | $0 | permanently locked; EMPYR 5,239 B runtime has no sweep/arbitrary call; unchanged in fresh fork; dossier 15-test suite/invariant |
| Treasury | Aurora | `0x4606f4e6D43d501b86Fc583f44ae27097A1F9EA7` | USDC 0, EMPYR 0, XYZ 10,000,000,000,000 raw | $0 unprivileged | manager=deployer; withdraw/manage onlyManager; fuzzed/invariant no gain |
| TimeStaking / sEMPYR | Aurora | `0xD080CBc2885c64510923Ac6F5c8896011f86a6aF` / `0x983945a8bA4480a93cF19d3a0b0968728BE0cAE9` | 320,986,213,396,966 EMPYR / 52,370,434,800,697,077 sEMPYR | $0 | public stake/unstake 1:1, admin-gated; dossier tests + invariant |
| Multisig | Aurora | `0x25C55b69E41Ce992425385523EBFbF0a29b389ad` | 117,751,533,141,413 EMPYR + 188,003,536,077,313 sEMPYR | $0 | 4-of-5 EOA multisig; no unprivileged execution |
| TLP pair | Aurora | `0x6e46c69FE35eF5BB78D7f35d92645C74245a6567` | 78,806 raw USDC / 1,211,775,817,488 raw EMPYR | $0 standalone (external AMM) | used only as cheap EMPYR source for primary path |
| DefiLlama protocol siblings | Aurora only | `empyrean-dao` id 1227 chains=["Aurora"], deadFrom 2022-05-09 | — | — | no other chains/factories; all 28 contracts direct CREATEs from one EOA; no cross-chain sibling |
| Duplicate/overlap check | all 435 `pocs/INDEX.csv` + EX-01..EX-416 reports | only EX-421 mentions Empyrean/these addresses; no earlier report mentions Empyrean, `0x134DADF0...`, deployer `0xD6b8...`, or EMPYR | — | — | no duplicate GO; same-family pattern (fixed-rate redeem vs dust DEX) appears in EX-423 Jade/BSC and EX-431 WagmiDAO/Harmony but different contracts/chains, not same target |

Residual sibling gap: no exhaustive bytecode-hash search across all Aurora contracts (Blockscout codehash search not available), but all 28 deployer creations enumerated in dossier lineage and 21 distinct runtime hashes; deployer EOA is sole deployer and dead protocol. No unexamined value path > $0.07 found.
