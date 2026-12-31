# ApStation — unguarded token sweep drains legacy router WHYPE; caller-set threshold bypasses surplus fee

**Protocol:** ApStation (DEX & liquidity router, HyperEVM)
**Chain:** HyperEVM (chain ID 999)
**Verdict:** EXTRACTABLE — confidence HIGH
**Wave/agent:** 29 / 11 · **Queue rank:** 1420
**No EX number assigned** (parent assigns campaign EX ID).

## Addresses

| Contract | Address | Notes |
|---|---|---|
| ApStation router proxy (current) | `0x4f4b84b42059E8CaabB211Aa8F02A9cab53A6c4e` | `admin()` = `0x79a49A6EDC7888632ED61B72A70D1Ce1CCa25e9c`, `implementation()` = `0xBba484b900b1E602d7a26981DfEb2996ffDF91CE`, `paused()` = false |
| Current implementation | `0xBba484b900b1E602d7a26981DfEb2996ffDF91CE` | 7,587 B, code hash `0xa6dce09e0e0f60ada761e3a626926fd56fe1537d49dbb6ce1801d62f9d12f4c6`; exposes `0xe413f48d`, `0x2908a0a7`, `0x5ab15535`, `0xe3f95e6c`, `0xa50144ff`, `0xac9650d8`, `0xfa461e33`, `0x5c975abb` |
| **Vulnerable legacy router (value-holding)** | **`0x909e24e764869839e0cA8328925562a6B8C742FC`** | Deployer `0x79a49A6EDC7888632ED61B72A70D1Ce1CCa25e9c` nonce 33; 3,768 B, code hash `0x682b7241699d2d404508fdbe5724939b7a24ae711a91aa5d540ef48fdec9a775`; holds **1 WHYPE = 1,000,000,000,000,000,000 wei**; `paused()` = false; no owner/admin selectors |
| Proxy admin / deployer EOA | `0x79A49A6EDC7888632ED61B72A70D1Ce1CCa25e9c` | EOA (nonce 697); created 408 live contracts (384 code-hash clusters; 60 contracts / 51 clusters expose `0xe413f48d`) |
| Current fee recipient | `0xf5c36a7992Fc5fb43427d480A20151eE7b8E70c2` | Hardcoded in current router's swap fee split |
| WHYPE | `0x5555555555555555555555555555555555555555` | HyperEVM wrapped HYPE |
| Other legacy routers with dust | `0x16c0Baa8a2aA77fab8d0aeCe9B6947EE1b74B943` (nonce 106), `0x0af8f00A6d9b2AE68025Ec8E10370919440629DE` (nonce 621), `0xd90a101a59D019dF2C8533EB889A20be6E49dAEc` (nonce 671), `0xEDD66e33454c4E52DCDA21C8A107f4db07d36240` (nonce 360), `0x6bb33723D185e8366F61D6FB9b6c11A861d1F34C` (nonce 371) | Same unguarded `0xe413f48d`; hold only negligible dust at snapshot (details below) |

## Bug 1 — primary extraction: unguarded `curveSwapCallback` sweeps contract token balances

**Selector:** `0xe413f48d` — `curveSwapCallback(address,address,address,uint256,uint256)`.

**Root cause:** The third argument is an arbitrary ERC-20 `token` and the fourth is `amount`. The function calls `IERC20(token).transfer(msg.sender, amount)` on the calling contract's own balance without checking `msg.sender`, a pool factory, callback context, or any owner/admin role. It is therefore a public "sweep any token held by the contract to the caller" primitive. Reverting behaviour for a bad token (e.g. `token = address(0)`) is custom error `0xfb7f5079`; a real token with sufficient contract balance returns success and pays `msg.sender`.

**Why this is ApStation's contract family:** `0x909e24…` was created directly by ApStation deployer `0x79a49…` at nonce 33, is bytecode in the ApStation deployer lineage, exposes the same ApStation router selectors (`0x881d5592`, `0xb491c6af`, `0xcfc5d1a2`, `0xe413f48d`, `0xfa461e33`, `paused()`), and holds 1 WHYPE left over from an ApStation router transaction.

### Path

1. Attacker calls `0x909e24e764869839e0cA8328925562a6B8C742FC` with calldata:
   `0xe413f48d` ++ `abi.encode(address(0), address(0), WHYPE, 1_000_000_000_000_000_000, 0)`.
