// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface IERC20Like {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
}

interface IWETHLike is IERC20Like {
    function deposit() external payable;
}

interface IUniswapV3PoolLike {
    function swap(
        address recipient,
        bool zeroForOne,
        int256 amountSpecified,
        uint160 sqrtPriceLimitX96,
        bytes calldata data
    ) external returns (int256 amount0, int256 amount1);
}

interface ICFAv1ForwarderLike {
    function createFlow(address token, address sender, address receiver, int96 flowRate, bytes calldata userData)
        external
        returns (bool);
    function deleteFlow(address token, address sender, address receiver, bytes calldata userData)
        external
        returns (bool);
}

interface ITorexLike {
    function moveLiquidity(bytes calldata moverData)
        external
        returns (
            uint256 durationSinceLastLME,
            uint256 twapSinceLastLME,
            uint256 inAmount,
            uint256 minOutAmount,
            uint256 outAmount,
            uint256 actualOutAmount
        );
    function estimateApprovalRequired(int96 flowRate) external view returns (uint256);
}

interface IGDApoolLike {
    function claimAll(address memberAddr) external returns (bool);
}

interface IETHxLike is IERC20Like {
    function downgradeToETH(uint256 amount) external;
}

/// @title SuperBoring TOREX stranded outToken sweeper (Base)
/// @notice Deploy with the beneficiary EOA, then call sweep() with a tiny msg.value
///         (>= ~1e9 wei ETH is plenty) from the beneficiary. All proceeds go to the beneficiary.
contract SuperBoringSweeper {
    address internal constant TOREX = 0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be;
    address internal constant OUT_POOL = 0x818fFED19191CB7d0514601E8293E7839B165B61;
    address internal constant SUP = 0xa69f80524381275A7fFdb3AE01c54150644c8792;
    address internal constant ETHX = 0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93;
    address internal constant WETH = 0x4200000000000000000000000000000000000006;
    address internal constant SUP_WETH_POOL = 0xc4838FbEef72Ba0719A4C4F1eFEec68991b74A20;
    address internal constant CFA_FORWARDER = 0xcfA132E353cB4E398080B9700609bb008eceB125;
    address internal constant OUT_POOL_ADMIN_NOT_USED = address(0);
    uint160 internal constant MIN_SQRT_RATIO = 4295128739;

    address payable public immutable beneficiary;

    error NotBeneficiary();
    error NotPool();
    error NotTorex();
    error InsufficientSup();

    constructor(address payable _beneficiary) {
        beneficiary = _beneficiary;
    }

    receive() external payable {}

    /// @dev Requires only a dust amount of ETH to buy enough SUP for the flow buffer + back charge.
    function sweep() external payable {
        if (msg.sender != beneficiary) revert NotBeneficiary();

        uint256 required = ITorexLike(TOREX).estimateApprovalRequired(1) + 20_000 + 1;

        // Buy SUP with a tiny amount of ETH (msg.value).
        IWETHLike(WETH).deposit{value: msg.value}();
        IUniswapV3PoolLike(SUP_WETH_POOL).swap(
            address(this), true, int256(msg.value), MIN_SQRT_RATIO + 1, ""
        );
        if (IERC20Like(SUP).balanceOf(address(this)) < required) revert InsufficientSup();

        IERC20Like(SUP).approve(TOREX, type(uint256).max);
        if (!ICFAv1ForwarderLike(CFA_FORWARDER).createFlow(SUP, address(this), TOREX, 1, "")) {
            revert InsufficientSup();
        }

        ITorexLike(TOREX).moveLiquidity("");

        if (!IGDApoolLike(OUT_POOL).claimAll(address(this))) {
            revert InsufficientSup();
        }

        // Close the flow to release the Superfluid buffer and zero the member units.
        ICFAv1ForwarderLike(CFA_FORWARDER).deleteFlow(SUP, address(this), TOREX, "");

        // Redeem Super ETH (ETHx) 1:1 to native ETH.
        IETHxLike(ETHX).downgradeToETH(IERC20Like(ETHX).balanceOf(address(this)));

        // Return any leftover SUP dust to the beneficiary.
        uint256 supLeft = IERC20Like(SUP).balanceOf(address(this));
        if (supLeft > 0) IERC20Like(SUP).transfer(beneficiary, supLeft);

        (bool ok, ) = beneficiary.call{value: address(this).balance}("");
        require(ok, "ETH transfer failed");
    }

    /// @dev TOREX liquidity-mover callback. Supplies zero outToken because minOutAmount == 0
    ///      when the TOREX has zero in-token liquidity.
    function moveLiquidityCallback(address, address, uint256, uint256, bytes calldata)
        external
        view
        returns (bool)
    {
        if (msg.sender != TOREX) revert NotTorex();
        return true;
    }

    /// @dev Uniswap V3 swap callback for the SUP/WETH pool.
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        if (msg.sender != SUP_WETH_POOL) revert NotPool();
        if (amount0Delta > 0) IERC20Like(WETH).transfer(msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) IERC20Like(SUP).transfer(msg.sender, uint256(amount1Delta));
    }
}
