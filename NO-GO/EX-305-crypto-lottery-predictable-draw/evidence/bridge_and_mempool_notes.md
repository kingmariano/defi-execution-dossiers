# EX-305 cross-chain funding/repatriation and private-order notes (state checked 2026-12-30)

Treasury chain = Ethereum. All quotes below are read-only/live or documented fallbacks; no tx sent.

## ETH -> target chain (gas token + exploit working capital)
- Polygon (137): Relay or LiFi/LayerSwap native ETH -> POL; Across SpokePool 0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5 (USDC route quote via app.across.to: 1 USDC ETH->Polygon relay fee 4,843 units = $0.004843, fill ~1s, isAmountTooLow=false). Fallback: Squid/Jumper, Stargate, or a CEX POL withdrawal. Need 4.16 POL (ticket 1 + topup 3.16) + ~0.41 POL gas ≈ 4.57 POL (~$0.246).
- Celo (42220): Relay or LiFi (Celo is supported by Relay/LiFi chains lists) ETH -> CELO; Across quote endpoint returned ROUTE_NOT_ENABLED for Celo USDC at check time. Fallback: Squid/Jumper (Celo supported), CEX CELO withdrawal. Need 9 CELO (ticket 1 + topup 8) + ~0.30 CELO gas ≈ 9.30 CELO (~$0.459).
- Avalanche (43114): Relay/LiFi/Across/Stargate native ETH -> AVAX; Across USDC route quote: 1 USDC ETH->Avalanche relay fee 21,233 units = $0.021233; fallback native route via Relay/LiFi or CEX AVAX withdrawal. Need 0.40 AVAX (ticket 0.05 + topup 0.35) + ~0.03 AVAX gas ≈ 0.43 AVAX (~$2.369).

## Target chain -> ETH (profit repatriation)
- Polygon: swap POL -> USDC on QuickSwap/Uniswap V3, bridge USDC via Across SpokePool 0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096 (live suggested-fee quote 1 USDC Polygon->Ethereum = 11,378 units = $0.011378, ~7s) or LiFi/Relay; fallback CEX POL deposit.
- Celo: swap CELO -> USDC (Uniswap V3/Ubeswap), bridge via Relay/LiFi/Squid (Across Celo route disabled at check time); fallback CEX CELO/USDC deposit.
- Avalanche: swap AVAX -> USDC on Trader Joe/Uniswap V3, bridge via Across destination spoke 0xFE9D541c92E4e90437C7152A00244886dE37a658 (1 USDC Avalanche->Ethereum quote 11,378 units = $0.011378, ~7s) or Relay/LiFi/Stargate; fallback CEX AVAX deposit.
- Cost conclusion: even charging $0 for all bridges, net after gas is $0.7162; subtracting ~$0.06 estimated bridge/DEX gas leaves ~$0.656. Gross $0.9153 < $5; NO-GO does not depend on quote precision. LiFi API returned HTTP 429 ("Rate limit exceeded, retry in 1 hour") and Relay /quote returned 429 requiring /quote/v3 API key during this check, so native-route live quotes are UNVERIFIED; Across USDC route quotes saved in across_quotes.json.

## Private mempool / ordering
- Polygon: no canonical Flashbots Protect/MEV Blocker on Polygon PoS; use bloXroute Protect Polygon https://polygon.rpc.blxrbdn.com (or private validator RPC) via PRIVATE_RPC_URL. Public-mempool copycat can see pwn(secret) and front-run nextGame; atomic single tx; worst-case loss = gas + deployment (~$0.02-0.05) plus tiny working capital at risk if front-run.
- Celo: OP-stack sequencer; no canonical public private relay; submit directly to sequencer RPC / private provider via PRIVATE_RPC_URL; single atomic tx.
- Avalanche: no canonical Flashbots relay; use private provider RPC via PRIVATE_RPC_URL or direct validator endpoint; single atomic tx.
- Non-EVM none (all three EVM).
