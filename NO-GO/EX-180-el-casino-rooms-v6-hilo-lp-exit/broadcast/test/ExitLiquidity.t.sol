// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";

interface IERC20X {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IUniV3Pool {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
    function token0() external view returns (address);
    function token1() external view returns (address);
}

/// @notice Measures real WETH exit obtainable from the official WTF/WETH 1% pool.
/// Pool token0 = WETH (0x0Bd7...), token1 = WTF (0x334e...).
contract ExitSwapper {
    address public immutable pool;
    address public immutable weth;
    address public immutable wtf;
    address public immutable owner;

    constructor(address _pool, address _weth, address _wtf, address _owner) {
        pool = _pool; weth = _weth; wtf = _wtf; owner = _owner;
        IERC20X(_wtf).approve(_pool, type(uint256).max);
    }

    function sellWtf(uint256 amountIn, uint160 limit) external returns (uint256 wethOut) {
        uint256 before = IERC20X(weth).balanceOf(address(this));
        IUniV3Pool(pool).swap(address(this), false, int256(amountIn), limit, "");
        wethOut = IERC20X(weth).balanceOf(address(this)) - before;
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == pool, "bad caller");
        if (amount1Delta > 0) {
            require(IERC20X(wtf).transfer(pool, uint256(amount1Delta)), "wtf pay");
        }
    }

    function sweep(address token) external {
        require(msg.sender == owner, "owner");
        IERC20X(token).transfer(owner, IERC20X(token).balanceOf(address(this)));
    }
}

contract ExitLiquidity is Test {
    address constant POOL = 0x8c0C346DB1fC61C710e45fe50A767a50febee776;
    address constant POOL_TEST = 0xcCa42D24de71d557f5811dDb81d997C3Bc64013D;
    address constant WETH = 0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73;
    address constant WTF = 0x334eCF7C48AF13c035d17856f980699Aa76f47fd;
    address constant TESTT = 0xF60E383667DDCdf98327601dAb236e41bF673537;
    uint256 constant PIN = 145888100;
    uint160 constant MAX_SQRT = 1461446703485210103287273052203988822378723970341; // Uniswap MAX_SQRT_RATIO - 1

    function test_wtf_exit_cap_fresh_pin() public {
        vm.createSelectFork(vm.envString("RPC_URL"), PIN);
        uint256 poolWethBefore = IERC20X(WETH).balanceOf(POOL);
        uint256 poolWtfBefore = IERC20X(WTF).balanceOf(POOL);
        emit log_named_uint("pool_WETH_wei", poolWethBefore);
        emit log_named_uint("pool_WTF_wei", poolWtfBefore);

        // Sell the full gross token profit from the target room (689,783.035952489732194949 WTF).
        uint256 sellAmount = 689783035952489732194949;
        deal(WTF, address(this), sellAmount);
        ExitSwapper sw = new ExitSwapper(POOL, WETH, WTF, address(this));
        IERC20X(WTF).transfer(address(sw), sellAmount);
        uint256 wethOut = sw.sellWtf(sellAmount, MAX_SQRT);
        emit log_named_uint("sell_WTF_wei", sellAmount);
        emit log_named_uint("WETH_out_wei", wethOut);
        emit log_named_uint("pool_WETH_after_wei", IERC20X(WETH).balanceOf(POOL));
        emit log_named_uint("pool_WTF_after_wei", IERC20X(WTF).balanceOf(POOL));
        assertLe(wethOut, poolWethBefore, "cannot receive more WETH than pool held");
    }

    function test_test_exit_cap_fresh_pin() public {
        vm.createSelectFork(vm.envString("RPC_URL"), PIN);
        uint256 poolWethBefore = IERC20X(WETH).balanceOf(POOL_TEST);
        uint256 sellAmount = 689621497300127821129437; // sibling gross token profit
        deal(TESTT, address(this), sellAmount);
        ExitSwapper sw = new ExitSwapper(POOL_TEST, WETH, TESTT, address(this));
        IERC20X(TESTT).transfer(address(sw), sellAmount);
        uint256 wethOut = sw.sellWtf(sellAmount, MAX_SQRT);
        emit log_named_uint("test_pool_WETH_wei", poolWethBefore);
        emit log_named_uint("test_WETH_out_wei", wethOut);
        assertLe(wethOut, poolWethBefore, "cannot receive more WETH than pool held");
    }
}
