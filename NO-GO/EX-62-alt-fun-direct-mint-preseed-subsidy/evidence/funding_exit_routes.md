# EX-62 cross-chain funding / repatriation routes (ETH treasury → HyperEVM → ETH)

State timestamp 2026-12-22T01:35Z; HyperEVM pin 54,538,575; HYPE ≈ $64.35
(HyperCore spot HYPE mid 64.3535 / @107 64.374 at check); ETH ≈ $1,478.93.
Profit asset on HyperEVM = USDC (after selling token/LT) or HYPE gas leftover;
no live Graduating token, so nothing to repatriate now. Raw quotes `bridge_quotes.json`.

## ETH → HyperEVM

| Route | Asset | Amount | Fee / impact | Output | Time | Minimum | Risk / fallback |
|---|---|---:|---|---|---|---|---|
| Relay (live quote) | native ETH → native HYPE | 0.01 ETH ($14.79) | relayer 0.0000344744 ETH + L1 gas 0.0000037122 ETH = $0.1110 (0.75%) | 0.2279186925 HYPE ($14.68) | ~2 s | minOut 0.2233603187 HYPE; 1.99% slippage | deposit to `0x4cd00e387622c35bddb9b4c962c136462338bc31` on chain 1; fallback official Hyperliquid bridge/CCTP/CEX |
| Hyperliquid legacy bridge (fallback) | native USDC on Arbitrum → HyperCore USDC | ≥5 USDC | Arbitrum gas only (<1 min); min 5 USDC, <5 lost forever | USDC on HyperCore | <1 min | 5 USDC | Bridge2 Arbitrum `0x2df1c51e09aecf9cacb7bc98cb1742757f163df7` (code verified 19,394 B); then move to HyperEVM via CoreDepositWallet `0x6b9e773128f453f5c2c60935ee2de2cbc5390a24` / system `0x2000...0000` (USDC) or HyperCore→HyperEVM transfer; CCTP preferred per Hyperliquid docs. Arbitrum USDC must first come from Ethereum/CEX via Relay/Across. |
| CEX fallback | USDC/HYPE | any | withdrawal fee/KYC | HyperEVM/HyperCore | minutes-hours | exchange min | custody/regulatory risk |

Gas token acquisition: need native HYPE on HyperEVM. Either receive HYPE directly via
Relay 1→999 (above; 0.01 ETH gives 0.2279 HYPE — covers >1M gas at 100M wei/gas
≈0.0001 HYPE), or bridge USDC then swap USDC→HYPE on HyperSwap V2 USDC/WHYPE pair
`0x3212945caaeeb8b9294fff87b191f8df7c7e8641` / router `0xb4a9c4e6...1240a`.
HyperEVM baseFee at pin = 100,000,000 wei (0.1 gwei); 2.25M gas exact-source POC
= 0.000225 HYPE ≈ **$0.0145**. Live exploit tx likely 1–3M gas (~$0.006–$0.02).

## HyperEVM → ETH

| Route | Asset | Amount | Fee / impact | Output | Time | Minimum | Risk / fallback |
|---|---|---:|---|---|---|---|---|
| Relay (live quote) | native HYPE → native ETH | 0.01 HYPE (~$0.64) | relayer 0.0004143168 HYPE + gas 0.0000126422 HYPE = $0.02667 (4.54%) | 0.0004157817 ETH | ~4 s | minOut 0.0003974874 ETH | small-amount fixed fee dominates; fallback Hyperliquid bridge/CEX |
| Relay (live quote) | native HYPE → native ETH | 0.001 HYPE (~$0.064) | fee $0.0250 (39.24%) | 0.0000264629 ETH | ~4 s | minOut 0.0000251556 ETH | fixed fee exceeds value |
| Hyperliquid bridge back | USDC on HyperCore → USDC on Arbitrum | ≥5 USDC | validator-signed Hyperliquid withdrawal, 3–4 min; min 5 USDC; no Arbitrum tx | USDC on Arbitrum | 3–4 min | 5 USDC | requires Hyperliquid account/signature; then Arbitrum USDC→Ethereum via Relay (0.001 ETH quote $0.025 fee) or CEX |
| CEX fallback | USDC/HYPE | any | withdrawal fee/KYC | Arbitrum/Ethereum | minutes-hours | exchange min | custody risk |

## Net repatriated value

- Max subsidy at a $9,000 graduation: **$0.90** (1 bp × $9,000); harness rate-pumped
  state ($14,400) gives **$1.44**. Even in the best case, Relay ETH→HYPE fee ($0.11
  on 0.01 ETH) + HYPE→ETH fee ($0.027) + sell/swap fees (~$0.01–$0.03) leave < ~$0.75.
- **< $5 threshold on its own** and no live trigger; forcing a graduation by buying
  NOPONS from 12.4% to 100% costs ~$7,940 USDC and loses ~$2,300 after locked LP.
- Gas token capital: bridge ~0.01 ETH (~$14.79) for 0.228 HYPE; leftover HYPE can be
  swapped/bridged back but fee ~$0.025+; or fund only ~0.001 ETH (~$0.03 fee) if Relay
  min supports. Token/LT acquisition needs ≥$10 USDC buy + ≥$10 USDC LT mint
  (BounceTech minTransactionSize 10 USDC); total ~$20–$21 capital + bridge.
- Conclusion: no economical ETH→HyperEVM→ETH repatriation for the <$1.5 upside; NO-GO.
