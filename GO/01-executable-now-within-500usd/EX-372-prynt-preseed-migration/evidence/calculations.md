# EX-372 calculations (Robinhood Chain pin block 149582527, 2026-12-30T05:37:43+00:00)

## Target: VITALIK curve 0xc0c5f6D32B9841b76B63FC10d0Ea82DBf84f8225 / token 0xA8ffc8eF61c43569166C877fc6A385c0e82c38f5

- realEthReserve E0: 0.049772106571124901 ETH
- realTokenReserve: 758639791.221964 tokens (wei 758639791221964389128421367)
- Curve params: VIRTUAL_ETH 1.5 ETH, VIRTUAL_TOKEN_OFFSET 279,900,000 tokens, INITIAL_REAL_TOKEN 793,100,000, LIQUIDITY_TOKENS 206,900,000, TOTAL_SUPPLY 1,000,000,000, fee tier 100 bps trade / 50 bps creator.
- Exact completion curveIn = ceil(realTok * vEth / (vTok - realTok)) = 4.200495846269175213 ETH
- Exact minimal buy msg.value = 4.242925097241591124 ETH; 1%% fee = 0.042429250972415911 ETH
- Self-completion gross net = E0 - fee = 0.007342855598708992 ETH = $11.44 at $1558.20/ETH
- Fork-measured standalone profit (seed 0.1 ETH, flash 4.35 WETH, Morpho fee 0, block 149582527): 7342616761591987 wei = 0.007342616761591987 ETH = $11.44
- Dossier victim path reproduced exactly at block 149582527: victim spent 4.242924097241591125 ETH; attacker profit 4.243850394136865120 ETH (requires external victim buyer; not permissionless).

## Gas and minimum capital

- Deploy gas measured: 1470918; attack gas measured: 3614145; total: 5085063
- Observed sample Robinhood effective gas price 30,099,000 wei (~0.0301 gwei); baseFee at pin 20,006,000 wei; modeled 30,000,000 wei.
- Robinhood gas cost = 5085063 * 30,000,000 wei = 0.000152552 ETH = $0.24
- All-in ETH-treasury working float: 0.0004 ETH bridged to Robinhood + L1 deposit gas 100k @1.3 gwei = 0.000530000 ETH = $0.83; no principal borrowed (Morpho flashloan).

## All-in net economics

| Item | ETH | USD |
|---|---:|---:|
| funding_in_eth | 0.000400000000 | 0.62 |
| funding_fee_eth | 0.000004749110 | 0.01 |
| funding_out_eth | 0.000395250890 | 0.62 |
| robinhood_gas_eth | 0.000152551890 | 0.24 |
| funding_leftover_after_gas_eth | 0.000242699000 | 0.38 |
| total_robinhood_balance_after_attack_eth | 0.007585315761 | 11.82 |
| repatriation_rate_relay | 0.994264702684 | 1549.26 |
| repatriation_out_eth | 0.007541811720 | 11.75 |
| l1_deposit_gas_eth_at_1_3_gwei_100k | 0.000130000000 | 0.20 |
| net_eth_from_eth_treasury | 0.007011811720 | 10.93 |
| net_usd_now | 10.925771365631 | 17024.48 |
| min_capital_eth | 0.000530000000 | 0.83 |
| min_capital_usd | 0.825843456000 | 1286.83 |

Formula: net = (profit + (funding_out - gas)) * relay_rate - 0.0004 - L1_gas
= (0.007342616761591987 + (0.000395250889677496 - 0.000152551890000000)) * 0.9942647026840635 - 0.0004 - 0.000130 = 0.007011811720 ETH = $10.93

## All 18 live Prynt curves (sibling scan)

