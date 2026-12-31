# DeHive — Ethereum Staking `depositFor(pid, 0, victim)` steals pending rewards

**Campaign:** remaining-defi-categories, wave 15, agent 10 (queue rank 719)
**Verdict:** EXTRACTABLE (no EX number assigned; parent assigns)
**Primary track:** farm-leverage (`Indexes`)

## Protocol / chain / addresses

- **Protocol:** DeHive (multi-chain index/cluster + staking protocol; DefiLlama `dehive`, category `Indexes`).
- **Chain:** Ethereum mainnet (chain id 1), pinned state block **26691000**.
- **Affected live contracts (Ethereum):**
  - `StakingDHV` proxy **`0x04595f9010F79422a9b411ef963e4dd1F7107704`** → implementation **`0x12916d5a1D7D4143684cbbc7b076Fbe612B89126`** (verified `StakingDHV`, Solidity 0.8.6). Pool 0 active: `assetToken = DHV (0x62Dc4817588d53a056cBbD18231d91ffCcd34b2A)`, `rewardsTokens[0] = DHV`, `poolSupply = 178,791.860950789840219878 DHV`, `paused = false`, `rewardsPerBlock = 8,561,643,835,616,438 wei` (0.0085616 DHV), `lastRewardBlock = 26,689,475`.
  - `StakingPools` proxy **`0x4964B3B599B82C3FdDC56e3A9Ffd77d48C6AF0f0`** → implementation **`0xa6c090c5572f54d529b0839b8fd2d50a4afb1e6b`** (verified `StakingPools`, Solidity 0.8.6). Pool 0 active: `assetToken = UNI-DHV-WETH LP (0x60c5bf43140d6341bebfe13293567fafbe01d65b)`, `rewardsTokens[0] = DHV`, `poolSupply = 1,999.403391177873379961 LP`, `paused = false`.
- **Families are fixed on Polygon/BSC/Gnosis:** implementations `0x1ad459...`/`0x7f4300...`/`0xb030f1...` (Polygon), `0x106174...`/`0x584654...`/`0xf59d6c...` (BSC) and `0x039c52...`/`0x8660de...`/`0xccc1ac...` (Gnosis) all call `IERC20(...).safeTransfer(_user, pending)` in `_updateUserInfo`. The two Ethereum implementations are the old code that calls `safeTransfer(_msgSender(), pending)`.
- **Live exploit contract already active on mainnet:** `0x409f5c5628d8c11523d2c79367ad8c1c5faebd62` (created by `0x96110d0e82192417ddd142371f10d8e93af6d8d1` at block 26,600,107, tx `0x2d9c8d81...`). On 2026 block 26,689,475 its `0x4a1e74c1(uint256)` call in tx **`0xc7aae96e97e36265666cc15dd2fd01481c92b1161dc16376202dd679355abcb9`** emitted 16 `Deposit(victim, 0, 0)` events from `StakingDHV` and moved **21.281359987832356 DHV** of those 16 stakers' pending rewards from `StakingDHV` to `0x409f5c...`, then to the DHV/WETH pair.

## Bug

In Ethereum `StakingDHV`/`StakingPools`, `depositFor(uint256 _pid, uint256 _amount, address _user)` is public and takes an arbitrary `_user`. It loads `UserInfo storage user = userInfo[_pid][_user]`, updates debts with `_updateUserInfo(pool, user, i, poolAmountBefore)`, and `_updateUserInfo` pays accrued rewards to the wrong recipient:

```solidity
// Ethereum implementation 0x12916d5a1D7D4143684cbbc7b076Fbe612B89126 (same in 0xa6c090...)
function _updateUserInfo(PoolInfo memory pool, UserInfo storage user, uint256 _tokenNum, uint256 _amount)
    internal returns (uint256 pending)
{
    uint256 accumulatedPerShare = pool.accumulatedPerShare[_tokenNum];
    if (_amount > 0) {
        pending = (_amount * accumulatedPerShare) / pool.accuracy[_tokenNum] - user.rewardsDebts[_tokenNum];
        if (pending > 0) {
            IERC20(pool.rewardsTokens[_tokenNum]).safeTransfer(_msgSender(), pending); // <-- pays caller, not _user
        }
    }
    user.rewardsDebts[_tokenNum] = (user.amount * accumulatedPerShare) / pool.accuracy[_tokenNum]; // <-- resets victim debt
}
```

`depositFor(pid, 0, victim)` performs `user.amount += 0`, calls `_updateUserInfo` with `poolAmountBefore = victim.amount`, transfers the victim's entire accrued reward to `msg.sender`, then resets `victim.rewardsDebts` so the victim's later `claimRewards`/`withdraw` returns zero. `safeTransferFrom(msg.sender, address(this), 0)` is a no-op, so no capital is required.

