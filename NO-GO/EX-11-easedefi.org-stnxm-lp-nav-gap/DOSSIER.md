# Easedefi.org (Ease / Armor) — stNXM protocol-owned Uniswap V3 LP sells virtual stNXM below NAV; buy-below-NAV + delayed redemption extracts value from stNXM holders (unprivileged EXTRACTABLE)

- **Protocol:** Easedefi.org / Ease / Armor — `stNXM` ERC-4626 vault proxy and its protocol-owned Uniswap V3 stNXM/wNXM LP position
- **Slug / queue:** `easedefi.org` · queue rank 172 · wave 4 agent 11 · primary track `insurance`
- **Verdict:** **EXTRACTABLE** · **Confidence MEDIUM** (deployed-code path fork-proven; total extractable value is bounded small (~0.3 wNXM gross) and net profitability is thin/gas-dependent, but a complete start-to-end WETH → wNXM → stNXM → redeem → wNXM → WETH round-trip is net positive at the pinned block's low base fee, and an existing wNXM holder captures up to ~0.304 wNXM gross with no acquisition slippage)
- **Chain:** Ethereum mainnet (chain id 1) · **Pinned block 26676200** (timestamp 1797825275, Mon 21 Dec 2026 03:54:35 UTC; baseFeePerGas 42,293,776 wei = 0.042293776 gwei)
- **Dossier path:** `extractables/easedefi.org-stnxm-lp-nav-gap.md` (no EX number assigned)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_4/work/easedefi.org/fuzz/test/EaseAudit.t.sol` (`EaseArbPoCTest.test_poc_fullWethRoundTripProfit`; `EaseAuditTest.testFuzz_buyBelowNavGrossProfitBounded`); evidence logs in `work/easedefi.org/evidence/`

## Live addresses and pinned state

| Role | Address | Pinned value (block 26676200) |
|---|---|---|
| stNXM vault proxy | `0x5B423e07dFBA087D72840851F63A51CBe1967CdA` | proxy runtime 810 B; `asset()` = wNXM `0x0d438F3b5175Bebc262bF23753C1E53d03432bDE`; owner/beneficiary EOA `0x47898746B627B73EB781d834e0F2Ac98d62763a6`; `paused=false`; `withdrawDelay=172800` (2 days); `adminPercent=200` (20% of rewards); `adminFees=6.360344534234068481 wNXM`; `pending=10.926716429330824558` stNXM shares |
| stNXM implementation | `0xAAf02d93686107CE2793b90f33C86bdA2Ea9E5f3` | `totalAssets()=129,905.889979964024470385 wNXM`; `totalSupply()=134,862.569128836170334441 stNXM`; `stakedNxm()=111,399.322784126896881313`; `unstakedNxm()=18,512.927540371361657553`; `totalAssets = staked + unstaked - adminFees` exact; `convertToAssets(1e18)=963,246,442,798,097,978` (NAV 0.963246442798097978 wNXM/stNXM) |
| stNXM/wNXM Uniswap V3 pool | `0xfD5bAEBc1b49b870BA8BCFC11c1F4e085C4B2Fbc` | `token0=wNXM`, `token1=stNXM`; `fee=500` (0.05%); `liquidity=7,500,090,000,000,000,000,405`; `slot0.sqrtPriceX96=81,269,851,096,785,595,113,244,677,322`, `tick=508`; spot ≈ 0.95047 wNXM/stNXM; 30-minute TWAP used by vault = 0.950471159306118571 wNXM/stNXM |
| Protocol-owned LP NFT | `dexTokenIds(0)=1179242` on NPM `0xC36442b4a4522E871399CD717aBDD847Ab11FE88` | `ownerOf(1179242)=0x5B423e07dFBA087D72840851F63A51CBe1967CdA` (stNXM vault owns the LP position) |
| Vault LP accounting (`dexBalances()`) | stNXM implementation | `assetsAmount=7,311.916093361868479216 wNXM`; `sharesAmount=7,692.930195189630199513 stNXM` virtual shares at 30m TWAP; `totalSupply()` subtracts `sharesAmount` from ERC20 total supply; `totalAssets()` adds only `assetsAmount` |
| StNxmOracle | `0x3ce04FFcFa90653e932578345e70905D4768112C` | `TWAP_PERIOD=1800`; `price()=950,471,159,306,118,571,000,000,000,000,000,000` (0.950471159306118571e18 wNXM per stNXM × 1e18); `startTime` guard `sanePrice` allows ≤50%/yr growth; used by Morpho, not by `dexBalances()` |
| Uniswap V2 wNXM/WETH pair (acquisition/sale venue used in full PoC) | `0x23bFf8ca20AAc06EFDf23cEe3B8ae296A30Dfd27` | factory `0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f`; `token0=wNXM`, `token1=WETH 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`; reserves ≈ 2,082.16 wNXM / 62.854 WETH |
| arNXM / TokenSwap (context) | arNXM proxy `0x1337DEF1FC06783D4b03CB8C1Bf3EBf7D0593FC4`; TokenSwap `0x40dde0a2589268c84a854eb733d90d9fe96ddd2c` | arNXM `aum()=84,667.954363154750029529 NXM`, `totalPending()=8,033.688807181905284819 NXM`; TokenSwap fixed rate 0.960273895920000000, stNXM reserve 12,451.789185974462746360 covers non-DEAD arNXM 12,966.914166926112328768 × rate (840,083,649,635 wei dust) — not the source of this finding |

WETH/NXM reference prices at report time: ETH ≈ $1,506, wNXM ≈ $45.6, NXM ≈ $45.9 (DefiLlama/CoinGecko, 2026-12-21; pinned-block timestamp 2026-12-21T03:54:35Z).

## Bug

`stNXM` is an ERC-4626 vault that owns a Uniswap V3 wNXM/stNXM LP position (`dexTokenIds[0]=1179242`, owner confirmed = stNXM proxy). The vault minted **virtual stNXM** to seed the pool and accounts for it as follows in the implementation `0xAAf02d...`:

- `totalSupply()` returns `super.totalSupply() - virtualShares`, where `virtualShares` is the stNXM amount in the vault's LP position as valued by `dexBalances()` at the **30-minute Uniswap TWAP**.
- `totalAssets()` includes `stakedNxm() + wNXM balance + nxm balance + dexBalances().assetsAmount + morphoBalance() - adminFees`; for the LP position it counts only the **wNXM side** (`assetsAmount`), because the virtual stNXM side is netted out of supply.
- `dexBalances()` values both LP sides at the 30-minute TWAP (`OracleLibrary.consult(pool, 1800)` + `TickMath.getSqrtRatioAtTick` + `PositionValue.total`).

At block 26676200 the pool spot/TWAP price of stNXM is **≈ 0.95047 wNXM per stNXM**, while `convertToAssets(1 stNXM)` (real NAV, inclusive of accumulated Nexus staking rewards/fees) is **0.963246442798097978 wNXM per stNXM** — the protocol-owned LP sells virtual stNXM at a **≈ 1.33% discount to NAV** (`0.012775 wNXM per stNXM`). The vault has 7,692.930195189630199513 virtual stNXM in the LP position (excluded from `totalSupply()`).

When an unprivileged user buys stNXM from that V3 pool:

1. The pool transfers `ΔstNXM` of its virtual stNXM to the buyer; the vault's LP position loses `ΔstNXM` and gains the wNXM paid.
2. `dexBalances().sharesAmount` decreases by `ΔstNXM`, so `stNXM.totalSupply()` **increases** by `ΔstNXM` — the bought virtual shares become real, outstanding claims.
3. The vault's `totalAssets()` increases only by the wNXM received (`ΔwNXM`), which at the pool price is less than `ΔstNXM × NAV`.
4. The buyer calls `stNXM.redeem(shares, buyer, buyer)` and, after `withdrawDelay = 2 days`, `withdrawFinalize(buyer)`. `withdrawFinalize` burns the shares and transfers `convertToAssets(shares, Floor)` **at the current NAV** (≈ 0.963246 wNXM/share), taking the difference from existing stNXM shareholders.

This is value creation for the buyer / dilution of existing stNXM holders from issuing shares below NAV; it is separate from TWAP oracle manipulation (the `deposit + sell stNXM + redeem` strategy is tested separately and is not materially profitable, because moving the TWAP moves `assetsAmount` and `sharesAmount` in offsetting directions). The core coupled-state inconsistency is: **virtual shares excluded from supply while their LP-side price is the AMM/TWAP price, not NAV, and they can be converted to real shares at the AMM price and redeemed at NAV**.

## Fork-executed path (deployed code, block 26676200)

### Direct path (existing wNXM holder; no acquisition/sale slippage) — `EaseAuditTest.testFuzz_buyBelowNavGrossProfitBounded` / diagnostic scan

Attacker starts with 10,000 wNXM (test capital; only the spent amount matters). For an input of `x` wNXM swapped into the V3 stNXM/wNXM pool (`zeroForOne=true`), then `redeem` of all received stNXM, `vm.warp(+withdrawDelay+1)`, and `withdrawFinalize`:

| wNXM paid into V3 pool | stNXM received | wNXM after finalize | Gross wNXM profit |
|---:|---:|---:|---:|
| 0.1 | 0.105166306690971015 | 0.101301070851533921 | **+0.001301070851533921** |
| 0.5 | 0.525802783104662175 | 0.506477642084072945 | **+0.006477642084072945** |
| 1 | 1.051533699175475360 | 1.012886022085940590 | **+0.012886022085940590** |
| 5 | 5.254795581666407478 | 5.061660857018163694 | **+0.061660857018163694** |
| 10 | 10.502417702061567248 | 10.116407497924196992 | **+0.116407497924196992** |
| 50 | 52.226903169503519745 | 50.307259009739611103 | **+0.307259009739611103** |

Constant-product approximation of the pinned pool state (`x=7,311.916 wNXM`, `y=7,692.930 virtual stNXM`, fee 0.05%, NAV 0.9632464) gives an optimum at ~49.3 wNXM bought for **~0.304 wNXM gross profit**; beyond that price impact pushes the pool above NAV. At 100 wNXM input the direct path is already negative. Thus the gross extractable value from the discount is bounded at ≈ 0.304 wNXM (~$13.8 at wNXM ≈ $45.6). The pool price is pushed to NAV after the trade, so the opportunity exhausts until NAV grows or the owner rebalances.

### Full external-attacker round-trip starting and ending in WETH — `EaseArbPoCTest.test_poc_fullWethRoundTripProfit` (PASS)

The PoC starts with native ETH → WETH, buys exact wNXM out on the real Uniswap V2 wNXM/WETH pair (`0x23bF...`), swaps all wNXM → stNXM on the real Uniswap V3 pool (`0xfd5b...`), calls `redeem`, warps `withdrawDelay+1`, calls `withdrawFinalize`, then sells all received wNXM back to the V2 pair for WETH. It measures gas used and gas cost at the block's actual `block.basefee=42,293,776 wei`.

Pinned-block results (full log: `work/easedefi.org/evidence/ease_arb_poc.log`):

| Desired wNXM out of V2 pair | WETH paid for wNXM (wethIn) | wNXM after redeem/finalize | WETH received selling wNXM (wethOut) | Net WETH (before gas) | Gas used / gas cost | Net after gas |
|---:|---:|---:|---:|---:|---:|---:|
| 1 wNXM | 0.030292411168645210 | 1.012886022085940590 | 0.030498839268080954 | **+0.000206428099435744** | 2,193,852 / 92,786,285,065,152 wei | +0.000113642 WETH |
| 10 wNXM | 0.304239799608053001 | 10.116407497924196992 | 0.305929237561968439 | **+0.001689437953915438** | 2,193,666 / 92,778,418,422,816 wei | +0.001596660 WETH |
| 20 wNXM | 0.611430288530638509 | 20.205218506300406780 | 0.613978570254179981 | **+0.002548281723541472** | 2,194,118 / 92,797,535,209,568 wei | +0.002455484 WETH |
| **30 wNXM** | **0.921614602119125520** | **30.266551987845909915** | **0.924194817436199214** | **+0.002580215317073694** | **2,194,072 / 92,795,589,695,872 wei** | **+0.002487420 WETH (~$3.75)** |
| 40 wNXM | 1.234836720621137256 | 40.300525971063888058 | 1.236625549558705110 | +0.001788828937567854 | 2,194,076 / 92,795,758,870,976 wei | +0.001696033 WETH |
| 50 wNXM | 1.551141489968675618 | 50.307259009739611103 | 1.551319153818593862 | +0.000177663849918244 | 2,194,118 / 92,797,535,209,568 wei | +0.000084866 WETH |
| 60 wNXM | 1.870574643183054868 | 60.286867686692790400 | 1.868324781367512159 | **−0.002249861815542709** | — | negative |

- **Optimal full WETH round-trip size at pinned state: ≈ 30 wNXM desired out** (≈ 0.922 WETH / ~$1,388 capital) → **net +0.00248742 WETH (~$3.75) after measured gas**; before gas +0.002580 WETH. At 20 wNXM: +$3.70 after gas; at 40: +$2.55; at 50: +$0.13; at 60 negative.
- **Gas break-even:** gross 0.002580 WETH / 2,194,072 gas = **1.176e9 wei = 1.18 gwei base fee**. At the pinned base fee 0.0423 gwei (and at the current live base fee ~0.0476 gwei when checked), gas costs only ~$0.14 and the path is clearly net positive. At ≥ ~1.2 gwei base fee the 30 wNXM path is gas-negative (a 5 gwei fee is ~$16.5 vs $3.89 gross).
- **Capital lockup:** the 2-day `withdrawDelay` locks the ~0.92 WETH spent for ~2 days; at 5% APY opportunity cost ≈ 0.00025 WETH (~$0.38), leaving ~$3.3–3.4 net at pinned low gas. No flash loan can be used because of the 2-day delay; the attacker needs to hold/source ~0.9–1.5 WETH-equivalent.
- **Existing wNXM holder route:** if the attacker already holds wNXM (no V2 acquisition/sale), direct V3 path at 50 wNXM yields +0.307259 wNXM gross (~$14.0), minus gas (~$0.03–0.14) and 2-day opportunity cost → ~$13 net. This is the maximum-value route and needs no AMM acquisition slippage; it is a direct wealth transfer from existing stNXM shareholders to the wNXM holder who buys the undervalued virtual shares.

## Economics and gate

The gate is **oracle/pool price vs NAV** at the pinned block, not a missing role or flash-loan manipulation:
- Trigger: `stNXM` Uniswap V3 pool spot/TWAP price (0.95047 wNXM/stNXM) is below `convertToAssets(1e18)` (0.963246 wNXM/stNXM) and the vault owns the LP whose virtual stNXM are excluded from supply.
- Capital/timing: ~0.92 WETH (~$1.39k) for the 30-wNXM full round-trip, or 49–50 wNXM (~$2.3k) for the existing-holder maximum; capital locked 2 days due to `withdrawDelay=172800`. No flash loan possible; no privileged role required; anyone can call `redeem`/`withdrawFinalize` and swap on public Uniswap pools.
- Net after costs at pinned state:
  - Full WETH round-trip optimum: **gross +0.002580 WETH, gas −0.0000928 WETH, opportunity −~0.00025 WETH → ≈ +0.00224 WETH (~$3.4) net**. Break-even base fee ~1.18 gwei; at pinned/current ultra-low base fee it is positive.
  - Existing-wNXM-holder optimum (~49–50 wNXM): **+0.304 to +0.307 wNXM gross (~$13.8–14.0), gas/opportunity ≈ −$0.5 → ~$13 net**.
- Repeated extraction: after the optimal buy the pool price reaches NAV; further extraction requires NAV to grow relative to pool price or owner rebalancing. Total value extractable at the pinned state is bounded by the ~0.304 wNXM gross gap implied by the AMM curve.
- The tested opposite strategy (`deposit wNXM → sell stNXM into pool → redeem remaining`, `testFuzz_oracleStrategyDepositSellRedeemNoProfit`) is ~zero/negative and confirms this is not a generic TWAP manipulation; it is the LP virtual-share accounting/price-vs-NAV gap.

## Before / after state (30 wNXM full round-trip, block 26676200)

- **Before:** stNXM `totalAssets=129,905.889979964024470385 wNXM`, `totalSupply=134,862.569128836170334441 stNXM` (excluding 7,692.930195189630199513 virtual stNXM in LP), NAV=0.963246442798097978; V3 pool spot/TWAP ≈0.95047 wNXM/stNXM; V2 wNXM/WETH reserves ≈2,082.16 wNXM / 62.854 WETH.
- **Trade:** V2 sends 30 wNXM for 0.921614602119125520 WETH; V3 receives 30 wNXM and sends stNXM (redeemed in full; after finalize attacker receives **30.266551987845909915 wNXM**, +0.266551987845909915 wNXM vs 30 bought). The vault's virtual shares decrease by the stNXM sold; after full redeem/finalize `totalSupply()` returns to ≈ its prior level and `totalAssets()` decreases by the ~0.26655 wNXM paid out at NAV above the wNXM received by the LP; existing holders' collective backing drops by ≈ 0.26655 wNXM / 129,906 totalAssets ≈ 2.05e-6 relative (0.000205% of assets for this size; the loss is bounded by the ~0.304 wNXM total gap due to curve price impact).
- **After sale:** V2 sends 0.924194817436199214 WETH for the 30.26655 wNXM; attacker WETH delta +0.002580215317073694 WETH gross / +0.00248742 WETH after gas.
- State files: `work/easedefi.org/evidence/state_batch.txt`, `shield_state.json`, `shield_params.json`, `shields.json`, `lineage_balances.json`; fork log `work/easedefi.org/evidence/ease_arb_poc.log`.

## Risks / caveats

- **Thin economics / gas conditional:** low severity. Full WETH round-trip net is ~$3.75 at pinned base fee; becomes negative above ~1.18 gwei base fee. Existing-wNXM-holder route max ~$13 gross and is more robust to gas but assumes the attacker already holds wNXM (or sources it OTC/from another venue without the V2 price impact).
- **2-day NAV/withdrawal risk:** attacker requests `redeem` and must wait `withdrawDelay=172800` seconds; stNXM NAV can change from Nexus staking rewards/claims/slashing/admin fees, and owner EOA `0x47898746...` can `togglePause()` (blocks `withdrawFinalize`/withdraw but not deposit/mint), `changeWithdrawDelay`, `changeAdminPercent`, `changeBeneficiary`, or `rescueToken` (owner functions). A pause during the 2-day window can trap the attacker's pending shares until unpaused.
- **Bounded total value:** pool is constant-product over virtual reserves (~7,311 wNXM / 7,693 virtual stNXM); buying ~30–50 wNXM moves price to/above NAV. Total gross gap is at most ~0.304 wNXM; it is not a drain of the $129.9k wNXM vault. External acquisition via the V2 pair suffers slippage (at 50 wNXM desired out, V2 cost/sale makes the round-trip much less profitable; optimum at 30).
- **Market/block state:** opportunity exists at pinned block 26676200; live pool price at some later blocks may be closer to NAV (Dexscreener at check time showed stNXM/wNXM near 0.969). The finding is pinned-block specific and disappears if the owner rebalances the LP / pool price ≥ NAV.
- **Design-intent ambiguity:** the discount may partly reflect the 2-day exit delay/liquidity premium and the protocol's LP price discovery. The exploit is economically an arbitrage against protocol-owned liquidity (and a share-issuance-at-below-NAV dilution); classified EXTRACTABLE because an unprivileged actor ends with more wNXM/WETH than they started with at pinned state, with the value coming from existing stNXM holders. Confidence MEDIUM (mechanism fork-proven; economics thin/gas-dependent; low severity).

## Reproduction

- Harness directory: `research/campaigns/remaining-defi-categories/waves/wave_4/work/easedefi.org/fuzz/` (`foundry.toml`, `test/EaseAudit.t.sol`; forge-std copied under `lib/forge-std`; archive RPC `BLOCKPI_RPC_URL` from `.env`; publicnode also works only after archive state check — BlockPi/DRPC/BlastAPI support the pinned state).
- Commands (from harness directory; heavy work serialized with `flock /tmp/phase6-heavy-2.lock`):
  - `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26676200 --match-contract EaseArbPoCTest -vv` → `test_poc_fullWethRoundTripProfit` PASS; log `evidence/ease_arb_poc.log`.
  - `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26676200 --match-contract EaseAuditTest --fuzz-runs 1000 -vv` → 13 tests incl. 9 `testFuzz_*`; log `evidence/ease_audit_1000.log`.
  - `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26676200 --match-contract KnownPositiveControlsTest -vv` → 2 known-positive controls PASS; log `evidence/known_positive_controls.log`.
  - `FOUNDRY_INVARIANT_RUNS=100 FOUNDRY_INVARIANT_DEPTH=500 forge test --fork-url <archive-rpc> --fork-block-number 26676200 --match-contract StNxmInvariantTest -vv` → stateful invariant harness (`StNxmHandler`, 4 invariants) is present in `test/EaseAudit.t.sol`; the full 100x500 run was attempted but not completed due to shared BlockPi RPC throttling/stall and lock2 contention (exact blocker recorded in `evidence/stnxm_invariant_NOT_COMPLETED.txt`). The 9,000-run deployed fork fuzz suite + 2 known-positive controls + deterministic PoC above completed and passed.
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_4/results/easedefi.org.json` (verdict EXTRACTABLE / MEDIUM; no EX number assigned).
- Related negative context: all other 15-row insurance matrix rows and U-01..U-12 / INS-01..INS-10 classes are covered in the result JSON; 125 deployments / 114 code-hash clusters / 49 RCA shields complete address discovery in `addresses/easedefi.org.json`; legacy value holders (arNFT, old TokenSwap, BribePot, gvEASE, ReferralRewards, FarmController/ARMOR) were checked and found owner/onlyGvToken-gated with no unprivileged sweep.
