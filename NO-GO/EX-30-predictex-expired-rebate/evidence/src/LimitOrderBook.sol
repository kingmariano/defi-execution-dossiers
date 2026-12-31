// SPDX-License-Identifier: LicenseRef-Proprietary
pragma solidity 0.8.21;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/Address.sol";
import "../interfaces/IPerpetualManager.sol";
import "../interfaces/IPerpetualOrder.sol";
import "../interfaces/IClientOrder.sol";
import "../../libraries/Bytes32Pagination.sol";
import "../../libraries/OrderFlags.sol";
import "../functions/PerpetualHashFunctions.sol";
import "../interfaces/ILimitOrderBookFactory.sol";

/**
 * @title Limit/Stop Order Book Proxy Contract.
 *
 * @notice A new perpetual limit order book contract.
 * Each order is sent to the perpetual-specific limit order book contract instance. Executions can be started by
 * any participant but only go via instances of this contract.
 * Orders can be posted by anyone but they require valid signatures if not submitted by the trader. This allows brokers
 * to offer a gas-free execution of orders to their traders (the broker pays for gas).
 * Orders cannot be replayed.
 * The order submitted by the client is of type ClientOrder that contains a
 * possible parent/child link. The ClientOrder data is transformed into a Order struct which
 * strips off the parent/child link and adds the submitted-block number.
 * The submitted block number is relevant to avoid early execution (front-running prevention).
 * The parent/child link is important for orders that are conditional on other orders.
 * Parent child structure is as follows:
 *  - relationship is reflected with the two order-digests parentChildDigest1 and parentChildDigest2
 *  - a child can only be executed if the linked parent: is executed/ is cancelled/ never existed
 *  - a parent can be executed if other conditions (e.g. limit price) hold
 *  - if a parent is cancelled due to some trade failure (e.g. Market Order hits slippage limit), children are cancelled too
 *  - parents can still be cancelled by trader which does not imply the children are cancelled
 *
 * */
