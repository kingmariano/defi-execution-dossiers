# EX-112 calculations (raw numbers saved in `calculations.json`)

Pinned state: XDC block **110708549** (hash `0xe357b208...0b1ca2`, 2026-12-24T20:00:12Z); live `eth_gasPrice` = 13.5 gwei; XDC USD = $0.02477277095 (DefiLlama 2026-12-24 ~21:08Z).

## Pool optimizer (claim loop + one pair swap per pool; WETH = wrapped native XDC 1:1)

| Pool | n_opt claims | Gross WETH out | Gas (claims+swap) | Gas cost XDC | Net XDC |
|---|---:|---:|---:|---:|---:|
| SHIFU | 26921 | 11.376889685 | 759948304 | 10.259302 | 1.117588 |
| BTST | 0 | 0.000000000 | 0 | 0.000000 | 0.000000 |
| test2 | 255 | 0.363009233 | 7122865 | 0.096159 | 0.266851 |
| FB | 290 | 0.877352204 | 8082670 | 0.109116 | 0.768236 |
| gp | 299 | 0.873515242 | 8329477 | 0.112448 | 0.761067 |
| GC | 400 | 0.819072299 | 11099200 | 0.149839 | 0.669233 |

- Per-claim gas measured on fresh fork: main pump SHIFU/BTST **28,224** gas (1000-claim PoC gas minus 111,122 swap ≈28,223,616/1000); old pumps FB **27,423** gas (`evidence/xdc_fork_test.log`). Swap gas ≈111k–145k; modeled 130k.
- Sum pool gas = 794,582,516; assumed deploy + 4 tx base + WETH unwrap ≈ 414,000; total ≈ 794,996,516 gas = **10.732453 XDC = $0.265873**.
- Gross WETH out at optimum = **14.309838664 WETH**. Net after gas = **3.577386 XDC = $0.088622**.
- BTST has zero positive claims at 13.5 gwei: first-claim marginal WETH = 0.00007177 < gas/claim cost 0.0003807 XDC. Dossier's 5,676.84 BTST claimAmt used 2nd holder; live top holder 0x4a559… yields **10,146.367573196091697452 BTST** per call, still unprofitable.
- Old FB claimAmt comes from a single-return `getClaimAmt` variant; claim selector `0xddd5e1b2` is identical and works (fork proof).

## Absolute ceiling and sensitivity

- All WETH sitting in all 6 vulnerable pairs = 115.632485297 + 5.580005924 + 0.490546755 + 1 + 1 + 1 = **123.70303797585917283 WETH = $3.0645**, even if gas were zero and every wei drained. This is **< $5**.
- At XDC minimum gas 0.25 gwei: optimizer net = 94.968103 XDC = **$2.3526** (still < $5).
- Historical extraction (already realized on-chain): receipt checks in `live_reads/historical_exploit_txs.json`: SHIFU first drain tx block 104,999,932 status 1 (536 logs, 17.69M gas); second block 105,129,391 status 1 (1,805 logs, 50.40M gas); BTST tx block 85,819,032 status 1. Dossier's historical ~1,009,878.8 XDC net matches remaining reserves (initial 1,000,000/10,000 WETH - current pair WETH).
- Dossier claimed current optimal region ~1k–5k SHIFU claims; with measured gas the marginal optimum is **26921** SHIFU claims (split across 2–3 txs because XDC block gas limit is 420,000,000 and 26,921×28,224 = 759.9M gas).

## Capital and bridge

- On-chain gas for full optimized attack = **10.7325 XDC = $0.2659**; no token principal (claim mints tokens).
- WanBridge USDT (pair 133) ETH→xUSDT live quote: minQuota 0.4 USDT, opFee 0.2% min 0.2 USDT, networkFee 0.0000048 ETH; XSwap xUSDT/WXDC pool `0x2f9423c7…` holds ~230,512 WXDC / 5,808.79 xUSDT; sending ~0.6 USDT yields enough xUSDT→~16 XDC. All-in funding floor ≈ $0.62 (plus small Ethereum gas).
- XDC→ETH repatriation at size: WanBridge XDC→WAN/BNB (pair 114/116) requires minQuota **12.8 XDC** and charges networkFee 1.6 XDC + operationFee 0.2% min 6.4 XDC = 8 XDC ($0.198) — both exceed the max profit 3.58 XDC / $0.089; XDC→ETH USDC (pair 1156) minQuota 0.4 USDC, opFee 0.2 USDC min, networkFee 140 XDC. Standalone realizable profit to ETH treasury = **$0**.
