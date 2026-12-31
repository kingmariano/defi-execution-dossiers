# basedbid — old BasedBidHook fee-distribution validation uint16 overflow → cross-pool ERC-6909 fee theft

**Status:** EXTRACTABLE — PoC verified on Ethereum fork at block 26679025 (Foundry test PASS, profit 1,190,545,679,508,163 wei)
**Campaign:** remaining-defi-categories, wave 10, agent 1
**Track:** prediction-launchpad (Launchpad)
**Chain:** Ethereum mainnet (chain id 1), pinned block 26679025
**Bug class:** PRD-05/PRD-11/PRD-16 + U-02/U-03 (validation overflow → over-allocation → cross-pool custody theft)

## Protocol and contracts

basedbid is a permissionless multi-chain launchpad. Its programmable fee hook `BasedBidHook` takes swap fees from pools, keeps them as Uniswap v4 ERC-6909 claims on the PoolManager, and later splits them to admin, liquidity, buyback, reward recipients, and custom wallets.

Relevant deployed contracts on Ethereum:
- Old `BasedBidHook` (verified source on Etherscan): `0xe4544f99e39B0d120366814F9C84a6BeAb2350CC` (1 live pool; holds pending ERC-6909 fee claims; see state below)
- Uniswap v4 PoolManager: `0x000000000004444c5dc75cB358380D2e3dE08A90`
- WETH: `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`
- Diamond (core launchpad): `0x3cb3D9E659653de02D8e3Aecd4963Ba1Ae429682` (not the exploit target; listed for scope)

At pinned block 26679025 the old hook's ERC-6909 claim balance of native currency (id 0) is **1,204,111,561,594,564 wei** (`PoolManager.balanceOf(0xe454..., 0)`), belonging to its existing pool's accrued fees. The hook's admin fee config from `AdminFeeUpdated` logs is maxFeeLimit=0, adminFixedFeeBps=50 (0.5%), adminPercentFeeBps=0, treasury=`0x64de97c78f9285c6853f75607e83436ef9698c85`.

## Bug

The deployed old hook's `BasedBidHookLib.validateAndSetDistribution` (and current-version equivalents in the same source family) validates the fee split by summing 16-bit BPS fields into a **uint16** and performing custom-wallet additions inside an `unchecked` block:

```solidity
uint16 total = _hookFeeDistributionConfig.liquidityFeeBps
             + _hookFeeDistributionConfig.buybackFeeBps
             + _hookFeeDistributionConfig.rewardFeeBps;
for (uint256 i; i < len; ) {
    unchecked { total += _hookFeeDistributionConfig.customWalletBps[i]; ++i; }
}
if (total != BPS) revert IBasedBidHook.InvalidFeeSplit(); // BPS = 10000
```

because the addition wraps at 65,536, a configuration with `rewardFeeBps = 65535` and one custom wallet with `customWalletBps = 10001` (sum 75,536 mod 65,536 = 10,000) passes validation, while `nonLiqBps = 10,000 - liquidityFeeBps = 10,000`. During `distributeFees`, `rewardAmt = amount * rewardFeeBps / nonLiqBps = 6.5535 * amount` is computed and, because `rewardSwapPoolKey` is zero, delivered directly as the non-project token (native ETH wrapped to WETH) to `projectToken.dividendTracker()`—an attacker-controlled contract for a permissionlessly created pool.

The existing hook has no `notDuringDistribution` guard in this old version. The reward callback `distributeRewardDividends(uint256)` runs **before** the custom-wallet loop. The attacker's callback reenters `batchSetPoolFeeAndDistributionConfig` (pool owner = attacker's new pool) and replaces the fee config with a clean `liquidityFeeBps=10000` (zero custom wallets). When the outer distribution resumes it reads `feeCfg.customWalletBps.length == 0`, skips the last-wallet `amount - taken` underflow revert, and finishes. The over-sized `rewardAmt` settles against the hook's **global** ERC-6909 claim balance for native currency (which includes fees accrued by other pools on the same hook), so the attacker drains other pools' accrued fee claims.

A second, simpler over-allocation path exists in the custom-wallet loop only when not reverting; the reward+reentrant-config path is the clean one and was used in the PoC.

## Exploit path

1. Deploy an attacker contract that is both an ERC-20 project token and a dividend tracker; create a Uniswap v4 pool `(native ETH, projectToken)` on the old hook `0xe454...` using `PoolManager.initialize` (caller becomes `poolOwner` in `_afterInitialize`). Dynamic pool fee `0x800000` is required because the old hook calls `updateDynamicLPFee` (dynamic sentinel gives initial LP fee 0).
2. Call `setInitialConfig` (pool owner) to set the project token side; configure a malicious fee distribution via `batchSetPoolFeeAndDistributionConfig` with `liquidityFeeBps=0, buybackFeeBps=0, rewardFeeBps=65535, customWallets=[attacker], customWalletBps=[10001]`, `feeKind=STATIC`, `hookFeeBpsBuy=9900`, `hookFeeBpsSell=9900`, `feeThreshold=type(uint256).max` so no auto-distribution occurs during the swap.
3. Add full-range liquidity directly to the pool through `PoolManager.modifyLiquidity` inside `unlock`, funded by attacker ETH and self-minted project tokens.
4. Swap exact-in native ETH -> project token. Old hook's `takeAllFeesFromInput` charges `totalFee = floor(X*9950/10000)` and mints it as ERC-6909 native claims to the hook; `distributeHookFeeNP` puts `A = totalFee - floor(totalFee*50/9950)` into `pf.totalFeeAmount` and leaves admin claims on the hook.
5. Call `distributeFee(key)` as pool owner. `distributeFees` computes `rewardAmt = floor(A*65535/10000) = ~6.5535A`; `_distributeRewardNP` sees zero `rewardSwapPoolKey`, settles and sends that much native (wrapped to WETH) to `projectToken.dividendTracker()` = attacker, where the attacker callback reenters `batchSetPoolFeeAndDistributionConfig` with a clean config (`liquidityFeeBps=10000`, zero custom wallets) and returns. The outer loop now sees 0 custom wallets, so no underflow and the over-settlement completes.
6. Attacker unwraps WETH and removes liquidity, recovering initial capital apart from the hook fees; net profit is `rewardAmt - totalFee` ≈ 5.55A ≈ the drained old-hook claim balance.

