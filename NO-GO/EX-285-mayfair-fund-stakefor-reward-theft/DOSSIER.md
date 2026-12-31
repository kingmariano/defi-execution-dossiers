# Mayfair Fund — `stakeFor` reward-per-token initialization bug drains old Staking reward balance

- **Campaign:** `remaining-defi-categories` (Phase 6, Wave 38, Agent 18)
- **Target:** Mayfair Fund (`mayfair-fund`, queue rank 1884, category Farm / `farm-leverage`)
- **Chain:** Arbitrum One (chain ID 42161)
- **Verdict:** **EXTRACTABLE — MEDIUM** (code execution proven on deployed bytecode at pinned block; nominal token gain 53.281454 MAY; economic realization is limited by MAY's on-chain liquidity — see Economics)
- **Pinned block:** `537340000` (hash `0x864eba0a2d5eb66b53172a4b6d48eb26f1e29f3d1ebee32ec64403bd213fba1d`, timestamp `1798432491`)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/mayfair-fund/fuzz/test/MayfairStakeForExploit.t.sol` (`testExploit_StakeForRewardTheft`)
- **Run log:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/mayfair-fund/evidence/mayfair_poc_local.log` (PASS, 6.0 s, machine `prized` local fallback; CI startup failure recorded)
- **Address discovery:** `addresses/mayfair-fund.json` (41 deployments = 37 direct Mayfair creations + 4 factory-created Balancer ManagedPools, lineage + codehashes)

## 1. Deployment summary

Mayfair Fund is a family of Balancer-DTF/controller contracts plus four `Staking` deployments and the immutable `$MAY` token. All staking deployments were created by EOA/EIP-7702-delegated deployer `0x86d43ca8ec0b034899b574da0eec19e8a6d9fa32`; MAY token by `0x33676adf2f164e32a1b3d4533c620fe5d7f7c5cf`.

| Contract | Address | Impl / state at pinned block |
|---|---|---|
| MAY ERC20 | `0xF9DF075716B2D9B95616341DC6bC64c85e56645c` | immutable simple ERC20, totalSupply 3,000,000 MAY; no owner/mint/pause |
| Staking v1b (**bug target**) | `0x5f54638dade598b9c478ecab330c3e62861d00c1` | verified `Staking` solc 0.8.9 (identical source to 0xf2a8/e401); `paused=false`, owner `0x99834733C91aAE2f5BB0725105c9E843Cb297A27` EOA, `mayfair=MAY`; pool0 stakingToken MAY, `depositedAmount = 319,338.732489278137989856` MAY, `rewardPerToken = 383,213,117,309,211,775`, **MAY balance = 53.281454420747907053 MAY**; lock/withdrawDelay/vesting = 0 |
| Staking v2 (current DefiLlama pool) | `0x3ad426dc2f005b721359a94f8b8d71b8890b3068` | unverified; same selectors as Staking plus `0xaed8a4bf` compound; pool0 depositedAmount 123,167.17 MAY, MAY balance 161,522.3019 MAY, `rewardPerToken=0`, `lastUpdateTime=0`, `periodFinish=0`; owner `0x4D96f2d2143DD74A96D015a70953A5686fa6ed55` EOA |
| Staking v1c | `0xf2a8208eab311193221294b8f3a33707affb90ac` | verified Staking, 5 pools, MAY balance 0, dust BPT/ALP only |
| Staking v1a | `0xe401c80962c521e751454fc1c9ff34014e0b8ffb` | verified Staking, pool0 ledger 401,335.58 MAY, zero token balances |
| 4 Balancer ManagedPool DTF BPTs | `0x0a6e...`, `0xf43a...`, `0x6d07...`, `0x65ff...` | created through `MayfairControlledManagedPoolFactory 0x073b...` + Balancer `ManagedPoolFactory 0x8ea8...`; underlying Vault balances ~0 |

The exploitable contract is the verified old Staking implementation at `0x5f54638d...`. Its 53.281454 MAY balance is the remaining reward reserve. All other Mayfair contracts hold no tracked ERC20/ETH value except the current v2 Staking (whose `rewardPerToken` is 0, so the same bug has no reward to claim there).

## 2. Bug

Verified `Staking.sol` (0x5f54 / 0xf2a8 / 0xe401 sources are identical):

```solidity
function stake(uint256 pid, uint256 amount, address stakeFor, address delegatee)
    external nonReentrant whenNotPaused updateReward(pid, msg.sender)
{
    require(amount > 0, 'ERR_CAN_NOT_STAKE_ZERO');
    if (stakeFor == address(0)) stakeFor = msg.sender;
    if (delegatee == address(0)) delegatee = stakeFor;
    PoolInfo storage pool = poolInfo[pid];
    UserInfo storage user = userInfo[pid][stakeFor];
    IERC20 stakingToken = IERC20(pool.stakingToken);
    if (stakeFor != msg.sender) {
        require(user.amount == 0, 'ERR_STAKE_FOR_LIVE_USER');
    }
    ...
    pool.depositedAmount = pool.depositedAmount + amount;
    user.amount = user.amount + amount;
    user.depositTime = block.timestamp;
    user.withdrawn = 0;
    stakingToken.safeTransferFrom(msg.sender, address(this), amount);
    ...
}
```

The `updateReward(pid, msg.sender)` modifier initializes `pendingRewards` and `rewardPerTokenPaid` only for **`msg.sender`**, not for `stakeFor`. A fresh `stakeFor` address (`amount == 0`) passes the guard and receives `user.amount = amount` while its `rewardPerTokenPaid` stays `0`.

`earned(pid, stakeFor)` then computes:

```
(user.amount * (rewardPerToken(pid) - 0)) / 1e18 + pendingRewards
```

At pinned block `0x5f54` pool0 has `rewardPerToken(0) = 383,213,117,309,211,775` while `rewardPerTokenStored = 7,369,705,304,886,986` (the final RPT is computed from the expired reward period ending `periodFinish = 1,718,391,161`). A fresh `stakeFor` address with `amount = 139,038,702,001,830,232,792 wei` (139.038702 MAY) therefore has an immediately claimable reward of:

```
139,038,702,001,830,232,792 * 383,213,117,309,211,775 / 1e18
= 53,281,454,420,747,907,052 wei MAY  (53.281454 MAY)
= entire MAY balance of 0x5f54 minus 1 wei
```

Calling `exit(0)` on the fresh address:
1. `withdraw(0, amount)` with modifier `updateReward(0, FRESH)` snapshots `pendingRewards = 53.281454 MAY`, sets `rewardPerTokenPaid = rewardPerToken(0)`, then returns the 139.038702 MAY principal from the contract (which is now funded with 53.28 + 139.04 = 192.32 MAY).
2. `getReward(0)` pays `pendingRewards = 53.281454 MAY` to FRESH, leaving 1 wei MAY in the contract.

The attacker `msg.sender` is not FRESH, so the modifier never touches FRESH's `rewardPerTokenPaid`. FRESH is a fresh attacker-controlled address/EOA; `user.amount == 0` guard passes.

## 3. Attack path (3 transactions)

1. Attacker A obtains 139.038702 MAY (holder `0xa9A22eF391E6E9B3eFb4D9210e13F327662a23c4` holds 13,761 MAY at pin; any source works), approves the old staking contract `0x5f54...`.
2. A calls `stake(0, 139038702001830232792, stakeFor=FRESH, delegatee=address(0))`. The contract pulls 139.038702 MAY from A and credits FRESH's `user.amount` with `rewardPerTokenPaid = 0`.
3. FRESH calls `exit(0)`. It receives the 139.038702 MAY principal plus 53.281454 MAY reward; the contract balance drops from 192.320156 MAY to 1 wei.
4. FRESH transfers all MAY to A. Net A profit = `53,281,454,420,747,907,052` wei = **53.281454420747907052 MAY**; principal fully recovered.

No admin role, signature, oracle, flash loan, or timing gate is required. The bug requires only a live pool whose reward period has accrued a positive `rewardPerToken` and whose staking token balance includes leftover rewards — exactly the state of `0x5f54` at the pinned block.

## 4. Before / after state (pinned block 537340000)

| Item | Before | After |
|---|---|---|
| `0x5f54` MAY balance | `53,281,454,420,747,907,053` wei | `1` wei |
| `0x5f54` pool0 depositedAmount | `319,338,732,489,278,137,989,856` wei | `+139,038,702,001,830,232,792` (then withdrawn, net ledger unchanged) |
| FRESH `userInfo(0).amount` | 0 | 139.038702 MAY then 0 |
| FRESH `rewardPerTokenPaid` | 0 | 0 until exit's modifier; then reward paid |
| FRESH earned immediately after stake | 0 | `53,281,454,420,747,907,052` wei |
| A initial MAY | `200,000,000,000,000,000,000` wei | `200,000,000,000,000,000,000` |
| A final MAY | — | `253,281,454,420,747,907,052` wei |
| **net profit** | — | **`53,281,454,420,747,907,052` wei = 53.281454 MAY** |

PoC log excerpt (`work/mayfair-fund/evidence/mayfair_poc_local.log`):

```
[PASS] testExploit_StakeForRewardTheft() (gas: 795217)
  old staking MAY balance before: 53281454420747907053
  old staking depositedAmount: 319338732489278137989856
  old staking rewardPerToken: 383213117309211775
  stakeAmt (MAY wei): 139038702001830232792
  fresh balanceOf after stake: 139038702001830232792
  fresh earned after stake: 53281454420747907052
  old staking MAY balance after stake: 192320156422578139845
  fresh MAY after exit: 192320156422578139844
  old staking MAY balance after exit: 1
  attacker MAY start: 200000000000000000000
  attacker MAY end: 253281454420747907052
  net profit MAY wei: 53281454420747907052
  net profit MAY: 53
```

(Exact net profit line in log: `net profit MAY wei: 53281454420747907052`, `net profit MAY: 53`.)

## 5. Economics and risk

- **Nominal extraction:** 53.281454 MAY. DefiLlama's Mayfair staking TVL (~$4,442 for the v2 pool) implies MAY ≈ $0.0275 per token (or ~$0.00625 using the Squid `tokenStaked` display), i.e. nominal value **~$0.33–$1.46**. The attack requires only a temporary 139.04 MAY principal (recovered in the same transaction sequence) and three txs (~795k gas in the PoC). At Arbitrum gas price 20,190,000 wei (0.02019 gwei), 0.8M gas ≈ 0.000016 ETH ≈ **$0.025** at WETH $1,597.67 (Blockscout exchange rate) plus minor L1 data fee.
- **Liquidity/slippage gate:** MAY has virtually no on-chain market at the pinned block. The only Uniswap V3 pool tracked by GeckoTerminal (`0xc4cb50b2ad4bebb59d7ebe3cbea9a747725c613c`, MAY/WETH 1%) has `token0 = WETH`, `token1 = MAY`, `liquidity() = 0`, WETH balance `3,051 wei` and MAY balance `584,491 wei` (reserve_in_usd ≈ `1.1e-11`). A 53.281454 MAY swap cannot realize meaningful USD; there is no redemption/utility contract for MAY (new Staking rewards are disabled: `rewardPerToken=0`). **Realized net USD after slippage/gas is therefore non-positive** unless an off-chain/OTC buyer or future liquidity appears; the code-level unprivileged theft of the full 53.281454 MAY reward balance is proven and repeatable on other old Staking pools if they are ever funded with MAY.
- Residual observations (not attacker-profitable): old Staking v1a/v1b/v1c ledgers (`depositedAmount` 401,335 / 319,338 / 358+7+77+131 BPT) far exceed token balances at pin (owner can `recoverERC20` with a different pool id to bypass the staking-token check; privileged, excluded); new Staking `0x3ad` has `periodFinish=0/RPT=0` after owner `updatePeriodFinish(0,0)` at block 251438965, so users with `rewardPerTokenPaid>0` now revert in `earned()` underflow and cannot withdraw (user DoS, not attacker profit); new Staking holds 38,355 MAY excess rewards with `RPT=0` (no attacker path).
- CI: GitHub Actions workflow runs 52227661792 and 52227992852 failed at startup (0 steps, `runner_id: 0`, no artifacts, repo-wide transient runner outage); PoC was run locally under `/tmp/phase6-heavy-2.lock` and passed.
- Confidence: **MEDIUM** — bug, preconditions and exact 53.281454 MAY extraction are proven on deployed bytecode at the pinned block; economic conversion to USD is limited by MAY's zero-liquidity market.

## 6. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_38/work/mayfair-fund/fuzz
forge test --fork-url https://arbitrum-one.public.blastapi.io --fork-block-number 537340000 \
  --match-test testExploit -vv
```

Expected: `[PASS] testExploit_StakeForRewardTheft()` with `net profit MAY wei: 53281454420747907052`.

## 7. Fix

In `Staking.stake`, run the reward update for `stakeFor` (or explicitly initialize `user.pendingRewards = earned(pid, stakeFor)` and `user.rewardPerTokenPaid = pool.rewardPerTokenStored` for `stakeFor`) before increasing `stakeFor`'s balance. Also update `delegatee` voting power using the correct account and prevent third-party staking for an account with stale reward state.
