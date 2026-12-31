# EX-323 cross-chain funding / repatriation (ETH treasury)

Live quotes stored in `bridge_quotes_base.json` (Across V4 `suggested-fees`, collected 2026-12-30T02:55:57Z, quoteTimestamp 1798599179).

- **ETH → Base (funding, if signer has no Base ETH):**
  - Route: Ethereum L1 Across V4 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; native ETH (inputToken/outputToken `0x0`).
  - Quote: 0.006 ETH input → output `5,997,531,652,247,553 wei`; total relay fee `2,468,347,752,447 wei` (0.000002468 ETH ≈ $0.00381); estimated fill 2 s; minDeposit `325,095,415,504,450 wei` (0.000325 ETH); `isAmountTooLow=false`.
  - L1 gas for the deposit tx is paid on Ethereum: observed gas price 83,697,424 wei (0.0837 gwei, block 26740212); conservative estimate 150,000 gas = `0.00001255 ETH` ≈ $0.0194.
  - Gas token on Base is native ETH; same bridged ETH pays execution gas (~0.0000018 ETH).
  - Fallback: official Base `L1StandardBridge` `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / `OptimismPortal` `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (code verified on Ethereum, 2514/2097 bytes) or LiFi/Relay/CEX. Official deposit costs L1 gas + L2 execution; no fixed relayer fee but slower/claim complexity.
- **Base → ETH (repatriation):**
  - Route: Base Across V4 `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` → L1 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; native ETH.
  - Quote for actual gross pot `5,056,722,283,131,410 wei`: output `5,041,874,248,841,897 wei`; total relay fee `14,848,034,289,513 wei` (0.000014848 ETH ≈ $0.02292); fill ~6 s; minDeposit `325,095,415,504,450 wei`; `isAmountTooLow=false`.
  - Not a DEX sale: profit is already native ETH, no swap/slippage/exit-liquidity risk.
  - Fallback: official Base bridge withdrawal via L2 standard bridge → 7-day challenge → L1 claim gas; or CEX deposit. Both slower/extra fixed cost vs Across.
- Net after both bridge fees + L1 funding gas: `$7.757` (versus `$7.780` if Base gas pre-funded and only repatriating). Bridge/swap costs are ~0.6% of gross; even a 10× quote increase leaves net >$7.50.
