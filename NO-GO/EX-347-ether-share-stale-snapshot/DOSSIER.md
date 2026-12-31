# Ether Share — stale `LaunchpadRewardsDistributor.sync()` snapshot lets a zero-token attacker capture ~99.999% of holder fees

**Slug:** `ether-share` (queue rank 2327, Launchpad, `prediction-launchpad` track)
**Chain:** Robinhood Chain mainnet (chain id 4663), pinned block **148474136**
**Verdict:** EXTRACTABLE — confidence **HIGH**
**CI PoC:** GitHub Actions run [52337517187](https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52337517187) (1/1 test passes at pinned fork)
**Artifact:** `research/campaigns/remaining-defi-categories/waves/wave_47/work/ether-share/ci-artifacts/run-52337517187/audit-ci-w47-ether-share-poc/ci-output/poc.log`

## Protocol

Ether Share is a token launchpad on Robinhood Chain (EVM, chain id 4663). Its contracts are verified and open source at `github.com/jpretak/ether-share-contracts` commit `e28e8b7`; the live deployment has four V4 factory versions (`0xE792…4874` launches 0–2, `0xc759…5cE2`, `0x19a0…066b` FREEZE, `0xE820…B2EF` AURACAT/SleepTOKEN) plus the V1 factory `0xE9b1…8Cf3` and `LaunchpadFactoryV2 0xb278…4d5f`. All contracts were enumerated from deployer `0xB77B80c1C3a13eC37CD2F129750cE762b68cE1F2` (37 direct creations, 38 txs), factory getters and Blockscout/RPC state; see `addresses/ether-share.json` and `waves/wave_47/work/ether-share/discovery/address_inventory_raw.json`.

Every launch creates a token and a holder-rewards distributor. The **old live family** (V4 factories `0xE792…` and `0x19a0…`, plus the V1 launch) uses `LaunchpadRewardsDistributor` (7,666 B runtime): it snapshots holders manually through a public `sync()` and then distributes ETH harvested from holder trading fees in proportion to the snapshotted `registeredBalance[holder]`. The newest `0xE820…` family replaces this with a live-balance `DirectLaunchToken` accounting and is **not** claimed vulnerable.

## Affected deployed contracts (old snapshot family, live at pin)

| Token | Old `LaunchpadRewardsDistributor` | Pool/venue |
|---|---|---|
| GTI `0xd3675170B3C1517c97c6Cea21d82bFf524181d9a` | `0x7aa29c73b44ef3D3f794a9EcD3fe726f2A603468` | Uniswap v4 pool, PoolManager `0x8366a39CC670B4001A1121B8F6A443A643e40951` |
| CARDIP `0x0D2CbEF988Cee1BD5EE6D3e87A04651467181136` | `0x185598B2983772B0F5e677903657AD2efa2D525a` | Uniswap v4 pool (PoC target) |
| GRINCH `0x2e5eEf1B1Cb78CC2c29A1b92586719b5AD00D7E4` | `0x3DdBC1E07875Bf831a2e087963b8E48cA979eC92` | Uniswap v4 pool |
| FREEZE `0x8289756d47bfAd8DFf14A56072b6DEea3A3EAC75` | `0xA6722C7d9a23adB8c98A9D17d24D2f4faF8A8877` | Uniswap v4 pool |
| V1 token `0xAd360a9D3958887A6d235b8086E7152c5ec36Ad8` | `0x492eada6eD8Bc252c30258018174eAD55E0a189C` | V1 bonding curve `0x33Cf7C57328575E3a8a7afB57B29160cfAEB262c` |

