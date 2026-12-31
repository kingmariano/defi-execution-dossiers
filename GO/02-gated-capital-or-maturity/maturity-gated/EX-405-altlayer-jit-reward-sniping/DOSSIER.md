# AltLayer — JIT deposit/redeem captures accrued ALT staking rewards from reALT vault (`ERC4626Vault` / `StakedALT`)

**Status:** EXTRACTABLE (dossier only; no EX number assigned — parent assigns campaign EX IDs from EX-01)
**Target:** `altlayer` (AltLayer, queue rank 2609, wave 53, agent 6)
**Primary track:** `services-tools` (Developer Tools / staking infrastructure)
**Chain / pinned block:** Ethereum mainnet (chain id 1), block **26734000** (timestamp **1798523507**)
**Verdict:** **EXTRACTABLE — confidence MEDIUM** (deterministic deployed-code fork PoC; own-capital / existing-stALT-holder gate with 21-day stALT exit cooldown)

## 1. Summary

AltLayer's staking system has two live layers on Ethereum mainnet:

- `StakedALT` proxy `0xb6D149C8DdA37aAAa2F8AD0934f2e5682C35890B` (`stALT` ERC-1155; implementation `0xEdbAee53B410D2c59F1B73144E8D500e94B496a0`) — stakers stake ALT, accrue ALT rewards from distribution `1` (0.7927 ALT/s, reward vault Gnosis Safe `0xCbccFeB938e95edd9863a02Ece087033D68042a0`) and must cooldown 21 days (`cooldownSeconds = 1,814,400`) before unstaking to ALT.
- `ERC4626Vault` proxy `0xF96798F49936EfB1a56F99Ceae924b6B8359afFb` (`reALT` ERC-20, "Restaked ALT"; implementation `0x05e72049fc2f5a9212070be3672ee3492845d269`, owner Safe `0xAd9A9c2EbEa3401d9A0e588bBc05455dd9F37570`) — an ERC-4626-style vault whose `asset()` is the `StakedALT` ERC-1155 and whose `totalAssets()` is `erc1155StakedALT.balanceOf(address(this), erc1155TokenID)` (stALT balance of the vault). Its `stake()`, `claim(uint16)`, `deposit()`, `mint()`, `withdraw()`, `redeem()` are permissionless.

The vault's `totalAssets()` **does not include the stALT rewards that `StakedALT` has already accrued but not yet claimed** by the vault address. `ERC4626Vault.claim(1)` calls `StakedALT.claimRewards(1, vault, operator, max)` which pays all accrued ALT to the vault, and `ERC4626Vault.stake()` then stakes that ALT through `StakedALT.stake(thisVault, operator, balance)`, minting stALT to the vault and raising `totalAssets()` for whoever holds reALT shares at that moment.

Because reALT share minting uses the pre-harvest `totalAssets()` and `StakedALT`'s accrued reward balance is not checkpointed into the vault's share price, an unprivileged actor can:

1. Acquire stALT (publicly, by staking ALT through `StakedALT.stake(attacker, operator, amount)`), and hold it outside the reALT vault.
2. Deposit that stALT into the reALT vault (`ERC4626Vault.deposit(D, attacker)`), receiving reALT shares at the stale pre-reward share price.
3. Call the permissionless `ERC4626Vault.claim(1)` and `ERC4626Vault.stake()` so the vault's already-accrued ALT rewards are claimed and compounded into stALT held by the vault — increasing `totalAssets()`.
4. Call `ERC4626Vault.redeem(shares, attacker, attacker)`, receiving back their deposited stALT **plus a pro-rata share of rewards that accrued before they deposited**, at the expense of pre-existing reALT holders.

This is the same permissionless JIT reward-capture class accepted for this campaign in `EX-47-flock-manager-jit-reward-capture` / `EX-42-arrowfarm-jit-fee-capture` / `EX-114-astro-deposit-fee-jit` (late depositor captures accrued value because the share price excludes pending rewards).

## 2. Addresses and lineage (verified at block 26734000)

