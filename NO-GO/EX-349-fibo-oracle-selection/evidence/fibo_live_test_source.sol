// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function prank(address) external;
    function warp(uint256) external;
}
interface IERC20 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns(bool); }
interface IFibo {
    struct MarketConfig { uint64 roundDuration; uint64 lockOffset; uint16 feeBps; uint256 minBet; address treasury; uint256 maxBetPerWalletPerRound; uint256 maxTotalPoolPerRound; uint8 advanceRoundCount; uint64 oracleCancelGrace; }
    struct Round { uint256 epoch; uint40 startAt; uint40 lockAt; uint40 closeAt; uint256 lockPrice; uint256 closePrice; uint256 totalUp; uint256 totalDown; uint256 totalPool; uint256 feeAmount; uint16 feeBpsSnapshot; uint256 minBetSnapshot; uint256 maxBetPerWalletSnapshot; uint256 maxTotalPoolSnapshot; uint8 status; uint8 result; uint8 cancelReason; uint256 distributable; uint256 winningSideTotal; uint256 paidOutSum; uint256 claimedWinningStake; }
    function getMarketState() external view returns (uint256,uint256,uint256);
    function getRound(uint256) external view returns (Round memory);
    function marketConfig() external view returns (MarketConfig memory);
    function treasuryAccrued() external view returns (uint256);
    function executeRoundLockAndAdvance(bytes[] calldata) external payable;
    function executeRoundTransition(bytes[] calldata, bytes[] calldata) external payable;
    function withdrawTreasury(uint256) external;
    function betUp(uint256,uint256) external;
    function betDown(uint256,uint256) external;
    function claimable(address,uint256) external view returns (uint256);
}
contract FiboLiveTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant FIBO = 0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant ATTACKER = address(0xA11CE);
    uint256 constant PIN = 77061601;

    function setUp() public { vm.createSelectFork("https://base.gateway.tenderly.co", PIN); }

    function test_live_state_negative_controls() public {
        (uint256 cur, uint256 sett, uint256 latest) = IFibo(FIBO).getMarketState();
        require(cur == 6144 && sett == 6146 && latest == 6145, "state");
        require(IFibo(FIBO).treasuryAccrued() == 4_573_828, "treasuryAccrued");
        require(IERC20(USDC).balanceOf(FIBO) == 13_983_172, "usdc bal");
        IFibo.Round memory r6144 = IFibo(FIBO).getRound(6144);
        IFibo.Round memory r6145 = IFibo(FIBO).getRound(6145);
        require(r6144.status == 4 && r6144.totalPool == 0, "6144");
        require(r6145.status == 4 && r6145.totalPool == 0, "6145");
        // settlement pointer points to non-existent round 6146 -> revert NoProgress
        bytes[] memory empty = new bytes[](0);
        bool reverted;
        vm.prank(ATTACKER);
        try IFibo(FIBO).executeRoundTransition(empty, empty) { reverted = false; } catch { reverted = true; }
        require(reverted, "transition should revert");
        // treasury withdraw onlyOwner
        vm.prank(ATTACKER);
        try IFibo(FIBO).withdrawTreasury(1) { reverted = false; } catch { reverted = true; }
        require(reverted, "withdraw should revert");
        require(IFibo(FIBO).claimable(ATTACKER, 1) == 0, "no claim r1");
        // bet on current cancelled round reverts
        vm.prank(ATTACKER);
        try IFibo(FIBO).betUp(6144, 1_000_000) { reverted = false; } catch { reverted = true; }
        require(reverted, "bet cancelled round revert");
    }

    function test_live_permissionless_advance_no_victim() public {
        // First advance: currentEpoch 6144 cancelled -> creates 6146 open, moves currentEpoch to 6145
        bytes[] memory empty = new bytes[](0);
        vm.prank(ATTACKER);
        IFibo(FIBO).executeRoundLockAndAdvance(empty);
        (uint256 cur1, uint256 sett1, uint256 latest1) = IFibo(FIBO).getMarketState();
        emit log_named_uint("after advance1 currentEpoch", cur1);
        emit log_named_uint("after advance1 settlementEpoch", sett1);
        emit log_named_uint("after advance1 latestCreated", latest1);
        require(cur1 == 6145 && latest1 == 6146, "advance1");
        // Second advance moves currentEpoch onto open round 6146
        vm.prank(ATTACKER);
        IFibo(FIBO).executeRoundLockAndAdvance(empty);
        (uint256 cur2, uint256 sett2, uint256 latest2) = IFibo(FIBO).getMarketState();
        emit log_named_uint("after advance2 currentEpoch", cur2);
        emit log_named_uint("after advance2 settlementEpoch", sett2);
        emit log_named_uint("after advance2 latestCreated", latest2);
        require(cur2 == 6146 && latest2 == 6147, "advance2");
        IFibo.Round memory r = IFibo(FIBO).getRound(6146);
        emit log_named_uint("round6146 totalUp", r.totalUp);
        emit log_named_uint("round6146 totalDown", r.totalDown);
        require(r.status == 1 && r.totalPool == 0, "open empty");
        // Attacker alone can bet, but there is no counterparty; one-sided round would be cancelled/refunded, keeping principal minus fee? actually _cancelRound refunds full amount.
        // Approve/self-fund USDC on fork is not possible without deal; use whale only for demonstrating one-sided no-profit? Not needed.
    }
    event log_named_uint(string key, uint256 val);
}
