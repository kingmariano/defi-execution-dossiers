// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./interfaces/INeemoRefundManager.sol";

contract NeemoRefundManagerNrETH is INeemoRefundManager, Pausable, Ownable {
    using SafeERC20 for IERC20;

    /// @notice Minimum and maximum refund rates.
    uint256 public constant MIN_REFUND_RATE = 0.5 ether;
    uint256 public constant MAX_REFUND_RATE = 1 ether;

    /// @notice The nrETH token contract.
    IERC20 public nrETH;

    /// @notice The treasury address for emergency withdrawals.
    address public treasury;

    /// @notice The developer address for administrative actions.
    address public dev;

    /// @notice nrETH refund status.
    RefundStatus public refundStatus;

    /// @notice Modifier to restrict access to the developer.
    modifier onlyDev() {
        require(msg.sender == dev, "Not authorized");
        _;
    }

    /// @notice Initializes the contract.
    constructor(address _nrETH, address _treasury, address _owner, address _dev) Ownable(_owner) {
        if (_nrETH == address(0x0)) revert InvalidInput("Invalid nrETH Address");
        if (_treasury == address(0x0)) revert InvalidInput("Invalid Treasury Address");
        if (_dev == address(0x0)) revert InvalidInput("Invalid Developer Address");

        nrETH = IERC20(_nrETH);
        treasury = _treasury;
        dev = _dev;
    }

    /// @notice Starts the refund process with a specified refund rate.
    /// note : first transfer the ETH amount to the contract. Then start the refund.
    function startRefund(uint256 _newRefundRate) external whenNotPaused onlyDev {
        if (_newRefundRate == 0) revert InvalidInput("Invalid Refund Rate");
        if (refundStatus.isRefundActive) revert InvalidInput("Refund Already Started");

        if (_newRefundRate < MIN_REFUND_RATE || _newRefundRate > MAX_REFUND_RATE) revert InvalidInput("Refund Rate Out of Bounds");

        refundStatus.refundRate = _newRefundRate;
        refundStatus.isRefundActive = true;

        emit LogStartRefund(_newRefundRate);
    }

    /// @notice Requests a refund by transferring nrETH and receiving ETH.
    function requestRefund(uint256 _amount) external whenNotPaused {
        if (!refundStatus.isRefundActive) revert InvalidInput("Refund Not Active");
        if (_amount == 0) revert InvalidInput("Invalid Refund Amount");
        if (_amount > nrETH.balanceOf(msg.sender)) revert InvalidInput("Insufficient Balance");
        if (_amount > nrETH.allowance(msg.sender, address(this))) revert InvalidInput("Allowance Exceeded");

        uint256 refundAmount = (_amount * refundStatus.refundRate) / 1e18;
        if (refundAmount == 0) revert InvalidInput("Refund Amount Invalid");
        if (refundAmount > address(this).balance) revert InvalidInput("Insufficient Contract Balance");

        // Update refund status
        refundStatus.totalDeposited += _amount;
        refundStatus.totalClaimed += refundAmount;

        // Transfer nrETH from user to contract
        nrETH.safeTransferFrom(msg.sender, address(this), _amount);

        // Transfer ETH to user
        (bool success, ) = msg.sender.call{ value: refundAmount }("");
        if (!success) revert InvalidInput("ETH Transfer Failed");

        // event
        emit LogRequestRefund(msg.sender, _amount, refundAmount);
    }

    /// @notice Emergency withdraw function to rescue tokens from the contract.
    function emergencyWithdraw(address _token) external whenPaused onlyOwner {
        uint256 tokenBalance = 0;
        if (_token == address(0x0)) {
            // Rescue ETH
            tokenBalance = address(this).balance;
            if (tokenBalance == 0) revert EmergencyWithdrawFailed("No ETH to Withdraw");
            (bool success, ) = treasury.call{ value: tokenBalance }("");
            if (!success) revert EmergencyWithdrawFailed("Token Transfer Failed");
        } else {
            // Rescue ERC20 tokens
            tokenBalance = IERC20(_token).balanceOf(address(this));
            if (tokenBalance == 0) revert EmergencyWithdrawFailed("No Tokens to Withdraw");
            IERC20(_token).safeTransfer(treasury, tokenBalance);
        }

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

    receive() external payable {
        // Accept ETH deposits
    }
}
