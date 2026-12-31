# Clanker — legacy v4 LP locker H-13 permissionless fee theft (collectRewardsWithoutUnlock)

- **Protocol:** Clanker (clanker.world; Base; v0–v4.1 launchpads + v5 Tax suite)
- **Chain:** Base (chain id 8453)
- **Category / track:** Launchpad / prediction-launchpad
- **Pinned block:** 76,336,074 (Base), timestamp 1,798,457,590
- **Verdict:** EXTRACTABLE / HIGH
- **Bug class:** U-03 public entry authorization / U-09 ordering-shared PositionManager delta / PRD-07 locker fee custody; Guardian Clanker Protocol Review 2026-08-05 H-13 (`collectRewardsWithoutUnlock Lets Fees Stolen`)

## Addresses

| Role | Address | Evidence |
|---|---|---|
| Vulnerable old LP locker v1.0 | `0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496` | Verified `ClankerLpLockerFeeConversion` version "1", code hash `0x49a98b5202a1977a74052a1128c3e01793619d5fe0271bb3bf37276066499e60`, owner `0xEea96d...`, factory `0xE85A...`, feeLocker `0xF362...`, positionManager `0x7C5f...`, poolManager `0x4985...`, allowedDepositor true, 2,235,161 PositionManager LP NFTs |
| Patched LP locker v1.1 | `0xffA37784D619F228D8B379d287a4D7282e500762` | Verified version "1.1", code hash `0xf442a5...`, has hook-only check in `collectRewardsWithoutUnlock` + `currencyDelta(positionManager,currency)` guard in `_bringFeesIntoContract`; 73,905 positions; rejects direct call in PoC |
| v4 Clanker factory | `0xE85A59c628F7d27878ACeB4bf3b35733630083a9` | Verified Clanker v4; `deprecated()=true` at pin; owner `0xEea96...`; creates v4 tokens/pools |
| ClankerFeeLocker | `0xF3622742b1E446D92e45E22923Ef11C2fcD55D68` | Verified; holds recipient fee claims (45.541260453641532910 WETH + 1,728.540334 USDC + 0.470400429903431517 CLANKER at query); allowedDepositors[old locker]==true |
| Uniswap v4 PositionManager | `0x7C5f5A4bBd8fD63184577525326123B519429bDc` | Shared PositionManager (tokenId position owner=old locker; `modifyLiquiditiesWithoutUnlock` exposed while PoolManager unlocked) |
| Uniswap v4 PoolManager | `0x498581fF718922c3f8e6A244956aF099B2652b2b` | ERC-6909/delta accounting; shared PositionManager delta account is netted |
| Victim token / pool | `0xCe16Ef461d88256D2D80DFD31F0D9E7a9fD59213` BUNKER | Old locker `tokenRewards(BUNKER)` positionId **1146603**, numPositions 1, poolKey `(WETH 0x4200..., BUNKER, fee 8388608, tickSpacing 200, hook 0xb429d62f8f3bFFb98CdB9569533eA23bF0Ba28CC)`; rewardBps `[8000,2000]`, feePreferences `[Both=0, Paired=1]` |
| v4 hook for victim pool | `0xb429d62f8f3bFFb98CdB9569533eA23bF0Ba28CC` | Verified ClankerHookStaticFeeV2; beforeSwap calls `_lpLockerFeeClaim` -> old locker `collectRewardsWithoutUnlock(token)` |
| v5 suite (for completeness) | factory `0x572e88D3...`, hook `0x5E320eA...`, FeeEscrow `0x5dd237...`, tokenDeployer `0xc25FfE...`, claimHelper `0xe89645...`, adapter `0xb1C24B...` | All verified on Base Etherscan V2; FeeEscrow holds 8.555764369411650970 ETH ERC-6909 id0 + 1,205.823941 USDC claims at query; claimFor fixed recipient/claimTo own balance; no comparable public sweep found |

## Bug

`ClankerLpLockerFeeConversion` v1.0 at `0x63D2...` (owner `0xEea96...`, allowed depositor of FeeLocker, still holding 2,235,161 LP positions for v4.0 tokens) exposes:

```solidity
function collectRewardsWithoutUnlock(address token) external {
    _collectRewards(token, true);
}
```

