// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function allowance(address, address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
}

interface IWETH is IERC20 {
    function deposit() external payable;
    function withdraw(uint256) external;
}

interface IUniswapV2Factory {
    function getPair(address, address) external view returns (address);
    function createPair(address, address) external returns (address);
}

interface IUniswapV2Pair is IERC20 {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function mint(address) external returns (uint256 liquidity);
    function burn(address) external returns (uint256 amount0, uint256 amount1);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
    function sync() external;
}

interface IUniswapV2Router02 {
    function addLiquidity(
        address tokenA,
        address tokenB,
        uint amountADesired,
        uint amountBDesired,
        uint amountAMin,
        uint amountBMin,
        address to,
        uint deadline
    ) external returns (uint amountA, uint amountB, uint liquidity);

    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint liquidity,
        uint amountAMin,
        uint amountBMin,
        address to,
        uint deadline
    ) external returns (uint amountA, uint amountB);

    function swapExactTokensForTokens(
        uint amountIn,
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);

    function swapTokensForExactTokens(
        uint amountOut,
        uint amountInMax,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);
}

interface IIndexedOracle {
    function updatePrice(address token) external returns (bool);
    function updatePrices(address[] calldata tokens) external returns (bool[] memory);
    function canUpdatePrice(address token) external view returns (bool);
    function computeTwoWayAveragePrice(address token, uint256 minTimeElapsed, uint256 maxTimeElapsed)
        external view returns (uint224 priceAverage, uint224 ethPriceAverage);
    function computeAverageEthForTokens(address token, uint256 tokenAmount, uint256 minTimeElapsed, uint256 maxTimeElapsed)
        external view returns (uint144);
    function computeAverageTokensForEth(address token, uint256 wethAmount, uint256 minTimeElapsed, uint256 maxTimeElapsed)
        external view returns (uint144);
}

interface IUnboundTokenSeller {
    function getPremiumPercent() external view returns (uint8);
    function oracle() external view returns (address);
    function controller() external view returns (address);
    function calcOutGivenIn(address tokenIn, address tokenOut, uint256 amountIn) external view returns (uint256 amountOut);
    function calcInGivenOut(address tokenIn, address tokenOut, uint256 amountOut) external view returns (uint256 amountIn);
    function executeSwapTokensForExactTokens(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        address[] calldata path
    ) external returns (uint256 premiumPaidToCaller);
    function executeSwapExactTokensForTokens(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        address[] calldata path
    ) external returns (uint256 premiumPaidToCaller);
}

interface IIndexPool {
    struct Record {
        bool bound;
        bool ready;
        uint40 lastDenormUpdate;
        uint96 denorm;
        uint96 desiredDenorm;
        uint8 index;
        uint256 balance;
    }
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function totalSupply() external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function getCurrentTokens() external view returns (address[] memory);
    function getTokenRecord(address token) external view returns (Record memory);
    function getBalance(address token) external view returns (uint256);
    function getUsedBalance(address token) external view returns (uint256);
    function getMinimumBalance(address token) external view returns (uint256);
    function getController() external view returns (address);
    function getSwapFee() external view returns (uint256);
    function getExitFee() external view returns (uint256);
    function isPublicSwap() external view returns (bool);
    function gulp(address token) external;
}
