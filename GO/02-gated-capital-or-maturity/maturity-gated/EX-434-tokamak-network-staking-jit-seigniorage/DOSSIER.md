# Tokamak Network Staking — stale per-layer coinage rate enables JIT capture of uncommitted seigniorage

**Slug:** `tokamak-network-staking` · **Queue/audit rank:** 3429 · **Wave/agent:** 69/16
**Category / track:** Staking Pool / `staking-restaking` · **DefiLlama id:** 7990
**Verdict:** EXTRACTABLE — confidence **HIGH** (deterministic PoC on deployed state; 1,000-run fuzz positive)
**Chain:** Ethereum mainnet (chain id 1) · **Pinned block:** `26746000` (2026-12-30)

## Summary

Tokamak's `SeigManagerV1_3` selector implementation accrues staking seigniorage into a global `TOT` (`_tot`) balance per layer2, but only updates each layer2's own `RefactorCoinageSnapshot` **factor** when someone calls `updateSeigniorage()` / `updateSeigniorageLayer(layer2)`. Any new WTON deposited into a layer2 before that commit is minted shares at the stale (lower) coinage factor. When `updateSeigniorage` subsequently runs, `_updateSeigniorage` computes `seigs = _tot.balanceOf(layer2) - coinage.totalSupply()` and calls `coinage.setFactor(next/prev)`, which **retroactively distributes all previously uncommitted seigniorage across all current coinage holders — including the just-deposited attacker**. The attacker then requests withdrawal of the inflated balance, waits the 93,046-block withdrawal delay, and receives TON 1:1.

At pinned block 26746000 the `tokamak1` layer2 (`0xf3B17FDB808c7d0Df9ACd24dA34700ce069007DF`) has:

- `coinage.totalSupply()` = **13,054,811.039231234 WTON**
- `TOT.balanceOf(layer2)` = **14,119,567.343886785 WTON**
- uncommitted seigniorage `U` = **1,064,756.304655552 WTON**
- `lastCommitBlock(tokamak1)` = **25,909,662** vs `lastSeigBlock()` = **26,738,772**
- `commissionRates(tokamak1)` = 2.5% positive; operator stake 566,875.34 WTON ≥ `minimumAmount` 1000 WTON; `paused() = false`.

A permissionless atomic transaction — wrap 100,000 TON → 100,000 WTON, `DepositManager.deposit(tokamak1, 100,000 WTON)`, `CandidateProxy(tokamak1).updateSeigniorage()`, `DepositManager.requestWithdrawal(tokamak1, 107,961.515187647374 WTON)` — was executed against actual deployed state at block 26746000 in a Foundry fork. After rolling 93,046 blocks and calling `processRequests(tokamak1, 1, true)`, the attacker receives **107,961.515187647374 TON** for a 100,000 TON deposit:

- **Gross/net profit: 7,961.515187647374 TON (~$1,700.86 at $0.213635/TON)**
- **Attack gas: 992,954 gas (~0.005 ETH at 5 gwei)**; attack is atomic, no flash loan needed.
- **Capital lock:** 93,046 blocks (~12.9 days at 12s blocks): ~7.96% net return per ~13 days on 100,000 TON (~$21.4k).

The same stale-rate condition exists on other layers with uncommitted balances, notably layer2 `0x0F42D1C40b95DF7A1478639918fc358B4aF5298D` with **412,395.651970867 WTON** uncommitted (and smaller amounts on several other layers). Profit scales with deposit `A`: `profit = A/(S+A) × (seigs − operatorSeigs)`, where `S` is the layer's current coinage supply; 1,000 fuzz runs over deposits from 1,000 to 1,000,000 TON all produced positive profit.

## Addresses (pinned block 26746000)

| Role | Address |
|---|---|
| TON token | `0x2be5e8c109e2197D077D13A82dAead6a9b3433C5` |
| WTON (27 decimals, 1:1 wrapper) | `0xc4A11aaf6ea915Ed7Ac194161d2fC9384F15bff2` |
| DepositManagerProxy (holds 27,485,797.494441126 WTON) | `0x0b58ca72b12f01fc05f8f252e226f3e2089bd00e` |
| SeigManagerProxy | `0x0b55a0f463b6defb81c6063973763951712d0e5f` |
| SeigManagerV1_3 selector implementation | `0xce18C6F84F10881eA47A43AF7311A29bb116F628` |
| SeigManagerV1_2 default implementation | `0xb1958719b3af9b4d85d93efc5e317c97cce9abc4` |
| `tokamak1` CandidateProxy (layer2) | `0xf3B17FDB808c7d0Df9ACd24dA34700ce069007DF` |
| `tokamak1` RefactorCoinageSnapshotProxy | `0x02c3e229B25d9331cf91388688e4965590f30070` |
| TOT RefactorCoinageSnapshotProxy | `0x47e264ea9b229368aa90c331D3f4CBe0b4c0f01d` |
| Layer2RegistryProxy | `0x7846c2248a7b4de77e9c2bae7fbb93bfc286837b` |

