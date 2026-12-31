// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface Vm3 {
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function deal(address who, uint256 newBalance) external;
    function prank(address msgSender) external;
}
interface IERC20S {
    function balanceOf(address) external view returns (uint256);
    function approve(address,uint256) external returns (bool);
    function transfer(address,uint256) external returns (bool);
}
interface IWETH is IERC20S { function deposit() external payable; function withdraw(uint256) external; }
interface ICLPool {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data) external returns (int256 amount0, int256 amount1);
    function slot0() external view returns (uint160 sqrtPriceX96, int24 tick, uint16 observationIndex, uint16 observationCardinality, uint16 observationCardinalityNext, bool unlocked);
    function liquidity() external view returns (uint128);
    function fee() external view returns (uint24);
}
contract Trader {
    address constant POOL = 0xfD22D75b2FB405EE185155D57B0277b9DB2F8E29;
    address constant BTC = 0x2a06A17CBC6d0032Cac2c6696DA90f29D39a1a29;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    uint160 constant MAX_SQRT = 1461446703485210103287273052203988822378723970341;
    uint160 constant MIN_SQRT = 4295128740;
    receive() external payable {}
    function deposit() external payable { IWETH(WETH).deposit{value: msg.value}(); }
    function buyBtc(uint256 amountOut) external returns (uint256 wethIn, uint256 btcOut) {
        uint256 w0 = IERC20S(WETH).balanceOf(address(this));
        uint256 b0 = IERC20S(BTC).balanceOf(address(this));
        ICLPool(POOL).swap(address(this), false, -int256(amountOut), MAX_SQRT, "");
        wethIn = w0 - IERC20S(WETH).balanceOf(address(this));
        btcOut = IERC20S(BTC).balanceOf(address(this)) - b0;
    }
    function sellBtc(uint256 amountIn) external returns (uint256 btcIn, uint256 wethOut) {
        uint256 w0 = IERC20S(WETH).balanceOf(address(this));
        uint256 b0 = IERC20S(BTC).balanceOf(address(this));
        ICLPool(POOL).swap(address(this), true, int256(amountIn), MIN_SQRT, "");
        btcIn = b0 - IERC20S(BTC).balanceOf(address(this));
        wethOut = IERC20S(WETH).balanceOf(address(this)) - w0;
    }
    function uniswapV3SwapCallback(int256 a0, int256 a1, bytes calldata) external {
        require(msg.sender == POOL, "callback");
        if (a0 > 0) IERC20S(BTC).transfer(POOL, uint256(a0));
        if (a1 > 0) IERC20S(WETH).transfer(POOL, uint256(a1));
    }
}
contract SwapTest {
    Vm3 constant vm = Vm3(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant POOL = 0xfD22D75b2FB405EE185155D57B0277b9DB2F8E29;
    address constant BTC = 0x2a06A17CBC6d0032Cac2c6696DA90f29D39a1a29;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant PAIR = 0xE966fBC4694f91D7798139775E319C0592169466;
    event log_named_uint(string key, uint256 val);
    function setUp() public { vm.createSelectFork("https://base-rpc.publicnode.com", 74786291); }
    function testSlipstreamQuotes() public {
        Trader t = new Trader();
        vm.deal(address(t), 100 ether);
        t.deposit{value: 50 ether}();
        // buy exact 432.7875 BTC
        (uint256 wethIn, uint256 btcOut) = t.buyBtc(432_78750000);
        emit log_named_uint("buy_btc_out", btcOut);
        emit log_named_uint("buy_weth_in_wei", wethIn);
        // apathy 1-join acquisition: join fee 101.0 + proposal fee 25.375 = 126.375 BTC
        (uint256 wethIn0, uint256 btcOut0) = t.buyBtc(126_37500000);
        emit log_named_uint("buy_apathy_btc_out", btcOut0);
        emit log_named_uint("buy_apathy_weth_in_wei", wethIn0);
        // buy exact 500 BTC
        (uint256 wethIn2, uint256 btcOut2) = t.buyBtc(500_00000000);
        emit log_named_uint("buy2_btc_out", btcOut2);
        emit log_named_uint("buy2_weth_in_wei", wethIn2);
        // sell test: fund trader with BTC from pair model
        uint256 sellAmt = 296_94967500;
        vm.prank(PAIR);
        IERC20S(BTC).transfer(address(t), sellAmt);
        (uint256 btcIn, uint256 wethOut) = t.sellBtc(sellAmt);
        emit log_named_uint("sell_btc_in", btcIn);
        emit log_named_uint("sell_weth_out_wei", wethOut);
        // sell 372.3 (apathy)
        uint256 sellAmt2 = 372_30000000;
        vm.prank(PAIR);
        IERC20S(BTC).transfer(address(t), sellAmt2);
        (uint256 btcIn2, uint256 wethOut2) = t.sellBtc(sellAmt2);
        emit log_named_uint("sell2_btc_in", btcIn2);
        emit log_named_uint("sell2_weth_out_wei", wethOut2);
        // sell 713.2785 (if no join costs; upper bound)
        uint256 sellAmt3 = 713_27850000;
        vm.prank(PAIR);
        IERC20S(BTC).transfer(address(t), sellAmt3);
        (uint256 btcIn3, uint256 wethOut3) = t.sellBtc(sellAmt3);
        emit log_named_uint("sell3_btc_in", btcIn3);
        emit log_named_uint("sell3_weth_out_wei", wethOut3);
        // exact final holdings after fresh 4-join attack: 432.7875 initial spent all + net 296.949675 = 729.737175 BTC
        uint256 sellAmt4 = 729_73717500;
        vm.prank(PAIR);
        IERC20S(BTC).transfer(address(t), sellAmt4);
        (uint256 btcIn4, uint256 wethOut4) = t.sellBtc(sellAmt4);
        emit log_named_uint("sell4_btc_in", btcIn4);
        emit log_named_uint("sell4_weth_out_wei", wethOut4);
        // apathy 1-join final holdings 498.675 BTC
        uint256 sellAmt5 = 498_67500000;
        vm.prank(PAIR);
        IERC20S(BTC).transfer(address(t), sellAmt5);
        (uint256 btcIn5, uint256 wethOut5) = t.sellBtc(sellAmt5);
        emit log_named_uint("sell5_btc_in", btcIn5);
        emit log_named_uint("sell5_weth_out_wei", wethOut5);
    }
}
