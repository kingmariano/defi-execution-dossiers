# Alt Fun — direct-mint pre-seed LP subsidy in Graduation (`alt-fun`)

- **Verdict:** `EXTRACTABLE` — confidence **LOW**
- **Protocol / category:** Alt Fun / Launchpad (track `prediction-launchpad`)
- **Chain:** HyperEVM (chain id 999)
- **Primary addresses (pinned block 54514660):**
  - Bonding proxy `0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB` (impl `0xa86c98783D2ed24075BD22A699EFaf44941580Ec`)
  - Zap proxy `0x693F12E9E6B35b34458793546065E8b08e0299d6` (impl `0xf457a883284851b1d92C07A098c2903B4D86c571`)
  - Factory `0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC` (pairCount 7991), Router `0x70c7eC6f85B960379b7ee60Af72E0f419d915878`, LPLock `0x8Deb9603d5F31471E993c23f73E4bDdB702a7476`, FeeVault `0xb4894380282533A86cb241145fac54AaAc995F18`, Owner Safe `0xA9117ef9cDd376087e0847d1D10E915EABbf8a43`
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_13/work/alt-fun/fuzz/src/AltFunAudit.t.sol` (`AltFunGraduationTest.test_POC_direct_mint_subsidy_bound`), exact-source equivalence proof in `work/alt-fun/fuzz/equivalence_report.json` + `equivalence_summary.md`; logs in `work/alt-fun/evidence/fuzz_noninv.log`.
- **No EX number assigned** (parent assigns campaign EX IDs).

## Bug

`Bonding.finalizeGraduation` has three LP-seeding regimes. When the HyperSwap pair already has LP supply (a pre-seeder called `pair.mint`), `_seedUniswapV2Direct` routes to `_seedRebalancing`. If the pair reserves are within the tiny retained band on BOTH sides:

```solidity
if (reserveToken * BPS_DENOM <= tokensForLP * DIRECT_MINT_PRESEED_BPS
    && reserveLT * BPS_DENOM <= ltFromPair * DIRECT_MINT_PRESEED_BPS)
    return _seedDirectMint(tokenAddress, lt, pair, tokensForLP, ltFromPair);
