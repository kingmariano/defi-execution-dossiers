# Crack & Stack — deployed source excerpt (verified CrackAndStackRewards at 0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1; runtime code keccak 0x573649da... re-checked at blocks 15716474 and 15748594)

function RewardsCrackAndStack(Job[] calldata _jobs) external payable onlyAllowed nonReentrant {
    uint256 jobsLength = _jobs.length;
    for (uint256 i = 0; i < jobsLength;) {
        Job calldata job = _jobs[i];
        if (!completedJobs[job.topic].get(job.id)) {
            uint256 rewardsLength = job.rewards.length;
            for (uint256 j = 0; j < rewardsLength;) {
                Reward calldata reward = job.rewards[j];
                if (reward.rewardType == RewardType.ETHER) {
                    Address.sendValue(payable(reward.receiver), reward.amount);
                } else if (reward.rewardType == RewardType.ITEM) {
                    items.mint(reward.receiver, reward.tokenId, reward.amount, "");
                } else if (reward.rewardType == RewardType.ERC20) {
                    IERC20(reward.tokenAddress).safeTransfer(reward.receiver, reward.amount);
                } else if (reward.rewardType == RewardType.ERC721) {
                    IERC721(reward.tokenAddress).safeTransferFrom(address(this), reward.receiver, reward.tokenId);
                } else if (reward.rewardType == RewardType.ERC1155) {
                    IERC1155(reward.tokenAddress).safeTransferFrom(address(this), reward.receiver, reward.tokenId, reward.amount, "");
                }
                unchecked { ++j; }
            }
            completedJobs[job.topic].set(job.id);
            emit JobCompleted(job.topic, job.id);
        }
        unchecked { ++i; }
    }
}

AllowableV2: mapping(address=>bool) allowedAccounts; onlyAllowed require(allowedAccounts[msg.sender], "Not authorized to call this function."); allowAndDisallowAccount/bulkAllowAndDisallowAccount onlyOwner; owner()=0x199354726C0B781FF04AB8f0Bc9E3632794F1999.
