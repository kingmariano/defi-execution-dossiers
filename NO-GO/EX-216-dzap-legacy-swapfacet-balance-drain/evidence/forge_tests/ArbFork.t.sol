// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;
import "forge-std/Test.sol";
import "forge-std/console2.sol";
interface IERC20 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); }
interface IDZap {
    struct InputToken { address token; uint256 amount; bytes permit; }
    struct SwapData { address recipient; address from; address to; uint256 fromAmount; uint256 minToAmount; }
    struct SwapExecutionData { string dex; address callTo; address approveTo; bytes swapCallData; bool isDirectTransfer; }
    function swap(bytes32, address, InputToken[] calldata, SwapData[] calldata, SwapExecutionData[] calldata, bool) external payable;
}
interface ISwapRouter02 {
    struct ExactInputSingleParams { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(ExactInputSingleParams calldata p) external payable returns (uint256);
}
contract ArbForkTest is Test {
    address constant D = 0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6;
    address constant ROUTER = 0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45;
    address constant EEE = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;
    address constant USDT0 = 0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9;
    address constant USDC = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831;
    address constant WETH = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant ATT = address(0x000000000000000000000000000000000000a11c);
    function setUp() public { vm.createSelectFork("https://arb1.arbitrum.io/rpc", 536392681); }
    function _drain(address tok) internal returns (uint256 amt) {
        amt = IERC20(tok).balanceOf(D);
        IDZap.InputToken[] memory ins = new IDZap.InputToken[](0);
        IDZap.SwapData[] memory sd = new IDZap.SwapData[](1);
        sd[0] = IDZap.SwapData(ATT, tok, EEE, amt, 0);
        IDZap.SwapExecutionData[] memory ex = new IDZap.SwapExecutionData[](1);
        ex[0] = IDZap.SwapExecutionData("uniswap", ROUTER, ROUTER, hex"deadbeef", false);
        vm.prank(ATT);
        IDZap(D).swap(bytes32(uint256(1)), ATT, ins, sd, ex, true);
        require(IERC20(tok).balanceOf(ATT) == amt, "drain fail");
    }
    function test_Arb_USDT0_WETH_Exit() public {
        uint256 u = IERC20(USDT0).balanceOf(D);
        uint256 w = IERC20(WETH).balanceOf(D);
        console2.log("diamond USDT0", u);
        console2.log("diamond WETH", w);
        _drain(USDT0);
        _drain(WETH);
        vm.startPrank(ATT);
        IERC20(USDT0).approve(ROUTER, type(uint256).max);
        IERC20(WETH).approve(ROUTER, type(uint256).max);
        uint256 out1 = ISwapRouter02(ROUTER).exactInputSingle(ISwapRouter02.ExactInputSingleParams(USDT0, USDC, 100, ATT, u, 0, 0));
        uint256 out2 = ISwapRouter02(ROUTER).exactInputSingle(ISwapRouter02.ExactInputSingleParams(WETH, USDC, 500, ATT, w, 0, 0));
        vm.stopPrank();
        console2.log("USDT0->USDC out", out1);
        console2.log("WETH->USDC out", out2);
        require(out1 > 0 && out2 > 0, "swap fail");
    }
}
