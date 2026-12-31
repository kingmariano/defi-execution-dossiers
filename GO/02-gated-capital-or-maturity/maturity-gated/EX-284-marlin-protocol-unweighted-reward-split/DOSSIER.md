# Marlin Protocol — unweighted token split in RewardDelegators lets 1-wei POND delegation steal half of cluster rewards

- **Campaign:** `remaining-defi-categories` (Phase 6, Wave 38, Agent 18)
- **Target:** Marlin Protocol (`marlin-protocol`, queue rank 1883, category Farm / `farm-leverage`)
- **Chain:** Arbitrum One (chain ID 42161)
- **Verdict:** **EXTRACTABLE — HIGH** (no EX number assigned; parent assigns)
- **Pinned block:** `537340000` (hash `0x864eba0a2d5eb66b53172a4b6d48eb26f1e29f3d1ebee32ec64403bd213fba1d`, timestamp `1798432491`, 2026-12-28 04:34:51 UTC)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/marlin-protocol/fuzz/test/MarlinRewardExploit.t.sol` (`testExploit_OneWeiPondDelegationStealsHalfClusterRewards`)
- **Run log:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/marlin-protocol/evidence/marlin_poc_local.log` (PASS; `machine: prized` local fallback, CI startup failed as recorded below)
- **Address discovery:** `addresses/marlin-protocol.json` (49 deployments + 37 runtime-code clusters + deployer lineage)

## 1. Deployment summary

Marlin Protocol on Arbitrum is a live staking / cluster-delegation system built around ERC-1967 UUPS proxies created by two EOAs:

| Contract | Address | Impl / notes |
|---|---|---|
| StakeManager proxy | `0xf90490186f370f324def2871f077668455f65253` | impl `0xa940201948a40c5bda3d74b335e1fc8c3a7e240e`; holds **213,988,382.639 POND + 846.7826 MPond** staked principal |
| RewardDelegators proxy | `0xfb1f3ffa0d9819da45d4e91967d46faf025aa1c3` | impl `0xe3c63433be3b079f3c570959cfc974b08e2bcf0a`; holds **41,114,810.451 POND** reward pool |
| ReceiverStaking proxy | `0x298222e9f54396e70ee1eb2fb58aad4e7da1f878` | impl `0xd6a3b3e52aee27189bfadc001207bad5065c6999`; holds **504,677.9038 POND** receiver stake, totalSupply 504,677.903833742802673936 |
| ClusterRewards proxy | `0xc2033b3ea8c226461ac7408ba948806f09148788` | impl `0x7819f1b4252967875fb5b01c73eadae801529df7`; epoch reward accounting |
| ClusterRegistry proxy | `0x1f3fe1e2a752cf6732c8be849a424482639effc9` | impl `0x5ee1302f2644c50eaf21e8e56a15b38e43222f4d` |
| ClusterSelector proxy | `0xf1e4c2d4b2996c7c34b5a6136861d7385cb0e843` | impl `0xe5e479b6d490e98ce0d7cc3859e56b02f5e66a72`; selection tree; ETH dust 4,534,315,000 wei |
| POND token proxy | `0xdA0a57B710768ae17941a9Fa33f8B720c8bD9ddD` | impl `0x4085e757cbb729251f6605ebafb533ba7865dd3e`; totalSupply 10B; self-balance 7.742B POND; admin dead |
| MPond token proxy | `0xc606157cdbeb8e0bdb273e40d6ee96e151083194` | impl `0xd4e0ad5b4d9016f27ff4dce59f7b90c7756ccafe`; totalSupply 10,000; self-balance 1,071.75 MPond; admin dead |
| Bridge proxy | `0x7cf89b836d1c647ef31a5eeb152b7addcf002a08` | impl `0xf5d9d9279f9b6affef8b63408c941aa0856d60af`; holds 18,354,518.217 POND + 1.64548 MPond conversion liquidity |
| MarketV1 proxy | `0x9d95d61ea056721e358bc49fe995cabf3b86a34b` | impl `0x2c0a4ff427272c4da81c5bd0964067ccd25dbecc`; holds 11,427.624955 USDC job escrow |

The attack uses only **RewardDelegators, ClusterRewards, ClusterSelector, ReceiverStaking and StakeManager** (all live Arbitrum proxies at the pinned block). No admin/governance/role is required for any step.

## 2. Bug

`RewardDelegators._updateRewards(address _cluster)` (current implementation `0xe3c63433...`) is public and distributes newly claimed cluster rewards across tokens:

```solidity
uint256[] memory delegations = new uint256[](tokens.length);
uint256 delegatedTokens = 0;
for(uint i=0; i < tokens.length; i++) {
    delegations[i] = clusters[_cluster].totalDelegations[tokens[i]];
    if(delegations[i] != 0) {
        delegatedTokens++;
    }
}
for(uint i=0; i < tokens.length; i++) {
    if(delegations[i] != 0) {
        clusters[_cluster].accRewardPerShare[tokens[i]] =
            clusters[_cluster].accRewardPerShare[tokens[i]] +
            (((delegatorReward * (10**30)) / delegatedTokens) / delegations[i]);
    }
}
```

