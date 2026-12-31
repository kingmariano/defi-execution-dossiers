# Metavisor — 60s-TWAP ±2.5% spot band lets a deposit mint overvalued shares and drain idle vault reserves (Polygon `MVR-WMATIC/USDC-500-A`)

- **Protocol:** Metavisor (Automated Liquidity Vault, Uniswap V3 concentrated-liquidity manager)
- **DefiLlama category / track:** `Liquidity Manager` (`farm-leverage`); queue rank 774
- **Chains / addresses:**
  - **Exploit chain:** Polygon (chain ID 137), block `99540195`
  - **Vault (EIP-1167 clone):** `0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db` (`MVR-WMATIC/USDC-500-A`, symbol `MVR-WMATIC/USDC-500-A`)
  - **Implementation / vaultMaster (identical bytecode all 5 chains):** `0x9617Ec98f57586b44a7EF0c6ac25C61988597C18` (`MetavisorManagedVault`, 20,637 bytes, runtime codehash `0x8d0387b1068e435408c8131ef1420cf4a3464d26aa4efca4354ce6a5b0e9faae`)
  - **Registry / clone factory:** `0x25f47fEF4D6471a8b9Cb93197E1bdAa4a256EE23` (`MetavisorRegistry`, owner `0xb133FE8a5184C5e8d897b38d5F60dFD789a27f12` EOA, feeReceiver same, feeNumerator 2000, openDeploy/openRescale false)
  - **Library:** `0x498f869cdfa59076c11fed54212bcd30ababe6d2` (`UniswapInteractionHelper`, 2,670 bytes, runtime codehash `0xd6c31af944ac65b8da64e177145e4b29067afbb6ece9e292b8ec7827e26be6f9`)
  - **Pool:** Uniswap V3 WPOL/USDC 0.05% `0xA374094527e1673A86dE625aa59517c5dE346d32` (token0 `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` WPOL/WMATIC 18 dec, token1 `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` USDC.e 6 dec)
  - **Vault range:** `ticksData = (-278050, -275050)` — ~27,000 ticks **above** current tick `-305056`; the vault position is therefore 100% token0 (WPOL) at the pinned block.
  - **Vault spec at pin:** `(tickSpread=150, tickOpen=15, twapInterval=60, priceThreshold=10250)` → allowed spot/TWAP price ratio ≤ `10250/10000 = 1.025` (±2.5%).
- **Why this target was in scope with no prefetch:** DefiLlama adapter `projects/metavisor/index.js` provides the factory `0x25f4...`, per-chain start blocks and `VaultCreated(address,uint8,address)` event. Full lineage discovery verified 5 registry/factory chains, vaultMaster/helper, and 8 vault clones (ETH 3, BSC 2, Polygon 1, Optimism 1, Arbitrum 1). All 23 deployment rows and code hashes are in `addresses/metavisor.json`; exact solc 0.8.19/viaIR-200 compilation reproduces deployed runtime hashes for the vault implementation and helper.

## Bug

`deposit()` is guarded by `validateTwap()`, which accepts any Uniswap V3 spot price within ±2.5% of the 60-second arithmetic-mean tick TWAP (`isTwapWithinThreshold`, `UniswapInteractionHelper.sol:202-221`). The TWAP itself is sound, but **share minting values the deposit and reserves at the raw current tick of `pool.slot0()`**, not at the TWAP:

```solidity
// UniswapInteractionHelper.computeShares, lines 143-177
(, int24 currentTick, , , , , ) = pool.slot0();
uint256 price = FullMath.mulDiv(
    uint256(TickMath.getSqrtRatioAtTick(currentTick)) ** 2,
    PRECISION_FACTOR,
    X96
);
shares = amount1Max + ((amount0Max * price) / PRECISION_FACTOR);
if (totalSupply != 0) {
    uint256 reserve0PricedInToken1 = (reserve0 * price) / PRECISION_FACTOR;
    shares = (shares * totalSupply) / (reserve0PricedInToken1 + reserve1);
}
```

This is called from `MetavisorManagedVault.deposit` (`MetavisorManagedVault.sol:100-139`) **after** `validateTwap()` has passed but **before** `mintLiquidity`/`_mint`. A single transaction can therefore:

1. Move the pool spot price upward by ~2.45% (within the 2.5% acceptance band, no valid TWAP-history manipulation required) with a normal `pool.swap`.
2. Deposit a large single-sided amount of token0 (WPOL). Because `currentTick` is inflated, `amount0Max * price` and `reserve0PricedInToken1` both use the inflated price; with a very large `amount0Max` relative to vault reserves, the acquired share fraction overvalues the deposit and steals value from the vault's token1-side reserves (the idle USDC left over from its out-of-range position).
3. Reverse the pool swap to restore the original price (still passing `validateTwap` on the later `withdraw`).
4. Call `withdraw(shares)` and redeem more value than was deposited.

