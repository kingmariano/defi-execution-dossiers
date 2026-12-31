# EX-53 funding / exit routes (ETH treasury ↔ Linea)

**Target:** Linea mainnet chain id 59144. **Treasury chain:** Ethereum mainnet (ETH).
All quotes captured 2026-12-22 ~01:14–01:40 UTC at pins (Linea 32957423, Ethereum ~26682600).
Prices: ETH $1479.62889 (DefiLlama ts 1797902084), USDC $0.99971, USDT $0.99926.

## ETH → Linea (funding + gas)

### 1. Stablecoin principal: ETH → USDC + USDT on Ethereum → Across → Linea
- **ETH → 12.000000 USDC:** Uniswap V3 0.05% WETH/USDC pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`; QuoterV2 exactOutputSingle =
  **0.008120555032132187 ETH** (fee/impact embedded).
- **ETH → 481.000000 USDT:** Uniswap V3 0.05% WETH/USDT pool
  `0x11b815efB8f581194ae79006d24E0d814B7697F6`; QuoterV2 exactOutputSingle =
  **0.3252093747772996 ETH**.
- Sum stable swap input = **0.3333299298094318 ETH**; plus Across input fees
  (15,535 atomic USDC + 61,098 atomic USDT = $0.076633 ≈ 0.000051791 ETH) → **0.3333817218503401 ETH = $493.28**.
  Mainnet gas ~0.06 gwei (0.00003 ETH ≈ $0.044 for the L1 txs).
- **Across SpokePool:** Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` →
  Linea `0x7E63A5f1a8F0B4d0934B2f2327DAED3F6bb2ee75`.
  Suggested fees at pin: 12 USDC fee 15,535 atomic, **time ~1 s**, min deposit 0.500133;
  481 USDT fee 61,098 atomic, **time ~2 s**, min deposit 0.500353. `isAmountTooLow=false`.
  Failure modes: relayer exclusivity/price drift; fallback re-quote or Linea native bridge/CCTP.
- **Fallbacks:**
  - **USDC:** Linea native bridge uses CCTP V2 (Ethereum TokenMessengerV2
    `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`, domain 0 → Linea domain 11). Standard
    transfer is free (gas only), ~13–19 min attestation, manual claim on Linea needs gas.
  - **USDT:** USDT is not CCTP. Across is the verified cheap route. Relay quote
    0.34 ETH → USDT-on-Linea is available (earlier quote ~$0.60 fee, ~1 s); or swap
    USDC→USDT on Linea DEX (slippage; avoid the tiny $18.8k USDC/USDT PCL pool for
    large size). A CEX withdrawal (Binance/Crypto.com/OKX supporting Linea USDT) is a
    KYC fallback.
- **Gas token ETH on Linea:**
  - **Relay native ETH (recommended, no gas needed on destination):** 0.001 ETH
    (`0x000…0`) → 0.000980624847757108 ETH on Linea (fee ≈ $0.0287, time ~1 s);
    0.003 ETH → 0.002959833292702299 ETH (output $4.374443 vs input $4.438887,
    gas $0.0056 + relayer $0.0594, time ~1 s). 0.001 ETH suffices at recommended
    0.1 gwei gas (5.6M gas = 0.00056 ETH); 0.003 ETH covers 0.5 gwei (0.0028 ETH).
  - **Across WETH:** 0.001 ETH WETH → Linea WETH quote: total fee 10,380,498,165,832 wei
    (0.00001038 ETH ≈ $0.015), time ~2 s, min deposit 0.000338 ETH; unwrap WETH→ETH on
    Linea requires gas, so Relay native ETH is cleaner.
  - **Linea official native bridge:** L1MessageService `0xd19d4B5d358258f05D7B411E21A1460D11B0876F`;
    L1→L2 postman fee sponsored for <250k gas, L1 gas only (~0.00002 ETH); ~20 min.

## Linea → Ethereum → ETH (repatriation)

- **Exit tokens:** helper returns 14,138,253 atomic USDC (≈$14.14) + 489,344,297 atomic USDT
  (≈$489.09). Across Linea→Ethereum SpokePool fees at pin: USDC 17,759 atomic (~$0.0178,
  7 s), USDT 85,471 atomic (~$0.0855, 8 s). Net on Ethereum:
  14,120,494 USDC units + 489,258,826 USDT units.
