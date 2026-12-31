# Doppi Finance — live LP oracle-vs-market basis extraction (BSC)

- **Slug:** `doppi-finance` · **Wave 16, agent 4** · queue rank 758 · category `Options` · track `basis-options`
- **Verdict:** `EXTRACTABLE` · **Confidence:** `HIGH` (deterministic pinned-block fork PoC, net positive after gas; small economics)
- **Chain / pinned block:** BNB Smart Chain (chain id 56), block **140,980,329** (`2026-12-23` UTC; timestamp `1798008898`, block hash `0x78afbdceee7529975f099a30f877a64662454b622912a0a7161c62c0266207c0`)
- **Current-generation value-bearing contracts:**
  - LP / share token `DoppiLiquidity`: `0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6` — 260.482002554360962941 USDT + 0.009937568684744367 BTCB
  - Router `DoppiLiquidityRouter`: `0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81`
  - Core `DoppiCore`: `0x469362685d424C458e3CeDF5F293a746932bBc26` — 232.851871565956171662 USDT
  - Chainlink BTC/USD feed used by the LP: `0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf` — answer `47,145.33310076` (8 decimals), updated 33 s before the pin
  - DEX route: Pancake V3 USDT/BTCB pool / router `0x13f4EA83D0bd40E75C8222255bc855a974568Dd4` (fee 500)
- **PoC / harness:** `waves/wave_16/work/doppi-finance/fuzz/` (tests `test/DoppiLpBasisArb.t.sol`, `test/DoppiInvariant.t.sol`; evidence `waves/wave_16/work/doppi-finance/evidence/poc_and_fuzz_1000.log`, `invariant.log`)
- **Address discovery:** `addresses/doppi-finance.json`; lineage/state in `waves/wave_16/work/doppi-finance/recon/` and `addresses/work/4/4.json`

## Protocol and scope

Doppi Finance is a BNB Chain structured product/options protocol. The Sep-2026 generation consists of a core trading engine (`0x4693…`), an LP share token (`0x9CaA…`), a liquidity router (`0xE3aA…`), an offer book (`0x3f19…`), opportunity/points/claim/treasury/fee-pool/private-automation contracts, and trader/private factories and bots. The LP holds USDT (asset A) and BTCB (asset B); the trading core holds USDT deposits for options positions.

Discovery on no-prefetch target `doppi-finance` was a full pass over DefiLlama config, the repository `doppi-repo` deployment scripts and broadcast records, Etherscan V2 verified source/creation data, BSC RPC state, CREATE-address nonce enumeration, and event/log checks. The deployer `0x6Abb788569C3658b4C4798dEb914e6151D7aFc1C` (nonce 403) created 92 code-bearing contracts; older deployer `0xDF138a6BE1cF2c397bF2359b7C355087fECFb79d` (nonce 51, also current owner of LP/core/router/offer) created 7 code-bearing contracts; 131 value-bearing/relevant contracts were checked at the pinned block, and 148 child contracts of deployed code-bearing addresses were classified. All value holders at the pin were enumerated; current live LP4 has the extractable BTCB basis exposure. Older generations (2026-01 and 2026-05) hold only dust / 100 USDT in a stale-liability LP; no larger live value path was found.

## Finding — LP shares are priced at the Chainlink oracle while redemption returns raw BTCB

`DoppiLiquidity` is an ERC-4626-style two-asset LP whose accounting is:

- `totalAssetsInAssetA() = USDT.balanceOf(LP) + BTCB.balanceOf(LP) * price / 1e8`
- `assetRatio()` splits total LP value between asset A and asset B using the same oracle `price` from `DALiquidityLib.getPriceWithFallback(chainLinkFeed, v3Pool, twapDuration, maxDelay)`.
- On `deposit(USDT, amount)`, the router calls `EntryPointAssetA.deposit`, which mints LP shares as
  `shares = amount * (LP.totalSupply() + 1) / (LP.totalAssetsInAssetA() + 1)`
  (OpenZeppelin ERC-4626-style conversion in `ERC7575.sol`) and transfers USDT to the LP.
- On `redeem(shares)`, `DoppiLiquidityRouter._redeem` splits shares by `assetRatio()` into EntryPointA and EntryPointB redemptions. EntryPointA/B call `LP.emergencyRedeemShares`/ERC-7575 conversion and transfer **pro-rata raw USDT and raw BTCB** out of the LP to the caller.

