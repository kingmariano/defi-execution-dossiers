# EX-62 UNVERIFIED / limitations

1. **Live fork execution of `finalizeGraduation` with BounceTech LT is not possible in
   local revm.** Dossier and our independent test confirm BounceTech LT calls a HyperEVM
   precompile (L1BlockNumber/`0x809` path) that revm does not implement; calling
   `exchangeRate()`/`canGraduate()` in a local forge fork reverts
   (`PrecompileLib__L1BlockNumberPrecompileFailed`). Live node `eth_call` on official
   RPC works, and exact-source equivalence (`equivalence_report.json`,
   `source_equivalence.md`) matches deployed Bonding 24,418 B / Zap 12,972 B / FeeVault
   6,523 B / LPLock 3,904 B / Token 5,454 B / Router 5,573 B / Pair 1,921 B. The
   exact-source harness (mocks for LT/HyperSwap pair) reproduces the bounded subsidy;
   a full live fork of `Zap.buy`/`finalizeGraduation` is **UNVERIFIED** for that reason.
2. **No live Graduating token exists at pin/head**, so the path cannot be executed live
   now. We verified: 0 rows from live API `status=graduating`; on-chain
   `pairCount=7991` unchanged; 0 `TokenLaunched`/`TokenGraduating`/`TokenGraduated`
   logs over 54,514,660..54,540,176 (official RPC, 1000-block chunks); 7,707 curve
   tokens max curveRaised $1,116.60 (12.4% filled) vs $9,000. 187 of 7,991 factory pairs
   are not returned by the API's active list (unindexed/hidden); their lifecycle was
   not individually enumerated on-chain — **UNVERIFIED** that none is Graduating, but
   if any were, the max subsidy at a $9k graduation is still $0.90 (<$5) and the
   keeper would normally have finalized it.
3. **Historical HyperEVM `eth_call` for precompile-dependent views**: publicnode archive
   reverts `PrecompileLib__L1BlockNumberPrecompileFailed`; we used official
   `rpc.hyperliquid.xyz/evm` at blocks 54,538,575/54,540,176 (paced requests) for
   `exchangeRate`, `canGraduate`, `previewLtUntilGraduation`, `isTrading`, `pairCount`.
   `exchangeRate` is live and changes with HyperCore PnL (2.51369 at pin vs 2.51424 at
   head), so USD values drift slightly (~$1-2 on $9,000); conclusions are insensitive.
4. **Harness USD discrepancy:** dossier says subsidy ~0.72 LT ≈ $0.72 at 1:1 LT/USD.
   In the harness `setUp`, `_ltStageBeforeGraduation()` buys 7,200 LT at rate 1, then
   `_ratePumpForStagedGraduation()` sets `exchangeRate = 2e18`, so `ltFromPair = 7,200.5 LT`
   is worth **$14,400.1**, and 0.719978 LT subsidy = **$1.439956**. At the production
   threshold ($9,000) the max subsidy is **$0.90**. Both are <$5.
5. **BounceTech redemption fee / LT exit cost** not fully queried; even with zero
   redemption fee, gross $0.90 < $5. HyperSwap pair fee 0.3% in mock; actual HyperSwap
   pair fees not verified per pair; sell fee 75 bps from Zap is verified live.
6. **Relay quotes** are live unsigned quotes at 2026-12-22T01:20Z; Relay rate-limited
   `0.1 ETH` and USDC quotes (HTTP 429/401-like response) — those specific amounts are
   **UNVERIFIED**; small 0.01 ETH/0.01 HYPE quotes succeeded and are saved. Hyperliquid
   official bridge/CCTP addresses verified from docs; CCTP contracts not invoked.
7. **Notional token-acquisition minimum:** zap.minUsdcAmount = 10,000,000 (10 USDC) and
   BounceTech minTransactionSize = 10,000,000 (10 USDC) verified live; exact route to
   hold reserveToken tokens + 1 wei LT (whether to buy $10 token and mint $10 LT, or use
   a HyperSwap LT pool) depends on future token/LT liquidity — **UNVERIFIED** for a
   future token; minimum capital ~$20–$21 + gas.
8. **Exact current max top curve token**: on-chain pin for NOPONS realLtRaised USD
   $1,119.66 vs API $1,116.60; difference is exchangeRate time/rounding; both far
   below $9,000. API active list counts 7,707 curve + 97 graduated = 7,804.
