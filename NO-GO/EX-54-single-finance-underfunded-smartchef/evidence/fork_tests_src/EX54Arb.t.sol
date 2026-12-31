// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
interface IERC20a { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); }
interface IRoutera { function swapExactTokensForTokens(uint256,uint256,address[] calldata,address,uint256) external returns(uint256[] memory); }
interface ISCa {
    function deposit(uint256) external;
    function withdraw(uint256) external;
    function getPendingReward(address) external view returns(uint256);
    function bonusEndBlock() external view returns(uint256);
}
interface IV3Ra {
    struct P { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(P calldata p) external payable returns (uint256);
}
contract EX54Arb is Test {
    uint256 constant PIN = 113361692;
    address constant ATK = address(0xA11CE);
    address constant ARB = address(0xB0B);
    address constant POOL = 0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68;
    address constant SINGLE = 0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347;
    address constant USDC_B = 0xc21223249CA28397B4B6541dfFaEcC539BfF0c59;
    address constant USDC_N = 0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D;
    address constant ROUTER = 0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae;
    address constant V3ROUTER = 0x88d6757C6303f94B11Bfd23087383e871B938780;
    function setUp() public { vm.createSelectFork("https://cronos.drpc.org", PIN); }
    function swapV3(address who,address tin,address tout,uint256 amt) internal returns(uint256) {
        vm.startPrank(who,who);
        IERC20a(tin).approve(V3ROUTER,type(uint256).max);
        uint256 out=IV3Ra(V3ROUTER).exactInputSingle(IV3Ra.P({tokenIn:tin,tokenOut:tout,fee:100,recipient:who,deadline:block.timestamp,amountIn:amt,amountOutMinimum:0,sqrtPriceLimitX96:0}));
        vm.stopPrank();
        return out;
    }
    function test_ArbRestoresPrice() public {
        uint256 snap=vm.snapshotState();
        deal(USDC_N,ATK,500e6,false);
        uint256 bridged=swapV3(ATK,USDC_N,USDC_B,500e6);
        emit log_named_uint("bridged_from_500native",bridged);
        vm.startPrank(ATK,ATK);
        IERC20a(USDC_B).approve(ROUTER,type(uint256).max);
        address[] memory pb=new address[](2); pb[0]=USDC_B; pb[1]=SINGLE;
        IRoutera(ROUTER).swapExactTokensForTokens(bridged,0,pb,ATK,block.timestamp);
        uint256 bought=IERC20a(SINGLE).balanceOf(ATK);
        IERC20a(SINGLE).approve(POOL,type(uint256).max);
        ISCa(POOL).deposit(bought);
        vm.stopPrank();
        emit log_named_uint("single_bought",bought);
        // arbitrageur sells SINGLE into pool to restore pre-trade price ~ U0/S0 = 2183464049/101610290508716345008850500
        // target price numerator/denom; find A such that (U1-out)/(S1+A) <= P0
        address pair=0x0fBAB8A90CAC61b481530AAd3a64fE17B322C25d;
        (uint112 r0,uint112 r1,)=IV2Pair(pair).getReserves();
        uint256 Pnum = 2183464049; uint256 Pden = 101610290508716345008850500;
        // scale using reserve before buy? compute from initial reserves stored as constants
        uint256 S0 = 101610290508716345008850500;
        uint256 U0 = 2183464049;
        uint256 S1 = r0; uint256 U1 = r1;
        // solve A binary search: after swap selling A SINGLE (0.3% fee)
        uint256 lo=0; uint256 hi=50_000_000e18;
        for(uint i;i<80;i++){
            uint256 mid=(lo+hi)/2;
            uint256 aeff=mid*997/1000;
            uint256 out=uint256(U1)*aeff/(uint256(S1)+aeff);
            uint256 S2=uint256(S1)+mid;
            uint256 U2=uint256(U1)-out;
            // check price <= P0: U2 * S0 <= U0 * S2
            if (U2 * S0 <= U0 * S2) hi=mid; else lo=mid+1;
        }
        uint256 A=hi;
        emit log_named_uint("arb_single_in",A);
        deal(SINGLE,ARB,A,false);
        vm.startPrank(ARB,ARB);
        IERC20a(SINGLE).approve(ROUTER,type(uint256).max);
        address[] memory ps=new address[](2); ps[0]=SINGLE; ps[1]=USDC_B;
        uint256 preArb=IERC20a(USDC_B).balanceOf(ARB);
        IRoutera(ROUTER).swapExactTokensForTokens(A,0,ps,ARB,block.timestamp);
        uint256 arbOut=IERC20a(USDC_B).balanceOf(ARB)-preArb;
        vm.stopPrank();
        emit log_named_uint("arb_usdc_out",arbOut);
        (uint112 r0b,uint112 r1b,)=IV2Pair(pair).getReserves();
        emit log_named_uint("reserve_single_after_arb",r0b);
        emit log_named_uint("reserve_usdc_after_arb",r1b);
        // maturity
        uint256 end=ISCa(POOL).bonusEndBlock();
        vm.roll(end);
        vm.warp(block.timestamp+2115000);
        vm.startPrank(ATK,ATK);
        uint256 pending=ISCa(POOL).getPendingReward(ATK);
        ISCa(POOL).withdraw(bought);
        uint256 sa=IERC20a(SINGLE).balanceOf(ATK);
        IERC20a(SINGLE).approve(ROUTER,type(uint256).max);
        address[] memory ps2=new address[](2); ps2[0]=SINGLE; ps2[1]=USDC_B;
        IRoutera(ROUTER).swapExactTokensForTokens(sa,0,ps2,ATK,block.timestamp);
        uint256 bridgedOut=IERC20a(USDC_B).balanceOf(ATK);
        vm.stopPrank();
        uint256 finalNative=swapV3(ATK,USDC_B,USDC_N,bridgedOut);
        emit log_named_uint("pending",pending);
        emit log_named_uint("single_after",sa);
        emit log_named_uint("bridged_out",bridgedOut);
        emit log_named_uint("final_native_after_arb",finalNative);
        emit log_named_int("profit_after_arb",int256(finalNative)-int256(500e6));
        vm.revertToState(snap);
    }
}
interface IV2Pair { function getReserves() external view returns(uint112,uint112,uint32); }
