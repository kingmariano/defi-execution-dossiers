// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
interface IUniPool { function swap(address,bool,int256,uint160,bytes calldata) external returns (int256,int256); function token0() external view returns(address); function token1() external view returns(address); }
interface IERC20X2 { function balanceOf(address) external view returns(uint256); function transfer(address,uint256) external returns(bool); function approve(address,uint256) external returns(bool); function decimals() external view returns(uint8); }
contract SwapTest is Test {
    IUniPool constant POOL = IUniPool(0xA89C1C7d0975f1A98442E96e18a292982B12b3CD);
    IERC20X2 constant WTLOS = IERC20X2(0xD102cE6A4dB07D247fcc28F366A623Df0938CA9E);
    IERC20X2 constant USDCe = IERC20X2(0xF1815bd50389c46847f0Bda824eC8da914045D14);
    uint160 constant MAXLIM = 1461446703485210103287273052203988822378723970341;
    uint160 constant MINLIM = 4295128740;
    function uniswapV3SwapCallback(int256 a0, int256 a1, bytes calldata) external {
        require(msg.sender==address(POOL),"not pool");
        if (a0>0) WTLOS.transfer(msg.sender, uint256(a0));
        if (a1>0) USDCe.transfer(msg.sender, uint256(a1));
    }
    function test_buy_sell() public {
        deal(address(USDCe), address(this), 1000e6);
        WTLOS.approve(address(POOL), type(uint256).max);
        USDCe.approve(address(POOL), type(uint256).max);
        uint256[4] memory amts=[uint256(300e6),400e6,450e6,500e6];
        for(uint i=0;i<amts.length;i++){
            uint256 snap=vm.snapshotState();
            uint256 u=USDCe.balanceOf(address(this));
            POOL.swap(address(this), false, int256(amts[i]), MAXLIM, "");
            uint256 w=WTLOS.balanceOf(address(this));
            uint256 uAfterBuy=USDCe.balanceOf(address(this));
            POOL.swap(address(this), true, int256(w), MINLIM, "");
            uint256 uAfterSell=USDCe.balanceOf(address(this));
            console2.log("USDC in", amts[i]);
            console2.log(" WTLOS out", w);
            console2.log(" USDC spent", u-uAfterBuy);
            console2.log(" USDC after roundtrip", uAfterSell);
            console2.log(" loss", u-uAfterSell);
            vm.revertToState(snap);
        }
    }
}
