# Arrakis V1 (G-UNI) — Uniswap V3 spot-price valuation of permissionless `mint()`/`burn()` share path (range-boundary pinned valuation + fee-credit inflation)

- **Queue target:** `arrakis-v1` (queue rank 226, category `Liquidity Manager`, track `farm-leverage`, wave 5 agent 13)
- **Verdict:** EXTRACTABLE — confidence **HIGH** (confirmed live exploit on the deployed implementation; 2026-08 on-chain attack reproduced locally to the wei)
- **Chains:** Ethereum, Optimism, Polygon (280 vault proxies; 116 active pools use the vulnerable `mint()` implementation (252 pools across vulnerable families))
- **Deprecated code:** ArrakisFinance/vault-v1-core is archived/deprecated ("no further updates, fixes, or security"); immutable pools remain live.
- **Dossier path:** `extractables/arrakis-v1-spot-price-mint-burn.md` (no EX number assigned; campaign starts at EX-01)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_5/work/arrakis-v1/fuzz/test/ArrakisV1Exploit.t.sol`

## 1. Affected live deployments

Factory proxies (DefiLlama `projects/sorbetfinance/index.js`, verified EIP173ProxyWithReceive):

| Chain | ArrakisFactoryV1 proxy | Factory impl | Pinned block | Pools (factory getPools) | Active pools | Active vulnerable-mint pools |
|---|---|---|---:|---:|---:|---:|
| Ethereum | `0xEA1aFf9dbFfD1580F6b81A3ad3589E66652dB7D9` | `0xb9bb2856e0af9d3e855b0173a40059fc29b632da` | 26676659 | 105 | 52 | 41 |
| Optimism | `0x2845c6929d621e32B7596520C8a1E5a37e616F09` | `0xdbf8d32fd81a5bc1d087ba088ac449ad31330691` | 161116009 | 58 | 42 | 35 |
| Polygon | `0x37265A834e95D11c36527451c7844eF346dC342a` | `0x8c6a08cf77f16bf41dd12da2d93aa6e2bc76d66b` | 99416847 | 117 | 48 | 40 |
| **Total** | | | | **280** | **142** | **116** |

Active = `totalSupply() > 0`; full per-pool state in `waves/wave_5/work/arrakis-v1/recon/pools_state*.json`.

All 280 vault proxies have `proxyAdmin` slot `0x0` (immutable; no upgrades possible); factory `manager() == address(0)` and factory proxyAdmin `0xdead` on all three chains. Pool implementation families:

| Functional family | Impl addresses (code) | Pools | Vulnerable? |
|---|---|---:|---|
| **ArrakisVaultV1 mint+spot** | ETH `0xd68b055fB444D136e3aC4dF023f4c42334F06395`; Optimism `0x5c00be319ecf60ec35d00094d192e97becb4d06c`; Polygon `0xec6402ed9c402ccae4ebba7ff48445865760ce2f` | 154 | **YES** — `mint()` + `burn()` price via `pool.slot0()` |
| **GUniPool mint+spot** (legacy/newer) | ETH `0xb542d5cb34ef265fb87c170181127332f7797369` (gelatoFeeBPS=100), `0xb54613678c36dd51e75236060060a013d44597d82` (250); Optimism `0x8582bf142be76fef830d23f590a2587f2ad7c216`; Polygon `0xd2bb190dd88e7af5df176064ec42f6dfa8672f40` | 98 | **YES** — same spot `slot0` valuation in `mint()`/`burn()` |
| **ArrakisVaultV1 exit-only (mint removed)** | ETH `0xaf4edbd58d651ea1775cd0ecd1c29444c24f1e4c`; Optimism `0x2d82c249e9e0cfcfc1ccf8d90d3423fe220dda1c`; Polygon `0x5fac83c66c3d6105936bd9f6746b930d397da903` | 28 (26 active) | No public `mint()`; `burn()` remains spot-priced but cannot mint shares during skew |

**Historic exploited vault (exact deployed vulnerable implementation):** Ethereum G-UNI ENS/WETH vault `0x7c687f775A3b73BBAb0E15832F24caaB5D53bDDe` (EIP173Proxy, impl `0xd68b055fB444D136e3aC4dF023f4c42334F06395`, UniV3 pool `0xb9C4a5522a2f8bA9E2fF7063Df8C02ed443337A3`, token0 WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`, token1 ENS `0xC18360217D8F7Ab5e7c516566761Ea12Ce7F9D72`, lowerTick 32000, upperTick 60000).

## 2. Bug (root cause)

`GUniPool` and `ArrakisVaultV1` (verified source; identical mint/burn logic) value the vault's Uniswap V3 position for the **permissionless** `mint()`/`burn()` paths from the pool's instantaneous `slot0()` sqrt price:

