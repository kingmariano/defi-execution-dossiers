# EX-60 — Funding, gas-token and profit exit routes (Ethereum treasury ↔ Robinhood Chain)

Treasury chain: Ethereum mainnet (chain id 1). Target chain: Robinhood Chain (Arbitrum Nitro dedicated chain, chain id 4663, ETH native gas token).
Live quotes captured 2026-12-22 ~01:25–01:35 UTC, saved in `bridge_quotes.json`. Prices: ETH $1,478.7689 (DefiLlama), USDG $1.000098 (DefiLlama `robinhood:0x5fc5...`).

## ETH → Robinhood Chain (gas token + optional capital)
1. **Primary fast route — Across v3** (read-only API quote, `eth_to_robinhood_*`):
   - Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood SpokePool `0xD29C85F15DF544bA632C9E25829fd29d767d7978`.
   - Asset: native ETH input → WETH output `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` (unwrap via WETH.withdraw for native gas ETH).
   - Live quotes:
     - 0.001 ETH: fee `0.000004650128091693 ETH` (0.465%; fixed gas component), output `0.000995349871908307 ETH/WETH`, fill ~2 s, min deposit `0.000338205750850587 ETH` (~$0.50), max instant `140.308712394145483598 ETH`.
     - 0.01 ETH: fee `0.000005299097924436 ETH` (0.053%), output `0.009994700902075564 ETH/WETH`, fill ~2 s.
     - 0.1 ETH: fee `0.000011310347924436 ETH` (0.0113%), output `0.099988689652075564 ETH/WETH`, fill ~2 s.
   - Funding fee used in economics (0.001 ETH for gas): **$0.00688** (output 0.00099535 ETH covers ~18 buys at conservative 250k gas + 0.1 gwei tip).
2. **Fallback canonical Arbitrum bridge** (docs.robinhood.com/chain/bridging + /protocol-contracts; verified in EX-43):
   - Ethereum L1 Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector `0x439370b1`, L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`; delivers native ETH on Robinhood.
   - Time ~10 minutes; fee = L1 gas only (~$0.01 at 0.06–0.08 gwei, ~150k gas); no protocol minimum; if L2 retryable ticket fails, redeem manually within 7 days.
3. **Other fallbacks**: Relay, LayerZero/Stargate, Chainlink CCIP/Transporter, LiFi/0x, or CEX withdrawal (KYC/custody; not priced).

**Gas token acquisition:** ETH is native gas on Robinhood. Across delivers WETH (unwrap once with `WETH.withdraw(amount)`), or canonical `depositEth` delivers native ETH directly. No faucet/swap needed.
- Pinned base fee 20,044,000 wei (0.020044 gwei); docs: fee = L2 execution base fee + L1 data fee + optional PGA tip (`maxPriorityFeePerGas`). 18 buys × 250k gas conservative = 4.5M gas → L2 execution `0.00009020 ETH` ($0.133) + 0.1 gwei tip budget `0.00045 ETH` ($0.665) = **$0.799**.

## Robinhood Chain → Ethereum (profit repatriation)
1. **Primary — Across USDG → Ethereum USDC** (exact quotes in `bridge_quotes.json`):
   - Robinhood SpokePool `0xD29C85F15DF544bA632C9E25829fd29d767d7978` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`.
   - Input USDG `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` (6 dec) → output USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` (6 dec).
   - 653,787,032 raw USDG (next-zero sweep gross): output `653,314,832` raw USDC (`653.314832 USDC`), fee `472,200` raw USDG (`0.4722 USDG` = 0.0722%), fill ~8 s, min `500,137` raw (`$0.50`), max instant `439,362,543,184` raw (~439,362 USDG).
   - 3,552,376,611 raw USDG (full-vest sweep gross): output `3,549,875,572` raw USDC, fee `2,501,039` raw USDG (0.0704%), fill ~8 s.
   - 1,000 USDG: output `999.286560 USDC`, fee `0.713440 USDG` (0.0713%).
   - Then on Ethereum swap USDC→WETH/ETH via Uniswap V3 0.05% USDC/WETH pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (0.05% fee + ~$0.01 L1 gas); unwrap WETH to ETH.
2. **Fallback A — swap USDG→WETH on Robinhood then Across WETH→Ethereum**: Uniswap V3 USDG/WETH 0.01% pool ~$8M liquidity per EX-43 explorer evidence (not re-quoted here); Across ETH/WETH Robinhood→Ethereum ~2 s, 0.01 ETH quote fee ~0.053% (not separately fetched). Better/worse: adds DEX swap/slippage but avoids USDG-specific route dependency.
3. **Fallback B — canonical withdrawal**: initiate withdrawal on Robinhood L2 → wait **7-day challenge period** → claim on Ethereum via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`; L1 claim gas only; too slow for immediate treasury cycle.
4. **Fallback C — Relay/LiFi/0x/CEX**: fast/intent routes or exchange off-ramp; not quoted (Relay API returned RATE_LIMITED without key; not relied on).

## Net repatriated value (all costs priced)
| Path | Gross USDG | Across output USDC | Across fee USDG | Mainnet USDC→ETH fee | L1 gas | L2 gas+0.1 gwei tip | Funding fee (0.001 ETH) | **Net USD** |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Next-zero sweep (18 auctions, 36.34 h) | 653.787032 | 653.314832 | 0.472200 | 0.326657 (0.05%) | 0.0100 | 0.798828 | 0.006876 | **$652.1725** |
| Full-vest sweep (18 auctions, max current streams) | 3,552.376611 | 3,549.875572 | 2.501039 | 1.774938 (0.05%) | 0.0100 | 0.798828 | 0.006876 | **$3,547.2849** |

*Full-vest net assumes one zero-price buy per value-bearing auction after full stream vest (~5.93–7 days) with no competition; repeated daily sweeps if competing add ~$5 gas/tips. Next-zero sweep assumes no preemption; observed active buyers are a high-likelihood race risk (§3/§8).*