2. `curveSwapCallback` executes `WHYPE.transfer(msg.sender, 1e18)` from the router's balance.
3. Attacker receives `1e18` WHYPE; router balance becomes `0`.

No approvals, signatures, flash loans, oracle manipulation, timing, or capital are required. The legacy contract has no proxy/upgrade path and no owner function that can change the code before the call.

### Before / after state (HyperEVM block 54728800 fork; live balance rechecked at block 54731101 and later)

| State | Before | After |
|---|---:|---:|
| `WHYPE.balanceOf(0x909e24…)` | `1,000,000,000,000,000,000` wei | `0` |
| `WHYPE.balanceOf(attacker)` | `0` | `1,000,000,000,000,000,000` wei |
| `ETH/native balance(0x909e24…)` | `0` | `0` |
| `paused()` | `false` | `false` |

The WHYPE came from transaction `0xf981699b49e180a693e78240d284b51f4173c9824494d9e9d4b9ab7c71f45dc9` (HyperEVM block 3,686,943): 1 HYPE was wrapped to WHYPE inside `0x909e24…` and remained stuck there. HyperEVMScan shows the contract's `1 HYPE` internal transaction to WHYPE.

**Live verification (read-only `eth_call`):** at block 54,731,101 on `https://rpc.hyperliquid.xyz/evm`, from arbitrary address `0x1111111111111111111111111111111111111111`, `eth_call` to `0x909e24…` with the calldata above returned `0x` (success). `WHYPE.balanceOf(0x909e24…)` at latest was still `1e18`.

### Economics

| Item | Value |
|---|---:|
| Extracted asset | 1 WHYPE (`1e18` wei) |
| WHYPE price (DefiLlama, timestamp 1798090919) | $69.094229527089 / WHYPE |
| Gross value | **$69.09423** |
| Estimated gas (live `eth_estimateGas` for sweep) | 38,646 gas |
| HyperEVM gas price observed | 0.1 gwei (`1e8` wei) |
| Gas cost | `3.8646e-6` HYPE ≈ **$0.000267** |
| **Net value after gas** | **≈ $69.09396** (before optional unwrap/swap; no capital or flash fee) |
| Capital / flash loan / bridge / lockup | **$0 / none** |
| Gate | **None** — permissionless; only race is another sweeper |

Optional follow-on: the same `0xe413f48d` on the current proxy `0x4f4b84…` can sweep its ERC-20 dust (total ≈ $0.0066: 13 sats UBTC ≈ $0.00616, 160 µUSDT0, 11 µUSDHL, 1 µUSDC, 8 WIN ≈ $0.00027, plus unpriced dust). The proxy's `0.01` native HYPE (≈$0.69) is **not** sweepable: `e413` rejects `token = address(0)` with `0xfb7f5079`, and the implementation's remaining selectors have no native rescue. The legacy dust contracts `0x16c0…` (2.59758758330e-7 USDXL + 5.36559816367807e-4 feUSD ≈ $0.00054) and `0x0af8…` (2 micro USDT0 + 1000 unpriced THATDUDEFREAK, no DEX pairs) are not material.

## Bug 2 — secondary finding: caller-controlled `threshold` bypasses the 50% surplus fee (AGG-07 analog)

The current proxy implementation's swap functions (e.g. selector `0x2908a0a7`: `(uint256 amountIn, uint256 minOut, address tokenIn, address tokenOut, uint24 fee, address router, bool nativeOut, address referer, uint256 threshold)`) split output above a caller-supplied threshold:

- If `out <= threshold`: entire `out` goes to caller.
- If `out > threshold`: `fee = (out - threshold) / 2` goes to fee recipient `0xf5c36a…`; caller gets `threshold + fee`.
- An odd `(out - threshold)` leaves 1 wei in the router per swap.

Because `threshold` is supplied by the caller and only needs to be greater than `minOut` (no upper bound and no binding to a signed quote), a caller can set `threshold = type(uint256).max` (or any value ≥ output). The `out > threshold` branch is never entered and the caller keeps 100% of output, paying **zero** protocol fee. This is a protocol fee-evasion bug, not theft of another user's principal.

PoC (`test_fee_charged_and_bypassable`): mock router returns 200e18 output for 100e18 input:
- honest threshold `100e18`: caller `150e18`, fee recipient `50e18` (50/50 split of 100e18 surplus);
- bypass threshold `type(uint256).max`: caller `200e18`, fee recipient `0`.

