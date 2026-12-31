// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import "forge-std/Test.sol";

interface IERC20M { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); }
interface IBNBStake {
    function invest(address referrer, uint8 plan) external payable;
    function withdraw() external;
    function getPercent(uint8 plan) external view returns (uint256);
    function getUserDividends(address user) external view returns (uint256);
    function totalStaked() external view returns (uint256);
    function owner() external view returns (address);
    function startUNIX() external view returns (uint256);
    function INVEST_MIN_AMOUNT() external view returns (uint256);
    function getResult(uint8 plan, uint256 deposit) external view returns (uint256 percent, uint256 profit, uint256 finish);
}
interface IBNBFactorV3 {
    function invest(address referrer, uint8 plan) external payable;
    function compound() external;
    function withdraw() external;
    function started() external view returns (bool);
    function totalInvested() external view returns (uint256);
    function getContractBalance() external view returns (uint256);
    function getUserDividends(address user) external view returns (uint256);
    function getUserReferralBonus(address user) external view returns (uint256);
    function getUserAmountOfDeposits(address user) external view returns (uint256);
    function getUserDepositInfo(address user, uint256 index) external view returns (uint8 plan, uint256 percent, uint256 amount, uint256 start, uint256 finish);
    function getPlanInfo(uint8 plan) external view returns (uint256 time, uint256 percent);
}
interface IAavePoolM { function flashLoanSimple(address receiverAddress, address asset, uint256 amount, bytes calldata params, uint16 referralCode) external; function FLASHLOAN_PREMIUM_TOTAL() external view returns (uint128); }

