# SwapWizard — legacy v3 core `swapExactOut` zero-fee affiliate bypass

## Target

- Protocol: SwapWizard (`swapwizard.xyz`, DeFiRe Labs)
- Queue: wave 32, agent 25, slug `swapwizard`, rank 1597, category `DEX Aggregator`, track `aggregators`
- Affected deployed contracts (legacy v3 `SwapWizardCore` family; verified source matches Ethereum prev core `0x649A...`):
  - **BSC** old core `0x22E51c8090086502227a66D2A2E1335D7A5B1aEC` (chain id 56; runtime 19,070 bytes; verified `SwapWizardCore`)
  - **Polygon** old core `0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9` (chain id 137; verified `SwapWizardCore`)
- Affected fee-exempt affiliate codes (registered on the old cores; `affiliates(addr) = (ourFee=0, theirFee=0, exists=true)`):
  - `0x1EF0573871C5E074C7b17cB562A40576987A867F` — BSC old + Polygon old (also on the new cores, where the check is correctly enforced)
  - `0x4bcb390b3306D31b8a7820b65d130c94e6e09a91` — BSC old (also new BSC)
- Treasury: `0x573f6bE97A306E8C2DE51890Bfc25Ad239703995`, `treasuryFeeBps = 10` (0.10%) on both old cores.
- Pinned PoC state: **BSC block 141,880,134** and **Polygon block 99,805,677**.
- Protected successors (control): BSC new core `0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9`, Polygon new core `0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3` both revert `R2` when an unprivileged caller passes the fee-exempt affiliate code.

## Bug

The v3 exact-input path enforces that a zero-fee affiliate code can only be used by the affiliate's own EOA:

```solidity
if (ourFee == 0 && theirFee == 0) {
    require(tx.origin == affiliateCode, "R2");   // exactIn only
    netToUser = gross;
}
```

The v3 exact-output path does **not** call that check. In `_executeSwapExactOut`:

```solidity
uint16 totalFeeBps = _resolveFeeBps(affiliateCode); // returns 0 for a (0,0) affiliate
...
uint256 feeInInput = totalFeeBps == 0 ? 0 : _grossUp(dexInSpent, totalFeeBps) - dexInSpent;
amountInSpent = dexInSpent + feeInInput;
...
if (feeInInput > 0) _distributeInputFee(...);
```

For a registered zero-fee affiliate `_resolveFeeBps` returns `0`; the fee gross-up and distribution are skipped and there is no `tx.origin == affiliateCode` check. Any caller can therefore pass the fee-exempt affiliate address as the `affiliateCode` argument to `swapExactOut` and pay only the raw DEX input amount, avoiding the full 10 bps protocol fee.

The newer v4 cores fixed this by calling `_assertOriginIfExempt(affiliateCode)` at the top of both `_executeSwapExactIn` and `_executeSwapExactOut`; the old BSC/Polygon cores are still live and callable and were never disabled (old cores have no pause function).

## Path

1. Caller obtains a normal route quote from the old core (`quoteExactOut(tokenIn, tokenOut, amountOut, dexIdx, affiliate=0)`), sets `rate = quotedAmountIn * 1e18 / amountOut`, and wraps the adapter route data as `execData = abi.encode(rate, routeData)` (the standard v3 swap encoding).
2. Caller approves the old core for the input token (normal user flow).
3. Caller invokes the 8-argument `swapExactOut(tokenIn, tokenOut, amountOut, slippageBps, deadline, dexIdx, execData, affiliateCode)` with `affiliateCode = 0x1EF057...` (or the other zero-fee affiliate on BSC) instead of `address(0)`.
4. `_resolveFeeBps` returns 0. `_executeSwapExactOut` pulls `maxIn = amountOut * rate / 1e18 * (10000 + slippageBps) / 10000`, executes the DEX leg for `dexInSpent`, computes `feeInInput = 0`, refunds `maxIn - dexInSpent` to the caller, and sends the exact `amountOut` to the caller. Treasury receives 0.

