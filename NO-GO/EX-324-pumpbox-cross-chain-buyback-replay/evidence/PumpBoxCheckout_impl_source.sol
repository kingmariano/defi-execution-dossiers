// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { Initializable } from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import { AccessControlUpgradeable } from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import { UUPSUpgradeable } from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import { ECDSA } from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import { MessageHashUtils } from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { IERC721 } from "@openzeppelin/contracts/token/ERC721/IERC721.sol";

import { IPumpBoxCheckout } from "./interfaces/IPumpBoxCheckout.sol";
import { IPumpBoxNFT } from "./interfaces/IPumpBoxNFT.sol";

/// @title PumpBoxCheckout
/// @notice Manages box config, escrows USDC, records open-box evidence, and handles buybacks.
contract PumpBoxCheckout is
    IPumpBoxCheckout,
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuard,
    UUPSUpgradeable
{
    using SafeERC20 for IERC20;
    using ECDSA for bytes32;
    using MessageHashUtils for bytes32;

    /*//////////////////////////////////////////////////////////////
                                 ROLES
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant MANAGER_ROLE = keccak256("MANAGER_ROLE");

    /*//////////////////////////////////////////////////////////////
                                 STATUS
    //////////////////////////////////////////////////////////////*/

    uint8 internal constant STATUS_PENDING = 0;
    uint8 internal constant STATUS_OPENED = 1;
    uint8 internal constant STATUS_REFUNDED = 2;

    /*//////////////////////////////////////////////////////////////
                                 STATE
    //////////////////////////////////////////////////////////////*/

    IERC20 public usdc;
    IPumpBoxNFT public nft;

    address public paymentReceiver;
    address public oracleSigner;

    /// @notice Ed25519 public key stored as evidence for off-chain draw verification.
    bytes32 public oracleEd25519PubKey;
    bool private _ed25519PubKeySet;

    uint256 public buybackFundBalance;
    uint256 public requestTimeout;
    uint32 public maxQuantityPerRequest;

    /// @dev Auto-incrementing request counter; starts at 1 so 0 is always "not found".
    uint256 public nextRequestId;

    mapping(bytes32 boxId => BoxConfig) private _boxes;
    mapping(uint256 requestId => RequestRecord) private _requests;

    /// @dev Per-(user, boxId) pity mirror written after each reveal; read by the engine to seed the next batch.
    mapping(address user => mapping(bytes32 boxId => TierPityState[])) private _userTierPityStates;

    /// @dev Prevents buyback signature replay.
    mapping(uint256 nonce => bool used) public buybackUsedNonces;

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR / INIT
    //////////////////////////////////////////////////////////////*/

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @notice Replaces the constructor for the UUPS proxy.
    /// @param admin                   Address granted DEFAULT_ADMIN_ROLE
    /// @param manager                 Address granted MANAGER_ROLE (business operations)
    /// @param usdcAddress             USDC token contract
    /// @param nftAddress              PumpBoxNFT proxy address
    /// @param _paymentReceiver        Address that receives open-box USDC payments
    ///                                after fulfillment
    /// @param _oracleSigner           Address whose private key (ECDSA) signs
    ///                                openBoxesAndReveal / buyback payloads
    /// @param _requestTimeout         Seconds after which an unfulfilled request
    ///                                becomes refundable
    /// @param _maxQuantityPerRequest  Hard cap on per-request quantity
    function initialize(
        address admin,
        address manager,
        address usdcAddress,
        address nftAddress,
        address _paymentReceiver,
        address _oracleSigner,
        uint256 _requestTimeout,
        uint32 _maxQuantityPerRequest
    )
        public
        initializer
    {
        if (admin == address(0) || manager == address(0) || usdcAddress == address(0) || nftAddress == address(0)) {
            revert ZeroAddress();
        }
        if (_paymentReceiver == address(0) || _oracleSigner == address(0)) revert ZeroAddress();
        if (_requestTimeout == 0 || _maxQuantityPerRequest == 0) revert ZeroValue();

        __AccessControl_init();
        __Pausable_init();

        usdc = IERC20(usdcAddress);
        nft = IPumpBoxNFT(nftAddress);
        paymentReceiver = _paymentReceiver;
        oracleSigner = _oracleSigner;
        requestTimeout = _requestTimeout;
        maxQuantityPerRequest = _maxQuantityPerRequest;
        nextRequestId = 1;

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MANAGER_ROLE, manager);
    }

    /*//////////////////////////////////////////////////////////////
                           BOX MANAGEMENT
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function createBox(
        bytes32 boxId,
        uint256 priceUsdc,
        uint256 totalSupply,
        TierConfig[] calldata tiers
    )
        external
        override
        onlyRole(MANAGER_ROLE)
    {
        // priceUsdc == 0 is intentionally allowed: some boxes are free-to-open
        // (e.g. promo / airdrop campaigns). The downstream open-box flow
        // already handles zero-price escrow correctly (USDC transfers of 0
        // are no-ops per ERC20 spec).
        if (tiers.length == 0) revert InvalidTierConfig();

        BoxConfig storage box = _boxes[boxId];
        box.priceUsdc = priceUsdc;
        box.totalSupply = totalSupply;
        box.mintedCount = 0;
        box.status = 0;

        while (box.tiers.length > 0) {
            box.tiers.pop();
        }
        _appendTierConfigs(box, tiers);

        emit BoxCreated(boxId, priceUsdc, totalSupply, tiers.length);
    }

    /// @inheritdoc IPumpBoxCheckout
    function updateBox(
        bytes32 boxId,
        uint256 priceUsdc,
        uint256 totalSupply
    )
        external
        override
        onlyRole(MANAGER_ROLE)
    {
        BoxConfig storage box = _boxes[boxId];
        box.priceUsdc = priceUsdc;
        box.totalSupply = totalSupply;

        emit BoxBasicsUpdated(boxId, priceUsdc, totalSupply);
    }

    /// @inheritdoc IPumpBoxCheckout
    function addTierConfigs(
        bytes32 boxId,
        TierConfig[] calldata newTiers
    )
        external
        override
        onlyRole(MANAGER_ROLE)
    {
        if (newTiers.length == 0) revert InvalidTierConfig();

        BoxConfig storage box = _boxes[boxId];
        _appendTierConfigs(box, newTiers);

        emit BoxTierConfigsAdded(boxId, newTiers.length, box.tiers.length);
    }

    /// @inheritdoc IPumpBoxCheckout
    function setBoxStatus(bytes32 boxId, uint8 status) external override onlyRole(MANAGER_ROLE) {
        _boxes[boxId].status = status;
        emit BoxStatusChanged(boxId, status);
    }

    /// @dev Append-only; validates tierId uniqueness across existing and new tiers.
    function _appendTierConfigs(BoxConfig storage box, TierConfig[] calldata newTiers) internal {
        for (uint256 i = 0; i < newTiers.length; i++) {
            uint16 tierId = newTiers[i].tierId;

            for (uint256 j = 0; j < i; j++) {
                if (newTiers[j].tierId == tierId) revert TierIdAlreadyExists(tierId);
            }
            uint256 storedLen = box.tiers.length;
            for (uint256 j = 0; j < storedLen; j++) {
                if (box.tiers[j].tierId == tierId) revert TierIdAlreadyExists(tierId);
            }

            box.tiers.push(newTiers[i]);
        }
    }

    /*//////////////////////////////////////////////////////////////
                           OPEN-BOX FLOW
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function requestOpenBox(
        bytes32 boxId,
        uint32 quantity,
        uint256 clientEntropy
    )
        external
        override
        nonReentrant
        whenNotPaused
        returns (uint256 requestId)
    {
        if (quantity == 0 || quantity > maxQuantityPerRequest) revert InvalidQuantity();
        if (clientEntropy == 0) revert InvalidClientEntropy();

        BoxConfig storage box = _boxes[boxId];
        if (box.status != 1) revert BoxNotActive();
        if (box.totalSupply != 0 && box.mintedCount + quantity > box.totalSupply) revert BoxSoldOut();

        uint256 totalPrice = box.priceUsdc * quantity;
        // Skip transfer for free-to-open boxes to avoid 0-amount edge cases with non-standard ERC20s.
        if (totalPrice > 0) {
            usdc.safeTransferFrom(msg.sender, address(this), totalPrice);
        }

        // Reserve supply early to prevent over-selling before reveal.
        if (box.totalSupply != 0) {
            box.mintedCount += quantity;
            if (box.mintedCount >= box.totalSupply) {
                box.status = 2; // sold_out
                emit BoxStatusChanged(boxId, 2);
            }
        }

        requestId = nextRequestId++;

        RequestRecord storage req = _requests[requestId];
        req.user = msg.sender;
        req.boxId = boxId;
        req.quantity = quantity;
        req.status = STATUS_PENDING;
        req.paidAmount = totalPrice;
        req.createdAt = uint64(block.timestamp);
        req.clientEntropy = clientEntropy;

        emit OpenBoxRequested(msg.sender, boxId, requestId, quantity, totalPrice, clientEntropy);
    }

    /// @inheritdoc IPumpBoxCheckout
    function openBoxesAndReveal(
        uint256 requestId,
        uint256 initialEntropy,
        bytes calldata signed,
        bytes32 clientTxHash,
        uint16[] calldata tiers,
        uint256[] calldata itemIds,
        uint8[] calldata channels,
        bool[] calldata fallbacks,
        TierPityState[][] calldata pityAfterPerDraw,
        bytes calldata signature
    )
        external
        override
        nonReentrant
        whenNotPaused
    {
        RequestRecord storage req = _requests[requestId];
        if (req.user == address(0)) revert RequestNotFound();
        if (req.status != STATUS_PENDING) revert RequestNotPending();

        uint256 qty = req.quantity;
        if (
            tiers.length != qty || itemIds.length != qty || channels.length != qty || fallbacks.length != qty
                || pityAfterPerDraw.length != qty
        ) {
            revert ArrayLengthMismatch();
        }

        if (
            !_verifyOpenBoxSignature(
                requestId,
                req.user,
                req.boxId,
                initialEntropy,
                signed,
                clientTxHash,
                tiers,
                itemIds,
                channels,
                fallbacks,
                pityAfterPerDraw,
                signature
            )
        ) {
            revert InvalidSignature();
        }

        // ─── Effects ───
        req.status = STATUS_OPENED;
        req.revealedAt = uint64(block.timestamp);
        req.initialEntropy = initialEntropy;
        req.clientTxHash = clientTxHash;
        req.signed = signed;
        req.tiers = tiers;
        req.itemIds = itemIds;
        req.channels = channels;
        req.fallbacks = fallbacks;
        _writePityAfterPerDraw(req, pityAfterPerDraw);

        // Mirror the last draw's pity state for the engine to seed the next batch.
        _replaceUserTierPityMirror(req.user, req.boxId, pityAfterPerDraw[qty - 1]);

        // nft is a trusted project-controlled contract; nonReentrant guards the rest.
        uint256[] memory tokenIds = nft.mintTokenBatch(req.user, req.boxId, itemIds);
        req.tokenIds = tokenIds;

        if (req.paidAmount > 0) {
            usdc.safeTransfer(paymentReceiver, req.paidAmount);
        }

        emit BoxOpened(
            req.user,
            req.boxId,
            requestId,
            tokenIds,
            tiers,
            itemIds,
            channels,
            fallbacks,
            initialEntropy,
            clientTxHash,
            signed
        );
    }

    /// @dev Copies the calldata 2D `pityAfterPerDraw` into request storage.
    function _writePityAfterPerDraw(
        RequestRecord storage req,
        TierPityState[][] calldata pityAfterPerDraw
    )
        internal
    {
        // Defensive reset (single-shot reveal — should already be empty).
        while (req.pityAfterPerDraw.length > 0) {
            req.pityAfterPerDraw.pop();
        }
        for (uint256 i = 0; i < pityAfterPerDraw.length; i++) {
            req.pityAfterPerDraw.push();
            TierPityState[] storage row = req.pityAfterPerDraw[i];
            for (uint256 j = 0; j < pityAfterPerDraw[i].length; j++) {
                row.push(pityAfterPerDraw[i][j]);
            }
        }
    }

    /// @dev Mirrors engine-controlled pity state; contract does not validate contents.
    function _replaceUserTierPityMirror(
        address user,
        bytes32 boxId,
        TierPityState[] calldata lastRow
    )
        internal
    {
        TierPityState[] storage mirror = _userTierPityStates[user][boxId];
        while (mirror.length > 0) {
            mirror.pop();
        }
        for (uint256 i = 0; i < lastRow.length; i++) {
            mirror.push(lastRow[i]);
        }
    }

    /// @inheritdoc IPumpBoxCheckout
    function refund(uint256 requestId) external override nonReentrant {
        RequestRecord storage req = _requests[requestId];
        if (req.user == address(0)) revert RequestNotFound();
        if (req.user != msg.sender) revert NotAuthorized();
        if (req.status != STATUS_PENDING) revert RequestNotPending();
        if (block.timestamp <= uint256(req.createdAt) + requestTimeout) revert RefundNotYetAvailable();

        req.status = STATUS_REFUNDED;

        BoxConfig storage box = _boxes[req.boxId];
        if (box.totalSupply != 0) {
            box.mintedCount -= req.quantity;
            // Restore active status if this request had triggered sold_out.
            if (box.status == 2) {
                box.status = 1;
                emit BoxStatusChanged(req.boxId, 1);
            }
        }

        uint256 amount = req.paidAmount;
        if (amount > 0) {
            usdc.safeTransfer(msg.sender, amount);
        }

        emit RequestRefunded(msg.sender, requestId, amount);
    }

    /*//////////////////////////////////////////////////////////////
                         SIGNATURE VERIFICATION
    //////////////////////////////////////////////////////////////*/

    function _verifyOpenBoxSignature(
        uint256 requestId,
        address user,
        bytes32 boxId,
        uint256 initialEntropy,
        bytes calldata signed,
        bytes32 clientTxHash,
        uint16[] calldata tiers,
        uint256[] calldata itemIds,
        uint8[] calldata channels,
        bool[] calldata fallbacks,
        TierPityState[][] calldata pityAfterPerDraw,
        bytes calldata signature
    )
        internal
        view
        returns (bool)
    {
        bytes32 msgHash = keccak256(
            abi.encode(
                requestId,
                user,
                boxId,
                initialEntropy,
                signed,
                clientTxHash,
                tiers,
                itemIds,
                channels,
                fallbacks,
                pityAfterPerDraw
            )
        ).toEthSignedMessageHash();
        return msgHash.recover(signature) == oracleSigner;
    }

    /*//////////////////////////////////////////////////////////////
                               BUYBACK
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function buyback(
        BuybackRequest calldata req,
        bytes calldata signature
    )
        external
        override
        nonReentrant
        whenNotPaused
    {
        if (req.authorizedSeller != msg.sender) revert NotAuthorized();
        if (block.timestamp > req.expirationTimestamp) revert BuybackExpired();
        if (buybackUsedNonces[req.nonce]) revert BuybackNonceUsed();
        if (buybackFundBalance < req.buybackPrice) revert BuybackFundInsufficient();

        // Re-check ownership at execution time: seller may have transferred the token after signing.
        if (IERC721(address(nft)).ownerOf(req.tokenId) != msg.sender) revert BuybackNotTokenOwner();

        bytes32 msgHash = keccak256(abi.encode(req)).toEthSignedMessageHash();
        if (msgHash.recover(signature) != oracleSigner) revert InvalidSignature();

        buybackUsedNonces[req.nonce] = true;
        buybackFundBalance -= req.buybackPrice;

        nft.burnToken(req.tokenId);
        usdc.safeTransfer(msg.sender, req.buybackPrice);

        emit BuybackExecuted(msg.sender, req.tokenId, req.buybackPrice);
    }

    /*//////////////////////////////////////////////////////////////
                           FUND MANAGEMENT
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function depositBuybackFund(uint256 amount) external override {
        usdc.safeTransferFrom(msg.sender, address(this), amount);
        buybackFundBalance += amount;
        emit BuybackFundDeposited(msg.sender, amount);
    }

    /// @inheritdoc IPumpBoxCheckout
    function withdrawBuybackFund(uint256 amount) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (buybackFundBalance < amount) revert BuybackFundInsufficient();
        buybackFundBalance -= amount;
        usdc.safeTransfer(msg.sender, amount);
        emit BuybackFundWithdrawn(msg.sender, amount);
    }

    /*//////////////////////////////////////////////////////////////
                               EMERGENCY
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function emergencyWithdrawErc20(
        address token,
        address to,
        uint256 amount
    )
        external
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
        whenPaused
    {
        if (token == address(0) || to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroValue();

        IERC20(token).safeTransfer(to, amount);

        emit EmergencyWithdrawErc20(token, to, amount);
    }

    /// @inheritdoc IPumpBoxCheckout
    function emergencyWithdrawEth(
        address payable to,
        uint256 amount
    )
        external
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
        whenPaused
    {
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroValue();

        // Low-level call so recipient contracts with custom receive() still work.
        (bool ok,) = to.call{ value: amount }("");
        if (!ok) revert EthTransferFailed();

        emit EmergencyWithdrawEth(to, amount);
    }

    /*//////////////////////////////////////////////////////////////
                            ADMIN SETTERS
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function updatePaymentReceiver(address newReceiver) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newReceiver == address(0)) revert ZeroAddress();
        paymentReceiver = newReceiver;
        emit PaymentReceiverUpdated(newReceiver);
    }

    /// @inheritdoc IPumpBoxCheckout
    function updateOracleSigner(address newSigner) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newSigner == address(0)) revert ZeroAddress();
        oracleSigner = newSigner;
        emit OracleSignerUpdated(newSigner);
    }

    /// @inheritdoc IPumpBoxCheckout
    function setOracleEd25519PubKey(bytes32 pubKey) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (_ed25519PubKeySet) revert Ed25519PubKeyAlreadySet();
        if (pubKey == bytes32(0)) revert ZeroValue();
        oracleEd25519PubKey = pubKey;
        _ed25519PubKeySet = true;
        emit OracleEd25519PubKeyInitialized(pubKey);
    }

    /// @inheritdoc IPumpBoxCheckout
    function setRequestTimeout(uint256 newTimeout) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newTimeout == 0) revert ZeroValue();
        requestTimeout = newTimeout;
        emit RequestTimeoutUpdated(newTimeout);
    }

    /// @inheritdoc IPumpBoxCheckout
    function setMaxQuantityPerRequest(uint32 newMax) external override onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newMax == 0) revert ZeroValue();
        maxQuantityPerRequest = newMax;
        emit MaxQuantityPerRequestUpdated(newMax);
    }

    /// @inheritdoc IPumpBoxCheckout
    function pause() external override onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /// @inheritdoc IPumpBoxCheckout
    function unpause() external override onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPumpBoxCheckout
    function getRequest(uint256 requestId) external view override returns (RequestRecord memory) {
        return _requests[requestId];
    }

    /// @inheritdoc IPumpBoxCheckout
    function getBoxConfig(bytes32 boxId) external view override returns (BoxConfig memory) {
        return _boxes[boxId];
    }

    /// @inheritdoc IPumpBoxCheckout
    function getUserTierPity(
        address user,
        bytes32 boxId
    )
        external
        view
        override
        returns (TierPityState[] memory)
    {
        return _userTierPityStates[user][boxId];
    }

    /*//////////////////////////////////////////////////////////////
                            UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(DEFAULT_ADMIN_ROLE) { }
}
