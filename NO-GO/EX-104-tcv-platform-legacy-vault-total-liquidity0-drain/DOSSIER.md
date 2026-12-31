# TCV Platform — legacy vaults drain via uninitialized `totalLiquidity0`

## Summary

Three live TCV liquidity-manager vaults deployed from the main factory (`0xCa2396933E02Fb7636126a914aE5f5512ab31077`) still use the legacy router `0xb02f47f326586a78c0a4b77762a068adF1aE12aD` and have `totalLiquidity0() == 0` after the beacon implementation was upgraded to `0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be`:

- `0xC0CD6C42Ab4535E012Ffa9BC98469073b20eC450` (TCV VaultARB/USDC)
- `0x4491DBE73BCdabda37e7af060C5cA88A440aAc51` (TCV VaultWETH/ARB)
- `0xDE28B7760bded7A8F3807e71A735Ed0eea6BAC59` (TCV VaultWBTC/WETH)

`mint()` (only callable by the vault's router) sets `totalLiquidity0` from the new minter's current when it is zero, instead of initializing it from the pre-existing position liquidity/current of existing holders. After a tiny seed deposit, `burn()` computes:

```
liquidityToBurn = burnAmount * totalLiquidityNFT / totalLiquidity0
payout          = burnAmount / totalLiquidity0 * vault assets
```

With `burnAmount == current[attacker] == totalLiquidity0`, the attacker burns **100% of the vault's Uniswap V3 position liquidity**, receives **100% of the vault's assets**, and leaves existing `current` holders (e.g. manager `0x805d…` has `current = 462915771244357914` on vault 3) with zero backing.

## Chain / pinned state

- Chain: Arbitrum One (chain id 42161)
- Pinned block: `535999103`
- Fork: `https://arb1.arbitrum.io/rpc`
- Implementation: beacon `0x235f6b14AEea4cE81D382b8cFb48dbb9bC1F9A8c3` → `0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be` (deployed block 369917725)
- Legacy router: `0xb02f47f326586a78c0a4b77762a068adF1aE12aD`
- Pre-exploit evidence (all three): `totalLiquidity0() == 0`, `totalLiquidityNFT() > 0`, `current(manager 0x805d…) > 0` on vaults 3/5.

## Root cause / path

1. Attacker calls legacy router `0xb02f…` `addLiquidity(AddLiquidityData)` with vault = legacy vault and a tiny seed (e.g. 1 ARB + ~0.000022 WETH for vault 3).
2. Router → vault `mint(...)` (only router passes `msg.sender == router()`, error `NR` otherwise).
3. Because `totalLiquidity0 == 0`, the new implementation records only the new minter's current: `totalLiquidity0 = current[attacker]`.
4. Attacker calls router `removeLiquidity(RemoveLiquidityData)` with `burnAmount = current[attacker]`, receiver = attacker, gauge = 0.
5. Vault `burn` checks `totalLiquidity0 > 0`, subtracts the attacker's current/total, removes `burnAmount * totalLiquidityNFT / totalLiquidity0` = 100% of position liquidity, collects all Uniswap tokens, and transfers all vault assets to `receiver` (attacker). Vault is left with `totalLiquidityNFT == 0` and token balances `0`; pre-existing current holders cannot withdraw anything.

## Before / after state (fork at block 535999103)

### Vault 3 `0x4491DBE73BCdabda37e7af060C5cA88A440aAc51` (WETH/ARB)

- Before: `getVaultAmounts() = (48194589437054, 2210777883610011196)`, `totalLiquidity0 = 0`, `totalLiquidityNFT = 561675421076238661`, `current(manager 0x805d…) = 462915771244357914`.
- Seed spent: `21799833350221` WETH wei + `1000000000000000000` ARB wei; minted `current = 21799833350221`, `totalLiquidity0 = 21799833350221`, `totalLiquidityNFT = 851807778073145908`.
- After `removeLiquidity(current)`: attacker net profit `48194589437054` WETH wei + `2210777883610011196` ARB wei; `getVaultAmounts() = (0,0)`, `totalLiquidityNFT() = 0`, `totalLiquidity0() = 0`.

### Vault 5 `0xDE28B7760bded7A8F3807e71A735Ed0eea6BAC59` (WBTC/WETH)

- Before: `getVaultAmounts() = (130, 874380934911810)`, `totalLiquidity0 = 0`, `totalLiquidityNFT = 33499542361`.
- Seed spent: `148` WBTC units + `1000000000000000` WETH wei; minted `current = 148`.
- After remove: attacker net profit `130` WBTC units (`0.00000130` WBTC) + `874380934911810` WETH wei (`0.00087438` WETH); vault assets after = `(0,0)`, `totalLiquidityNFT = 0`.
- USD at block prices (WETH $1512, WBTC $47,031): ≈ `$1.383`.

### Vault 1 `0xC0CD6C42Ab4535E012Ffa9BC98469073b20eC450` (ARB/USDC)

- Before: `getVaultAmounts() = (686348644091389021, 141327)`, `totalLiquidity0 = 0`, `totalLiquidityNFT = 7051010693008`.
- Seed spent: `0.01 ARB` + `2059` USDC units; minted `current = 2059`.
- After remove: attacker net profit `686348644091389019` ARB wei + `141326` USDC units; vault assets after = `(0,0)`, `totalLiquidityNFT = 0`.
- USD at block prices (ARB $0.1043, USDC $1): ≈ `$0.213`.

**Total extractable at pinned block: ≈ $1.90** across the three legacy vaults; the vault-5 path alone yields ≈ `$1.38` for two Arbitrum transactions, positive after gas.

## PoC

- Script: `research/campaigns/remaining-defi-categories/waves/wave_19/work/tcv-platform/poc/exploit_vaults.sh` (automates the vault3 WETH/ARB path). The vault5 WBTC/WETH and vault1 ARB/USDC paths use the same legacy-router add/remove sequences and are recorded with exact pre/post balances and seed amounts in `exploit_result.json`; all three were executed on the same anvil fork at block 535999103.
- Recorded evidence: `research/campaigns/remaining-defi-categories/waves/wave_19/work/tcv-platform/poc/exploit_result.json`
- Fork trace / call tree: `research/campaigns/remaining-defi-categories/waves/wave_19/work/tcv-platform/decomp/` (decompiled implementation + router; `revm`/anvil fork evidence recorded in result JSON).

## Why this is unprivileged extraction

- No admin/manager role is used; the attacker only calls the public `addLiquidity`/`removeLiquidity` functions of the vault's configured legacy router, of which the router calls `mint`/`burn`.
- The attacker only needs the tiny seed amounts, which are returned by the burn; profit equals the pre-existing vault assets (the legacy vaults' ETH/ARB/WBTC/USDC), paid from the vault's Uniswap V3 position to the attacker.
- All calls are on the public Arbitrum network; no private key or privileged role exists in the path.

## Falsifier

If `totalLiquidity0` were non-zero and matched the existing holders' current on the three legacy vaults, or if `mint` initialized `totalLiquidity0` from the existing position before adding the minter's current, or if `burn` capped `liquidityToBurn` by the caller's pro-rata share of `totalLiquidityNFT` measured against a correct total, the drain would fail. The observed fork transactions (`current = totalLiquidity0`, `totalLiquidityNFT` reduced to 0, all vault token balances sent to attacker) disprove those alternatives.
