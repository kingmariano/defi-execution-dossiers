// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}

interface IUniV3Pool {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
}

interface IRefundManager {
    function requestRefund(uint256 amount) external;
}

/// @notice Atomic helper for the live Soneium nsASTR refund-rate spread.
///         Buys nsASTR with ASTR on the Sonex V3 fee-500 pool, then immediately
///         redeems nsASTR at NeemoRefundManagerNsASTR's fixed ASTR refundRate.
///         Reverts if the round-trip is not profitable (or below minProfit).
contract NeemoArbExecutor {
    address public constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address public constant NS_ASTR = 0xc67476893C166c537afd9bc6bc87b3f228b44337;
    address public constant REFUND_MANAGER = 0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6;
    uint160 internal constant MIN_SQRT_RATIO = 4295128740;

    address public immutable pool;

    constructor(address _pool) {
        require(_pool != address(0), "pool=0");
        pool = _pool;
    }

    /// @dev Uniswap-V3-compatible swap callback. Only the configured pool may call.
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == pool, "only pool");
        if (amount0Delta > 0) IERC20(ASTR).transfer(msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) IERC20(NS_ASTR).transfer(msg.sender, uint256(amount1Delta));
    }

    /// @notice Pull `amountIn` ASTR from caller, execute the atomic round-trip,
    ///         require >= `minProfit` ASTR net, and return all ASTR to caller.
    function execute(uint256 amountIn, uint256 minProfit) external returns (uint256 profit, uint256 nsOut) {
        require(amountIn > 0, "amount=0");
        require(IERC20(ASTR).transferFrom(msg.sender, address(this), amountIn), "transferFrom");
        uint256 astrBefore = IERC20(ASTR).balanceOf(address(this));
        uint256 nsBefore = IERC20(NS_ASTR).balanceOf(address(this));

        IUniV3Pool(pool).swap(address(this), true, int256(amountIn), MIN_SQRT_RATIO, "");

        nsOut = IERC20(NS_ASTR).balanceOf(address(this)) - nsBefore;
        require(nsOut > 0, "nsOut=0");
        IERC20(NS_ASTR).approve(REFUND_MANAGER, type(uint256).max);
        IRefundManager(REFUND_MANAGER).requestRefund(nsOut);

        uint256 astrAfter = IERC20(ASTR).balanceOf(address(this));
        require(astrAfter >= astrBefore, "LOSS");
        profit = astrAfter - astrBefore;
        require(profit >= minProfit, "MIN_PROFIT");
        IERC20(ASTR).transfer(msg.sender, astrAfter);
    }
}