Proxy routing (read on-chain): `SeigManagerProxy.proxyImplementation(0)=0xb195...`, `proxyImplementation(1)=0xce18...`; selector overrides route `updateSeigniorage()` (`0x764a7856`) and `updateSeigniorageLayer(address)` (`0x1e1f0b60`) to `0xce18...` (V1_3). `DepositManagerProxy` routes `requestWithdrawal(address,uint256)` (`0xda95ebf7`) to `0x74bC3031b9369e6b898e82784106257D4D37Eac5` (`DepositManagerV1_1`), while `deposit`/`processRequests` use default `0x76C01207959DF1242C2824B4445CdE48eb55D2f1`.

## Root cause / code path

1. **Deposit mints at stale coinage factor.** `DepositManager._deposit` (`contracts/stake/managers/DepositManager.sol` impl `0x76c0`, lines 140–160) updates `_accStaked`, `safeTransferFrom` WTON, then calls `ISeigManager.onDeposit(layer2, account, amount)`.
2. `SeigManagerV1_2.onDeposit` (`sources/seigmanager_impl/contracts__stake__managers__SeigManagerV1_2.sol`, lines 419–435) does:
   - `_tot.mint(layer2, amount);` (line 432)
   - `_coinages[layer2].mint(account, amount);` (line 433)
   It never calls `updateSeigniorage` or updates the coinage factor before minting, so new shares are issued at the old factor while `_tot` already carries accrued seigniorage.
3. `SeigManagerV1_3._updateSeigniorage` (`sources/seigmanager_v13/contracts__stake__managers__SeigManagerV1_3.sol`, lines 379–440, selector-routed live):
   - `_increaseTot()` (line 395) updates `_tot` factor for elapsed blocks (`lastSeigBlock` 26,738,772 -> block 26,746,000 span 7,228 blocks at pinned state);
   - `prevTotalSupply = coinage.totalSupply()` (line 400), `nextTotalSupply = _tot.balanceOf(msg.sender)` (line 401);
   - `seigs = nextTotalSupply - prevTotalSupply` (line 409): includes the entire uncommitted historical `U` (1,064,756.304655552 WTON for tokamak1);
   - `_calcSeigsDistribution` (line 413) applies positive commission: `operatorSeigs = seigs × 2.5%`, `nextTotalSupply = prev + seigs − operatorSeigs`;
   - `coinage.setFactor(_calcNewFactor(prevTotalSupply, nextTotalSupply, coinage.factor()))` (line 423): increases the factor for **all** existing coinage holders, including the attacker's newly minted deposit;
   - `coinage.mint(operator, operatorSeigs)` (line 434) and `IWTON(_wton).mint(address(_depositManager), seigs)` (line 438) mint commission and backing.
4. `RefactorCoinageSnapshot` (`sources/refactorcoinage/contracts__stake__tokens__RefactorCoinageSnapshot.sol`): `balanceOf` = stored balance × `factor()` (lines 107–115, 259); `totalSupply` scales all holders by same factor. The coinage is non-transferable; the attacker can only realize the inflated balance through `DepositManager.requestWithdrawal(layer2, balance)`.
5. `DepositManagerV1_1.requestWithdrawal` (selector `0xda95ebf7`) pushes a `WithdrawalRequest` with `withdrawableBlockNumber = block.number + getDelayBlocks(layer2)` (93,046 blocks; global delay 93,046, per-layer delay 0), calls `SeigManager.onWithdraw` which burns the full coinage balance and corresponding `_tot` balance (`SeigManagerV1_2.onWithdraw` lines 439–460).
6. After 93,046 blocks `DepositManager.processRequests(layer2, n, true)` (default impl `0x76c0`, lines 302–307) swaps WTON to TON via `WTON.swapToTONAndTransfer(msg.sender, amount)` (1:1, 27→18 decimal floor `/1e9`) and pays the attacker.

