# EX-422 bridge / funding / repatriation (Avalanche C-Chain, chainId 43114)

Raw evidence: `bridge_quotes_fresh.json` (live LI.FI attempts at 00:35 UTC hit 429 rate limit), successful raw quotes saved in `lifi_quote_0.0001eth_to_avax.json` (LayerSwap, 00:23 UTC), `lifi_quote_0.001eth_to_avax.json` (Relay, 00:23 UTC), `lifi_quote_0.01eth_to_wavax.json` (LayerSwap, 00:16 UTC), and `economics_calc.py` / `economics_calc.json`.

## ETH treasury -> Avalanche C-Chain

- **Route A (live quote, Relay):** Ethereum ETH -> Avalanche native AVAX via LI.FI `relaydepository`: 0.001 ETH -> **0.262259950930718011 AVAX** (min 0.256044390093659993), execution 1 s; feeCosts = 0.117 USD (LIFI fixed 0.0000025 ETH + relayer gas 0.0000562 ETH + service 0.0000145 ETH); gasCosts estimate 131,161 gas at 0.40075 gwei = 0.00005256 ETH = **$0.0841**. Fixed cost ~**$0.201** on top of principal; gross max is **$0.10117** -> funding alone exceeds gross.
- **Route B (live quote, LayerSwap):** 0.0001 ETH ($0.162) -> **0.01196655 AVAX** ($0.06842 at fresh AVAX $5.718; min 0.01168253 AVAX), 14 s; feeCosts $0.09368 + L1 gas $0.1142 = $0.2079, plus input $0.162 = ~$0.370 spend for $0.0684 AVAX — and 0.01196655 AVAX is **below** the required 0.01231662 AVAX gas + 0.00000104 AVAX swap = 0.01231766 AVAX.
- **Route C (live quote, 0.01 ETH):** LayerSwap -> 2.82687445 WAVAX, 14 s, fee $0.0399 LIFI + $0.0611 LayerSwap + L1 gas $0.1118; WAVAX unwrap to AVAX trivial. Same fixed costs > gross.
- **Fallbacks:** Avalanche Bridge / Core (canonical AVAX bridge; no keyless live quote captured; slower, L1 gas), CEX AVAX withdrawal (KYC/min usually >$0.101), direct AVAX purchase on a CEX. **Gas-token acquisition:** AVAX is the native gas token; all routes deliver native AVAX or WAVAX (unwrap via `WAVAX.withdraw`). Minimum amount to fund full attack from ETH treasury is ~0.00013-0.0002 ETH plus L1 gas = ~$0.30+ fixed, > gross.
- **Failure modes:** LI.FI/bridge relayer downtime or rate-limit (observed 429 at 00:35), L1 gas spike, slippage, minimum amount rejection.

## Avalanche -> ETH repatriation

- **Profit asset:** 101,194 raw USDC.e ($0.10117) received on Avalanche at claim (earliest 2027-01-30T00:20:30Z).
- **Exit/repatriation:** need to swap USDC.e -> AVAX or ETH on TraderJoe (deep USDC.e liquidity) then bridge AVAX/ETH to Ethereum via Relay/LayerSwap/Avalanche Bridge or send USDC.e to a CEX deposit. At $0.101 value, any bridge fixed fee/min or CEX withdrawal minimum (>$1 typically) exceeds the whole amount; LayerSwap/Relay fixed fees observed ~$0.09-$0.20 and L1 gas $0.08-$0.11. **Exact exit quote UNVERIFIED** because LI.FI rate-limited (429, retry 2 hours) at 00:35; but all-in funding already exceeds gross by >$0.10, so no path yields positive ETH treasury value.
- **Fallback:** leave 0.101194 USDC.e on Avalanche; on-Avalanche net after gas/swap is only **$0.03074** (still <$5). No economic ETH repatriation.
- **Net repatriated value:** **$0** (negative all-in: fixed funding ~$0.20+ > $0.10117 gross; exit fees further reduce).
