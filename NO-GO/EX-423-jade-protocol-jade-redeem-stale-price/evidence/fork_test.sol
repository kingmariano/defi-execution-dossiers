// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function decimals() external view returns (uint8);
}
interface IJadeRedeem {
    function redeemJade(uint256 amountToRedeem, uint256 slippage) external;
    function jadePriceInUsd() external view returns (uint256);
    function priceDecimals() external view returns (uint256);
    function vaultPct() external view returns (uint256);
}
interface IRouter {
    function swapETHForExactTokens(uint amountOut, address[] calldata path, address to, uint deadline) external payable returns (uint[] memory amounts);
    function swapExactTokensForTokens(uint amountIn, uint amountOutMin, address[] calldata path, address to, uint deadline) external returns (uint[] memory amounts);
}
interface Vm { function deal(address who, uint256 newBalance) external; }

contract JadeFreshTest {
    receive() external payable {}
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant JADE   = 0x7ad7242A99F21aa543F9650A56D141C57e4F6081;
    address constant BUSD   = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56;
    address constant USDT   = 0x55d398326f99059fF775485246999027B3197955;
    address constant REDEEM = 0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD;
    address constant ROUTER = 0x10ED43C718714eb63d5aA57B78B54704E256024E;
    address constant WBNB   = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;

    uint256 spentBnb; uint256 swapGas; uint256 approveGas; uint256 redeemGas; uint256 sellGas;

    function testExtractFreshPin() public {
        vm.deal(address(this), 1 ether);
        uint256 redeemBefore = IERC20(BUSD).balanceOf(REDEEM);
        uint256 jadeNeed = (redeemBefore * 100) / (835 * 1e9);
        uint256 expectedBusd = (jadeNeed * 835 * 1e9) / 100;

        address[] memory pathBuy = new address[](2);
        pathBuy[0] = WBNB; pathBuy[1] = JADE;
        uint256 b0 = address(this).balance;
        uint256 g0 = gasleft();
        IRouter(ROUTER).swapETHForExactTokens{value: 1e12}(jadeNeed, pathBuy, address(this), block.timestamp);
        swapGas = g0 - gasleft();
        spentBnb = b0 - address(this).balance;

        uint256 g1 = gasleft();
        IERC20(JADE).approve(REDEEM, type(uint256).max);
        approveGas = g1 - gasleft();

        uint256 g2 = gasleft();
        IJadeRedeem(REDEEM).redeemJade(jadeNeed, 0);
        redeemGas = g2 - gasleft();

        uint256 busdOut = IERC20(BUSD).balanceOf(address(this));
        require(busdOut == expectedBusd, "busd out mismatch");

        address[] memory pathSell = new address[](2);
        pathSell[0] = BUSD; pathSell[1] = USDT;
        IERC20(BUSD).approve(ROUTER, type(uint256).max);
        uint256 usdtBefore = IERC20(USDT).balanceOf(address(this));
        uint256 g3 = gasleft();
        IRouter(ROUTER).swapExactTokensForTokens(busdOut, 0, pathSell, address(this), block.timestamp);
        sellGas = g3 - gasleft();
        uint256 usdtOut = IERC20(USDT).balanceOf(address(this)) - usdtBefore;
        emit log_named_uint("usdt_before", usdtBefore);

        emit log_named_uint("redeem_before_wei", redeemBefore);
        emit log_named_uint("jade_need_raw", jadeNeed);
        emit log_named_uint("expected_busd_out_wei", expectedBusd);
        emit log_named_uint("actual_busd_out_wei", busdOut);
        emit log_named_uint("residual_left_wei", IERC20(BUSD).balanceOf(REDEEM));
        emit log_named_uint("spent_bnb_wei", spentBnb);
        emit log_named_uint("swap_gas", swapGas);
        emit log_named_uint("approve_gas", approveGas);
        emit log_named_uint("redeem_gas", redeemGas);
        emit log_named_uint("sell_gas", sellGas);
        emit log_named_uint("usdt_out_wei", usdtOut);
        emit log_named_uint("timestamp", block.timestamp);
        emit log_named_uint("block_number", block.number);
        assertEq(busdOut, expectedBusd);
        assertGt(busdOut, 32_000_000_000_000_000);
    }

    function testNegativeOverMaxReverts() public {
        vm.deal(address(this), 1 ether);
        uint256 redeemBefore = IERC20(BUSD).balanceOf(REDEEM);
        uint256 jadeNeed = (redeemBefore * 100) / (835 * 1e9);
        address[] memory pathBuy = new address[](2);
        pathBuy[0] = WBNB; pathBuy[1] = JADE;
        IRouter(ROUTER).swapETHForExactTokens{value: 1e12}(jadeNeed + 1, pathBuy, address(this), block.timestamp);
        IERC20(JADE).approve(REDEEM, type(uint256).max);
        (bool ok,) = REDEEM.call(abi.encodeWithSignature("redeemJade(uint256,uint256)", jadeNeed + 1, 0));
        emit log_named_uint("overmax_ok", ok ? 1 : 0);
        require(!ok, "over-max must revert");
    }

    function testNegativeNoApprovalReverts() public {
        uint256 redeemBefore = IERC20(BUSD).balanceOf(REDEEM);
        uint256 jadeNeed = (redeemBefore * 100) / (835 * 1e9);
        (bool ok,) = REDEEM.call(abi.encodeWithSignature("redeemJade(uint256,uint256)", jadeNeed, 0));
        emit log_named_uint("noapproval_ok", ok ? 1 : 0);
        require(!ok, "no-approval must revert");
    }

    event log_named_uint(string key, uint256 val);
    function assertEq(uint256 a, uint256 b) internal pure { require(a == b, "assertEq"); }
    function assertGt(uint256 a, uint256 b) internal pure { require(a > b, "assertGt"); }
}
