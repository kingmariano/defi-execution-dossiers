// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ReentrancyGuard} from "openzeppelin-contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "openzeppelin-contracts/access/Ownable.sol";
import {IERC20} from "openzeppelin-contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "openzeppelin-contracts/token/ERC20/utils/SafeERC20.sol";

interface IPermit2 {
    function approve(address token, address spender, uint160 amount, uint48 expiration) external;
}

/// @title GuaveRouter
/// @notice Collects an ETH fee via msg.value, then executes a swap through the
///         whitelisted KyberSwap MetaRouter.
/// @dev Swap calldata is produced off-chain by the aggregator API and forwarded
///      verbatim to the whitelisted router. The contract pulls srcToken from
///      the caller (requires prior approval), approves the router, executes,
///      and forwards all received dstToken (plus any srcToken dust) back to
///      the caller.
contract GuaveRouter is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    /// @notice Canonical Permit2 (same address on all major chains).
    IPermit2 public constant PERMIT2 = IPermit2(0x000000000022D473030F116dDEE9F6B43aC78BA3);

    /// @notice Fee collector that receives the ETH fee.
    address public feeCollector;

    /// @notice ETH fee required per tier, set by owner to track ETH/USD.
    ///         The frontend computes the tier from the input's USD value; the
    ///         contract enforces msg.value >= tierFees[tier]. Tiers beyond
    ///         tierCount-1 are clamped to the highest configured tier.
    mapping(uint8 => uint256) public tierFees;

    /// @notice Number of active tiers (indices 0..tierCount-1).
    uint8 public tierCount;

    /// @notice Whitelisted swap routers (KyberSwap MetaRouter).
    mapping(address => bool) public whitelistedRouters;

    /// @notice Addresses exempt from the swap fee (e.g. bootstrapper wallet).
    mapping(address => bool) public feeWhitelist;

    event SwapExecuted(
        address indexed router,
        address indexed user,
        address srcToken,
        address dstToken,
        uint256 srcAmount,
        uint256 dstAmount,
        uint256 feePaid
    );
    event RouterWhitelistUpdated(address indexed router, bool allowed);
    event FeeCollectorUpdated(address indexed feeCollector);

    error RouterNotWhitelisted(address router);
    error SwapFailed(bytes returnData);
    error FeeTransferFailed();
    error InsufficientFee(uint256 required, uint256 sent);
    error ZeroAddress();

    constructor(address _feeCollector, address _swapRouter) Ownable(msg.sender) {
        if (_feeCollector == address(0) || _swapRouter == address(0)) revert ZeroAddress();
        feeCollector = _feeCollector;
        whitelistedRouters[_swapRouter] = true;
        emit FeeCollectorUpdated(_feeCollector);
        emit RouterWhitelistUpdated(_swapRouter, true);
    }

    /// @notice Execute a swap through a whitelisted router.
    /// @param router The swap router (must be whitelisted; 1inch v5 on Base).
    /// @param srcToken Token being sold (pulled from caller).
    /// @param srcAmount Amount of srcToken to pull from the caller.
    /// @param dstToken Token being bought (entire received balance is sent to caller).
    /// @param tier Fee tier index corresponding to the input's USD value.
    /// @param swapCalldata Calldata from the aggregator API for the whitelisted router.
    /// @return dstAmount Amount of dstToken received and forwarded to the caller.
    /// @dev msg.value is treated as the Guave fee and forwarded to the FeeCollector.
    ///      Build the aggregator API call with sender/recipient = this contract.
    function swap(
        address router,
        address srcToken,
        uint256 srcAmount,
        address dstToken,
        uint8 tier,
        bytes calldata swapCalldata
    ) external payable nonReentrant returns (uint256 dstAmount) {
        if (!whitelistedRouters[router]) revert RouterNotWhitelisted(router);

        uint256 feePaid = msg.value;
        if (!feeWhitelist[msg.sender]) {
            uint8 effective = tier < tierCount ? tier : (tierCount == 0 ? 0 : tierCount - 1);
            uint256 required = tierFees[effective];
            if (feePaid < required) revert InsufficientFee(required, feePaid);
        }
        if (feePaid > 0) {
            (bool sent,) = feeCollector.call{value: feePaid}("");
            if (!sent) revert FeeTransferFailed();
        }

        // Pull the source tokens from the caller (requires ERC20 approval).
        IERC20(srcToken).safeTransferFrom(msg.sender, address(this), srcAmount);

        // Give the router exactly what it needs, then execute.
        IERC20(srcToken).forceApprove(router, srcAmount);

        uint256 dstBefore = IERC20(dstToken).balanceOf(address(this));
        (bool ok, bytes memory ret) = router.call(swapCalldata);
        if (!ok) {
            IERC20(srcToken).forceApprove(router, 0);
            revert SwapFailed(ret);
        }
        dstAmount = IERC20(dstToken).balanceOf(address(this)) - dstBefore;

        // Clean up allowance and forward all proceeds + any src dust.
        IERC20(srcToken).forceApprove(router, 0);
        if (dstAmount > 0) IERC20(dstToken).safeTransfer(msg.sender, dstAmount);
        uint256 srcDust = IERC20(srcToken).balanceOf(address(this));
        if (srcDust > 0) IERC20(srcToken).safeTransfer(msg.sender, srcDust);

        emit SwapExecuted(router, msg.sender, srcToken, dstToken, srcAmount, dstAmount, feePaid);
    }

    /// @notice Approve a token for spending by a whitelisted router via Permit2.
    /// @dev For callers that prefer Permit2-based approvals. The contract's own
    ///      swap() flow uses direct ERC20 allowances instead.
    function approveViaPermit2(address token, address spender, uint160 amount, uint48 expiration) external {
        if (!whitelistedRouters[spender]) revert RouterNotWhitelisted(spender);
        PERMIT2.approve(token, spender, amount, expiration);
    }

    function setRouterWhitelisted(address router, bool allowed) external onlyOwner {
        whitelistedRouters[router] = allowed;
        emit RouterWhitelistUpdated(router, allowed);
    }

    /// @notice Set the fee for a single tier.
    function setTierFee(uint8 tier, uint256 fee) external onlyOwner {
        tierFees[tier] = fee;
    }

    /// @notice Set the number of active tiers (indices 0..tierCount-1).
    function setTierCount(uint8 count) external onlyOwner {
        tierCount = count;
    }

    /// @notice Exempt or un-exempt an address from swap fees.
    function setFeeWhitelist(address addr, bool exempt) external onlyOwner {
        feeWhitelist[addr] = exempt;
    }

    function setFeeCollector(address _feeCollector) external onlyOwner {
        if (_feeCollector == address(0)) revert ZeroAddress();
        feeCollector = _feeCollector;
        emit FeeCollectorUpdated(_feeCollector);
    }

    /// @notice Rescue tokens accidentally sent to this contract.
    function rescueToken(address token, address to, uint256 amount) external onlyOwner {
        IERC20(token).safeTransfer(to, amount);
    }
}
