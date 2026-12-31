# Citrea bridge / route excerpts (fetched 2026-12-30)

Source: https://docs.citrea.xyz/welcome/bridge-to-citrea.md and https://docs.citrea.xyz/essentials/clementine-trust-minimized-bitcoin-bridge.md

- Bridge Hub (https://mainnet.citrea.xyz/bridge) integrates LayerZero and Hyperlane.
  - LayerZero Bridge: USDT, USDC, or WBTC from Ethereum -> USDT.e, USDC.e, WBTC.e on Citrea at 1:1; optional Refuel Gas sends native cBTC to Citrea for transaction fees. Gas refuel is only for same-asset routes (USDC->USDC.e, USDT->USDT.e, WBTC->WBTC.e).
  - Hyperlane + Swaps: USDC/USDT Ethereum -> ctUSD on Citrea; no gas refuel.
  - Squid Router can bridge Ethereum <-> Citrea; docs list Squid app link with chains 42161,4114.
  - Avail Citrea Fast Bridge supports USDC/USDT unified balance; Stargate Bridge by LayerZero supports Citrea with optional destination gas drop (e.g. $2.50 cBTC).
- Clementine (canonical Bitcoin two-way peg): exactly 10 BTC per deposit; deposit requires Bitcoin; withdrawals burn cBTC on Citrea and pay BTC on Bitcoin; optimistic payout typically within 12 hours (9.9999976 BTC for 10 cBTC), operator fallback 9.97 BTC after 12 hours; requires Bitcoin dust UTXO (default 0.0000033 BTC).
- Smaller Bitcoin routes: Symbiosis (BTC -> cBTC subject to cBTC-syBTC pool quote) or Atomiq (Bitcoin on-chain ~2 confirmations / ~20 min or Lightning instant).
- Chain info: Citrea Mainnet chain ID 4114, native gas token cBTC (18 decimals), RPC https://rpc.mainnet.citrea.xyz, explorer https://explorer.mainnet.citrea.xyz, block time 2s, base fee minimum 0.01 Gwei, plus L1 fee based on state-diff size.
