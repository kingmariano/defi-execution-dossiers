// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;
import {Test, console2} from "forge-std/Test.sol";
interface IERC20 { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); function transfer(address,uint256) external returns(bool); }
interface ISwapRouter { struct E { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; } function exactInputSingle(E calldata p) external payable returns (uint256); }
interface IVault { function reinvest() external; }
interface IUniV3PoolFlash {
    function flash(address recipient, uint256 amount0, uint256 amount1, bytes calldata data) external;
    function fee() external view returns (uint24);
    function token0() external view returns (address);
    function token1() external view returns (address);
}
contract FlashBorrower {
    address constant WBERA = 0x6969696969696969696969696969696969696969;
    address constant IBGT  = 0xac03CABA51e17c86c921E1f6CBFBdC91F8BB2E6b;
    address constant ROUTER= 0xEd158C4b336A6FCb5B193A5570e3a571f6cbe690;
    address constant VAULT = 0x9A6125b077F1bAf6F7F4936DEDC5C2765393b867;
    address constant DEEP  = 0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE;
    address immutable owner;
    uint256 public y;
    uint256 public minProfit;
    constructor(){ owner=msg.sender; }
    function sw(address ti,address to,uint24 fee,uint256 amt) internal returns(uint256){
        return ISwapRouter(ROUTER).exactInputSingle(ISwapRouter.E({tokenIn:ti,tokenOut:to,fee:fee,recipient:address(this),deadline:block.timestamp,amountIn:amt,amountOutMinimum:0,sqrtPriceLimitX96:0}));
    }
    function run(uint256 y_, uint256 minP) external {
        require(msg.sender==owner);
        y=y_; minProfit=minP;
        IERC20(WBERA).approve(ROUTER,type(uint256).max);
        IERC20(IBGT).approve(ROUTER,type(uint256).max);
        IUniV3PoolFlash(DEEP).flash(address(this), y, 0, "");
        require(IERC20(WBERA).balanceOf(address(this)) > minProfit, "NO_PROFIT");
    }
    function uniswapV3FlashCallback(uint256 fee0, uint256 fee1, bytes calldata) external {
        require(msg.sender==DEEP);
        IVault(VAULT).reinvest();
        uint256 ib=sw(WBERA,IBGT,20000,y);
        uint256 out=sw(IBGT,WBERA,3000,ib);
        console2.log("flash fee0",fee0);
        console2.log("flash swap proceeds",out);
        uint256 bal=IERC20(WBERA).balanceOf(address(this));
        require(bal >= y+fee0+minProfit, "INSUFFICIENT_REPAY");
        IERC20(WBERA).approve(DEEP, y+fee0);
        // send leftover profit to owner
        IERC20(WBERA).transfer(owner, bal-(y+fee0));
    }
}
contract BeracanaFlashTest is Test {
    FlashBorrower b;
    function setUp() public { vm.createSelectFork("https://rpc.berachain.com", 30564265); b=new FlashBorrower(); }
    function test_flash_backrun_atomic() public {
        console2.log("DEEP token0",IUniV3PoolFlash(0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE).token0());
        console2.log("DEEP token1",IUniV3PoolFlash(0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE).token1());
        console2.log("DEEP fee",IUniV3PoolFlash(0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE).fee());
        b.run(0.135 ether, 0.03 ether);
        console2.log("owner profit",IERC20(0x6969696969696969696969696969696969696969).balanceOf(address(this)));
    }
}