| Contract | Address | Evidence / notes |
|---|---|---|
| `AltLayerToken` (ALT) | `0x8457CA5040ad67fdebbCC8EdCE889A335Bc0fbFB` | Sourcify exact_match `src/AltLayerToken.sol`, 4,948 B; owner ALT_TREASURY Safe; cap 1e28; totalSupply == cap; paused false. |
| `StakedALT` proxy (`stALT`) | `0xb6D149C8DdA37aAAa2F8AD0934f2e5682C35890B` | TransparentUpgradeableProxy (1,159 B), impl `0xEdbAee53...`; owner Safe `0xAd9A9c2E...`; admin `0xAa34B20d...` owned by ProxyAdmin `0x8d254438...` owned by Safe. |
| `StakedALT` implementation | `0xEdbAee53B410D2c59F1B73144E8D500e94B496a0` | Sourcify exact_match `src/StakedALT.sol:StakedALT`, 24,100 B; `_disableInitializers` constructor. |
| `ERC4626Vault` proxy (`reALT`) | `0xF96798F49936EfB1a56F99Ceae924b6B8359afFb` | TransparentUpgradeableProxy (1,159 B), impl `0x05e72049...`; owner Safe `0xAd9A9c2E...`; admin `0x90f3068f...` owned by ProxyAdmin `0x8d254438...` owned by Safe. |
| `ERC4626Vault` implementation | `0x05e72049fc2f5a9212070be3672ee3492845d269` | Sourcify exact_match `src/ERC4626Vault.sol:ERC4626Vault`, 9,368 B. |
| Legacy generations | `0xF4662d...` (stALT early proxy), `0x81DBc5...` (legacy reALT proxy), `0x8B0457...` (legacy Xterio proxy) | All live code but empty (`totalStakedAmount=0`, `totalSupply=0`, `totalAssets=0`, ALT balance 0, ETH 0); verified in `AltLayerSurfaceTest.test_legacyEmptyDeployments`. |
| Xterio vault proxy | `0xD3f52ad671d38663FB813a26c4B42C75Ea6ec34e` | StakedALT same `StakedMultiToken` source (`StakedALTXterioVault`, impl `0x78d16026...`), totalStaked 2,309,287.357 ALT, `totalDistributions=0` (no rewards), owner Safe; not the bug path. |
| Airdrop managers | ETH `0xC9b2A7Cc...`, Base `0x3244dBc4...` | Verified `AirdropManager` impls; all airdrops ended before pin; not value-bearing now. |
| AVS service managers | `0x6026b61b...`, `0xd50e0931...`, `0x1F2c2964...`, `0xb3AcAF09...` | Verified `MachServiceManager` impls for Xterio/DODOchain/Cyber/GM; owners Safe/EOAs, alertConfirmer/whitelister role-gated, no user funds held; no unprivileged path. |

Deployer lineage: all core contracts were deployed by EOAs `0xca499ace...` (early + current StakedALT), `0x03bebd05...` (reALT impl/proxies), `0xe7469ac...` (Xterio vault), `0x8c0a00a...` (AirdropManager), and four AVS deployer EOAs; 94 EOA creations plus internal OZ v5 ProxyAdmins and Safe factory multisigs are enumerated and clustered in `research/campaigns/remaining-defi-categories/addresses/altlayer.json` (`lineage.runtime_code_hash_clusters`, 27 source/size clusters; 111 deployment rows incl. admins/Safes/Base airdrop).

### Pinned state (block 26734000, timestamp 1798523507)

- `StakedALT`: `totalStakedAmount = 120,813,494.562042040316535011` ALT; `totalCooldownAmount = 10,047,390.105120629417738056`; `totalFrozenAmount = 0`; `totalVotingStake = 110,766,104.456921410898796955`; owner Safe `0xAd9A...`; paused false; one operator `0x639067741509cD8705be8FCe130C0B31Daa62837` (operator Safe, 2/3 threshold, not frozen, fee bps 0).
- `distributions(1)` = `(emissionPerSecond=792,700,000,000,000,000, rewardToken=ALT, rewardVault=0xCbccFeB9..., startTime=1711526400, endTime=1814342400, index=459,879,128,031,584,681, updateTimestamp=1798512011)`.
- `StakedALT.getAccruedRewards(1, reALT, operator)` = `55,385.434014568069904687 ALT`; `StakedALT.rewardBalance(1, operator, reALT)` = `8.289446332727566912 ALT`; total claimable accrued for the vault = **55,393.723460900797471599 ALT**.
- `ERC4626Vault`: `totalAssets = 96,574,828.928020157897046897 stALT`; `totalSupply = 67,730,255.507277018550217145 reALT`; `asset() = 0xb6D149...`; `erc1155StakedALT = 0xb6D149...`; `erc1155TokenID = 568410405686318743940487286198766186786980243511 = uint160(operator 0x6390...)`; `altToken = ALT`; `owner = Safe 0xAd9A...`; `totalRewardPools = 4`.
- ALT reward-vault Safe `0xCbccFeB9...` holds `16,947,233.005879618937458136 ALT`; allowance to StakedALT permits claims (verified by fork claim+stake test). ALT price at pin snapshot: `$0.0037469355015611475` (DefiLlama coins, timestamp 1798534368); ETH `$1,558.93`; gas price ~0.154 gwei.

