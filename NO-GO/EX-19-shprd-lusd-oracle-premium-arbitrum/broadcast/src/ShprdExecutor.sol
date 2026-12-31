// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}
interface IVault {
    function deposit(uint256, bytes[] calldata) external;
    function redeemEach(uint256) external;
}
interface ICamelotRouter {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 limitSqrtPrice;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
interface IUniRouter {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/// @notice Bundles the two phases of the SHPRD 963D oracle-premium test.
/// @dev Deploy from the owner EOA; enter() in tx 1; exit() in a later tx whose block.timestamp > depositTime.
contract ShprdExecutor {
    address public constant USDC   = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831;
    address public constant LUSD   = 0x93b346b6BC2548dA6A1E7d98E9a421B42541425b;
    address public constant WETH   = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address public constant UNI    = 0xFa7F8980b0f1E64A2062791cc3b0871572f1F7f0;
    address public constant CRV    = 0x11cDb42B0EB46D95f990BeDD4695A6e3fA034978;
    address public constant VAULT  = 0x963DB1F54b9C2a72B9441d188BdB9A6A20764117;
    address public constant SHARE  = 0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D;
    address public constant CAMELOT = 0x1F721E2E82F6676FCE4eA07A5958cF098D339e18;
    address public constant UNIV3  = 0xE592427A0AEce92De3Edee1F18E0157C05861564;

    address public immutable owner;
    uint256 public depositTime;
    uint256 public sharesReceived;

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }
    receive() external payable {}

    constructor() { owner = msg.sender; }

    function _camelotSwap(address tin, address tout, uint256 amt, uint256 minOut) internal returns (uint256 out) {
        IERC20(tin).approve(CAMELOT, type(uint256).max);
        out = ICamelotRouter(CAMELOT).exactInputSingle(ICamelotRouter.ExactInputSingleParams({
            tokenIn: tin, tokenOut: tout, recipient: address(this), deadline: block.timestamp,
            amountIn: amt, amountOutMinimum: minOut, limitSqrtPrice: 0
        }));
    }
    function _uniSwap(address tin, address tout, uint24 fee, uint256 amt, uint256 minOut) internal returns (uint256 out) {
        if (amt == 0) return 0;
        IERC20(tin).approve(UNIV3, type(uint256).max);
        out = IUniRouter(UNIV3).exactInputSingle(IUniRouter.ExactInputSingleParams({
            tokenIn: tin, tokenOut: tout, fee: fee, recipient: address(this), deadline: block.timestamp,
            amountIn: amt, amountOutMinimum: minOut, sqrtPriceLimitX96: 0
        }));
    }

    /// @notice Phase 1: pull USDC, buy LUSD on Camelot v3, deposit LUSD into SHPRD vault 963D.
    function enter(uint256 usdcAmount, uint256 minLusdOut) external onlyOwner returns (uint256 lusdOut, uint256 shares) {
        require(depositTime == 0, "already entered");
        require(usdcAmount > 0, "zero amount");
        require(IERC20(USDC).transferFrom(msg.sender, address(this), usdcAmount), "USDC transferFrom failed");
        lusdOut = _camelotSwap(USDC, LUSD, usdcAmount, minLusdOut);
        require(lusdOut > 0, "zero LUSD");
        IERC20(LUSD).approve(VAULT, type(uint256).max);
        IVault(VAULT).deposit(lusdOut, new bytes[](0));
        shares = IERC20(SHARE).balanceOf(address(this));
        require(shares > 0, "zero shares");
        depositTime = block.timestamp;
        sharesReceived = shares;
    }

    /// @notice Phase 2: requires block.timestamp > depositTime. Redeems shares, sells basket, sends USDC to owner.
    /// @dev Reverts atomically if final USDC < minFinalUsdc, preserving shares/tokens.
    function exit(uint256 minFinalUsdc) external onlyOwner returns (uint256 finalUsdc) {
        require(depositTime > 0, "not entered");
        require(block.timestamp > depositTime, "vault timestamp lock: wait for next timestamp");
        uint256 shares = IERC20(SHARE).balanceOf(address(this));
        require(shares > 0, "no shares");
        IERC20(SHARE).approve(VAULT, type(uint256).max);
        IVault(VAULT).redeemEach(shares);

        uint256 l = IERC20(LUSD).balanceOf(address(this));
        if (l > 0) _camelotSwap(LUSD, USDC, l, 0);
        uint256 w = IERC20(WETH).balanceOf(address(this));
        if (w > 0) _uniSwap(WETH, USDC, 500, w, 0);
        uint256 un = IERC20(UNI).balanceOf(address(this));
        if (un > 0) _uniSwap(UNI, USDC, 3000, un, 0);
        uint256 c = IERC20(CRV).balanceOf(address(this));
        if (c > 0) {
            uint256 cWeth = _uniSwap(CRV, WETH, 3000, c, 0);
            if (cWeth > 0) _uniSwap(WETH, USDC, 500, cWeth, 0);
        }
        finalUsdc = IERC20(USDC).balanceOf(address(this));
        require(finalUsdc >= minFinalUsdc, "final USDC below min/breakeven");
        require(IERC20(USDC).transfer(owner, finalUsdc), "USDC transfer failed");
    }

    /// @notice Owner-only rescue of tokens left behind after a failed/reverted phase.
    function rescue(address token, address to) external onlyOwner {
        require(to != address(0), "zero to");
        uint256 b = IERC20(token).balanceOf(address(this));
        if (b > 0) require(IERC20(token).transfer(to, b), "rescue transfer failed");
    }
}