## Attack path (single transaction, no roles/signatures)

1. Choose any victim staker with `userInfo[0][victim].amount > 0` (e.g. `0x97b4a2Ec50036453D8A00424FeB4613E8Bc46775`, stake 1,944.556959623558 DHV).
2. Call `StakingDHV.depositFor(0, 0, victim)` from an arbitrary EOA/contract.
3. `updatePool(0)` accrues `accumulatedPerShare`; `_updateUserInfo` computes `pending = amount * acc / 1e18 - rewardsDebt` and sends `pending` DHV to the caller; `rewardsDebt[victim]` is overwritten to `amount * acc / 1e18`.
4. Caller can repeat for every victim listed from historical `Deposit` events; the same call pattern is active on `StakingPools` (bounded only by its ~1 DHV reward balance).

## Before / after state (pinned block 26691000)

PoC output (`waves/wave_15/work/dehive/evidence/poc.log`):

| Quantity | Before | After |
|---|---:|---:|
| `pendingRewards(0, victim)[0]` | 26,347,801,587,037,343,367 wei (26.3478 DHV) | 0 |
| Attacker DHV balance | 0 | 26,347,801,587,037,343,367 wei |
| Victim `userPoolAmount(0, victim)` | 1,944,556,959,623,557,984,216 wei | unchanged |
| `DHV.balanceOf(StakingDHV)` | 82,917,470,634,887,787,697,444 wei | 82,891,122,833,300,750,354,077 wei (−26.3478 DHV) |

Across the 161 stakers recovered from page 1 of Ethereum `Deposit` logs, total pending rewards at the pinned block are **460.8151635498229 DHV**, all stealable with the same zero-amount `depositFor` call.

## Economics

- Pinned-block DHV price from DeHive `Controller.getDHVPriceInETH(DECR)` = `2,203,508,506,305 wei` ETH per DHV (Uniswap pair `0x60c5...` reserves 1,560,235.68 DHV / 3.44834 WETH gives 2.2101e-6 ETH/DHV). ETH/USD at snapshot = **$1,519.716**.
- Single-victim PoC: 26.347801587037343367 DHV × 2.2035e-6 ETH = **0.0000580576 ETH = $0.08823**.
- Transaction gas: Foundry fork test `depositFor` call measures **285,199 gas**; using observed mainnet effective gas price `61,330,081 wei` (`0.06133 gwei`) from the live exploit tx at block 26,689,475 → **0.0000174913 ETH = $0.02658**. Net single-victim profit **+0.0000405665 ETH ≈ +$0.06165**. Batching 16–161 victims amortizes the fixed 21,000 base gas and is net positive; the live attacker tx took 1,389,959 gas for 16 victims + swaps at fee 0.0000852463 ETH ($0.1296) and received 0.0000864822 WETH ($0.1314) from the swap leg (plus retained contract balances).
- Trigger gate: none — no capital, no flash loan, no oracle/timing. The only requirement is identifying staker addresses from public events; staked principal and pool liquidity remain untouched.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_15/work/dehive/fuzz/test/DeHivePoC.t.sol`.
- Run (using the workspace `.env` `BLOCKPI_RPC_URL` Ethereum archive endpoint):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_15/work/dehive/fuzz
  set -a; . [local-workspace]/.env; set +a
  forge test --match-test test_depositFor_zeroAmount_stealsVictimPendingRewards -vv \
    --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26691000
  ```
- Saved output: `waves/wave_15/work/dehive/evidence/poc.log` (PASS, 285,199 gas).
- Live mainnet evidence tx: `0xc7aae96e97e36265666cc15dd2fd01481c92b1161dc16376202dd679355abcb9` (16 victims, 21.2813 DHV moved out of `StakingDHV` to attacker contract `0x409f5c...`).

## Risks / limits

- Rewards are paid in DHV and the current claimable pool is small at the pinned block; profitability scales with number of victims and DHV price. The bug transfers no victim principal and cannot touch the staked DHV/LP balances beyond the contract's reward-token balance.
- The Ethereum staking contracts appear partially underfunded relative to recorded `poolSupply` (contract holds 82,917 DHV vs 178,791 DHV `poolSupply`); a call whose `pending > DHV.balanceOf(StakingDHV)` would revert, so exploit selection must pick victims whose pending ≤ available balance (true for all page-1 top stakers; 26.35 DHV << 82,917 DHV).
- Fix: change `safeTransfer(_msgSender(), pending)` to `safeTransfer(_user, pending)` in both Ethereum implementations (as already done on Polygon/BSC/Gnosis), or make `depositFor` reject `_amount == 0`/restrict it.