## 3. Bug and path

`ERC4626Vault` accounting (exact source verified at `work/altlayer/src/realt_impl_05e7/src__ERC4626Vault.sol`):

```solidity
function totalAssets() public view virtual returns (uint256) {
    return erc1155StakedALT.balanceOf(address(this), erc1155TokenID); // stALT only; pending ALT rewards excluded
}
function deposit(uint256 assets, address receiver) public virtual returns (uint256) {
    uint256 shares = previewDeposit(assets); // uses totalAssets() before any harvest
    _deposit(_msgSender(), receiver, assets, shares);
}
function claim(uint16 distributionId) public {
    stk.claimRewards(distributionId, address(this), operator, type(uint256).max); // sends accrued ALT to vault
}
function stake() public {
    uint256 balance = altToken.balanceOf(address(this));
    altToken.approve(address(stk), balance);
    stk.stake(address(this), operator, balance); // converts claimed ALT -> stALT, raises totalAssets
}
function _deposit(address caller, address receiver, uint256 assets, uint256 shares) internal virtual {
    erc1155StakedALT.safeTransferFrom(caller, address(this), erc1155TokenID, assets, "");
    _mint(receiver, shares);
}
```

The share price at deposit is `(totalAssets()+1)/(totalSupply()+1)`, where `totalAssets()` is only stALT. The vault's already-accrued ALT (55,393.72 ALT at pin) is **not** in `totalAssets()` until a public caller invokes `claim(1)` + `stake()`. A new depositor receives shares at the stale price, then shares in the subsequent `totalAssets()` increase; the pre-existing reALT holders receive less than 100% of the rewards that accrued while they held.

### Attacker sequence (unprivileged EOA/contract, no role, own capital)

1. Obtain `D` stALT by `ALT.approve(STAKED, D); StakedALT.stake(attacker, operator, D)` (staking ALT is permissionless; `stakingStartTimestamp` 1711526400 passed). `StakedALT` also accrues the attacker's own direct staking rewards to their own `StakedALT.rewardBalance`; that does not interfere.
2. `STAKED.setApprovalForAll(REALT, true)` (ERC-1155 operator approval).
3. `ERC4626Vault.deposit(D, attacker)` -> mints `shares` using pre-harvest `totalAssets`.
4. `ERC4626Vault.claim(1)` -> `StakedALT.claimRewards` pays the vault's full accrued ALT (`55,393.72 ALT` at pin) to the vault.
5. `ERC4626Vault.stake()` -> stakes all ALT to the single operator, minting stALT to the vault, increasing `totalAssets`.
6. `ERC4626Vault.redeem(shares, attacker, attacker)` -> attacker receives original `D` stALT plus `profit = floor(D * rewards / (A + D))` (exact for all D in the fork fuzz).
7. Attacker can then start `StakedALT.cooldownToUnstake` on the profit (21-day cooldown) or repeat the JIT on later reward accruals while retaining the stALT.

No admin/governance/keeper role is used; only public `StakedALT.stake`, ERC-1155 approval, and public ERC-4626/claim/stake functions. The trigger is timing/permissionless: `claim(1)` + `stake()` is callable by anyone at any time; the attacker simply deposits immediately before invoking it.

## 4. Before / after state and PoC numbers (deployed-code fork, block 26734000)

Fork test: `research/campaigns/remaining-defi-categories/waves/wave_53/work/altlayer/fuzz/test/AltLayerJit.t.sol`
- `test_pinnedState_pendingRewardsPresent` reconciles `getAccruedRewards` wei-exactly from `emissionPerSecond`, `distributions(1)` index/timestamp, `totalVotingStake`, `distributionUserIndex`, and vault voting stake.
- `test_jit_rewardCapture` (deterministic, D = 10,000,000 stALT)
- `test_control_noJit_noProfit` (without deposit, attacker gains 0; existing holders get the full 55,393.72 ALT compounded)
- `testFuzz_jitCapturePositive` (1,000 fuzz runs D in [1M, 20M] stALT; every run `assetsOut > D` and profit equals `floor(D * pending / (A + D))` within rounding)
- `testFuzz_vaultRoundTripNoProfit` (1,000 fuzz runs; deposit+redeem without harvest returns <= D, no standalone profit)