Router used by the PoC: `0x712334a3cB7B6BFabf320e04284698Fa1f29DEf5` (V4 router for `0xE792…`); quote asset WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`.

The newer `0xE820…` fixed family (`AURACAT 0x77A4652926d3e1dd769ef747F1BAC6643D7D488a` / distributor `0xc6c1d9e166f3647795e4f0B663E7b6a8bE62f94a`; `SleepTOKEN 0x15BBbfa57f6cB456E06188F763d263C0DD06a39c` / distributor `0xD18f7972bA13D16710d560c9ae56492088AF811d`) uses `DirectLaunchToken` live balances and is not part of this finding.

## Bug

`LaunchpadRewardsDistributor.sync()` snapshots `token.balanceOf(msg.sender)` into `registeredBalance[msg.sender]` and adds the increase to `totalRegisteredSupply()`. It does not verify that tokens were transferred to the caller, does not require a prior balance, and has no transfer hook or post-snapshot reconciliation. `harvest()` later converts accumulated holder-fee tokens held by the distributor to ETH and credits `rewardPerTokenStored` to the **stale registered balances**; `claim()` pays `registeredBalance[msg.sender] / totalRegisteredSupply` of that ETH.

Because Uniswap v4 `PoolManager` is the largest token holder for a launched token (it custodies all pool liquidity), an attacker can transiently hold the pool's entire token balance inside `PoolManager.unlock()` via `take()` accounting, call `sync()` while holding it, and return the exact balance in the same transaction with `sync()` + `transfer()` + `settle()`. The registration is permanent, the attacker ends with **zero tokens**, yet owns nearly the entire reward denominator and captures nearly all future holder fees.

## Path (single transaction, zero capital)

1. Attacker contract calls `PoolManager.unlock(data)`.
2. In `unlockCallback`: `poolManager.take(CARDIP, attacker, pmBalance)` transfers the pool's whole CARDIP balance to the attacker; no tokens are paid for, only a transient v4 delta is recorded.
3. Attacker calls `LaunchpadRewardsDistributor(CARDIP_DIST).sync()`. The distributor reads `balanceOf(attacker) == pmBalance` and permanently records `registeredBalance[attacker] = pmBalance` while `totalRegisteredSupply` roughly increases from ~1,071 tokens to ~99.94M tokens.
4. Attacker repays the pool: `poolManager.sync(CARDIP); IERC20(CARDIP).transfer(poolManager, pmBalance); poolManager.settle()`, clearing the unlock delta. The attacker now holds 0 CARDIP.
5. Any real buyer trades through the router (PoC uses an unrelated victim buying 0.1 ETH of CARDIP), generating holder-fee tokens for the distributor.
6. Attacker (or anyone) calls `harvest(0)` on the distributor; the holder fees are swapped to ETH and credited to the stale snapshot.
7. Attacker calls `claim()` and receives ~99.999% of the harvested ETH.

No admin role, signature, oracle, timing condition, or initial capital is required beyond gas. The step 2–4 accounting borrow is free (no flash-loan fee), and steps 5–7 can be repeated for every future fee-generating trade. The same sequence works for the other old distributors holding v4 pool balances (GTI/GRINCH/FREEZE) and, if the V1 curve holds tokens, the V1 distributor as well.

## Before / after state (pinned block 148474136, CARDIP)

- `pmBalance` (CARDIP held by PoolManager) / borrowed: **`99,942,564,727,111,214,145,199,884`** wei CARDIP (~99.94% of the 100,000,000-token supply).
- `totalRegisteredSupply` before: **`1,071,393,957,370,965,506,474`**.
- Attacker `registeredBalance` after `sync()`: **`99,942,564,727,111,214,145,199,884`**; attacker CARDIP token balance after repayment: **0**.
- `totalRegisteredSupply` after: **`99,943,636,121,068,585,110,706,358`** (delta = borrowed amount); attacker's share of denominator = **99.9989%** (`attackerGain * 10000 / harvested == 9999` bps).
- Victim buy of 0.1 ETH -> **`950,938,045,294,959,672,660,833`** CARDIP.
- `harvest(0)` -> `ethAdded = 984,612,281,618,732` wei ETH; distributor ETH before harvest `209,519,960,339,142` wei, after harvest **`1,194,132,241,957,874`** wei.
- Attacker `claim()` -> **`984,601,666,357,963`** wei ETH; attacker final CARDIP balance 0. The residual `10,615,260,769` wei went pro-rata to the pre-existing ~1,071-token registered holders.
- PoC test gas: **`1,721,881`**.

## Economics

- Attacker upfront capital: **0**; only gas.
- Per 0.1 ETH real trade harvested: attacker captures **0.0009846 ETH** vs gas **~0.0000344 ETH** at the 0.02 gwei base fee observed around the fork (`1,721,881 × 0.02 gwei`), net **~+0.000950 ETH** (~28× gas, ~96.5% of harvested fees). The result is positive at any ETH price. For scale, at $3,000/ETH that is ~$2.95 per 0.1 ETH of fee-generating volume per old pool; the stream continues for every future trade and each of the old live pools has its own distributor. Existing unharvested fees can also be harvested permissionlessly once registered.
- The bottleneck is real trading volume/fee flow on the old pools, not extraction cost; no capital or flash fee is needed. Repeatability across four V4 old pools + the V1 token/distributor multiplies the fee capture.

## PoC

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_47/work/ether-share/poc/test/Exploit.t.sol`
- CI command: forks Robinhood Chain at `pin=148474136` fetched immediately before the fork, runs `forge test --match-test test_attack_old_distributor_phantom_snapshot -vvv`.
- Result: `1 passed; 0 failed` (CI run `52337517187`, log at `ci-artifacts/run-52337517187/audit-ci-w47-ether-share-poc/ci-output/poc.log`). The PoC borrows the exact PoolManager CARDIP balance, asserts `registeredBalance == borrow` and attacker token balance 0, executes a real router buy, harvests, asserts attacker claimed >98% of harvest and attacker token balance remains 0.

