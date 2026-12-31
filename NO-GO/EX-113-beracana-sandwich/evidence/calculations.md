# EX-113 calculations (raw numbers in `calculations.json`)

Fresh pin: Berachain block **30564265**, hash `0x5aa5db457df93537274339fcaaeff2703eb35112ac46465193445a8a8919f4a8`, timestamp 2026-12-24T20:14:06Z; `eth_gasPrice` = 2 gwei (baseFee 1 gwei); BERA = $0.0675; ETH = $1545.71498095 (DefiLlama 21:02Z). Deep spot: 0.9764587048 iBGT/WBERA = **1.0241088487 WBERA per iBGT**.

## Fresh state vs dossier pin

| Item | Dossier pin 30,506,858 | Live pin 30,564,265 | Delta |
|---|---:|---:|---:|
| vault code | 18,989 B (dossier text said 30,651 B — wrong) | 18,989 B, hash `24e44729…36e0` | unchanged |
| vault iBGT | 0 | 0 | 0 |
| strategy iBGT | 924.3207656260904 | 924.320765626090406240 | identical |
| vault totalAssets | 3.2906535275714193 | 3.2906535275714193 | identical |
| shallow WBERA / iBGT | 36.22012931502186 / 44.26608791824493 | 36.220129315021859373 / 44.266087918244930759 | identical |
| deep WBERA / iBGT | 30,533.86462995174 / 107,528.84258931896 | 29,199.06493316848 / 108,832.46250389102 | balances changed (out-of-range liquidity), slot price moved only ~0.36% (dossier post 0.97297 → live 0.97646 iBGT/WBERA) |
| reinvest-only trace | 33.036536 iBGT claim; 2.642923 fee; 0.171710 swapped; 0.132509 WBERA out; 30.221904 retained | **exactly reproduced on fork**: 33.036536440455735260 claim; 2.642922915236459 fee; 0.171709903969538136 swapped; 0.13250900933390894 WBERA; 30.221903621249738304 retained | identical |

## Optimized extraction (fork-tested)

- **Single cycle, back-run only** (no front-run has to be sent): call `vault.reinvest()` (permissionless), buy iBGT from shallow fee-20000 with y, sell on deep fee-3000. Best y = **0.135 WBERA**: gross **0.036602565155613637 WBERA**; gas 1,103,028 at 2 gwei = 0.002206056 BERA; **net 0.034396509 WBERA = $0.002322**.
- No-reinvest control at y=0.1 loses 0 / is unprofitable (`test_backrun_grid`), confirming value comes from the vault's forced swap.
- **Looping**: each `reinvest()` charges 8% of the vault's retained iBGT to owner 0x041ec… (not attacker) and swaps a small slice into shallow; attacker back-run restores shallow. Repeating y=0.13 gives **34 profitable rounds**, gross **1.236188492886946877 WBERA**, gas 32,556,099 → 0.065112198 BERA; **net 1.171076295 WBERA = $0.079048**. Round 35 yields 0 and is skipped; vault iBGT ends 0. (Per-round greedy y grid confirms maximum is in this ~1.22–1.24 WBERA band; y=0.13 loop measured 1.2362 WBERA.)
- Dossier's PoC used ~0.95 WBERA leftover back-run and got 0.006614 WBERA gross; using only 0.135 WBERA gives **5.53×** more profit. Its statement "reward ≈33 iBGT ≈ $200" is wrong by ~87×: 33.036536 iBGT × 1.0241088 WBERA/iBGT × $0.0675 = **$2.2837**.
- **Absolute ceiling**: even capturing 100% of all 33.036536 iBGT in this path (ignoring 8% owner fee, gas, and pool losses) is **$2.2837 < $5**.
- Dossier also claimed a second reinvest "swapped the next reward tranche (~2.66 iBGT after fee)"; at fresh pin strategy `getReward()` claims **0 new iBGT** on subsequent same-block calls (strategy iBGT constant 891.284229185634670980); only retained vault iBGT shrinks, mostly to the 8% owner fee.

## Bridge / repatriation

- Relay chain metadata: Ethereum→Berachain deposit enabled; native BERA `supportsBridging:false`, WETH `0x2f6f07…`/USDC `0x549943…` bridgeable; Relay quote endpoint rate-limited without API key (UNVERIFIED live quote). Fee index 2026-11-21: Ethereum→Berachain median $0.30/$100 (30.5 bps; lowest Relay 18 bps/$0.18); Berachain→Ethereum median **$0.81/$100 (81.4 bps; lowest Relay 69 bps/$0.69)**.
- CEX fallback: BERA listed on Binance/OKX/Bybit/Kraken etc.; withdrawal fee 0.00013 BERA (OKX) to 0.001 BERA (Binance/Kraken), min 0.0012–0.1 BERA; ETH withdrawal fee 0.00015 ETH = $0.232.
- Max on-chain gross extraction is 1.236 WBERA = **$0.0834**, less than any ETH repatriation fixed fee ($0.232 CEX or ~$0.02-0.69 Relay); standalone net to ETH treasury = **$0**.
- Working capital: 0.13–0.135 BERA inventory + 0.065 BERA gas = 0.20 BERA = **$0.0135** on-chain; all-in funding/bridge floor ~$0.02–0.10.
