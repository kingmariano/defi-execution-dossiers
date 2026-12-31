// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./interfaces/INeemoRefundManager.sol";

contract NeemoRefundManagerNsASTR is INeemoRefundManager, Pausable, Ownable {
    using SafeERC20 for IERC20;

    /// @notice Minimum and maximum refund rates.
    uint256 public constant MIN_REFUND_RATE = 0.5 ether;
    uint256 public constant MAX_REFUND_RATE = 1 ether;

    /// @notice The ASTR token contract.
    IERC20 public astr;

    /// @notice The nsASTR token contract.
    IERC20 public nsASTR;

    /// @notice The treasury address for emergency withdrawals.
    address public treasury;

    /// @notice The developer address for administrative actions.
    address public dev;

    /// @notice nsASTR refund status.
    RefundStatus public refundStatus;

    /// @notice Modifier to restrict access to the developer.
    modifier onlyDev() {
        require(msg.sender == dev, "Not authorized");
        _;
    }

    /// @notice Initializes the contract.
    constructor(address _astr, address _nsASTR, address _treasury, address _owner, address _dev) Ownable(_owner) {
        if (_nsASTR == address(0x0)) revert InvalidInput("Invalid nsASTR Address");
        if (_astr == address(0x0)) revert InvalidInput("Invalid Astr Address");
        if (_treasury == address(0x0)) revert InvalidInput("Invalid Treasury Address");

        nsASTR = IERC20(_nsASTR);
        astr = IERC20(_astr);
        treasury = _treasury;
        dev = _dev;
    }

    /// @notice Starts the refund process with a specified refund rate.
    /// note : first transfer the ASTR amount to the contract. Then start the refund.
    function startRefund(uint256 _newRefundRate) external whenNotPaused onlyDev {
        if (_newRefundRate == 0) revert InvalidInput("Invalid Refund Rate");
        if (refundStatus.isRefundActive) revert InvalidInput("Refund Already Started");

        if (_newRefundRate < MIN_REFUND_RATE || _newRefundRate > MAX_REFUND_RATE) revert InvalidInput("Refund Rate Out of Bounds");

        refundStatus.refundRate = _newRefundRate;
        refundStatus.isRefundActive = true;

        emit LogStartRefund(_newRefundRate);
    }

    /// @notice Requests a refund by transferring nsASTR and receiving ASTR.
    function requestRefund(uint256 _amount) external whenNotPaused {
        if (!refundStatus.isRefundActive) revert InvalidInput("Refund Not Active");
        if (_amount == 0) revert InvalidInput("Invalid Refund Amount");
        if (_amount > nsASTR.balanceOf(msg.sender)) revert InvalidInput("Insufficient Balance");
        if (_amount > nsASTR.allowance(msg.sender, address(this))) revert InvalidInput("Allowance Exceeded");

        uint256 refundAmount = (_amount * refundStatus.refundRate) / 1e18;
        if (refundAmount == 0) revert InvalidInput("Refund Amount Invalid");
        if (refundAmount > astr.balanceOf(address(this))) revert InvalidInput("Insufficient Contract Balance");

        // Update refund status
        refundStatus.totalDeposited += _amount;
        refundStatus.totalClaimed += refundAmount;

        // Transfer nsASTR from user to contract
        nsASTR.safeTransferFrom(msg.sender, address(this), _amount);

        // Transfer ASTR to user
        astr.safeTransfer(msg.sender, refundAmount);

        // event
        emit LogRequestRefund(msg.sender, _amount, refundAmount);
    }

    /// @notice Emergency withdraw function to rescue tokens from the contract.
    function emergencyWithdraw(address _token) external whenPaused onlyOwner {
        if (_token == address(0x0)) revert InvalidInput("Invalid Token Address");

        // Rescue ERC20 tokens
        uint256 tokenBalance = IERC20(_token).balanceOf(address(this));
        if (tokenBalance == 0) revert EmergencyWithdrawFailed("No Tokens to Withdraw");
        IERC20(_token).safeTransfer(treasury, tokenBalance);

        // emit event
        emit LogEmergencyWithdraw(_token, tokenBalance, treasury);
    }

    /// @notice Pauses the contract.
    function pause() external whenNotPaused onlyDev {
        _pause();
    }

    /// @notice Unpauses the contract.
    function unpause() external whenPaused onlyDev {
        _unpause();
    }
}
