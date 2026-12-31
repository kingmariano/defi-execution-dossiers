# Dirol — surplus fee bypass via caller-supplied `quotedAmountOut` (CoreAggregator `swap`)

## Target

- Protocol: Dirol (Monad chain id 143, DEX Aggregator)
- Queue: wave 30, agent 9, slug `dirol`, category `DEX Aggregator`, track `aggregators`
- CoreAggregator proxy: `0x646462f4d0168A94fE1884c8ae82148a3618A18d`
- Implementation: `0x41C5f86c0318b857dEC0c8d6B973A858f718A17d` (30052 bytes; keccak `ab4c4e43f46ceba8076a28bd4e8792d4f0092da1964eaad83e744842d8781e6f`)
- Finalizer helper (delegatecall target): `0x3c494B12A6554157Be505E93d899e35e61e8e3cc` (`c4718049`)
- Fee collector Safe: `0x14F6c3B887d12147B80a0172099Db0E62D368653` (Gnosis Safe v1.4.1, 3/4)
- Owner: `0x9603e52146d02Aa2eD5B6A71E43933ac07940B12`
- Pinned block: `133500000`
- Configuration at pinned block: `feeBps() = 0`, `surplusShareBps() = 3200` (32%), `feeReceiver() = 0x14F6...`, `permit2() = 0x000000000022D473030F116dDEE9F6B43aC78BA3`

## Bug

`CoreAggregator.swap(SwapParams)` takes a caller-supplied field `quotedAmountOut`. After the routes execute, the finalizer computes the protocol's positive-slippage (“surplus”) fee from **that untrusted caller parameter**:

```
surplus = totalAmountOut - quotedAmountOut     (only if quotedAmountOut != 0 and quotedAmountOut < totalAmountOut)
fee     = floor(surplus * surplusShareBps / 10000)   // surplusShareBps = 3200 => 32%
transfer fee -> feeReceiver (Safe)
transfer (totalAmountOut - fee) -> recipient
```

There is no binding of `quotedAmountOut` to a signed quote, an API/relayer signature, or `minAmountOut`. Any caller can therefore set `quotedAmountOut = 0` (special-cased to no fee) or `quotedAmountOut >= totalAmountOut` (no positive surplus) to suppress the 32% surplus fee and retain the full output. The only on-chain constraint in the frontend/ABI path is a UI-side clamp for nonzero values (`m != 0 && m < minAmountOut => m = minAmountOut`); setting 0 or a large value is unconstrained and any user can edit transaction calldata.

This is not an admin/keeper path: any swapper can call `swap` directly on the public proxy with their own approval or Permit2 flow.

## PoC and reproduction

Harness: `waves/wave_30/work/dirol/fuzz/test/DirolPoC.t.sol` (`test_feeBypassProof`)

```
cd $WS/research/campaigns/remaining-defi-categories/waves/wave_30/work/dirol/fuzz
forge test --match-path test/DirolPoC.t.sol --match-test test_feeBypassProof \
  --fork-url https://rpc.monad.xyz --fork-block-number 133500000 -vv
```

Observed (snapshot-reverted so both calls execute at the same block state):

```
quoted=0 out: 840
quoted=0 fee to feeCollector: 0
quoted=100 out: 604
quoted=100 fee to feeCollector: 236
```

Route used (real live route from the Dirol API at the pinned block, 0.1 WMON → USDC):
1. router `0xf7Da47D6CF2e2C75cee4bCCD5b1d60dFF1F65c9A`, routerType 15, path `abi.encode(router, 0)`
2. router `0x74d80eE400D3026FDd2520265cC98300710b25D4`, routerType 12, path `[1, 3]`
3. router `0x1b81D678ffb9C0263b24A97847620C99d213eB14`, routerType 1, Uniswap V3 path `token1(0x1B68626d... ) + fee 500 + USDC`

State before/after:

| `quotedAmountOut` | `totalAmountOut` (raw USDC) | `fee` to feeCollector Safe (raw) | `recipient` (attacker) receives (raw) |
|---:|---:|---:|---:|
| 0 | 840 | 0 | 840 |
| 100 | 840 | 236 | 604 |

