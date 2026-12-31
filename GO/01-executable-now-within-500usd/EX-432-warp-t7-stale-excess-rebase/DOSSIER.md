# Warp / Earth Test7 — stale `excessReserves` lets public `rebase()` mint 45.84 t7 and drains t7/DAI

- **Protocol:** Warp (DefiLlama `warpbond`, queue rank 3381, Reserve Currency / stablecoins track)
- **Chain:** Polygon (chainId 137), pinned block `99975560` (`2026-12-30 22:14:36 UTC`)
- **Deployer / lineage:** all main Warp and Earth Test7 contracts are direct `CREATE`s from EOA `0x9AfC2B8403145c24145E4b1A3ceFC00ebC16D983` (`2331` txs, `620` creations, `323` runtime code-hash clusters). Main Warp (`WARP 0x3F46a70adB395cddb81FF9bFE3B62aDae1B44816`, Staking `0xA828eB4565819d3A134930CffbFD17f3bEE61F6a`, Treasury `0x64a999BF3405f53074Fe5F89aCB09B5E9b35F5d7`, Distributor `0x0d6914Fa2f7269eE5B63879E52Db010c5C218f2B`) is dead: main distributor recipients all have `rate = 0`. The live extractable deployment is the same deployer's **Earth Test7** family (t7), discovered by the mandatory full lineage sweep.
- **Finding:** Medium-High — permissionless public `rebase()` + stale treasury `excessReserves` mint unbacked t7 rewards to staking; attacker captures them via flash stake and dumps into the t7/DAI Sushi pair.
- **Confidence:** HIGH (deterministic Foundry fork PoC against deployed bytecode/state; 7.71M gas; exact balance deltas).

## Addresses (Polygon, pinned block 99975560)

| Component | Address |
|---|---|
| t7 token proxy (impl `0x60e2dd272ecbdc7c200807840aa69ca0d7257337`) | `0x74F2FdE099061460ead6C04a6b374Cb739D2141e` |
| t7 Treasury proxy (impl `0xd35beccd4e09d3f3a2e228a7f760b6c813b4018f`) | `0x278a9818A31A3ED59005D45ab6b635De46474C0E` |
| t7 Distributor proxy (impl `0x8ffcd9d2546058f18ce4fad30ba9f5e7dc14b32e`) | `0xE9adfB86532fD06f0f522B7f570a4da01f2Bf3d1` |
| t7 staking pool C (planet 2, exploited; impl `0x05cc552f2a2625af2c64cf715f5b5b4f8a17808f`) | `0x196c3dde34a9a692f06387e39381feded86d123a` |
| t7 sWARP C | `0xdE1891303e13e55374870ADd3EbB3c3007524b05` |
| t7 Planets proxy | `0x11066d990140083CD74d1F2B67ca7dfDae28aedB` |
| t7 StarshipControl proxy / impl | `0x8cbb61f23f6deb465ca49097cb5732a9b9505ca3` / `0x05b4a27fb680ca50ddf85c26a4ab327b3aac7529` |
| t7 PartsSeller (buyPart) proxy / impl | `0x67b6f00a3f730e6008ce60deffa873022ab6a8e8` / `0x62c82783fb60c9de94f45a49519d2e1e83ada312` |
| t7 Marketplace proxy / impl (ship 28 listed at 0.25 DAI) | `0xa7349c994b9adb052fFB6aC01E019e95cfBe5309` / `0x0145c92de10c656b0d2c77043f0b6abd9a5c5abd` |
| t7/DAI Sushi pair (reserves before: 16.890980373 t7 / 10.339504370826661345 DAI) | `0x33CE2f3762705CEB9f7d2489a42819F74695A6c1` |
| t7 proxy admin | `0xee06b8cf4caa7cc1423cf4780a19e9122bd6329c` |

Other t7 pools A (`0x3CF1AA14504Ded3C5bEfA80E367c43E6916fceDB`, rate 1750, no planet gate), B (`0xddea2f777c50575202486eb9fa6d2ded5ade9b39`, rate 750, planet 1), D (`0xe1f07068e0495a3f6d664c34f39b293ffd821417`, rate 3000, planet 3) exist; pool C at planet 2 has rate 3000 and only `2.331499014` t7 circulating, making it the best capture target.

## Root cause

- `WarpTreasury.mintRewards(recipient, amount)` only checks `isRewardManager[msg.sender]` and `amount <= excessReserves()`; it does not verify that the treasury actually holds backing assets for the recorded `totalReserves`.
- On t7, `totalReserves = 661,203,850,007` and `t7.totalSupply = 614,972,919,440`, so `excessReserves() = 46,230,930,567` raw t7 (46.230930567 t7). Treasury's actual balances are only `10.17 DAI + 3.24 miMATIC`; the accounting excess is stale/unbacked.
- `WarpStaking.rebase()` (pool `0x196c...`) is **public** and, while `epoch.endTime <= block.timestamp`, calls `sWARP.rebase(...)`, then `IDistributor(distributor).distribute()`, which calls `Treasury.mintRewards(stakingRecipient, nextRewardAt(rate))`. No caller restriction exists on `rebase()`.
- `WarpStaking.stake(amount, recipient)` is gated by `onPlanet(recipient, planetId)` for pool C (planet 2), but that gate is permissionlessly achievable by buying a listed ship, buying/fueling a part, and traveling to planet 2 (1 hour wait). Once on planet 2, attacker stakes t7, triggers repeated public rebases to mint all excess into staking, then unstakes via a fresh helper address whose `stakedAt == 0`, avoiding the 2% early-unstake penalty.

## Exploit path (exact, reproduced on fork)

