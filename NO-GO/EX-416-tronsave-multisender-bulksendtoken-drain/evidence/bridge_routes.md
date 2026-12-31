# EX-416 — Cross-chain funding and repatriation (ETH treasury)

All routes below were checked read-only on 2026-12-30 (UTC). `evidence/bridge_route_pages_fresh.json`,
`evidence/bttc_bridge_discontinued_evidence.json`, and `evidence/exit_liquidity_sunswap_fresh.json` hold the
raw page extracts / live calls. Fees marked `UNVERIFIED` mean no live small-amount API quote was obtainable
without authenticated exchange/aggregator credentials.

## 1. ETH → Tron (fund the gas/energy float)

The exploit needs **zero USDT principal** (`transferFrom` amount is 0). It only needs TRX on the receiver for
energy/bandwidth (or an existing account with staked/rented energy).

| Route | Assets / contracts | Fee, minimum, time | Status / failure modes |
|---|---|---|---|
| **A. CEX direct** (primary) | Ethereum ETH/USDT → Binance / OKX / Bitget / Kraken → withdraw native TRX (TRON network) to a T address | KYC required; typical TRX withdrawal fee ~1 TRX + exchange network fee, minimum ~10 TRX; arrival ~5–30 min. **Live fee/minimum UNVERIFIED** (exchange APIs require auth). | Failure: maintenance, wrong network, region/KYC block, min withdrawal. Fallback: another CEX or route B. |
| **B. Stablecoin bridge + swap** | ETH → USDT ERC20 on Ethereum (Uniswap/CEX) → cross-chain USDT to Tron via **NEAR Intents / Layerswap / SimpleSwap / Symbiosis / SunX** → swap USDT→TRX on SunSwap V2 (pair `TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ`, router `TKzxdSv2FZKQrEqkKVgp5DcwEXBEKMg2Ax`) | Tron-side USDT transfer costs 64,285–130,285 energy (6.77–13.37 TRX burn if recipient empty / ~4.18–8.47 TRX at live TronSave 65 SUN). Bridge fees: Across 0.01% ($0.13 on $1,000), Symbiosis 0.15% ($1.46 on $1,000), Layerswap ~1.1% on $100/$1,000 via step.exchange (includes 0.7% aggregator fee, Dec 29 quote), Legacy Mesh 0.03% + 36–42 TRX source gas ($10–12). Arrival ~41 s–3 min. | Fixed Tron gas/fees **≥ ~$1.9** already exceed the $2.997 gross drain. Route availability for $3–5 amounts **UNVERIFIED**; small-amount minimum may block. |
| **C. BTTC Bridge** | BitTorrent Chain bridge TRON↔Ethereum | — | **DISCONTINUED.** Live JS bundle of `https://app.bt.io/static/js/main.2079dd6f.js` contains top notice “The BTTC Bridge service has been officially discontinued…” and “New bridge transfers can no longer be initiated from this page” (saved raw in `evidence/bttc_bridge_discontinued_evidence.json`). Do not use. |

**Gas-token acquisition:** route A (native TRX withdrawal) or route B (bridge USDT then SunSwap V2 USDT→WTRX/TRX,
0.3% fee on a deep 152.3M WTRX / 43.5M USDT pool). For the 3 USDT exploit the gas float (~$3.3–$5.1 on-chain) plus
any funding fixed cost makes the whole operation cash-negative.

## 2. Tron → Ethereum (repatriate the drained 3 USDT)

| Route | Asset / venue | Live quote / cost | Time / minimum / failure |
|---|---|---|---|
| **A. SunSwap V2 swap then bridge/CEX** | 3 USDT → WTRX via pair `TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ` (live `getAmountsOut(3000000,[USDT,WTRX])` = `10,460,192` raw = 10.460192 TRX ≈ **$2.9886** at TRX $0.285714; 0.3% fee, negligible impact) → TRX to Ethereum via NEAR Intents / Layerswap / SimpleSwap / CEX | Swap cost $0.0084; then fixed cross-chain/CEX cost ≥ ~$1–3.8 (plain TRX/USDT transfer on Tron costs 64,285–130,285 energy = 6.4285–13.0285 TRX burn or 4.1785–8.4685 TRX at 65 SUN; plus bridge/CEX fee) | Time ~40 s–30 min. **Small-amount bridge quote UNVERIFIED**; fixed costs exceed value. Failure: min withdrawal, depeg, wrapped asset. |
| **B. Direct USDT to CEX deposit** | 3 USDT TRC20 → CEX deposit address on TRON → sell/withdraw to Ethereum | Plain TRC20 transfer energy 64,285 if deposit holds USDT (4.178525 TRX ≈ $1.194 at 65 SUN; 6.4285 TRX ≈ $1.837 burn) or 130,285 if empty (8.468525 TRX ≈ $2.420; 13.0285 TRX ≈ $3.722). Then CEX withdrawal fee/minimum (~$1, min often ≥10 USDT) **UNVERIFIED** | 5–30 min. Failure: CEX rejects 3 USDT below minimum, KYC/network maintenance. |
| **C. Contract bridges** (Symbiosis / NEAR Intents contract / Legacy Mesh USDT0) | 3 USDT via contract call | USDT approve ~99,764 energy + bridge call ~198k–247k energy → 36–42 TRX ($10–12) source gas + 0.03–0.15% fee; plus message fee ~5.4–6 TRX; routecompare live $1,000 quotes: Across 0.01% $0.13/10 s, Symbiosis 0.15% $1.46/49 s | Fixed Tron gas $10–12 >> $2.997; **not economic**. Live quote for $3 UNVERIFIED. |
| **D. BTTC Bridge** | TRX_e / USDT_t | — | **DISCONTINUED** (same evidence file). No route. |

**Net repatriated value:** even at zero energy opportunity cost and free bandwidth, max on-Tron value after a
SunSwap swap is **$2.9886** before any bridge/CEX fee; with any live fixed exit cost it falls below $2. At live
TronSave energy the operation is already negative on Tron (`-$1.50` target-chain net before CEX/bridge fees).
JPY/CNY CEX fallback: sell USDT on a compliant exchange and withdraw ETH/USDT ERC20; all fixed fees dominate.

## 3. Fallbacks / worst-case route failure

- Funding fallback: a second CEX withdrawal or already-funded Tron wallet; do not rely on BTTC (closed).
- Repatriation fallback: hold USDT/TRX on Tron and batch with other proceeds before withdrawing (but this is a
  NO-GO one-shot $2.997 finding, so batching has no standalone economics); CEX USDT withdrawal as fallback to a
  bridge. Any route failure before the exploit leaves only the funded TRX gas float at risk (≈$3.5–$5.3).
