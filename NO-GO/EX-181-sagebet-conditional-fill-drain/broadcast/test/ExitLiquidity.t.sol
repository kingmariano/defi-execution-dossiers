// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";

interface IERC20E {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IUniV3PoolE {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function fee() external view returns (uint24);
    function liquidity() external view returns (uint128);
}

/// @notice Measures USDC.e -> native USDC exit via Uniswap V3 0.01% pool.
/// Pool token0 = native USDC (0xaf88...), token1 = USDC.e (0xFF97...).
contract ExitSwapper181 {
    address public immutable pool;
    address public immutable usdc;
    address public immutable usdce;
    constructor(address _pool, address _usdc, address _usdce) {
        pool = _pool; usdc = _usdc; usdce = _usdce;
        IERC20E(_usdce).approve(_pool, type(uint256).max);
    }
    function sellUsdce(uint256 amountIn, uint160 limit) external returns (uint256 usdcOut) {
        uint256 before = IERC20E(usdc).balanceOf(address(this));
        IUniV3PoolE(pool).swap(address(this), false, int256(amountIn), limit, "");
        usdcOut = IERC20E(usdc).balanceOf(address(this)) - before;
    }
    function uniswapV3SwapCallback(int256, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == pool, "bad caller");
        if (amount1Delta > 0) require(IERC20E(usdce).transfer(pool, uint256(amount1Delta)), "pay");
    }
}

contract ExitLiquidity181 is Test {
    address constant POOL = 0x8e295789c9465487074a65b1ae9Ce0351172393f;
    address constant USDC = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831;
    address constant USDC_E = 0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8;
    uint160 constant MAX_SQRT = 1461446703485210103287273052203988822378723970340;

    function test_usdce_to_usdc_exit() public {
        uint256 fb = vm.envUint("FORK_BLOCK");
        vm.createSelectFork(vm.envString("RPC_URL"), fb);
        emit log_named_uint("fork_block", fb);
        emit log_named_uint("pool_usdc_before", IERC20E(USDC).balanceOf(POOL));
        emit log_named_uint("pool_usdce_before", IERC20E(USDC_E).balanceOf(POOL));
        emit log_named_uint("pool_fee", IUniV3PoolE(POOL).fee());
        uint256 amountIn = 1_831_528; // $1.831528
        deal(USDC_E, address(this), amountIn);
        ExitSwapper181 sw = new ExitSwapper181(POOL, USDC, USDC_E);
        IERC20E(USDC_E).transfer(address(sw), amountIn);
        uint256 out = sw.sellUsdce(amountIn, MAX_SQRT);
        emit log_named_uint("amount_in_usdce_raw", amountIn);
        emit log_named_uint("amount_out_usdc_raw", out);
        emit log_named_uint("slippage_loss_raw", amountIn - out);
        assertGt(out, 1_800_000, "deep pool should output ~1.83 USDC");
    }
}
