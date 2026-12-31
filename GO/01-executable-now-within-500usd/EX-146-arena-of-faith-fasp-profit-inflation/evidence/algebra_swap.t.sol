// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
interface VmA { function createSelectFork(string calldata,uint256) external returns(uint256); function deal(address,uint256) external; function prank(address) external; }
interface IERC20A { function balanceOf(address) external view returns(uint256); function transfer(address,uint256) external returns(bool); function approve(address,uint256) external returns(bool); }
interface IWETHA is IERC20A { function deposit() external payable; }
interface IAlgebraPool {
    function swap(address recipient, bool zeroToOne, int256 amountRequired, uint160 limitSqrtPrice, bytes calldata data) external returns (int256 amount0, int256 amount1);
    function token0() external view returns(address);
    function token1() external view returns(address);
}
contract ATrader {
    address constant POOL = 0xbD718c67cD1e2f7FBe22d47bE21036cD647C7714;
    address constant WETH = 0x420000000000000000000000000000000000000A;
    address constant WMETIS = 0x75cb093E4D61d2A2e65D8e0BBb01DE8d89b53481;
    uint160 constant MAX_SQRT = 1461446703485210103287273052203988822378723970341;
    uint160 constant MIN_SQRT = 4295128740;
    receive() external payable {}
    function deposit() external payable { IWETHA(WETH).deposit{value: msg.value}(); }
    function sellWmetis(uint256 amountIn) external returns(uint256 wethOut,uint256 wmetisIn) {
        uint256 w0=IERC20A(WETH).balanceOf(address(this));
        uint256 m0=IERC20A(WMETIS).balanceOf(address(this));
        IAlgebraPool(POOL).swap(address(this), false, int256(amountIn), MAX_SQRT, "");
        wethOut=IERC20A(WETH).balanceOf(address(this))-w0;
        wmetisIn=m0-IERC20A(WMETIS).balanceOf(address(this));
    }
    function buyWmetis(uint256 amountOut) external returns(uint256 wethIn,uint256 wmetisOut) {
        uint256 w0=IERC20A(WETH).balanceOf(address(this));
        uint256 m0=IERC20A(WMETIS).balanceOf(address(this));
        IAlgebraPool(POOL).swap(address(this), true, -int256(amountOut), MIN_SQRT, "");
        wethIn=w0-IERC20A(WETH).balanceOf(address(this));
        wmetisOut=IERC20A(WMETIS).balanceOf(address(this))-m0;
    }
    function algebraSwapCallback(int256 a0, int256 a1, bytes calldata) external {
        require(msg.sender==POOL,"cb");
        if(a0>0) IERC20A(WETH).transfer(POOL,uint256(a0));
        if(a1>0) IERC20A(WMETIS).transfer(POOL,uint256(a1));
    }
}
contract AlgebraSwapTest {
    VmA constant vm = VmA(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant WETH=0x420000000000000000000000000000000000000A;
    address constant WMETIS=0x75cb093E4D61d2A2e65D8e0BBb01DE8d89b53481;
    address constant V2PAIR=0xEf874FeDe49CF49940E8C472f3e58E75ea65b34c;
    event log_named_uint(string key,uint256 val);
    function setUp() public { vm.createSelectFork("https://andromeda.metis.io/?owner=1088", 23593683); }
    function testAlgebraQuotes() public {
        ATrader t=new ATrader();
        // fund trader WMETIS from V2 pair model (pair holds 238.399 WMETIS)
        vm.prank(V2PAIR);
        IERC20A(WMETIS).transfer(address(t), 10 ether);
        // fund trader WETH from the Algebra pool's own balance model (pool holds 1.548 WETH)
        vm.prank(0xbD718c67cD1e2f7FBe22d47bE21036cD647C7714);
        IERC20A(WETH).transfer(address(t), 1 ether);
        (uint256 wethOut,uint256 wmetisIn)=t.sellWmetis(4_831115000000000000);
        emit log_named_uint("sell_wmetis_in",wmetisIn);
        emit log_named_uint("sell_weth_out",wethOut);
        (uint256 wethIn,uint256 wmetisOut)=t.buyWmetis(4_844052500000000000);
        emit log_named_uint("buy_wmetis_out",wmetisOut);
        emit log_named_uint("buy_weth_in",wethIn);
        (uint256 wethIn2,uint256 wmetisOut2)=t.buyWmetis(5_000000000000000000);
        emit log_named_uint("buy2_wmetis_out",wmetisOut2);
        emit log_named_uint("buy2_weth_in",wethIn2);
        // exact buy of needed on-chain amount W = 4.85703 METIS
        // first top up WMETIS/WETH if needed? current WMETIS from 10 funded minus 4.831115 sold = 5.168885, enough for buy test; WETH from 0.01 funded minus 0.0053587 + sold 0.005312 = ~0.00995, enough
        (uint256 wethIn3,uint256 wmetisOut3)=t.buyWmetis(4_857030000000000000);
        emit log_named_uint("buy3_wmetis_out",wmetisOut3);
        emit log_named_uint("buy3_weth_in",wethIn3);
        // sell final sweep 9.6751675 WMETIS -> WETH
        vm.prank(V2PAIR);
        IERC20A(WMETIS).transfer(address(t), 10 ether);
        (uint256 wethOut4,uint256 wmetisIn4)=t.sellWmetis(9_675167500000000000);
        emit log_named_uint("sell4_wmetis_in",wmetisIn4);
        emit log_named_uint("sell4_weth_out",wethOut4);
    }
}
