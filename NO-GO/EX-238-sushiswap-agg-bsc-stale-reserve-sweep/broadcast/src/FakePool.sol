// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
}

/// Fake Uniswap-V3-style pool accepted by RouteProcessor12's callback because RP12
/// only checks msg.sender == lastCalledPool (no canonical factory check).
contract FakePool {
    IERC20 public immutable token;
    address public immutable sink;
    uint256 public immutable req;

    constructor(address _token, address _sink, uint256 _req) {
        token = IERC20(_token);
        sink = _sink;
        req = _req;
    }

    function swap(address, bool, int256, uint160, bytes calldata data) external returns (int256, int256) {
        IUniV3Callback(msg.sender).uniswapV3SwapCallback(int256(req), 0, data);
        uint256 bal = token.balanceOf(address(this));
        if (bal > 0) token.transfer(sink, bal);
        return (int256(bal), 0);
    }
}

interface IUniV3Callback {
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata data) external;
}