At the oracle valuation, deposit→redeem is value-conserving (less rounding/dust); the LP's BTCB is credited at Chainlink `47,145.33310076` USDT/BTC, but redemption hands the caller actual BTCB that can be sold on Pancake V3 where the realized swap price is higher. The user therefore captures the LP's oracle-vs-market basis on the BTCB it redeems, paid out of the LP's other asset. There is no signature, allowlist, or privileged role required: any address can call `deposit`, `getWithdrawableAmount`, and `redeem` on the live router, and the LP is not paused (`paused=false`, `entryPointsLocked=true` with EntryPoints already approved to the LP).

This is the basis-options track's **LP share accounting / oracle-vs-market basis** defect (class `BAS-02`/`BAS-06`/`U-06`). It is distinct from the historical `0x13073F…` uninitialized-initializer takeover described below.

## Pinned-block state before / after the PoC

Pinned block `140,980,329`, `block.timestamp=1798008898`:

| Item | Before | After `deposit(USDT, 1000e18)` + `redeem(max)` + Pancake swap |
|---|---:|---:|
| LP USDT (`0x9CaA…`) | 260.482002554360962941 | 531.454909887065249908 |
| LP BTCB (`0x9CaA…`) | 0.009937568684744367 | 0.004189960395423872 |
| LP `totalSupply()` | 802.186443626484060630 | changed by mint/burn (user shares burned) |
| LP `totalAssetsInAssetA()` | 728.991988408315585705 | changed accordingly |
| LP oracle price (8 dec) | 47,145.33310076 | 47,145.33310076 |
| Attacker USDT (bot starts with 1000e18) | 1000.000000000000000000 | 1000.271514576156073519 |
| Attacker BTCB after redemption | 0 | 0.005747608289320495 (swapped) |

The attacker's 0.005747608289320495 BTCB had an oracle value of **270.9729073327040917 USDT** and sold for **271.244421908860360486 USDT** on Pancake V3 (`swapOut` in the log), a basis gain of **0.271514576156073519 USDT**. Realized swap price was ~47,192.57 USDT/BTC vs Chainlink 47,145.33 USDT/BTC (≈0.100% premium; the 0.05% pool fee is already in `swapOut`).

## Path and exploit transaction sequence

1. Attacker approves USDT to `DoppiLiquidityRouter` (`0xE3aA45a9…`).
2. Attacker calls `deposit(USDT, D)`. Router pulls D USDT, calls `EntryPointAssetA.deposit(D, attacker)`, mints LP shares using `totalAssetsInAssetA()` at the Chainlink oracle, and transfers USDT into the LP.
3. Attacker calls `getWithdrawableAmount(attacker)` (caps by available assets after liabilities/reserve and by user shares). With no current interest liabilities at the pin, `maxWithdrawable` is the user's full share balance (or the capacity cap).
4. Attacker calls `redeem(shares)`. Router transfers LP shares from attacker, splits them using `assetRatio()` (oracle-valued), burns them, and sends the attacker pro-rata raw USDT and raw BTCB.
5. Attacker swaps the received BTCB to USDT on Pancake V3 (fee 500). The difference between DEX sale proceeds and the oracle value of the BTCB is the extracted basis; the attacker's net after gas is positive as long as the DEX premium exceeds gas/slippage and the LP has capacity.

PoC contract `ArbBot` in `waves/wave_16/work/doppi-finance/fuzz/test/DoppiLpBasisArb.t.sol` executes the five steps in one transaction. It loops at most six redemptions (the first `getWithdrawableAmount` already consumes all user shares) and swaps all BTCB via `exactInputSingle` (fee 500).

## Economics (pinned block 140,980,329)

