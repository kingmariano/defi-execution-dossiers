// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import "forge-std/StdCheats.sol";
import {console2} from "forge-std/console2.sol";
import {NoxFundExecutor, INoxFund, IERC20} from "../src/NoxFundExecutor.sol";

contract NoxFundBsc is Script, StdCheats {
    uint256 constant CHAIN_ID = 56;
    address constant FUND = 0x433830E36585bdACC840E1caB419C4211bBf13f5;
    address constant USDT = 0x55d398326f99059fF775485246999027B3197955;
    uint256 constant DAY = 1 days;

    function _requireEnv() internal view {
        require(block.chainid == CHAIN_ID, "wrong chain id (expected 56)");
        require(bytes(vm.envString("RPC_URL")).length > 0, "RPC_URL env unset");
    }
    function _liveAvailable() internal view returns (uint256 avail, uint256 bal) {
        (bal, avail, , , , , ) = INoxFund(FUND).contractInfo();
    }
    function _computeBig(uint256 available) internal pure returns (uint256) {
        // Max size such that at day 45 available >= principal + 67.5% ROI: A + 0.75D >= 1.675D => D <= A/0.925
        return (available * 1000) / 925 - 10e18;
    }

    /// @notice Dry-run only: simulates the full 8-address self-referral chain, warp 45 days, claims, exits. No broadcast.
    function runFullSim() external {
        _requireEnv();
        (uint256 bal, uint256 avail, , , , , ) = INoxFund(FUND).contractInfo();
        uint256 bigAmount = vm.envOr("BIG_AMOUNT", _computeBig(avail));
        uint256 total = bigAmount + 7e18;
        address sender = vm.envOr("SENDER_ADDRESS", address(0x000000000000000000000000000000000000bEEF));
        deal(USDT, sender, total, true);
        vm.startPrank(sender);
        NoxFundExecutor exec = new NoxFundExecutor();
        IERC20(USDT).transfer(address(exec), total);
        exec.enter(bigAmount);
        uint256 afterReferral = IERC20(USDT).balanceOf(sender);
        vm.warp(block.timestamp + 45 * DAY + 1);
        exec.exitAll();
        uint256 finalBal = IERC20(USDT).balanceOf(sender);
        console2.log("SIM_BLOCK_NUMBER", block.number);
        console2.log("SIM_CONTRACT_BAL_BEFORE", bal);
        console2.log("SIM_AVAILABLE_BEFORE", avail);
        console2.log("SIM_BIG_AMOUNT", bigAmount);
        console2.log("SIM_TOTAL_INITIAL", total);
        console2.log("SIM_REFERRAL_SWEPT", afterReferral);
        console2.log("SIM_FINAL_OWNER_USDT", finalBal);
        console2.log("SIM_PROFIT_USDT", finalBal - total);
        console2.log("SIM_EXECUTOR", address(exec));
        vm.stopPrank();
    }

    /// @notice Broadcast phase 1: deploy executor, transfer USDT, enter 8-address chain, immediately pull referrals.
    function runEnter() external {
        _requireEnv();
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        (uint256 bal, uint256 avail, , , , , ) = INoxFund(FUND).contractInfo();
        uint256 bigAmount = vm.envOr("BIG_AMOUNT", _computeBig(avail));
        uint256 total = bigAmount + 7e18;
        require(IERC20(USDT).balanceOf(sender) >= total, "insufficient BSC USDT balance");
        vm.startBroadcast(pk);
        NoxFundExecutor exec = new NoxFundExecutor();
        IERC20(USDT).transfer(address(exec), total);
        exec.enter(bigAmount);
        vm.stopBroadcast();
        console2.log("EXECUTOR_ADDRESS", address(exec));
        console2.log("ENTER_BIG_AMOUNT", bigAmount);
        console2.log("ENTER_TOTAL_FUNDED", total);
        console2.log("ENTER_CONTRACT_BAL_BEFORE", bal);
        console2.log("ENTER_AVAILABLE_BEFORE", avail);
        console2.log("ENTER_BLOCK_TIMESTAMP", block.timestamp);
    }

    /// @notice Broadcast optional daily claim of accrued ROI for all actors and sweep to owner.
    function runClaimROI() external {
        _requireEnv();
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address execAddr = vm.envAddress("EXECUTOR_ADDRESS");
        require(execAddr.code.length > 0, "EXECUTOR_ADDRESS has no code");
        address sender = vm.addr(pk);
        uint256 beforeBal = IERC20(USDT).balanceOf(sender);
        vm.startBroadcast(pk);
        NoxFundExecutor(payable(execAddr)).claimROI();
        vm.stopBroadcast();
        console2.log("CLAIM_ROI_RECEIVED", IERC20(USDT).balanceOf(sender) - beforeBal);
    }

    /// @notice Broadcast phase 2 (day >= 45): withdraw big principal + ROI, setup principals, sweep to owner.
    function runExit() external {
        _requireEnv();
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        address execAddr = vm.envAddress("EXECUTOR_ADDRESS");
        require(execAddr.code.length > 0, "EXECUTOR_ADDRESS has no code");
        NoxFundExecutor ex = NoxFundExecutor(payable(execAddr));
        require(ex.enteredAt() > 0, "executor not entered");
        require(block.timestamp >= ex.enteredAt() + 45 days, "45-day principal lock active");
        (uint256 bal, uint256 avail, , , , , ) = INoxFund(FUND).contractInfo();
        uint256 bigDeposit = ex.bigDeposit();
        require(avail >= bigDeposit, "ABORT: available pool < big principal (pool drained)");
        uint256 beforeBal = IERC20(USDT).balanceOf(sender);
        vm.startBroadcast(pk);
        ex.exitAll();
        vm.stopBroadcast();
        uint256 afterBal = IERC20(USDT).balanceOf(sender);
        console2.log("EXIT_BIG_DEPOSIT", bigDeposit);
        console2.log("EXIT_TOTAL_INITIAL", bigDeposit + 7e18);
        console2.log("EXIT_CONTRACT_BAL_BEFORE", bal);
        console2.log("EXIT_AVAILABLE_BEFORE", avail);
        console2.log("EXIT_OWNER_RECEIVED", afterBal - beforeBal);
        console2.log("EXIT_BLOCK_TIMESTAMP", block.timestamp);
    }
}
