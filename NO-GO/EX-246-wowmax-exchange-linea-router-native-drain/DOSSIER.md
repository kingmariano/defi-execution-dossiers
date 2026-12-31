# WOWMAX Exchange — permissionless native-balance drain via `WRAPPED_NATIVE` route (Linea router)

**Target:** `wowmax-exchange` (WOWMAX Exchange, queue rank 1635, DEX Aggregator / `aggregators` track)
**Verdict:** EXTRACTABLE — confidence HIGH
**Primary chain / pinned block:** Linea (chain ID 59144), block **33,012,142**
**Primary address:** `0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C` (Linea WowmaxEventRouter; verified source, solc 0.8.7, 23,105 bytes)
**Related contracts in the same deployment family:** the same `WrappedNative` library branch is present in the monolithic WOWMAX router family (`WRAPPED_NATIVE` family bytecode marker) across Ethereum, Arbitrum, Base, BSC, Scroll, Soneium, Manta, Metis, X Layer, HyperEVM, Unichain, 0G, Unit0, ZetaChain (see `research/campaigns/remaining-defi-categories/waves/wave_33/work/wowmax-exchange/evidence/wowmax_lineage_summary.json`).

## Bug

`WowmaxRouter.exchange()` accepts an arbitrary `ExchangeRoute.from` address and computes the swap input as:

```solidity
uint256 amountIn = IERC20(exchangeRoute.from).balanceOf(address(this));
```

It does **not** bind `from` to an ERC20 the caller supplied or to the received payment (`receiveTokens` can return `amountIn = 0` when `request.amountIn == 0` and `msg.value == 0`). When the attacker chooses the `WRAPPED_NATIVE` family (`WrappedNative.sol`):

```solidity
if (from == swapData.addr) {
    IWETH(swapData.addr).withdraw(amountIn);
} else {
    IWETH(swapData.addr).deposit{ value: amountIn }();
}
amountOut = amountIn;
```

and sets `from` to a worthless attacker-minted ERC20 whose balance in the router was set to `X`, the router calls `WETH.deposit{value: X}()` using its **own native ETH balance**. The attacker then requests the native sentinel `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` as output: `sendTokens` measures `WETH.balanceOf(router) = X`, calls `WETH.withdraw(X)`, and pays `X` native ETH to `msg.sender`. The router loses `X` native ETH; the attacker keeps `X` ETH and the donated worthless token.

The same router also has two related unguarded residual-balance paths still present in the deployed code:
- `d3MMSwapCallBack(address token, uint256 value, bytes)` is `external` with no `onlyDuringSwap` gate and does `IERC20(token).safeTransfer(msg.sender, value)`, so any caller can sweep any ERC20 balance held by the router.
- A zero-input `swap` with an empty `exchangeRoutes` array lets the caller pass `to[] = [token]` and `amountOutExpected = [balance]`, sweeping any ERC20 balance held by the router to `msg.sender` (only a fee to treasury if expected is below balance).
At the pinned block the Linea router holds **100,000,000,000,000 wei = 0.0001 ETH** native, and negligible ERC20 dust (DAI 46 wei, axlUSDC 1 base unit, WBTC 1 satoshi). The native drain is the material positive path.

## Path (single permissionless transaction / helper deployment)

1. Deploy or use any ERC20 `FakeToken`; mint `X` (18-decimal units) to the attacker.
2. Transfer `X` `FakeToken` to the Linea router `0x2532527F...` (`balanceOf(router) = X`).
3. Build `ExchangeRequest`:
   - `from = address(FakeToken)`, `amountIn = 0` (no payment pulled by `receiveTokens`), `to = [0xEeee...]`, `slippage = [0]`, `amountOutExpected = [X]`.
   - one `ExchangeRoute { from: FakeToken, parts: 1, swaps: [Swap { to: 0xEeee..., part: 1, addr: WETH, family: bytes32("WRAPPED_NATIVE"), data: "" }] }`.
4. Call `router.swap(request)`.
5. `WrappedNative.swap` executes `WETH.deposit{value: X}()` from the router's own ETH balance; `sendTokens` unwraps `X` WETH and sends `X` native ETH to `msg.sender`; fee is zero because `amountOut == amountOutExpected`.

## Before/after state (pinned block 33,012,142)

- Before: router native balance = `100,000,000,000,000 wei` (0.0001 ETH); attacker native balance = `A`.
- After: router native balance = `0`; attacker native balance = `A + 100,000,000,000,000 wei` minus gas; attacker keeps the `X` fake tokens (unspent/unpriced).

## Economics

