// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";

interface IERC20B {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface ISwapRouter02 {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
struct FeeParams {
    uint16 feeBps;
    bool feeFromInput;
    address treasury;
    address referrer;
    uint16 referrerShareBps;
    uint256 quotedOutNet;
    uint16 surplusShareBps;
}
interface IHelmRouter {
    function swapExactInput(
        address tokenIn, address tokenOut, uint256 amountIn, uint256 minAmountOutNet,
        address target, bytes calldata data, address recipient, FeeParams calldata fee
    ) external payable returns (uint256 amountOutNet);
}

contract HelmRoundTripTest is Test {
    address constant ROUTER = 0xB8da0dc565232632281738Bc0237409673D91487;
    address constant TREASURY = 0xF0932924BFefb6405823D27fc1E53AF0986Ef237;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant SWAP_ROUTER = 0x2626664c2603336E57B271c5C0b26F421741e481;
    uint256 pin;
    receive() external payable {}

    function setUp() public {
        pin = vm.envOr("PIN_BLOCK", uint256(74761656));
        vm.createSelectFork("base", pin);
    }

    function _route(address tokenIn, address tokenOut, uint256 amountIn) internal pure returns (bytes memory) {
        return abi.encodeCall(ISwapRouter02.exactInputSingle, (ISwapRouter02.ExactInputSingleParams({
            tokenIn: tokenIn, tokenOut: tokenOut, fee: 500, recipient: ROUTER,
            amountIn: amountIn, amountOutMinimum: 0, sqrtPriceLimitX96: 0
        })));
    }

    function _roundTrip(uint16 feeBps, uint256 startUsdc) internal returns (uint256 endUsdc, uint256 feePaidUsdcEquiv, uint256 wethOutFirstLeg) {
        deal(USDC, address(this), startUsdc);
        IERC20B(USDC).approve(ROUTER, type(uint256).max);
        IERC20B(WETH).approve(ROUTER, type(uint256).max);
        uint256 treasuryBefore = IERC20B(USDC).balanceOf(TREASURY) + IERC20B(WETH).balanceOf(TREASURY);
        FeeParams memory fp = FeeParams(feeBps, true, TREASURY, address(0), 0, 0, 0);
        // Leg 1: USDC -> WETH through Helm router with chosen fee
        uint256 wethBefore = IERC20B(WETH).balanceOf(address(this));
        uint256 fee1 = (startUsdc * feeBps) / 10_000;
        IHelmRouter(ROUTER).swapExactInput(USDC, WETH, startUsdc, 0, SWAP_ROUTER, _route(USDC, WETH, startUsdc - fee1), address(this), fp);
        wethOutFirstLeg = IERC20B(WETH).balanceOf(address(this)) - wethBefore;
        // Leg 2: WETH -> USDC through Helm router with same fee
        uint256 usdcBefore = IERC20B(USDC).balanceOf(address(this));
        uint256 fee2 = (wethOutFirstLeg * feeBps) / 10_000;
        IHelmRouter(ROUTER).swapExactInput(WETH, USDC, wethOutFirstLeg, 0, SWAP_ROUTER, _route(WETH, USDC, wethOutFirstLeg - fee2), address(this), fp);
        endUsdc = IERC20B(USDC).balanceOf(address(this)) - usdcBefore;
        feePaidUsdcEquiv = 0; // measured separately below
    }

    function test_roundTrip_bypass3bps_vs_honest25bps() public {
        uint256 start = 100_000e6; // 100,000 USDC (dossier scale)
        uint256 snap = vm.snapshotState();
        (uint256 end3,,) = _roundTrip(3, start);
        emit log_named_uint("pin", pin);
        emit log_named_uint("start USDC", start);
        emit log_named_uint("end USDC feeBps=3", end3);
        int256 pnl3 = int256(end3) - int256(start);
        emit log_named_int("absolute net USDC feeBps=3 (raw)", pnl3);
        assertLt(end3, start, "bypass roundtrip must lose absolute value");
        vm.revertToState(snap);
        (uint256 end25,,) = _roundTrip(25, start);
        emit log_named_uint("end USDC feeBps=25", end25);
        int256 pnl25 = int256(end25) - int256(start);
        emit log_named_int("absolute net USDC feeBps=25 (raw)", pnl25);
        assertLt(end25, end3, "honest fee worse");
        assertLt(end25, start, "honest roundtrip must lose");
        emit log_named_int("relative saving from bypass (raw USDC)", int256(end3)-int256(end25));

        // Also single-leg mark-to-market: 100k USDC -> WETH; compare WETH value via direct Uni quote
        vm.revertToState(snap);
        deal(USDC, address(this), start);
        IERC20B(USDC).approve(ROUTER, type(uint256).max);
        uint256 wethBefore = IERC20B(WETH).balanceOf(address(this));
        FeeParams memory fp = FeeParams(3, true, TREASURY, address(0), 0, 0, 0);
        uint256 fee1 = (start * 3) / 10_000;
        IHelmRouter(ROUTER).swapExactInput(USDC, WETH, start, 0, SWAP_ROUTER, _route(USDC, WETH, start - fee1), address(this), fp);
        uint256 wethOut = IERC20B(WETH).balanceOf(address(this)) - wethBefore;
        emit log_named_uint("single-leg WETH out for 100k USDC (feeBps=3)", wethOut);
    }
}
