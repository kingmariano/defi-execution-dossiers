# BaseStonk — HolderRewards fillBasket V2 raw-balance spot manipulation drains reward WETH

**Slug:** `basestonk` (queue rank 2272, Launchpad, prediction-launchpad track)  
**Chain:** Base mainnet (chain id 8453), pinned block **76390000** (hash `0x3b92514524e896c21dba3c0f6a1eae467de80a1780808d584c2789b957874e2c`, timestamp 1798468375). Protocol also live on Robinhood Chain 4663 and Arc 5042; exploit is Base-local.  
**Verdict:** EXTRACTABLE — confidence HIGH  
**CI PoC:** GitHub Actions run [52337595951](https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52337595951) (deterministic PoC + 1,000 fuzz runs, all pass)

## Protocol

BaseStonk is a multi-chain token launchpad (Base 8453, Robinhood Chain 4663, Arc 5042) using Uniswap v4 launch pools with `AdvancedFeeHookV6` fee hooks, per-launch `AdvancedLaunchToken` ERC-20s, and `HolderRewards` distributor contracts (generations V2–V7) that stream trading fees to token holders. Basket-enabled `HolderRewards` instances accept alternative reward assets through a permissionless `fillBasket(slot, pairOut, ...)` function and pay the caller the launch/pair reward token in exchange for the slot token at a computed USD floor. On Base, 958 `HolderRewards` distributors and 51 basket vaults were enumerated via the BaseStonk API and scanned on-chain; the deployed V6 `HolderRewards` for **FOMOO** (`0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA`) is a live descendant of the retired V6 factory `0x029c3CC99eCBA10Fc1616773be37FF86ffe5C395` and still holds a fillable WETH basket slot.

## Addresses (all verified on Base RPC at pinned block unless noted)

- **FOMOO HolderRewards (exploit target, V6 `HolderRewards`):** `0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA` — runtime 24,562 B, codehash `0xb46bbf7dd8e67bac...`; immutable `rewardToken` = WETH `0x4200000000000000000000000000000000000006`; launch token `0x0B740AD20DB64143Bcc21998c434e2bB1b1f7222` (FOMOO); `basket.length=1`; slot 0 token = MIGGLES `0xB1a03EdA10342529bBF8EB700a06C60441fEf25d`, weight 10000, `convertHopCount(0)=1`; `fillableFor(0)=195090901688071` wei WETH equal to contract WETH balance.
- **Selected convert pool (`convertHops[0]`):** Uniswap V2 pair `0x17A3Ad8c74c4947005aFEDa9965305ae2EB2518a` (token0 WETH, token1 MIGGLES), reserves at pin: WETH `86562491121453356737` wei, MIGGLES `115127193257754252816287346` wei.
- **`ConvertPricing` linked library:** `0x0d4d35f12c39c61308b550360124a4e94598e516` (15,997 B); **`ConvertVenues`:** `0xaaae76f31a3358320f21736f3b94fb4618cd4f86`; **`BasketControl`:** `0xb65a995e5d1cd7d0d3412c13c57c77c473cde333`.
- **`RoutedQuoteGate` (V6/V7):** `0x27538A4F1E3f7BF9d6Fa4A56d7156c67Dc843176` (creator `0x1Be69223CA8feF61b0D0F7AE05904bb47cda1681`; `minHopLiquidityUsd=0`, `twapWindow=60`, `atomicGuard=true`; `curatedPools` `0x283e15463fF4E6390892402c02cA9ec744be9bf4`).
- **Deployer lineage (Base):** core deployer `0x9372Dd5b6847B284325Ec5F3d4Ed1445f106ad82` (5,536 txs; creator of V7 launcher `0x4BC0...`, V6/V5/V4/V3/V2/B20 launchers, `HolderRewardsFactoryV7` `0x08355...`, retired rewards factory V6 `0x029c3...`, LaunchControl, SwapRouter, BasketVaultV2, PairOracleRegistry); admin/operator `0x1Be69223CA8feF61b0D0F7AE05904bb47cda1681` (creator of RoutedQuoteGate, CuratedRoutes, V5 launcher/gate); deterministic CREATE2 deployer `0x4e59b44847b379578588920cA78FbF26c0B4956C` (hooks/libraries). Full 70-deployment multi-chain address set and lineage in `research/campaigns/remaining-defi-categories/addresses/basestonk.json`.

