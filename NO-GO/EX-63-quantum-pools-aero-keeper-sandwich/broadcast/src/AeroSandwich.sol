// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IERC20S {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}

interface ICLPoolS {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

/// @notice EX-63 Quantum Pools Base Aero/Slipstream vault keeper-action sandwich helper.
/// NOT live-executable: the keeper action is authorized-only and currently reverts
/// NotTracking (position in range). This helper must be funded with cbBTC and only
/// used around an eligible authorized keeper executeKeeperAction(tokenId, 2, rp).
contract AeroSandwich {
    address public constant POOL = 0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C;
    address public constant EURC = 0x60a3E35Cc302bFA44Cb288Bc5a4F316Fdb1adb42;
    address public constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    uint160 public constant MIN_SQRT = 4295128740;
    uint160 public constant MAX_SQRT = 1461446703485210103287273052203988822378723970341;

    address public immutable owner;

    constructor() {
        owner = msg.sender;
    }

    /// @notice Front leg: swap exact cbBTC in for EURC, pushing spot tick up.
    function frontRun(uint256 cbIn, uint256 minEurcOut) external {
        require(msg.sender == owner, "owner");
        require(IERC20S(CBBTC).balanceOf(address(this)) >= cbIn, "cbBTC not funded");
        ICLPoolS(POOL).swap(address(this), false, int256(cbIn), MAX_SQRT, "");
        require(IERC20S(EURC).balanceOf(address(this)) >= minEurcOut, "min EURC");
    }

    /// @notice Front leg with funding pulled from caller (requires prior cbBTC approval).
    function frontRunWithFunding(uint256 cbIn, uint256 minEurcOut) external {
        require(msg.sender == owner, "owner");
        require(IERC20S(CBBTC).transferFrom(msg.sender, address(this), cbIn), "funding");
        ICLPoolS(POOL).swap(address(this), false, int256(cbIn), MAX_SQRT, "");
        require(IERC20S(EURC).balanceOf(address(this)) >= minEurcOut, "min EURC");
    }

    /// @notice Back leg: sell all EURC for cbBTC and return cbBTC to owner.
    function backRun(uint256 minCbOut) external returns (uint256 cbOut) {
        require(msg.sender == owner, "owner");
        uint256 eurc = IERC20S(EURC).balanceOf(address(this));
        require(eurc > 0, "no EURC");
        ICLPoolS(POOL).swap(address(this), true, int256(eurc), MIN_SQRT, "");
        cbOut = IERC20S(CBBTC).balanceOf(address(this));
        require(cbOut >= minCbOut, "min cbBTC");
        require(IERC20S(CBBTC).transfer(owner, cbOut), "cbBTC return");
    }

    /// @notice Recover any token if a leg fails or is abandoned.
    function sweep(address token) external {
        require(msg.sender == owner, "owner");
        uint256 b = IERC20S(token).balanceOf(address(this));
        if (b > 0) require(IERC20S(token).transfer(owner, b), "sweep");
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == POOL, "pool");
        if (amount0Delta > 0) require(IERC20S(EURC).transfer(msg.sender, uint256(amount0Delta)), "pay0");
        if (amount1Delta > 0) require(IERC20S(CBBTC).transfer(msg.sender, uint256(amount1Delta)), "pay1");
    }
}
