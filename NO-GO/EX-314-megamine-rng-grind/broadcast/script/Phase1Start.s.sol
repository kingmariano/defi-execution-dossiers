// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {SettleAttacker, IGrid} from "../src/SettleAttacker.sol";

/// @notice Phase 1: roll ended round 19346 -> new round, deploy SettleAttacker, and stake
///         MIN_DEPLOY on empty block 0. Default invocation is a simulation (no --broadcast).
///         Real broadcast requires PRIVATE_KEY + CONFIRM_BROADCAST=YES and forge --broadcast.
contract Phase1Start is Script {
    IGrid constant GRID = IGrid(0x04aa48b2a431a8BB163A00003A37DB7f41209c5d);
    uint8 constant WANTED_BLOCK = 0;

    function run() external returns (address attackerContract, uint64 roundId) {
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender = pk != 0 ? vm.addr(pk) : vm.envOr("ATTACKER_ADDRESS", address(0xBEEF));

        // Preflight reads (no state change).
        require(GRID.MIN_DEPLOY() == 2_500_000_000_000, "unexpected MIN_DEPLOY");
        (uint64 cur, uint256 startTime, uint256 endTime, uint256 totalDeployed,,) = _info();
        require(cur >= 19346, "unexpected round");
        require(block.timestamp >= endTime, "round not ended");
        require(totalDeployed == 0, "round not empty (contains deposits)");
        console2.log("currentRoundId", cur);
        console2.log("roundEndTime", endTime);
        console2.log("sender", sender);
        console2.log("gridBalance", address(GRID).balance);

        uint256 minDeploy = GRID.MIN_DEPLOY();
        if (pk != 0) {
            require(sender.balance >= 2 * minDeploy + 0.00001 ether, "fund sender with MegaETH ETH");
            vm.startBroadcast(pk);
        } else {
            vm.deal(sender, 1 ether);
            vm.startBroadcast(sender);
        }

        GRID.reset();
        (, , endTime, , ,) = _info();
        require(endTime > block.timestamp, "new round not active");

        SettleAttacker attacker = new SettleAttacker{value: minDeploy}(GRID);
        uint8[] memory blocks = new uint8[](1);
        blocks[0] = WANTED_BLOCK;
        attacker.deploy{value: minDeploy}(blocks);
        vm.stopBroadcast();

        attackerContract = address(attacker);
        roundId = GRID.currentRoundId();
        console2.log("attackerContract", attackerContract);
        console2.log("newRoundId", roundId);
        console2.log("newRoundEndTime", endTime);
        console2.log("wait until endTime, then run Phase2Settle / grind.sh");
    }

    function _info() internal view returns (uint64 roundId, uint256 startTime, uint256 endTime, uint256 totalDeployed, uint256 timeRemaining, bool isActive) {
        (bool ok, bytes memory d) = address(GRID).staticcall(abi.encodeWithSignature("getCurrentRoundInfo()"));
        require(ok, "getCurrentRoundInfo failed");
        return abi.decode(d, (uint64, uint256, uint256, uint256, uint256, bool));
    }
}
