# Conveyor — unauthenticated `ConveyorMulticall.executeMulticall` lets anyone sweep all tokens held by the live router multicall

- **Slug:** `conveyor`
- **Protocol:** Conveyor (Conveyor Labs DEX aggregator; `conveyorlabs`)
- **Category / track:** DEX Aggregator / `aggregators` (queue rank 1452, wave 30, agent 2)
- **Chains:** Polygon (PoC primary, chain id 137), Optimism (PoC secondary, chain id 10); same active multicall code family live on Ethereum, Arbitrum, BSC and Base
- **Pinned fork blocks:** Polygon **99593371** (PoC), Optimism **161248404** (PoC); state snapshot 2026-12-24 (see `results/conveyor.json` and `work/conveyor/evidence/`)
- **Verdict:** **EXTRACTABLE — confidence HIGH**
- **Net USD (attacker, before attacker cost of capital = 0):** Polygon two-token sweep **+$0.00742** (`$0.009600` gross − `$0.002179` gas at 280 gwei/POL $0.056512); Polygon all-eight-priced-token sweep **+$0.00423**; Optimism all-six-priced-token sweep **+$0.00122** (at ETH $1,600) — total **≈ +$0.00864**. ETH/Arbitrum/Base residual values are below observed gas at 2026-12-24 prices.
- **EX number:** not assigned (parent assigns from EX-01).

## Addresses

| Role | Address | Evidence |
|---|---|---|
| Active `ConveyorRouterV1` (all six chains) | `0xd5eC61bCa0Af24Ad06BE431585A0920142C98890` | Verified `ConveyorRouterV1` source (v0.8.21; Etherscan V2); `CONVEYOR_MULTICALL()` storage returns `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293` on Ethereum, Polygon, Arbitrum, Optimism, BSC and Base. Runtime 6506 bytes per chain (WETH immutable differs). |
| Active `ConveyorMulticall` (vulnerable; all six chains) | `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293` | Created by active router constructor: `CREATE(0xd5eC…, nonce 1) = 0x2c11…`. Verified `ConveyorMulticall` source; inherits `ConveyorSwapCallbacks`. Holds the transferable ERC-20 balances listed below. |
| Official docs list `0xD1F3836fc649aDe12389E8075B5e3a9dD1E15ba8` | `0xD1F3836fc649aDe12389E8075B5e3a9dD1E15ba8` | Not the live multicall. It is the child (`CREATE(0xd1ee…,1)`) of the prior `ConveyorRouterV1` at `0xd1ee47bf77faf93e7201d989a2e52ca6b36ce913` (eth/poly/arb/bsc); verified zero native/token balances checked; included in lineage only. |
| Prior docs router | `0xd1ee47bf77faf93e7201d989a2e52ca6b36ce913` | `CONVEYOR_MULTICALL()` = docs `0xD1F3…`; holds 0.002804657310935185 POL on Polygon, zero native elsewhere; owner-only `withdraw()` only, no arbitrary call. |
| Deployer / CREATE helper / factories | `0x2f37bC8900EB1176C689c63c5E781B96DCC0C48E` (deployer EOA), `0xb431c33c7d9c2cf7eae618e1f15f7eb8f9c8d7c0` (8-byte CREATE helper), `0x93fec2c00bfe902f733b57c5a6ceed7cd1384ae1` / `0xa2d87d4ea3572e51c1df0520f8ed0540cd1aa0bf` (deterministic deployment factories) | Etherscan V2 `getcontractcreation` on chain 1/137 and CREATE address derivation: helper nonce 1 = active router; active router created `0x2c11…`; prior router created docs multicall. |

Full per-chain address set and legacy families: `addresses/conveyor.json` (126 deployment rows; 118 code addresses; 96 runtime code-hash clusters). The active router and multicall are at the same addresses on all six chains; `CONVEYOR_MULTICALL()` was read from storage on each chain, not assumed from docs.

## Bug

`ConveyorMulticall` (0x2c11…) exposes:

```solidity
function executeMulticall(ConveyorRouterV1.SwapAggregatorMulticall calldata multicall) external {
    for (uint256 i = 0; i < multicall.calls.length; ) {
        address target = multicall.calls[i].target;
        bytes calldata callData = multicall.calls[i].callData;
        assembly ("memory-safe") {
            ...
            if iszero(call(gas(), target, 0, freeMemoryPointer, callData.length, 0, 0)) { ... }
        }
    }
}
```

