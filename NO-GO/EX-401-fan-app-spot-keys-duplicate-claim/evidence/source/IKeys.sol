// SPDX-License-Identifier: MIT
pragma solidity =0.8.28;

/// @title IKeys - Interface for the Keys Protocol
/// @notice This interface defines the core functionality for the Keys Protocol, a decentralized subscription and
/// creator monetization system
interface IKeys {
    // Events

    /// @notice Emitted when a creator unlocks their keys for buying
    /// @param creator The address of the creator who unlocked their keys
    event BuysUnlocked(address creator);

    /// @notice Emitted when a creator claims their decayed keys
    /// @param creator The address of the creator claiming their keys
    /// @param keyAmount The total number of keys claimed (sum of all subscribers' decayed keys)
    /// @param baseAmount The base amount of HYPE from the claim before protocol fee
    /// @param protocolFeeAmount The amount of HYPE taken as protocol fee
    event Claimed(address creator, uint256 keyAmount, uint256 baseAmount, uint256 protocolFeeAmount);

    /// @notice Emitted when subscriber fees are distributed during a claim
    /// @param creator The creator whose keys are being claimed
    /// @param subscriber The subscriber receiving the fee distribution
    /// @param amount The amount of HYPE distributed to this subscriber
    /// @param remainingKeys The number of keys this subscriber has after the claim
    event ClaimFeeDistributed(address creator, address subscriber, uint256 amount, uint256 remainingKeys);

    /// @notice Emitted when keys are bought or sold
    /// @param subscriber The address buying or selling keys
    /// @param creator The creator whose keys are being traded
    /// @param isSubscribe True if buying keys, false if selling
    /// @param keyAmount The number of keys being bought or sold
    /// @param hypeAmount The base amount of HYPE involved in the transaction
    /// @param protocolHypeAmount The protocol fee amount in HYPE
    /// @param supply The new total supply of keys for this creator
    event KeySubscription(
        address subscriber,
        address creator,
        bool isSubscribe,
        uint256 keyAmount,
        uint256 hypeAmount,
        uint256 protocolHypeAmount,
        uint256 supply
    );

    /// @notice Emitted when the protocol fee destination is updated
    /// @param newDestination The new address that will receive protocol fees
    event FeeDestinationUpdated(address newDestination);

    /// @notice Emitted when the protocol fee percentage is updated
    /// @param newPercent The new protocol fee percentage in basis points
    event ProtocolFeePercentUpdated(uint256 newPercent);

    /// @notice Emitted when the decay protocol fee percentage is updated
    /// @param newPercent The new decay protocol fee percentage in basis points
    event DecayProtocolFeePercentUpdated(uint256 newPercent);

    /// @notice Emitted when the decay subscriber fee percentage is updated
    /// @param newPercent The new decay subscriber fee percentage in basis points
    event DecaySubscriberFeePercentUpdated(uint256 newPercent);

    // Errors

    /// @notice Thrown when a user attempts to buy keys but sends insufficient HYPE
    /// @dev This error occurs in the buyKeys function when msg.value is less than the total required payment
    /// @param required The total amount of HYPE required for buying keys (basePrice + protocolFee, where protocol fee
    /// is added on top)
    /// @param provided The amount of HYPE actually sent (msg.value)
    error InsufficientPayment(uint256 required, uint256 provided);
    /// @notice Thrown when attempting to calculate the sell price for more keys than exist in valid supply
    /// @dev This error occurs in getSellPrice when the requested amount exceeds the current valid supply
    /// @param supply The current valid supply of keys for the creator
    /// @param amount The number of keys attempting to be sold
    error SellAmountExceedsTotalSupply(uint256 supply, uint256 amount);
    /// @notice Thrown when a native HYPE transfer fails
    /// @dev This error occurs when a low-level call to transfer HYPE fails, which can happen during key purchases,
    /// sales, or claims
    /// @param recipient The address that should have received the HYPE
    /// @param amount The amount of HYPE that failed to transfer
    error TransferFailed(address recipient, uint256 amount);
    /// @notice Thrown when a user attempts to buy keys from a creator who hasn't unlocked buys
    /// @dev Creators must call unlockBuys() before anyone else can buy their keys. The creator themselves can still buy
    /// keys when locked
    /// @param creator The creator whose keys are being purchased while buys are locked
    error BuysLocked(address creator);
    /// @notice Thrown when attempting to unlock buys that are already unlocked
    /// @dev This error occurs in unlockBuys() to prevent redundant unlock calls
    /// @param creator The creator whose keys are already unlocked for buying
    error BuysAlreadyUnlocked(address creator);
    /// @notice Thrown when a user attempts to sell zero keys
    /// @dev The sellKeys function requires a non-zero amount to prevent empty transactions
    error ZeroSellAmount();
    /// @notice Thrown when a user attempts to sell more keys than allowed during a mid-period
    /// @dev During mid-period, users can only sell up to validBalance-1 keys to maintain subscription
    /// @param attempted The number of keys the user tried to sell
    /// @param maxAllowed The maximum number of keys that can be sold (validBalance-1)
    error MidPeriodLimitExceeded(uint256 attempted, uint256 maxAllowed);
    /// @notice Thrown when a user attempts to sell more keys than their valid balance (after considering decay)
    /// @dev This is the primary balance check in sellKeys, ensuring users can't sell keys that have decayed
    /// @param requested The number of keys the user is trying to sell
    /// @param validBalance The number of valid keys the user has (after applying decay)
    error InsufficientValidKeys(uint256 requested, uint256 validBalance);
    /// @notice Thrown when the length of creators array doesn't match the length of subscriberLists array in batch
    /// claim
    /// @dev This error occurs in the batch claim function to ensure each creator has a corresponding list of
    /// subscribers
    /// @param creatorsLength The length of the creators array
    /// @param subscriberListsLength The length of the subscriberLists array
    error MismatchedArrayLengths(uint256 creatorsLength, uint256 subscriberListsLength);

