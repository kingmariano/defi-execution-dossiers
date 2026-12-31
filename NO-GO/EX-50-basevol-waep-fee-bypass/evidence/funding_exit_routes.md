# EX-50 funding, gas-token and repatriation routes (Ethereum ↔ Base)

Treasury chain: Ethereum mainnet (chain ID 1). Target chain: Base (chain ID 8453).
Quotes below are live Across API responses fetched at 2026-12-22 UTC, `quoteBlock`
Ethereum 26682440 (saved in `bridge_quotes.json`). Base ETH/USD Chainlink at pinned
block 73544000 = $1,482.0829; Base `baseFeePerGas` = 5,005,697 wei = 0.005006 gwei.

## ETH → Base (gas token and capital)

### Primary: Across Protocol v3

- Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` (native ETH).
- Quote 0.01 ETH: fee `2,863,168,233,142 wei` = **0.000002863 ETH** (0.0286%),
  output `0.009997136831766859 ETH`, estimated fill **2 s**, min deposit
  `0.000336693534810744 ETH`, max instant ~190.60 ETH.
- Quote 0.1 ETH: fee `11,450,668,233,142 wei` = **0.000011451 ETH** (0.01145%),
  output `0.099988549331766858 ETH`, fill **2 s**, min deposit same 0.00033669 ETH.
- At ETH $1,482.08, the 0.01 ETH quote fee is ~$0.00424; min deposit ~$0.499.
- Across API rejected USDC on Ethereum origin for ETH→Base ("Unsupported token on
  given origin chain"), so acquire ETH on Ethereum and bridge native ETH, then either
  keep ETH for Base gas or swap on Base.

### Fallbacks

1. **Canonical Base/OP Stack bridge**:
   - L1StandardBridge (Ethereum) `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
     → L2StandardBridge (Base predeploy) `0x4200000000000000000000000000000000000010`
     (also CrossDomainMessenger predeploy `0x4200000000000000000000000000000000000007`).
   - L1→L2 deposits: ETH-only fee is L1 gas; inclusion typically minutes (not instant;
     different security model but no third-party relayer). Max amount is the full
     bridge deposit limit (not checked live — UNVERIFIED).
2. **CEX withdrawal to Base** (e.g., Coinbase): KYC/custody/regulatory risk; time
   minutes–hours; fees exchange-specific. Worse than Across for a permissionless flow.

### Gas-token acquisition on Base

- Bridge native ETH via Across (minimum 0.0003367 ETH, ~$0.50) or canonical L1StandardBridge;
  once on Base, ETH is the gas token.
- Base gas is cheap: 100,000 gas × 0.005006 gwei = 0.0000005006 ETH ≈ **$0.00074**.
- No faucet needed; no USDC→ETH gas conversion required for normal tx sizes.

## Base → Ethereum (profit repatriation in USDC / ETH)

### Primary: Across USDC

- Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` → Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, token USDC
  `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`.
- Quote 1,000 USDC: total fee `118,495` units = **0.118495 USDC** (0.01185%),
  output **999.881505 USDC**, fill **7 s**, min deposit `0.500134 USDC`,
  max instant 555,159.735 USDC.
- Quote 1 USDC: fee `18,117` units = **0.018117 USDC** (1.81%, fixed gas component),
  output 0.981883 USDC, same min deposit 0.500134 USDC.
- On Ethereum, swap USDC→WETH/ETH via Uniswap V3 fee 0.05%/0.3% (for small amounts
  fee≈$0.05–0.3 per $1k; gas ~$0.01–0.05 at pinned 0.0666 gwei).

### Fallbacks

1. **Swap USDC→ETH on Base** (Uniswap V3/Aerodrome), then bridge native ETH via
   Across ETH (0.01145% at 0.1 ETH size) — 2 hops, extra Base gas is negligible.
2. **Canonical Base withdrawal**: L2StandardBridge
   `0x4200000000000000000000000000000000000010` → OptimismPortal (Ethereum)
   `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`; requires prove + **7-day** challenge
   finalization; no fee beyond gas but time-locked >24h. Only fallback for large value.
3. **CEX** (Coinbase) USDC/ETH withdrawal to Ethereum: KYC/regulatory/custody risk,
   delay hours. Worse for permissionless automation.

## Net repatriated value after costs (hypothetical $765.52 fee amount)

The $765.52 figure is protocol fee **at risk on two existing holders only** (holder
0x2Dd22 24.66 USDC + owner Safe 0xfc48 740.86 USDC) and is **not attacker-realizable**.
Illustrative net if a holder/cooperator repatriated it:

- Bridge Base→Ethereum USDC ~765 USDC: Across fee ≈ 0.012% ≈ $0.09 + 7 s.
- Ethereum swap USDC→ETH fee/slippage ~0.05% ≈ $0.38 + gas ~$0.02.
- Bridge ETH→Base gas float fee ~$0.004 + min float $0.50 (recoverable).
- Net ≈ **$764.9–765.0**; execution total minutes. Again, attacker expected profit = **$0**
  because the position is holder-only and settlement is frozen/keeper-only.
