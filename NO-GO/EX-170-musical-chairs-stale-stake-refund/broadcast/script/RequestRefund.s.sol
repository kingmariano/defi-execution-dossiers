// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IMusicalChairs {
    enum GameState { WaitingForDeposits, Finished, Cancelled, Failed, Active }

    function stakeAmount() external view returns (uint256);
    function getGameInfo(uint256 gameId) external view returns (
        uint256 id,
        GameState state,
        address[] memory players,
        uint256 depositCount,
        uint256 createdAt,
        uint256 endedAt,
        address loserAddress
    );
    function getPlayerDepositStatus(uint256 gameId, address player) external view returns (bool);
    function refundClaimed(uint256 gameId, address player) external view returns (bool);
    function requestRefund(uint256 gameId) external;
}

/// @notice Guarded broadcast script for EX-170 (NO-GO package retained for auditability).
///         Default run is a simulation (no --broadcast). Broadcast requires CONFIRM_BROADCAST=YES,
///         ALLOW_NOGO_BROADCAST=YES and PRIVATE_KEY for the registered depositor 0xFb08... only.
contract RequestRefundScript is Script {
    address constant GAME = 0xEDA164585a5FF8c53c48907bD102A1B593bd17eF;
    address constant DEPOSITOR = 0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca;
    uint256 constant GAME_ID = 115;
    uint256 constant EXPECTED_STAKE = 0.0022 ether;

    function run() external {
        require(block.chainid == 42161, "wrong chain id: expected Arbitrum One 42161");

        // Read the signing key from the environment only when broadcasting. Dry-run simulation
        // uses SENDER (default: the historical depositor) and never requires a private key.
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool simulation = pk == 0;
        address sender = pk != 0
            ? vm.addr(pk)
            : address(uint160(vm.envOr("SENDER", uint256(uint160(DEPOSITOR)))));

        // THE BLOCKER: only the registered depositor of game 115 can call requestRefund.
        require(sender == DEPOSITOR, "sender is not the registered depositor (actor gate)");

        IMusicalChairs game = IMusicalChairs(GAME);
        uint256 stake = game.stakeAmount();
        require(stake == EXPECTED_STAKE, "stakeAmount changed");
        (uint256 id, IMusicalChairs.GameState state, , uint256 depositCount, uint256 createdAt, uint256 endedAt, ) = game.getGameInfo(GAME_ID);
        require(id == GAME_ID, "unexpected game id");
        require(state == IMusicalChairs.GameState.Cancelled || state == IMusicalChairs.GameState.Failed, "game not refundable state");
        require(depositCount == 1, "depositCount != 1");
        require(game.getPlayerDepositStatus(GAME_ID, DEPOSITOR), "depositor not recorded");
        require(!game.refundClaimed(GAME_ID, DEPOSITOR), "refund already claimed");
        require(address(game).balance >= stake, "contract balance below stakeAmount");

        console2.log("chainid", block.chainid);
        console2.log("sender", sender);
        console2.log("sender live balance (wei)", sender.balance);
        console2.log("stakeAmount (wei)", stake);
        console2.log("game state", uint8(state));
        console2.log("depositCount", depositCount);
        console2.log("contract balance (wei)", address(game).balance);
        console2.log("historical deposit (wei)", uint256(700000000000000));
        console2.log("over-refund gross (wei)", stake - 700000000000000);
        console2.log("createdAt", createdAt);
        console2.log("endedAt", endedAt);

        if (simulation) {
            // Simulation only: fund the impersonated sender locally so the dry-run can execute.
            // This does NOT change live chain state and is never used in broadcast mode.
            console2.log("NOTE: live depositor balance is below estimated max gas (~4.67e12 wei at forge maxFee); vm.deal simulated gas only");
            vm.deal(sender, 0.01 ether);
            vm.startBroadcast(sender);
        } else {
            require(sender.balance >= 0.000006 ether, "depositor sender lacks gas (needs >=0.000006 ETH incl. max-fee buffer)");
            vm.startBroadcast(pk);
        }
        game.requestRefund(GAME_ID);
        vm.stopBroadcast();

        console2.log("requestRefund(115) simulated/broadcast complete");
        console2.log("expected refund (wei)", stake);
        console2.log("net over-refund above 0.0007 ETH deposit (wei)", stake - 700000000000000);
    }
}