    /// @notice Stores a subscriber's key balance and decay tracking information
    /// @dev Used to track both the raw balance and when it was last decayed
    struct Subscriber {
        /// @notice The raw number of keys owned by the subscriber (before decay)
        /// @dev This balance may include decayed keys until _decaySubscriberBalance is called
        uint256 balance;
        /// @notice The timestamp when the subscriber started their first active key period
        /// @dev This timestamp is ONLY updated in two cases:
        /// 1. When a user buys keys for the first time (lastPurchaseTimestamp == 0)
        /// 2. When a user buys keys after having 0 keys (balance == 0)
        /// If the user still has active keys, buying more keys will NOT update this timestamp.
        /// This ensures all keys (old and new) decay from the same starting point.
        uint256 lastPurchaseTimestamp;
    }

    // Constants

    /// @notice Returns the duration of one period in seconds
    /// @return The number of seconds in one period (1 day)
    function PERIOD_DURATION() external view returns (uint256);

    // State Variables

    /// @notice Returns the address where protocol fees are sent
    /// @return The current protocol fee destination address
    function protocolFeeDestination() external view returns (address);

    /// @notice Returns the protocol fee percentage in basis points
    /// @return The protocol fee percentage
    function protocolFeePercent() external view returns (uint256);

    /// @notice Returns the decay protocol fee percentage in basis points
    /// @return The decay protocol fee percentage
    function decayProtocolFeePercent() external view returns (uint256);

    /// @notice Returns the decay subscriber fee percentage in basis points
    /// @return The decay subscriber fee percentage
    function decaySubscriberFeePercent() external view returns (uint256);

    /// @notice Returns the total supply of keys for a creator
    /// @param creator The address of the creator
    /// @return The current total supply of keys
    function totalSupplies(address creator) external view returns (uint256);

    /// @notice Returns the subscriber information for a given creator and subscriber
    /// @param creator The address of the creator
    /// @param subscriber The address of the subscriber
    /// @return balance The current balance of keys
    /// @return lastPurchaseTimestamp The timestamp of the last purchase
    function subscriberInfo(address creator, address subscriber)
        external
        view
        returns (uint256 balance, uint256 lastPurchaseTimestamp);

    /// @notice Returns whether buys are unlocked for a creator
    /// @param creator The address of the creator
    /// @return Whether buys are unlocked for the creator
    function unlockedBuys(address creator) external view returns (bool);

    // Admin Functions

    /// @notice Sets the destination address for protocol fees
    /// @param _feeDestination The new address to receive protocol fees
    /// @dev Only callable by the contract owner
    function setFeeDestination(address _feeDestination) external;

    /// @notice Sets the protocol fee percentage
    /// @param _feePercent The new protocol fee percentage in basis points
    /// @dev Only callable by the contract owner
    function setProtocolFeePercent(uint256 _feePercent) external;

