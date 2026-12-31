// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
interface IERC20 { function balanceOf(address) external view returns(uint256); function transfer(address,uint256) external returns(bool); function approve(address,uint256) external returns(bool); }
interface ICamelotV2Pair { function token0() external view returns(address); function token1() external view returns(address); function getReserves() external view returns(uint112,uint112,uint32); function swap(uint256,uint256,address,bytes calldata) external; }
interface ICamelotV3Router {
    struct ExactInputSingleParams { address tokenIn; address tokenOut; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 limitSqrtPrice; }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns(uint256 amountOut);
}
interface IUniV3Router {
    struct ExactInputSingleParams { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns(uint256 amountOut);
}
contract SwapTests is Test {
    address constant WETH=0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant GMX=0xfc5A1A6EB076a2C7aD06eD22C90d7E710E35ad0a;
    address constant GNS=0x18c11FD286C5EC11c3b683Caa813B77f5163A122;
    address constant DPX=0x6C2C06790b3E3E3c38e12Ee22F8183b37a13EE55;
    address constant VELA=0x088cd8f5eF3652623c22D48b1605DCfE860Cd704;
    address constant VELA_PAIR=0x4c0A68dd92449Fc06c1A651E9eb1dFfB61D64e18;
    address constant DPX_PAIR=0x0C1Cf6883efA1B496B01f654E247B9b419873054;
    address constant CAM_V3_ROUTER=0x1F721E2E82F6676FCE4eA07A5958cF098D339e18;
    address constant UNI_ROUTER=0xE592427A0AEce92De3Edee1F18E0157C05861564;
    function setUp() public { vm.createSelectFork(vm.envString("FORK_URL"), vm.envUint("FORK_BLOCK")); }
    function test_camelot_v2_swap_vela() public {
        deal(WETH, address(this), 1 ether);
        uint256 want=1000e18;
        (uint112 r0,uint112 r1,)=ICamelotV2Pair(VELA_PAIR).getReserves();
        // r0 VELA, r1 WETH; fee 0.3%
        uint256 amountIn = uint256(want)*uint256(r1)*1000/((uint256(r0)-want)*997)+1;
        emit log_named_uint("amountInWETH", amountIn);
        IERC20(WETH).transfer(VELA_PAIR, amountIn);
        ICamelotV2Pair(VELA_PAIR).swap(want,0,address(this),"");
        emit log_named_uint("velaGot", IERC20(VELA).balanceOf(address(this)));
        assertEq(IERC20(VELA).balanceOf(address(this)), want);
    }
    function test_sushi_swap_dpx() public {
        deal(WETH, address(this), 1 ether);
        uint256 want=30000e18;
        (uint112 r0,uint112 r1,)=ICamelotV2Pair(DPX_PAIR).getReserves();
        uint256 amountIn = uint256(want)*uint256(r1)*1000/((uint256(r0)-want)*997)+1;
        emit log_named_uint("amountInWETH", amountIn);
        IERC20(WETH).transfer(DPX_PAIR, amountIn);
        ICamelotV2Pair(DPX_PAIR).swap(want,0,address(this),"");
        emit log_named_uint("dpxGot", IERC20(DPX).balanceOf(address(this)));
        assertEq(IERC20(DPX).balanceOf(address(this)), want);
    }
    function test_camelot_v3_buy_gns() public {
        deal(WETH, address(this), 1 ether);
        IERC20(WETH).approve(CAM_V3_ROUTER, type(uint256).max);
        uint256 out=ICamelotV3Router(CAM_V3_ROUTER).exactInputSingle(ICamelotV3Router.ExactInputSingleParams({
            tokenIn: WETH, tokenOut: GNS, recipient: address(this), deadline: block.timestamp, amountIn: 0.00025 ether, amountOutMinimum: 0, limitSqrtPrice: 0
        }));
        emit log_named_uint("gnsOut", out);
        emit log_named_uint("gnsBal", IERC20(GNS).balanceOf(address(this)));
        assertGt(out,0);
    }
    function test_uni_v3_sell_gmx() public {
        deal(GMX, address(this), 10 ether);
        IERC20(GMX).approve(UNI_ROUTER, type(uint256).max);
        uint256 out=IUniV3Router(UNI_ROUTER).exactInputSingle(IUniV3Router.ExactInputSingleParams({
            tokenIn: GMX, tokenOut: WETH, fee: 3000, recipient: address(this), deadline: block.timestamp, amountIn: 0.9445 ether, amountOutMinimum: 0, sqrtPriceLimitX96: 0
        }));
        emit log_named_uint("wethOut", out);
        assertGt(out,0);
    }
}