## Bug

`HolderRewards.fillBasket` (`AdvancedLauncherV6/hooks__HolderRewards.sol:616`) has no access control and computes the required input of slot token `s.token` as:

```solidity
uint256 required = _floorFor(s, slot, pairOut, FILL_SPREAD_BPS, false);
...
SafeERC20.safeTransferFrom(IERC20(s.token), msg.sender, address(this), required);
```

`_floorFor` calls `ConvertPricing.payoutFloor` (`libraries__ConvertPricing.sol:457`). `payoutFloor` first reads gate TWAP quotes for the pair token and payout token, but then **overrides** `usdPayout` whenever the slot has a convert route:

```solidity
if (p.payoutToken != p.dollar && hops.length > 0) {
    uint256 market = marketUsdPerAsset(
        hops, bridgeRoute, p.gate, p.poolManager, p.rewardToken, p.payoutToken, usdPair
    );
    if (market == 0) revert NothingToFill();
    usdPayout = market;
}
```

`marketUsdPerAsset` calls `impliedUsdPerAsset` on the last hop of the stored convert route (`ConvertPricing.sol:358`). For the stored 1-hop WETH→MIGGLES Uniswap V2 route, both `_spotSqrt` probes (`0x3850c7bd` and `0x97ce1c51`) revert on the V2 pair, so the function falls back to:

```solidity
uint256 quoteBal = IERC20(quoteTok).balanceOf(pool);
uint256 assetBal = IERC20(assetTok).balanceOf(pool);
return FullMath.mulDiv(usdPerPair, quoteWhole, assetWhole);
```

That reads **raw token balances**, not `getReserves()`. Directly transferring WETH to the V2 pair raises `quoteBal` immediately without updating reserves. Because the pair is a normal Uniswap V2 pair, anyone can call `pair.skim(to)` afterward to withdraw `balanceOf(pair) - reserve` — recovering the donation in the same transaction. The inflated WETH/MIGGLES balance ratio makes MIGGLES appear far more expensive in USD, so `payoutFloor` requires far less MIGGLES for the same `pairOut` of WETH. The RoutedQuoteGate TWAP/checkpoint protections do not cover this override: the V2 pool is never passed through `gate.usdPerPair`, and `fillBasket` uses `creditVenueFee=false` with only a 50 bps spread.

## Path (single atomic attacker sequence)

1. Attacker wraps WETH and buys 30 MIGGLES on V2 pair `0x17A3...` for `22624450445394` wei WETH (ordinary `swap`, updates reserves).
2. Attacker calls `MIGGLES.approve(FOMOO_REWARDS, type(uint256).max)`.
3. Attacker transfers `2000 ether` WETH directly to pair `0x17A3...` (reserves unchanged; actual WETH balance now `2086.5625...` vs reserve `86.5625...`).
4. Attacker calls `FOMOO_REWARDS.fillBasket(0, 195090901688071, [], [], address(0), address(0))` (selector `0xfd8ef1e3`). The manipulated `impliedUsdPerAsset` quotes MIGGLES ~24.1x too high; the contract pulls only `10710419951991329250` wei MIGGLES (10.71 MIGGLES instead of ~258.17 at fair value) and transfers `195090901688071` wei WETH to the attacker.
5. Attacker calls `pair.skim(attacker)`, receiving back the full `2000 ether` WETH donation because the pair's reserves never included it.
6. Attacker unwraps WETH; net ETH/WETH profit is `172466451242677` wei plus leftover `19289580048008670750` wei MIGGLES.

## Before / after state (pinned block 76390000)

| Item | Before | After |
|---|---:|---:|
| FOMOO HolderRewards WETH balance | 195,090,901,688,071 wei | 0 wei |
| FOMOO basket slot0 MIGGLES reserve | 0 wei | 10,710,419,951,991,329,250 wei |
| V2 pair reserves WETH / MIGGLES | 86,562,491,121,453,356,737 / 115,127,193.257754252816287346e18 wei | unchanged by fillBasket; `skim` removes excess 2000 WETH |
| Attacker WETH after skim (net) | — | +172,466,451,242,677 wei WETH (`payout 195,090,901,688,071 - buy cost 22,624,450,445,394`) |
| Attacker leftover MIGGLES | 0 | 19,289,580,048,008,670,750 wei |

