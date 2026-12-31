// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {console2} from "forge-std/console2.sol";

interface IERC20V {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

interface IVooiStaking {
    function stake(uint256 amount) external;
    function withdraw(uint256 amount) external;
    function cancelWithdraw() external;
    function claimWithdraw() external;
    function compound() external;
    function exit() external;
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function getAccumulatedReward(address) external view returns (uint256);
    function withdrawRequests(address) external view returns (uint256 amount, uint256 availableTimestamp);
    function targetRewardApr() external view returns (uint256);
    function rewardRate() external view returns (uint256);
    function rewardPerToken() external view returns (uint256);
    function rewardPerTokenStored() external view returns (uint256);
    function cooldownPeriod() external view returns (uint256);
    function rewardBuffer() external view returns (uint256);
    function owner() external view returns (address);
    function paused() external view returns (bool);
    function stakingToken() external view returns (address);
    function setRewardRate(uint256) external;
    function setRewardBuffer(uint256) external;
    function setCooldownPeriod(uint256) external;
    function recoverERC20(address, uint256) external;
    function pause() external;
    function unpause() external;
    function initialize(address, address) external;
    function transfer(address, uint256) external returns (bool);
}

contract VooiFreshTest is Test {
    uint256 constant PIN = 26_740_323;
    address constant VOOI = 0xb31561F0e2aaC72406103b1926356D756F07A481;
    address constant STAKING = 0xC02aCddce5A54E47615c2B908707d79eCd188373;
    address constant TOP = 0x0f12bE58A5B44860F2C1C0415eE8F27e50cfbb87;
    address constant ATTACKER = address(uint160(0xF00D));
    uint256 constant W_PENDING = 257_780_992_743_388_471_671_561;
    uint256 constant P = 59_822_306_873_029_302_354_793; // exact Kyber buy300 output VOOI (~$300)
    uint256 constant T = 110 days;
    uint256 constant COOLDOWN = 7 days;

    function _forkRpc() internal view returns (string memory) {
        return vm.envString("FORK_RPC_URL");
    }

    function setUp() public {
        vm.createSelectFork(_forkRpc(), PIN);
    }

    function test_live_state() public {
        uint256 B = IERC20V(VOOI).balanceOf(STAKING);
        uint256 S = IVooiStaking(STAKING).totalSupply();
        uint256 surplus = B - S - W_PENDING;
        console2.log("pin block", block.number);
        console2.log("B", B);
        console2.log("S", S);
        console2.log("W", W_PENDING);
        console2.log("B-S", B - S);
        console2.log("true surplus", surplus);
        console2.log("top reward", IVooiStaking(STAKING).getAccumulatedReward(TOP));
        console2.log("apr", IVooiStaking(STAKING).targetRewardApr());
        console2.log("rewardBuffer", IVooiStaking(STAKING).rewardBuffer());
        console2.log("cooldown", IVooiStaking(STAKING).cooldownPeriod());
        console2.log("paused", IVooiStaking(STAKING).paused());
        assertEq(IVooiStaking(STAKING).owner(), 0xa33B473770aFf999Dd661F819F0D5AF101482cA0);
        assertFalse(IVooiStaking(STAKING).paused());
        assertEq(IVooiStaking(STAKING).targetRewardApr(), 2000);
        assertEq(IVooiStaking(STAKING).rewardBuffer(), 0);
        assertEq(IVooiStaking(STAKING).cooldownPeriod(), 7 days);
        assertGt(B, S + W_PENDING);
        // accrued rewards exceed true surplus
        assertGt(IVooiStaking(STAKING).getAccumulatedReward(TOP), surplus);
    }

    function test_fresh_attacker_110d_path() public {
        uint256 B0 = IERC20V(VOOI).balanceOf(STAKING);
        uint256 S0 = IVooiStaking(STAKING).totalSupply();
        uint256 surplus0 = B0 - S0 - W_PENDING;
        uint256 rate = IVooiStaking(STAKING).rewardRate();
        deal(VOOI, ATTACKER, P);
        vm.startPrank(ATTACKER);
        IERC20V(VOOI).approve(STAKING, P);
        IVooiStaking(STAKING).stake(P);
        vm.stopPrank();
        assertEq(IVooiStaking(STAKING).balanceOf(ATTACKER), P);
        assertEq(IERC20V(VOOI).balanceOf(STAKING), B0 + P);
        assertEq(IVooiStaking(STAKING).totalSupply(), S0 + P);

        uint256 t0 = block.timestamp;
        vm.warp(t0 + T);
        uint256 reward = IVooiStaking(STAKING).getAccumulatedReward(ATTACKER);
        uint256 expected = P * T * rate / 1e18;
        console2.log("T seconds", T);
        console2.log("reward accrued", reward);
        console2.log("expected reward", expected);
        assertApproxEqAbs(reward, expected, 2);
        // guard headroom check: reward <= B-S (262,200 VOOI)
        assertLt(reward, B0 - S0);

        vm.prank(ATTACKER);
        IVooiStaking(STAKING).exit();
        (uint256 reqAmt, uint256 reqTs) = IVooiStaking(STAKING).withdrawRequests(ATTACKER);
        console2.log("withdraw request amount", reqAmt);
        console2.log("available timestamp", reqTs);
        assertEq(reqAmt, reward + P);
        assertEq(reqTs, block.timestamp + COOLDOWN);

        // Early claim reverts
        vm.prank(ATTACKER);
        vm.expectRevert();
        IVooiStaking(STAKING).claimWithdraw();

        vm.warp(reqTs + 1);
        uint256 before = IERC20V(VOOI).balanceOf(ATTACKER);
        vm.prank(ATTACKER);
        IVooiStaking(STAKING).claimWithdraw();
        uint256 got = IERC20V(VOOI).balanceOf(ATTACKER) - before;
        console2.log("claimed VOOI", got);
        assertEq(got, reward + P);
        uint256 B1 = IERC20V(VOOI).balanceOf(STAKING);
        uint256 S1 = IVooiStaking(STAKING).totalSupply();
        console2.log("B1", B1);
        console2.log("S1", S1);
        uint256 surplusAfter = B1 > S1 + W_PENDING ? B1 - S1 - W_PENDING : 0;
        console2.log("surplus before", surplus0);
        console2.log("surplus after", surplusAfter);
        assertEq(S1, S0);
        assertEq(B1, B0 - reward);
        assertEq(surplusAfter, surplus0 > reward ? surplus0 - reward : 0);
        console2.log("profit VOOI", reward);
    }

    function test_transferRestricted() public {
        address a = address(0xABCD);
        deal(VOOI, a, 1000e18);
        vm.prank(a);
        IERC20V(VOOI).approve(STAKING, 1000e18);
        vm.prank(a);
        IVooiStaking(STAKING).stake(1000e18);
        vm.prank(a);
        vm.expectRevert();
        IVooiStaking(STAKING).transfer(ATTACKER, 1e18);
    }

    function test_attacker_cannot_compound_for_top() public {
        uint256 topRewardBefore = IVooiStaking(STAKING).getAccumulatedReward(TOP);
        uint256 topBalBefore = IVooiStaking(STAKING).balanceOf(TOP);
        vm.prank(ATTACKER);
        IVooiStaking(STAKING).compound(); // credits attacker's own (zero) reward only
        assertEq(IVooiStaking(STAKING).getAccumulatedReward(TOP), topRewardBefore);
        assertEq(IVooiStaking(STAKING).balanceOf(TOP), topBalBefore);
        assertEq(IVooiStaking(STAKING).balanceOf(ATTACKER), 0);
    }

    function test_ownerOnly_and_pause_risk() public {
        vm.startPrank(ATTACKER);
        vm.expectRevert();
        IVooiStaking(STAKING).setRewardRate(0);
        vm.expectRevert();
        IVooiStaking(STAKING).setRewardBuffer(1);
        vm.expectRevert();
        IVooiStaking(STAKING).setCooldownPeriod(1);
        vm.expectRevert();
        IVooiStaking(STAKING).pause();
        vm.expectRevert();
        IVooiStaking(STAKING).recoverERC20(VOOI, 1);
        vm.expectRevert();
        IVooiStaking(STAKING).initialize(ATTACKER, VOOI);
        vm.stopPrank();
        // owner pause blocks all exits (counterparty risk)
        vm.prank(0xa33B473770aFf999Dd661F819F0D5AF101482cA0);
        IVooiStaking(STAKING).pause();
        deal(VOOI, ATTACKER, 1000e18);
        vm.startPrank(ATTACKER);
        IERC20V(VOOI).approve(STAKING, 1000e18);
        vm.expectRevert();
        IVooiStaking(STAKING).stake(1000e18);
        vm.stopPrank();
    }
}
