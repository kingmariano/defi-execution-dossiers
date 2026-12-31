// SPDX-License-Identifier: LicenseRef-Proprietary
pragma solidity 0.8.21;

import "../interfaces/IFunctionList.sol";
import "../interfaces/IPerpetualLimitTradeManager.sol";
import "../functions/PerpetualTradeFunctions.sol";
import "../functions/PerpetualHashFunctions.sol";
import "../../libraries/ConverterDec18.sol";
import "../../libraries/OracleConstants.sol";
import "../limitorder/LimitOrderBookFactory.sol";

contract PerpetualLimitTradeManager is
    PerpetualTradeFunctions,
    IFunctionList,
    IPerpetualLimitTradeManager
{
    using OrderFlags for uint32;
    using ABDKMath64x64 for int128;
    using PerpetualHashFunctions for Order;

    /**
     * Execute order sent via limit order book
     * @param _order Perpetual order
     * @param _executor Address of the executor that is rebated
     * @return true if the order execution was successful
     * or order is close only and there is no position to close; false otherwise
     */
    function tradeViaOrderBook(
        Order memory _order,
        address _executor
    ) external override whenNotPaused updateFundingAndPrices(_order.iPerpetualId) returns (bool) {
        // ensure trade was sent via order-book
        require(
            LimitOrderBookFactory(orderBookFactory).orderBooks(_order.iPerpetualId) == msg.sender,
            "only order-bk"
        );
        // ensure the order is not expired
        if (_order.iDeadline <= block.timestamp) {
            _rebateExecutor(_order);
            return false;
        }
        // only executors approved by the LOB factory can execute orders
        require(
            LimitOrderBookFactory(orderBookFactory).approvedExecutor(_executor),
            "executor not approved"
        );
        // ensure
        // - the order was submitted sufficiently long ago (>= trade delay)
        // - the oracle price is not older than submission + trade delay - 1
        //   (prevents execution at a price known at submission)
        // - the oracle price is not older than MAX_ORACLE_AGE_SEC at execution
        //   (prevents execution at an old stored price instead of the current one)
        // "delay required" is re-thrown by the LOB, so the order stays in the book
        {
            uint256 tMin = uint256(_order.submittedTimestamp) + iTradeDelaySec;
            uint256 oracleTs = _getPerpetualGetter().getOracleUpdateTime(_order.iPerpetualId);
            require(
                block.timestamp >= tMin &&
                    oracleTs + 1 >= tMin &&
                    oracleTs + MAX_ORACLE_AGE_SEC >= block.timestamp,
                "delay required"
            );
        }

        /* Order book contract must test the following conditions
            address signatory = ECDSA.recover(digest, signature);
            require(signatory != address(0), "invalid signature or PK");
            require(signatory == _order.traderAddr, "invalid signature");
            require(!isOrderExecuted(digest), "order executed");
            require(!isOrderCancelled(digest), "order canceled");
            require(_order.iDeadline >= block.timestamp, "deadline exceeded");
        */

        bytes32 digest = _order._getDigest(address(this), true);
        // ensure that if the order is close only, there is an open position to close
        if (
            _order.flags.isCloseOnly() &&
            marginAccounts[_order.iPerpetualId][_order.traderAddr].fPositionBC == 0
        ) {
            _executeCancelOrder(_order.iPerpetualId, digest);
            _rebateExecutor(_order);
            return true;
        }

        if (_order.flags.isStopOrder()) {
            // reverts if trigger not met
            _getTradeLogic().validateStopPrice(
                _order.fAmount > 0,
                _getPerpetualMarkPrice(_getPerpetual(_order.iPerpetualId), false),
                _order.fTriggerPrice
            );
        }

        executedOrCancelledOrders[digest] = MASK_ORDER_EXECUTED;
        // if the broker has not purchased a lot, the broker is
        // not allowed to charge fees (not applicable for prediction markets).
        if (
            _order.brokerAddr != address(0) &&
            brokerMap[perpetualPoolIds[_order.iPerpetualId]][_order.brokerAddr] == 0 &&
            _getPerpetual(_order.iPerpetualId).perpFlags & MASK_PREDICTION_MKT == 0
        ) {
            _order.brokerAddr = address(0);
        }
        if (!_trade(_order, digest)) {
            executedOrCancelledOrders[digest] = MASK_ORDER_CANCELLED;
            _rebateExecutor(_order);
            return false;
        }
        return true;
    }

    /**
     * @notice Rebate executor for trying to execute a market order.
     * Conversion to settlement currency, if any, is not applied
     * @param _order Perpetual order
     */
    function _rebateExecutor(Order memory _order) internal {
        if (_order.executorAddr == address(0x0)) {
            return;
        }
        // market order failed due to limit price, we rebate the executor
        PerpetualData storage perpetual = _getPerpetual(_order.iPerpetualId);
        LiquidityPoolData storage liqPool = _getLiquidityPoolFromPerpetual(perpetual.id);
        _transferFromUserToVault(liqPool, _order.traderAddr, perpetual.fReferralRebateCC);
        _transferFromVaultToUser(liqPool, _order.executorAddr, perpetual.fReferralRebateCC, false);
    }

    /**
     * @notice Add the order digest to the cancellation-mapping
     *  and emit the cancel event.
     * @param _digest digest of the order to be cancelled
     */
    function executeCancelOrder(uint24 _perpetualId, bytes32 _digest) external {
        // ensure request was sent via order-book
        require(
            LimitOrderBookFactory(orderBookFactory).orderBooks(_perpetualId) == msg.sender,
            "only order-bk"
        );
        _executeCancelOrder(_perpetualId, _digest);
    }

    /**
     * Determine if an order has already been executed.
     * @param digest Order id/digest.
     * @return True if the order was executed.
     */
    function isOrderExecuted(bytes32 digest) external view override returns (bool) {
        return executedOrCancelledOrders[digest] & MASK_ORDER_EXECUTED != 0;
    }

    /**
     * Determine if an order has been cancelled.
     * @param digest Order id/digest.
     * @return True if the order was cancelled.
     */
    function isOrderCanceled(bytes32 digest) external view override returns (bool) {
        return executedOrCancelledOrders[digest] & MASK_ORDER_CANCELLED != 0;
    }

    function getFunctionList() external pure virtual override returns (bytes4[] memory, bytes32) {
        bytes32 moduleName = Utils.stringToBytes32("PerpetualLimitTradeManager");
        bytes4[] memory functionList = new bytes4[](4);
        functionList[0] = this.tradeViaOrderBook.selector;
        functionList[1] = this.executeCancelOrder.selector;
        functionList[2] = this.isOrderExecuted.selector;
        functionList[3] = this.isOrderCanceled.selector;
        return (functionList, moduleName);
    }
}
