# Cleave — mis-seeded v4 N/P pool lets anyone split USDS and sell OTM N for pool P (Ethereum)

- **Slug:** `cleave` · **Wave 22, agent 20** · queue rank 1089 · category `Options` · track `basis-options`
- **Verdict:** `EXTRACTABLE` · **Confidence:** `MEDIUM` (deterministic pinned-block fork PoC and positive after gas at the pinned low base fee; profit is tiny and gas-sensitive, and the split/settle path is time-gated by maturity)
- **Chain / pinned block:** Ethereum mainnet (chain id 1), block **26,695,000** (`2026-12-23 18:53:59 UTC`; timestamp `1798052039`, block hash `0x0bfd6ae63646044d05539cf7d355f2ae7ae74a312b82eeb0f8667607db79f9b5`, base fee `153,494,957` wei = `0.1535 gwei`)
- **Series / pool in scope (live):**
  - `Series` s4 `0x9799236cfe61625f14ddDbCee7f6Dd7de5d158d2` — `Cleave USDS USD1 25 Dec 26`, collateral USDS `0xdC035D45d973E3EC169d2276DDab16f1e407384F`, strike `1e18`, maturity **`1798185600` = 2026-12-25 00:00:00 UTC**; `collateral() = 1 USDS`; `P` `0xD2Bd918435F3DB43f6b04d5AF6831a6b2eAE4D71`, `N` `0x518044329ECF82D3C0584E98E914Da1aa0dbb712` (`totalSupply` 1e18 each)
  - Oracle `0xd4deaa0c8daa3f578f390401d6607e83ab48f053` (slice USDS/USDC oracle; `price() = 997,306,413,051,000,000` at pin; `strike = 1e18`)
  - Uniswap v4 `PoolKey`: `currency0 = N` (18 dec), `currency1 = P` (18 dec), `fee = 10000` (1%), `tickSpacing = 200`, `hooks = address(0)`; PoolManager `0x000000000004444c5dc75cb358380d2e3de08a90`; pool id `0x536a9f19895f63681983045bb622dddbc82be5cc290cad472c492a8e47395105`
  - Pool state at pin: `slot0` raw `0x0000000027103e83e8ffd3e20000000000000000918c6de3dbc227db4165c710` → `tick = -11294`, `lpFee = 10000`; liquidity `0x07d9cade850a88c3 = 565,706,285,275,318,467`; initial pool inventory **0.995 N + 0.32163176 P** (deployer `0x1154c68ebc34cd61e089b7f6beadf111dae1097e` holds the remaining 0.005 N + 0.67836824 P)
- **Router / seeder:** OptionRouter v2 `0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498`; NpPoolSeeder `0x4c407f403fe83657b7fed2339242507d24e6fbee`
- **PoC / harness:** `waves/wave_22/work/cleave/fuzz/` (`test/Cleave.t.sol`, `test_cleave_s4_extract_5/10/20`, `testFuzz_cleaveS4ProfitBound`); evidence `waves/wave_22/work/cleave/evidence/`
- **Address discovery:** `addresses/cleave.json` (full pass; complete on Ethereum; 31 deployments, 5 Series, both factories, 4 oracle families, 2 routers, seeder, marketplace, 12 split tokens)

## Protocol and scope

Cleave is an Ethereum options-split protocol. A permissionless `SplitFactory` (`0x86a64e50092155cfe63cedeba4e7cd29bf495921`) creates a `Series` for a collateral asset, strike, maturity and oracle. `Series.splitERC20(amount)` (or `split()` for native ETH) escrows the collateral 1:1 and mints `amount` P + `amount` N. At settlement:

- `f = min(1, strike / x)`, where `x` is the oracle price at maturity;
- P redeems `f` units of collateral per P token (cash leg, capped at strike);
- N redeems `1 - f` units per N token (upside leg, a call struck at the strike);
- `combine(amount)` burns equal P and N for 1:1 collateral at any time.

There is no admin or upgrade proxy on Series/factory/tokens; the oracle is immutable. The live s4 USDS series has strike = 1 USD per USDS; at the pin `x = 0.997306 < strike`, so P is worth ~1 USDS and N is **out of the money (fair value ≈ 0)**. The v4 pool seeded for s4 nevertheless prices **1 N at 0.323 P** (tick `-11294`: `P/N = 1.0001^-11294 ≈ 0.3233`), i.e. the pool overpays ~0.323 USDS for an OTM N token whose fair value is `0`. The pool holds 0.32163176 P of inventory, which is the extractable amount.

The same reciprocal mis-seeding is present in all five new-series pools (ticks 58413, -26760, -17467, -11294, -23210), but s1/s2/s3/s5 are already matured and unsettled (`settle()` reverts `OLD` because the oracle observation window aged out), so only s4 is still splittable and settleable. Only s4 yields the live path.

## Finding — mint N by splitting 1 USDS, sell N into the v4 pool for P, settle and redeem P