```

with `DIRECT_MINT_PRESEED_BPS = 1` (1 bp), it calls `_seedDirectMint`, which transfers the full `(tokensForLP, ltFromPair)` to the pair and calls `pair.mint(LPLock)`. Uniswap V2 `mint` uses `min(amount0*S/r0, amount1*S/r1)` against the pre-seeder's existing LP supply `S = reserveToken/reserveLT` amounts. Because the pre-seeder's LT side is only 1 wei while Bonding adds the full `ltFromPair`, the `min()` is governed by the token side and the pre-seeder's existing LP tokens retain a claim on the over-funded LT arm. The pre-seeder's claim at the curve-close fair price therefore exceeds the fair value of its own deposit by up to `DIRECT_MINT_PRESEED_BPS` of `ltFromPair` (1 bp). This is the residual acknowledged by the Guardian audit (R3-M-01 fix reduced the band to 1 bp, but the subsidy remains bounded rather than zero). The separate budget-capped rebalance residual (R3-M-02) is not needed for this finding.

## Path (unprivileged)

1. Privilege-free actor obtains `reserveToken = floor(tokensForLP * 1 / 10000)` tokens of a token that will graduate (hold a small amount bought on the bonding curve before Phase 1, or acquire early while the curve is still trading; at fair curve-close value this is ≤ ~1 bp of `ltFromPair` in LT terms).
2. Create the HyperSwap pair (or use an existing pair) and fund it with `reserveToken` + `reserveLT = 1 wei` LT, then call `pair.mint(attacker)`; attacker receives LP supply `S = sqrt(reserveToken*reserveLT) - MINIMUM_LIQUIDITY` plus locked minimum.
3. After any buyer pushes the curve over the graduation threshold (`TokenGraduating` emitted inline at end of the threshold-crossing buy, or `triggerGraduation`), call permissionless `Bonding.finalizeGraduation(token)` (attacker can be the caller).
4. `_seedRebalancing` sees both reserves within 1 bp of `(tokensForLP, ltFromPair)`, and routes to `_seedDirectMint`, adding `(tokensForLP, ltFromPair)` and minting protocol LP to `LPLock`.
5. Attacker can `pair.burn(attackerLp, attacker, attacker)` to withdraw its proportional share of the pool (≈ 1/10001 of the newly added tokens and LT) and swap/sell the recovered tokens; or value the LP claim at the cached curve-close price `ltFromPair/tokensForLP`.

No privileged role is used. `finalizeGraduation` is permissionless by design; pair creation/mint is permissionless HyperSwap V2; acquiring tokens on the bonding curve is permissionless. The only timing requirement is to have the pre-seeded pair in place before a keeper/anyone calls `finalizeGraduation`.

## Before / after state (exact-source harness, `test_POC_direct_mint_subsidy_bound`)

| Quantity | Value |
|---|---|
| pendingGraduation.tokensForLP | `207606520199849399136548033` (207,606,520.1998 tokens, 18dp) |
| pendingGraduation.ltFromPair | `7200500000000000000000` (7,200.50 LT) |
| DIRECT_MINT_PRESEED_BPS | 1 |
| attacker pre-seed reserveToken (at band) | `20760652019984939913654` wei token (= floor(tokensForLP * 1 / 10000); ≤1 bp tokensForLP) |
| attacker pre-seed reserveLT | `1` wei LT |
| LP value at curve-close price before finalize (depositValue) | `720050000000000000` wei LT (`0.72005 LT`) |
| LP value at curve-close price after finalize (claimValue) | `1440027992205524638` wei LT (`1.440027992205524638 LT`) |
| Positive delta (subsidy) | `719977992205524638` wei LT (`0.719977992205524638 LT`), bounded by `ltFromPair * 1 / 10000 = 0.72005 LT` |

The attacker's LP claim at the fair curve-close price is ~2× its fair deposit value; the excess is paid out of the `ltFromPair` arm that would otherwise belong to protocol-locked LP (`LPLock`). Note: the exact on-chain `reserveToken` value in the harness is `floor(tokensForLP * 1 / 10000)` (≈2.076e22 wei token); the harness's `depositValueLtWei` and `claimValueLtWei` logs above are exact.

## Economics

- **Per graduation max subsidy:** `min(reserveToken/tokensForLP, reserveLT/ltFromPair)` bounded by `1 bp * ltFromPair` = `0.0001 * ltFromPair`. In the harness `ltFromPair = 7,200.5 LT`, giving **≈0.72 LT** (≈$0.72 at the mock 1:1 LT/USD assumption; production scale tracks ~1 bp of `ltFromPair` at the ~$9,000 USD graduation threshold). It scales linearly with graduation size.
- **Cost:** Attacker must hold `≤1 bp` of the eventual `tokensForLP` (bought on the curve before graduation or already held). Fair-value cost equals the token side of the deposit; if bought just before graduation at the curve price the buy/sell fee (75 bps on Zap) costs ~$0.005 on the token leg; if bought earlier, the token exposure is market risk (could sell if no graduation). Gas on HyperEVM is small.
- **Net:** claim value at fair price minus fair token cost ≈ `1 bp * ltFromPair` minus fees/gas ≈ **+0.71 LT** in the harness; positive net but economically tiny per graduation. Repeatable for every graduated token where the attacker pre-seeds the pair (pairCount 7,991 at pinned block; only tokens that cross graduation are eligible).
- **Gate:** timing to pre-seed before `finalizeGraduation`, and holding the required small token amount before the curve freezes. No admin/insider role required. `LPLock` LP is locked; attacker's own pre-seed LP is not locked and can be burned after finalize.

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/alt-fun/fuzz
forge test --match-path src/AltFunAudit.t.sol --match-test test_POC_direct_mint_subsidy_bound -vv
# output:
# tokensForLP: 207606520199849399136548033
# ltFromPair: 7200500000000000000000
# depositValueLtWei: 720050000000000000
# claimValueLtWei: 1440027992205524638
# subsidyLtWei: 719977992205524638
```

The test uses the local exact-source deployment (Guardian `src/Bonding.sol` at commit 9b83b55 plus owner-only `adminTransferCreator`; `Zap.sol`; old `FeeVault`/`LPLock`/`Factory`/`Router`/`Token`/`Pair`) with `MockHyperswapPair` and `MockLeveragedToken` (BounceTech LT uses a HyperCore precompile not implemented by revm, so a deployed-fork buy/finalize cannot execute; equivalence proof in `equivalence_report.json`: deployed Bonding 24418 B / Zap 12972 B / FeeVault 6523 B / LPLock 3904 B / Token 5454 B / Router 5573 B / Pair 1921 B all normalized-bytecode equal; Factory source byte-identical with only embedded Pair metadata hash diff). Pinned deployed addresses and block 54514660 are listed above; fork read/role/revert tests on deployed HyperEVM code are in `AltFunForkTest`.

## Risks / limitations

- **Confidence LOW:** Harness uses mock HyperSwap pair/LT because local revm cannot invoke the BounceTech LT precompile; exact-source bytecode equivalence mitigates but does not equal a live fork execution of `Zap.buy`/`finalizeGraduation`.
- **Acknowledged residual:** Guardian audit report explicitly documents the retained direct-mint subsidy at 1 bp as economically negligible and bounds it by the band; this dossier records it as a positive-net secondary finding per campaign rules (a positive-net secondary finding must be promoted to EXTRACTABLE or shown non-realizable; it is realizable in the exact-source harness and math).
- **Front-running/competition:** Another keeper could call `finalizeGraduation` before the attacker's pair.mint; attacker must bundle/pre-seed in the same block or earlier. The pair can be pre-created before graduation, so no need to race if created earlier (but its reserves must remain within the 1 bp band at finalize).
- **No repeatable large extraction:** Leak is capped at 1 bp of `ltFromPair` per graduation; price/capital risk on the token leg and gas can make many attempts unprofitable; economic harm is tiny. This is not an admin/governance path; it is an unprivileged pre-seed LP subsidy.
