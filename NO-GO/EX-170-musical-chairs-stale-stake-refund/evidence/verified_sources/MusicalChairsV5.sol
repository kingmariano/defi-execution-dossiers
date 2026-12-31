// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import { MusicalChairsGameV4 } from "contracts/MusicalChairsV4.sol";

/**
 * @title MusicalChairsGameV5
 * @author crow
 * @notice Version 5 of the game.
 * Introduces a permissionless timeout refund, the ability to permanently lock upgrades,
 * and a direct on-chain subscription payment mechanism (SaaS model).
 */
/// @custom:oz-upgrades-unsafe-allow missing-initializer
contract MusicalChairsGameV5 is MusicalChairsGameV4 {
    // --- V5 State Variables ---

    /// @notice Time after which players can manually trigger a refund if the game is stuck.
    uint256 public constant GAME_TIMEOUT_DURATION = 24 hours;

    /// @notice Minimum referral commission (10%) to protect the SaaS economy.
    uint256 public constant MIN_REFERRAL_BPS = 1000;

    /// @notice If true, the contract can never be upgraded again.
    bool public upgradesPermanentlyLocked;

    /// @notice Tracks ETH sent directly to the contract by accident.
    uint256 public orphanETH;

    // --- V5 Events ---
    /// @notice Emitted when upgrades are permanently locked
    event UpgradesPermanentlyLocked();
    /// @notice Emitted when a subscription is paid
    /// @param player The player paying
    /// @param amount The amount paid
    /// @param referrer The referrer
    /// @param referralBonus The bonus paid to referrer
    event SubscriptionPaid(address indexed player, uint256 indexed amount, address indexed referrer, uint256 referralBonus); /* solhint-disable-line gas-indexed-events */
    /// @notice Emitted when orphan ETH is rescued
    /// @param amount The amount rescued
    event OrphanETHRescued(uint256 indexed amount);

    // --- V5 Custom Errors ---
    error GameTimeoutNotReached();
    error UpgradesAreLocked();
    error SubscriptionPaymentTooLow();
    error ReferralCommissionTooLow();
    error NoOrphanETH();

    /// @custom:oz-upgrades-unsafe-allow constructor
    /// @notice Constructor disabled for upgradeable contracts.
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initializer for V5.
     * @dev The `reinitializer(5)` modifier ensures this can only be called during an upgrade to version 5.
     */
    /// @custom:oz-upgrades-validate-as-initializer
    /// @custom:oz-upgrades-unsafe-allow missing-initializer-call
    function initializeV5() public reinitializer(5) { // solhint-disable-line no-empty-blocks
        // No new initialized state is strictly necessary here.
    }

    /**
     * @notice Helper for fresh deployments to initialize all V2-V5 features in a single transaction.
     * @dev Must be called by the owner immediately after the proxy is deployed and V1 is initialized.
     * @param _referralBps Initial referral commission in basis points.
     * @param _platformBps Initial platform commission in basis points.
     */
    function setupV2ToV5(uint256 _referralBps, uint256 _platformBps) external onlyOwner {
        initializeV2();
        initializeV3(_referralBps);
        initializeV4(_platformBps);
        initializeV5();
    }

    /**
     * @notice Tracks ETH sent directly to the contract by mistake.
     */
    receive() external payable override {
        orphanETH += msg.value;
    }

    /**
     * @notice Allows a player to pay for an Arena Pass (subscription) directly on-chain.
     * @dev The backend listens for `SubscriptionPaid` to grant access time in the database.
     * Referral commissions are automatically calculated and distributed from this payment.
     * @param referrer The address of the referrer (optional, pass address(0) if none).
     */
    function paySubscription(address referrer) external payable nonReentrant {
        if (msg.value == 0) revert SubscriptionPaymentTooLow();

        // 1. Set referrer if it's the player's first time interacting and a valid referrer is provided
        if (playerReferrer[msg.sender] == address(0)) {
            if (referrer != address(0) && referrer != NO_REFERRER_SENTINEL && referrer != msg.sender) {
                playerReferrer[msg.sender] = referrer;
                emit ReferrerSet(msg.sender, referrer);
            } else if (referrer == NO_REFERRER_SENTINEL) {
                playerReferrer[msg.sender] = NO_REFERRER_SENTINEL;
                emit ReferrerSet(msg.sender, NO_REFERRER_SENTINEL);
            }
        }

        // 2. Calculate referral bonus (if any)
        uint256 referralBonus = 0;
        address savedReferrer = playerReferrer[msg.sender];

        if (savedReferrer != address(0) && savedReferrer != NO_REFERRER_SENTINEL && referralCommissionBps > 0) {
            referralBonus = (msg.value * referralCommissionBps) / 10000;
            if (referralBonus > 0) {
                referralEarnings[savedReferrer] += referralBonus;
                emit ReferralCommissionPaid(savedReferrer, 0, referralBonus); // Using gameId 0 to signify subscription
            }
        }

        // 3. Add the rest to platform revenue
        uint256 netPlatformRevenue = msg.value - referralBonus;
        accumulatedCommission += netPlatformRevenue;

        emit SubscriptionPaid(msg.sender, msg.value, savedReferrer, referralBonus);
    }

    /**
     * @notice Allows a player to permissionlessly withdraw their deposit if the backend halts.
     * @param gameId The ID of the game.
     */
    function permissionlessTimeoutRefund(uint256 gameId) external nonReentrant {
        Game storage game = games[gameId];
        if (game.id == 0) revert GameNotFound();
        if (game.state == GameState.Finished || game.state == GameState.Cancelled || game.state == GameState.Failed) revert GameAlreadyEnded();
        if (block.timestamp < game.createdAt + GAME_TIMEOUT_DURATION) revert GameTimeoutNotReached();
        if (refundClaimed[gameId][msg.sender]) revert AlreadyRefunded();
        if (!game.depositedPlayers[msg.sender]) revert NoDepositFoundForRefund();

        game.depositedPlayers[msg.sender] = false;
        refundClaimed[gameId][msg.sender] = true;
        --game.depositCount; // Extremely important for maintaining pot calculation consistency

        (bool sent, ) = msg.sender.call{value: stakeAmount}("");
        if (!sent) revert ETHRefundFailed();
        emit RefundClaimed(gameId, msg.sender, stakeAmount);
    }

    /**
     * @notice Permanently disables future upgrades for this proxy.
     * @dev Once called, `_authorizeUpgrade` will always revert.
     */
    function lockUpgradesPermanently() external onlyOwner {
        upgradesPermanentlyLocked = true;
        emit UpgradesPermanentlyLocked();
    }

    /**
     * @notice Overrides the UUPS upgrade authorization to include the permanent lock check.
     * @param newImplementation The address of the new logic contract.
     */
    function _authorizeUpgrade(address newImplementation) internal override {
        if (upgradesPermanentlyLocked) revert UpgradesAreLocked();
        super._authorizeUpgrade(newImplementation);
    }
    
    /**
     * @notice Safely rescues ETH that was accidentally sent to the contract address.
     * @dev This mathematically prevents the owner from touching player stakes or accumulated commissions.
     */
    function rescueOrphanETH() external onlyOwner nonReentrant {
        uint256 amount = orphanETH;
        if (amount == 0) revert NoOrphanETH();
        orphanETH = 0; // Checks-Effects-Interactions
        
        (bool sent, ) = owner().call{value: amount}("");
        if (!sent) revert ETHTransferFailed();
        emit OrphanETHRescued(amount);
    }

    /**
     * @notice Overrides V3 to enforce a minimum referral commission of 10%.
     * @param _newBps The new referral commission rate in basis points.
     */
    function setReferralCommissionBps(uint256 _newBps) public virtual override onlyOwner {
        if (_newBps < MIN_REFERRAL_BPS) revert ReferralCommissionTooLow();
        super.setReferralCommissionBps(_newBps);
    }

    // --- Deprecated V2 Functions ---

    /**
     * @notice Overrides the proposal step to prevent upgrades if they are permanently locked.
     * @param newImplementation The address of the new logic contract.
     */
    function proposeUpgrade(address newImplementation) external override onlyOwner {
        if (upgradesPermanentlyLocked) revert UpgradesAreLocked();
        if (newImplementation == address(0)) revert InvalidAddress();
        proposedNewImplementation = newImplementation;
        upgradeProposalTimestamp = block.timestamp;
        emit UpgradeProposed(newImplementation, block.timestamp + DEFAULT_TIMELOCK_DELAY);
    }

    /**
     * @notice Permanently disables the old time-locked emergency withdrawal logic.
     */
    function proposeEmergencyWithdrawal() external pure override {
        revert EmergencyWithdrawalDeprecated();
    }

    /// @notice Permanently disables the old time-locked emergency withdrawal logic.
    function cancelEmergencyWithdrawal() external pure override {
        revert EmergencyWithdrawalDeprecated();
    }

    /// @notice Permanently disables the old time-locked emergency withdrawal logic.
    function executeEmergencyWithdrawal() external pure override {
        revert EmergencyWithdrawalDeprecated();
    }

    /// @notice A simple function to confirm that the contract is V5.
    /// @return bool True if the contract is V5.
    function isVersionFive() public pure returns (bool) {
        return true;
    }
}