- **USDC/USDT → WETH on Ethereum** via Uniswap V3 0.05% pools (same addresses as above):
  QuoterV2 exactInput quotes: 14.120494 USDC → 0.0095459529 ETH;
  489.258826 USDT → 0.3304440151 ETH; **total 0.3399899680420774 ETH = $503.06** at pin.
  Unwrap WETH to native ETH. L1 gas ~0.06 gwei, negligible.
- **Fallbacks:** bridge USDC via CCTP V2 Linea→Ethereum Standard (free, 13–19 min, claim on
  Ethereum); hold USDC/USDT on Ethereum if treasury accepts stables; Linea native bridge ERC-20
  has 0.001 ETH anti-DDOS + slow proof (~2–12 h), so avoid.
- **Escape hatch if bridge fails:** exit tokens sit on Linea; swap USDC/USDT→WETH on deep
  Linea DEX pools (PancakeSwap/VVS/SyncSwap) then Relay/Across ETH→Ethereum, or hold
  stablecoins on Linea.

## Net repatriated value (own $493 + Aave flashloan, helper gross +13.048598)

Helper also borrows 55 USDC + 2,455 USDT from Aave V3 Linea Pool
`0xc47b8C00b0f69a36fa203Ffeac0334874574a8Ac` (premium 5 bps = $1.255) atomically; helper
returns 14,194,229 USDC units + 491,854,369 USDT units after repaying Aave.

| Item | USD at pin |
|---|---:|
| ETH in for 12 USDC + 481 USDT incl. Across input fees | 0.3320395 ETH = $491.30 |
| Exit tokens after Across fees (14,176,401 USDC + 491,768,458 USDT) → WETH | 0.34034669 ETH = $503.59 |
| Stable P&L after funding/exit swap + Across fees | +$12.292 |
| Linea gas 5.6M × 0.1 gwei (recommended legacy gas) | −$0.829 |
| Linea gas 5.6M × 0.5 gwei (network estimate) | −$4.143 |
| Linea gas 5.6M × 0.7 gwei | −$5.800 |
| L1/L2 other gas (~0.00004 ETH) | −$0.059 |
| Relay gas-ETH bridge fee (conservative 0.003 ETH top-up) | −$0.059 |
| **Net now at 0.1 gwei / 0.5 gwei / 0.7 gwei** | **+$11.34 / +$8.03 / +$6.37** |
| Break-even gas price for $5 net | ~0.866 gwei |

**All-in capital:** 0.3320395 ETH ($491.30, incl. stable swap + Across input fees) +
0.001 ETH gas top-up ($1.48) = **$492.77**; at 0.5 gwei 0.003 ETH top-up = **$495.73**. Both
≤ $500. Flashloan borrow is repaid atomically from the sweep output (fee $1.255 paid from
profit). Top-up residual ETH after gas stays in wallet on Linea (can be swapped/bridged back).

**Flashloan feasibility proof:** Aave V3 Linea Pool `0xc47b…a8Ac` (codehash
`0xfc2e5683…41f7b26`; impl `0xb077ca6f…4cf1bfc2`; `FLASHLOAN_PREMIUM_TOTAL=5` bps);
aToken USDC balance 298,673.824311, aUSDT 85,293.312035 at pin; fork `EX53Flash` test
`test_FlashLoan` (55 USDC + 2,455 USDT borrowed) returns profit 13,048,598 units after
repayment. No-flashloan helper profit is 10,482,550 units. Acquisition-only / LP-receipt /
collateralised-loop variants are unnecessary; non-atomic not needed because exploit is
atomic. Larger borrows (e.g. total pair $5k) have lower marginal gross after 0.05% fee.

## Why not the single-token path?
Single-USDC path max 310 USDC → +$8.633 gross, but requires only USDC (one bridge/swap);
net after ~$0.7 gas and ~$0.2 swap/Across ≈ $7.7 at 0.1gwei. Pair path + flashloan yields ~$11.34 net at 0.1 gwei
and captures ~$13.05 gross due to the asymmetric USDT-heavy split (hypervisor/pool asymmetry).
Both corroborate the finding; pair path is optimized within $500.
