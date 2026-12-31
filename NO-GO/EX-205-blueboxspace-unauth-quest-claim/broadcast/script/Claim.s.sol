// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function deal(address who, uint256 newBalance) external;
    function prank(address sender) external;
}

interface IQuestV1 {
    function claimQuestReward(uint256 questId, uint256 rewardAmount) external payable;
    function hasUserClaimed(uint256 questId, address user) external view returns (bool);
    function paused() external view returns (bool);
    function getQuestPoolBalance(uint256 questId) external view returns (uint256);
}

/// @notice Guarded reproduction for EX-205 BlueBoxSpace legacy quest claim (NO-GO: ~$0.00074 net).
/// Dry-run default: run via run.sh (no --broadcast, local EVM simulation only).
/// Broadcast requires CONFIRM_BROADCAST=EX-205-CLAIM and PRIVATE_KEY in env.
contract Claim {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant QUEST = 0x69b12B2A719bD665d68f7c5a04d8399ABD682184;
    uint256 constant QUEST_ID = 1767860296035;
    uint256 constant REWARD = 10_000_000_000_000_000; // 0.01 KUB
    uint256 constant CLAIM_FEE = 1_000_000_000_000_000; // 0.001 KUB


    function run() external {
        bytes32 confirmHash = keccak256(bytes("EX-205-CLAIM"));
        bool confirmed = keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) == confirmHash;

        require(block.chainid == 96, "ABORT: wrong chain id (expected 96)");
        require(!IQuestV1(QUEST).paused(), "ABORT: contract paused");
        require(IQuestV1(QUEST).getQuestPoolBalance(QUEST_ID) >= REWARD, "ABORT: quest pool < 0.01 KUB");

        if (confirmed) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
            IQuestV1(QUEST).claimQuestReward{value: CLAIM_FEE}(QUEST_ID, REWARD);
            vm.stopBroadcast();
        } else {
            // Local dry-run simulation only. No startBroadcast = no transaction emission.
            address sim = address(0x000000000000000000000000000000000000bEEF);
            vm.deal(sim, CLAIM_FEE + 1 gwei);
            vm.prank(sim);
            IQuestV1(QUEST).claimQuestReward{value: CLAIM_FEE}(QUEST_ID, REWARD);
        }
    }
}
