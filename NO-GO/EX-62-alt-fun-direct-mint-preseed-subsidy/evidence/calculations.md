# EX-62 arithmetic and live gating

## Subsidy formula (from deployed `Bonding._seedRebalancing` + `_seedDirectMint` + V2 `Pair.mint`)

When `reserveToken * 10000 <= tokensForLP * 1` AND `reserveLT * 10000 <= ltFromPair * 1`
(both pre-seed reserves within 1 bp of LP-bound amounts), `Bonding` calls
`_seedDirectMint`: transfers full `(tokensForLP, ltFromPair)` to the pair and calls
`pair.mint(LPLock)`. If attacker seeds `reserveToken = floor(tokensForLP/10000)` and
`reserveLT = 1 wei` and mints attacker LP `S = sqrt(reserveToken*1) - 1000`:
- LP minted to protocol = `min(tokensForLP*S/reserveToken, ltFromPair*S/reserveLT)`
  = `min(10000*S, ltFromPair*S)` = `10000*S` (token side binds because ltFromPair >> 0)
- attacker LP share after finalize = `S / (S + 10000*S) = 1/10001`
- attacker fair-value claim at curve-close `ltFromPair/tokensForLP` ≈ `2*ltFromPair/10001`
- attacker fair deposit value = `reserveToken*ltFromPair/tokensForLP + 1 wei` ≈ `ltFromPair/10000`
- subsidy ≈ `(2/10001 - 1/10000)*ltFromPair = 0.00009999*ltFromPair`
  = **1 bp × ltFromPair** (in LT terms); USD value = **0.0001 × (realLtRaised × exchangeRate/1e18)**
  = 1 bp × curve USD value at graduation.

## Harness POC (independent rerun, `local_poc.log`)
```
tokensForLP = 207,606,520.1998399136548033 tokens
ltFromPair  = 7,200.5 LT
depositValueLtWei = 720,050,000,000,000,000 wei LT   (0.72005 LT)
claimValueLtWei   = 1,440,027,992,205,524,638 wei LT (1.440027992 LT)
subsidyLtWei      = 719,977,992,205,524,638 wei LT   (0.719977992 LT)
```
Harness `setUp` buys 80% threshold at rate 1 (7,200 LT) then sets rate = 2 USD/LT →
ltFromPair USD value = **$14,400.1**; subsidy = 0.719978 LT × $2 = **$1.439956**.
Negative control: `testFuzz_graduation_preseed_never_profits_never_bricks` (200 runs
in our rerun; 1000 in dossier) asserts pre-seeder claim ≤ deposit + rounding 1e9 wei;
outside the 1-bp band the rebalance path removes the donation. Known-positive controls
fire on vulnerable mocks and not on deployed-equivalent Zap/Bonding.

## Production maximum at live threshold
`graduationThresholdUsd = 9,000e18`; max subsidy = `0.0001 × $9,000 = $0.90` per
graduation. With Zap's 75-bps buy fee and HyperSwap 0.3% swap/sell fee + BounceTech
redemption fee (unverified) net is ~$0.75–$0.85. **<$5.**

## Live state at HyperEVM pin 54,538,575
`DIRECT_MINT_PRESEED_BPS = 1`; `pairCount = 7,991`; `Graduating` tokens live API = 0;
0 `TokenLaunched/Graduating/Graduated` events in 25,516-block window; API active
7,804 (7,707 curve + 97 graduated), latest graduation 2026-12-15T19:57Z; max
`curveRaisedUsd = $1,116.596962` (NOPONS, 12.4066% filled).

NOPONS on-chain at pin (official RPC for precompile views):
- `tokenReserve = 870,719,469.758653422556057131` tokens
- `assetReserve = 3,445.426574452896880299` LT
- `k = 3.0e48`; `TOTAL_SUPPLY = 1e27`; `virtualLtReserve = 3,000` LT
- `realLtRaised = 445.426574452896880299` LT; `exchangeRate = 2.513691295799475284`
  → **$1,119.664903** raised (API $1,116.60)
- `previewLtUntilGraduation = 3,134.320034778443` LT → additional USD
  **$7,878.712990** to reach $9,000; `canGraduate = false`; `isTrading = true`
- if graduated now: `ltFromPair = 445.426574 LT`, `tokensForLP = 112,567,074.741862850494412659`,
  `reserveToken = 11,256.707474187... tokens`, subsidy at current value = **$0.111966**

## Cost/loss to manufacture the gate by buying NOPONS to $9,000
- Need `thresholdRealLt = ceil(9000e18*1e18/rate) = 3,580.3919 LT`; delta
  `3,134.9653 LT` ≈ **$7,880.34** net USDC; with 75-bps Zap buy fee gross
  **~$7,939.88 USDC**.
- Buying on curve yields ~**414.82M tokens**; at graduation the pool gets
  `tokensForLP ≈ 248.06M` tokens and `ltFromPair ≈ 3,580.39 LT`; selling the
  attacker's 414.82M tokens into the pool returns ~**2,240.57 LT ≈ $5,632.10**
  (before sell fees/redemption); after 75-bps sell fee ~$5,589.86.
- Loss before subsidy ≈ **$2,307.79**, after sell fee ≈ **$2,350**; adding the
  $0.90 subsidy still leaves **~-$2,349**. Forcing a graduation is economically
  absurd; waiting for a future third-party buyer/LT appreciation is a non-deterministic
  gate with a <$1.5 payout.

## Capital / loopability
- Minimum capital: ~$20–$21 (10 USDC minimum token buy via Zap + 10 USDC minimum
  BounceTech LT mint to hold 1 wei LT) + ~$0.02–$0.2 gas/bridge; under $500 but
  binding constraint is no live trigger + upside <$5 (not capital).
- Loopability: no; one bounded ~1-bp subsidy per graduation; each needs new token
  holding/pre-seed and graduation event; no repeats without new graduations; zero
  live tokens near threshold. loops=0.
