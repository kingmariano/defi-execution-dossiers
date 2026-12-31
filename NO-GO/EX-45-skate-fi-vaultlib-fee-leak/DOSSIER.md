# Skate Fi / Range Protocol — VaultLib burn() performance-fee leak (EXTRACTABLE, live on Mantle)

**Campaign:** remaining-defi-categories, Wave 10 Agent 17
**Target:** `skate-fi` (Skate Fi, formerly Range Protocol), Liquidity Manager (`farm-leverage`), queue rank 484
**Affected chain in PoC:** Mantle (chain id 5000)
**Pinned block:** 104,868,643
**Verdict:** EXTRACTABLE — live, permissionless, net-positive extraction of accrued manager/other fees from Range VaultLib vaults
**Confidence:** MEDIUM (code and live PoC certainty HIGH; current net economic profit is small because accrued fees are small)

## Affected deployment (Mantle)

- Vault proxy (EIP-1967 UUPS): `0x9CB639EB1320552b3F5A288549A5B6AB0be9623B`
- Implementation: `0xfd1bfd323332002403a299ea061305251b400fa8` (verified iZiSwap `RangeProtocolVault` + external `VaultLib`; runtime 11,182 B)
- Factory: `0xCCA961F89a03997F834eB5a0104efd9ba1f5800E` (iZiSwap vault factory)
- Manager: `0x84b43ce5fB1FAF013181FEA96ffA4af6179e396a`
- Tokens: tokenX = USDT `0x201EBa5CC46D216Ce6DC03F6a759e8E766e956aE` (6 decimals); tokenY = WMNT `0x78c1b0C915c4Faa5FFFA6caBF0219DA63d7f4cb8` (18 decimals)
- Pool: iZiSwap pool `0xCdDf50C3DfaC95939167efF4c05d38781F549ea9`, leftPoint 267180 / rightPoint 287220
- State at pinned block: `totalSupply = 18,779,244,839`; `getUnderlyingBalances = [10,031,104 USDT units, 146,848,141,073,480,852,269 WMNT wei]`; `getCurrentFees = [660,337 USDT units, 1,204,111,740,905,610,563 WMNT wei]` (net of performance fee); `performanceFee = 1000` bps (10%), `managingFee = 0`, `inThePosition = true`.

The same pre-fix `VaultLib.burn()` pattern is present on other live Range vaults: Ethereum impls `0xe69c37f748627d48365e4516204f4cfcaf714df7` (3 vaults), `0xb25071dcdffb946230fe2ffceb589adace440c11` (2 vaults), Arbitrum `0x9e62ba4955807c4c30a478c71e21c24caf923500` (4 vaults; this variant adds `otherFee = 30%`), Mantle `0xfd1bfd323332002403a299ea061305251b400fa8` (11 vaults), Scroll/Zeta `0x62fd6208a1a6f0b06e1e2788efb4ee74bf5a8f33` (6 vaults), and zkFair `0xe9c45a2446699954847521890b27dd9b24f7cc70` (2 vaults; unverified source, same bytecode family as Manta).

## Vulnerability

`VaultLib.burn()` caches `managerBalanceX/Y` **before** `_withdraw()` collects the pool's uncollected fees, then calls `_applyPerformanceFee(fee0, fee1)` which increases `managerBalanceX/Y` by `performanceFee * fee / 10,000`. Afterwards it computes:

```solidity
burnVars.passiveBalanceX = burnVars.tokenX.balanceOf(address(this)) - burn0;
if (burnVars.passiveBalanceX > burnVars.managerBalanceX)
    burnVars.passiveBalanceX -= burnVars.managerBalanceX;
amountX = burn0 + mulDivFloor(burnVars.passiveBalanceX, burnAmount, burnVars.totalSupply);
```

Because `burnVars.managerBalanceX/Y` are the **pre-collection** cached values, the newly accrued performance fee is never removed from the passive balance paid to the burner. The burner receives `f = burnAmount / totalSupply'` of the **gross** fees instead of only the net (post-performance-fee) fees:

```
extra payment to burner = f * (performanceFee / 10,000) * rawFee
                        = f * (performanceFee / (10,000 - performanceFee)) * netFee
```

For 10% performance fee this is up to `1/9` of net fees; for the Arbitrum `0x9e62...` variant with 10% performance + 30% other fee, the leak is up to `40%` of gross fees = `2/3` of net fees (the strict `>` also causes the whole passive balance to be treated as distributive when `passiveBalance == managerBalance`, V-RMV-VUL-004). The bug is the exact pre-fix issue `V-RMV-VUL-002` / `V-RMV-VUL-004` in the Veridise diff audit (`range-veridise-vault-diff-audit.txt`, fixed upstream at commits `de02b78`/`80a59f9`/`f910db7`/`2db602d`); deployed bytecode at the addresses above was built before the fix.