`s4` has 1 USDS of collateral and 1 P + 1 N outstanding. The deployer seeded the v4 N/P pool at the reciprocal/wrong ratio (P/N = 0.323 instead of the economically correct `P/N ≈ f/(1-f) → N` is nearly worthless). Any unprivileged account can:

1. Acquire USDS (ordinary ERC-20) and approve OptionRouter v2 `0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498`.
2. Before maturity (`2026-12-25 00:00:00 UTC`), call `OptionRouter.buyPWithToken(series, key, collateralAmount = x, minPOut = 0, deadline = block.timestamp)`. The router calls `Series.splitERC20(x)` to mint `x P + x N`, then swaps the `x N` into the v4 pool for P and transfers all P to the caller. Because the pool prices N at 0.323 P, selling `x` N drains most of the pool's 0.32163176 P inventory. In the pinned fork, `x = 20 USDS` yields `20.306227643495706418 P` (a 0.30622764 P gain over the 20 P minted from the split), at `minPOut = 0` and 1% pool fee.
3. Wait until maturity (or run from a keeper at maturity; in the PoC `vm.warp(1798185720)`), call permissionless `Series.settle()`. At the pinned fork the oracle returns `settledPrice = 1.000903006295e18` and `f = 999097808389703394`.
4. Call `Series.redeem(pAmount = 20.306227643495706418e18, nAmount = 0)`. The Series burns P and transfers `pAmount * f / 1e18 = 20.287907535278971571 USDS` to the attacker. Started with 100 USDS (test-funded via `vm.store`; no role), the attacker ends with `100.287907535278971571 USDS`: **net +0.287907535278971571 USDS**.

The attacker is simply an ordinary holder of USDS; no admin, allowlist, signature, or privileged call is used. The only roles exercised are permissionless `splitERC20` (through the public router), the public v4 swap, permissionless `settle`, and `redeem`.

The same path can also be executed directly without OptionRouter: call `Series.splitERC20(x)`, then v4 PoolManager `swap`/`unlock` to sell N for P (router only wraps the split+swap for convenience). The OptionRouter v2 in scope encodes this path and is the simplest reproduction.

## Pinned-block state before / after the PoC

Pinned block `26,695,000`, `block.timestamp = 1798052039`, `baseFeePerGas = 153,494,957` wei; Chainlink ETH/USD at that block `0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419` = `1510.54263462` USD (8 dec).

| Item | Before | After `buyPWithToken(20 USDS)` | After `settle()` + `redeem(P)` |
|---|---:|---:|---:|
| s4 `collateral()` | `1,000,000,000,000,000,000` (1 USDS) | +20 USDS split → 21 USDS | `712,092,464,721,028,429` wei ≈ 0.7121 USDS (remainder backing outstanding P/N) |
| Attacker USDS | `100,000,000,000,000,000,000` (test-funded) | `80,000,000,000,000,000,000` | `100,287,907,535,278,971,571` |
| Attacker P | 0 | `20,306,227,643,495,706,418` | 0 (burned in redeem) |
| Attacker N | 0 | 0 (the 20 N minted were sold into pool) | 0 |
| v4 pool `tick` | `-11294` (`P/N = 0.3233`) | pool P drained to ~0.0154 P; N reserve ~20.995 | unchanged by settle/redeem |
| s4 `settled` / `settledPrice` / `f` | `false` / 0 / 0 | `false` | `true` / `1,000,903,006,295,000,000` / `999,097,808,389,703,394` |

The attacker's gain (`0.287907535278971571 USDS`) is paid by the v4 pool LP: the LP sold 0.306227643495706418 P (worth ~0.9991 USDS each at settlement) for 20 N tokens whose net payout is `20 * (1-f) = 0.0180438232 USDS`. The Series itself remains fully backed: total collateral equals the sum of P and N claims at `f` (up to integer floor rounding). `test_cleave_s4_extract_5` produces `+0.263003660923625394 USDS`; `test_cleave_s4_extract_10` produces `+0.282946042380298731 USDS`; `test_cleave_s4_extract_20` produces `+0.287907535278971571 USDS`. The gross ceiling is the pool's initial P inventory (≈0.32163176 P ≈ 0.3216 USDS), minus the 1% v4 fee and price impact.

The bounded fuzz `testFuzz_cleaveS4ProfitBound` at block 26,695,000 ran **1,000 runs** over `x ∈ [1, 50) USDS` and passed every run (asserting attacker USDS > 100e18 after settle/redeem; last logged run `x=2 USDS` produced profit `0.211991718042512020 USDS`). The deterministic tests also pass at block 26,694,000 with the same gross but a higher base fee (0.624 gwei), which is why the net-positive claim is tied to the pinned low-fee state.

## Economics (pinned block 26,695,000)