There is **no caller check, no allowed-target list and no validation of `callData`**. Anyone can make the multicall contract call arbitrary targets as itself. The same contract also inherits the public `ConveyorSwapCallbacks` callback functions (for example `uniswapV3SwapCallback(int256,int256,bytes)`), which decode a token address from caller-supplied `data` and perform `transfer(caller, amount)` from the multicall's own balance with no caller/pool authentication.

The active router points to this contract (`CONVEYOR_MULTICALL()`), and users/relayers have left ERC-20 dust and accidental transfers in it. Any of that balance is directly transferable to an arbitrary attacker address in one unauthenticated call:

1. Attacker calls `executeMulticall(SwapAggregatorMulticall(address(0), calls))` where each `Call` is `(token, abi.encodeWithSelector(IERC20.transfer.selector, attacker, IERC20(token).balanceOf(multicall)))`.
2. The multicall loop executes each target call with `msg.sender = multicall`, so each token sees a valid transfer from the multicall and sends the full balance to the attacker.
3. No token allowance, signature, role, deposit or victim interaction is needed — the value already sits in the multicall contract. Equivalent direct `uniswapV3SwapCallback(amount, 0, abi.encode(token))` calls reach the same balance.

This is not limited to the active router's own accounting: the multicall is permissionless infrastructure and holds tokens from many chains. Because `executeMulticall` is user-supplied for normal router swaps too, no code change to the router is needed.

## Exact path (Polygon PoC, fork block 99593371)

1. Read `CONVEYOR_MULTICALL()` on `0xd5eC61bCa0Af24Ad06BE431585A0920142C98890`; it returns `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293` (not docs `0xD1F3…`).
2. At block 99593371 `0x2c11…` holds:
   - USDC.e `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`: **6,928** raw (6 decimals, $0.00692572)
   - wstETH `0x03b54A6e9a984069379fae1a4fC4dBAE93B3bCCD`: **1,390,991,766,261** raw (18 decimals, $0.00267422)
   - plus LDO, AAVE, DAI, MIMATIC, WPOL and DATA with combined gross $0.01013027 for all eight priced tokens.
3. Attacker calls `0x2c11.executeMulticall` with two `Call`s: USDC.e `transfer(attacker, 6928)` and wstETH `transfer(attacker, 1390991766261)`.
4. The call succeeds from any EOA. Attacker's USDC.e balance becomes exactly 6,928 raw and wstETH balance exactly 1,390,991,766,261 raw; multicall balances become 0. Both transfers are asserted by the fork test.

## Before / after state (Polygon block 99593371)

| State item | Before | After |
|---|---:|---:|
| Attacker USDC.e | 0 | 6,928 raw = 0.006928 USDC.e |
| Attacker wstETH | 0 | 1,390,991,766,261 raw = 0.000001390991766261 wstETH |
| Multicall `0x2c11…` USDC.e | 6,928 raw | 0 |
| Multicall `0x2c11…` wstETH | 1,390,991,766,261 raw | 0 |
| Multicall `0x2c11…` LDO / AAVE / DAI / MIMATIC / WPOL / DATA | non-zero (all 8 priced token total $0.01013027) | unchanged by two-token PoC; zero after all-eight PoC |
| Router `0xd5eC…` native / WETH | 0.042892711027963827 ETH (Ethereum snapshot), 0.710186622492870364 POL (Polygon), zero WETH; owner-only `withdraw()` | unchanged; not extractable |
| Multicall `0x2c11…` native | 0 | 0 |

All amounts are raw token units (USDC.e 6 decimals, wstETH 18 decimals). The exact pinned multicall balances across chains and the full old-contract balance scan are in `work/conveyor/evidence/old_contracts_balances_scan.json`, `work/conveyor/evidence/code_clusters.json`, and `work/conveyor/evidence/forge_poc.log`.

## Economics

### Polygon (fork block 99593371, 280 gwei observed gas price, POL $0.056512)

| Sweep | Gross USD | Measured in-call gas | Tx gas incl. 21k intrinsic + calldata (approx.) | Gas cost | Net USD |
|---|---:|---:|---:|---:|---:|
| USDC.e + wstETH (primary) | $0.00959994 | 114,537 | 137,713 | 0.03855964 POL = $0.002179 | **+$0.007421** |
| All 8 priced tokens | $0.01013027 | 346,810 | 372,810 | 0.1043868 POL = $0.005899 | **+$0.004231** |

The two-token sweep is optimal: marginal transfers for the sub-cent tokens (LDO $0.000243, AAVE $0.000223, etc.) cost more gas than they recover. Breakeven gas price for the two-token sweep is ~1,234 gwei (4.4× the observed 280 gwei), so it remains positive across normal gas volatility at the observed POL price.