The intended weighted formula (still present as comments in the source) weighted each token by `rewardFactor` / delegation weight. The deployed code instead splits `delegatorReward` **equally per non-zero token type** (`delegatedTokens`), regardless of stake weight or `rewardFactor`.

On-chain RewardDelegators state at the pinned block:
- `tokenList(0)` = `0x5802add45f8ec0a524470683e7295faacc853f97cf4a8d3ffbaaf25ce0fd87c4` (POND), `rewardFactor=1`, `tokenWeights = (forThreshold 0, forDelegation 1)`.
- `tokenList(1)` = `0x1635815984abab0dbb9afd77984dad69c24bf3d711bc0ddb1e2d53ef2d523e5e` (MPond), `rewardFactor=1`, `tokenWeights = (forThreshold 1,000,000, forDelegation 1,000,000)`.
- `thresholdForSelection(keccak256("ETH")) = 500,000e18`.
- `ClusterRewards.totalRewardsPerEpoch = 2,932.84375e18`, `totalRewardWeight = 1e18`, `rewardWeight(ETH) = 1e18`, so `getRewardForEpoch = 2,932.84375 POND` per 900-second epoch.

Consequence: any cluster that already has MPond delegation (all selected clusters must satisfy the threshold via MPond weight — selected clusters regularly have 0 POND delegation and 0.5–2.17 MPond) that receives **1 wei of POND delegation** immediately becomes `delegatedTokens = 2`. The next `_updateRewards(cluster)` credits 50% of `delegatorReward` to the POND bucket with denominator `delegations[POND] = 1 wei`; the attacker who owns that 1 wei receives that entire half. Without the bug the 1 wei POND would receive ~0 (POND weight 1 vs MPond weight 1e6).

## 3. Attack path

1. Attacker `A` deposits POND into `ReceiverStaking` during epoch `E` (e.g. 5,000,000 POND at pinned epoch 133939) via `depositAndSetSigner(amount, A)`. The snapshot for epoch E and later epochs records A's full balance; A is its own signer.
2. Wait for a completed epoch whose 5 selected clusters (from `ClusterSelector.getClusters(epoch)`) include a valid cluster with **zero POND total delegation**, nonzero MPond delegation and `commission < 100%`. At pinned block the test finds such a target at epoch **133949**: cluster `0xbA21C226a076f1Edd85c8FD40AdDb66E9705f612` (POND total 0, MPond total `500000000000000000`, commission 10, pending cluster rewards `469,171.1217 POND`).
   - In the PoC, because the local Foundry EVM does not implement Arbitrum's `ArbGasInfo` precompile at `0x6C`, the test etches a stub returning exactly `(203, 1, 20000)` (the values read from Arbitrum `eth_call` at the pinned block) so that `ClusterSelector.selectClusters()` can run as it does on mainnet. No protocol code is modified.
3. Attacker calls `StakeManager.createStashAndDelegate([POND_ID], [1 wei], targetCluster)` (approving StakeManager for POND). `StakeManager` transfers 1 wei POND into the StakeManager and calls `RewardDelegators.delegate`. `_updateTokens` first calls `_updateRewards(target)` — this distributes any pre-existing pending rewards to the existing MPond delegators (so old pending rewards are **not** stolen) — then records `totalDelegations[POND] = 1` for the target cluster.
4. After target epoch `133949` completes, attacker calls public `ClusterRewards.issueTickets(keccak256("ETH"), uint24(133949), tickets)` with `msg.sender = A` and tickets allocating 65535/65536 (~99.998%) to the target cluster. `_processReceiverTickets` computes:
   - attacker receiver share = `2,932.84375 POND * 5,000,000 / 5,504,677.9038 = 2,663.95582 POND`
   - credits `clusterRewards[target] += 2,663.91517 POND`.
   No role is required; `balanceOfSignerAt(A, epoch)` binds the ticket claim to A's ReceiverStaking snapshot.
5. Attacker calls public `RewardDelegators.withdrawRewards(A, target)`. `_updateTokens` calls `_updateRewards(target)`:
   - `commissionReward = 10% = 266.3915 POND` is sent to the cluster reward address (existing cluster entitlement).
   - `delegatorReward = 2,397.5236 POND`.
   - `delegatedTokens = 2` (POND total = 1 wei, MPond total = 0.5e18), so `accRewardPerShare[POND] += (2,397.5236e18 * 1e30 / 2) / 1 wei = 1.19876e51 / 1` (logged value `1,198,761,827,954,538,956,152,450,548,824,405,889,005,803,860,762`).
   - `withdrawRewards` then credits A's POND delegation (1 wei) with `acc * 1 / 1e30 = 1,198.761827954538956152 POND` and transfers it to A.
6. Attacker calls `ReceiverStaking.withdraw(5,000,000 POND)` to recover all ReceiverStaking principal. Only 1 wei POND remains locked in the StakeManager stash (undelegation unlock wait 604,800 s; dust).

## 4. Before / after state (pinned block 537340000)

