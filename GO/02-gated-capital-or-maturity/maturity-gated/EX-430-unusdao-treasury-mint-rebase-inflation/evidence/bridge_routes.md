# EX-430 cross-chain funding / repatriation (ETH treasury) — live quotes 2026-12-31

Raw quotes: `lifi_quotes_usdt_busd.json`, `lifi_quotes_eth_bnb_usdt.json`. All quotes read-only,
dummy address `0x000…0001`, no tx signed/broadcast.

## ETH → BSC (gas token BNB)
- Primary: **LiFi aggregator → Relay depository** native ETH (Ethereum) → native BNB (BSC).
  - `0.001 ETH` ($1.6149) → `0.003378079587323911 BNB` ($1.5791), `tool=relaydepository`, est. **1 s**, fees: LiFi fixed $0.0040 + relayer gas $0.0007 + relayer service $0.0258 = $0.0305; source Ethereum tx gas cost $0.2838 (SEND gasCosts). Total upfront outlay ≈ **$1.8987** for 0.003378 BNB; network fee overhead ≈ $0.3196 vs BNB market value.
  - `0.002 ETH` ($3.2299) → `0.006798578955275812 BNB` ($3.1780), same 1 s, fees LiFi $0.0081+relayer gas $0.0007+service $0.0316=$0.0404, source gas $0.2838, total outlay $3.5137, overhead $0.3357. Needed only at max N≈5500 (gas ~0.0036 BNB).
  - Residual BNB sweep back to ETH: Relay/LiFi `0.002 BNB` ($0.9349) → `0.000534156917401313 ETH` ($0.8626), est. 4 s, fees LiFi $0.0023+relayer gas $0.0447+service $0.0220=$0.0690, source gas $0.0097 → fixed sweep cost ≈$0.08.
- Fallback: LiFi `0.005 ETH` → `0.01723725 BNB` via **LayerSwap**, est. 20 s, fees $0.0274 total; CEX Binance ETH→BNB BSC withdrawal (KYC; fee/min UNVERIFIED); Stargate/LayerZero route (quote not fetched; UNVERIFIED). Notes: `Relay quote/v2` rate-limits without API key; LiFi route succeeded live.
- Gas token acquired: BNB covers exploit deployment+run (~0.00217 BNB at N=3186) plus approve/swap/bridge BSC gas (~0.000035 BNB); 0.001 ETH quote covers through N≈5000. Min capital $1.90.

## BSC → ETH (profit asset BUSD)
- Step 1: swap **BUSD → USDT** on PancakeSwap V2 pair `0x7efaef62fddcca950418312c6c91aef321375a00`
  (token0 USDT `1,357,635.8868321227`; token1 BUSD `1,355,784.5001645933`; 0.25% fee).
  Live quote: 1 BUSD→0.998861 USDT; 6 BUSD→5.993146 USDT; 8 BUSD→7.990850 USDT; 50 BUSD→49.941269 USDT (negligible impact; BUSD depeg ~0.1%, fee cancels premium).
- Step 2: bridge **USDT BSC → USDT Ethereum** via LiFi → **Relay**:
  - `6 USDT` ($5.9955) → `5.869819 USDT` ($5.8652), est. 5 s, fees LiFi $0.0150 + relayer gas $0.0891 + service $0.0260 = $0.1301; BSC source gas `$0.0107` (459k gas). toAmountMin 5.840470 USDT.
  - `8 USDT` ($7.9939) → `7.862824 USDT` ($7.8566), est. 5 s, fees $0.1371.
  - `10 USDT` ($9.9924) → `9.856413 USDT` ($9.8486), est. 5 s, fees $0.1438.
  - `20 USDT` → 19.821416 USDT (fees $0.1784); `50 USDT` → 49.715795 USDT (fees $0.2839).
  - Fallback direct BUSD BSC→USDT ETH via LiFi LayerSwap: `5 BUSD` ($4.9991) → `4.833085 USDT` ($4.8293), est. 26 s, fees $0.1711 (LayerSwap 3.18% + LiFi fixed), worse.
  - CEX fallback: deposit USDT BSC to Binance, withdraw USDT ERC20/ETH; KYC/min/fee UNVERIFIED, likely min ≥10 USDT/fixed fee ≥$0.5; not used in base economy.
- Step 3: optional leftover BNB sweep via Relay (above) to avoid stranding residual; base model credits residual BNB value and charges ~$0.082 sweep cost.

## Net economics used in `economics_calc.json`
- Entry overhead: `(0.001 ETH value $1.6149 − BNB received $1.5791) + $0.2838 L1 gas + $0.082 residual sweep = $0.4016` (for N where 0.001 ETH funding suffices; `$0.4177` for 0.002 ETH at max plan).
- Exit cost at maturity N=3186 gross $6.5772: BUSD/USDT swap 0.25% = $0.01644; USDT bridge interpolated $0.1342; extra BSC gas $0.0145 (710k gas) → $0.1652. Total all-in exit+funding fixed ≈$0.5668 + exploit gas $1.0098.
- If residual BNB is not swept (worst-case stranded ~$0.44), add ~$0.44; maturity shifts later ~25–30 epochs (~2 days).