CI evidence: GitHub Actions run **52484448192** (`--wave 53 --slug altlayer --job fuzz-proxy`), logs at `research/campaigns/remaining-defi-categories/waves/wave_53/work/altlayer/ci-artifacts/run-52484448192/audit-ci-w53-altlayer-fuzz-proxy/ci-output/eth_fuzz_1000.log` (17 tests passed, 0 failed; coin fuzz runs 1,000 each). Base airdrop test run in same job passed (1 test).

### Numeric walkthrough (D = 10,000,000 stALT)

Before attacker deposit:
- `A = totalAssets = 96,574,828.928020157897046897 stALT`
- `S = totalSupply = 67,730,255.507277018550217145 reALT`
- `pending = 55,393.723460900797471599 ALT` (`accrued 55,385.434014568069904687 + stored 8.289446332727566912`)
- Attacker stALT before: 0; ALT_TREASURY Safe is funded in test via `vm.prank(ALT_TREASURY)` to simulate the attacker's public ALT-staking capital.

After `StakedALT.stake(attacker, OPERATOR, 10_000_000e18)`:
- Attacker stALT = 10,000,000 stALT; `A` still 96,574,828.928 stALT (vault); `totalStakedAmount` increases by 10M ALT.

After `deposit(10_000_000e18, attacker)`:
- `shares = floor(10,000,000 * (S+1) / (A+1)) = 7,013,241.054535878797544775 reALT`.

After `claim(1)` and `stake()`:
- Vault receives 55,393.723460900797471599 ALT; `stake()` mints 55,393.723460900797471599 stALT to vault, raising `totalAssets` by that amount before redeem.
- `redeem(shares, attacker, attacker)` returns `assetsOut = 10,005,197.636629406489956546 stALT`.
- **Attacker profit = `5,197.636629406489956546 stALT` = 5,197.63662940649 ALT.**

Exact equality with `floor(D * pending / (A + D))` (`expectedFloor = 5,197.636629406489956546`) confirms no fees at pin (protocol/operator fee bps 0) and deterministic capture. Gross USD value at ALT `$0.0037469355`: **$19.4752**. Gas at the test's 987,809 gas and 0.153652 gwei / ETH $1,558.93: **~$0.237**; **net = ~$19.24** for this single JIT at pinned state.

Scale:
- With the maximum free voting stALT outside the vault (`totalVotingStake - vault votingStake = 110,766,104.4569 - 96,574,828.9280 = 14,191,275.5289 stALT`), D≈14.19M captures ~$27 of the 55.4k pending ALT (share ~12.8%).
- With D = 9×A (~869M stALT) the attacker captures ~90% of pending (~$187) and after each future accrual can repeat; however new capital needs ALT staking and 21-day cooldown to exit to ALT.
- Stream scale: distribution emits 0.7927 ALT/s = **68,489.28 ALT/day ≈ $256.6/day** while active (until endTime 1814342400); the vault owns 96.57M/110.77M = 87.2% of voting stake, so roughly **59,720 ALT/day ≈ $223.8/day** of stALT reward accrues to the vault and is JIT-capturable by a depositor. At D = A, an attacker captures ~50% of every unclaimed period; existing holders bear the loss.
- An existing stALT holder (there are ~14.19M voting stALT outside the vault, plus ~10.05M in cooldown) can perform the JIT with **zero incremental lockup/capital** (deposit, claim, stake, redeem in one/few txs), paying only gas (~$0.2) and receiving their pro-rata share of the 55.4k ALT pending. Fresh capital can stake ALT permissionlessly (`StakedALT.stake`) and execute immediately; exit to ALT requires the 21-day cooldown and price exposure.

## 5. Economics / gate

