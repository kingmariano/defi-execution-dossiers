// SPDX-License-Identifier: LicenseRef-Proprietary
pragma solidity 0.8.21;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";
import "./LimitOrderBookBeacon.sol";

/**
 * @title Limit Order Book Factory: Contract to deploy limit
 * order book for perpetuals
 * */
contract LimitOrderBookFactory is Ownable {
    // New order book
    event PerpetualLimitOrderBookDeployed(
        uint24 indexed perpetualId,
        address perpManagerAddress,
        address limitOrderBookAddress
    );

    // Authorization to execute orders without delay was granted granted or revoked
    event SetExecutor(address executor, bool authorized);

    // set gas limit for callback function
    event SetCallbackGasLimit(uint24 indexed perpetualId, uint32 gasLimit);

    // Broker whitelist entry added or removed
    event SetBroker(address broker, bool authorized);

    uint8 private constant CANCEL_DELAY_SEC = 10; // number of seconds before order can be cancelled

    bytes4 private constant INITIALIZER_SELECTOR =
        bytes4(keccak256("initialize(address,uint24,uint8,address)"));

    // Perpetual Id => Address of Order Book
    mapping(uint24 => address) public orderBooks;

    // Addresses that are pre-authorized to execute orders
    mapping(address => bool) public approvedExecutor;

    // Whitelisted broker addresses; when empty, all brokers are allowed
    mapping(address => bool) public approvedBroker;
    uint256 public brokerCount;

    LimitOrderBookBeacon immutable beacon;

    constructor(address _implementation) {
        beacon = new LimitOrderBookBeacon(_implementation);
    }

    /**
     * @notice Deploys limit order book beacon proxy contract.
     * @param _perpetualManagerAddr the address of perpetual proxy manager.
     * @param _perpetualId The id of perpetual.
     * */
    function deployLimitOrderBookProxy(
        address _perpetualManagerAddr,
        uint24 _perpetualId
    ) external onlyOwner {
        require(orderBooks[_perpetualId] == address(0), "orderbook already deployed");
        BeaconProxy limitOrderBook = new BeaconProxy(
            address(beacon),
            abi.encodeWithSelector(
                INITIALIZER_SELECTOR,
                _perpetualManagerAddr,
                _perpetualId,
                CANCEL_DELAY_SEC,
                address(this)
            )
        );
        orderBooks[_perpetualId] = address(limitOrderBook);
        emit PerpetualLimitOrderBookDeployed(
            _perpetualId,
            _perpetualManagerAddr,
            address(limitOrderBook)
        );
    }

    /**
     * Address of the limit order book beacon contract
     */
    function getBeacon() public view returns (address) {
        return address(beacon);
    }

    /**
     * Address of the limit order book implementation contract
     */
    function getImplementation() public view returns (address) {
        return beacon.implementation();
    }

    /**
     * Give permission to execute trades
     * @param _executor Address of the executor to add
     */
    function addExecutor(address _executor) external onlyOwner {
        require(!approvedExecutor[_executor], "already authorized");
        approvedExecutor[_executor] = true;
        emit SetExecutor(_executor, true);
    }

    /**
     * Revoke permission to execute trades
     * @param _executor Address of the executor to remove
     */
    function removeExecutor(address _executor) external onlyOwner {
        require(approvedExecutor[_executor], "not authorized");
        approvedExecutor[_executor] = false;
        emit SetExecutor(_executor, false);
    }

    /**
     * @notice Add a broker to the whitelist. When the whitelist is non-empty,
     * only whitelisted brokers may be used in orders.
     * @param _broker Address of the broker to whitelist
     */
    function addBroker(address _broker) external onlyOwner {
        require(_broker != address(0), "invalid address");
        require(!approvedBroker[_broker], "already whitelisted");
        approvedBroker[_broker] = true;
        brokerCount++;
        emit SetBroker(_broker, true);
    }

    /**
     * @notice Remove a broker from the whitelist.
     * @param _broker Address of the broker to remove
     */
    function removeBroker(address _broker) external onlyOwner {
        require(approvedBroker[_broker], "not whitelisted");
        approvedBroker[_broker] = false;
        brokerCount--;
        emit SetBroker(_broker, false);
    }

    /**
     * @notice Returns true if the broker is allowed. All brokers are allowed when the
     * whitelist is empty (brokerCount == 0).
     * @param _broker Address to check
     */
    function isBrokerAllowed(address _broker) external view returns (bool) {
        return brokerCount == 0 || approvedBroker[_broker];
    }
}
