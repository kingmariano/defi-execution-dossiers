# Phoenix Finance — unprivileged `delegateCallSwap` sweeps leveraged-pool proceeds (Wanchain USDT-XRP live, residual ~$3.25)

**Protocol:** Phoenix Finance (`phoenix-finance`, Options / `basis-options`; queue rank 1666; DefiLlama chains Polygon, BSC, Wanchain; legacy Ethereum V0.1 discovered)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 34 / 9
**No EX number assigned** (parent assigns campaign EX IDs).

## Deployments / addresses

Pinned blocks: Ethereum **26,724,500**, Polygon **99,807,500**, BSC **141,887,500**, Wanchain **47,938,000**.

Primary live deployment (Wanchain, chain ID 888) at block 47,938,000:

| Item | Address | Notes |
|---|---|---|
| USDT-XRP `leveragedPool` proxy | `0xF6A75197613193bc338A18B28dA3B2cC6dfFAC9A` | proxy version 7; owner = leverageFactory `0x3d5bdb8c7a4f8fc044aab414b38151e7e51feeb0`; 3,111 B runtime |
| Wanchain `leveragedPool` implementation | `0x6ac13E0d9F354Ac64Ff4a2c2f8a419f5fc66f253` | proxy_state `implementation`; 24,459 B runtime; `delegateCallSwap(bytes)` works on fork (PoC) |
| XRP token | `0xf665E0e3E75D16466345E1129530ec28839EfaEa` | hedge token |
| XRP `stakePool` | `0xb9B07131c806435F72250A4Ed6FB2DCE912b9Ec4` | held exactly **4,000,000 raw XRP = 4 XRP** at the fork block; `addressPermission(leveragedPool)=2^64-1` |
| USDT token | `0x11e77E27Af5539872efEd10abaA0b408cfd9fBBD` | leverage/settlement token |
| USDT `stakePool` | `0x9ee0bd73a47c8ad94579c49939871361005ebbb5` | 70,561 raw USDT = 0.070561 USDT residual |
| `phxSwapLib` | `0xc4f401899e3604f710ad5de81e1bafe17e77cf1f` | fixed delegatecall target; selector `swap(address,address,address,uint256)` |
| `swapRouter` (WanSwap) | `0xeA300406FE2eED9CD2bF5c47D01BECa8Ad294Ec1` | pool's DEX router |

Same `delegateCallSwap(bytes)` exists in the current Polygon implementation `0x6d68beb09ea7e76d561ea8c4aac34a6611dd9821` (verified source `leveragedPool`, 66,442 B source; all Polygon leveragedPool proxies point to it at block 99,807,500, including hidden `0x9c538a07...` QUICK pool) and BSC implementation `0x4d8c2d3f88db312cc8585d5071ea88bbfb47213` (verified source at block 141,887,500). Wanchain residual is the currently realizable positive path; Polygon/BSC residuals are dust or blocked by reverts (below).

## Bug

`leveragedPool` exposes a **public, unauthenticated** `delegateCallSwap(bytes data)` that delegates arbitrary calldata into `phxSwapLib` in the pool's storage/balance context:

```solidity
function delegateCallSwap(bytes memory data) public returns (bytes memory) {
    (bool success, bytes memory returnData) = phxSwapLib.delegatecall(data);
    assembly {
        if eq(success, 0) { revert(add(returnData, 0x20), returndatasize) }
    }
    return returnData;
}
```

The pool's own `_swap()` uses the same helper with fixed `swapRouter`/tokens; the public wrapper checks neither caller nor calldata. `phxSwapLib.swap` spends tokens held by the delegated context (the pool) and sends output to `msg.sender`, which under `delegatecall` remains the attacker. Any caller can therefore make the pool swap **any** of its held tokens, through **any** router/path, to an attacker-controlled token.

The second half is the public hedge-buy path. `buyHedge2(amount, minAmount, deadline, "")` → `_buy(hedgeCoin, amount, ..., false)`:

1. Pulls the attacker's USDT input, deducts buy fee, computes `leverageAmount` and `userLoan`;
2. Calls `hedgeCoin.stakePool.borrow(userLoan)` (XRP stakePool) and swaps the borrowed XRP to USDT inside the pool via `_swap`; the USDT stays in the pool; attacker receives XRP_BEAR (illiquid/valueless) tokens;
3. Attack then calls `delegateCallSwap(phxSwapLib.swap(router, USDT, attackerToken, poolUsdtBalance))` to spend that pool USDT and receive the attacker's token, then dumps the attacker token for USDT.

No admin, governance, insider role, flash loan, signature, oracle manipulation, or timing gate is used.

## Path (reproduced on Wanchain fork block 47,938,000)