- Gross profit at deposit `D = 1,000 USDT`: **0.271514576156073519 USDT**.
- Gas: 1,245,357 bot gas + 50,000 call overhead = 1,295,357 gas at 0.05 gwei = 0.00006476785 BNB; at BNB/USD `449.48516138` (BSC Chainlink feed `0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE`) → **$0.02911218** (USD8 `2911218`).
- **Net at D=1,000: ≈ $0.24240239** (`0.27151457 − 0.02911218`), before any capital cost; the capital is atomic/flash-loanable within one transaction.
- Observed bound in the same fork: deposit `D=100,000` yields **≈0.4611469 USDT gross** (earlier bounded scan; captures most of the LP's 0.0099376 BTCB basis). The theoretical ceiling is the full BTCB position times the basis: `0.009937568684744367 × (47,192.57 − 47,145.33) ≈ $0.4694` gross; the 1000-USDT PoC captures ≈57.8% of LP shares and therefore $0.2715 of that basis.
- 1,000-run bounded fuzz `testFuzz_BasisArbPositive(uint256 rawD)` with `D ∈ [100, 100,000] USDT` passed (all runs positive; log `poc_and_fuzz_1000.log`).
- Economic reality: the absolute extractable value is tiny (<$0.50) and self-limits because each redemption consumes LP BTCB basis; it is still positive-net unprivileged extraction, satisfying the campaign bar. The LP is left with more USDT and less BTCB; no LP insolvency, and the loss is borne by LP holders as basis loss.

## Reproduction

```bash
CAMP=[local-workspace]/research/campaigns/remaining-defi-categories
cd "$CAMP/waves/wave_16/work/doppi-finance/fuzz"
flock /tmp/phase6-heavy-2.lock -c \
  'FOUNDRY_FUZZ_RUNS=1000 forge test --no-match-contract DoppiLpInvariantTest \
    --fork-url https://bsc-rpc.publicnode.com --fork-block-number 140980329 -vv'
```

Expected: `DoppiLpBasisArbTest` 3/3 pass; `testBasisArbProfitAtPinnedBlock` logs `profit USDT wei 271514576156073519`, `gasCost USD8 2911218`, `profit USD8 27151457` and asserts `profit > 0` and `profitUsd8 > gasUsd8`. Invariant run `FOUNDRY_INVARIANT_RUNS=3 FOUNDRY_INVARIANT_DEPTH=100` passed 300 calls (145 redeem reverts are capacity-bound expected reverts; handler oracle value non-increasing).

## Risks / gates / limits

- **Basis convergence:** the profit exists only while Pancake V3 BTCB/USDT (plus 0.05% fee and slippage) trades above Chainlink BTC/USD by more than gas. At the pin the premium was ~0.10% ($0.469 max on the LP's 0.00994 BTCB); if the premium closes, the transaction is not profitable.
- **Capital and capacity:** deposit size must be large enough to own a meaningful share of the LP; `getWithdrawableAmount` also enforces the 10% reserve and current interest liabilities. No flash-loan fee is needed if the attacker has temporary USDT; capital is returned atomically in the same transaction.
- **Oracle freshness:** Chainlink BTC/USD was 33 s old at the pin; `getPriceWithFallback` falls back to Uniswap V3 TWAP outside freshness. The PoC relies on the actual live oracle state at the pin, not a mock.
- **LP state changes:** after an extraction the LP's BTCB decreases; repeat gross opportunity is bounded by the remaining BTCB. LP is not paused and EntryPoints are locked (`entryPointsLocked=true`), so the path is live at the pin.
- **TVL is split across generations:** LP4 (`0x9CaA…`) holds the live basis inventory; older LP generations hold dust or 100 USDT in a stale-liability position (`0x3Df1…`) not usable for this path.

## Historical / separate finding on old core (not the basis extraction)

Old `DoppiCore` `0x13073F01791C01Fd6b73fc1B9558B7944f9a0D7e` (2026-08-06 generation) constructor lacked `_disableInitializers()`. It was initialized by attacker contract `0xc484c88341e25908e435192c31d82b3f283c7a61` with fake LP `0x829c44188c6e262f6db3e79a12599f1fb213fb8b`; core currently holds 0 USDT/0 ETH, shows `totalBuyDeposits=103.583549576657716784`, `nextPositionId=1`, `nextProcessId=1`, and its LP1 `0x3Df1Eb646f4B39441d73AdbFE6e14710f5877CDE` still holds 100 USDT behind `totalSupply=100e18`. The current-generation contracts (`0x4693…`, `0x9CaA…`, `0xE3aA…`) do not use or trust the old core; the old takeover is historical evidence of the initializer class and is not the live extraction path.

## Falsifier

If at BSC block 140,980,329 (or a later live block with unchanged code) an unprivileged `deposit(USDT,D) → getWithdrawableAmount → redeem → Pancake V3 swap` for any `D` does not increase the attacker's USDT-equivalent balance after gas (e.g. because the DEX premium is ≤ fees/slippage, the LP has zero withdrawable capacity, or the router/LP is paused), or if the deployed LP/router bytecode at those addresses differs from the verified source and sell path, the extraction claim is overturned. The pinned fork log and the 1,000-run fuzz are the positive evidence; the current chain state at block 140,980,329 is the state witness.
