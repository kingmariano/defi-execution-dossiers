// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20D} from "./DenetInterfaces.sol";

interface IPoolManagerD {
    struct SwapParams { bool zeroForOne; int256 amountSpecified; uint160 sqrtPriceLimitX96; }
    function unlock(bytes calldata data) external returns (bytes memory);
    function swap(PoolKeyD memory key, SwapParams memory params, bytes calldata hookData) external returns (int256 delta);
    function sync(address currency) external;
    function settle() external payable returns (uint256);
    function take(address currency, address to, uint256 amount) external;
}
struct PoolKeyD { address currency0; address currency1; uint24 fee; int24 tickSpacing; address hooks; }

interface IVaultD {
    enum SwapKind { GIVEN_IN, GIVEN_OUT }
    struct SingleSwap { bytes32 poolId; SwapKind kind; address assetIn; address assetOut; uint256 amount; bytes userData; }
    struct FundManagement { address sender; bool fromInternalBalance; address payable recipient; bool toInternalBalance; }
    function swap(SingleSwap memory singleSwap, FundManagement memory funds, uint256 limit, uint256 deadline) external payable returns (uint256);
}
interface ISwapRouter02D {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/// @notice Helper that performs the Uniswap V4 and Balancer V2 exit swaps for EX-395.
contract ExitSeller {
    address public constant PM = 0x67366782805870060151383F4BbFF9daB53e5cD6;
    address public constant VAULT = 0xBA12222222228d8Ba445958a75a0704d566BF2C8;
    address public constant ROUTER02 = 0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45;
    address public constant DE = 0x081Ec4c0e30159C8259BAD8F4887f83010a681DC;
    address public constant USDT = 0xc2132D05D31c914a87C6611C10748AEb04B58e8F;
    address public constant WPOL = 0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270;
    address public constant ZERO = address(0);
    bytes32 public constant BAL_POOL_1 = 0xe3cabafd5a6add5f63ab00df175e951af7f9835e000200000000000000000e54;
    bytes32 public constant BAL_POOL_2 = 0xda53afe8ca5f935e19d1af46d7524460cea09862000200000000000000000c9a;

    PoolKeyD private _key;
    uint256 private _amount;
    bool private _zfo;
    address private _recipient;
    uint256 private _out0;
    uint256 private _out1;
    bool private _active;

    receive() external payable {}

    function _runV4Swap(PoolKeyD memory key, uint256 amountIn, bool zfo, address recipient) internal returns (uint256 out0, uint256 out1) {
        require(!_active, "reentrant");
        _key = key; _amount = amountIn; _zfo = zfo; _recipient = recipient; _active = true;
        IPoolManagerD(PM).unlock("");
        out0 = _out0; out1 = _out1;
        _out0 = 0; _out1 = 0; _active = false;
    }

    function unlockCallback(bytes calldata) external returns (bytes memory) {
        require(msg.sender == PM && _active, "only pool manager");
        uint160 limit = _zfo ? uint160(4295128740) : uint160(1461446703485210103287273052203988822378723970341);
        int256 delta = IPoolManagerD(PM).swap(_key, IPoolManagerD.SwapParams({zeroForOne: _zfo, amountSpecified: -int256(_amount), sqrtPriceLimitX96: limit}), "");
        int128 a0 = int128(uint128(uint256(delta) >> 128));
        int128 a1 = int128(uint128(uint256(delta)));
        if (a0 < 0) {
            IPoolManagerD(PM).sync(_key.currency0);
            IERC20D(_key.currency0).transfer(PM, uint256(int256(-a0)));
            IPoolManagerD(PM).settle();
        }
        if (a1 < 0) {
            IPoolManagerD(PM).sync(_key.currency1);
            IERC20D(_key.currency1).transfer(PM, uint256(int256(-a1)));
            IPoolManagerD(PM).settle();
        }
        if (a0 > 0) {
            _out0 = uint256(int256(a0));
            IPoolManagerD(PM).take(_key.currency0, _recipient, _out0);
        }
        if (a1 > 0) {
            _out1 = uint256(int256(a1));
            IPoolManagerD(PM).take(_key.currency1, _recipient, _out1);
        }
        return "";
    }

    /// @notice Buy DE with USDT on the Uniswap V4 DE/USDT 20% pool and send DE to recipient.
    function buyDeWithUsdt(uint256 usdtAmount, address recipient) external returns (uint256 deOut) {
        IERC20D(USDT).transferFrom(msg.sender, address(this), usdtAmount);
        PoolKeyD memory key = PoolKeyD({currency0: DE, currency1: USDT, fee: 200000, tickSpacing: 2000, hooks: ZERO});
        (deOut, ) = _runV4Swap(key, usdtAmount, false, recipient);
    }

    /// @notice Sell DE for USDT on Uniswap V4 and send USDT to recipient.
    function sellV4Usdt(uint256 deAmount, address recipient) external returns (uint256 usdtOut) {
        IERC20D(DE).transferFrom(msg.sender, address(this), deAmount);
        PoolKeyD memory key = PoolKeyD({currency0: DE, currency1: USDT, fee: 200000, tickSpacing: 2000, hooks: ZERO});
        (, usdtOut) = _runV4Swap(key, deAmount, true, recipient);
    }

    /// @notice Sell DE for native POL on Uniswap V4 POL/DE 0.3% pool and send native to recipient.
    function sellV4Pol(uint256 deAmount, address recipient) external returns (uint256 polOut) {
        IERC20D(DE).transferFrom(msg.sender, address(this), deAmount);
        PoolKeyD memory key = PoolKeyD({currency0: ZERO, currency1: DE, fee: 3000, tickSpacing: 60, hooks: ZERO});
        (polOut, ) = _runV4Swap(key, deAmount, false, recipient);
    }

    /// @notice Sell DE for WPOL through a Balancer V2 weighted pool and send WPOL to recipient.
    function sellBal(bytes32 poolId, uint256 deAmount, address recipient) external returns (uint256 wpolOut) {
        IERC20D(DE).transferFrom(msg.sender, address(this), deAmount);
        IERC20D(DE).approve(VAULT, deAmount);
        IVaultD.SingleSwap memory ss = IVaultD.SingleSwap(poolId, IVaultD.SwapKind.GIVEN_IN, DE, WPOL, deAmount, "");
        IVaultD.FundManagement memory funds = IVaultD.FundManagement(address(this), false, payable(address(this)), false);
        uint256 before = IERC20D(WPOL).balanceOf(address(this));
        IVaultD(VAULT).swap(ss, funds, 0, block.timestamp);
        wpolOut = IERC20D(WPOL).balanceOf(address(this)) - before;
        IERC20D(WPOL).transfer(recipient, wpolOut);
    }

    /// @notice Swap WPOL to USDT through Uniswap V3 0.05% pool for consolidation.
    function swapWpolToUsdt(uint256 wpolAmount, uint256 minUsdtOut, address recipient) external returns (uint256) {
        IERC20D(WPOL).transferFrom(msg.sender, address(this), wpolAmount);
        IERC20D(WPOL).approve(ROUTER02, wpolAmount);
        return ISwapRouter02D(ROUTER02).exactInputSingle(
            ISwapRouter02D.ExactInputSingleParams({
                tokenIn: WPOL, tokenOut: USDT, fee: 500, recipient: recipient,
                amountIn: wpolAmount, amountOutMinimum: minUsdtOut, sqrtPriceLimitX96: 0
            })
        );
    }
}