- Gross profit at `x = 20 USDS`: **0.287907535278971571 USDS** (USDS/USD oracle at pin `0.997306413051`; valued at ≈ **$0.28713**).
- Gas (measured on the pinned fork, `test_cleave_s4_extract_20`): `buyPWithToken` `333,149` + `settle` `260,526` + `redeem` `77,415` = **671,090** gas; plus a one-time `approve` (≈46,000 gas, included conservatively) = **≈717,090** gas.
  - At pinned base fee `0.153494957 gwei`, no priority fee: `717,090 * 0.153494957e-9 ETH = 0.00011006 ETH`; at ETH/USD `1510.54263462` = **$0.16625**. Net after gas ≈ **+$0.1209** (≈ +$0.1198 if USDS valued at 0.997306).
  - With a 0.05 gwei priority fee: gas price `0.2035 gwei`, cost ≈ `$0.2205`, net ≈ **+$0.0666**.
  - Break-even total gas price at the pin ≈ **0.265 gwei**; at block 26694000 the base fee was `0.624 gwei` (the same path would be negative there), which is why the pin and confidence are recorded as MEDIUM and gas-sensitive.
- Capital lockup: `x` USDS is locked in the Series from the split transaction until maturity (2 days from the pin) and redeemed after settlement; cost of carry on ~20 USDS for 2 days is negligible (<$0.01 at any normal stable yield). The pool P inventory caps the profit at ~0.32 USDS regardless of `x`.
- Time gate: split/`buyPWithToken` revert after maturity (`TradingClosed`), and `settle()`/`redeem()` require post-maturity and successful oracle `priceAt(maturity)`. The transaction must be entered before `1798185600` and settled/redeemed after it (or anyone can settle at maturity; the attacker's P is transferable and redeemable later).
- At `x = 5 USDS` net gross is `0.263003660923625394 USDS`; `x = 10` gives `0.282946042380298731 USDS`.

## Reproduction

```bash
CAMP=[local-workspace]/research/campaigns/remaining-defi-categories
cd "$CAMP/waves/wave_22/work/cleave/fuzz"
set -a; . [local-workspace]/.env; set +a
flock /tmp/phase6-heavy-2.lock -c \
  'forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26695000 \
    --match-test "test_cleave_s4_extract_20" -vv'
```

Expected log: `P out (reported): 20306227643495706418`, `settle ok: 1`, `settledPrice: 1000903006295000000`, `f: 999097808389703394`, `usds after redeem: 100287907535278971571`, `net profit vs initial 100 USDS: 287907535278971571`.

Pinned block 26,695,000 is an Ethereum mainnet archive block where `BLOCKPI_RPC_URL` served all state; state was also read at block 26,695,000 for the oracle, token supplies, and base fee.

## Risks / gates / limits

- **Gas gate:** the extraction is positive at the observed low base fee (`0.1535 gwei`, net ≈ +$0.12 at 0 priority, +$0.067 at 0.05 gwei priority), but negative above a total gas price of ~0.265 gwei. This is a thin, gas-sensitive opportunity, not a large-value drain.
- **Time gate:** s4 is still pre-maturity only until `1798185600` (2026-12-25 00:00 UTC). After that, split/`buyPWithToken` revert; the path must be entered before maturity and settled after. The other four series are already matured and frozen (oracle window aged out); they do not offer this path.
- **Pool inventory cap:** the v4 pool holds only 0.32163176 P; profit cannot exceed that regardless of attacker capital. Slippage and the 1% pool fee reduce the realized amount.
- **Settlement/oracle liveness:** `settle()` succeeded at the fork warp (`block.timestamp = 1798185720`) returning `settledPrice = 1.000903006295e18`; if the s4 slice oracle stops returning a price after maturity, settlement would revert and the attacker's P could still be combined only with N (which the attacker sold), i.e. the position would wait for oracle recovery or hold P until settlement. The slice oracle has a 7200 s window with 13 slices, and at the pin its price is fresh.
- **No other unprivileged drain of Series collateral found:** P/N are 1:1 collateralized; no admin mint, no arbitrary oracle setter, no upgrade proxy, no unchecked accounting path. The extraction is specifically from the external mispriced v4 pool LP, not from the Series solvency.

## Falsifier

If at Ethereum block 26,695,000 (or a later live block with the same Series `0x9799…`, router `0x7E7F…`, oracle `0xd4de…` and pool id `0x536a…`) the pinned-block path `approve USDS → buyPWithToken(series, key, x, 0, deadline) → warp past 1798185600 → settle() → redeem(pBal, 0)` produces `USDS after <= USDS before` for every `x` (or the pool tick/P reserve is no longer at the mis-seeded state, or the s4 oracle does not return a price at maturity), the EXTRACTABLE verdict is overturned. If the base fee rises above ~0.265 gwei before entry, the net-after-gas claim is also false at that time.

## Related liveness defect (not the extraction path)

The four matured series s1 (`0xa226…`, 0.025855 ETH), s2 (`0xcd44…`, 0.013 ETH), s3 (`0x9467…`, 0.01 1INCH), s5 (`0xA36B…`, 18.72 BAL) cannot be settled: their `PinnableOracle`/inner oracle observation window aged out and `priceAt(maturity)`/`settle()` revert `OLD`. Holders can only `combine()` equal P+N pairs (or hold tokens). This is a non-attacker liveness/stranded-value issue, not an unprivileged profit extraction; it is recorded in the result matrix and `notes`.