The threshold only limits the manipulation ratio, not its profitability: for a vault holding `X` value of token0 and `Y` value of token1, a price factor `k = 1.0245` and token0 deposit `A` yields attacker profit `A*(k-1)*Y/(k*X + Y + k*A)` before swap costs, monotonically approaching `(k-1)*Y/k` as `A` grows. On this Polygon vault `X = ~1.955 USDC` (34.628 WPOL) and `Y = 51.739 USDC` idle, so profit reaches ~$1.26 before manipulation cost. The pool manipulation round-trip costs only ~0.05% × 2 of the swapped notional (~$0.37), leaving a net positive extraction. The vault's current tick is `-305056`, the TWAP tick is exactly `-305056` (60s `observe` tickCumulatives difference `-18,303,360 / 60`), and the target sqrt price `19066012780286487059017` gives ratio `1.0245 ≤ 1.025`; the pinned fork test confirms both `deposit` and `withdraw` pass `validateTwap`.

This is an oracle/price-market setup (spot vs TWAP) bug in `FARM-05`/`FARM-14`/`U-06`/`U-05`, not a permissions bug. The same code is shared by all 8 vaults; Polygon is the chain where the position is far out-of-range (all token0), idle token1 reserves are meaningful and the pool is shallow enough that ±2.45% costs less than the achievable extraction.

## Path

Attacker contract `A` (single transaction; no privileged role, no governance, no victim signature):

1. `pool.swap(A, false, largeAmount1, targetSqrt, "")` on `0xA374...` — zeroForOne=false, token1 (USDC) in, token0 (WPOL) out; price rises from tick `-305056` to `-304814`, sqrt `18837101525244564829887 -> 19066012780286487059017`, ratio to TWAP 1.0245. Exact cost: `368.035441 USDC` in, `6,429.210548 WPOL` out.
2. `vault.deposit(depositWpol, 0, 0, 0)` from `A` (after `approve`). `validateTwap()` passes; `computeShares` uses inflated tick price and mints `shares`. For `depositWpol = 10,000 WPOL`: shares minted `1,003,282,808` (totalSupply `93,110,496 -> 1,096,393,304`). (Optimized fork case `depositWpol = 3,826 WPOL` also passes with `383,856,002` shares; both positive after flash fee.)
3. `pool.swap(A, true, 1e30, originalSqrt, "")` — zeroForOne=true, WPOL in, USDC out; restores sqrt price exactly to `18837101525244564829887` (tick `-305056`). Pays `6,432.426761 WPOL`, receives `367.851422 USDC`. Net manipulation cost `3.216213 WPOL + 0.184019 USDC` ≈ `$0.3655`.
4. `vault.withdraw(shares, false, 0, 0)`: at the restored price `A` receives `9,182.443524 WPOL` + `47.345182 USDC` (for `10,000 WPOL` deposit). Net attacker deltas across steps 1-4: **+47.161163 USDC** and **-820.772689 WPOL** = **+$0.824852** at WPOL `$0.0564545`.

## Before / after state at pinned Polygon block 99540195

| State | Before | During manipulation / after deposit | After restore + withdraw |
|---|---:|---:|---:|
| Pool `slot0.sqrtPriceX96` / `tick` | `18837101525244564829887` / `-305056` | `19066012780286487059017` / `-304814` | `18837101525244564829887` / `-305056` |
| Pool 60s `observe` tickCumulatives `[t=60,t=0]` | `[-45068547861375, -45068566164735]` → TWAP tick `-305056` | same history; spot/TWAP ratio `1.0245` | same history; restored ratio `~1.00005` |
| Vault `totalSupply()` | `93,110,496` | `1,096,393,304` (after 10,000 WPOL deposit) | `93,110,496` (shares burned; attacker shares 0) |
| Vault `getVaultStatus()` (amount0,amount1,fees0,fees1,liquidity) | `34,627,837,554,368,968,671` WPOL raw; `0`; `0`; `0`; `228,056,305,241,889` | position liquidity added by deposit | position restored; attacker received `9,182,443,524,022,575,718,992` WPOL raw + `47,345,182` USDC raw |
| Vault idle balances | WPOL `128,191` raw dust; USDC `51,739,092` raw | + deposited WPOL | USDC reserve reduced by attacker's profit; WPOL position changed |
| Attacker delta | — | — | **USDC `+47,161,163` raw ($47.161163)**; **WPOL `-820,772,689,358,157,230,917` raw (-820.772689 WPOL, -$46.3363)** → **net `+824,852` USDC raw = `$0.824852`** |
| Attacker shares | `0` | `1,003,282,808` | `0` |
| Vault spec / TWAP gate | `(150,15,60,10250)` | `validateTwap` PASS (deposit minted) | `validateTwap` PASS (withdraw burned) |

Pool reserves at pin: WPOL `1,363,917.893610510094050981`; USDC `28,771.362380`; in-range liquidity `127,316,554,383,877,454`.

## Economics

Prices at run: WPOL/WMATIC `$0.056454498861650486`, USDC `$0.9994761301963292` (DefiLlama coins API, timestamps 1798014185/1798014424). Use conservative `$0.0564545/WPOL` and `$1.00/USDC`.

