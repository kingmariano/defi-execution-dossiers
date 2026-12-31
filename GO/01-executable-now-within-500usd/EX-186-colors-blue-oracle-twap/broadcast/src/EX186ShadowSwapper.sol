// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20H {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}

interface IUniV2PairH {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}

interface IUniV3PoolH {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
}

/// @title EX186ShadowSwapper
/// @notice Stateless helper to perform the three swap types needed by EX-186:
///         - Shadow Exchange V3 wS/USDC swaps (callback hardened to the exact pool)
///         - UniswapV2/DeFive and old-factory pair swaps (token0/token1 order auto-detected)
///         Tokens are pulled from msg.sender and outputs sent directly to msg.sender.
///         Hold no funds between calls. Owner may sweep accidental residual balances.
contract EX186ShadowSwapper {
    IUniV3PoolH public constant SHADOW_WS_USDC =
        IUniV3PoolH(0x324963c267C354c7660Ce8CA3F5f167E05649970);
    address public constant WS = 0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38;
    address public constant USDC = 0x29219dd400f2Bf60E5a23d13Be72B486D4038894;
    uint160 internal constant MIN_SQRT_RATIO_PLUS_ONE = 4295128740;
    uint160 internal constant MAX_SQRT_RATIO_MINUS_ONE =
        1461446703485210103287273052203988822378723970341;

    address public immutable owner;

    constructor() {
        owner = msg.sender;
    }

    function _quoteV2(address pair, address tokenIn, uint256 amountIn, uint256 feeBps)
        internal view returns (uint256 out, bool inIs0)
    {
        IUniV2PairH p = IUniV2PairH(pair);
        address t0 = p.token0();
        require(tokenIn == t0 || tokenIn == p.token1(), "token");
        (uint112 r0, uint112 r1,) = p.getReserves();
        inIs0 = tokenIn == t0;
        (uint256 rIn, uint256 rOut) = inIs0 ? (uint256(r0), uint256(r1)) : (uint256(r1), uint256(r0));
        uint256 amtInWithFee = amountIn * (10_000 - feeBps);
        out = (amtInWithFee * rOut) / (rIn * 10_000 + amtInWithFee);
    }

    function swapV2(
        address pair,
        address tokenIn,
        uint256 amountIn,
        uint256 feeBps,
        uint256 minOut
    ) external returns (uint256 out) {
        require(amountIn > 0, "amountIn=0");
        require(feeBps > 0 && feeBps < 1000, "feeBps");
        bool inIs0;
        (out, inIs0) = _quoteV2(pair, tokenIn, amountIn, feeBps);
        require(out >= minOut, "minOut");
        require(IERC20H(tokenIn).transferFrom(msg.sender, address(this), amountIn), "transferFrom");
        require(IERC20H(tokenIn).transfer(pair, amountIn), "transfer");
        if (inIs0) IUniV2PairH(pair).swap(0, out, msg.sender, "");
        else IUniV2PairH(pair).swap(out, 0, msg.sender, "");
    }

    function swapWSForUSDC(uint256 wSIn, uint256 minUSDC) external returns (uint256 usdcOut) {
        require(wSIn > 0, "wSIn=0");
        require(IERC20H(WS).transferFrom(msg.sender, address(this), wSIn), "transferFrom");
        (int256 a0, int256 a1) = SHADOW_WS_USDC.swap(
            msg.sender, true, int256(wSIn), MIN_SQRT_RATIO_PLUS_ONE, ""
        );
        require(a0 > 0 && a1 < 0, "deltas");
        usdcOut = uint256(-a1);
        require(usdcOut >= minUSDC, "minUSDC");
    }

    function swapUSDCForWS(uint256 usdcIn, uint256 minWS) external returns (uint256 wsOut) {
        require(usdcIn > 0, "usdcIn=0");
        require(IERC20H(USDC).transferFrom(msg.sender, address(this), usdcIn), "transferFrom");
        (int256 a0, int256 a1) = SHADOW_WS_USDC.swap(
            msg.sender, false, int256(usdcIn), MAX_SQRT_RATIO_MINUS_ONE, ""
        );
        require(a1 > 0 && a0 < 0, "deltas");
        wsOut = uint256(-a0);
        require(wsOut >= minWS, "minWS");
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == address(SHADOW_WS_USDC), "callback");
        if (amount0Delta > 0) require(IERC20H(WS).transfer(msg.sender, uint256(amount0Delta)), "pay0");
        if (amount1Delta > 0) require(IERC20H(USDC).transfer(msg.sender, uint256(amount1Delta)), "pay1");
    }

    function sweep(address token, address to) external {
        require(msg.sender == owner && to != address(0), "auth");
        uint256 b = IERC20H(token).balanceOf(address(this));
        if (b > 0) require(IERC20H(token).transfer(to, b), "transfer");
    }
}