    /// @notice Sets the decay protocol fee percentage
    /// @param _feePercent The new decay protocol fee percentage in basis points
    /// @dev Only callable by the contract owner
    function setDecayProtocolFeePercent(uint256 _feePercent) external;

    /// @notice Sets the decay subscriber fee percentage
    /// @param _feePercent The new decay subscriber fee percentage in basis points
    /// @dev Only callable by the contract owner
    function setDecaySubscriberFeePercent(uint256 _feePercent) external;

    // Core Functions

    /// @notice Allows a creator to unlock their keys for buying
    /// @dev Can only be called once per creator. Emits BuysUnlocked event
    function unlockBuys() external;

    /// @notice Buys keys for the caller
    /// @param creator The address of the creator whose keys to buy
    /// @param amount The amount of keys to buy
    /// @dev Requires sufficient payment in HYPE. Emits KeySubscription event
    function buyKeys(address creator, uint256 amount) external payable;

    /// @notice Buys keys for a specified address
    /// @param creator The address of the creator whose keys to buy
    /// @param amount The amount of keys to buy
    /// @param to The address to receive the keys
    /// @dev Requires sufficient payment in HYPE. Emits KeySubscription event
    function buyKeys(address creator, uint256 amount, address to) external payable;

    /// @notice Sells keys back to the protocol
    /// @param creator The address of the creator whose keys to sell
    /// @param amount The amount of keys to sell
    /// @dev Cannot sell more than valid balance. Emits KeySubscription event
    function sellKeys(address creator, uint256 amount) external;

    /// @notice Claims decayed keys for a creator and their subscribers
    /// @param creator The address of the creator
    /// @param subscribers Array of subscriber addresses to process
    /// @dev Distributes fees according to protocol rules. Emits Claimed and ClaimFeeDistributed events
    function claim(address creator, address[] calldata subscribers) external;

    /// @notice Batch claims decayed keys for multiple creators
    /// @param creators Array of creator addresses
    /// @param subscriberLists Array of subscriber address arrays, one for each creator
    /// @dev Arrays must be same length. Processes each creator-subscribers pair
    function claim(address[] calldata creators, address[][] calldata subscriberLists) external;

    /// @notice Gets the valid (non-decayed) balance of a subscriber
    /// @param creator The address of the creator
    /// @param subscriber The address of the subscriber
    /// @return The current valid balance of keys
    function getValidBalance(address creator, address subscriber) external view returns (uint256);

    /// @notice Gets the valid (non-decayed) total supply of keys for a creator
    /// @param creator The address of the creator
    /// @return The current valid total supply of keys
    function getValidSupply(address creator) external view returns (uint256);

    /// @notice Checks if a subscriber has any valid (non-decayed) keys
    /// @param creator The address of the creator
    /// @param subscriber The address of the subscriber
    /// @return True if the subscriber has at least one valid key, false otherwise
    function isSubscriberActive(address creator, address subscriber) external view returns (bool);

    /// @notice Checks if all of a subscriber's keys have decayed
    /// @param creator The address of the creator
    /// @param subscriber The address of the subscriber
    /// @return True if all keys have decayed (valid balance is 0), false if any keys are still valid
    function isSubscriptionExpired(address creator, address subscriber) external view returns (bool);

    /// @notice Calculates the base price to buy a given amount of keys
    /// @param creator The address of the creator
    /// @param amount The amount of keys to buy
    /// @return The base price in HYPE (before fees)
    function getBuyPrice(address creator, uint256 amount) external view returns (uint256);

    /// @notice Calculates the total price including fees to buy keys
    /// @param creator The address of the creator
    /// @param amount The amount of keys to buy
    /// @return basePrice The base price in HYPE
    /// @return protocolFee The additional protocol fee in HYPE
    function getBuyPriceAfterFee(address creator, uint256 amount)
        external
        view
        returns (uint256 basePrice, uint256 protocolFee);

    /// @notice Calculates the base price for selling a given amount of keys
    /// @param creator The address of the creator
    /// @param amount The amount of keys to sell
    /// @return The base sell price in HYPE (before fees)
    function getSellPrice(address creator, uint256 amount) external view returns (uint256);

    /// @notice Calculates the total amount received after fees when selling keys
    /// @param creator The address of the creator
    /// @param amount The amount of keys to sell
    /// @return basePrice The base sell price in HYPE
    /// @return protocolFee The protocol fee deducted in HYPE
    function getSellPriceAfterFee(address creator, uint256 amount)
        external
        view
        returns (uint256 basePrice, uint256 protocolFee);
}