with no `msg.sender` restriction. `_collectRewards(token,true)` calls `_bringFeesIntoContract(..., withoutUnlock=true)` which calls `PositionManager.modifyLiquiditiesWithoutUnlock` with `DECREASE_LIQUIDITY(positionId,0,0,0)` + `TAKE_PAIR(currency0,currency1,address(this))` (collect LP fees to locker, then distribute to reward recipients via FeeLocker).

Uniswap v4 PositionManager performs actions against the **shared PositionManager currency-delta account** in PoolManager. The locker only takes its full positive credit for the position; it does not check whether PositionManager already has a pre-existing delta. Therefore an arbitrary caller can:

1. Call `PoolManager.unlock(data)` (any caller can; callback goes to attacker's contract).
2. Inside callback call `PositionManager.modifyLiquiditiesWithoutUnlock(TAKE(currency, attacker, X))` with `X < pendingFee(currency)`; PoolManager `take` transfers X tokens from PoolManager reserves to attacker and records a negative delta `-X` on PositionManager.
3. Call old locker `collectRewardsWithoutUnlock(victimToken)` in the same unlock. `_bringFeesIntoContract` collects the whole position fee `F`: `poolManager.modifyLiquidities` credits PositionManager `+F` (delta now `F-X`), then `TAKE_PAIR` calls `_take(currency, locker, _getFullCredit(currency))` taking only `F-X` to locker (because `_getFullCredit` reads PositionManager's net delta). PositionManager delta returns to 0, unlock settles, recipients receive only `F-X`, and **attacker keeps X**.
4. For both pool currencies the same applies if attacker preloads debt in each below each fee.

The patched v1.1 locker at `0xffA3...` adds `if (msg.sender != address(_tokenRewards[token].poolKey.hooks)) revert Unauthorized();` and `if (currencyDelta(currency0)!=0 || currencyDelta(currency1)!=0) return (0,0);` before unlocked collection; the old Base v4.0 locker remains unpatched while `Clanker` factory `0xE85A...` is `deprecated()=true` (existing positions/fees continue trading/collecting).

## Trigger / path (pinned Base block 76336074, timestamp 1798457590)

1. Victim pool WETH/BUNKER (hook `0xb429...`, poolId `0x22d0...`), old locker position `1146603`, has pending LP fee `F_TOKEN = 4,045,841.541967855326390380 BUNKER` (18-dec base units `4045841541967855326390380`) from prior swap(s). At block 76336074 control `collectRewards` credits recipient0 `0x16C3019F72F800B011b508baCF10Db28EBF91FdF` (80%) `3,236,673.233574284261112304 BUNKER` and recipient1 `0xFC426DFeAe55Dae2f936a592450C9ECEa87A5736` (20% swapped to WETH) `0.000485514695338911 WETH`.
2. Attacker contract calls `PoolManager.unlock(...)`; callback calls `PositionManager.modifyLiquiditiesWithoutUnlock` action `0x0e` (TAKE) `(BUNKER, attacker, 4,000,000e18)` → attacker receives 4,000,000 BUNKER; PositionManager delta `-4,000,000e18`.
3. Same callback calls `oldLocker.collectRewardsWithoutUnlock(BUNKER)`:
   - `_bringFeesIntoContract` collects `+4,045,841.541967855326390380 BUNKER` into PositionManager delta `+45,841.541967855326390380`;
   - `TAKE_PAIR` sends `45,841.541967855326390380 BUNKER` to locker (delta → 0), `_handleFees`: recipient0 gets 80% = `36,673.233574284261112304 BUNKER`, recipient1's 20% = `9,168.308393571065278076 BUNKER` swapped to WETH `0.000005501248017692 WETH`;
   - PositionManager delta zero, unlock succeeds.
4. Attacker keeps 4,000,000e18 BUNKER; recipient credits are reduced by `3,200,000e18 BUNKER` (80% of stolen) + `0.000480013447321219 WETH` (20% conversion loss) compared with control (total recipients receive only residual 45,841.54 BUNKER fees instead of 4,045,841.54).

## Before / after state (pinned block 76336074)

| Item | Control (honest collect) | H-13 attack |
|---|---:|---:|
| Position 1146603 pending BUNKER fee | 4,045,841.541967855326390380 BUNKER | 4,045,841.541967855326390380 (collected) |
| Attacker BUNKER balance | 0 | **4,000,000.000000000000000000 BUNKER** |
| Recipient0 BUNKER FeeLocker credit delta | 3,236,673.233574284261112304 | 36,673.233574284261112304 |
| Recipient1 WETH FeeLocker credit delta | 0.000485514695338911 WETH | 0.000005501248017692 WETH |
| PositionManager currencyDelta after unlock | 0 | 0 |
| FeeLocker remaining residual | 45,841.541967855326390380 BUNKER fee base | same but recipients credited reduced |
| Guard/Locker state | old v1.0 no hook-only/no delta check | old v1.0; patched 0xffA3 rejects direct call |

Control cumulative FeeLocker balances from CI log: recipient0 WETH `4012928032716973`, recipient0 BUNKER `25546034288677878508627363`, recipient1 WETH `768755820936850`; attack: recipient0 WETH `4012928032716973`, recipient0 BUNKER `22346034288677878508627363`, recipient1 WETH `288742373615631`; attacker BUNKER `4000000000000000000000000`; old locker before WETH `218374684252258` wei, BUNKER `9912` wei.

## Economics

- Stolen asset: **4,000,000 BUNKER** (4e24 base units 18 decimals). At the pinned block's recent BUNKER trade price `$377.65641939241846 / 404,583,291.3479786 BUNKER = $9.334e-7/BUNKER`, value **~$3.73**; recipient0 loses 3,200,000 BUNKER (~$2.99) and recipient1 loses 0.000480013447321219 WETH (~$0.74 at ETH $1,537.81158559) total ≈ stolen value. Base L2 gas for ~2M gas transaction at ~0.002–0.01 gwei plus L1 data is well under $0.01, so net positive ≈$3.7+ per extraction.
- Repeatable permissionlessly for any old-locker token with pending LP fee > gas; at query state old locker owns 2,235,161 positions across v4.0 tokens, and hook auto-collects only at start of the next swap, leaving the most recent swap's fees vulnerable to back-running between swaps; no capital lockup beyond gas (open/close PoolManager unlock in one transaction; attacker needs no token inventory because preloaded TAKE is unbacked until fee credit nets it).
- Patched v1.1 `0xffA3...` (73,905 positions) rejects direct call and skips collection with nonzero PositionManager currencyDelta, so no exploit there.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_46/work/clanker/poc/test/ClankerH13Exploit.t.sol` (foundry.toml same dir `poc/`)
- CI: GitHub Actions run **52321843459** via `bash ci/ci_heavy.sh --wave 46 --slug clanker --job poc-h13 --timeout 20 --command 'set -o pipefail; mkdir -p ci-output; cd poc && BASE_RPC=https://mainnet.base.org forge test --match-test "test_attack|test_patched" -vv 2>&1 | tee ../ci-output/h13-poc.log'`
- Result logs: `work/clanker/ci-artifacts/run-52321843459/audit-ci-w46-clanker-poc-h13/ci-run-poc-h13.log` / `ci-output/h13-poc.log`; **2 passed**: `test_attack_steals_pending_locker_fees` (attacker_BUNKER_gain=4000000000000000000000000; control recipient0 BUNKER=25546034288677878508627363 -> attack 22346034288677878508627363; recipient1 WETH 768755820936850 -> 288742373615631) and `test_patched_locker_rejects_direct_call` PASS.
- Reproduce locally: `BASE_RPC=https://mainnet.base.org forge test --match-test test_attack_steals_pending_locker_fees -vv` (pinned fork 76336074; requires archive/latest Base RPC).

## Risks / caveats

- Victim position fee depends on prior swap; value varies and can be 0 at some blocks if a bot/hook collected after last trade. Here pinned block has real pending BUNKER fee from a preceding trade; attacker can also back-run any new swap on old-locker pools before next collection or call on another funded position.
- FeeLocker `claim` is permissionless but pays `feeOwner` only; no other drain found there.
- v5 Tax suite FeeEscrow/TaxDividend/TaxLaunchHook reviewed separately: FeeEscrow only hook can `credit`, `claimFor` pays fixed recipient, `claimTo` only caller's own owed; no comparable unprivileged sweep.
- Deployer tx sender for v4 core contracts not recoverable via free Base explorer API (Etherscan V2 paid/Cloudflare); owner/admin role `0xEea96...` verified on all four v4 core contracts; old locker is verified source `ClankerLpLockerFeeConversion` v1.0, allowedDepositor true, code hash `0x49a98b...`; patched v1.1 separate code hash `0xf442...`.
