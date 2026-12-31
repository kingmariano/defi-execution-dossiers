# EX-368 — UNVERIFIED items and exact blockers

1. **EventCenter verified Solidity source — UNVERIFIED source, behavior verified on fork.**
   Sourcify v2 for chain 2222 returns 404 (`match: null`) and Kavascan/explorer APIs returned 403/empty.
   We verified the beacon proxy `0xa07d...` (833 B, codehash `0x13a09e...`), implementation `0x62ac...`
   (24,133 B, codehash `0x01d815...`), beacon `0xe6cf...` -> `0x62ac...`, and that selector `0xc310b884`
   (`depositToken(uint256,address)`) is present in the deployed implementation. The vulnerable behavior
   (router swap with amountOutMin=0 and credit of LION output) was re-proven against deployed bytecode at
   fresh block 24,179,200 by fork test `test_baseline_depositToken_1000usdt` and `test_sandwich_...`.
   Blocker: no verified source/decompilation text available from a public API; exact line-level source is
   from the dossier's decompilation, not independently re-downloaded.

2. **Victim occurrence / ordering — UNVERIFIED and outside attacker control.**
   `EventCenter` emitted 0 logs in Kava blocks 24,175,500..24,179,200 (3,700 blocks, ~1.7 h at ~1.7-2 s
   blocks). We cannot observe public pending transactions/victim intent via RPC. The exploit has positive
   PnL only if a third party calls `depositToken` publicly while the attacker's front leg is positioned:
   - 1,000 USDT victim at live pin: +67.261779 USDT conditional gross at 500 USDT front.
   - Victim ≤ ~250 USDT at 500 front: negative (-4.62 USDT at 250; -18.43 at 100).
   - No victim: -27.543674 USDT per 500 USDT round trip.
   - Self-manufactured victim: -115.616479 USDT (1,500 USDT initial -> 1,384.383521 USDT).
   Blocker: requires a victim we cannot manufacture profitably.

3. **Stargate USDT fee quote and minimum — UNVERIFIED exact numbers.**
   We verified live on-chain: Ethereum Stargate USDT pool `0x933597a3...` (23,741 B, 2,540,581.802160 USDT),
   Kava Stargate USDT pool `0x41a5b047...` (23,741 B, `token() == USDT`, 147,077.042002 USDT), LayerZero
   endpoint IDs 30101/30177. We did not capture a live Stargate API `quoteOFT` fee/minimum; the report uses
   a $1–$5 budget range (header says UNVERIFIED). Celer cBridge API returned `{"code":500,"msg":"chain
   forbidden"}` on 2026-12-30, so it is not listed as a verified live route.

4. **Kava private mempool / validator ordering — no documented private route found.**
   Kava EVM is a Cosmos SDK/CometBFT chain; public RPC submaps tx gossip to validators. No Flashbots
   Protect/MEV Blocker/private bundle endpoint was found for Kava EVM. Exact validator ordering policy and
   whether a dedicated validator RPC can keep a tx private are UNVERIFIED. Public mempool exposure lets a
   copycat front-run the attacker's front leg or copy the back-run; there is no atomic single-tx sandwich
   because the victim tx is external.

5. **Broader EventCenter/Match insider paths — UNVERIFIED beyond supporting suite.**
   The wave-48 supporting fuzz suite (3,000+ runs, reproduced in dossier CI logs) found no direct
   EventCenter/Match balance drain beyond the `depositToken` slippage issue. We did not independently rerun
   the full fuzz suite in this package; focus is the dossier finding. No other EventCenter proxy was found
   (single beacon proxy; 14,248 Match proxies share Match logic).