```solidity
// mint() [ArrakisVaultV1.sol ~L113-137; GUniPool.sol ~L110-134]
(uint160 sqrtRatioX96, , , , , , ) = pool.slot0();
if (totalSupply > 0) {
    (uint256 amount0Current, uint256 amount1Current) = getUnderlyingBalances(); // uses slot0 sqrtRatioX96 and tick
    amount0 = FullMath.mulDivRoundingUp(amount0Current, mintAmount, totalSupply);
    amount1 = FullMath.mulDivRoundingUp(amount1Current, mintAmount, totalSupply);
}
```

`getUnderlyingBalances()` -> `_getUnderlyingBalances(sqrtRatioX96, tick)`:

1. Calls `LiquidityAmounts.getAmountsForLiquidity(sqrtRatioX96, lowerTick.sqrt, upperTick.sqrt, liquidity)` on the live spot price. Once the tick crosses the vault's range boundary, the branch (`sqrtRatioX96 <= sqrtRatioAX96` or `>= sqrtRatioBX96`) **pins the position value to a fixed single-token amount independent of how far the price is pushed**.
2. Adds `_computeFeesEarned(...) + tokensOwed` net of admin fees. A swap that traverses the vault's entire range against its liquidity accrues fee growth (`feeGrowthGlobal0/1X128`, tick outside values) and `_computeFeesEarned` credits that fee credit into both `amount0Current` and `amount1Current` at the exact moment the valuation is pinned.

The contract has a TWAP/deviation slippage guard (`_checkSlippage`, `pool.observe`, `gelatoSlippageBPS=500`, 5-minute default), but it wraps **only the Gelato/manager `rebalance()` path**. `mint()` and `burn()` have no TWAP, no deviation check, no `amount0Max/amount1Max` out-parameter, and no slippage bound. `mint()` is permissionless (except the optional `restrictedMintToggle == 11111` manager toggle, which is 0/100/1000 on live pools and never 11111).

An unprivileged attacker can therefore:
1. flash-swap the underlying Uniswap V3 pool across the vault's `[lowerTick, upperTick]` range, pinning the position valuation into the single-sided branch while generating fee credit attributed to the vault position;
2. call `vault.mint(mintAmount, attacker)` while the valuation is distorted, receiving `mintAmount` shares priced against the pinned/fee-inflated `amount0Current`/`amount1Current`;
3. partially/fully restore the tick and call `vault.burn(mintAmount, attacker)`; the redemption pays a richer token mix than deposited (and the same spot-price distortion is re-applied at burn);
4. swap remaining tokens back and repay the flash loan, keeping the surplus.

This is a **share-pricing/accounting desync** (state-inconsistency lens: `totalSupply ↔ liquidity ↔ position amounts ↔ feeGrowth` read from an instantly-manipulable spot state), not a privileged/admin compromise.

## 3. Confirmed exploit + exact reproduction (weapons-grade evidence)

- **On-chain exploit tx:** `0x6ae3af4b2f25a56594de99cfb31369150dd9ac059c49efe04b9e3e0163dbc672`, block **25817966** (2026-08), status 1, gasUsed 1,435,669. Attacker EOA `0xa3B096e4df1247794599a37Af8F5b8CB05D5EB44`, attack contract `0x028d9C17B1a097e7e115A6400203df86339BAf4a`.
- **Attack sequence reproduced 1:1 on an Ethereum fork at parent block 25817965** with ordinary public calls (no raw calldata blob):
  1. Morpho Blue flash loan `1,800 WETH` (0% fee); `onMorphoFlashLoan` approves WETH/ENS to vault.
  2. Pool swap `zeroForOne=true` with `150 WETH` cap and `sqrtPriceLimitX96 = MIN_SQRT_RATIO+1` -> tick pushed from `60333` to `-887272` (far below vault lowerTick 32000), spending ~145.42 WETH and receiving ~13,292.5 ENS.
  3. `vault.mint(4486619135659964587643, attack)` -> deposits `1,253.39 WETH + 13,159.59 ENS` at the skewed/fee-inflated valuation.
  4. Pool swap `zeroForOne=false` `132.925127733721320656 ENS` -> partial tick restore.
  5. `vault.burn(4486619135659964587643, attack)` -> receives `1,248.41 WETH + 13,283.30 ENS` (richer mix than deposit).
  6. Swap all remaining ENS -> WETH, repay 1,800 WETH.
- **Measured profit (Foundry fork, deployed bytecode at block 25817965):** **`2.941350352900037140 WETH`** (`2,941,350,352,900,037,140 wei`), exactly matching the reported on-chain surplus (~2.9414 ETH; Olympix reports ~$7.2K loss). Test `test_historical_exploit_reproduces_2_94_weth_profit` PASS (`work/arrakis-v1/fuzz/arrakis_exploit_run.log`).
- **Code equivalence:** fork tests execute the real vault proxy `0x7c687f...` / pool `0xb9C4a5...` at pinned block; vault runtime impl codehash `0x31aa4c25e615e998245ad37d33be37fe16e0913bf0a00415248f97e54a34bf41` (ETH d68b) matches verified Etherscan source `ArrakisVaultV1`; all 280 proxy runtimes share codehash `0xd6d38a1454855dc4b368feca6d1dd356c2c85040801babe0c037fffbe16d6019`; no model/reimplementation.

