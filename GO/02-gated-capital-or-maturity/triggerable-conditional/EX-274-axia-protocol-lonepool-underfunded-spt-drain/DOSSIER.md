# Axia Protocol — unfunded emission dividend claim drains LonePool principal (Polygon)

- **Protocol:** Axia Protocol (`axia-protocol`, AXIA / AXIAv3)
- **Target:** Wave 37 agent 7 target B — queue rank **1812**, category **Indexes**, track **farm-leverage**
- **Verdict:** **EXTRACTABLE** — confidence **HIGH** (deterministic deployed-code fork PoC; positive net after gas and swap fees; timing gate 73,679 s / ~20.5 h after the pinned block)
- **Chains:** Polygon PoS (`chain_id 137`, primary, pinned block **99814058**, timestamp **1798426619**) and Ethereum (`chain_id 1`, secondary, pinned block **26725982**, timestamp **1798426607**)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_37/work/axia-protocol/fuzz/test/AxiaPolygonExploit.t.sol` (test `test_Polygon_DeployedCode_StagedDrain`) and `.../fuzz/test/AxiaEthereumBacklog.t.sol` (test `test_Ethereum_ZeroValueTransferMintsBacklogTrigRewards`)
  - CI job: `wave 37 / axia-protocol / poc`, run id **52221828544**, artifact `waves/wave_37/work/axia-protocol/ci-artifacts/run-52221828544/audit-ci-w37-axia-protocol-poc/ci-run-poc.log` (2/2 tests passed, command_rc=0)
  - Reproduction: `POLYGON_FORK_RPC=https://polygon.drpc.org ETH_FORK_RPC=https://eth-mainnet.public.blastapi.io forge test -vv` (Foundry 1.11.0 in CI; Solidity 0.8.26)
- **Result JSON:** `research/campaigns/remaining-defi-categories/waves/wave_37/results/axia-protocol.json`

## Affected contracts (verified code at pins; full lineage in `addresses/axia-protocol.json`)

### Polygon PoS (block 99814058)

| Role | Address |
|---|---|
| AXIA emission token (`AXIATOKEN`, `symbol AXIA`, 18 dec) | `0x49690541E3f6E933A9aa3cFFEe6010a7BB5B72d7` |
| `LonePool` (single-asset AXIA staking pool; victim of the drain) | `0x6c43CD84F2199eeF1e7FcF169357b6c7948EfE03` |
| `Distributor` (receives `pool1Amount` from token; 90% SwapPool / 10% LonePool SPT updates) | `0x30128d4955993E8CEf80577F4210D5ccf3556A94` |
| `SwapPool` (AXIA/index pool; 90% of `pool1Amount` SPT) | `0xaBF1daFECc1d8b3949092BAb9DFf8da7d63C69B1` |
| `DevelopmentPool` (receives `pool2Amount` tokens; admin-only distribute) | `0x3F787B52E797Ec1bA91e82fF4e1f1321670ddeCE` |
| `AxiaSwapContract` (holds 476,013.9 AXIA + 24,120.7 bridged AXIAv3) | `0xBC936B2e8Ffce6c0eA6e35406C740dBc93A1fA24` |
| AXIA/WETH Uniswap V2 pair (liquidity exit) | `0xFa447eeC17206c4948cba28a229346AF925C2B07` |
| WETH (Polygon **bridged MaticWETH**, no `deposit()`) | `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` |
| QuickSwap WMATIC/WETH pair (seed capital conversion) | `0xadbF1854e5883eB8aa7BAf50705338739e558E5b` |

