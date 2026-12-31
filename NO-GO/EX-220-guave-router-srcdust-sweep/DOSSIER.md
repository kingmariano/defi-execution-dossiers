# Guave — unprivileged full-balance `srcDust` sweep in GuaveRouter (any ERC-20 held by the router)

**Protocol:** Guave (`guave`, queue rank 1489, wave 30 agent 21, DEX Aggregator / `aggregators`)
**Verdict:** **EXTRACTABLE — HIGH**
**Primary chains / pinned blocks:** Polygon block **99595256** (`0x439cee3e…3191b`), Base block **74540188** (`0x41ee7704…e1fd`); same router bytecode verified on Ethereum, Arbitrum, Optimism, Polygon, Base.
**PoC:** `waves/wave_30/work/guave/fuzz/test/GuaveSourceDust.t.sol`
**PoC log:** `waves/wave_30/work/guave/evidence/test_run.log`
**Evidence:** `addresses/guave.json`, `waves/wave_30/work/guave/evidence/{discovery.json,guave_pins_check.json,guave_prices.json,sourcify_guave.json,GuaveRouter.sol}`

## 1. Deployments affected

All five current GuaveRouter deployments are exactly the same 3,553-byte runtime (keccak `0x57bba799f2a98383525bd02fd7ee3b96e9401a1a92ffe2b569055101f4a86257`), Sourcify `exact_match` for `src/GuaveRouter.sol`, solc 0.8.39 viaIR, owned by deployer EOA `0x191700169dfb020293b21c4ac9abea304dad6698`:

| Chain | GuaveRouter | FeeCollector (current) |
|---|---|---|
| Ethereum | `0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6` | `0xdfaa88d2371e81da0b0bcf40e4a8952180859a74` |
| Arbitrum | `0x428cD277fa23a073D5F4Cc39FA95196DE64bDaF9` | `0x28bf3186b3d7066ee95cc697b23b09c95e4fa015` |
| Optimism | `0x3D888DDeDE57C995690b789b818cC4C4823aAEab` | `0x96504784D9bA3cC1c65ccEa30270f7515aD1C6Dc` |
| Polygon | `0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6` | `0xdfaa88d2371e81da0b0bcf40e4a8952180859a74` |
| Base | `0x94583743e729377367ccF6B7cC5a973A62be9e99` | `0x0811746e91d2afc12d9eab87eaf749dbeb26f867` |

Legacy Router predecessors deployed by the same EOA (`FlatExRouter` v1/v2, early Base routers) contain the same `srcDust = balanceOf(this)` pattern and hold small airdrop dust (details in `addresses/guave.json` / `work/guave/evidence/discovery.json`).

## 2. Bug

`GuaveRouter.swap(address router, address srcToken, uint256 srcAmount, address dstToken, uint8 tier, bytes swapCalldata)` pulls `srcAmount` of `srcToken` from `msg.sender`, approves the whitelisted router for `srcAmount`, executes arbitrary `swapCalldata` on the whitelisted router, and then forwards the **entire remaining `srcToken` balance** of the router to `msg.sender`:

```solidity
uint256 srcDust = IERC20(srcToken).balanceOf(address(this));
if (srcDust > 0) IERC20(srcToken).safeTransfer(msg.sender, srcDust);
```

`srcDust` is not restricted to unspent input of the current call (`srcAmount - spent`); it is the contract's full pre-existing balance. Because `srcAmount` may be `0` and `swapCalldata` is caller-supplied (only `whitelistedRouters[router]` is checked), an attacker can:

1. Call `swap` with `srcAmount = 0`, `srcToken = dstToken = <any token held by the router>`, and `swapCalldata = 0x8da5cb5b` (`owner()` on the whitelisted KyberSwap `MetaAggregationRouterV2` `0x6131B5fae19EA4f9D964eAc0408E4408b66337b5`); the view call returns `success = true`.
2. `safeTransferFrom(msg.sender, router, 0)` and `forceApprove(router, 0)` succeed for standard ERC-20s.
3. `dstAmount = balanceAfter - dstBefore = 0`; then `srcDust = balanceOf(router)` and the full router balance is transferred to the attacker.
4. Pay only `msg.value = tierFees[0] = 6,099,435,462,298 wei` (about $0.009 at ETH $1550 on Base; about $0.00000035 on Polygon POL at $0.0569) — the minimum fee tier, since `tier` is supplied by the caller and clamped to `tierCount-1`.

There is no owner/role/signature gate: the function is external, payable, and `nonReentrant` only. A whitelisted router is immutable per deployment (Kyber MetaRouter `0x6131…`), so the harmless `owner()` selector is always available and returns success. No approvals or victim action are needed.

**PoC result:** all 3 fork tests pass against the deployed router code at the pinned blocks:
- Base `0x9458…`: sweeps `50e18` SANTA (`0xBE5f…4CA3`) from router to attacker in one call (`test_fork_base_srcDust_sweeps_santa`).
- Polygon `0x00d257…`: sweeps `100e18` EVAA (`0xfB10…5266`) and `50e18` BEAT (`0x3504…4Bc0`) (`test_fork_polygon_srcDust_sweeps_evaa`, `..._beat`).

