// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IKeys {
    function buyKeys(address creator, uint256 amount) external payable;
    function claim(address creator, address[] calldata subscribers) external;
    function getBuyPriceAfterFee(address creator, uint256 amount) external view returns (uint256 basePrice, uint256 protocolFee);
    function getSellPrice(address creator, uint256 amount) external view returns (uint256);
    function getSellPriceAfterFee(address creator, uint256 amount) external view returns (uint256 basePrice, uint256 protocolFee);
    function totalSupplies(address creator) external view returns (uint256);
    function subscriberInfo(address creator, address subscriber) external view returns (uint256 balance, uint256 lastPurchaseTimestamp);
    function unlockedBuys(address creator) external view returns (bool);
    function getValidBalance(address creator, address subscriber) external view returns (uint256);
    function PERIOD_DURATION() external view returns (uint256);
    function decaySubscriberFeePercent() external view returns (uint256);
    function decayProtocolFeePercent() external view returns (uint256);
    function protocolFeePercent() external view returns (uint256);
    function owner() external view returns (address);
}

/// @title FanFunAtomic
/// @notice Atomic buy-1-key + duplicate-entry claim executor for the live fan.fun Keys
///         contract on HyperEVM (chain id 999). Deployment and claim happen in one
///         constructor transaction so a public sequencer cannot interleave a griefing
///         claim between the key purchase and the claim.
///         NO-GO package: expected current-size profit is below the $5 floor and below
///         the HyperEVM exit/bridge cost. Do not broadcast without reading README.md.
contract FanFunAtomic {
    IKeys public constant KEYS = IKeys(0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44);

    address payable public immutable beneficiary;
    address public immutable creator;
    uint256 public immutable copies;
    uint256 public feeReceived;

    event Executed(address indexed creator, uint256 buyCost, uint256 copies, uint256 feeReceived, uint256 sent);

    constructor(
        address creator_,
        address[] memory decayedSubscribers,
        uint256 copies_,
        address payable beneficiary_
    ) payable {
        require(block.chainid == 999, "CHAIN");
        require(copies_ >= 1 && copies_ <= 180, "COPIES");
        require(decayedSubscribers.length >= 1, "SUBS");
        require(beneficiary_ != address(0), "BENEFICIARY");
        creator = creator_;
        copies = copies_;
        beneficiary = beneficiary_;

        (uint256 basePrice, uint256 protocolFee) = KEYS.getBuyPriceAfterFee(creator_, 1);
        uint256 cost = basePrice + protocolFee;
        require(msg.value >= cost, "VALUE");

        // Buy exactly one fresh key. Fresh keys have lastPurchaseTimestamp = now,
        // so they do not decay in the same claim.
        KEYS.buyKeys{value: cost}(creator_, 1);

        uint256 n = decayedSubscribers.length;
        address[] memory subscribers = new address[](n + copies_);
        for (uint256 i = 0; i < n; i++) subscribers[i] = decayedSubscribers[i];
        for (uint256 i = 0; i < copies_; i++) subscribers[n + i] = address(this);
        uint256 beforeBal = address(this).balance;
        KEYS.claim(creator_, subscribers);
        feeReceived = address(this).balance - beforeBal;

        uint256 sent = address(this).balance;
        (bool ok,) = beneficiary_.call{value: sent}("");
        require(ok, "SEND");
        emit Executed(creator_, cost, copies_, feeReceived, sent);
    }

    receive() external payable {}
}