Because WTON `callbackEnabled() == false` at pinned block (and its `seigManager` field is legacy `0x710936...`), WTON transfers do **not** automatically trigger `_increaseTot`/commit; the attacker can bundle deposit + `updateSeigniorage` in one transaction (helper contract), preventing front-running by a third-party commit.

## Trigger sequence (PoC)

Helper `JitAttacker.attack(uint256 tonAmount)` in `waves/wave_69/work/tokamak-network-staking/fuzz/test/JitSeigniorage.t.sol` does all of the following atomically:

1. `TON.approve(WTON, max); WTON.swapFromTON(tonAmount)` → receives `tonAmount * 1e9` raw WTON (100,000 TON → 100,000 WTON); `WTON.approve(DepositManager, max)`.
2. `DepositManager.deposit(tokamak1, wtonAmount)` → `SeigManager.onDeposit` mints 100,000 WTON-worth coinage at stale factor (2.235×10^27) and mints `_tot` balance to layer2.
3. `CandidateProxy(tokamak1).updateSeigniorage()` → `SeigManager.updateSeigniorage()` (selector routed to V1_3 `_updateSeigniorage`):
   - `_increaseTot` accrues 7,228 blocks of global seig (maxSeig 28,337.68 WTON; stakedSeig 6,804.46 + pseig 10,766.61; l2TotalSeigs 0);
   - `seigs = 1,074,176.696199701 WTON` (uncommitted 1,064,756.304655552 + 9,420.391544149 new layer share);
   - `operatorSeigs = 26,854.417404993 WTON` (2.5%); delegator pool `1,047,322.278794708 WTON`;
   - attacker share = `100,000 / (13,054,811.039 + 100,000) × 1,047,322.278794708` = **7,961.515187647374 WTON**; attacker coinage balance becomes **107,961.515187647374 WTON**.
4. `DepositManager.requestWithdrawal(tokamak1, 107,961.515187647374)` → pending request recorded with withdrawable block `block + 93,046`; coinage and `_tot` burned.
5. Advance 93,046 blocks; `DepositManager.processRequests(tokamak1, 1, true)` → TON transferred to helper = **107,961.515187647374 TON**.
6. `netProfitTon = final TON − 100,000 TON = 7,961.515187647374 TON`.

Full structured traces are in the fork run log (`evidence/poc-fuzz-local.log`).

## Before/after state (block 26746000)

| Quantity | Before attack | After deposit+commit (before request) | After 93,046-block claim |
|---|---:|---:|---:|
| tokamak1 coinage `totalSupply` (WTON) | 13,054,811.039231234 | 14,228,987.735430934 | (attacker burned; incumbents remain) |
| TOT `balanceOf(tokamak1)` (WTON) | 14,119,567.343886785 | 14,228,987.735430934 | — |
| uncommitted `U` (WTON) | 1,064,756.304655552 | ~0 (committed) | — |
| attacker coinage balance (WTON) | 0 | 107,961.515187647 | 0 (burned at request) |
| attacker TON (net, after funding) | — | spent 100,000 TON wrapping | **107,961.515187647 TON** |
| total seig committed (`seigs`) | — | 1,074,176.696199701 | 1,074,176.696199701 |
| operator commission (2.5%) | — | 26,854.417404993 | 26,854.417404993 |
| delegator pool distributed | — | 1,047,322.278794708 | 1,047,322.278794708 |
| attacker profit | 0 | 7,961.515187647 WTON (unrealized) | **7,961.515187647 TON realized** |

Pinned-block balance reconciliation (before attack): DepositManager WTON `27,485,797.494441126` = active coinage supply sum `24,959,683.841341298` + pendingUnstaked sum `2,526,113.653099828` (±2 wei rounding). Uncommitted `_tot` seig across all layers `1,478,640.702335262 WTON` is not yet minted to DepositManager (committed via `seigs` on update; SeigManager is WTON minter). At tokamak1 the attacker captures part of that uncommitted liability from incumbents.

## Economics

