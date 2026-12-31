// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {Script} from "forge-std/Script.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {console2} from "forge-std/console2.sol";

interface IERC20E {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface IVVSRouterE {
    function swapExactTokensForTokens(uint256 amountIn, uint256 amountOutMin, address[] calldata path, address to, uint256 deadline)
        external
        returns (uint256[] memory amounts);
}

interface IVVSV3RouterE {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

interface ISmartChefE {
    function deposit(uint256 amount) external;
    function withdraw(uint256 amount) external;
    function getPendingReward(address user) external view returns (uint256);
    function userInfo(address user) external view returns (uint256 amount, uint256 rewardDebt);
    function bonusEndBlock() external view returns (uint256);
    function rewardPerBlock() external view returns (uint256);
    function totalStaked() external view returns (uint256);
}

/// @notice EX-54 — Single Finance legacy SmartChef p40 (Cronos, chain id 25).
/// @dev VERDICT NO-GO (24.5-day lock + market/arb risk dominates). Package is complete/guarded.
///      Phase ENTER buys SINGLE with bridged USDC and stakes it before bonusEndBlock.
///      Phase EXIT withdraws and sells after bonusEndBlock.
///      Reads PRIVATE_KEY / PHASE / SPEND_USDC from env (RPC via forge --rpc-url). No keys in files.
contract EX54SingleFinance is Script, StdCheats {
    address constant POOL = 0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68;
    address constant SINGLE = 0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347;
    address constant USDC_B = 0xc21223249CA28397B4B6541dfFaEcC539BfF0c59; // bridged USDC used by VVS SINGLE pair
    address constant USDC_N = 0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D; // native CCTP USDC
    address constant ROUTER = 0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae;
    address constant V3ROUTER = 0x88d6757C6303f94B11Bfd23087383e871B938780;
    uint256 constant BONUS_END = 118192000;
    uint256 constant RPB = 239463000000000000;

    function enter(address to, uint256 spend, uint256 minSingleOut, bool useNativeIn) internal returns (uint256 bought) {
        uint256 amountB = spend;
        if (useNativeIn) {
            IERC20E(USDC_N).approve(V3ROUTER, type(uint256).max);
            amountB = IVVSV3RouterE(V3ROUTER).exactInputSingle(
                IVVSV3RouterE.ExactInputSingleParams({
                    tokenIn: USDC_N,
                    tokenOut: USDC_B,
                    fee: 100,
                    recipient: to,
                    deadline: block.timestamp,
                    amountIn: spend,
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: 0
                })
            );
        }
        require(IERC20E(USDC_B).balanceOf(to) >= amountB, "insufficient USDC_B");
        IERC20E(USDC_B).approve(ROUTER, type(uint256).max);
        address[] memory pathBuy = new address[](2);
        pathBuy[0] = USDC_B;
        pathBuy[1] = SINGLE;
        uint256[] memory amounts = IVVSRouterE(ROUTER).swapExactTokensForTokens(
            amountB, minSingleOut, pathBuy, to, block.timestamp + 1200
        );
        bought = amounts[1];
        IERC20E(SINGLE).approve(POOL, type(uint256).max);
        ISmartChefE(POOL).deposit(bought);
        console2.log("EX54 enter SINGLE_bought", bought);
        (uint256 pooled,) = ISmartChefE(POOL).userInfo(to);
        console2.log("EX54 enter pooled_amount", pooled);
    }

    function exit(address to, uint256 minUsdcOut, bool useNativeOut) internal returns (uint256 outB) {
        (uint256 staked,) = ISmartChefE(POOL).userInfo(to);
        require(staked > 0, "ABORT: no staked SINGLE for signer");
        uint256 preSingle = IERC20E(SINGLE).balanceOf(to);
        ISmartChefE(POOL).withdraw(staked);
        uint256 received = IERC20E(SINGLE).balanceOf(to) - preSingle;
        IERC20E(SINGLE).approve(ROUTER, type(uint256).max);
        address[] memory pathSell = new address[](2);
        pathSell[0] = SINGLE;
        pathSell[1] = USDC_B;
        uint256[] memory amounts = IVVSRouterE(ROUTER).swapExactTokensForTokens(
            received, minUsdcOut, pathSell, to, block.timestamp + 1200
        );
        outB = amounts[1];
        console2.log("EX54 exit SINGLE_received", received);
        console2.log("EX54 exit USDC_B_out", outB);
        if (useNativeOut) {
            IERC20E(USDC_B).approve(V3ROUTER, type(uint256).max);
            uint256 outN = IVVSV3RouterE(V3ROUTER).exactInputSingle(
                IVVSV3RouterE.ExactInputSingleParams({
                    tokenIn: USDC_B,
                    tokenOut: USDC_N,
                    fee: 100,
                    recipient: to,
                    deadline: block.timestamp,
                    amountIn: outB,
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: 0
                })
            );
            console2.log("EX54 exit USDC_N_out", outN);
        }
    }

    function run() external {
        string memory phase = vm.envOr("PHASE", string("ENTER"));
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        uint256 spend = vm.envOr("SPEND_USDC", uint256(490_000_000));
        uint256 minSingleOut = vm.envOr("MIN_SINGLE_OUT", uint256(0));
        uint256 minUsdcOut = vm.envOr("MIN_USDC_OUT", uint256(0));
        bool useNative = vm.envOr("USE_NATIVE_USDC", uint256(1)) != 0;

        require(block.chainid == 25, "ABORT: wrong chain id (expected Cronos 25)");
        require(ISmartChefE(POOL).bonusEndBlock() == BONUS_END, "ABORT: bonusEndBlock changed");
        require(ISmartChefE(POOL).rewardPerBlock() == RPB, "ABORT: rewardPerBlock changed");
        uint256 end = BONUS_END;

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address to = vm.envOr("ATTACKER_ADDRESS", address(0));
        if (to == address(0) && pk != 0) to = vm.addr(pk);
        require(to != address(0), "ABORT: ATTACKER_ADDRESS or PRIVATE_KEY required");

        if (dryRun) {
            require(pk == 0, "DRY_RUN=1: do not supply PRIVATE_KEY");
            deal(USDC_N, to, spend, false);
            deal(USDC_B, to, spend, false);
            vm.startPrank(to);
            if (keccak256(bytes(phase)) == keccak256(bytes("ENTER"))) {
                enter(to, spend, minSingleOut, useNative);
            } else if (keccak256(bytes(phase)) == keccak256(bytes("EXIT"))) {
                // Full lifecycle simulation on local fork: enter, advance to bonusEndBlock, exit.
                enter(to, spend, minSingleOut, useNative);
                vm.roll(end);
                vm.warp(block.timestamp + 2_115_000);
                exit(to, minUsdcOut, useNative);
            } else {
                revert("ABORT: PHASE must be ENTER or EXIT");
            }
            vm.stopPrank();
            return;
        }

        require(pk != 0, "ABORT: PRIVATE_KEY required for broadcast");
        require(to == vm.addr(pk), "ABORT: ATTACKER_ADDRESS != derived key address");
        if (keccak256(bytes(phase)) == keccak256(bytes("ENTER"))) {
            require(block.number < end, "ABORT: bonusEnd already reached; cannot enter");
            require(minSingleOut > 0, "ABORT: set MIN_SINGLE_OUT for broadcast protection");
            uint256 inTok = useNative ? IERC20E(USDC_N).balanceOf(to) : IERC20E(USDC_B).balanceOf(to);
            require(inTok >= spend, "ABORT: insufficient input USDC");
            vm.startBroadcast(pk);
            enter(to, spend, minSingleOut, useNative);
            vm.stopBroadcast();
            console2.log("EX54 broadcast ENTER complete; blocks to bonusEnd", end - block.number);
        } else if (keccak256(bytes(phase)) == keccak256(bytes("EXIT"))) {
            require(block.number >= end, "ABORT: not yet (bonusEndBlock not reached)");
            require(minUsdcOut > 0, "ABORT: set MIN_USDC_OUT for broadcast protection");
            vm.startBroadcast(pk);
            exit(to, minUsdcOut, useNative);
            vm.stopBroadcast();
            console2.log("EX54 broadcast EXIT complete");
        } else {
            revert("ABORT: PHASE must be ENTER or EXIT");
        }
    }
}