## Permissionless path

No role is required. `mint` and `burn` are unprivileged (`nonReentrant whenNotPaused`), and the vault is not paused.

1. Acquire both vault tokens proportional to the vault's current underlying balance for `mintAmount = mult * totalSupply` (capital is returned on burn inside the same transaction; capital can be self-funded or flash-borrowed).
2. Approve the vault for tokenX/tokenY.
3. Call `vault.mint(mintAmount, [max,max])`. Attacker receives `mintAmount` shares.
4. Call `vault.burn(vault.balanceOf(attacker), [0,0])`. `_withdraw(liquidityBurned)` pulls **all** accrued pool fees `G`; `_applyPerformanceFee` books 10% of `G` to `managerBalance`; the buggy passive-balance computation pays the attacker `f * G` rather than `f * 0.9 * G`.
5. The extra `f * 10% * G` is taken directly from the manager's/lien fee entitlement. Principal and all prior manager balances that were already cached are unaffected.

## Live PoC and reproduction

PoC source: `research/campaigns/remaining-defi-categories/waves/wave_10/work/skate-fi/fuzz/test/SkateFiPoC.t.sol`

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_10/work/skate-fi/fuzz
FOUNDRY_FUZZ_RUNS=1000 forge test --match-contract SkateFiPoC -vv
```

The test forks Mantle at block `104868643` via `https://rpc.mantle.xyz`, deals test capital to `0xBEEF`, and runs the exact deployed proxy/implementation bytecode (not a model). Evidence log: `.../work/skate-fi/fuzz/evidence/skate_poc.log`.

At `mult = 1` (attacker ends with `f = 1/2` of post-mint supply):

| Item | Before | After exploit | Delta |
|---|---:|---:|---:|
| Attacker USDT | funded | +36,685 units (0.036685 USDT) | **+0.036685 USDT** |
| Attacker WMNT | funded | +66,895,096,716,978,363 wei (0.0668950967 MNT) | **+0.0668950967 MNT** |
| Vault `getCurrentFees` (net) | 660,337 USDT units / 1.2041117409 MNT | 0 (fees collected by burn) | collected |
| Vault managerBalanceX/Y | pre-cached 186,433,381 / 167.1596387876 MNT | +66,033 USDT units / +0.120411174 MNT (10% perf) | manager fee booked, partially stolen |

USD at DefiLlama Coins API prices (2026-12-21): USDT $0.9992152862, WMNT $0.1933197274. Profit at `mult=1`: **$0.049588**. Actual gas: 689,990 gas × 50.001 gwei = 0.0345 MNT = **$0.006669** → **net $0.042919 after gas**. At `mult=2` (`f=2/3`) observed profit: 48,913 USDT units + 0.0891934477 MNT = **$0.066117**, net after gas ≈ **$0.05945**. The fuzz test runs 1,000 randomized `mult` values in `[1,5]`; every run returned positive profit in the vulnerable tokens.

Capital for `mult=1`: ~10.031104 USDT + 146.848141 MNT ≈ **$38.39**, returned in the same transaction minus negligible rounding. At a 0.05% flash-loan fee ($0.0192), net after flash fee and gas is still **≈$0.0237**; with self-funded capital net is **$0.0429**. Economics are positive even at current tiny fees; no slippage, recipient substitution, or bridging is involved.

## Broader impact / limitations

- The theft is bounded by accrued fees, not principal; once fees are collected, another call yields only new fees. It is repeatable on every pre-fix vault and becomes more valuable as fees accrue.
- The largest current vulnerable accrual is this Mantle vault (~$0.99 gross fees / ~$0.89 net; max theft at `f→1` ≈$0.099). Other live pre-fix vaults have smaller accruals; Arbitrum `0x9e62...` vaults currently report zero pending fees but have a 40% total fee split (2/3-of-net leak) and become profitable whenever fees accrue.
- Any future factory upgrade or vault migration to the post-fix `VaultLib` (post-apply `managerBalance` subtraction / `>=` comparison) removes the bug; factory upgrades are owner/timelock-gated and do not affect already-deployed vaults until each proxy is upgraded.
- Legacy non-VaultLib implementations (`d59c3ba0`, `df364639`, `71537909`, `7b4cb865`, `42f2dbb7`, `4394b04d`, `b9084c75`) are not affected by this specific cached-fee bug; they instead lack user slippage bounds (Salusec audit High, victim-transaction sandwich conditional, not a direct vault drain).
- No unprivileged principal drain was found in GHO, legacy, or fixed implementations.

## Suggested fix

In `burn()` and `_getUnderlyingBalances()`, read/subtract the **post-`_applyPerformanceFee`** `managerBalanceX/Y` (plus `otherBalanceX/Y` where present) after `_withdraw`, and change the strict `>` compare to `>=` when fee balance is zero/exact, matching the upstream post-`de02b78` fix.