No exploit contract is needed: a normal EOA call to the public swap function with the attacker-chosen affiliate argument is sufficient.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/swapwizard/fuzz/test/SwapWizardFeeBypass.t.sol`

```
cd research/campaigns/remaining-defi-categories/waves/wave_32/work/swapwizard/fuzz
BSC_RPC=https://bsc-rpc.publicnode.com \
POLYGON_RPC=<polygon-rpc> \
forge test --match-test "test_old_core|test_new_core|test_polygon" -vv
```

Local run log: `waves/wave_32/work/swapwizard/evidence/poc_fee_bypass.log` (4/4 tests passed). The fork state is pinned in the tests (`vm.createSelectFork(..., 141880134)` / `99805677`); funds are supplied to the attacker via Foundry `deal`/`wrap`, and the same state snapshot is reverted between honest and bypass swaps so pool price impact is identical.

### BSC — 1,000 USDT exact out via PancakeSwap V3 (dex 0)

| Case | Caller | Affiliate arg | WBNB spent | USDT received | Treasury WBNB received |
|---|---|---:|---:|---:|---:|
| Honest | unprivileged attacker EOA | `address(0)` | `2.160065937319599450` | `1000e18` | `0.002160065937319600` |
| Bypass | same attacker EOA | `0x1EF0573871C5E074C7b17cB562A40576987A867F` | `2.157905871382279850` | `1000e18` | `0` |

`fee saved = 0.002160065937319600 WBNB` = exactly the honest 10 bps fee.

### Polygon — 1,000 USDC exact out via Uniswap V3 (dex 0)

| Case | Caller | Affiliate arg | WPOL spent | USDC received | Treasury WPOL received |
|---|---|---:|---:|---:|---:|
| Honest | unprivileged attacker EOA | `address(0)` | `18337.389933126996591130` | `1000e6` | `18.337389933126996592` |
| Bypass | same attacker EOA | `0x1EF0573871C5E074C7b17cB562A40576987A867F` | `18319.052543193869594538` | `1000e6` | `0` |

`fee saved = 18.337389933126996592 WPOL` = exactly the honest 10 bps fee.

### Control: new cores reject the same call

- BSC new core `0xf877...` with the same `execData` and fee-exempt affiliate reverts with `R2` (`test_new_core_exactOut_feetExempt_reverts_R2`).
- Polygon new core `0xCfd2...` with the same call reverts with `R2` (`test_polygon_new_core_blocks_fee_exempt_R2`).
- The fee-exempt affiliate registration is confirmed on-chain: `affiliates(0x1EF0...) = (0, 0, true)` on both old and new cores.

## Economics

- The bypass avoids the full 10 bps (0.10%) protocol fee on every exact-output swap routed through the affected old cores, with no extra gas, capital lock, flash loan, or role.
- At the BSC pin (1,000 USDT swap) the saving is ~0.00216 WBNB (~$1.40 at ~$650/BNB); at the Polygon pin (1,000 USDC swap) it is ~18.34 WPOL. Savings scale linearly with trade size; a 100k USDT swap saves ~0.216 WBNB (~$140) in one call.
- Gas is negligible relative to the saving on both chains (BSC/Polygon swap gas is sub-cent to a few cents; the test transaction includes setup). Net positive for any swap size where 10 bps of notional exceeds gas (roughly >$20–$50 notional).
- Repeated exact-output swaps can be batched/performed by any EOA; no victim interaction is needed. Loss is protocol/affiliate fee revenue on the legacy cores, not direct loss of another user's principal.

## Classification and impact

- Unprivileged external actor, public `swapExactOut`, attacker-controlled `affiliateCode`: **fee/revenue bypass** (AGG-07 fee enforcement / AGG-08 quote/fee binding; U-07 fee accounting).
- Both old cores are still live and verified with the same vulnerable v3 logic; the newer cores are protected, so this is a legacy-contract issue. The old Polygon core has observed swap activity (219 SwapExecuted logs in prior recon) and old cores remain directly callable.

## Fix

Add `_assertOriginIfExempt(affiliateCode)` (or the existing exactIn `require(tx.origin == affiliateCode, "R2")` for zero-fee affiliates) to `_executeSwapExactOut` on every legacy v3 core, or disable/redirect legacy cores by removing their enabled DEX entries if admin still controls them. If legacy cores are immutable and cannot be patched, deprecate them off-chain and consider whether the zero-fee affiliate registration can be removed via role admin (`removeFromWhitelist` is admin-gated) so the zero-fee code no longer resolves to 0 fee.

## Other observations (audited, not promoted as the primary EX)

- **v4 fee-conversion slippage:** new v4 core still passes constant `FEE_CONVERSION_SLIPPAGE_BPS = 100` as an absolute `minOut` (100 wei) into `_convertFeeToSelf`; the v4 audit's M-01 claimed fix (`feeConversionSlippageBps` storage field + setter) is not present in the verified deployed source. The path requires a caller to use the 9-argument `feeSwapData` overload; no live frontend transaction using that overload was observed in recon. Recorded as residual risk, not claimed as a second EX.
- **LiquidityRouter dust sweep:** `removeLiquidity` / `removeLiquidityMulti` refund the entire router balance of `tokenOut` / `refundTokens` to the caller after a valid position removal. Proven on Ethereum fork (`test_exploit_removeLiquidityMulti_sweeps_router_weth` in `SwapWizardSweep.t.sol`): the new router `0x433b1FcdC9f6AD1409Ca5D1abb94EE05538bB626` had 655,145,247,146 wei WETH (~$0.002) swept. The value is below gas for the required transaction, so it is not economically extractable.
- **Fluid adapter dynamic target:** adapter takes first `execData` word as pool and approves `tokenIn` max to it; Core holds only the caller's transient input and has zero common-token balances, so no victim/stranded ERC-20 drain was realized. Recorded as hardening gap.
- **DeFiReOperator / DeFiReCore / DeFiRe vault families:** deployer-created sibling contracts identified via lineage; checked verified sources and value-bearing addresses. Latest DeFiReOperator instances have 0 active positions/native balance; DeFiReCore `withdraw()` is caller-specific and `withdrawAllToOwner()` is `onlyOwner`; highest non-router balance is a paused BSC DeFiRe vault holding ~9.5 USDT with public entry points reverting under `EnforcedPause`/ownership checks. No unprivileged drain found.