`floor((840 - 100) * 3200 / 10000) = 236`; assert `out0 == out1 + fee1` passes.

Other verified controls at the same block:
- `quotedAmountOut = 10000` (above actual) → fee 0, attacker 840.
- `quotedAmountOut = type(uint256).max` → fee 0, attacker 840.
- `feeBps()` is 0, so the entire protocol revenue on standard swaps is the surplus share.

Fuzz evidence: `DirolFuzzLocal.t.sol` runs 1,000 fuzz runs each of direct callback calls (all revert) and unprivileged admin/setter calls (all revert) against the exact pinned deployed implementation bytecode (etched from `deployed_core.hex` matching keccak `ab4c4e43...`); both PASS. Fork proof uses the live proxy/impl at block 133500000 (no model).

## Economics

- Attacker gain = avoided fee = `floor((totalAmountOut - quotedAmountOut) * 3200 / 10000)` on any swap with positive output above the reference; they can choose `quotedAmountOut = 0` to keep 100% of the output (up to 32% of the surplus over the protocol's intended quote).
- **Gas math / trigger.** Pinned Monad block 133500000 has `baseFeePerGas = 100 gwei`; the live `/api/v1/swap` quote for 1 WMON estimates `gas = 488,418`. Gas cost = `488,418 * 100 gwei = 0.0488418 MON`. The live quote gives `1 WMON -> 8,583 raw USDC` (`$0.008583`), so MON ≈ `$0.0086` and gas ≈ **`$0.000419`**.
  - At the 0.1 WMON PoC size (the deterministic mechanism test), saved fee = `236 raw USDC = $0.000236`, which is **below gas** (net `-$0.000174`) — the 0.1 test proves the mechanism, not positive net profit.
  - At 1 WMON scale using the live quote, with `quotedAmountOut = 100`, fee = `(8,583 - 100) * 3200 / 10000 = 2,714 raw USDC = $0.002714`; net after gas = `$0.002714 - $0.000419 = +$0.002295`. Profit scales linearly with positive surplus/trade size; the trigger is a trade with positive execution surplus above the caller/reference quote (positive slippage or stale/mispriced quote) and no capital lockup beyond the swap input.
- The captured live `/api/v1/swap` response (`work/dirol/evidence/api_swap_sample.json`, 1 WMON -> 8,583 raw USDC, `estimatedGas 488,418`) encodes `quotedAmountOut = 0` in its calldata (word 8 of the decoded `SwapParams` is zero), and the frontend defaults a missing field to 0. Thus the bypass is already the default for API-driven users on positive-slippage trades, meaning the configured 32% surplus-share revenue is effectively uncollected; the contract trusts caller input regardless.

## Impact / classification

- Unprivileged external actor, no role required: **fee/revenue bypass / missing quote binding** on every live swap.
- Not a direct theft of another user's deposit; it suppresses the protocol fee owed to `feeReceiver` (the feeCollector Safe) on the caller's own swap. By the campaign rule that positive-net secondary findings must be promoted to EXTRACTABLE, this is submitted as an EXTRACTABLE finding.
- Secondary observation (not independently extractable): router-type registry exemptions [4,6,9,12,13,14,15,16,17,18,20,21,28] cause CoreAggregator to call arbitrary `route.router` addresses for those types (Foundry mock type12/15 reached MockRouter; type12 helper approves tokenIn to route.router for the route amount). Current CoreAggregator holds no persistent funds (top-500 token balance scan found only 30 SAKURA dust ~$0.005; native 1 wei) and `swap` pulls only from `msg.sender`, so this does not currently permit victim-fund extraction. Fix: bind `quotedAmountOut` to a server-signed quote / or compute surplus from an immutable reference and require nonzero valid quote; also whitelist pool/market addresses for exempt types.

## Falsifier

A deployed code path that binds `quotedAmountOut` to a signed/immutable quote (or a finalizer that charges the surplus fee even when `quotedAmountOut == 0` or `>= totalAmountOut`) would invalidate the bypass. A documented owner/product decision that `quotedAmountOut == 0` intentionally waives all fees and is the sole supported mode would make the economic impact zero, though the on-chain code and `surplusShareBps=3200` configuration do not enforce that.