## Risks / caveats

- The finding is demonstrated against deployed bytecode on a pinned fork; confidence HIGH. USD upside depends on actual future fees on the old pools and on Robinhood Chain ETH value; the unit economics are already net-positive at the observed gas cost for a single 0.1 ETH trade, and scale is bounded only by fee volume across five old snapshot distributors.
- The new `0xE820…` family (`DirectLaunchToken`/`DirectLaunchRewards`) implements live earning-supply accounting and is excluded from the claim; do not treat it as affected.
- Existing old contracts are standalone (no upgrade/proxy path observed); owner cannot retroactively alter `registeredBalance` except by removing fees/trading or migrating holders. If the old pools are drained/abandoned, or if the distributor's `sync()` is disabled/upgraded to a live-balance implementation, the fee stream disappears (see falsifier).
- No mainnet transactions were broadcast; all work is read-only fork simulation in CI.

## Reproduction

```bash
bash ci/ci_heavy.sh --wave 47 --slug ether-share --job poc --timeout 20 \
  --command 'set -e; RH_RPC="${ROBINHOOD_RPC:-https://rpc.mainnet.chain.robinhood.com}"; PIN=$(cast block-number --rpc-url "$RH_RPC"); echo "pin=$PIN" > ci-output/pin.txt; export RH_RPC PIN_BLOCK=$PIN; cd poc && forge test --match-test test_attack_old_distributor_phantom_snapshot -vvv 2>&1 | tee ../ci-output/poc.log'
```

## Falsifier

Any of: the old `LaunchpadRewardsDistributor` at `0x185598B2983772B0F5e677903657AD2efa2D525a` (or the other old distributors) no longer accepts a `sync()` from an account holding borrowed tokens (reverts or updates balances from an internal live accounting instead of `balanceOf(msg.sender)`), or is upgraded/replaced/migrated to live-balance accounting; the PoolManager no longer holds a borrowable token balance (pool liquidity zero/removed); `harvest()` no longer credits the synced `registeredBalance`/`totalRegisteredSupply` snapshot or holder fees are redirected away from the distributor. Conversely, an on-chain block in which a zero-balance account calls `sync()` while transiently holding the pool's whole token balance and later `claim()`s a dominant share of harvest would confirm exploitation (already reproduced on the pinned fork).
