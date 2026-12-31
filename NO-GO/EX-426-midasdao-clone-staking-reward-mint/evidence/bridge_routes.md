# EX-426 MidasDAO — ETH treasury <-> Avalanche funding / repatriation

## ETH -> Avalanche C-Chain (chain 43114)
- **Canonical Avalanche Bridge (Core, `app.core.app` / bridge.avax.network)**: Ethereum ETH/USDC/USDT -> Avalanche native AVAX or bridged assets; fee ~0.1% (min fee) + gas; minutes to ~10-20 min; minimum small ($1-$5 practical). For this finding only ~$0.22 AVAX gas + $0.0006 CROWN purchase is needed; bridge/exit fixed costs already exceed any max gross exit ($0.099).
- **Stargate v2 / LayerZero**: Ethereum ETH/USDC -> Avalanche AVAX/USDC; ~seconds-minutes; fee gas + ~0.06-0.1%; fallback.
- **Relay / Li.Fi aggregators**: live quote API blocked in this session (Relay returned UNAUTHORIZED_QUOTE without key; Li.Fi returned rate limit) — quotes UNVERIFIED; route contract Relay deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum exists.
- **Gas-token acquisition**: AVAX is received directly in native form via Avalanche Bridge/Stargate or CEX withdrawal (fallback); DEX WAVAX/USDC price $5.623/AVAX at pin.

## Avalanche -> ETH (profit repatriation)
- Profit asset path: CROWN -> MIM (CROWN/MIM pair 0x089a... only 6.635 MIM) -> WAVAX (WAVAX/MIM pair 0x7816... 426 MIM/WAVAX) -> USDC (WAVAX/USDC pair 0xf400... 29,458 WAVAX / 165,642 USDC) -> Avalanche Bridge or Stargate USDC -> Ethereum. Fixed bridge fee ~$0.10-$2 + L1 gas; expected profit is negative before any bridge, and net repatriated value today is **$0**.
- **Fallback**: swap to WAVAX/AVAX and bridge native via Avalanche Bridge; or CEX AVAX withdrawal (KYC/min limits).
- **Live quote status**: UNVERIFIED — Relay/Li.Fi quote endpoints rejected/rate-limited (no key). Route names/contracts verified from docs; no live quote captured. Since max realizable value is $0, bridge economics do not change the verdict.
