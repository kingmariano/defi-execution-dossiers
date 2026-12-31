// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";

interface IERC20T { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); }
interface IWETHT is IERC20T { function deposit() external payable; function withdraw(uint256) external; }
interface IStT is IERC20T {
    function redeem(uint256,address,address) external returns(uint256);
    function withdrawFinalize(address) external;
    function withdrawDelay() external view returns(uint256);
    function convertToAssets(uint256) external view returns(uint256);
    function paused() external view returns(bool);
}
interface IOracleT { function price() external view returns(uint256); }
interface IRouterT {
    struct P { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(P calldata) external payable returns(uint256);
}

/// @notice Fork dry-run simulation (no broadcast): funds a local test address with 10 ETH,
/// executes the full 2-day request -> finalize cycle with vm.warp, and logs net WETH.
contract Ex11ForkTest is Test {
    address constant STNXM=0x5B423e07dFBA087D72840851F63A51CBe1967CdA;
    address constant WNXM=0x0d438F3b5175Bebc262bF23753C1E53d03432bDE;
    address constant WETH=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant ORACLE=0x3ce04FFcFa90653e932578345e70905D4768112C;
    address constant ROUTER=0xE592427A0AEce92De3Edee1F18E0157C05861564;
    receive() external payable {}
    IStT st=IStT(STNXM); IERC20T wn=IERC20T(WNXM); IWETHT weth=IWETHT(WETH); IRouterT router=IRouterT(ROUTER);

    function test_full_cycle_dry_run() public {
        vm.createSelectFork(vm.envString("FORK_URL"));
        require(block.chainid == 1, "chain");
        require(!st.paused(), "paused");
        require(st.withdrawDelay() == 172800, "delay");
        uint256 nav = st.convertToAssets(1e18);
        uint256 twap = IOracleT(ORACLE).price() / 1e18;
        require(twap < nav, "no discount");
        uint256 preWeth = weth.balanceOf(address(this)); // test address may hold unrelated WETH on mainnet fork
        vm.deal(address(this), 10 ether);
        uint256 startEth = address(this).balance;
        weth.deposit{value: 0.8 ether}();
        weth.approve(ROUTER, 0.8 ether);
        uint256 wnxmOut = router.exactInputSingle(IRouterT.P(WETH,WNXM,3000,address(this),block.timestamp,0.8 ether,1,0));
        wn.approve(ROUTER, wnxmOut);
        router.exactInputSingle(IRouterT.P(WNXM,STNXM,500,address(this),block.timestamp,wnxmOut,1,0));
        uint256 shares = st.balanceOf(address(this));
        require(shares > 0, "shares");
        st.redeem(shares, address(this), address(this));
        vm.warp(block.timestamp + st.withdrawDelay() + 1);
        st.withdrawFinalize(address(this));
        uint256 wnxmAfter = wn.balanceOf(address(this));
        wn.approve(ROUTER, wnxmAfter);
        router.exactInputSingle(IRouterT.P(WNXM,WETH,3000,address(this),block.timestamp,wnxmAfter,1,0));
        uint256 wethBal = weth.balanceOf(address(this));
        weth.withdraw(wethBal);
        uint256 endEth = address(this).balance;
        int256 netWei = int256(endEth) - int256(startEth) - int256(preWeth);
        console2.log("EX11 fork dry-run net ETH wei", netWei);
        console2.log("EX11 fork dry-run block", block.number);
        assertGt(netWei, 0, "macro must be positive at low gas; abort if non-positive");
    }
}