- Gross extractable value: `100,000,000,000,000 wei = 0.0001 ETH`.
- PoC `test_poc_linea_router_native_drain` gas: **423,493** (includes `FakeToken` deployment + transfer + swap) at Linea `eth_gasPrice` `79,132,333 wei` observed at the same session → gas cost `33,511,989,099,169 wei ≈ 0.0000335 ETH`.
- ETH price used: **$1,579.12** (CoinGecko/GeckoTerminal at run time).
- Net: `0.0001 − 0.0000335 = 0.0000665 ETH ≈ $0.105` (**net positive**). Even at 1,000,000 gas the transaction costs `≈ 0.000079 ETH` and remains profitable (`+$0.033`). Gas price would need to exceed ~`236 gwei` (or ~`0.0001 ETH` total cost) to turn it negative.
- Capital lockup: none beyond the worthless `FakeToken`; no flash loan/oracle/timing gate. Anyone can execute at any time while the router holds native ETH.

Other chains in the same family at the pinned session:
- Soneium old router `0x2539100fAA6D9A304c5d87Ad8131644559B08450`: `1,100,000,262,259 wei` native (~0.0000011 ETH; same `WRAPPED_NATIVE` branch); tiny.
- Base new router `0xE6aB1BA4a63fAF85b5F06274DDC649958d84D9bD`: `5,000,000,000 wei` native (~0.000000005 ETH); tiny.
- Scroll old router `0x2c33ff94b51d43028bdb98429619744481488075`: `1,200,000,000,000,000 wei` native but its code family (len 19,750, hash `0x0cabfaa432…`) does **not** contain the `WRAPPED_NATIVE` family/branch; native balance is stuck except owner `withdrawETH` (not extracted).
- Base/Ethereum/Arbitrum/etc. routers hold no native balance or only dust; ERC20 dust across routers is worth well below gas (e.g. Ethereum old router `YIELDX 44.23575 ≈ $0.004` + `TONCOIN 0.000229 ≈ $0.0006`; Ethereum new router `CHZ 0.0529 ≈ $0.002` + `HEX ≈ $0.004`; Arbitrum `FTW 15,000 ≈ $0.000006`).

## Proof of concept

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_33/work/wowmax-exchange/poc/test/WowmaxNativeDrain.t.sol`
- Tests:
  - `test_poc_linea_router_native_drain` — forked Linea block 33,012,142; asserts router had exactly `0.0001 ETH`, executes the route, asserts attacker balance increases by the router's native balance and router native becomes 0.
  - `test_poc_linea_router_erc20_sweep` — plants 123,456,789 raw ERC20 on the router, empty-route zero-input swap sweeps it to caller.
- CI run: **52195939986** (`machine: github-actions`, `job: poc`, artifacts at `work/wowmax-exchange/ci-artifacts/run-52195939986/`; log `.../ci-output/poc.log`); both tests PASS (`gas: 423493` / `361714`).
- Reproduce: `cd work/wowmax-exchange/poc && forge test --match-test "test_poc" -vv` (uses `https://rpc.linea.build` fork at block 33012142).

## Risks / notes

- The finding is small-value on Linea at the pinned block but is a real, repeatable, permissionless drain of protocol-held native balance; if ETH is ever sent to this or any `WRAPPED_NATIVE`-capable router (e.g. refunds/leftovers), the same path applies. No admin/privileged role is required.
- Root cause is the combination of (a) `exchange()` deriving `amountIn` from `IERC20(exchangeRoute.from).balanceOf(address(this))` for a caller-chosen token address, (b) `WrappedNative.swap` funding `WETH.deposit{value: amountIn}()` from router balance instead of caller payment, and (c) `sendTokens` valuing the `0xEeee` sentinel against `WETH.balanceOf(router)` and forwarding native ETH to `msg.sender`.
- Related but separate WOWMAX copy-trading family found in the same deployer lineage (`0xbd4a0f…`): Ethereum vault proxy `0x8aef80eb5fc616d98a26ab275a96aa0f8585d295` (impl `0x87ecabab…`), Base `0x0FA59ff6…`/`0x8cff7860…`, BSC `0x99180334…`, FundsManagers `0xC29C9350…`/`0x69e26acd…`/`0x558ec6a6…`. Those hold user copy-trading portfolios and were checked for public entry points: `withdraw` requires follower shares, `withdrawForSwap`/`copyTradeWithdraw`/`copyTradeDeposit`/`makeDeposit` revert with "Only Funds Manager", owner setters revert, and `initialize` reverts; `PricesVerifier` binds signed token/price/denominator/deadline EIP-712 data. No unprivileged drain found there; they are recorded in `address_discovery.lineage` and the evidence summary rather than the DEX-router finding.
