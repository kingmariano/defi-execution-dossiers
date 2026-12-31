# EX-119 dossier reconciliation (dossier pin 99,500,000 vs fresh live pin 99,629,073)

| Claim | Dossier (block 99,500,000, ts 1,798,039,135) | Live (fresh block 99,629,073, hash 0xaee1e863f6ba198bca1d0e121e2e42d40195e30f869ea26fc91a26c896906d30, ts 1,798,149,142 = 2026-12-24T21:52:22Z) | Difference |
|---|---|---|---|
| v1 runtime codehash (keccak) | `0xd0aaa2287ff7222552f3244aa054285e4cae6705a55e343851ab377181680031`, 9,298 bytes | same `0xd0aaa2...0031`, 9,298 bytes | unchanged; verified via `cast keccak` of `eth_getCode` |
| v1 balance | 7.48 MATIC | 7,480,000,000,000,000,000 wei (7.48 POL) | unchanged across 129,073 blocks |
| creator 29009 supply / owner | 1 / 0xe908...4f81 | 1 / 0xe908c2d5613d24d49e376f19715c795db8e04f81 | unchanged |
| creator 65632 supply | 1 | 1 | unchanged |
| fees | buy 0/0; sell 1% protocol + 1% creator | `protocolSellFeePercent=1e16`, `creatorSellFeePercent=1e16`, buy fees 0 | unchanged |
| curve prices | buy5=13.75, buy1(6)=9 MATIC | buy5=13.75 POL, buy6(total)=22.75 POL; sell fees match | unchanged |
| network gas price | 275 gwei (`cast gas-price` 2026-12-23) | `eth_gasPrice` 280 gwei; baseFee 250 gwei; priority 30 gwei | +5 gwei (~1.8%) |
| MATIC/POL price | TVL-implied ≈$0.059 | On-chain Uniswap V3 WPOL/USDCe fee500 $0.056523, WPOL/USDCn fee500 $0.056517, WPOL/WETH implied WETH $1546.98; used $0.05652 (prior pin $0.05595). CoinGecko legacy MATIC $0.126 is NOT native POL | −4.2% vs dossier mark |
| attack gas | 822,869 gas call + ~0.48M deploy = ~1.3M | fork test: deploy ≈872,382 + attack call ≈887,509 = ≈1,759,891 gas (guards/sweep included) | +~0.46M gas; still dust |
| net after gas | +5.06 MATIC (~$0.30) | +4.9322 POL * $0.05652 = **$0.27878** | lower due gas & price; still positive, still <<$5 |
| v3 balance | 4743.94 MATIC | 4743.9425 POL (`4,743,942,500,000,000,000,000` wei) | exact is .9425, not .94 (minor rounding in dossier) |
| v3 protection | nonReentrant + supply write before mint | v2 sell fee 100%; v3 balance as above; not re-tested for exploit because dossier says guarded and no unprivileged path | consistent |
| v1 prebalance at test deploy address | not mentioned | fork test saw 0.1 POL pre-existing at deterministic CREATE address; zeroed via `vm.deal(address(atk),0)` so measured profit is exactly 5.425 POL | test-harness artifact only; real deployment would sweep any extra |
| bridge/repatriation | dossier only noted TVL-implied price, no route cost | Fresh Across quote: 4.9 WETH Poly→Eth fee 0.0004788 WETH (~$0.741), minDeposit 0.000323 WETH (~$0.500) > entire profit ($0.279) | adds decisive economic blocker |

## Verdict impact

Dossier's core bug claim is **correct and live** (fork-proven on deployed bytecode at fresh pin), but its USD framing overstates realizable value slightly and omits repatriation. Fresh live on-chain net is **$0.2788** (pre-bridge) and post-bridge ≤ $0; both are far below the $5 GO floor. No dossier claim of a larger target or different creator was found; creator 65632 also has supply 1 but the same v1 contract balance is the hard 7.48 POL cap (max net ceiling ≈$0.395).