(One additional Base PENGU candidate token path reverted in the fork — its token address behaved non-standardly at the pin; it is excluded from the economics. SANTA/EVAA/BEAT are standard and succeeded.)

## 3. Before / after state (fork PoC)

| State | Before | After |
|---|---:|---:|
| `EVAA.balanceOf(0x00d257…)` (Polygon 99595256) | `100,000,000,000,000,000,000` (100 EVAA) | `0` |
| `EVAA.balanceOf(attacker)` | `0` | `100,000,000,000,000,000,000` |
| `BEAT.balanceOf(0x00d257…)` | `50,000,000,000,000,000,000` (50 BEAT) | `0` |
| `beat.balanceOf(attacker)` | `0` | `50,000,000,000,000,000,000` |
| `tierFees(0)` on Polygon | `6,099,435,462,298 wei` POL sent to FeeCollector | same (fee is forwarded) |
| `SANTA.balanceOf(0x9458…)` (Base 74540188) | `50,000,000,000,000,000,000` (50 SANTA) | `0` |
| `SANTA.balanceOf(attacker)` | `0` | `50,000,000,000,000,000,000` |

Full router token inventory at the pins is in `work/guave/evidence/discovery.json` and `guave_pins_check.json`.

## 4. Economics (attacker net positive)

Polygon tier-0 fee is `6,099,435,462,298 wei` POL = `0.0000061 POL × $0.05689 = $0.000000347`; gas price at pin `275 gwei`, ~150k gas = `41.25e12 wei POL = $0.00000235` per call. Roughly 7 calls cost ≈ `$0.000017` total. Router-held token value at Polygon pin (DexScreener prices 2026-12-24):

| Token | Router balance | Price | USD |
|---|---:|---:|---:|
| EVAA `0xfB10…5266` | 100 | `$0.00009119` | `$0.009119` |
| BEAT `0x3504…4Bc0` | 50 | `$0.0001816` | `$0.00908` |
| GENESIS `0x1Dd0…F681` | 50,050 | `$0.0000001821` | `$0.009115` |
| AI `0xC098…8D68` | 20 | `$0.0004579` | `$0.009158` |
| SUT `0x000E…F000` | 50 | `$0.00007323` | `$0.003662` |
| SANTA `0xEB7a…94af` | 50,000 | `$0.00000002126` | `$0.001063` |
| AAI `0x7708…795f` | 0.9345 | `$1.694e-7` | `~$0.00000016` |
| GENESIS2 `0xAAA6…9000` | 100 | no DEX pair | `$0` |

Gross Polygon sweep ≈ **`$0.0412`**; net after fees/gas ≈ **`$0.0412`**. Base SANTA alone is `50 × $0.0002144 = $0.01072`; Base costs tier-0 fee `0.000006099 ETH × $1550 = $0.00945` plus gas (`163k gas × 0.006 gwei ≈ 0.00000098 ETH = $0.00152`) ≈ `$0.01097`, i.e. roughly break-even/slightly negative on Base at the pinned gas price; the reliable positive extraction is the Polygon multi-token sweep (and the same bug exists on every chain whenever a token with >$0.01 value is sent/airdropped to the router). Attacker capital: only the tiny tier-0 fee (`$0.0000034` per call on Polygon); no flash loan, approvals, positions or lockup. Token sales can use the existing Uniswap pools reported by DexScreener (`EVAA $72.9k`, `BEAT $145k`, `GENESIS $145k`, `AI $366k`, `SUT $58k` liquidity).

## 5. Path / reproduction

- `work/guave/fuzz/foundry.toml`, `src/IGuave.sol`, `test/GuaveSourceDust.t.sol`: fork tests use `vm.createSelectFork("https://polygon-bor-rpc.publicnode.com", 99595256)` and `"https://mainnet.base.org", 74540188`; run `forge test -vv` (3 passed in `test_run.log`).
- Manual reproduction: call `GuaveRouter.swap(0x6131B5fae19EA4f9D964eAc0408E4408b66337b5, EVAA, 0, EVAA, 0, 0x8da5cb5b)` with `value = tierFees(0)`. `dstAmount` is 0; full EVAA balance is sent to the caller.
- Related issues: legacy `FlatExRouter`/early Base routers have the same full-balance `srcDust`; their current airdrop balances are included in `discovery.json` (smaller, and each call still pays the chain's tier-0 fee).

## 6. Risks / notes

- The token list can change at any time; any ERC-20 accidentally transferred, airdropped or left in the router is immediately sweepable by anyone. The owner's only recourse is `rescueToken` (onlyOwner) before someone calls `swap`; no unprivileged countermeasure exists.
- `srcDust` semantics also mean a future legitimate swap with a token the router already holds will pay that balance to the caller instead of the protocol.
- Read-only audit; all state changes are local fork simulations, no mainnet broadcast/private keys.