| Item | Before | After |
|---|---|---|
| target cluster `0xbA21C226...f612` POND total delegation | `0` | `1 wei` |
| target cluster MPond total delegation | `500,000,000,000,000,000` | unchanged |
| target cluster `clusterRewards` pending | `469,171,121,702,663,966,762,484` wei (469,171.1217 POND, distributed to existing MPond delegators by the delegation call) | `+2,663,915,173,232,308,791,449` after `issueTickets` (then distributed) |
| attacker POND balance (after deposit 5,000,000 POND + start 1e18 wei) | `5,000,001,000,000,000,000,000,000` wei | `5,001,208,761,827,954,538,956,151` wei after exit/withdraw principal |
| **net profit** | — | **`1,198,761,827,954,538,956,151` wei = 1,198.761827954538956151 POND** |
| RewardDelegators POND balance | `41,114,810.4513 POND` | reduces by same reward paid |

PoC log excerpt (full log in `work/marlin-protocol/evidence/marlin_poc_local.log`):

```
[PASS] testExploit_OneWeiPondDelegationStealsHalfClusterRewards() (gas: 6079666)
  target cluster: 0xbA21C226a076f1Edd85c8FD40AdDb66E9705f612
  target epoch: 133949
  target commission: 10
  target POND delegation before: 0
  target MPOND delegation before: 500000000000000000
  target pending cluster rewards before: 469171121702663966762484
  target POND delegation after 1 wei: 1
  attacker snapshot stake at target epoch: 5000000000000000000000000
  total snapshot stake at target epoch: 5504677903833742802673936
  expected receiver share (wei): 2663955821972268085090
  target pending cluster rewards after issueTickets: 2663915173232308791449
  attacker reward received (wei): 1198761827954538956152
  net profit (wei): 1198761827954538956151
```

## 5. Economics

- POND price: `$0.0007968038620766945` (DefiLlama coins API `arbitrum:0xdA0a...`, timestamp 1798431783).
- PoC one-epoch profit: `1,198.761827954538956151 POND` × `$0.0007968` ≈ **$0.955 per epoch** at a 5,000,000 POND ReceiverStaking deposit (90.85% of the then 5,504,677.9 POND receiver stake).
- Same capital can be kept in ReceiverStaking across epochs and claimed every epoch; scale deposit toward 100% of receiver stake to capture up to `45% * 2,932.84375 POND = 1,319.78 POND/epoch` (10% commission to cluster, remaining delegator reward split 50/50 by the bug). At 96 epochs/day this is up to ~126,700 POND/day ≈ **$101/day**.
- RewardDelegators holds `41,114,810.4513 POND` (≈ $32,760); attacker can siphon up to ~45% of each epoch's emission until the pool is exhausted, with the ReceiverStaking principal withdrawable at any time (only 1 wei POND remains in the delegated stash).
- Costs: Arbitrum gas price ~`20,190,000 wei` (0.02019 gwei); a claim requires `issueTickets` + `withdrawRewards` + ReceiverStaking withdraw (~1–2M gas total, <$0.02). No flash loan, oracle, or privileged role. Capital lockup is one epoch (900 s) for snapshot capture; principal is recoverable.
- **Gate:** target selection must include a zero/low-POND valid cluster (historically frequent; test found one at epoch 133949, 10 epochs ≈ 2.5 h after the pinned block). Existing pending rewards cannot be front-run because `delegate` invokes `_updateRewards` before increasing `totalDelegations`; the attack captures rewards credited after the 1-wei POND delegation.

## 6. Risks / limits

- The attacker must control a fresh POND stash of 1 wei and spend a small amount of POND to fund ReceiverStaking; no admin key.
- If the selected cluster already has a large POND total delegation, the 1-wei POND share is diluted (use a zero-POND cluster, or scale POND delegation; with a 1-wei delegation on a zero-POND cluster the attacker gets the full POND half).
- The 469,171 POND already pending on the test target is paid to the existing MPond delegators during the delegation call; the exploit only starts paying on rewards credited after the delegation. A patient attacker waits for future epochs (or uses the receiver ticket flow to credit rewards to the target cluster in their own name).
- `RewardDelegators._updateRewards` also has a related accounting distortion even without an attacker: POND delegators as a class receive 50% of each cluster reward regardless of token weights (tokenWeights POND=1 vs MPond=1e6), overpaying POND and diluting MPond delegators.
- CI: two GitHub Actions runs (52227661792 job `poc`, 52227992852 job `poc2`) failed at workflow startup in ~8–10 s with 0 steps and `runner_id: 0`, no artifacts (repo-wide runner failure observed across wave 37/38 jobs). The same test was executed locally under `/tmp/phase6-heavy-2.lock` with `forge test --fork-url https://arbitrum-one.public.blastapi.io --fork-block-number 537340000 --match-test testExploit -vv` and passed (6,079,666 gas).

## 7. Fix

Weight each token's share by its configured weight and token delegation, e.g. compute a single weighted stake across `tokenList` and update `accRewardPerShare` with the weighted stake rather than dividing `delegatorReward` by `delegatedTokens` and the token's raw delegation; never allow a 1-wei delegation to receive a full token-bucket share. Also ensure `rewardFactor`/`tokenWeights` are used consistently in both distribution and selection, and consider minimum-weight/dust guards.
