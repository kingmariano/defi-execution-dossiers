// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
interface IERC20 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); function transferFrom(address,address,uint256) external returns (bool); }
interface IUniV3Pool { function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data) external returns (int256 amount0, int256 amount1); }
interface IRefund { function requestRefund(uint256 amount) external; }
contract ArbExecutor {
    address public constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address public constant NS = 0xc67476893C166c537afd9bc6bc87b3f228b44337;
    address public constant REFUND = 0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6;
    address public immutable pool;
    constructor(address _pool) { pool = _pool; }
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == pool, "only pool");
        if (amount0Delta > 0) IERC20(ASTR).transfer(msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) IERC20(NS).transfer(msg.sender, uint256(amount1Delta));
    }
    function execute(uint256 amountIn, uint256 minProfit) external returns (uint256 profit, uint256 nsOut) {
        require(IERC20(ASTR).transferFrom(msg.sender, address(this), amountIn), "transferFrom");
        uint256 before = IERC20(ASTR).balanceOf(address(this));
        uint256 nsBefore = IERC20(NS).balanceOf(address(this));
        IUniV3Pool(pool).swap(address(this), true, int256(amountIn), 4295128740, "");
        nsOut = IERC20(NS).balanceOf(address(this)) - nsBefore;
        IERC20(NS).approve(REFUND, type(uint256).max);
        IRefund(REFUND).requestRefund(nsOut);
        uint256 afterBal = IERC20(ASTR).balanceOf(address(this));
        if (afterBal < before) revert("LOSS");
        profit = afterBal - before;
        if (profit < minProfit) revert("MIN_PROFIT");
        IERC20(ASTR).transfer(msg.sender, afterBal);
    }
}
