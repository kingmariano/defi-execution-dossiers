// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./interfaces/IERC20.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";

contract BlazpayRelayer is
    Initializable,
    OwnableUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    mapping(bytes32 => bool) public executedTransactions;
    bool public enableFees;
    uint256 public inPercentFee; // 100 = 0.01%
    uint256 public feeAmount;

    event MetaTransactionExecuted(
        address indexed user,
        address targetContract,
        bytes data
    );

    struct MetaTransaction {
        address user;
        address targetContract;
        bytes data;
        uint256 amount;
        address token;
        bool isNative;
        address spender;
        uint256 nativeValue;
    }

    function initialize(address initialOwner_) public initializer {
        __Ownable_init(initialOwner_);
        __UUPSUpgradeable_init();
        transferOwnership(initialOwner_);
        enableFees = false;
        inPercentFee = 0;
        feeAmount = 0;
    }

    function executeMetaTransactionSwap(
        MetaTransaction memory _metaTx
    ) public payable whenNotPaused() nonReentrant {
        bytes32 txHash = getTypedMessageHash(_metaTx);
        require(
            !executedTransactions[txHash],
            "BlazpayRelayer: Transaction already executed"
        );

        uint256 fee;

        if (_metaTx.isNative == false) {
            //Transfer the erc20 token to contract
            IERC20(_metaTx.token).transferFrom(
                msg.sender,
                address(this),
                _metaTx.amount
            );
            // approve the sepnder from contract
            IERC20(_metaTx.token).approve(_metaTx.spender, _metaTx.amount);
            if (inPercentFee !=0 && enableFees)
                IERC20(_metaTx.token).transferFrom(
                    msg.sender,
                    address(this),
                    (_metaTx.amount * inPercentFee) / 10000
                );
        } else {
            fee = feeAmount != 0
                ? feeAmount
                : (_metaTx.amount * inPercentFee) / 10000;
            require(
                _metaTx.nativeValue + fee >= msg.value,
                "BlazpayRelayer: Provide correct value"
            );
        }

        // Try to execute the provided data on the target contract
        (bool success, bytes memory returnData) = _metaTx.targetContract.call{
            value: !enableFees ? _metaTx.nativeValue : msg.value - fee
        }(_metaTx.data);

        if (!success) {
            // If the call reverted, try to extract and revert with the error message
            if (returnData.length > 0) {
                // The call reverted with a reason, extract it
                assembly {
                    let returnData_size := mload(returnData)
                    revert(add(32, returnData), returnData_size)
                }
            } else {
                revert("Transaction execution failed");
            }
        }

        executedTransactions[txHash] = true;

        emit MetaTransactionExecuted(
            msg.sender,
            _metaTx.targetContract,
            _metaTx.data
        );
    }

    receive() external payable {}

    fallback() external payable {}

    function getTypedMessageHash(
        MetaTransaction memory _metaTx
    ) public pure returns (bytes32) {
        return
            keccak256(
                abi.encodePacked(
                    "\x19\x01",
                    keccak256(
                        abi.encode(
                            _metaTx.user,
                            _metaTx.targetContract,
                            keccak256(_metaTx.data)
                        )
                    )
                )
            );
    }

    // Only owner optrations
    function withdrawEth() external onlyOwner {
        (bool sent, ) = payable(msg.sender).call{value: address(this).balance}(
            ""
        );
        require(sent, "BlazpayRelayer: Could not withdraw ETH.");
    }

    function withdrawToken(address token) external onlyOwner {
        uint256 balance = IERC20(token).balanceOf(address(this));
        require(balance > 0, "BlazpayRelayer: No tokens to withdraw");
        IERC20(token).transfer(msg.sender, balance);
    }

    function setFeeEnable(bool _enableFees) external onlyOwner {
        enableFees = _enableFees;
    }

    function setFees(
        uint256 _feeAmount,
        uint256 _inPercentFee
    ) external onlyOwner {
        require(
            _feeAmount == 0 || _inPercentFee == 0,
            "BlazpayRelayer: Cannot set both fee and in-percent"
        );
        feeAmount = _feeAmount;
        inPercentFee = _inPercentFee;
    }

    function pause() public onlyOwner {
        _pause();
    }

    function unpause() public onlyOwner {
        _unpause();
    }

    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyOwner {}
}