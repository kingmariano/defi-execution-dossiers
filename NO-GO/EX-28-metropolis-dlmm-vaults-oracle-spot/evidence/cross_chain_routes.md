# EX-28 — ETH treasury ⇄ Sonic routing (checked 2026-12-22, quotes in `relay_quotes.json`)

No keys/secrets stored. Public endpoints used: `https://sonic-rpc.publicnode.com`, `https://ethereum-rpc.publicnode.com`, Relay API `https://api.relay.link/quote` (live quotes captured 2026-12-22).

## ETH → Sonic (funding + gas token + assets)

- **Primary bridge — Relay (relay.link) solver bridge, live quotes:**
  - Ethereum USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` → Sonic USDC `0x29219dd400f2bF60E5a23d13Be72B486D4038894`.
    - 300 USDC → 299.709925 USDC; total impact **-$0.290889 (-0.10%)**; fees relayer $0.28999 + gas $0.01885; timeEstimate 1; minOut 284.724429 USDC (0.5% slippage).
    - 20,000 USDC → 19,981.97968 USDC; impact -$18.014896 (-0.09%); timeEstimate 24; minOut 18,982.880696 USDC.
  - Ethereum WBTC `0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599` → Sonic WBTC `0x0555E30da8f98308EdB960aa94C0Db47230d2B9c`: 10,000 sats → 9,925 sats; impact -$0.021865 (-0.49%), gas $0.1076 + relayer $0.0251; timeEstimate 1; minOut 9,429 sats.
  - Native ETH → native S: 0.1 ETH → 6,145.449307 S; impact -$0.896974 (-0.60%); timeEstimate 1.
  - Exact deposit contract/calldata is returned per quote in Relay `steps`; use the quote API at execution time and verify chainId 146 / token addresses / minOut.
  - **Fallbacks:** Stargate/LayerZero and Sonic Gateway routes were not live-quoted here (UNVERIFIED); Relay has been the verified deep route in this package. CEX fallback not verified.
- **Gas token S acquisition:** gas is dust (Sonic gas price 55 gwei; measured attack gas ~9.17M → 0.000504 S ≈ **$0.000012** at S ≈ $0.024). Options: (a) swap a tiny amount of bridged USDC → wS/S on Sonic (wS/USDC pools 0x3249... etc, ~$115k top pool, ~$158k total, live DexScreener), or (b) bridge native S with a small ETH amount via Relay (quote above). For a $300–500 strategy, bridging the USDC and swapping ~$1–2 to S is cheaper than a 0.1 ETH native quote.
- **USSD acquisition (deposit asset):** Metropolis LB pair `0x12F1CaCDA05242ccfe4c7139a46b8545bD2b2537` (`tokenX=USSD`, `tokenY=USDC`, binStep 1, activeId 8,112,282 at pin; token balances at pin 17,227.7865 USSD / 7,249.124734 USDC). Fork-tested direct LB swaps at pin:
  - 300 USDC → 300.029203773 USSD; 1,000 USDC → 1,000.097346 USSD; 5,000 USDC → 5,000.301313 USSD; 10,000 USDC → 10,000.018003 USSD.
  - 20,000 USDC → USSD **reverts out-of-liquidity** (pair lacks enough USSD); split across USSD/wS pair `0x361F5533...` (1,079.98 USSD / 212,990.64 wS at pin) + secondary pools if larger size; aggregate exit capacity UNVERIFIED.
- **WBTC acquisition (manipulation asset, 9,000 sats ≈ $4.03):** bridge 10,000 sats WBTC direct via Relay (quote above; 9,925 sats received) or swap USDC→WBTC on Metropolis pair `0x0F3cd669e95e03B9f4d76a8D412b40ffa9699420` (tokenX WBTC, tokenY USDC, binStep 4, activeId 8,403,887; only 47,379 sats WBTC / 11.653556 USDC at pin → thin; Relay bridge preferred).

## Sonic → ETH (profit + capital repatriation)

- **USSD → USDC:** Metropolis LB pair `0x12F1CaCDA05242ccfe4c7139a46b8545bD2b2537` (`swap(true,to)` after transferring USSD to pair). Fork-tested at pin:
  - 86 USSD → 85.974431 USDC; 300 USSD → 299.910807 USDC; 1,000 USSD → 999.702693 USDC; 5,000 USSD → 4,998.311586 USDC; 7,000 USSD → 6,997.147054 USDC (~0.036% loss).
  - 18,816 USSD sell **reverts** (pair USDC side only 7,249 USDC) — caps large-size exit through primary pair; secondary USSD/wS pair 0x361F (≈$5.1k wS side) can absorb additional but aggregate cap UNVERIFIED (~7–12k USSD).
- **USDC Sonic → Ethereum (Relay live quotes):**
  - 300 USDC → 299.667938 USDC; impact **-$0.331988 (-0.11%)**; timeEstimate 4; minOut 284.684542 USDC.
  - 200 USDC → 199.764647 USDC; impact -$0.234684 (-0.12%).
  - 50 USDC → 49.914329 USDC; impact -$0.085645 (-0.17%).
  - 20,000 USDC → 19,979.964329 USDC; impact -$20.029640 (-0.10%); timeEstimate 4.
- **WBTC Sonic → Ethereum (Relay live quotes):**
  - 10,000 sats (0.0001 WBTC, $4.51) → 9,648 sats ($4.325); impact -$0.180893 (-4.01%); timeEstimate 4.
  - 500,000 sats (0.005 WBTC, $225.12) → 496,746 sats ($222.705); impact -$2.409983 (-1.07%); timeEstimate 4.
  - 2,400,000 sats (0.024 WBTC, $1,080.55) → 2,363,718 sats ($1,059.72); impact -$20.831625 (-1.93%); timeEstimate 4.
  - Then swap Ethereum WBTC→WETH/USDC on Ethereum (Uniswap V3, ~$0.05% pool; tiny gas at ~0.08 gwei) if treasury must be ETH/stable.
- **Net repatriated value:** for tested d=300 USSD attack: attack net 9.52 USSD; estimated inbound USDC/BTC bridge ~$0.43 + exit WBTC bridge ~$2.4 + USSD swap ~$0.03 + USDC out ~$0.10 → **~$6.4 estimated all-in net** (fits $500: capital ~300 USSD + 9,000 sats WBTC ≈ $304.5 plus fees). For d=7,000: attack net 46.04 USSD, outY 5,952 USSD, outX 2,441,389 sats; estimated bridge/exit ~$29 → all-in ~$7.3. All-in optimum in the size model ≈ **$13.5 at d≈2,687** (capital ~$2,700, capital-gated >$500). Gross dossier-size d=20,000 attack net 50.28 USSD is **not exit-feasible** through primary USSD/USDC pair (outY 18,816 USSD; 20k USDC buy and 18.8k USSD sell revert). See `calculations.txt` for arithmetic and assumptions.
