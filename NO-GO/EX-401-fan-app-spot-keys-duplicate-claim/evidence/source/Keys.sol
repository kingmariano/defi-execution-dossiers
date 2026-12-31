// SPDX-License-Identifier: BUSL-1.1
pragma solidity =0.8.28;

import {Ownable} from "lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import {IKeys} from "./IKeys.sol";
import {KeysLibrary} from "./KeysLibrary.sol";

contract Keys is Ownable, IKeys {
    /// @dev The denominator used for basis point calculations (100% = 10000)
    uint256 private constant BASIS_POINTS = 10_000;

    /// @dev The initial decay protocol fee percentage in basis points (10% = 1000)
    uint256 private constant INITIAL_DECAY_FEE_PERCENT = 1000;

    /// @dev The amount subtracted from protocol fee to prevent rounding issues
    uint256 private constant PROTOCOL_FEE_ADJUSTMENT = 1;

    /// @dev The minimum number of keys that must be kept during mid-period sells
    uint256 private constant MIN_KEYS_DURING_PERIOD = 1;

    /// @dev Total supply of keys for each creator
    mapping(address creator => uint256 totalSupply) public totalSupplies;
    /// @dev Subscriber info per creator
    mapping(address creator => mapping(address subscriber => Subscriber)) public subscriberInfo;

    /// @dev Unlock buys for a creator's keys
    mapping(address creator => bool isBuyUnlocked) public unlockedBuys;

    /// @dev The duration of one period in seconds
    uint256 public constant PERIOD_DURATION = 1 days;

    /// @dev The address to send protocol fees to
    address public protocolFeeDestination;
    /// @dev The percentage of the price that goes to the protocol (in basis points, 1 = 0.01%)
    uint256 public protocolFeePercent;
    /// @dev The percentage of decay value that goes to the protocol (in basis points, 1 = 0.01%)
    uint256 public decayProtocolFeePercent;
    /// @dev The percentage of decay value that goes to subscribers (in basis points, 1 = 0.01%)
    uint256 public decaySubscriberFeePercent;

    // Constructor and Initialization Functions
    constructor(address _protocolFeeDestination, uint256 _protocolFeePercent) Ownable(msg.sender) {
        protocolFeeDestination = _protocolFeeDestination;
        protocolFeePercent = _protocolFeePercent;
        decayProtocolFeePercent = INITIAL_DECAY_FEE_PERCENT;
        decaySubscriberFeePercent = INITIAL_DECAY_FEE_PERCENT;
    }

    function setFeeDestination(address _feeDestination) external onlyOwner {
        protocolFeeDestination = _feeDestination;
        emit FeeDestinationUpdated(_feeDestination);
    }

    function setProtocolFeePercent(uint256 _feePercent) external onlyOwner {
        protocolFeePercent = _feePercent;
        emit ProtocolFeePercentUpdated(_feePercent);
    }

    function setDecayProtocolFeePercent(uint256 _feePercent) external onlyOwner {
        decayProtocolFeePercent = _feePercent;
        emit DecayProtocolFeePercentUpdated(_feePercent);
    }

    function setDecaySubscriberFeePercent(uint256 _feePercent) external onlyOwner {
        decaySubscriberFeePercent = _feePercent;
        emit DecaySubscriberFeePercentUpdated(_feePercent);
    }

    function unlockBuys() external {
        require(!unlockedBuys[msg.sender], BuysAlreadyUnlocked(msg.sender));
        unlockedBuys[msg.sender] = true;
        emit BuysUnlocked(msg.sender);
    }

    function buyKeys(address creator, uint256 amount) external payable {
        buyKeys(creator, amount, msg.sender);
    }

    function buyKeys(address creator, uint256 amount, address to) public payable {
        if (msg.sender != creator) {
            require(unlockedBuys[creator], BuysLocked(creator));
        }

        (uint256 basePrice, uint256 protocolFee) = getBuyPriceAfterFee(creator, amount);
        require(msg.value >= basePrice + protocolFee, InsufficientPayment(basePrice + protocolFee, msg.value));

        // No decay applied here
        Subscriber storage subscriber = subscriberInfo[creator][to];

        // Just add purchased keys directly
        subscriber.balance += amount;

        // First-time purchase: set lastPurchaseTimestamp to the current block timestamp
        if (subscriber.lastPurchaseTimestamp == 0) subscriber.lastPurchaseTimestamp = block.timestamp;

        totalSupplies[creator] += amount;

        if (protocolFee > 0) {
            (bool success,) = protocolFeeDestination.call{value: protocolFee}("");
            require(success, TransferFailed(protocolFeeDestination, protocolFee));
        }

        // Refund excess payment if any
        uint256 excess = msg.value - (basePrice + protocolFee);
        if (excess > 0) {
            (bool success,) = msg.sender.call{value: excess}("");
            require(success, TransferFailed(msg.sender, excess));
        }

        emit KeySubscription(to, creator, true, amount, basePrice, protocolFee, totalSupplies[creator]);
    }

    function sellKeys(address creator, uint256 amount) external {
        require(amount > 0, ZeroSellAmount());

        Subscriber storage subscriber = subscriberInfo[creator][msg.sender];
        uint256 vb = getValidBalance(creator, msg.sender);

        require(amount <= vb, InsufficientValidKeys(amount, vb));

        // Simplified mid-period check using mathematical remainder
        uint256 timeElapsed = block.timestamp - subscriber.lastPurchaseTimestamp;
        if (timeElapsed % PERIOD_DURATION > 0 && vb > 0) {
            require(amount <= vb - MIN_KEYS_DURING_PERIOD, MidPeriodLimitExceeded(amount, vb - MIN_KEYS_DURING_PERIOD));
        }

        (uint256 basePrice, uint256 protocolFee) = getSellPriceAfterFee(creator, amount);

        subscriber.balance -= amount;
        totalSupplies[creator] -= amount;

        // Reset lastPurchaseTimestamp if balance is now zero
        if (subscriber.balance == 0) {
            subscriber.lastPurchaseTimestamp = 0;
        }

        (bool success,) = msg.sender.call{value: basePrice - protocolFee}("");
        require(success, TransferFailed(msg.sender, basePrice - protocolFee));

        if (protocolFee > 0) {
            (success,) = protocolFeeDestination.call{value: protocolFee}("");
            require(success, TransferFailed(protocolFeeDestination, protocolFee));
        }

        emit KeySubscription(msg.sender, creator, false, amount, basePrice, protocolFee, totalSupplies[creator]);
    }

    function claim(address creator, address[] calldata subscribers) public {
        uint256 totalDecayedKeys;
        uint256 totalRemainingKeys;
        uint256[] memory subscriberRemainingKeys = new uint256[](subscribers.length);
        uint256[] memory initialLastPurchaseTimestamps = new uint256[](subscribers.length);
        uint256[] memory subscriberFees = new uint256[](subscribers.length);

        // Process subscribers and update state
        for (uint256 i = 0; i < subscribers.length; i++) {
            Subscriber storage subscriber = subscriberInfo[creator][subscribers[i]];
            if (subscriber.balance == 0) continue;

            // Store initial lastPurchaseTimestamp before processing
            initialLastPurchaseTimestamps[i] = subscriber.lastPurchaseTimestamp;

            uint256 timeElapsed = block.timestamp - subscriber.lastPurchaseTimestamp;
            uint256 periodsElapsed = timeElapsed / PERIOD_DURATION;

            if (periodsElapsed > 0) {
                uint256 decayed = periodsElapsed > subscriber.balance ? subscriber.balance : periodsElapsed;
                subscriber.balance -= decayed;
                totalDecayedKeys += decayed;

                // Reset lastPurchaseTimestamp if balance is now zero
                if (subscriber.balance == 0) {
                    subscriber.lastPurchaseTimestamp = 0;
                } else {
                    // Update timestamp by full periods elapsed only if balance is not zero
                    subscriber.lastPurchaseTimestamp += periodsElapsed * PERIOD_DURATION;
                }
            }

            subscriberRemainingKeys[i] = subscriber.balance;
            totalRemainingKeys += subscriber.balance;
        }

        if (totalDecayedKeys > 0) {
            uint256 totalDecayedValue = getSellPrice(creator, totalDecayedKeys);
            totalSupplies[creator] -= totalDecayedKeys;

            uint256 protocolFeeAmount = (totalDecayedValue * decayProtocolFeePercent) / BASIS_POINTS;
            uint256 subscriberFeeAmount = (totalDecayedValue * decaySubscriberFeePercent) / BASIS_POINTS;
            uint256 creatorAmount = totalDecayedValue - protocolFeeAmount - subscriberFeeAmount;

            uint256 adjustedProtocolFee = protocolFeeAmount - PROTOCOL_FEE_ADJUSTMENT;

            // Send protocol fees
            if (adjustedProtocolFee > 0) {
                (bool protocolTransferSuccess,) = protocolFeeDestination.call{value: adjustedProtocolFee}("");
                require(protocolTransferSuccess, TransferFailed(protocolFeeDestination, adjustedProtocolFee));
            }

            // Send creator their portion
            (bool creatorTransferSuccess,) = creator.call{value: creatorAmount}("");
            require(creatorTransferSuccess, TransferFailed(creator, creatorAmount));

            emit Claimed(creator, totalDecayedKeys, totalDecayedValue, adjustedProtocolFee);

            // First distribute fees based on remaining keys
            if (totalRemainingKeys > 0) {
                // Distribute subscriber fees proportionally to their remaining keys
                for (uint256 i = 0; i < subscribers.length; i++) {
                    if (subscriberRemainingKeys[i] > 0) {
                        uint256 subscriberFee = (subscriberFeeAmount * subscriberRemainingKeys[i]) / totalRemainingKeys;
                        (bool subscriberTransferSuccess,) = subscribers[i].call{value: subscriberFee}("");
                        require(subscriberTransferSuccess, TransferFailed(subscribers[i], subscriberFee));
                        subscriberFees[i] = subscriberFee;
                    }
                }
            } else {
                // If no remaining keys, send subscriber fees to creator
                (bool subscriberFeeTransferSuccess,) = creator.call{value: subscriberFeeAmount}("");
                require(subscriberFeeTransferSuccess, TransferFailed(creator, subscriberFeeAmount));
            }

            // Then emit events for all subscribers who had keys at the start of the claim
            for (uint256 i = 0; i < subscribers.length; i++) {
                if (initialLastPurchaseTimestamps[i] > 0) {
                    emit ClaimFeeDistributed(creator, subscribers[i], subscriberFees[i], subscriberRemainingKeys[i]);
                }
            }
        }
    }

    function claim(address[] calldata creators, address[][] calldata subscriberLists) external {
        require(
            creators.length == subscriberLists.length, MismatchedArrayLengths(creators.length, subscriberLists.length)
        );

        // Call existing claim function for each creator with their subscribers
        for (uint256 i = 0; i < creators.length; i++) {
            claim(creators[i], subscriberLists[i]);
        }
    }

    function isSubscriberActive(address creator, address subscriber) external view returns (bool) {
        return getValidBalance(creator, subscriber) > 0;
    }

    function isSubscriptionExpired(address creator, address subscriber) external view returns (bool) {
        return getValidBalance(creator, subscriber) == 0;
    }

    // View and Pure Functions
    function getValidBalance(address creator, address subscriber) public view returns (uint256) {
        Subscriber storage subscriber_ = subscriberInfo[creator][subscriber];
        if (subscriber_.balance == 0) return 0;

        uint256 timeElapsed = block.timestamp - subscriber_.lastPurchaseTimestamp;
        uint256 periodsElapsed = timeElapsed / PERIOD_DURATION;

        if (periodsElapsed >= subscriber_.balance) {
            return 0;
        }
        return subscriber_.balance - periodsElapsed;
    }

    function getValidSupply(address creator) public view returns (uint256) {
        // In this model, totalSupplies tracks the non-decayed key amounts.
        // After calling claim, decayed keys are removed from totalSupplies.
        // getValidSupply returns totalSupplies as stored, which should be up-to-date if claims are called regularly.
        return totalSupplies[creator];
    }

    function getBuyPrice(address creator, uint256 amount) public view returns (uint256) {
        uint256 supply = getValidSupply(creator);
        return KeysLibrary.getTotalCost(supply, amount);
    }

    function getBuyPriceAfterFee(address creator, uint256 amount)
        public
        view
        returns (uint256 basePrice, uint256 protocolFee)
    {
        basePrice = getBuyPrice(creator, amount);
        protocolFee = (basePrice * protocolFeePercent) / BASIS_POINTS;
    }

    function getSellPrice(address creator, uint256 amount) public view returns (uint256) {
        uint256 supply = getValidSupply(creator);
        require(supply >= amount, SellAmountExceedsTotalSupply(supply, amount));
        return KeysLibrary.getSellPriceWithSupply(amount, supply);
    }

    function getSellPriceAfterFee(address creator, uint256 amount)
        public
        view
        returns (uint256 basePrice, uint256 protocolFee)
    {
        basePrice = getSellPrice(creator, amount);
        protocolFee = (basePrice * protocolFeePercent) / BASIS_POINTS;
    }
}
