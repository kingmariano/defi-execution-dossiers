// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Script.sol";
import "forge-std/StdCheats.sol";
import {console2} from "forge-std/console2.sol";
import {ShprdExecutor, IERC20} from "../src/ShprdExecutor.sol";

contract ShprdArb is Script, StdCheats {
    uint256 constant CHAIN_ID = 42161;
    address constant USDC = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831;
    address constant VAULT = 0x963DB1F54b9C2a72B9441d188BdB9A6A20764117;
    uint256 constant DEFAULT_AMOUNT = 150_000_000; // 150 USDC (6 decimals)

    function _requireEnv() internal view {
        require(block.chainid == CHAIN_ID, "wrong chain id (expected 42161)");
        require(bytes(vm.envString("RPC_URL")).length > 0, "RPC_URL env unset");
    }

    function _minLusdOut(uint256 usdcAmount) internal pure returns (uint256) {
        // 97% of 1:1, with USDC 6 -> LUSD 18 decimals
        return (usdcAmount * 1e12 * 97) / 100;
    }

    /// @notice Dry-run only: funds a simulated sender, deploys in-memory, enters, warps 1s, exits. No broadcast.
    function runFullSim() external {
        _requireEnv();
        uint256 amount = vm.envOr("AMOUNT_USDC", DEFAULT_AMOUNT);
        address sender = vm.envOr("SENDER_ADDRESS", address(0x000000000000000000000000000000000000bEEF));
        deal(USDC, sender, amount, true);
        vm.startPrank(sender);
        ShprdExecutor exec = new ShprdExecutor();
        IERC20(USDC).approve(address(exec), amount);
        (uint256 lusdOut, uint256 shares) = exec.enter(amount, _minLusdOut(amount));
        uint256 enterTs = block.timestamp;
        vm.warp(block.timestamp + 1);
        uint256 finalUsdc = exec.exit(amount);
        console2.log("SIM_SENDER", sender);
        console2.log("SIM_EXECUTOR", address(exec));
        console2.log("SIM_AMOUNT_USDC_RAW", amount);
        console2.log("SIM_LUSD_OUT", lusdOut);
        console2.log("SIM_SHARES", shares);
        console2.log("SIM_FINAL_USDC_RAW", finalUsdc);
        console2.log("SIM_PROFIT_USDC_RAW", finalUsdc - amount);
        console2.log("SIM_ENTER_TS", enterTs);
        console2.log("SIM_EXIT_TS", block.timestamp);
        vm.stopPrank();
    }

    /// @notice Broadcast phase 1: deploy executor, approve USDC, enter.
    function runEnter() external {
        _requireEnv();
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        uint256 amount = vm.envOr("AMOUNT_USDC", DEFAULT_AMOUNT);
        require(IERC20(USDC).balanceOf(sender) >= amount, "insufficient USDC balance");
        vm.startBroadcast(pk);
        ShprdExecutor exec = new ShprdExecutor();
        IERC20(USDC).approve(address(exec), amount);
        (uint256 lusdOut, uint256 shares) = exec.enter(amount, _minLusdOut(amount));
        vm.stopBroadcast();
        console2.log("EXECUTOR_ADDRESS", address(exec));
        console2.log("ENTER_AMOUNT_USDC_RAW", amount);
        console2.log("ENTER_LUSD_OUT", lusdOut);
        console2.log("ENTER_SHARES", shares);
        console2.log("ENTER_BLOCK_TIMESTAMP", block.timestamp);
    }

    /// @notice Broadcast phase 2: call exit() on an already-entered executor. Wait for timestamp > deposit timestamp.
    function runExit() external {
        _requireEnv();
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address execAddr = vm.envAddress("EXECUTOR_ADDRESS");
        require(execAddr.code.length > 0, "EXECUTOR_ADDRESS has no code");
        uint256 minFinal = vm.envOr("MIN_FINAL_USDC_RAW", vm.envOr("AMOUNT_USDC", DEFAULT_AMOUNT));
        if (vm.envExists("ENTER_TIMESTAMP")) {
            require(block.timestamp > vm.envUint("ENTER_TIMESTAMP"), "block.timestamp not past ENTER_TIMESTAMP");
        }
        vm.startBroadcast(pk);
        uint256 out = ShprdExecutor(payable(execAddr)).exit(minFinal);
        vm.stopBroadcast();
        console2.log("EXIT_FINAL_USDC_RAW", out);
        console2.log("EXIT_MIN_FINAL_USDC_RAW", minFinal);
        console2.log("EXIT_BLOCK_TIMESTAMP", block.timestamp);
    }
}