contract FreshMCMTest is Test {
    address constant BNB_FACTOR_V3 = 0xB91Ffc5a421D636D24654f3A68c12F62103CD364;
    address constant POLY_STAKE = 0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181;
    uint256 constant BSC_PIN = 141291800;
    uint256 constant POLY_PIN = 99629000;
    address constant BSC_AAVE = 0x6807dc923806fE8Fd134338EABCA509979a7e0cB;
    address constant POLY_AAVE = 0x794a61358D6845594F94dc1DB02A252b5b4814aD;
    address constant WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant WPOL = 0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270;
    address constant aWBNB = 0x9B00a09492a626678E5A3009982191586C444Df9;
    address constant aWPOL = 0x6d80113e533a2C0fe82EaBD35f1875DcEA89Ea97;
    address attacker = address(0x000000000000000000000000000000000000bEEF);
    address helper = makeAddr("helper");
    uint256 lastPremium;
    address lastAsset;

    function executeOperation(address asset, uint256 amount, uint256 premium, address, bytes calldata) external returns(bool) {
        lastPremium = premium; lastAsset = asset;
        IERC20M(asset).approve(msg.sender, amount + premium);
        return true;
    }

    function test_bnbFactor_fresh_optimized() public {
        vm.createSelectFork(vm.envString("BSC_RPC"), BSC_PIN);
        IBNBFactorV3 factor = IBNBFactorV3(BNB_FACTOR_V3);
        assertTrue(factor.started());
        uint256 poolBefore = BNB_FACTOR_V3.balance;
        emit log_named_uint("pool before", poolBefore);
        assertEq(poolBefore, 62_296_019_716_426_339);
        vm.deal(attacker, 0.01 ether);
        vm.prank(attacker); factor.invest{value: 0.01 ether}(address(0), 0);
        vm.deal(helper, 0.01 ether);
        vm.prank(helper); factor.invest{value: 0.01 ether}(attacker, 1);
        uint256 poolAfterDeposits = BNB_FACTOR_V3.balance;
        emit log_named_uint("pool after deposits", poolAfterDeposits);
        assertEq(poolAfterDeposits, 81_096_019_716_426_339);
        for (uint256 i; i < 65; i++) {
            vm.warp(block.timestamp + 3 days);
            vm.prank(attacker); factor.compound();
        }
        uint256 t0 = block.timestamp;
        uint256 bonus = factor.getUserReferralBonus(attacker);
        // binary search max final wait in [0, 3 days] satisfying div + bonus + 4%*div <= pool
        uint256 lo = 0; uint256 hi = 3 days;
        while (lo < hi) {
            uint256 mid = (lo + hi + 1) / 2;
            vm.warp(t0 + mid);
            uint256 div = factor.getUserDividends(attacker);
            uint256 devFee = (div * 40) / 1000;
            if (div + bonus + devFee <= poolAfterDeposits) lo = mid; else hi = mid - 1;
        }
        vm.warp(t0 + lo);
        uint256 div = factor.getUserDividends(attacker);
        uint256 devFee = (div * 40) / 1000;
        emit log_named_uint("final wait seconds", lo);
        emit log_named_uint("div", div);
        emit log_named_uint("bonus", bonus);
        emit log_named_uint("devFee", devFee);
        emit log_named_uint("sum", div + bonus + devFee);
        uint256 before = attacker.balance;
        vm.prank(attacker); factor.withdraw();
        uint256 received = attacker.balance - before;
        emit log_named_uint("received", received);
        int256 net = int256(received) - 0.02 ether;
        emit log_named_int("net vs 0.02", net);
        emit log_named_uint("pool after", BNB_FACTOR_V3.balance);
        assertGt(net, 0.05 ether);
        assertLt(BNB_FACTOR_V3.balance, 1e15);
    }

    function test_bnbFactor_plan1_cutoff_negative() public {
        vm.createSelectFork(vm.envString("BSC_RPC"), BSC_PIN);
        IBNBFactorV3 factor = IBNBFactorV3(BNB_FACTOR_V3);
        vm.deal(attacker, 0.01 ether);
        vm.prank(attacker); factor.invest{value: 0.01 ether}(address(0), 1);
        vm.deal(helper, 0.01 ether);
        vm.prank(helper); factor.invest{value: 0.01 ether}(attacker, 1);
        vm.warp(block.timestamp + 40 days);
        uint256 div = factor.getUserDividends(attacker);
        uint256 bonus = factor.getUserReferralBonus(attacker);
        emit log_named_uint("plan1 40d div capped", div);
        emit log_named_uint("plan1 bonus", bonus);
        uint256 before = attacker.balance;
        vm.prank(attacker); factor.withdraw();
        uint256 received = attacker.balance - before;
        int256 net = int256(received) - 0.02 ether;
        emit log_named_uint("plan1 received", received);
        emit log_named_int("plan1 net vs 0.02", net);
        assertLt(net, 0);
    }

    function test_bnbFactor_immediate_withdraw_reverts() public {
        vm.createSelectFork(vm.envString("BSC_RPC"), BSC_PIN);
        IBNBFactorV3 factor = IBNBFactorV3(BNB_FACTOR_V3);
        vm.deal(attacker, 0.01 ether);
        vm.prank(attacker); factor.invest{value: 0.01 ether}(address(0), 0);
        vm.prank(attacker);
        vm.expectRevert("User has no dividends");
        factor.withdraw();
    }

    function test_polyStake_fresh_6h() public {
        vm.createSelectFork(vm.envString("POLY_RPC"), POLY_PIN);
        IBNBStake stake = IBNBStake(POLY_STAKE);
        uint256 poolBefore = POLY_STAKE.balance;
        emit log_named_uint("poly pool before", poolBefore);
        emit log_named_uint("getPercent0", stake.getPercent(0));
        assertEq(poolBefore, 6_832_140_625_000_000_000);
        vm.deal(attacker, 10 ether);
        uint256 attackerBefore = attacker.balance;
        vm.prank(attacker); stake.invest{value: 10 ether}(address(0), 0);
        assertEq(POLY_STAKE.balance, 15_032_140_625_000_000_000);
        vm.warp(block.timestamp + 6 hours);
        uint256 div = stake.getUserDividends(attacker);
        emit log_named_uint("6h div", div);
        uint256 p0 = stake.getPercent(0);
        emit log_named_uint("getPercent0 after 6h", p0);
        vm.prank(attacker); stake.withdraw();
        uint256 net = attacker.balance - attackerBefore;
        emit log_named_uint("6h attacker net", net);
        emit log_named_uint("6h pool after", POLY_STAKE.balance);
        assertGt(net, 4.9 ether);
    }

    function test_polyStake_7h_caps_to_full_pool() public {
        vm.createSelectFork(vm.envString("POLY_RPC"), POLY_PIN);
        IBNBStake stake = IBNBStake(POLY_STAKE);
        vm.deal(attacker, 10 ether);
        uint256 attackerBefore = attacker.balance;
        vm.prank(attacker); stake.invest{value: 10 ether}(address(0), 0);
        vm.warp(block.timestamp + 7 hours);
        uint256 div = stake.getUserDividends(attacker);
        emit log_named_uint("7h raw div", div);
        vm.prank(attacker); stake.withdraw();
        uint256 net = attacker.balance - attackerBefore;
        emit log_named_uint("7h net POL", net);
        emit log_named_uint("7h pool after", POLY_STAKE.balance);
        assertEq(POLY_STAKE.balance, 0);
        assertEq(net, 5_032_140_625_000_000_000);
    }

    function test_polyStake_negative_controls() public {
        vm.createSelectFork(vm.envString("POLY_RPC"), POLY_PIN);
        IBNBStake stake = IBNBStake(POLY_STAKE);
        vm.deal(attacker, 10 ether);
        vm.prank(attacker); stake.invest{value: 10 ether}(address(0), 0);
        vm.prank(attacker);
        vm.expectRevert("User has no dividends");
        stake.withdraw();
        vm.deal(attacker, 9.999 ether);
        vm.prank(attacker);
        vm.expectRevert();
        stake.invest{value: 9.999 ether}(address(0), 0);
    }

    function test_aave_bsc_flashloan_002WBNB() public {
        vm.createSelectFork(vm.envString("BSC_RPC"), BSC_PIN);
        emit log_named_uint("BSC premium bps", IAavePoolM(BSC_AAVE).FLASHLOAN_PREMIUM_TOTAL());
        emit log_named_uint("aWBNB underlying available", IERC20M(WBNB).balanceOf(aWBNB));
        deal(WBNB, address(this), 0.001 ether);
        uint256 beforeBal = IERC20M(WBNB).balanceOf(address(this));
        IAavePoolM(BSC_AAVE).flashLoanSimple(address(this), WBNB, 0.02 ether, "", 0);
        emit log_named_uint("WBNB premium paid", lastPremium);
        emit log_named_uint("net WBNB after repay", beforeBal - IERC20M(WBNB).balanceOf(address(this)));
        assertEq(lastPremium, 10_000_000_000_000);
    }

    function test_aave_poly_flashloan_10WPOL() public {
        vm.createSelectFork(vm.envString("POLY_RPC"), POLY_PIN);
        emit log_named_uint("Poly premium bps", IAavePoolM(POLY_AAVE).FLASHLOAN_PREMIUM_TOTAL());
        emit log_named_uint("aWPOL underlying available", IERC20M(WPOL).balanceOf(aWPOL));
        deal(WPOL, address(this), 0.1 ether);
        IAavePoolM(POLY_AAVE).flashLoanSimple(address(this), WPOL, 10 ether, "", 0);
        emit log_named_uint("WPOL premium paid for 10 WPOL", lastPremium);
        assertEq(lastPremium, 0.005 ether);
    }

    function test_bnbFactor_daily_accelerated_path() public {
        vm.createSelectFork(vm.envString("BSC_RPC"), BSC_PIN);
        IBNBFactorV3 factor = IBNBFactorV3(BNB_FACTOR_V3);
        uint256 tstart = block.timestamp;
        vm.deal(attacker, 0.01 ether);
        vm.prank(attacker); factor.invest{value: 0.01 ether}(address(0), 0);
        vm.deal(helper, 0.01 ether);
        vm.prank(helper); factor.invest{value: 0.01 ether}(attacker, 1);
        uint256 poolAfterDeposits = BNB_FACTOR_V3.balance;
        uint256 bonus = factor.getUserReferralBonus(attacker);
        for (uint256 i; i < 188; i++) {
            vm.warp(block.timestamp + 1 days);
            vm.prank(attacker); factor.compound();
        }
        uint256 tAfter = block.timestamp;
        uint256 lo = 0; uint256 hi = 3 days;
        while (lo < hi) {
            uint256 mid = (lo + hi + 1) / 2;
            vm.warp(tAfter + mid);
            uint256 d = factor.getUserDividends(attacker);
            if (d + bonus + (d * 40) / 1000 <= poolAfterDeposits) lo = mid; else hi = mid - 1;
        }
        vm.warp(tAfter + lo);
        uint256 div = factor.getUserDividends(attacker);
        uint256 before = attacker.balance;
        vm.prank(attacker); factor.withdraw();
        uint256 received = attacker.balance - before;
        emit log_named_uint("daily compounds", 188);
        emit log_named_uint("daily total seconds", block.timestamp - tstart);
        emit log_named_uint("daily final wait", lo);
        emit log_named_uint("daily div", div);
        emit log_named_uint("daily received", received);
        emit log_named_int("daily net vs 0.02", int256(received) - 0.02 ether);
        assertGt(int256(received) - 0.02 ether, 0.058 ether);
        assertLt(block.timestamp - tstart, 191 days);
    }
}
