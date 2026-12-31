// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}
interface IUniV3Pool {
    function mint(address recipient, int24 tickLower, int24 tickUpper, uint128 amount, bytes calldata data) external returns (uint256 amount0, uint256 amount1);
}
interface IBunniToken is IERC20 {
    function totalSupply() external view returns (uint256);
    function hub() external view returns (address);
}
interface IBunniHub {
    struct BunniKey { address pool; int24 tickLower; int24 tickUpper; }
    struct DepositParams { BunniKey key; uint256 amount0Desired; uint256 amount1Desired; uint256 amount0Min; uint256 amount1Min; uint256 deadline; address recipient; }
    struct WithdrawParams { BunniKey key; address recipient; uint256 shares; uint256 amount0Min; uint256 amount1Min; uint256 deadline; }
    function deployBunniToken(BunniKey calldata key) external returns (address);
    function getBunniToken(BunniKey calldata key) external view returns (address);
    function deposit(DepositParams calldata params) external payable returns (uint256 shares, uint128 addedLiquidity, uint256 amount0, uint256 amount1);
    function withdraw(WithdrawParams calldata params) external returns (uint128 removedLiquidity, uint256 amount0, uint256 amount1);
}

/// @title BunniFirstDepositorExecutor
/// @notice Helper for the conditional Bunni v1 first-depositor arm/harvest sequence.
///         It exists only to handle the Uniswap V3 mint callback when donating
///         liquidity directly to BunniHub's position. NO-GO package: the path
///         requires a future victim deposit into the armed token and official UI
///         paths use multicall/sharesMin; do not arm live funds without a target.
contract BunniFirstDepositorExecutor {
    IBunniHub public constant HUB = IBunniHub(0xb5087F95643A9a4069471A28d32C569D9bd57fE4);
    IERC20 public constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 public constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    IUniV3Pool public constant POOL = IUniV3Pool(0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640);

    address public immutable owner;
    IBunniToken public token;
    IBunniHub.BunniKey public armedKey;

    event Armed(address token, int24 tickLower, int24 tickUpper, uint128 donationLiquidity);
    event Harvested(address token, uint256 shares, uint128 removedLiquidity);

    constructor(address owner_) {
        require(block.chainid == 1, "CHAIN");
        owner = owner_;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "OWNER");
        _;
    }

    receive() external payable {}

    function uniswapV3MintCallback(uint256 amount0Owed, uint256 amount1Owed, bytes calldata) external {
        require(msg.sender == address(POOL), "POOL");
        if (amount0Owed > 0) require(USDC.transfer(msg.sender, amount0Owed), "USDC");
        if (amount1Owed > 0) require(WETH.transfer(msg.sender, amount1Owed), "WETH");
    }

    /// Deploy fresh BunniToken (if absent), seed > MIN_INITIAL_SHARES, withdraw all
    /// but 1 share, then donate `donationLiquidity` directly to BunniHub's position.
    /// Pulls `fund0` USDC and `fund1` WETH from owner; any unused balance is swept back.
    function arm(
        address pool,
        int24 tickLower,
        int24 tickUpper,
        uint256 seed0,
        uint256 seed1,
        uint128 donationLiquidity,
        uint256 fund0,
        uint256 fund1
    ) external onlyOwner {
        IBunniHub.BunniKey memory key = IBunniHub.BunniKey({pool: pool, tickLower: tickLower, tickUpper: tickUpper});
        require(key.pool == address(POOL) && key.tickLower == -887200 && key.tickUpper == 887200, "KEY");
        require(fund0 >= seed0 && fund1 >= seed1, "FUND");
        require(USDC.transferFrom(owner, address(this), fund0), "PULL0");
        require(WETH.transferFrom(owner, address(this), fund1), "PULL1");
        USDC.approve(address(HUB), type(uint256).max);
        WETH.approve(address(HUB), type(uint256).max);

        address existing = HUB.getBunniToken(key);
        if (existing == address(0)) existing = HUB.deployBunniToken(key);
        token = IBunniToken(existing);
        require(token.totalSupply() == 0, "SUPPLY_NOT_ZERO");
        armedKey = key;

        (uint256 shares, uint128 addedLiquidity,,) = HUB.deposit(IBunniHub.DepositParams({
            key: key, amount0Desired: seed0, amount1Desired: seed1,
            amount0Min: 0, amount1Min: 0, deadline: type(uint256).max, recipient: address(this)
        }));
        require(addedLiquidity > 1e9, "MIN_INITIAL_SHARES");
        require(shares > 1, "SHARES");
        HUB.withdraw(IBunniHub.WithdrawParams({
            key: key, recipient: owner, shares: shares - 1,
            amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
        }));
        require(token.totalSupply() == 1 && token.balanceOf(address(this)) == 1, "NOT_ONE_SHARE");

        if (donationLiquidity > 0) {
            POOL.mint(address(HUB), key.tickLower, key.tickUpper, donationLiquidity, "");
        }
        // Return unused funding to owner.
        uint256 u = USDC.balanceOf(address(this));
        uint256 w = WETH.balanceOf(address(this));
        if (u > 0) USDC.transfer(owner, u);
        if (w > 0) WETH.transfer(owner, w);
        emit Armed(existing, key.tickLower, key.tickUpper, donationLiquidity);
    }

    /// After a victim deposit, burn the executor's 1 share and send proceeds to owner.
    function harvest(address pool, int24 tickLower, int24 tickUpper) external onlyOwner {
        IBunniHub.BunniKey memory key = IBunniHub.BunniKey({pool: pool, tickLower: tickLower, tickUpper: tickUpper});
        address t = HUB.getBunniToken(key);
        require(t != address(0), "NO_TOKEN");
        IBunniToken share = IBunniToken(t);
        uint256 shares = share.balanceOf(address(this));
        require(shares > 0, "NO_SHARES");
        (uint128 removed,,) = HUB.withdraw(IBunniHub.WithdrawParams({
            key: key, recipient: owner, shares: shares,
            amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
        }));
        emit Harvested(t, shares, removed);
    }
}