Pinned Polygon state:
- `AXIATOKEN.nextDayTime = 1,798,500,298` → **73,679 s (~20.5 h) after pin timestamp 1,798,426,619**; `currentDay=2271`, `currentEpoch=13`, `emission=3,623,513.4263671875 AXIA/day`.
- Admin-adjusted split: `pool1percentage=5500`, `pool2percentage=4000`, `NFTPoolpercentage=500`, `basispercentage=500`, `trigRewardpercentage=20`; so `pool1Amount = 1,889,843.427521806640625 AXIA` per emission. Distributor splits this 90%/10%: `SwapPool` SPT +1,700,859.085, `LonePool` SPT +188,984.343.
- `LonePool.totalFrozen = 202,841.640035010153040134 AXIA`; `LonePool` **actual AXIA balance = 183,444.844432485921014591 AXIA** (already insolvent by 19,396.8 AXIA); `LonePool.infocheck (scaledPayoutPerToken) = 8,360,929,657,776,986,871,043`; `MINIMUM_STAKE=1 AXIA`, `MIN_DIVIDENDS_DUR=64,800 s (18 h)`, `stakingEnabled=true`.
- `AXIATOKEN.lonePool()` points to **Distributor** `0x30128d...`, not to `LonePool`. In `AXIATOKEN._transfer`, the emission branch does `ASP(lonePool).scaledToken(pool1Amount); tokenbalanceOf[lonePool] += pool1Amount;` — the entire `pool1Amount` is credited to **Distributor**. `Distributor.scaledToken` only calls `LonePool.scaledToken(poolAmount)` (increasing LonePool's SPT liability) and emits an event; it transfers **zero AXIA** to `LonePool`. The only outflow from Distributor is `DistributeReward(...)`, gated by `onlyCreator` (deployer EOA `0x5637c1E5Bb45ffA08F8C069D2d4C853e745E62FA`).

### Ethereum (block 26725982; secondary, same root cause on a different balance sheet)

| Role | Address |
|---|---|
| `AXIATOKEN` (AXIAv3, 18 dec) | `0x793786e2dd4Cc492ed366a94B88a3Ff9ba5E7546` |
| `ASP` (LonePool, 5% pool allocation; stakes AXIA) | `0x9dEd3b9d0bd9cc4DE698dcebeBb68b1f0033c0C8` |
| `USP` (SwapPool, 45%; stakes Uniswap LP) | `0xA5130fc368cAAd25450cB5aD1D3718BAB7e558dA` |
| `DSP` (DeFiPool, 25%; stakes BPT) | `0x2b79d8dCbF26c5B690145130006Be06D1324C2b2` |
| `OSP` (OraclePool, 25%; stakes BPT) | `0x152959A2f50D716707fEa4897e72C554272dC584` |
| AXIAv3/WETH Uniswap V2 pair | `0x1e0693f129D05E5857A642245185ee1fca6A5096` |
| Balancer BPools (DeFi / Oracle) | `0x4833e8b56fC8e8A777fcc5e37CB6035c504C9478`, `0xBf11db4E63C72C5dFfDe0F5831D667817c9e9ad5` |

Ethereum state: `AXIATOKEN.nextDayTime = 1,798,068,298` vs pin `1,798,426,607` → **5 backlogged daily emissions**; `currentEpoch=13`, `emission=4,806,562.0605 AXIA/day`; token `emission_Whitelisted` only canonical pools + admin, not attacker. Pool balances: USP 307,173,075 AXIA; DSP 131,159,886; OSP 170,994,840; ASP 33,860,200; token contract 30,281,441; pair 7,032,272 AXIA / 0.0016369 WETH. On Ethereum the emission branch credits the actual canonical pools, so there is no unfunded liability there; however `AXIATOKEN._transfer` pays the 0.2% `TrigReward` (9,132.4679 AXIA/emission) to `_from` on any non-whitelisted transfer, and any zero-value transfer from an empty EOA with `block.timestamp >= nextDayTime` mints that reward for free. The 5-day backlog is consumed by 5 zero-value transfers (test result: **45,662.339575 AXIA** from zero balance; value at market ~$0.015, not economically material by itself, but the same public-mint defect).

## Bug

`AXIATOKEN` distributes each daily emission as follows: `pool1Amount` (55% of post-5%-basis amount) is sent to the configured `lonePool` address, which on Polygon was set to **Distributor**, while `Distributor.scaledToken` credits **SwapPool (90%) and LonePool (10%)** with *future dividend entitlements* (`scaledPayoutPerToken` increase) without transferring any AXIA to them. `LonePool` therefore owes dividends on its entire `totalFrozen` while its only AXIA is the principal users deposited. When a new depositor enters before an emission and remains staked for `MIN_DIVIDENDS_DUR` (18 h), the next emission's SPT increment is shared with them; `LonePool.UnstakeTokens(X)` first calls `TakeDividends()`, which pays `d = floor(X / (F + X) * S_pool)` AXIA out of `LonePool`'s existing balance, then returns principal `X`. Because the emission AXIA never arrived in `LonePool`, each claimed dividend is paid out of pre-existing staker principal. Choosing `X` so `d` approaches the pool's old balance (`X ≈ 200,000 AXIA`, `F = 202,841.64`, `S_pool = 188,984.34`) extracts **93,825.62 AXIA** in one day while leaving existing stakers with only **89,619.22 AXIA** against **202,841.64 AXIA** of recorded `frozen` principal.

The same root cause is a **recurring daily leak**: the pool's `stats` keep accruing `pool1Amount * 10%` each day while no AXIA enters, so `LonePool` will remain claimable against principal repeatedly until its balance is exhausted. On Ethereum the canonical pools receive their emission tokens, so only the zero-value `TrigReward` free-mint defect applies there; the economically material vector is Polygon.

## Exact path and before/after state (Polygon block 99814058)

Timing gate: pinned `block.timestamp = 1,798,426,619 < nextDayTime = 1,798,500,298`; `nextDayTime - pin = 73,679 s = 20 h 27 m 59 s`; `MIN_DIVIDENDS_DUR = 64,800 s = 18 h`. A depositor must stake **at or before `nextDayTime - 18 h = 1,798,435,498`** to be eligible for the first emission at `nextDayTime` (a ~2 h 28 m window from pin; if missed, the same attack recurs at the next daily emission). The attacker must allow `block.timestamp >= nextDayTime` to trigger/emit.

PoC execution (deployed Polygon bytecode, fork at block 99814058; `test_Polygon_DeployedCode_StagedDrain`):
1. Seed attacker contract with **600 POL** (native). `WMATIC.deposit()` → swap all 600 WMATIC → WETH on QuickSwap WMATIC/WETH pair. Result: `initial_weth = 21,396,937,671,664,071 wei (0.0213969 WETH)`.
2. Buy AXIA on the canonical Uniswap V2 pair with all WETH: received **218,850.140453296743776888 AXIA**.
3. Approve `LonePool`; `LonePool.StakeTokens(200,000 AXIA)` at pin timestamp `1,798,426,619`; stash `18,850.1404 AXIA` leftover. Stake succeeds (`stakingEnabled=true`, balance/allowance checks). `LonePool` balance becomes `383,444.844432485921014591 AXIA`; `totalFrozen=402,841.640035`.
4. Time advances naturally (PoC `vm.warp(nextDayTime + 1)`): `block.timestamp = 1,798,500,299` (≥ `nextDayTime` and ≥ `stakeTime + 64,800`).
5. Attacker calls `AXIATOKEN.transfer(attacker, 0)` (no value). `_transfer` takes `TakeDividends(_from)` (attacker has no NFT cards), checks `emission_Whitelisted[attacker] == false`, sees `block.timestamp >= nextDayTime`, runs `emittingAmount` (`emission=3,623,513.426 AXIA`, epoch 13), and:
   - calls `Token`'s configured `lonePool` = Distributor `scaledToken(1,889,843.427521806640625 AXIA)`;
   - `Distributor` credits `SwapPool.scaledToken(1,700,859.085)` and `LonePool.scaledToken(188,984.343)`; **zero AXIA is transferred to LonePool**;
   - `Distributor` receives `1,889,843.4275 AXIA` in `tokenbalanceOf`; attacker receives `TrigReward = 6,884.67551009765625 AXIA`; `nextDayTime` becomes `1,798,586,698`.
6. Attacker calls `LonePool.UnstakeTokens(200,000 AXIA)`. `_unstake` first calls `TakeDividends()`, which computes `d = (scaledPayoutPerToken * 200,000e18 - scaledPayout)/2^64 = 93,825.624747112248199426 AXIA` (since `stakeTime + 64,800 <= now`), transfers `93,825.624747... AXIA` from `LonePool` to attacker, then transfers `200,000 AXIA` principal. `LonePool` AXIA balance drops from `383,444.844432...` to **`89,619.219685373672815165 AXIA`** while `totalFrozen` still records `202,841.640035 AXIA` for the old stakers (100% loss of the 93,825.6 AXIA dividend came from prior principal; existing 202,841.64 AXIA obligations are now backed by 89,619.22 AXIA).
7. Attacker sells all **319,560.440710506648226314 AXIA** (leftover 18,850.1404 + TrigReward 6,884.6755 + principal 200,000 + dividend 93,825.6247) into the same AXIA/WETH pair: `final_weth = 29,319,870,061,855,440 wei (0.0293199 WETH)`.
8. Profit = `final_weth - initial_weth = 7,922,932,390,191,369 wei = 0.00792293 WETH` = **$12.34** at Chainlink ETH/USD `$1,556.94390072` (Ethereum pin feed `0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419`). Polygon gas at pin base fee `250 gwei` × ~2.35M gas ≈ `0.00059 POL` (≈$0.00003); seed capital fully recovered in the final WETH, so net profit ≈ **$12.33**.

Optimization note: the reported PoC uses the tested `X=200,000` AXIA stake and 600 POL seed; no larger-X variant is claimed as tested. The same mechanism is permissionless and can be repeated for subsequent daily emissions while LonePool retains AXIA; each emission credits another 188,984.343 AXIA of unfunded SPT. No admin/governance/privileged call is used.

## Economics summary

| Item | Value |
|---|---:|
| Attacker seed (native POL → WMATIC → WETH) | 600 POL ≈ 0.02140 WETH ≈ $33.3 |
| AXIA bought / staked | 218,850.1405 / 200,000 AXIA |
| Emission-day SPT credit to LonePool | 188,984.343 AXIA (unfunded transfer) |
| Dividend paid from LonePool prior principal | **93,825.6247 AXIA** |
| TrigReward paid by token to attacker | 6,884.6755 AXIA |
| Total AXIA sold into pair | 319,560.4407 AXIA |
| Final WETH | 0.02931987 WETH (~$45.65) |
| Initial WETH (seed) | 0.02139694 WETH (~$33.31) |
| **Net profit** | **0.00792293 WETH ≈ $12.34** |
| Polygon gas (250 gwei, ~2.35M) | ~0.00059 POL (~$0.00003) |
| Capital lockup | 1 deposit transaction at pin, withdrawal after ~20.5 h |
| Repeatability | Recurring daily emission leak; after draining this balance (~183k AXIA) the pool continues to accrue unfunded SPT each day; other pools (SwapPool 90% of `pool1Amount`) are funded only to their tiny 406 AXIA balance and cannot pay large claims, whereas LonePool has the largest existing principal |

The attacker can pre-stake **anyone** can execute at pin; no allowlist/signature/role is required. The only gate is the public time condition `block.timestamp >= nextDayTime` (20.5 h from pin) plus `stakeTime + 18 h <= trigger time`; both are deterministic and satisfied by staking at pin and waiting.

## Secondary: Ethereum zero-value transfer free-mint (same token bug)

At Ethereum pin block 26725982 (`block.timestamp=1798426607`, `nextDayTime=1798068298`, 5 backlogged days), an empty EOA with zero AXIA calls `AXIATOKEN.transfer(self, 0)` five times. Each call enters the non-whitelisted emission branch and credits `balanceOf[_from] += TrigReward` (`9,132.4679 AXIA` initially, 4,806,562.06 emission/day, 0.2% trigger reward) without transferring any token from the sender. Test `test_Ethereum_ZeroValueTransferMintsBacklogTrigRewards` confirms `45,662.3395751953125 AXIA` minted from zero balance over 5 calls; `currentDay` advances 5 days and `nextDayTime` moves to `1,798,586,698`. This repeats once per day for any non-whitelisted address indefinitely. At the pinned ETH price ($3.39e-7/AXIA on the pair) this Ethereum vector is only ~$0.015 per 5 days, so it is not the economically material vector; the reusable bug class is `FARM-01`/`U-07` emission/trigger accounting. It also allows JIT staking into `ASP` (5% pool allocation, 334,643 AXIA frozen) to capture backlogged emissions from existing stakers' tax, but the pool's ETH-side value is dust and not needed for the main verdict.

## Root cause / fix direction

- Do not credit `LonePool` SPT without transferring the matching AXIA. Either:
  1. set `AXIATOKEN.lonePool` to `LonePool` (so the emission branch credits actual pool balance) and have Distributor invoice/transfer the Split allocations atomically, **or**
  2. have `Distributor.scaledToken` transfer the pool's AXIA allocation to the pool (or pull from Distributor inside `TakeDividends`), and only increase SPT when tokens arrive; and
  3. reconcile/socialize the existing 19,396 AXIA deficit before any further emission; freeze `LonePool` deposits/emissions until funded.
- Enforce `MIN_DIVIDENDS_DUR` correctly everywhere; on Ethereum pools `dividendsOf` compares the absolute timestamp `staketime` to the duration `64,800` (`staketime < 64,800` is always false, making the 18h minimum a no-op). Use `block.timestamp - staketime < MIN_DIVIDENDS_DUR`.
- Remove the permissionless trigger reward or pay it only from funded emission budget with a cap; a zero-value token transfer must not mint tokens to the caller.
- Polygon admin can also `DistributeReward` the accumulated Distributor balance (294.4M AXIA) to pools, but that is a privileged action; it does not fix the unfunded SPT accounting for tokens already credited to Distributor and not transferred.

## Risks / caveats

- **Timing gate at the pinned block:** the earliest eligible trigger is `nextDayTime = 1,798,500,298` (20 h 27 m 59 s after pin). The stake must be placed at least 18 h before that trigger: from pin, a ~2 h 28 m window exists for the first emission; if missed, the same attack is available for the next daily emission. Someone else could trigger the emission first; if already staked ≥18 h, the attacker's SPT accrues regardless of who triggers it. If someone else drains LonePool first, the extraction is reduced; this is a permissionless race but the pool has been dormant (no public users since 2022; nextDayTime was in the future at pin, meaning no transfer occurred recently).
- **Capital and market impact:** seed 0.0214 WETH (~$33) is fully recovered from the same pair; the $12.34 net is already after AMM 0.3% swap fees and price impact of both the buy and sell. Larger capital increases absolute profit toward the ~$19.7 pair-liquidity ceiling (the pair's WETH reserve is 0.1417 WETH ≈$220).
- **Polygon WETH is bridged MaticWETH**, not WETH9 (its `deposit()` reverts); the PoC uses WMATIC deposit + QuickSwap WMATIC/WETH pair to source WETH, verified on-chain at pin.
- **Addresses/lineage:** all addresses were verified against deployed code/state at pinned blocks; complete eventual `LonePool`/`SwapPool`/`Distributor`/token/factory lineage is recorded in `addresses/axia-protocol.json`, including 31 Ethereum deployer contracts (deployer `0x5637c1E5Bb45ffA08F8C069D2d4C853e745E62FA`, EIP-7702 delegation to `CaliburEntry` `0x612373d7003d694220f7800eeaf8e3924c0951d3`) and 20 Polygon contracts, two Balancer BPools and two Uniswap pairs. The dependent `AxiaSwapContract` B token (`0xC30DFca702101B12e3E484A4c03Be15Bc58FAB76`, ChainPort-bridged AXIAv3) is unverified/non-public and ChainPort bridge was shut down on 2026-12-01; no unprivileged path to mint B exists.
- **Out of scope external artifact:** ChainPort bridge shutdown and any external bridge; no mainnet broadcasts or private keys used.