- **Gate:** capital/timing (not privileged). Attacker must hold `D` stALT during the same-block deposit→claim→stake→redeem sequence; stALT is permissionlessly mintable at any time by staking ALT 1:1 (`StakedALT.stake`). No admin role, allowlist, oracle, or off-chain signature is needed. `claim(1)` and `stake()` are public.
- **Capital recoverability:** the reALT deposit/redeem leg is instant (no reALT lockup); the deposited stALT principal is returned in the same block plus profit stALT. Converting ALT→stALT→ALT requires the protocol's 21-day stALT cooldown (`cooldownSeconds = 1,814,400`), so fresh-capital profit realization has a 21-day timing/price gate; existing stALT holders (and any actor already intending to hold ALT staked) have no incremental lockup.
- **Profit formula:** `profit = floor(D * (accrued + stored rewards) / (A + D))` for `D` stALT, bounded by `pending`; after fees become non-zero, multiply by `(1 - protocolFee - operatorFee)` (both currently 0). Repeatable each time the vault accrues unclaimed rewards (attacker retains stALT after redeem and can re-deposit before the next public `claim`/`stake`).
- **Net after gas:** D=10M stALT one-shot gross $19.48, gas ~$0.24, net **+$19.24** (ALT/ETH prices at snapshot). With D=14.19M (max outside held votes) gross ~$26.9. With D=A (96.57M stALT, capital ~$362k ALT) gross ~$103.8 per 19h accrual window; profitable for an existing holder with negligible gas, and for fresh capital only if the holder accepts 21-day ALT exposure / cooldown.
- **Costs:** no flash-loan fee (no external LP/stALT flash market needed if using own/collateral stALT); deposits/withdrawals have no vault fee; no slippage (no swap); zero issuance/withdrawal fee in these contracts.

## 6. Risks / caveats

- **Existing holders vs fresh capital:** the cleanest realisation is by an existing stALT holder (including the ~14.19M voting stALT held outside the reALT vault, or stakers in cooldown/free stALT) who incurs no new capital lockup; a fresh unprivileged attacker can also execute the capture after staking ALT, but exit of profit requires the 21-day cooldown and exposes ALT price risk. This is the same holder/timing caveat accepted as MEDIUM in `EX-47-flock-manager-jit-reward-capture`.
- **Pending amount depends on time since last update:** at the pin, pending is 55,393.72 ALT (~$208); anyone calling `claim`+`stake` frequently shrinks the JIT window, while the underlying 68.5k ALT/day stream continues until 2027-06-28 (`endTime`), so the opportunity recurs. Profit scales linearly with elapsed accrual and with `D/(A+D)`.
- **No privilege escalation:** owner/admin paths (Safe-gated ProxyAdmin upgrade, StakedALT pause/operator/fee setters, AirdropManager admin, AVS role setters) were tested and revert for the attacker (`AltLayerFuzzTest.test_adminAndRoleGatesRevert`, `AltLayerSurfaceTest` four tests); they are not part of this finding.
- **Source:** `ERC4626Vault` and `StakedALT` implementations are Sourcify `exact_match`; all state reads and PoC executions are against deployed bytecode on a pinned fork (no hand-written model). Legacy empty proxies and Base peripheral AirdropManager were checked separately.

## 7. Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_53/work/altlayer
# optional local caching/retrying proxy for BlastAPI archive rate limits:
PROXY_MIN_INTERVAL=0.05 python3 rpc_proxy.py 18765 https://eth-mainnet.public.blastapi.io >/tmp/alt_proxy.log 2>&1 &
PROXY=$!; sleep 1
cd fuzz
forge test --fork-url http://127.0.0.1:18765 --fork-block-number 26734000 \
  --match-contract AltLayerJitTest -vv
# full ETH suite + Base peripheral:
forge test --match-contract "AltLayer(FuzzTest|JitTest|SurfaceTest)$" --fuzz-runs 1000 -vv
kill $PROXY
```

Observed CI result (run 52484448192): `AltLayerJitTest` 5 passed (JIT fuzz 1,000 runs; round-trip fuzz 1,000 runs), `AltLayerFuzzTest` 8 passed (5 fuzz properties x 1,000 runs), `AltLayerSurfaceTest` 4 passed, Base `AltLayerBaseAirdropTest` 1 passed; 17/17 ETH tests passed in 17.17s.

Key assertions in `test_jit_rewardCapture`: `assetsOut > D`, `profit == floor(D * pending / (A + D))`, `IERC1155(STAKED).balanceOf(ATTACKER, OP_ID) == D + profit`, and vault `totalSupply` restored to `S`; control `test_control_noJit_noProfit` confirms zero attacker gain without a deposit and full 55,393.72 ALT compounding for pre-existing holders when only `claim`+`stake` run.