Unknown/odd difference rounding: test `test_fuzz_fee_conservation` (1,000 runs) asserts conservation `caller + feeRecipient + routerDust == out`; `test_fee_split_boundaries` (1,000 runs) passes.

## Proof of concept

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_29/work/apstation/fuzz/test/ApStationAudit.t.sol`
  - `test_legacy_router_impl_0x909e_whype_sweep` — asserts 1 WHYPE in `0x909e24…`, calls `0xe413f48d(0,0,WHYPE,1e18,0)` as attacker, asserts attacker receives `1e18` and contract balance becomes 0. **PASS**
  - `test_e413_public_sweep_of_router_dust` — sweeps proxy dust (USDXL/UBTC/USDHL/USDT0). **PASS**
  - `test_legacy_holder_0x16c0_feusd_usdxl_sweep` — dust sweep. **PASS**
  - `test_fee_charged_and_bypassable` — fee split vs threshold-max bypass. **PASS**
  - `test_fuzz_fee_conservation`, `test_fee_split_boundaries` — 1,000 fuzz runs each. **PASS**
  - `test_multicall_msgvalue_reuse_reverts`, `test_callbacks_reject_direct_calls`, `test_callbacks_reject_fake_pool`, `test_deployment_admin_and_metadata`, `test_known_positive_mock_sweep_detected` — **PASS**
- Invariant: `research/campaigns/remaining-defi-categories/waves/wave_29/work/apstation/fuzz/test/ApStationInvariant.t.sol` — `invariant_routerConservation`, 100 runs × 500 depth = **50,000 calls**, 0 reverts, **PASS**.
- Logs: `work/apstation/fuzz/evidence/forge_tests.log`, `work/apstation/fuzz/evidence/invariant_tests.log`.
- Live read-only verification (did not send a transaction): `cast call 0x909e24e764869839e0cA8328925562a6B8C742FC "curveSwapCallback(address,address,address,uint256,uint256)" 0x0000000000000000000000000000000000000000 0x0000000000000000000000000000000000000000 0x5555555555555555555555555555555555555555 1000000000000000000 0 --from 0x1111111111111111111111111111111111111111 --rpc-url https://rpc.hyperliquid.xyz/evm` returns `0x`.

## Risks and limits

- **Race / front-running:** anyone can call the same sweep on the live `0x909e24…` contract; the first included transaction wins. Balance remained `1e18` WHYPE at latest observed block (54,731,101+), so no sweep occurred before snapshot.
- **State change before broadcast:** if WHYPE is moved out or the token changes, the tx reverts or transfers a smaller amount; check `balanceOf` in the same block or use a private/atomic relay.
- **Price/gas:** $69.09 gross at snapshot price; gas is ~$0.00027 at 0.1 gwei. Extended low-liquidity/price assumptions do not change the positive margin unless WHYPE falls by ~99.9996%. Optional WHYPE→USDC conversion adds DEX fee/slippage.
- **Legacy contract immutability:** `0x909e24…` is a direct deployment with no proxy and no owner; the code cannot be upgraded. Current proxy is upgradeable only by admin EOA `0x79a49…` (unprivileged upgrade calls revert in `test_deployment_admin_and_metadata`).
- **Fee-bypass scope:** the secondary finding only redirects the protocol fee that would otherwise go to fee recipient `0xf5c36a…`; it does not take other users' swaps or principal. It depends on the caller constructing/setting the `threshold` argument (e.g. custom frontend/contract call); the honest UI may pass a sane threshold.
- **Dust economics:** current proxy dust is ~$0.0066 before gas and requires one call per token; optional, not required for positive net. 0.01 native HYPE stuck in the proxy is not drainable via any of the implementation's 8 selectors (`e413` rejects `token=0`; no native rescue path).

## Files

- Work/fuzz: `waves/wave_29/work/apstation/fuzz/` (harness, logs, `foundry.toml`)
- Discovery/lineage: `waves/wave_29/work/apstation/analysis/` (`clusters_full408.json`, `deployer_found.json`, `holdings2.json`, `multicall_scan2.log`, `pin state` evidence)
- Address set: `addresses/apstation.json`
- Result JSON: `waves/wave_29/results/apstation.json`
