# EX-329 Worldle economics (World Chain block 39631999)

- WLD live price: $0.2385 (DexScreener max-liquidity WLD/USDC pool 0x610E...); on-chain 0.3% pool spot from slot0 = $0.23882; DefiLlama $0.237951 (collected 1798605271).
- ETH/USD: $1536.98 (Arbitrum Chainlink pin; CoinGecko $1540.68; DefiLlama $1539.21).
- Gas: gasPrice 1,500,000 wei; drain tx ~434,493 gas = $0.0010; L1 data fee for 500-byte sample via GasPriceOracle = 0x57859be7 = 1,468,? wei (<$0.00001). 10 tx gas estimate ~$0.0101.
- Royale WLD balance = 7 WLD; DLY = 156; Duel WLD/DLY = 0; Daily DLY = 985,342,565 (not permissionless).

## Realizable token values at pin (upper bound)

| Token | Balance (human) | Price USD | Quote cap USD | Realizable USD |
|---|---:|---:|---:|---:|
| WLD `0x2cfc85d8…` | 7 | 0.2385 | 133313.572359 | 1.669500 |
| ORB `0xf3f92a60…` | 3000 | 0.0001172 | 4490.285922 | 0.351600 |
| SATOSHI `0x93707efc…` | 3 | 0 | 0.065267 | 0.065267 |
| ORO `0xcd1e32b8…` | 12 | 0.002432 | 7313.824288 | 0.029184 |
| UNO `0x8882e0d4…` | 30 | 38.56 | 0.017828 | 0.017828 |
| XDoge `0x37cff256…` | 155 | 0 | 0.008098 | 0.008098 |
| KOMA `0x675227b8…` | 299 | 0 | 0.004622 | 0.004622 |
| MY `0x3baebe78…` | 797 | 0 | 0.003657 | 0.003657 |
| AIA `0x35990d09…` | 98 | 0 | 0.000949 | 0.000949 |
| Lucky `0x3a27edad…` | 90 | 0 | 0.000932 | 0.000932 |
| PUF `0x1ae3498f…` | 10.0001 | 3.576e-05 | 1128.354525 | 0.000358 |
| LBY `0x414fd5e2…` | 4.2e+07 | 5.63e-12 | 0.000532 | 0.000236 |
| WLD Miner `0xbcbd9e69…` | 1000 | 0 | 0.000148 | 0.000148 |
| ZEN `0x5e6928b6…` | 10000 | 0 | 0.000133 | 0.000133 |
| WDD `0xede54d9c…` | 1.1976 | 9.271e-05 | 210.199640 | 0.000111 |

**Sum of all realizable token values (gross before exit/bridge/gas): $2.1527**

- WLD gross 7 × $0.2385 = $1.6695; after 0.3% swap = $1.6645.
- Non-WLD gross = $0.4832; assume 1% swap fee -> $0.4784.
- USDC.e after swaps = $2.1429; Across USDC.e World→Ethereum fee ratio from live quote (1.67 → 1.645585) = 1.4620% -> $2.1115.
- Gas for ~10 drain txs ≈ $0.0101.
- **All-in net now ≈ $2.10**, below the $5 GO threshold by ~$2.90.
- DLY: 156 DLY held by Royale; only DLY/WLD pair 0xC526 holds 1089884798 wei WLD (0.000000001090 WLD = $0.000000000260) and 227,565,714,208,367 wei DLY; max WLD out is ~1.09e-9 WLD, effectively $0. Dossier DLY mark 156 × $0.00000118 = $0.000184 is not realizable; treated as $0.
- Daily holds 985,342,565 DLY but Daily is a separate contract with no joinWithPermit; claimDaily requires a valid WorldID proof and DLY exit is dust, so not permissionless extractable.
- **Expected net now = ~$2.27**; max = same; NO-GO because <$5.