contract LimitOrderBook is
    IPerpetualOrder,
    IClientOrder,
    Initializable,
    ReentrancyGuardUpgradeable
{
    using Bytes32Pagination for bytes32[];
    using Address for address;
    using PerpetualHashFunctions for Order;

    uint256 private constant MAX_ORDERS_PER_TRADER = 1;
    // orders cannot be posted with an executionTimestamp further in the future
    uint256 private constant MAX_EXEC_TS_AHEAD_SEC = 60;
    uint32 public constant CALLBACK_GAS_LIMIT = 500_000;
    // Events
    event PerpetualLimitOrderCreated(
        uint24 indexed perpetualId,
        address indexed trader,
        address brokerAddr,
        Order order,
        bytes32 digest
    );

    event ExecutionFailed(
        uint24 indexed perpetualId,
        address indexed trader,
        bytes32 digest,
        string reason
    );

    // traders can add a callback address to their main order which will be called
    // on execution.
    event Callback(address callbackTarget, bool success, uint32 gasLimit);

    enum OrderStatus {
        CANCELED,
        EXECUTED,
        OPEN,
        UNKNOWN
    }
    struct OrderDependency {
        // Parents have either 2 non-zero entries,
        // or just the first !=0
        // A child has parentChildEntry1=0 and
        // stores the single parent in entry2
        bytes32 parentChildDigest1;
        bytes32 parentChildDigest2;
    }

    uint8 private iCancelDelaySec;

    // Stores perpetual id - specific to a perpetual
    uint24 public perpetualId;
    // timestamp when the market was observed to re-open.
    // used to prevent cancel orders being executed right after re-open.
    // marketCloseSwitchTimestamp>0: timestamp when the market was opened
    // marketCloseSwitchTimestamp<0: abs(.) timestamp when the market was closed
    int64 public marketCloseSwitchTimestamp;

    // Address of trader => digests (orders)
    mapping(address => bytes32[]) public digestsOfTrader;

    // Digest of an order => the order and its data
    mapping(bytes32 => IPerpetualOrder.Order) public orderOfDigest;

    // OrderDigest => Dependencies
    mapping(bytes32 => OrderDependency) public orderDependency;

    bytes32[] private actvDigests; // active order digests
    mapping(bytes32 => uint256) public actvDigestPos; // position of order digest in array

    // OrderDigest => callback function on execution/fail
    mapping(bytes32 => address) public callbackFunctions;

    // Stores last order digest
    bytes32 public lastOrderHash;

    // Perpetual Manager
    IPerpetualManager public perpManager;

    // Limit Order Book Factory (for broker whitelist)
    address public lobFactory;

    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Creates the Perpetual Limit Order Book.
     * @dev Replacement of constructor by initialize function for Upgradable Contracts
     * This function will be called only once while deploying order book using Factory.
     * @param _perpetualManagerAddr the address of perpetual proxy manager.
     * @param _perpetualId The id of perpetual.
     * @param _iCancelDelaySec How many seconds do we need to wait for canceling to be allowed
     * */
    function initialize(
        address _perpetualManagerAddr,
        uint24 _perpetualId,
        uint8 _iCancelDelaySec,
        address _lobFactory
    ) external initializer {
        __ReentrancyGuard_init();
        // payable constructor reduces contract size
        require(_perpetualManagerAddr != address(0), "perpetual manager invalid");
        require(_perpetualId != uint24(0), "perpetualId invalid");
        require(_lobFactory != address(0), "factory invalid");
        perpetualId = _perpetualId;
        perpManager = IPerpetualManager(_perpetualManagerAddr);
        iCancelDelaySec = _iCancelDelaySec;
        lobFactory = _lobFactory;
        marketCloseSwitchTimestamp = int64(uint64(block.timestamp));
    }

    /**
     * Remove orders from order book when the manager
     * is not in normal state
     * @param _n maximal number of orders to delete
     */
    function resetOrders(uint256 _n) external {
        require(
            perpManager.getPerpetualState(perpetualId) != uint8(PerpStorage.PerpetualState.NORMAL),
            "is normal"
        );
        uint256 k;
        while (k < _n && actvDigests.length > 0) {
            bytes32 d = actvDigests[actvDigests.length - 1];
            _wipeOrder(d, false);
            unchecked {
                ++k;
            }
        }
    }

    /**
     * @notice Creates Limit/Stop Orders using an array of order objects with the following fields:
     * iPerpetualId  global id for perpetual
     * traderAddr    address of trader
     * fAmount       amount in base currency to be traded
     * fLimitPrice   limit price
     * fTriggerPrice trigger price, non-zero for stop orders
     * iDeadline     deadline for price (seconds timestamp)
     * executorAddr  address of abstract executor
     * flags         trade flags
     * @param _orders the orders' details.
     * @param _signatures The traders signatures. Required if broker submits order, otherwise it can be bytes32(0)
     * */
    function postOrders(
        ClientOrder[] calldata _orders,
        bytes[] calldata _signatures
    ) external nonReentrant {
        require(_orders.length > 0 && _orders.length == _signatures.length, "arrays mismatch");
        _handleMarketOpening();
        for (uint256 i; i < _orders.length; ) {
            _postOrder(_orders[i], _signatures[i]);
            unchecked {
                ++i;
            }
        }
    }

    /**
     * Internal version of postOrder
     * @param _order the order details.
     * @param _signature The traders signature. Required if broker submits order, otherwise it can be bytes32(0)
     * @return digest of the order
     */
    function _postOrder(
        ClientOrder calldata _order,
        bytes memory _signature
    ) internal returns (bytes32 digest) {
        // Validations
        require(
            perpManager.getPerpetualState(perpetualId) == uint8(PerpStorage.PerpetualState.NORMAL),
            "not normal"
        );
        require(perpetualId == _order.iPerpetualId, "wrong order book");
        require(_order.traderAddr != address(0), "invalid-trader");
        require(_order.fAmount != 0, "invalid amount");
        require(_order.iDeadline > block.timestamp, "invalid-deadline");
        require(
            _order.parentChildDigest1 == 0 && _order.parentChildDigest2 == 0,
            "p/c not supported"
        );
        // executionTimestamp prior to now+MAX_EXEC_TS_AHEAD_SEC
        require(
            _order.executionTimestamp < _order.iDeadline &&
                _order.executionTimestamp < block.timestamp + MAX_EXEC_TS_AHEAD_SEC,
            "invalid exec ts"
        );
        if (OrderFlags.isStopOrder(_order.flags)) {
            require(_order.fTriggerPrice > 0, "invalid trigger price");
        }

        // copy client-order into a more lean perp-order
        Order memory perpOrder;
        perpOrder.flags = _order.flags;
        perpOrder.iPerpetualId = _order.iPerpetualId;
        perpOrder.brokerFeeTbps = _order.brokerFeeTbps;
        perpOrder.traderAddr = _order.traderAddr;
        perpOrder.brokerAddr = _order.brokerAddr;
        perpOrder.brokerSignature = _order.brokerSignature;
        perpOrder.fAmount = _order.fAmount;
        perpOrder.fLimitPrice = _order.fLimitPrice;
        perpOrder.fTriggerPrice = _order.fTriggerPrice;
        perpOrder.leverageTDR = _order.leverageTDR;
        perpOrder.iDeadline = _order.iDeadline;
        perpOrder.executionTimestamp = _order.executionTimestamp;
        perpOrder.submittedTimestamp = uint32(block.timestamp);

        if (_order.brokerAddr != address(0)) {
            require(_order.brokerSignature.length > 0, "broker signature required");
            address signatory = ECDSA.recover(
                perpOrder._getBrokerDigest(address(perpManager)),
                _order.brokerSignature
            );
            require(signatory != address(0), "invalid broker sig");
            require(signatory == _order.brokerAddr, "invalid broker sig");
        }
        require(
            ILimitOrderBookFactory(lobFactory).isBrokerAllowed(_order.brokerAddr),
            "invld broker"
        );
        digest = perpOrder._getDigest(address(perpManager), true);
        // register the dependency between orders
        if (_order.parentChildDigest1 != bytes32(0) || _order.parentChildDigest2 != bytes32(0)) {
            // no link to itself
            require(
                _order.parentChildDigest1 != digest && _order.parentChildDigest2 != digest,
                "order self-linked"
            );
            orderDependency[digest] = OrderDependency({
                parentChildDigest1: _order.parentChildDigest1,
                parentChildDigest2: _order.parentChildDigest2
            });
        }
        if (_order.callbackTarget != address(0) && _order.callbackTarget.isContract()) {
            callbackFunctions[digest] = _order.callbackTarget;
        }
        // if broker submits the trader on behalf of the trader,
        // the trader needs to have a signature in the order
        if (
            msg.sender != _order.traderAddr &&
            !perpManager.isDelegate(_order.traderAddr, msg.sender)
        ) {
            //if no signature reverts with ECDSA: invalid signature length
            address signatory = ECDSA.recover(digest, _signature);
            //Verify address is not null and PK is not null either.
            require(signatory != address(0), "invalid signature");
            require(signatory == perpOrder.traderAddr, "invalid signature");
        }

        require(orderOfDigest[digest].traderAddr == address(0), "order-exists");
        require(
            digestsOfTrader[perpOrder.traderAddr].length < MAX_ORDERS_PER_TRADER,
            "too many orders"
        );
        // prevent clogging order books through replay of adversary, immunefy 9652
        require(!perpManager.isOrderExecuted(digest), "order executed");
        require(!perpManager.isOrderCanceled(digest), "order canceled");

        // register
        orderOfDigest[digest] = perpOrder;
        digestsOfTrader[_order.traderAddr].push(digest);
        // add order to orderbook linked list
        actvDigests.push(digest);
        // the position entry is position + 1
        // (first element 1 so we can distinguish from not existing and pos 0)
        actvDigestPos[digest] = actvDigests.length;

        emit PerpetualLimitOrderCreated(
            _order.iPerpetualId,
            _order.traderAddr,
            _order.brokerAddr,
            perpOrder,
            digest
        );
        return digest;
    }

    function _perpOrderToClientOrder(
        Order storage _order,
        bytes32 _orderDigest
    ) internal view returns (ClientOrder memory clientOrder) {
        clientOrder.flags = _order.flags;
        clientOrder.iPerpetualId = _order.iPerpetualId;
        clientOrder.brokerFeeTbps = _order.brokerFeeTbps;
        clientOrder.traderAddr = _order.traderAddr;
        clientOrder.brokerAddr = _order.brokerAddr;
        clientOrder.brokerSignature = _order.brokerSignature;
        clientOrder.fAmount = _order.fAmount;
        clientOrder.fLimitPrice = _order.fLimitPrice;
        clientOrder.fTriggerPrice = _order.fTriggerPrice;
        clientOrder.leverageTDR = _order.leverageTDR;
        clientOrder.iDeadline = _order.iDeadline;
        clientOrder.executionTimestamp = _order.executionTimestamp;
        clientOrder.parentChildDigest1 = orderDependency[_orderDigest].parentChildDigest1;
        clientOrder.parentChildDigest2 = orderDependency[_orderDigest].parentChildDigest2;
        return clientOrder;
    }

    /**
     * marketCloseSwitchBlock stores the last block that the market was
     * observed to be closed or opened. If the market was closed,
     * the sign is negative, if the market is open, the sign is positive.
     * Example 123, this means the market was first observed to be opened
     *  at block 123
     * Example -345, this means the market was first observed to be closed
     *  at block 345
     */
    function _handleMarketOpening() internal {
        bool isClosed = perpManager.isPerpMarketClosed(perpetualId);
        if (marketCloseSwitchTimestamp > 0 && isClosed) {
            // the market was open marketCloseSwitchBlock>0, but
            // is closed now
            marketCloseSwitchTimestamp = -int64(uint64(block.timestamp));
        } else if (marketCloseSwitchTimestamp < 0 && !isClosed) {
            // the market was closed marketCloseSwitchBlock<0, but
            // is open now
            marketCloseSwitchTimestamp = int64(uint64(block.timestamp));
        }
    }

    /**
     * @notice Execute Orders or cancel & remove them (if expired).
     * @dev Interacts with the PerpetualTradeManager.
     * @param _digests hash of the order.
     * @param _executorAddr address that will receive referral rebate
     * */
    function executeOrders(
        bytes32[] calldata _digests,
        address _executorAddr,
        bytes[] calldata _updateData,
        uint64[] calldata _publishTimes
    ) external payable nonReentrant {
        uint256 numOrders = _digests.length;
        require(numOrders > 0, "no orders");

        // oracle: reverts if data is invalid (too old, wrong feeds)
        uint256 tSub = orderOfDigest[_digests[0]].submittedTimestamp;
        uint256 tExc = orderOfDigest[_digests[0]].executionTimestamp;
        // timeLimit: max over all orders of max(submittedTimestamp, executionTimestamp)
        uint256 timeLimit = tSub > tExc ? tSub : tExc;
        uint256 shortestTimeElapsed = timeLimit < block.timestamp
            ? block.timestamp - timeLimit
            : 0;
        for (uint256 i = 1; i < numOrders; ) {
            tSub = orderOfDigest[_digests[i]].submittedTimestamp;
            tExc = orderOfDigest[_digests[i]].executionTimestamp;
            // tSub := time limit of order i
            tSub = tSub > tExc ? tSub : tExc;
            uint256 age = tSub < block.timestamp ? block.timestamp - tSub : 0;
            shortestTimeElapsed = shortestTimeElapsed < age ? shortestTimeElapsed : age;
            timeLimit = timeLimit > tSub ? timeLimit : tSub;
            unchecked {
                ++i;
            }
        }
        // set 'maxAcceptableFeedAge' to the shortest time elapsed between order posting and now
        // to ensure the price is newer than the order.
        if (_updateData.length > 0) {
            perpManager.updatePriceFeeds{ value: msg.value }(
                perpetualId,
                _updateData,
                _publishTimes,
                shortestTimeElapsed
            );
        }
        // reject if any order newer than the oracle price
        require(timeLimit <= perpManager.getOracleUpdateTime(perpetualId), "outdated oracles");

        // update state if needed (closed -> open)
        _handleMarketOpening();
        // execute orders one by one
        for (uint256 i; i < numOrders; ) {
            _executeOrder(_digests[i], _executorAddr);
            unchecked {
                ++i;
            }
        }
    }

    /**
     * @notice Cancels limit/stop order
     * @dev Order can be cancelled by the trader himself or it can be
     * removed by the relayer if it has expired.
     * @param _digest hash of the order.
     * @param _signature signed cancel-order; 0 if order expired
     * */
    function cancelOrder(
        bytes32 _digest,
        bytes calldata _signature,
        bytes[] calldata _updateData,
        uint64[] calldata _publishTimes
    ) external payable nonReentrant {
        Order memory order = orderOfDigest[_digest];
        require(perpetualId == order.iPerpetualId, "order not found");
        // set 'maxAcceptableFeedAge' to the shortest time elapsed between order posting and now
        // to ensure the price is newer than the order.
        if (_updateData.length > 0) {
            perpManager.updatePriceFeeds{ value: msg.value }(
                perpetualId,
                _updateData,
                _publishTimes,
                0
            );
        }
        require(
            order.submittedTimestamp < perpManager.getOracleUpdateTime(perpetualId),
            "outdated oracles"
        );
        _handleMarketOpening();

        // market is open:
        uint64 tsStart = marketCloseSwitchTimestamp >= 0
            ? uint64(marketCloseSwitchTimestamp)
            : uint64(-marketCloseSwitchTimestamp);
        if (tsStart < order.submittedTimestamp) {
            tsStart = order.submittedTimestamp;
        }
        // cannot cancel when market is closed, or not sufficient delay since close
        if (marketCloseSwitchTimestamp < 0 || block.timestamp < tsStart + iCancelDelaySec) {
            emit ExecutionFailed(perpetualId, order.traderAddr, _digest, "cancel delay required");
        } else {
            // allow only signed cancel if cancel was not executed by trader
            if (
                msg.sender != order.traderAddr &&
                !perpManager.isDelegate(order.traderAddr, msg.sender)
            ) {
                address signatory = ECDSA.recover(
                    order._getDigest(address(perpManager), false),
                    _signature
                );
                // order.traderAddr cannot be zero (_postOrder would have reverted)
                // --> it suffices to check that signatory = trader
                require(signatory == order.traderAddr, "trader must sign");
            }
            perpManager.executeCancelOrder(perpetualId, _digest);
            _removeOrder(_digest);
            _invokeCallback(_digest, false);
        }
    }

    /**
     * @notice Execute Order or cancel & remove it
     * @param _digest order Id (hash of the order)
     * @param _executorAddr Address to credit for the order execution
     */
    function _executeOrder(bytes32 _digest, address _executorAddr) internal {
        Order memory order = orderOfDigest[_digest];
        address trader = order.traderAddr;
        if (trader == address(0x0)) {
            emit ExecutionFailed(perpetualId, trader, _digest, "order not found");
            return;
        }
        order.executorAddr = _executorAddr;
        // check whether this is a child order that has an outstanding dependency,
        // if so revert (orders stay in order book)
        require(!_hasOutstandingDependency(_digest), "dpcy not fulfilled");
        // Remove the order (locally) if it has expired
        bool removeDependency; // = false;
        bool isExecuted; // = false;
        require(block.timestamp >= order.executionTimestamp, "exec too early");
        try perpManager.tradeViaOrderBook(order, msg.sender) returns (bool orderSuccess) {
            if (!orderSuccess) {
                // if tradeViaOrderBook returns false then the order execution failed
                // this happens if:
                if (order.iDeadline <= block.timestamp) {
                    // 1) order is expired
                    //    this is to have expired orders removed from the order book
                    emit ExecutionFailed(perpetualId, trader, _digest, "deadline");
                } else {
                    // 2) order price exceeds limit and the order is market type
                    //    this is to have a "fill-or-kill" behavior for market orders with slippage protection
                    emit ExecutionFailed(perpetualId, trader, _digest, "price exceeds limit");
                }
                // remove dependent orders if parent order expired or execution failed due to slippage
                removeDependency = true;
            } else {
                // if tradeViaOrderBook returns true then either
                // 1) execution was successful
                // 2) or order is close only and there is no position to close
                isExecuted = perpManager.isOrderExecuted(_digest);
            }
        } catch Error(string memory reason) {
            /*
                    order should be removed in the following cases
                        "already closed" <- REMOVE THIS IN CONTRACT AND TESTS
                        "trade amount too small" <- no rebate
                        "position too small" <- no rebate
                        "no amount to close" <-  REMOVE THIS IN CONTRACT AND TESTS; no rebate
                        "trader has no position to close" <- no rebate
                        "allowance not enough" <- no rebate
                        "balance not enough" <- no rebate
                        "margin not enough" <- no rebate
                        "state should be NORMAL" <- no rebate (rare)
                        "cannot be closing if no exposure" <- indifferent
                        "Trade amt>max amt for trader/AMM" <- rebate
                        Do not delete dependencies:
                            "order cancelled" <- no rebate    <- don't delete children
                            "order executed" <- no rebate <- don't delete children
                            market order: "price exceeds limit" <- we end up in !orderSuccess above
                    order should remain in order book (=revert) if
                        "Trade amt>max amt for trader/AMM"
                        "delay required"
                        "market is closed"
                        "trade is close only"
                        limit/stop order: "price exceeds limit"
                        "trigger cond not met"
                    isFillOrKill -> always remove order, except when delay was not met
                */
            if (_isStringEqual(reason, "Trade amt>max amt for trader/AMM")) {
                removeDependency = true;
            } else if (
                _isStringEqual(reason, "delay required") ||
                _isStringEqual(reason, "executor not approved") ||
                (!OrderFlags.isFillOrKill(order.flags) &&
                    (_isStringEqual(reason, "market is closed") ||
                        _isStringEqual(reason, "trigger cond not met") ||
                        (!OrderFlags.isMarketOrder(order.flags) &&
                            (_isStringEqual(reason, "trade is close only") ||
                                _isStringEqual(reason, "price exceeds limit") ||
                                _isStringEqual(reason, "outdated oracles")))))
            ) {
                // order should remain in order book, re-throw error
                revert(reason);
            } else if (
                _isStringEqual(reason, "order cancelled") ||
                _isStringEqual(reason, "order executed")
            ) {
                removeDependency = false;
            } else {
                removeDependency = true;
            }
            // emit event
            emit ExecutionFailed(perpetualId, trader, _digest, reason);
        } catch {
            // unable to decode error string
            // -> not a perpetual error, treat as generic revert
            removeDependency = true;
            emit ExecutionFailed(perpetualId, trader, _digest, "unknown");
        }

        // if expired or executed or caught in "orderly fail", we remove the order
        // if the order does not match with prices, there is a revert so
        // we do not end up here
        _wipeOrder(_digest, removeDependency);
        _invokeCallback(_digest, isExecuted);
    }

    /**
     * Check whether there is a dependent parent order that has not been executed
     * Returns false if the order is a parent order,
     * returns false if the order has no parent order,
     * returns false if parent order was executed or cancelled
     * returns false if the parent order does not exist
     * @param _digest order digest for the order we check
     * @return boolean whether has dependent parent order (that is not executed or cancelled)
     */
    function _hasOutstandingDependency(bytes32 _digest) internal view returns (bool) {
        OrderDependency storage dpcy = orderDependency[_digest];
        if (dpcy.parentChildDigest1 != bytes32(0)) {
            // is a parent order
            return false;
        }
        bytes32 parentDigest = dpcy.parentChildDigest2;
        if (
            parentDigest == bytes32(0) || // no parent, Jesus
            perpManager.isOrderCanceled(parentDigest) || // parent order was cancelled
            perpManager.isOrderExecuted(parentDigest) || // parent order was executed
            orderOfDigest[parentDigest].traderAddr == address(0) // parent order does not exist
        ) {
            return false;
        }
        return true;
    }

    /**
     * Remove order from this order book and add to cancel list in perpetual manager proxy
     * @param _digest   order digest
     */
    function _wipeOrder(bytes32 _digest, bool _removeDependency) internal {
        // remove from this order book
        _removeOrder(_digest);
        // ensure order cannot be replayed: add to cancel list in perpetual manager
        if (!perpManager.isOrderExecuted(_digest) && !perpManager.isOrderCanceled(_digest)) {
            perpManager.executeCancelOrder(perpetualId, _digest);
        }
        // remove dependent orders if this was a parent order
        if (_removeDependency) {
            _wipeDependentOrders(_digest);
        }
        delete orderDependency[_digest];
    }

    /**
     * If _parentDigest is indeed a parent order, children will be
     * removed.
     * Delete orderDependency for a given parent order.
     * Delete child orders and their dependency entries.
     * @param _parentDigest orderId of parent order
     */
    function _wipeDependentOrders(bytes32 _parentDigest) internal {
        (bytes32 child1, bytes32 child2) = _getValidChildren(_parentDigest);
        if (child1 != bytes32(0)) {
            _wipeOrder(child1, false);
        }
        if (child2 != bytes32(0)) {
            _wipeOrder(child2, false);
        }
    }

    /**
     * Parent can have one or two children, child only has 1 parent, hence:
     * Parent: _dpcy.parentChildEntry1!=0
     * Child: _dpcy.parentChildEntry2!=0 && _dpcy.parentChildEntry1==0
     * @param _dpcy dependency struct
     */
    function _isParentOrder(OrderDependency storage _dpcy) internal view returns (bool) {
        return _dpcy.parentChildDigest1 != bytes32(0);
    }

    /**
     * Return digests of 2 children (or 0)
     * @param _parent digest of parent order
     * @return bytes32(0) or digest of child order 1
     * @return bytes32(0) or digest of child order 2
     */
    function _getValidChildren(bytes32 _parent) internal view returns (bytes32, bytes32) {
        OrderDependency storage dpcy = orderDependency[_parent];
        if (!_isParentOrder(dpcy)) {
            return (bytes32(0), bytes32(0));
        }
        bytes32 child1 = dpcy.parentChildDigest1;
        if (orderDependency[child1].parentChildDigest2 != _parent) {
            // child order does not have parent entry
            child1 = bytes32(0);
        }
        if (dpcy.parentChildDigest2 == bytes32(0)) {
            // parent only has 1 child entry
            return (child1, bytes32(0));
        }
        bytes32 child2 = dpcy.parentChildDigest2;
        if (orderDependency[child2].parentChildDigest2 != _parent) {
            // child order does not have parent entry
            return (child1, bytes32(0));
        }
        return (child1, child2);
    }

    /**
     * @notice Remove orders that could not be posted under the current rules:
     * executionTimestamp more than MAX_EXEC_TS_AHEAD_SEC in the future (e.g. orders
     * posted before this rule). Such orders cannot be executed nor wiped via
     * executeOrders before their executionTimestamp. Other digests are ignored.
     * Only approved executors can call this function.
     * @param _digests order digests to check and remove
     */
    function removeParkedOrders(bytes32[] calldata _digests) external nonReentrant {
        require(
            ILimitOrderBookFactory(lobFactory).approvedExecutor(msg.sender),
            "executor not approved"
        );
        for (uint256 i; i < _digests.length; ) {
            bytes32 digest = _digests[i];
            address trader = orderOfDigest[digest].traderAddr;
            if (
                trader != address(0) &&
                orderOfDigest[digest].executionTimestamp > block.timestamp + MAX_EXEC_TS_AHEAD_SEC
            ) {
                emit ExecutionFailed(perpetualId, trader, digest, "invalid exec ts");
                _wipeOrder(digest, true);
            }
            unchecked {
                ++i;
            }
        }
    }

    /**
     * Get number of active orders
     */
    function orderCount() external view returns (uint256) {
        return actvDigests.length;
    }

    /**
     * @notice Internal function to remove order from order book.
     * @dev We do not remove entry from orderDependency.
     * */
    function _removeOrder(bytes32 _digest) internal {
        if (_digest == bytes32(0)) {
            // zero digest is always empty
            return;
        }
        // remove from trader's order-array 'orderOfDigest'
        // Order storage order = orderOfDigest[_digest];
        bytes32[] storage orderArr = digestsOfTrader[orderOfDigest[_digest].traderAddr];
        // done if nothing to remove
        if (orderArr.length == 0) {
            return;
        }
        uint256 k;
        while (k < orderArr.length) {
            if (orderArr[k] == _digest) {
                orderArr[k] = orderArr[orderArr.length - 1];
                orderArr.pop();
                break;
            }
            unchecked {
                ++k;
            }
        }
        // remove order
        delete orderOfDigest[_digest];
        // remove from active orders
        // set position of currently last element in activeDigests array to the
        // position of the element we want to delete
        uint256 pos = actvDigestPos[_digest];
        bytes32 last = actvDigests[actvDigests.length - 1];
        actvDigestPos[last] = pos;
        actvDigestPos[_digest] = 0;
        actvDigests[pos - 1] = last;
        actvDigests.pop();
    }

    /**
     * Return the order status: OPEN, EXECUTED, CANCELED, UNKNOWN order
     * @param _digest   order identifier
     */
    function getOrderStatus(bytes32 _digest) external view returns (OrderStatus) {
        if (perpManager.isOrderCanceled(_digest)) {
            return OrderStatus.CANCELED;
        }
        if (perpManager.isOrderExecuted(_digest)) {
            return OrderStatus.EXECUTED;
        }
        if (orderOfDigest[_digest].traderAddr == address(0)) {
            return OrderStatus.UNKNOWN;
        }
        return OrderStatus.OPEN;
    }

    /**
     * @notice Returns the number of (active) limit orders of a trader
     * @param trader address of trader.
     * */
    function numberOfDigestsOfTrader(address trader) external view returns (uint256) {
        return digestsOfTrader[trader].length;
    }

    // /**
    //  * @notice Returns the number of all limit orders - including those
    //  * that are cancelled/removed.
    //  * */
    // function numberOfAllDigests() external view returns (uint256) {
    //     return allDigests.length;
    // }

    /**
     * @notice Returns an array of digests of orders of a trader
     * @param trader address of trader.
     * @param page start/offset.
     * @param limit count.
     * */
    function limitDigestsOfTrader(
        address trader,
        uint256 page,
        uint256 limit
    ) external view returns (bytes32[] memory) {
        return digestsOfTrader[trader].paginate(page, limit);
    }

    // /**
    //  * @notice Returns an array of all digests - including those
    //  * that are cancelled/removed.
    //  * */
    // function allLimitDigests(uint256 page, uint256 limit)
    //     external
    //     view
    //     returns (bytes32[] memory)
    // {
    //     return allDigests.paginate(page, limit);
    // }

    /**
     * @notice Returns the address of trader for an order digest
     * @param digest order digest.
     * @return trader address
     * */
    function getTrader(bytes32 digest) external view returns (address) {
        return orderOfDigest[digest].traderAddr;
    }

    /**
     * @notice Returns all orders(specified by offset/start and limit/count) of a trader
     * @param trader address of trader.
     * @param offset start.
     * @param limit count.
     * @return orders : array of orders
     * */
    function getOrders(
        address trader,
        uint256 offset,
        uint256 limit
    ) external view returns (ClientOrder[] memory orders) {
        orders = new ClientOrder[](limit);
        bytes32[] storage digests = digestsOfTrader[trader];
        for (uint256 i = 0; i < limit; ) {
            if (i + offset < digests.length) {
                bytes32 digest = digests[i + offset];
                orders[i] = _perpOrderToClientOrder(orderOfDigest[digest], digest);
            }
            unchecked {
                ++i;
            }
        }
    }

    /**
     * Polls all orders in the given range. Return arrays
     * always have length numElements with zero entries if not
     * available
     * @param _from start index
     * @param _numElements end index
     * @return orders client orders found
     * @return orderHashes corresponding order hashes
     * @return submittedTs corresponding submitted timestamps
     */
    function pollRange(
        uint256 _from,
        uint256 _numElements
    )
        external
        view
        returns (
            ClientOrder[] memory orders,
            bytes32[] memory orderHashes,
            uint32[] memory submittedTs
        )
    {
        uint256 to = _from + _numElements;
        if (to > actvDigests.length) {
            to = actvDigests.length;
        }
        // for backward compatibility we return zero elements
        // if no more orders available
        orders = new ClientOrder[](_numElements);
        orderHashes = new bytes32[](_numElements);
        submittedTs = new uint32[](_numElements);

        for (uint256 k = _from; k < to; ) {
            uint256 j = k - _from;
            orderHashes[j] = actvDigests[k];
            orders[j] = _perpOrderToClientOrder(orderOfDigest[orderHashes[j]], orderHashes[j]);
            submittedTs[j] = orderOfDigest[orderHashes[j]].submittedTimestamp;
            unchecked {
                k++;
            }
        }
    }

    function _isStringEqual(string memory _a, string memory _b) internal pure returns (bool) {
        return
            (bytes(_a).length == bytes(_b).length) &&
            (keccak256(bytes(_a)) == keccak256(bytes(_b)));
    }

    /**
     * Invokes the callback function
     * @param _orderDigest order identifier
     * @param _wasExecuted true if order was executed successfully, false if order removed
     */
    function _invokeCallback(bytes32 _orderDigest, bool _wasExecuted) internal {
        address callbackTarget = callbackFunctions[_orderDigest];
        delete callbackFunctions[_orderDigest];
        if (callbackTarget == address(0)) {
            return;
        }

        if (CALLBACK_GAS_LIMIT == 0) {
            return;
        }

        bool success;
        try
            ID8XExecutionCallbackReceiver(callbackTarget).d8xExecutionCallback{
                gas: CALLBACK_GAS_LIMIT
            }(_orderDigest, _wasExecuted)
        {
            success = true;
        } catch {}
        emit Callback(callbackTarget, success, CALLBACK_GAS_LIMIT);
    }
}