- **Measured PoC (A = 100,000 TON):** profit **7,961.515187647374 TON**; TON price from DefiLlama mcap `$12,529,941.077979904` / TON totalSupply `58,651,194.5154861` = `$0.213634883/TON`; gross `$1,700.86`. Attack gas `992,954` (~0.005 ETH at 5 gwei, ~$15–$60 depending on ETH price; ~0.0002 ETH at base fee 0.2 gwei); claim gas ~100k; net positive >$1,600.
- **Formula:** `profit = A/(S+A) × seigs × (1 − commission)`, where `S` = layer2 coinage totalSupply before deposit (`13,054,811.039231234 WTON` tokamak1), `commission`=2.5%, and `seigs` = uncommitted `_tot` balance difference after `_increaseTot` (`1,074,176.696 WTON` for this block). For A=1,000,000 TON, profit ≈ 1,000,000/(14,054,811)×seigs×0.975 ≈ 74k TON (scales monotonically); all fuzzed A ∈ [1,000, 1,000,000] TON gave profit >0.
- **Capital/timing gate:** No admin, allowlist, oracle, or flash-loan gate. Requires (1) holding/acquiring TON worth A; (2) locking A through the protocol's **93,046-block (~12.9 day) withdrawal delay**; (3) atomic deposit+commit transaction (helper) to avoid a third-party commit landing first (if a commit occurs before deposit, that layer's uncommitted U resets; other layers with stale balances remain). 100,000 TON (~$21.4k) yields ~7.96% net over ~13 days; capital is returned as TON 1:1 via WTON redemption, no DEX slippage/price risk needed. Gas negligible. Scaling to 1M TON (~$214k) yields approximately $15k–16k net per cycle.
- **Other vulnerable layers at pinned block:** `0x0F42...` U=412,395.652 WTON/S=11,810,572.845; `0x3610...` U=196.773/S=1,587.798; `0xC42c...` U=295.576/S=2,956.263; `0x2B67...` U=545.951/S=29,586.856; `0xbc60...` U=85.119/S=4,578.711; `0xf3CF...` U=76.303/S=4,104.536; `0x44e3...` U=46.984/S=4,855.071; `0x06D3...` U=241.513/S=1,313.430. tokamak1 has the largest absolute U; small layers with high U/S are also economically positive for smaller capital.

## Proof / reproduction

- **PoC source:** `research/campaigns/remaining-defi-categories/waves/wave_69/work/tokamak-network-staking/fuzz/test/JitSeigniorage.t.sol` (`test_exploit_jitSeigniorageCapture_tokamak1`, `testFuzz_jitProfitPositive`).
- **Run command:** `cd research/campaigns/remaining-defi-categories/waves/wave_69/work/tokamak-network-staking/fuzz && FORK_RPC=https://mainnet.gateway.tenderly.co forge test --match-test "test_exploit|testFuzz_jitProfitPositive" --fuzz-runs 1000 -vv`
- **Result (executed 2026-12-30):** 2/2 tests PASS; `testFuzz_jitProfitPositive` 1,000 runs PASS; `test_exploit...` PASS; logs in `work/tokamak-network-staking/evidence/poc-fuzz-local.log`. CI was attempted first via GitHub Actions `ci/ci_heavy.sh` twice (run IDs `52855840058`, `52856237970` both `startup_failure`), then local fallback was executed under `flock /tmp/phase6-heavy-1.lock` (recorded honestly; no heavy processes left).
- **Fork target:** live Ethereum block `26746000`; all calls execute deployed bytecode at listed addresses; no model/reimplementation.
- **Known-positive controls:** not required for a positive finding; fork is deterministic and reproduces exact balances.

## Risks / limitations / fix

- **Risks:** capital lock for ~12.9 days; admin/upgrade governance could pause or migrate in the interim; a third-party commit before the atomic bundle could consume that layer's `U` (use atomic helper; other layers remain). Operator commission 2.5% reduces attacker cut, already included. No price risk if using TON/WTON 1:1 redemption.
- **Minimal fix:** synchronize a layer's coinage factor to current `_tot.balanceOf(layer2)` **before** minting new deposits (call an internal `_updateCoinage(layer2)` / `updateSeigniorage` inside `onDeposit` before `coinage.mint`), or track pending seigniorage separately per holder and snapshot entitlement at deposit (reward-per-share accumulator updated before share changes). Alternatively, disallow deposit and commit ordering by minting deposit at post-commit rate: compute `prevTotalSupply` and factor sync in `onDeposit` so new shares cannot claim historical `_tot` delta.
- **Related legacy/ecosystem notes:** old DepositManager `0x56E4...` holds 612,695.869887154 WTON exactly equal to legacy pending liabilities; because `seigManager=0`, `requestWithdrawal` reverts and only existing pending users can `processRequests`; no unprivileged new claim path. TONVault `0xf68c...` holds 130,532.495 TON with `primary=0x1` (burned) and onlyPrimary withdraw; locked. DAOVault governance treasury; TOS Treasury/StakingV2/DAO Fund/TokenDividendPool and Toki TONPaymaster were screened; no additional unprivileged extraction path found.
