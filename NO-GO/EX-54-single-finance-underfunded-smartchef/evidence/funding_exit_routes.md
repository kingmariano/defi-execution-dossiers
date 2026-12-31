# EX-54 funding / exit routes (ETH treasury ↔ Cronos)

**Target:** Cronos EVM mainnet chain id 25. **Treasury:** Ethereum mainnet (ETH).
Quotes captured 2026-12-22 ~01:19–01:40 UTC at Cronos pin 113361692 (Ethereum ~26682660).
Prices: ETH $1479.62889, CRO $0.03262, SINGLE spot $0.0000214886 (VVS pair), USDC ≈ $1.

## ETH → Cronos (funding + gas)

### 1. Principal USDC (CCTP V2 Standard — free, native USDC)
- Ethereum: approve native USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` to
  **TokenMessengerV2 `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`** and call
  `depositForBurn(amount, destinationDomain=32, mintRecipient, burnToken=USDC,
  destinationCaller=0, maxFee=0, minFinalityThreshold=2000)`.
- Circle attestation (Iris API) → call `receiveMessage` on Cronos
  **MessageTransmitterV2 `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64`** (domain 32).
- **Fee:** 0 protocol fee for Standard Transfer (gas only: L1 approve+burn ~150k gas ×
  0.06 gwei ≈ $0.013; Cronos claim ~100k gas × 378.75 gwei ≈ 0.000038 CRO ≈ $0.000001).
  **Time:** ~13–19 min standard attestation (Cronos source Fast Transfer is N/A per Circle
  supported-chains table; Linea source Fast ~8s). **Minimum:** none (practical >$1 due gas).
- **Fallback:** Relay ETH→Cronos USDC.e (quote ~0.1–0.2% fee, ~1 s, deposit 10 bps/fixed) or
  Crypto.com App Bridge (centralized, KYC; supports Ethereum⇔Cronos ETH/USDC/DAI/CRO/WBTC/LINK;
  deposit fee 0%, withdrawal min USDC Cronos 0.36 per EEA table; service fee waived).
  Symbiosis is listed by Cronos docs as an independent bridge, but its live quote API returned
  400 "Oops! Try again" during this check — treat quote UNVERIFIED.

### 2. ETH → USDC on Ethereum (if treasury holds ETH)
- Uniswap V3 0.05% WETH/USDC `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`;
  QuoterV2 exactOutputSingle for 490 USDC = **0.3315983356064661 ETH** (≈$490.64 incl.
  0.05% fee + price impact). For 495 USDC = 0.335202316966238853 ETH (earlier quote).

### 3. Native USDC → bridged USDC.e used by VVS SINGLE pair
- VVS V3 pool `0xE3842941fEA3Ea1490696ab74640E263101da629` (factory
  `0x40aB11c64E9fF5368F09343Ac860dAfA34e14C35`, fee 100 = 0.01%), router
  `0x88d6757C6303f94B11Bfd23087383e871B938780`, `exactInputSingle(USDC_N→USDC.e, fee=100)`.
  Fork at pin: 500 native → **500.290536 bridged**; reverse 500 bridged → **499.900003
  native** (roundtrip −0.019997% / −$0.10). Fallback: two-hop via WCRO VVS V2 (~0.6% fee),
  or fund bridged USDC.e directly via Relay/Crypto.com (no V3 swap).

### 4. Gas token CRO
- **Primary decentralized:** Relay native ETH `0x000…0` → native CRO
  `0x000…0` on Cronos. Quote at pin: **0.001 ETH → 43.965544274862914984 CRO**
  (output $1.429584 vs input $1.47963; fees $0.023248 relayer incl. $0.022938 service +
  $0.005332 gas; total impact −3.27%; min output 41.767 CRO; time **1 s**).
  Gas needed for enter+exit ~1.2–1.5M gas × 378.75 gwei = **0.45–0.57 CRO (~$0.015–0.019)**.
  Leftover ~43.4 CRO (~$1.42) can be swapped to USDC on Cronos VVS (WCRO/native-USDC pool
  ~$95k; ~0.3% + gas) and returned via CCTP, or left as gas.
- **Fallbacks:** Crypto.com App withdraw CRO to Cronos (KYC, limits); 0.005 ETH→222.09 CRO
  Relay quote (fee $0.035, worse %); buy CRO with USDC on a Cronos DEX if you already have
  any CRO dust for the first swap; CEX route (Binance/OKX if Cronos CRO withdrawal enabled).

## Cronos → Ethereum → ETH (repatriation)

- **Bridged USDC.e → native USDC:** VVS V3 `exactInputSingle(USDC.e→USDC_N, fee=100)`
  (`500 → 499.900003` measured round trip; fee 0.01% + tick impact).
- **Native USDC Cronos → Ethereum:** CCTP V2 Standard (approve TokenMessengerV2 on Cronos,
  `depositForBurn` destinationDomain=0, minFinalityThreshold=2000; attestation ~13–19 min;
  claim `receiveMessage` on Ethereum ~100k gas × 0.06 gwei ≈ $0.01). Free protocol fee.
- **USDC → ETH on Ethereum:** Uniswap V3 0.05% WETH/USDC QuoterV2 exactInput:
  497.835211 USDC → **0.3365449680264966 WETH**; unwrap WETH→ETH.
- **Fallbacks:** Crypto.com App/CeX withdraw ETH mainnet; keep USDC on Ethereum if treasury
  accepts stables; Relay USDC→ETH mainnet (~0.1–0.2% fee, ~5 s).

## Net repatriated value (490 USDC budget path)

| Item | Value |
|---|---:|
| ETH in for 490 USDC (Uniswap V3 0.05%) | 0.3315983356064661 ETH = $490.6425 |
| Fork exploit gross profit (490 native full path) | +$7.835211 (497.835211 final native USDC) |
| Exit USDC → WETH (Uniswap V3 0.05%) | 0.3365449680264966 ETH = $497.9617 |
| P&L from ETH in → ETH out (after 0.10% Uniswap round trip) | **+$7.3192** |
| CRO gas acquisition + swap-back round trip | −$0.0543 |
| CCTP/L1/L2 gas | −$0.0400 |
| **Net before capital carry** | **+$7.2249** |
| 5%/yr carry on $490 for 24.46 days | −$1.6419 |
| **Net after 5% carry** | **+$5.5829** (at 8% carry: −$2.627 → **+$4.598**, below $5) |

**All-in minimum capital:** 490 USDC principal ($490.64 ETH in) + 0.001 ETH CRO top-up
($1.48) + CCTP/gas ~$0.05 ≈ **$492.17** (fits $500). Capital is not the blocker; the
24.46-day lock and price/arbitrage risk are.

**Note on the 24-day market risk:** the exploit profit is only +$7.84 at 490 spend under
the fork's frozen-reserve assumption. At the fork pin the buy pumps SINGLE in the
$4,367-TVL pair; a price-normalising arbitrageur (independent negative control) leaves the
attacker with **−$151.32** on a 500 USDC spend. Mark-to-market at pre-trade spot after
rewards is **−$83.75**; break-even requires external SINGLE price +48.4% / zero arbitrage.