| # | ver | token | curve | E0 ETH | realTok | completion ethIn | fee ETH | self-complete net ETH | net USD | status |
|---|---|---|---|---:|---:|---:|---:|---:|---:|---|
| 0 | v0 | 0xd34147ff908bbc44b44dd8514630a33ca0bf43fc | 0x97f2336f2af63cb7325d53ed07c3a49bcdc8797f | 0.000000000000 | 0.000 | - | - | - | - | migrated_E0=0 |
| 1 | v0 | 0xd93695af5f649748b8846646d64390adae27ca78 | 0x2f348ce28067636195519b639d4c0b384e58a4d4 | 0.000000000000 | 793100000.000 | 0.005724267 | 0.000057243 | -0.000057242666 | -0.09 | negative |
| 2 | v0 | 0xaf368e5e7b07f00568bd8f513dc0f6daaffde9ba | 0x740d78e5bcc8df78d758c116245d72780d3058b7 | 0.000000000000 | 793100000.000 | 0.005724267 | 0.000057243 | -0.000057242666 | -0.09 | negative |
| 3 | v0 | 0xb387f00c5c31fb18fd72c5010e0d1e8e2d6b0281 | 0x542f715ddb4188c2b178a6a1931cab9348ec6799 | 0.000000000000 | 793100000.000 | 0.005724267 | 0.000057243 | -0.000057242666 | -0.09 | negative |
| 4 | v0 | 0xd7c897ce45cec8b04c018182995c1a4206f5296d | 0x172ca8e09e06e698d3baa02ca1c70d6ed5516d9a | 0.000000000000 | 793100000.000 | 0.005724267 | 0.000057243 | -0.000057242666 | -0.09 | negative |
| 5 | v1 | 0x17b180a7998871ae16f4f0ef2a53683b550a9e6f | 0x9b4b8a06085641e4814bce812dc421f48652f039 | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 6 | v1 | 0xd84702791c2e139fc947719396987f22c414b66f | 0x064d16b2610261cd6197c6ecc8ab39c9337ab863 | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 7 | v1 | 0x38ccf2f9ef877f99b164f4897acfa680ef959eb6 | 0x78844fe217adb6fb87e403af28fc3d2b24994099 | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 8 | v1 | 0x14524733970479057688b1502fbd7c19da2adefc | 0x8ecb4ada3816083b9f7002602d9b58f4fe09c28d | 0.001089000000 | 792321567.142 | 4.292099952 | 0.042921000 | -0.041831999524 | -65.18 | negative |
| 9 | v1 | 0x1d766262cea8662abf798273eb8282e8bea2eb4f | 0xd5a12c0d6c4b3e32f8a21ee34401772a878be660 | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 10 | v1 | 0x6985ad55cb0717ca4447095e14bf5e925be324e9 | 0x0699a7ba4a9e8b262284d900f9a130f55218c2da | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 11 | v1 | 0xbb55d72854fcefa3c08e3969f8d544fa6a3d886b | 0x16743b680560e3e07d22f7585dc8ce480a8efcb4 | 0.000099000000 | 793029186.674 | 4.293099952 | 0.042931000 | -0.042831999524 | -66.74 | negative |
| 12 | v1 | 0xa8ffc8ef61c43569166c877fc6a385c0e82c38f5 | 0xc0c5f6d32b9841b76b63fc10d0ea82dbf84f8225 | 0.049772106571 | 758639791.222 | 4.242925097 | 0.042429251 | 0.007342855599 | 11.44 | POSITIVE |
| 13 | v1 | 0x9816b2850305753d6692c96c44165641313bd023 | 0x73ffa44d5c7501c4f8faa268f7be35a1c30eb367 | 0.001089000000 | 792321567.142 | 4.292099952 | 0.042921000 | -0.041831999524 | -65.18 | negative |
| 14 | v2 | 0x72ad29555dcae56c22a419715e8c7c20671e43f1 | 0x1ba87aee2a8668a23923d192a094d15c26607951 | 0.000000000000 | 793100000.000 | 4.293199952 | 0.042932000 | -0.042931999524 | -66.90 | negative |
| 15 | v2 | 0xc8b94920ac5278cbf99d9bd64e09e8b45fc96cfd | 0x7f61b2f3b1ec4f210d9bf5f0002f940b967ad9e5 | 0.000990000000 | 792392287.091 | 4.292199952 | 0.042922000 | -0.041931999524 | -65.34 | negative |
| 16 | v2 | 0x4ce73df39d3b6d84a6764c50e9c05e1deaeee7e8 | 0x95660ffb8447c92b580a68ec23feb841f1c8cc15 | 0.000990000000 | 792392287.091 | 4.292199952 | 0.042922000 | -0.041931999524 | -65.34 | negative |
| 17 | v2 | 0x558153c0f4fc186daad825137b9c8e95c3dd236a | 0x1417a6ac07764ba8939ebd520d93a37761e7e7e8 | 0.031482000000 | 771042812.256 | 4.261399952 | 0.042614000 | -0.011131999524 | -17.35 | negative |

Total live real ETH across all curves: 0.086006106571 ETH. Only VITALIK is positive; v2 0x1417... is -0.011132 ETH; v1 others ~-0.0428 ETH; v0 dust curves -0.000057 ETH.
