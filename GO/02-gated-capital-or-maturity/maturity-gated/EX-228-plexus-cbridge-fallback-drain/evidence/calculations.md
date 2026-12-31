# EX-228 calculations (live, 2026-12-30)

Gross live source-side Hop outputs (fork-verified at pins Arb 537905473 / Polygon 99925206):
- Arbitrum diamond USDT 5,924,101 raw -> Hop AmmWrapper swap -> pending 5,947,809 raw (5.947809 USDT)
- Polygon diamond USDT 2,242,288 raw -> pending 2,243,236 raw (2.243236 USDT)
- Polygon diamond USDC.e 3,609,353 raw -> pending 3,611,315 raw (3.611315 USDC)
Total gross = 11,802,360 units = $11.802360 at $1 stablecoin.

Costs:
- L1 claim + swap gas: Outbox execute 200,547 + L1 withdraw 105,739 + Polygon Fx receiveMessage/withdraw 595,848 ×2 + two swaps 300,000 = 1,797,982 gas × 0.9 gwei = 0.00161818 ETH × $1,573.96 = $2.547.
- Swap pool fees (Uniswap V3 fee 100 pools, 0.01%): $0.0012.
- Funding gas-token bridges via Relay: ETH->Arbitrum 0.001 ETH fee+gas $0.132; ETH->Polygon 0.001 ETH fee+gas $0.150; total $0.282.
- Source gas: Polygon ~1.1M gas × 280 gwei = 0.000308 POL ($0.017) -> $0.03 buffer; Arbitrum ~650k L2 gas + L1 data -> $0.04 buffer.
Total costs = $2.9002. Net expected = $11.80236 - $2.9002 = **$8.9022**.
Min capital (ETH float for funding 0.002 ETH + L1 claim gas 0.0018 ETH + buffer) = **$6.80** (source principal = $0; no flashloan needed).
Maturity: Arbitrum confirmPeriodBlocks 45,818 × 12 s = 6.364 d; observed Dec13 commit->Dec20 L1 claim delay 557,677 s = 6.454 d; Polygon observed commit->L1 claim delay 1,108 s (~18 min). Full package maturity **6.45 d** from T0 (2026-12-30T06:02Z -> 2027-01-05T17:00Z).