### Optimism (fork block 161248404, gas price 1,009,935 wei = base 9,935 + priority 1,000,000)

| Sweep | Gross USD | Measured in-call gas | Tx gas incl. intrinsic (approx.) | Gas cost (ETH $1,600) | Net USD |
|---|---:|---:|---:|---:|---:|
| DAI + LINK + SNX + USDC.e + wstETH + MIMATIC | $0.00177577 | 317,215 | 343,215 | 0.0000003466 ETH = $0.000555 | **+$0.001221** |

At ETH $2,500 the OP gas cost is $0.000867 and net is still **+$0.000909**. DAI alone (`0.00152504` DAI) and LINK alone (`0.00019807` USD) are separately positive.

### Other chains (not used for net claim)

Ethereum snapshot balance is $0.002560 (wstETH $0.002010, cbBTC $0.000472, LINK dust); observed Ethereum gas price 73,850,140 wei and ~140k gas costs ~$0.0258 at ETH $2,500, so gross is below gas. Arbitrum gross $0.004505 vs ~140k gas × 20,076,000 wei ≈ 0.00000281 ETH ($0.0070 at ETH $2,500; break-even at ETH ~$1,600), so not robustly positive. Base gross $0.000002 vs ~140k × 6,000,000 wei ≈ $0.0021 gas; negative. BSC total multicall value is tiny/dust. No flash loan, bridging, capital lockup or slippage is required; the attacker only pays gas.

## PoC and reproduction

- Harness: `work/conveyor/fuzz/test/ConveyorMulticallSweep.t.sol`
- Foundry config: `work/conveyor/fuzz/foundry.toml` (solc 0.8.28, `forge-std`)
- Log: `work/conveyor/evidence/forge_poc.log` (3/3 tests PASS; 908.58 ms)
- Run:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_30/work/conveyor/fuzz
  forge test --match-contract ConveyorMulticallSweepPoC -vv
  ```
- Tests:
  1. `test_polygon_multicall_sweep` — asserted router `CONVEYOR_MULTICALL() == 0x2c11…`; drained USDC.e + wstETH from `0x2c11…` to a fresh attacker; asserted exact balances and multicall zero; logged `gas_used = 114537` at fork block 99593371.
  2. `test_polygon_multicall_sweep_all_priced` — drained all 8 priced tokens; logged `gas_used_all8 = 346810`.
  3. `test_optimism_multicall_sweep` — drained all 6 priced Optimism tokens; logged `gas_used = 317215` at fork block 161248404.
- Reproduce against live state: `cast call 0xd5eC61bCa0Af24Ad06BE431585A0920142C98890 "CONVEYOR_MULTICALL()(address)" --rpc-url <chain RPC>` returns `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293`; read `balanceOf(0x2c11…)` for the tokens above; call `executeMulticall((address,(address,bytes)[]))` with `tokenInDestination=address(0)` and transfer calls. No mainnet transaction was broadcast (read-only audit; PoC is a local fork).

## Risks / limits

- Realized profit is small in USD because only accidental dust remains in the multicall at the snapshot. The bug is unconditional and fully unprivileged; profitability depends on gas and token prices, and the Polygon two-token path has a ~4.4× gas-price margin at observed prices.
- Do not confuse the docs multicall `0xD1F383…` with the live `0x2c11…`: the docs address has zero token balances and is the child of prior router `0xd1ee…`. The active router storage must be used.
- Stuck native balances in the active router (`0.0428927 ETH` on Ethereum, `0.7101866 POL` on Polygon, `0.0303438 BNB` on BSC, smaller on Arbitrum/Optimism/Base) are **not** extractable through this bug: `swapExactTokenForEth` sends only `WETH.balanceOf(router)` (zero) and `withdraw()` is `onlyOwner`; prior router `0xd1ee…` has the same owner-only withdrawal. They are excluded from net USD.
- The legacy SandboxLimitOrderBook bug (unvalidated final order output + arbitrary `transferAddresses` spending order-owner allowances to `ConveyorExecutor`) exists in old Polygon code, but all live orders are 2023-expired, their owners hold zero/near-zero tokenIn (one USDT order has 5,401 raw = $0.0054) and the pro-rata WETH `feeRemaining` makes the fill net-negative; old order-book/routers have no meaningful extractable token balances. Not included in net.
- The multicall also exposes public swap callbacks (`ConveyorSwapCallbacks`) that can move the same multicall balances directly; this is the same unauthenticated-custody root cause and same asset set, not a separate larger finding.
- Read-only work: no private keys, broadcasts, or fund movement; all tests ran on local Foundry forks at pinned blocks.