1. Swap **250 WAN** (given by `vm.deal`) to **2.084275 USDT** through the WanSwap router. `usdt_start = 2,084,275` raw.
2. Deploy fake 18-decimal `SHIT` token and add tiny `SHIT/USDT` liquidity: **0.1 USDT** + **0.001 SHIT**. `usdt_after_seed = 1,984,275`.
3. Approve USDT to pool. Call `buyHedge2(1_523_249, 0, block.timestamp, "")` on `0xF6A7...`:
   - `_buy` borrows **3,998,000 raw XRP** (99.95% of the 4,000,000 raw XRP in XRP stakePool) and swaps it to USDT inside the pool; attacker spends `1,523,249` raw USDT and receives XRP_BEAR.
   - `proxy_usdt_after_buy = 4,768,902` raw (pre-existing pool USDT at block was **3 raw** + 4,768,899 swap proceeds).
4. Call permissionless `delegateCallSwap(abi.encodeWithSignature("swap(address,address,address,uint256)", ROUTER, USDT, SHIT, 4_768_902))`.
   - Pool USDT balance **4,768,902 → 0**; attacker receives `SHIT` from the router.
5. Sell all `SHIT` into the seed pair → `usdt_from_shit_dump = 4,868,901` raw (includes the 0.1 USDT seed).
6. `usdt_end = 5,329,927` raw USDT. Net vs. `usdt_start` = **3,245,652 raw = +3.245652 USDT**.

Foundry PoC CI log (`run-52199873879`):

```
[PASS] testExploitWanXrp() (gas: 4131462)
  wan_spent_wei: 250000000000000000000
  usdt_from_wan_quote: 2084275
  usdt_start: 2084275
  usdt_after_seed: 1984275
  xrp_pool_balance: 4000000
  computed_usdt_input: 1523249
  usdt_spent_buyHedge2: 1523249
  proxy_usdt_after_buy: 4768902
  proxy_usdt_after_delegate: 0
  usdt_from_shit_dump: 4868901
  usdt_end: 5329927
  usdt_profit: 3245652
```

## State delta (before → after, Wanchain block 47,938,000)

| State | Before | After | Delta |
|---|---:|---:|---:|
| XRP stakePool `0xb9B071...` XRP | 4,000,000 raw (4 XRP) | dust (borrowed 3,998,000 raw) | −3.998 XRP liquidity |
| USDT-XRP pool proxy `0xF6A7...` USDT | 3 raw | 0 | −3 raw residual swept |
| Attacker USDT (after WAN swap) | 2,084,275 raw | 5,329,927 raw | **+3,245,652 raw (+3.245652 USDT)** |
| Attacker XRP_BEAR minted | 0 | leveraged tokens minted by `buyHedge2` | not valued; left unsold |
| `SHIT/USDT` seed pair | 0.1 USDT + 0.001 SHIT (attacker) | SHIT dumped; USDT 4,868,901 returned | seed recovered |

## Economics

- **Gross extraction:** `5,329,927 − 2,084,275 = 3,245,652` raw USDT = **+3.245652 USDT** relative to the starting 250 WAN (quoted by the router at 2.084275 USDT, so the 250 WAN starting capital is already accounted for at its liquidation value).
- **Gas:** 4,131,462 gas; Wanchain `eth_gasPrice` = `0x4e387fa23` = 21,000,000,035 wei = 21 gwei → `0.08676 WAN`. Using the same fork quote (250 WAN = 2.084275 USDT → 1 WAN ≈ 0.0083371 USDT) gas ≈ **$0.000723**.
- **Net:** **≈ +3.24493 USD** after gas; seed capital recovered (0.1 USDT), no flash fee, no bridge, no locked capital.
- **Realization assumption:** `[PASS]` on a fork of the deployed Wanchain contracts, including the actual WanSwap router swap and pool borrow; sell-side liquidity is the existing WAN/USDT and XRP/USDT router pairs at the pinned block. The attacker-token pair is created and seeded by the attacker for 0.1 USDT, so no external SHIT liquidity is needed.
- **Gate:** none for this residual; the size is limited by current on-chain liquidity (4 XRP in the XRP stakePool). Any future inbound XRP to that stakePool or other hedge stakePools with open price state increases the extractable amount. Confidence **HIGH** for the permissionless vulnerability and verified positive Wanchain execution.

## Other chains / residual scope

The same public `delegateCallSwap` code is present in current Polygon and BSC `leveragedPool` implementations, and all listed leveragedPool proxies are version 7 pointing to them. Current other residuals are not economically material or are blocked:

- Polygon `0x4636d02a...` notes WBTC stakePool holds **0.00312547 WBTC** (~$153 at oracle price $49,016), but `buyPrices()`, `getCurrentLeverageRate()` and `getTokenNetworths()` revert `SafeMath: subtraction overflow` at block 99,807,500, so the borrow path is blocked; it is not counted in the $3.25 above.
- Polygon USDC stakePool 0.085905 USDC; WETH stakePool 0.0000179 WETH; MATIC/native stakePool 0.737 MATIC; other hedge pools empty. Direct pool balances: 55 raw WBTC dust.
- BSC BUSD stakePool 0.017965 BUSD; BTCB stakePool 0.00000413 BTCB; BNB stakePool 0.0001948 BNB; CAKE/AXS/ADA pools empty. Pools with meaningful hedge pools have `buyPrices` reverts; remaining values are dust. Direct pool balances: 53,582,481,828,622 raw CAKE and 33 raw BUSD dust.
- Wanchain USDT stakePool 0.070561 USDT; WAN stakePool 116.36 WAN but WAN pool `0x63a7...` has `buyPrices`/`getCurrentLeverageRate` reverts (`SafeMath: subtraction overflow`); WASP pool empty.
- Hidden Polygon group0 (`0xd319aa...` options manager; collateral proxy `0xec3aa9...` holds 8.23256 USDC + 0.213478 USDT) and hidden QUICK leverage pool `0x9c538a...` are included in `addresses/phoenix-finance.json`; QUICK stakePool `0xc7e677...` holds 0, hidden PPT/manager families have no other unprivileged extraction found.
- Legacy Ethereum V0.1 (deployer `0x5f9a3c...`): `CollateralProxy 0x200818...` holds 0.145383 ETH + 587.908799 USDC + 3,126.76 PHX + 3,126.756 FNX and `MinePoolProxy 0x3fd16e...` holds 15,131.08 PHX + 15,131.808 FNX, but ownership is renounced (`owner()=0`) and all value-moving paths revert: `addCollateral`/`buyOption` revert `settlement is unsupported token`/`expiration value is not supported` (permission bits allowAdd/allowBuy are 0), `redeem`/`redeemAll`/`setHalt` revert `Ownable: caller is not the owner`, `redeemMinerCoin` reverts `miner balance is insufficient`, FPT `mint` reverts `Managerable: caller is not the Manager`. No unprivileged path; residual is stranded. See `waves/wave_34/work/phoenix-finance/evidence/legacy_audit.json`.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_34/work/phoenix-finance/fuzz/test/PhoenixWanExploit.t.sol` (`testExploitWanXrp`).
- Foundry config: `research/campaigns/remaining-defi-categories/waves/wave_34/work/phoenix-finance/fuzz/foundry.toml` (solc 0.8.20, via_ir=true, optimizer 200).
- CI: GitHub Actions run **52199873879** (`https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52199873879`, branch `ci-w34-phoenix-finance-poc-...`), machine `github-actions`, Forge 1.11.0. Artifacts downloaded at:
  - `waves/wave_34/work/phoenix-finance/ci-artifacts/run-52199873879/audit-ci-w34-phoenix-finance-poc/ci-output/command-poc.log`
  - `waves/wave_34/work/phoenix-finance/ci-artifacts/run-52199873879/audit-ci-w34-phoenix-finance-poc/ci-run-poc.log`
- Command used:
  `bash ci/ci_heavy.sh --wave 34 --slug phoenix-finance --job poc --timeout 30 --command 'cd fuzz && forge test --match-test testExploitWanXrp -vvv'`
- Local reproduction: set a Wanchain archive RPC in `WANCHAIN_RPC` and run from `waves/wave_34/work/phoenix-finance/fuzz`: `forge test --match-test testExploitWanXrp -vvv` (fork at block 47,938,000).
- State/evidence files: `waves/wave_34/work/phoenix-finance/evidence/{protocol_state,balances_raw,stakepool_state,leveraged_pools,leveraged_price_check,factory_enum,proxy_state,code_hashes,legacy_audit}.json`; address set `research/campaigns/remaining-defi-categories/addresses/phoenix-finance.json` (238 rows, 235 with runtime code, 85 runtime-code-hash clusters, lineage complete across Ethereum/Polygon/BSC/Wanchain).

## Risks / notes

- Root cause is unauthenticated `delegateCallSwap` combined with a borrow-and-swap path that parks borrowed proceeds in the pool. Fix: remove `delegateCallSwap` from the public ABI or restrict to internal use / trusted calldata with explicit caller and token allowlists; never leave borrowed proceeds in a pool that exposes arbitrary delegatecall into swap code.
- Historical context: the same bug was exploited on Polygon in 2023; no patch/upgrade occurred on the live proxies (all still version 7 at pinned blocks), leaving Wanchain XRP liquidity and other residuals exposed.
- Only unprivileged EOA calls are used; the PoC `vm.deal` supplies starting WAN which could instead be bought on-market for ~$2.08, and that starting capital is recovered plus profit. No mainnet tx was sent; evidence is fork simulation.
- Realization risk is thin DEX liquidity at larger sizes; at the current 4 XRP / ~$3.25 size, router quotes and the executed fork test confirm positive output. If XRP price or router liquidity changes, the net could fall below gas, but the bug remains live and scales with any inbound stake.

## Skills used

`nemesis-auditor` (traced value flow: stakePool borrow → pool temporary custody → public `delegateCallSwap` → attacker token/sale; Feynman loop on why swap proceeds remain in pool and why attacker can specify arbitrary target token), `state-inconsistency-auditor` (coupled states: stakePool debt/loan vs. pool USDT balance; `buyHedge2` updates loan and mints leveraged tokens while leaving borrowed proceeds in pool; `delegateCallSwap` mutates pool token custody without touching accounting/loan state), `feynman-auditor` (questioned whether access control exists on `delegateCallSwap`, whether minted XRP_BEAR has value, whether gas/flash fees turn it negative; verified no admin/insider path and confirmed deployed-code fork execution).