(Exact PoC logs: `fillable_raw=195090901688071`, `mig_out_bought=30000000000000000000`, `mig_required=10710419951991329250`, `mig_left=19289580048008670750`, `amountIn_weth=22624450445394`, `payout_weth=195090901688071`, `weth_profit=172466451242677`.)

## Economics

- Fair value: `195090901688071` wei WETH = 0.000195090901688071 WETH; at pin WETH ≈ $1,538.71 (BaseStonk API price) payout ≈ **$0.30019**.
- Manipulated cost: 30 MIGGLES bought for `22624450445394` wei WETH ≈ **$0.03481**; leftover 19.28958 MIGGLES at implied pin price ≈ **$0.02232**.
- **Net ≈ $0.2877** (`0.26538 WETH` net + `0.02232` leftover MIGGLES), before gas. PoC gas: ~902,557–902,693 gas; Base L2 gas + L1 data fee is well below $0.26 (typically cents or less).
- Capital: 2,000 WETH donation + ~0.0000226 WETH MIGGLES purchase. The 2,000 WETH is returned atomically by `pair.skim`; no capital lockup and no flash loan required if attacker has the capital. A smaller donation works too: 1,000–4,000 WETH range was fuzzed 1,000 runs, all profitable.
- Scope: other fillable basket slots are much smaller or blocked: TOOTSIEROLL reward ≈ $0.173 (convert route hops=0), JESSE ≈ $0.576 (only fillable slot token is unissued COINc with totalSupply 0/hops=0), COBIECAP ≈ $41 (slots are COINc/TSLAc; no pricing route/liquidity; COINc totalSupply 0). FOMOO is the largest demonstrated reachable value.

## PoC

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_46/work/basestonk/fuzz/test/BasketSpotOraclePoC.t.sol` (forked at Base block 76390000 via `vm.createSelectFork`; uses deployed contracts and `pair.skim`; no model substitution).
- Tests: `test_fillBasket_spot_price_donation_profit()` (deterministic 2000 WETH donation) and `testFuzz_spot_donation_profit(uint256)` (1,000 runs over donations 1000–4000 WETH).
- CI evidence: `work/basestonk/ci-artifacts/run-52337595951/audit-ci-w46-basestonk-fuzz/ci-run-fuzz.log` — 2/2 tests pass, `testFuzz_spot_donation_profit` runs: 1000.

## Risks / caveats

- Basket WETH rewards are finite; after the slot is filled (`pairRetired` reaches allowance / WETH balance 0), this specific target is exhausted. The loss falls on FOMOO reward holders (the contract's WETH balance is drained).
- Donation requires upfront WETH capital; it is returned in the same transaction via `skim` so the only economic cost is gas and MIGGLES purchase cost. The WETH transfer to the pair is not revertible if `fillBasket` fails, but an attacker contract can batch atomically and simulate first.
- The V2 pair selected by `convertHops` is protocol-stored at launch/refresh; if someone calls `refreshConvertPath(0)` before the exploit and the route changes to a pool whose spot read cannot be manipulated this way, the specific route may change. At the pinned block the stored route is the V2 pair and `fillBasket` does not call `refreshConvertPath`.
- V7 tokens add an uncapped `debit()` and V7 HolderRewards has `_resync`; this dossier concerns the live V6 `HolderRewards` contract and the shared `ConvertPricing` library used by V5/V6/V7. Secondary starved-ping/phantom-share issues in V2–V6 tokens (low-gas transfer keeps sender shares on maxWallet-disabled tokens such as MIGGLES) were observed in local tests but are not the claimed extraction; no current unsynced reward balance >$0.77 was found across 958 Base distributors.

## Reproduction

```bash
# CI (from workspace root):
bash ci/ci_heavy.sh --wave 46 --slug basestonk --job fuzz --timeout 25 --command 'bash run_ci.sh'
# local:
cd research/campaigns/remaining-defi-categories/waves/wave_46/work/basestonk/fuzz
forge test --match-test 'test_fillBasket_spot_price_donation_profit|testFuzz_spot_donation_profit' --fuzz-runs 1000 -vv
```
