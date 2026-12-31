# Chi Protocol — relevant deployed source excerpts (verified sources from dossier artifacts; runtime codehashes re-checked live at block 26702442)

StakingManager implementation 0x3881d1aAfbc7C519aE7D65177365db9bc283b75D (runtime keccak in live_state_raw.json)
- updateHook(stakingToken, sender, recipient, value): computes senderCurrentBalance = getUserStakedBalance(sender) = stakedToken.balanceOf(sender) + lockingManager.getUserBalance(sender); calls _updateUserRewards(sender, senderCurrentBalance, senderCurrentBalance - value). When LockingManager.lock has called stLP.transferFrom(user, lockingManager, V) but not yet pushed userLocks entry, getUserBalance(user)=0 -> senderCurrentBalance=V, future=0 -> rewardDebt[user][CHI]=0.
- claimRewardsForToken: userTotalRewards = getUserTotalRewardsForToken(msg.sender,...) = (accrued + userStakedBalance*rewardPerStakedToken - rewardDebt)/1e18; sets rewardDebt = userStakedBalance*rewardPerStakedToken; transfers CHI to recipient.
- _getTotalPendingRewards: returns 0 when config endTimestamp (1743346620 for LP_USC) < lastUpdatedTimestamp (1759489619), so rewardPerStakedToken is frozen at 268819476789783162499927.

LockingManager implementation 0xb8aff422aE47A9074271cfc14689EFfF2d4Ac10c (proxy 0x06Ad...)
- lock(amount, lockPeriod): requires lockPeriod 1..365; SafeERC20.safeTransferFrom(lockToken,msg.sender,address(this),amount); endEpoch=currentEpoch+lockPeriod; starts epoch+1; pushes userLocks[msg.sender] AFTER transfer; currentEpoch updated in _updateEpoch using block.timestamp - epochStartTime / epochDuration + 1.
- withdrawAllUnlockedPositions(): _updateEpoch(); zeroes userLocks[i].amount BEFORE safeTransfer(lockToken,msg.sender,unlockAmount) -> hook sees effective balance 0 -> future V -> rewardDebt reset V*R clean; then unstake burns stLP and returns LP.

Key live ABI/state: REWARD_PER_STAKED_TOKEN_BASE=1e18; epochStartTime=1733696402; epochDuration=86400; effective epoch at pin 746 (stored currentEpoch=543 until updateEpoch); next boundary 1798150802.
