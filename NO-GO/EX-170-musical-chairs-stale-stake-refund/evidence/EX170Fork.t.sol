// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";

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
    function permissionlessTimeoutRefund(uint256 gameId) external;
    function depositStake(uint256 gameId) external payable;
    function claimWinnings(uint256 gameId) external;
    function initializeV5() external;
    function accumulatedCommission() external view returns (uint256);
    function nextGameIdToCreate() external view returns (uint256);
    function owner() external view returns (address);
    function backendAddress() external view returns (address);
}

/// @notice Fresh fork verification for EX-170 at Arbitrum block 536405237 (timestamp 1798149329).
///         Run: FORK_URL=<arb-rpc> forge test --fork-url $FORK_URL --fork-block-number 536405237 -vv
contract EX170Fork is Test {
    IMusicalChairs constant GAME = IMusicalChairs(0xEDA164585a5FF8c53c48907bD102A1B593bd17eF);
    address constant DEPOSITOR_115 = 0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca;
    address constant ATTACKER = address(0xA11CE);
    uint256 constant PIN = 536405237;
    uint256 constant HISTORICAL_DEPOSIT = 700000000000000; // 0.0007 ETH, GameDeposit(115, depositor, 0.0007e18)
    uint256 constant CURRENT_STAKE = 2200000000000000;      // 0.0022 ETH at pin
    uint256 constant PIN_GAS_PRICE = 20142000;             // eth_gasPrice at pin (wei)

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), PIN);
    }

    function test_live_state_and_actor_gate() public {
        assertEq(block.chainid, 42161);
        assertEq(GAME.stakeAmount(), CURRENT_STAKE);
        (uint256 id, IMusicalChairs.GameState state, address[] memory players, uint256 depositCount, , uint256 endedAt, ) = GAME.getGameInfo(115);
        assertEq(id, 115);
        assertEq(uint8(state), uint8(IMusicalChairs.GameState.Cancelled));
        assertEq(players.length, 3);
        assertEq(depositCount, 1);
        assertEq(endedAt, 1776025191);
        assertEq(address(GAME).balance, 5379833333333336);
        assertTrue(GAME.getPlayerDepositStatus(115, DEPOSITOR_115));
        assertFalse(GAME.refundClaimed(115, DEPOSITOR_115));
        assertEq(GAME.accumulatedCommission(), 756000000000003);
        assertEq(GAME.nextGameIdToCreate(), 139);
        assertEq(GAME.owner(), 0xD0fe7416Dd4Fa719fB104894644F9C3586660325);
        assertEq(GAME.backendAddress(), 0x85a6FaF0Ae7f9464267E1461Bc290024D807F886);
        emit log_named_uint("stakeAmount", GAME.stakeAmount());
        emit log_named_uint("contractBalance", address(GAME).balance);
        emit log_named_uint("game115DepositCount", depositCount);
        emit log_named_uint("depositorBalanceAtPin", DEPOSITOR_115.balance);
        emit log_named_uint("gasPriceAtPin", PIN_GAS_PRICE);
        emit log_named_uint("estimateGasRefund", 89091);
        emit log_named_uint("gasCostAtPinWei", 89091 * PIN_GAS_PRICE);
        // Depositor balance at pin is below gas cost of the refund call.
        assertLt(DEPOSITOR_115.balance, 89091 * PIN_GAS_PRICE);

        // Arbitrary caller cannot satisfy depositedPlayers[msg.sender].
        vm.prank(ATTACKER);
        vm.expectRevert(bytes4(0xbb8a5fa2)); // NoDepositFoundForRefund()
        GAME.requestRefund(115);

        vm.prank(ATTACKER);
        vm.expectRevert(bytes4(0x919142bc)); // GameAlreadyEnded()
        GAME.permissionlessTimeoutRefund(115);

        vm.prank(ATTACKER);
        vm.expectRevert();
        GAME.claimWinnings(97);

        vm.prank(ATTACKER);
        vm.expectRevert();
        GAME.depositStake{value: CURRENT_STAKE}(33);
    }

    function test_staleStakeOverRefund_depositor_only() public {
        uint256 contractBefore = address(GAME).balance;
        uint256 depositorBefore = DEPOSITOR_115.balance;
        uint256 gasBefore = gasleft();
        vm.prank(DEPOSITOR_115);
        GAME.requestRefund(115);
        uint256 gasUsed = gasBefore - gasleft();
        uint256 received = DEPOSITOR_115.balance - depositorBefore;
        assertEq(received, CURRENT_STAKE);
        assertEq(address(GAME).balance, contractBefore - CURRENT_STAKE);
        assertFalse(GAME.getPlayerDepositStatus(115, DEPOSITOR_115));
        assertTrue(GAME.refundClaimed(115, DEPOSITOR_115));
        (uint256 id, IMusicalChairs.GameState state, , uint256 depositCount, , , ) = GAME.getGameInfo(115);
        assertEq(id, 115);
        assertEq(uint8(state), uint8(IMusicalChairs.GameState.Cancelled));
        assertEq(depositCount, 0);
        emit log_named_uint("depositorRefundReceived", received);
        emit log_named_uint("netExtractionAboveHistoricalDeposit", received - HISTORICAL_DEPOSIT);
        emit log_named_uint("contractBalanceAfter", address(GAME).balance);
        emit log_named_uint("gasUsedInternalRequestRefund", gasUsed);
    }

    function test_initializeV5_callable_but_empty_body() public {
        uint256 beforeBal = address(GAME).balance;
        vm.prank(ATTACKER);
        GAME.initializeV5();
        assertEq(address(GAME).balance, beforeBal);
    }
}
