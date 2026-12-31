# EX-235 UNVERIFIED items and blockers

1. **Arbitrary ERC-20 balances on the other 25 chains** — fresh scan verified all 27 chains have the same
   8,304-byte code at `0x54Eb…DFa1` and native balance 0. Blockscout API was Cloudflare-403, Alchemy 429,
   GoldRush 402; dossier's earlier token scan found holdings only on Polygon (21) and Base (1 CLAUDE). The
   exact fresh raw balances of those 21 + CLAUDE were re-read at pin; whether new dust tokens appeared on
   other chains since the dossier is UNVERIFIED. All would face the same 1-atomic-unit acquisition +
   approval + sweep + sell gas cost; dossier totals were <$0.2, so this cannot plausibly reach $5 without
   a new >$5 token airdrop on another chain.
2. **Verified exact source compile** — router codehash matches dossier `0x2797a1…d386` on Polygon and Base
   and code size 8,304 B on all 27 chains; the exact solc 0.8.30 output was not recompiled byte-for-byte.
   Runtime behavior and payout bug are fork-proven at both pins.
3. **Polygon canonical PoS bridge live quote** — Across API returned HTTP 400 for Polygon; LI.FI live quotes
   were captured for ETH→Polygon (LayerSwap), Polygon→ETH WPOL (Squid), Polygon→ETH USDC (Relay). Exact
   canonical RootChainManager deposit/withdraw fee/checkpoint wait was not queried live; any route has
   fixed cost > optimized local net $0.03255.
4. **Base L1 data fee exact per tx** — Base L1 fee oracle was read (`l1BaseFee=0x3f18e43` ~0.066 gwei) but
   exact L1 calldata fee per tx was not measured; it is sub-cent and Base gross is $0.0000152, already
   net-negative before L1 fee.
5. **Alternative DEX venues for stranded tokens** — only Uniswap V3 token/WPOL pools (dossier pair addresses)
   were checked/sold on fork; 17/18 sold, SANTA pool had active liquidity 0 and reverted; 3 tokens have no
   pair. Other obscure venues could exist but cannot make the total $5 unless they price a dust token
   absurdly; tested pools already match DEXscreener liquidity marks.
6. **Token tax/honeypot behavior** — fork sell simulation at pin confirms 17 token transfers/sells succeed
   for the exact swept amounts; other holders/larger sells not tested.
7. **Dossier price errors** — Polygonscan/DEXscreener mark for SANTA $0.00398 is unrealizable (0 active
   liquidity); Base CLAUDE $0.010677 mark is ~700× above live realizable $0.0000152 because the sole pool
   lacks accessible WETH.
