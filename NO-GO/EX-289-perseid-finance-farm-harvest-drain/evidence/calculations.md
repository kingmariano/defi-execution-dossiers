# EX-289 live-pin calculations (block 37384070, 2026-12-30T01:35:15Z)

## 1. Drain is real but pays the existing staker, not the caller

- Farm PED balance at pin: **18,480,744.311445967855686808 PED**
  (`18480744311445967855686808` raw).
- Example existing pool-1 staker `0x37F3...d67A`: amount `896,381.299124309029192989`
  PED, rewardDebt `6,324,111.880639282821553116`, first pending
  `92,300.103446639784131891` PED.
- Fresh fork (`forge_fresh_poc.log`):
  - First `harvest(1, staker)` pays `92,300.103446639784131891` PED;
  - calls 2–4 pay `5,133,129.587268738084548006` PED each;
  - call 5 pays remaining `2,989,055.446193113817910899` PED → farm 0;
  - **KEEPER (caller) PED before/after = 0 / 0; staker receives all 18,480,744.311... PED.**
- Fresh account cannot obtain a stake: `tokenPerBlock()=0`; `deposit` and `withdraw`
  revert `"Farm: not start yet"` (verified via eth_call and fork). `harvest(1, fresh)`
  pays 0. Therefore **attacker expected profit = $0**, max = $0.

## 2. Exit liquidity (second blocker)

- Only PED market: iZiSwap PED/USDT pool `0x47ED4E0a52716e91a4F37914b04B2252B5B5fcDF`.
- Live balances: **9,959,121.466009116056447461 PED** and **4,817,651 raw USDT =
  $4.817651**.
- `state()` raw words: sqrtPrice 18610953120514014497639399516106032187649727623,
  point 799999, obs 0/1/1, locked 0, **liquidity word 0, liquidityX word 0**.
- Upper bound realizable gross (even if zero-liquidity pool could sell): **$4.817651**.
- CoinGecko mark $0.01969 × 18.48M PED ≈ $363.9k is NOT cash: 24h volume $0, pool
  USDT side $4.82, DefiLlama TVL ~$198. Realizable value is capped at $4.82, below $5
  before any gas or bridge cost.

## 3. Gas and cross-chain (for completeness)

- Scroll `eth_gasPrice` = 120,107 wei; baseFee 120,007 wei. First harvest gas
  measured 91,590; 5 calls upper bound ~460,000 L2 gas = 0.0000000552 ETH ≈ $0.000085
  at ETH $1,541.
- Scroll L1 data fee oracle `0x5300...0002`: `getL1Fee(100 bytes)` =
  150,207,056,628 wei; ×5 ≈ 751,035,283,140 wei = 0.000000751 ETH ≈ **$0.001157**.
  Total gas ~ **$0.00124** per full drain (dust).
- Relay quotes: ETH→Scroll 0.001 ETH ($1.541492) → 0.000959874053236407 ETH
  (impact $0.061854, ETA 2 min); Scroll→ETH 0.001 ETH ($1.541492) →
  0.000984528296703747 ETH (impact $0.023850, ETA 4 min); USDC Scroll→ETH 5 USDC →
  4.948731 (fee $0.05092).
- Min capital: 0 principal + ~$0.01 gas dust (or 0.001 ETH Relay funding quote
  $1.54); fits $500, but the path is not attacker-accessible and exit <$5.

## 4. Maximum extractable for attacker

$0. Even a cooperating staker can realize at most $4.817651 gross before gas/bridge;
after bridge fees (~$0.02–$0.05) and gas, still <$5. No private key => no extraction.