- **Fork gross profit:** `$0.824852` for `10,000 WPOL` deposit (test `testPolyManip`, gas `1,042,463`); `$0.681374` for `3,826 WPOL` (`testPolyManipOptimized`, gas `1,042,473`).
- **Gas at pin:** Polygon gas price `275 gwei` → `1,042,463 * 275e9 wei = 286,677,325,000,000 wei = 0.000286677325 POL`; at `$0.0564545` = **`$0.0000162`**.
- **Flash-loan scenario (Aave V3 Polygon):** `FLASHLOAN_PREMIUM_TOTAL() = 5` (0.05%). For `10,000 WPOL`: peak borrowed = `10,000 WPOL` ($564.545) + `368.035441 USDC` manipulation input = `$932.58`; premium `$0.46629`; net `0.824852 - 0.46629 - 0.000016 = $0.3585` positive. For optimized `3,826 WPOL`: peak = `$216.0 + $368.04 = $584.04`; premium `$0.2920`; net `0.681374 - 0.29202 - 0.000016 = $0.3893` positive (even at 9 bps flash fee: `$0.5256` → `+$0.1557`). Or attacker-owned capital: `$0.8248` net after gas, no flash fee.
- **No slippage/min-out gate:** `deposit(…,0,0)` and `withdraw(…,0,0)` accept zero min amounts; vault `mintLiquidity`/`burnLiquidity` amounts are computed from position ticks, and the attacker controls the ordering. **No bridging**, no lockup beyond one transaction, no victim action.
- **Capital/timing/oracle gate:** Needs capital at risk within one transaction (~$584-$933 if flash-financed) and the ability to move the pool price by ≤2.45% of its 60s TWAP. At the pinned state the TWAP tick equals the current tick and the pool is thin enough that this is profitable. Trigger: any block with the same vault/pool state and `priceThreshold=10250`, `twapInterval=60`; no waiting/cooldown.

## PoC

- Harness source: `research/campaigns/remaining-defi-categories/waves/wave_16/work/metavisor/fuzz/test/MetavisorPoly.t.sol`
- Logs: `research/campaigns/remaining-defi-categories/waves/wave_16/work/metavisor/fuzz/poc_run.log`, `fuzz_1000.log`
- Test results at pinned Polygon block `99540195` (fork `https://polygon.drpc.org`):
  - `testPolyManip` PASS (gas `1,042,463`): `delta usdc raw: 47161163`, `delta wpol raw: -820772689358157230917`, `profit USDC raw: 824852`.
  - `testPolyManipOptimized` PASS (gas `1,042,473`): `profit USDC raw: 681374` (deposit 3,826 WPOL).
  - `testFuzz_polyProfit` PASS: 1,000 fuzz runs over deposit amounts `[4,000e18, 50,000e18]` all yield positive USDC-denominated profit after the same manipulation/deposit/withdraw sequence.
- Reproduction:
  ```bash
  set -a; . ./.env; set +a
  cd research/campaigns/remaining-defi-categories/waves/wave_16/work/metavisor/fuzz
  forge test --match-contract MetavisorPolyExploitTest -vv
  FOUNDRY_FUZZ_RUNS=1000 forge test --match-contract MetavisorPolyFuzzTest -vv
  ```
  The fork executes the live deployed vault clone and live Uniswap V3 pool directly at block `99540195`; implementation/linked runtime hash equality (`0x8d0387...` / `0xd6c31a...`) was verified via a solc 0.8.19 viaIR-200 standard-json build (test harness only supplies the attacker contract and `vm.store` funding for the fork baseline).
- Known-positive control: the same deterministic sequence was run on the live fork rather than a model; `testPolyManip` and `testPolyManipOptimized` both return positive deltas, so the harness demonstrably detects value gain. No negative claim is made.

## Risks / notes

- The exploit is small in absolute USD (`~$0.36` net if fully flash-financed with 5 bps Aave; `~$0.82` with own capital) because the Polygon vault's idle USDC reserve is `$51.74` and the maximum TWAP band extraction is ~2.4% of the token1 reserve. It is still net positive after gas and flash fee and is realizable permissionlessly today; it is **not** a privileged/admin path (`owner` is EOA `0xb133...`, `openRescale=false`, `openDeploy=false`; `rescale` and `setVaultSpec` revert for non-owner).
- Other Metavisor vaults share the same code but have different reserve mixes/liquidity depth: ETH `0x4B3E...` holds mostly WETH in an out-of-range position but the USDC/WETH 0.05% pool is deep (moving 2.5% costs ~$340 vs ~$64 max extraction), ETH `0x5A1a...` has tiny reserves, BSC `0x58e...` stable pool is deep, Optimism/BSC/Arbitrum dead/empty vaults have zero or dust supply; no larger profitable instance was found in this pass.
- DefiLlama adapter double-counts vault balances (`module.doublecounted=true`); the `VaultCreated`/`getAllVaults()` list at all 5 pins matched the adapter's factory lineage. The registry owner is a single EOA (no timelock/upgrade proxy; immutable clone implementation); that is a centralization/privileged risk outside the unprivileged finding and is recorded in `addresses/metavisor.json` notes.