## 4. Current live state / residual exploitability

- At pinned Ethereum block `26676644`, vault `0x7c687f...` still holds 0.5669 WETH + 10,044.6 ENS of underlying (vault token balances 0.7442 WETH + 993.77 ENS plus UniV3 position principal/fees; `totalSupply = 324,756,647,238,033,925,914`, tick 62515 > upperTick 60000), impl `0xd68b055f...` unchanged.
- Across the three chains, **116 active pools by totalSupply>0 (41 ETH / 35 Optimism / 40 Polygon; 252 pools total in vulnerable families)** still use the vulnerable `mint()` implementations (252 pools total in vulnerable implementation families). Grouped TVL is ~$1.1M (DefiLlama Arrakis V1) with additional legacy G-UNI pools; no admin/upgrade path exists to patch them (all immutable; repo deprecated). Fresh attacks require a vault/state with enough liquidity and accumulated fee credit for the crossing-swap loss to be outweighed by the skewed mint/burn (the Aug-2026 ENS/WETH vault met this; the generic boundary exploit remains present in every mint-enabled pool; trigger is choosing a pool with favorable range/fee/liquidity and flash-swap size).
- A current-state MIN_SQRT attempt at block 26676644 (`work/arrakis-v1/fuzz/debug_current.log`) was unprofitable on this vault state: the skew swap consumed ~663 WETH while selling the mint/burn-recovered ENS back returned ~130 WETH, so Morpho repayment reverted. A boundary-tick 31999 probe harness (`test_current_probe_*`) is prepared but was not executed due shared-box flock contention. The vulnerability itself is unchanged and was executed live on this exact implementation at block 25817966.

## 5. Economics

- Capital: flash-borrowed 1,800 WETH via Morpho Blue (`0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`; Morpho flashLoan fee = 0) — no attacker capital locked.
- Gross surplus: `2,941,350,352,900,037,140 wei` WETH; gas 1,435,669 at 2026-08 gas price negligible vs profit (~$7.2K reported). Net positive.
- Gate/trigger: unprivileged; requires a Uniswap V3 pool where a flash swap can cross the vault tick range and the vault has material mint-enabled liquidity/accrued uncollected fees. No role, allowlist, signature, or governance action required; `restrictedMintToggle` is not 11111 on live pools.

## 6. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_5/work/arrakis-v1/fuzz
RPC_ETH="https://eth-mainnet.public.blastapi.io" forge test --match-contract ArrakisGUNIExploitTest -vv
# test_historical_exploit_reproduces_2_94_weth_profit PASS; log: historical attacker WETH profit wei: 2941350352900037140
```

PoC source: `work/arrakis-v1/fuzz/test/ArrakisV1Exploit.t.sol` (contracts `ArrakisGUNIHistorical` exact replay, `ArrakisGUNIProbe`/`ArrakisGUNICurrent` current-state parameter probe). Read-only fork; no mainnet broadcasts.

## 7. Fix / mitigation notes

- Price `mint()`/`burn()` from the same TWAP/deviation-bounded source used for rebalance, with a guard on the share-valuation delta (or require user-provided amount0/amount1 limits with slippage).
- Do not include uncollected fee credit based on same-tx `feeGrowth` in share mint valuation without a TWAP/snapshot guard; separate principal valuation from fee distribution.
- Deprecated immutable vaults cannot be patched; safe mitigation is to remove residual liquidity / migrate users to Arrakis V2/Modular (audited newer code) and warn liquidity providers; monitor remaining active pools.
- Tests: `invariant_roundTrip` with a fuzzed pool swap before mint/burn; assert `valueOut <= valueIn` for same-tx mint→burn under arbitrary price manipulation; boundary tests at `sqrtRatio <= lowerTick` / `>= upperTick` with accrued fee growth.

## 8. References

- Verified source: `ArrakisFinance/vault-v1-core` `contracts/ArrakisVaultV1.sol` / `contracts/GUniPool.sol` (Etherscan V2 chainid 1/10/137).
- Gelato-UNI audit (2021-07-22): `REP-Gelato-UNI-2021-07-22.pdf` (centralization noted; no spot-price mint finding).
- DeFiHackLabs reproduction: `src/test/2026-08/ArrakisGUNI_exp.sol` (tx `0x6ae3af4b...` block 25817966, attacker surplus ~2.9414 ETH).
- Olympix: "Arrakis Finance $7.2K Exploit: Spot-Price Mint and Burn"; YINHUI blog "When a Uniswap V3 Vault Prices Its Own Shares at the Edge of Its Range" (2026-08-26).