## Before/after state (pinned block 26679025 / attack transaction simulation)

- Before: old hook `PoolManager.balanceOf(hook, 0)` = **1,204,111,561,594,564 wei** native ERC-6909 claims (other pool's fees), old hook pending fees for its own pool unchanged.
- Attacker creates new pool, adds ~1 ETH full-range liquidity, swaps `X = floor(0.18 * 1,204,111,561,594,564) = 216,740,081,087,021 wei` native:
  - `totalFee = 215,656,380,681,585` (99.5% of X); `adminAmount = floor(totalFee*50/9950) = 1,083,700,405,435` (0.5% of X); `A = totalFee - adminAmount = 214,572,680,276,150`.
  - `rewardAmt = floor(A * 65535 / 10000) = 1,406,202,060,189,749 wei`; exact PoC net: attacker ETH+WETH 5,001,190,545,679,508,163 - 5 ETH = **1,190,545,679,508,163 wei** profit (reward ≈ 0.0014062 ETH; 1-wei difference from `rewardAmt - totalFee` is liquidity removal rounding).
- During distribution the hook burns `rewardAmt` of its native ERC-6909 claims; attacker receives `rewardAmt` WETH; after unwrapping WETH and removing all liquidity, attacker native balance delta is **+1,190,545,679,508,163 wei** (5 ETH initial -> 5,001,190,545,679,508,163 ETH+WETH after; exact Foundry log). Hook claim balance before = 1,204,111,561,594,564 wei; after swap+burn ~13,565,882,086,400 wei remains.
- PoC log path: `research/campaigns/remaining-defi-categories/waves/wave_10/work/basedbid/poc/evidence/poc.log`.

## Economics

- Capital needed: full-range liquidity ~1 ETH + swap `X` ≈ 0.000217 ETH; liquidity and swap output are recovered by removing liquidity and unwrapping WETH (self-owned pool; project token is attacker-minted).
- Gross profit = **1,190,545,679,508,163 wei = 0.001190545679508163 ETH** (exact from PASS log).
- Gas at pinned block 26679301 gas price ≈ 0.274 gwei; Foundry test total gas 3,054,046 (deploy exploit + token + run) ≈ 0.0008368 ETH = ~$1.25 at ETH $1,490. Gross profit 0.0011905 ETH ≈ $1.77; **net ≈ +$0.52 after gas** at block gas price (and larger if deployment/attack is packed into fewer bytes or gas price falls). Attack is permissionless and read-only on mainnet fork; no privileged role is required (attacker becomes poolOwner by initializing its own new pool, and `dividendTracker()` is attacker-controlled project token code).

## Risks / notes

- The vulnerable old hook is one generation behind the current hook; the current consolidated hook (`0x558c...` etc) already fixes the uint16 overflow with uint256 checked addition and caps each BPS at 10,000. Other old-hook deployments exist on BSC/Base/Robinhood (`0x80da...`, `0x8e6b...`, `0xea6e...`, `0x4d667...`, `0x2485...`, `0x7358...`); their ERC-6909 balances at pin were tiny/dust, so Ethereum old hook `0xe454...` is the economically meaningful target.
- Exploit requires deploying a contract and creating a new pool on the old hook; no admin/owner role of basedbid is needed. Attacker only needs the hook to be permissionless (it is; anyone can initialize a pool with the hook).
- Do not repeat against live mainnet beyond read-only fork simulation; no mainnet broadcast was sent.

## Reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_10/work/basedbid/poc/test/BasedBidOldHookExploit.t.sol`
Clone forge-std into `poc/lib/forge-std`, then:

```bash
set -a; . [local-workspace]/.env; set +a
cd research/campaigns/remaining-defi-categories/waves/wave_10/work/basedbid/poc
forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26679025 \
  --match-contract BasedBidOldHookExploitTest -vv
```

Executed: **PASS** (`[PASS] test_exploit_old_hook_uint16_overflow()`), gas 3,054,046; logs: initial hook ERC6909 claims (wei) 1204111561594564, swap input (wei) 216740081087021, attacker ETH before 5000000000000000000, attacker ETH+WETH after 5001190545679508163, profit (wei) 1190545679508163; full log at `research/campaigns/remaining-defi-categories/waves/wave_10/work/basedbid/poc/evidence/poc.log`.