1. Attacker deploys `Attacker`/`Unstaker`; funds with `1 DAI` (PoC uses a storage write to model attacker capital; only `0.2501 DAI` is required for setup).
2. `t7 Marketplace.buyShip(28)` — listed ship 28 costs `0.25 DAI`; `Attacker` implements `onERC721Received`.
3. `PartsSeller.buyPart(1e14, DAI, 3)` buys a FUEL part (cost `0.0001 DAI`, id 184); `StarshipControl.fuelUp(28,184,1000)`; `Planets.travelTo(2,28)`; wait past arrival time.
4. Call `pair.swap(16e9, 0, Attacker, "0x01")` — flash-borrow `16 t7` from `0x33CE...`.
5. In `uniswapV2Call`:
   - `t7.approve(staking, 16e9); staking.stake(16e9, Attacker)` (works because `onPlanet(Attacker,2)` is now true).
   - Loop `staking.rebase()` until treasury mint capacity is exhausted (first call increments epoch and mints all four recipients; subsequent calls repeatedly distribute minted rewards to sWARP holders; failed final call breaks the loop).
   - `sWARP.transfer(Unstaker)`; `Unstaker.unstake(sBal,false)` — fresh helper avoids `minDuration` penalty and returns t7.
   - Repay Sushi flash swap: `rrepay = ceil(x*1000/997) + 1 = 16,048,144,435` raw t7. Note `t7.transfer()` is untaxed in this implementation (the 5% sell tax is only applied in `transferFrom`); PoC verified actual pair receipt.
6. `sellLeftover()` transfers the remaining `37,833,674,264` raw t7 to the pair and calls `pair.swap(0,out,Attacker,"")` using the Sushi 0.3% constant-product formula, receiving DAI.

## Before / after state (pinned block 99975560; Foundry log)

| Metric | Before | After |
|---|---:|---:|
| t7 `totalSupply` | `614,972,919,440` | `660,812,705,123` (+`45,839,785,683` raw = +45.839785683 t7) |
| t7 Treasury `excessReserves()` | `46,230,930,567` | `391,234,884` (remaining dust) |
| t7 staking pool C t7 balance (after attack, before dump) | `2,526,365,882` | `10,484,332,866` |
| `Attacker` t7 balance after flash callback | `0` (after staking) | `37,833,674,264` (before selling) |
| t7/DAI pair t7 reserve | `16,890,980,373` | `54,772,799,072` |
| t7/DAI pair DAI reserve | `10,339,504,370,826,661,345` | `3,204,251,815,173,687,510` |
| Pair DAI drained | — | `7,135,252,555,652,973,835` wei = `7.135252555652973835 DAI` |
| Attacker DAI | `1,000,000,000,000,000,000` | `7,885,152,555,652,973,835` |
| **Attacker net DAI profit** (after 0.2501 DAI ship+fuel) | — | **`6,885,152,555,652,973,835` wei = `6.885152555652973835 DAI`** |

Gas: `7,708,293` gas. At pinned-block Polygon base fee `250 gwei` (`250,000,000,000` wei) gas cost is `1.92707325 POL`; at POL `$0.057349` (DefiLlama coins at 2026-12-30 22:47 UTC) ≈ **$0.1105**, so net ≈ **$6.775**; adding a typical 25–30 gwei priority fee still leaves >$6.74 net. Profit is economically positive even at several times observed gas price.

## Economics

- Capital required: `0.2501 DAI` setup (ship 0.25 + fuel 0.0001) plus gas; no flash-loan fee beyond the 0.3% Sushi pair fee already in repayment.
- Gross extraction comes from the t7/DAI pair (`7.1353 DAI` drained); the attacker keeps `6.8852 DAI` net after setup. Pair retains `54.7728 t7` and `3.2043 DAI` (LP holders lose the DAI side).
- Repeatability: one-shot per t7 treasury because `excessReserves()` is exhausted to `391,234,884` raw t7; attacker could repeat only if the excess is replenished or another t7-family treasury has stale excess. Other test treasuries discovered (`0x867537` etc.) have `excessReserves` underflow or owner/role-gated exits.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_68/work/warp/fuzz/test/WarpExploit.t.sol`
- Command (Polygon archive RPC, block pinned):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_68/work/warp/fuzz
  forge test --fork-url https://polygon.drpc.org --fork-block-number 99975560 -vv
  ```
- Result: `1 passed` (`test_exploit`, gas 7,708,293); log saved at `.../work/warp/evidence/poc-foundry.log`.
- Known controls/falsifier: a non-whitelisted ship + planet requirement blocks direct pool C staking (without planet 2, `stake` reverts `Stake: You are not docked on this planet`); buying ship 28 and traveling makes it reachable. If t7 Treasury `excessReserves()` were 0 / distributor rate 0, or pool C paused/planet gate changed, the exploit would not fire. Main Warp protocol has rate 0 => no main-WARP version of the bug.

## Risks / caveats

- Exploit depends on the t7 test deployment, a sibling family created by the Warp deployer, not on the DefiLlama-listed main WARP token; DefiLlama `warpbond` adapter references only main WARP/Treasury/LP and omits t7. This is documented as a lineage-sweep finding.
- The listed t7 ship market and parts inventory are finite (4 ships, 31 ships total); the 1-hour travel wait and ship ownership are real on-chain gates, not model assumptions.
- `vm.store` in the token harness models attacker starting capital (1 DAI); setup itself only spends 0.2501 DAI of real DAI transferred to ship seller/treasury Safe.
- Admin/owner paths (deployer EOA `0x9AfC...`, t7 proxy admin `0xee06...`, Safe `0xd65f...`) are not used; extraction is fully unprivileged.
