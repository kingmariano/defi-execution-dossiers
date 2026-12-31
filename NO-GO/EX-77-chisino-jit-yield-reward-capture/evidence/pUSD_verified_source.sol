// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {IYieldAdapter} from "./scratchcards/IYieldAdapter.sol";

/// @dev Interface for reward hook contract (FeeDistributor).
interface IRewarder {
    function onBeforeTokenTransfer(address from, address to) external;
}

/**
 * @title  StableYieldWrapper
 * @notice Accepts a stablecoin (e.g. USDm), routes it through a pluggable yield adapter,
 *         and issues receipt tokens permanently pegged 1:1 with the underlying. All yield
 *         above the peg flows to a configurable recipient rather than accruing to depositors.
 *
 * Background:
 *   The original deployment uses MegaVaultAdapter (wrapping Avon's MegaVault on MegaETH),
 *   but any IYieldAdapter implementation can be used — Aave, Compound, Hyperlend, etc.
 *   Adapters are swappable via a time-delayed migration with a built-in user escape window.
 *
 * ┌────────────────────────────────────────────────────────────────────────────────────┐
 * │  User                  StableYieldWrapper          IYieldAdapter (e.g. MegaVault)  │
 * │  ──────                ──────────────────          ──────────────────────────────  │
 * │  deposit(100) ───────► pull 100 underlying ──────► adapter.deposit(100)             │
 * │                         mint 100 receipts to user                                  │
 * │                                                                                    │
 * │  (time passes — adapter accumulates yield)                                         │
 * │                                                                                    │
 * │  harvest() ──────────► mint excess receipts ────────────────────────► yieldRecipient│
 * │                                                                                    │
 * │  withdraw(100) ──────► burn 100 receipts ────────► adapter.withdraw(100, user)      │
 * └────────────────────────────────────────────────────────────────────────────────────┘
 *
 * Receipt tokens do not rebase — always redeemable 1:1 for the underlying.
 * All adapter appreciation above 1:1 is claimable via harvest().
 *
 * Core invariant:
 *   adapter.canCover(totalSupply()) == true at all times
 *   This guarantees every receipt holder can redeem at par.
 *
 * Adapter migration:
 *   proposeAdapterMigration(newAdapter) → 3-day delay (deposits frozen, withdrawals OPEN)
 *   executeAdapterMigration()           → atomic drain old + refill new (no pause needed)
 *   cancelAdapterMigration()            → abort, deposits re-open immediately
 *
 *   During the 3-day window users who do not trust the new adapter can exit freely.
 *   Cross-token migrations (e.g. USDm → USDC) are not supported in-contract and will
 *   revert with "adapter: underlying mismatch".
 */
contract StableYieldWrapper is ERC20, Ownable2Step, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    // ─── Immutables ──────────────────────────────────────────────────────────────

    /// @notice The raw stablecoin that users deposit/withdraw.
    IERC20 public immutable underlying;

    uint8 private immutable _decimals;

    // ─── State ───────────────────────────────────────────────────────────────────

    /// @notice The active yield adapter. Mutable to support migration.
    IYieldAdapter public adapter;

    /// @notice Destination for harvested yield.
    ///         Configurable by owner via a two-step time-delayed process.
    address public yieldRecipient;

    /// @notice Pending yield recipient address, set via proposeYieldRecipient().
    address public pendingYieldRecipient;

    /// @notice Earliest timestamp at which applyYieldRecipient() may be called.
    uint256 public yieldRecipientUnlockTime;

    /// @notice Delay enforced between proposing and applying a new yield recipient.
    uint256 public constant YIELD_RECIPIENT_DELAY = 2 days;

    /// @notice Maximum duration a pause can be active before it auto-expires.
    uint256 public constant MAX_PAUSE_DURATION = 7 days;

    /// @notice Timestamp at which the current pause expires (0 = not paused).
    uint256 public pauseExpiry;

    // ─── Adapter migration ───────────────────────────────────────────────────────

    /// @notice Delay between proposing and executing an adapter migration.
    ///         During this window deposits are frozen but withdrawals remain open,
    ///         giving users time to exit if they distrust the proposed adapter.
    uint256 public constant ADAPTER_MIGRATION_DELAY = 3 days;

    /// @notice Proposed replacement adapter (zero address = none pending).
    address public pendingAdapter;

    /// @notice Earliest timestamp at which executeAdapterMigration() may be called.
    uint256 public adapterMigrationUnlockTime;

    /// @notice True while a migration is pending. Deposits are blocked; withdrawals are not.
    bool public migrationPending;

    // ─── pUSD Game Features ────────────────────────────────────────────────────

    /// @notice Reward hook — called before every token transfer (FeeDistributor).
    address public rewarder;

    /// @notice Addresses excluded from eligible supply (protocol contracts).
    mapping(address => bool) public excluded;

    /// @notice Circulating supply excluding protocol contracts (O(1) tracking).
    uint256 private _eligibleSupply;

    // ─── Events ──────────────────────────────────────────────────────────────────

    event Deposited(address indexed sender, address indexed receiver, uint256 assets);
    event Withdrawn(address indexed sender, address indexed receiver, uint256 assets);
    event Harvested(uint256 yieldAmount, address indexed recipient, bool minted);
    event YieldRecipientProposed(address indexed proposed, uint256 unlockTime);
    event YieldRecipientProposalCancelled(address indexed cancelled);
    event YieldRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);
    event ApprovalRevoked();
    event ApprovalRestored();
    event RewarderSet(address indexed rewarder);
    event ExcludedSet(address indexed account, bool isExcluded);
    event AdapterMigrationProposed(address indexed newAdapter, uint256 unlockTime);
    event AdapterMigrationCancelled(address indexed cancelled);
    event AdapterMigrationExecuted(address indexed oldAdapter, address indexed newAdapter, uint256 assetsTransferred);

    // ─── Constructor ─────────────────────────────────────────────────────────────

    /**
     * @param _adapter         Address of the IYieldAdapter to use (e.g. MegaVaultAdapter).
     * @param _yieldRecipient  Address that receives harvested yield.
     * @param _name            ERC20 name for the receipt token.
     * @param _symbol          ERC20 symbol for the receipt token.
     * @param _initialOwner    Owner address (use a multisig or your deployer EOA).
     */
    constructor(
        address _adapter,
        address _yieldRecipient,
        string memory _name,
        string memory _symbol,
        address _initialOwner
    ) ERC20(_name, _symbol) Ownable(_initialOwner) {
        require(_adapter != address(0), "zero adapter");
        require(_yieldRecipient != address(0), "zero recipient");

        adapter = IYieldAdapter(_adapter);

        address _underlying = IYieldAdapter(_adapter).asset();
        require(_underlying != address(0), "adapter: zero asset");
        _requireValidRecipient(_yieldRecipient, _adapter, _underlying);

        underlying = IERC20(_underlying);
        _decimals = IERC20Metadata(_underlying).decimals();
        yieldRecipient = _yieldRecipient;

        // Approve adapter to pull underlying from this contract on deposit.
        IERC20(_underlying).forceApprove(_adapter, type(uint256).max);
    }

    // ─── Core: deposit / withdraw ────────────────────────────────────────────────

    /**
     * @notice Deposit `assets` of underlying, receive an equal number of receipt tokens.
     *
     *         Reverts if a migration is pending — deposits are frozen during the
     *         migration notice window so new entrants are not exposed to the proposed
     *         adapter without their knowledge. Existing holders can still withdraw freely.
     *
     * @param assets    Amount of underlying to deposit.
     * @param receiver  Address that receives the receipt tokens.
     * @return          Receipt tokens minted (== `assets`).
     */
    function deposit(
        uint256 assets,
        address receiver
    ) external nonReentrant whenNotPaused returns (uint256) {
        require(!migrationPending, "migration pending: deposits frozen");
        require(assets > 0, "zero assets");
        require(receiver != address(0), "zero receiver");
        require(receiver != address(this), "self receiver");
        require(receiver != address(adapter), "adapter receiver");

        // Pull underlying from caller to this contract.
        underlying.safeTransferFrom(msg.sender, address(this), assets);

        // Adapter pulls from this contract (pre-approved in constructor / executeAdapterMigration)
        // and deposits into the yield source.
        adapter.deposit(assets);

        // Mint receipt tokens 1:1.
        _mint(receiver, assets);

        // Solvency guard: verify the deposit didn't create a rounding deficit.
        // A deficit can occur when the adapter's share price is significantly above 1:1
        // and the deposit is too small for the vault to return enough shares. Reverting
        // here is safe — no state has been permanently changed in the same tx.
        require(
            adapter.canCover(totalSupply()),
            "deposit: below minimum size for current share price"
        );

        emit Deposited(msg.sender, receiver, assets);
        return assets;
    }

    /**
     * @notice Burn `assets` receipt tokens, receive exactly `assets` of underlying.
     *
     *         Withdrawals are never blocked by migrationPending — users can always exit
     *         during the migration notice window even if the contract is also paused.
     *         If the owner pauses while a migration is pending, the pause is honoured for
     *         deposits but NOT for withdrawals; the escape window must remain open.
     *
     * @param assets    Amount of underlying to withdraw (= receipt tokens burned).
     * @param receiver  Address that receives the underlying.
     */
    function withdraw(
        uint256 assets,
        address receiver
    ) external nonReentrant {
        // Allow withdrawal during a pending migration regardless of pause state.
        // During the migration notice window users must be able to exit freely.
        if (!migrationPending) _requireNotPaused();
        require(assets > 0, "zero assets");
        require(receiver != address(0), "zero receiver");
        require(receiver != address(this), "self receiver");
        require(receiver != address(adapter), "adapter receiver");
        require(pendingAdapter == address(0) || receiver != pendingAdapter, "pending adapter receiver");
        require(balanceOf(msg.sender) >= assets, "insufficient receipts");

        // Burn receipts first (Checks-Effects before Interactions).
        _burn(msg.sender, assets);

        // Adapter withdraws exactly `assets` underlying directly to receiver.
        adapter.withdraw(assets, receiver);

        emit Withdrawn(msg.sender, receiver, assets);
    }

    // ─── Yield harvesting ────────────────────────────────────────────────────────

    /**
     * @notice Mint receipt tokens equal to accrued yield and send them to `yieldRecipient`.
     *
     *         Yield is the underlying value above what is needed to cover all outstanding
     *         receipts at par. Rather than withdrawing underlying, new receipt tokens are
     *         minted against the existing adapter surplus — the recipient can redeem at
     *         par at any time via withdraw().
     *
     *         Anyone may call — destination is always `yieldRecipient`.
     *         Not affected by migrationPending.
     *
     * @return yieldAmount  Receipt tokens minted to yieldRecipient.
     */
    function harvest() external nonReentrant returns (uint256 yieldAmount) {
        // Block harvest during migration: totalSupply must be stable during the
        // drain-and-refill so the solvency check in executeAdapterMigration is clean.
        require(!migrationPending, "harvest blocked during migration");
        yieldAmount = pendingYieldAssets();
        if (yieldAmount == 0) return 0;

        address recipient = yieldRecipient;

        _mint(recipient, yieldAmount);

        // Solvency guard: previewRedeem and previewWithdraw can diverge by 1 wei.
        require(
            adapter.canCover(totalSupply()),
            "harvest: below minimum after mint"
        );

        emit Harvested(yieldAmount, recipient, true);
    }

    // ─── Adapter migration ───────────────────────────────────────────────────────

    /**
     * @notice Step 1 of 2: propose a new yield adapter.
     *
     *         Immediately freezes new deposits. Withdrawals remain fully open so
     *         users who do not trust the proposed adapter can exit before migration executes.
     *
     *         The new adapter must accept the same underlying asset. Cross-token migrations
     *         (e.g. USDm → USDC) are not supported and will revert.
     *
     *         Only one migration may be pending at a time. Cancel the current proposal
     *         via cancelAdapterMigration() before submitting a new one. This prevents the
     *         owner from resetting the 3-day user escape window by re-proposing continuously.
     *
     *         Before calling, deploy the new adapter and call newAdapter.setWrapper(address(this)).
     */
    function proposeAdapterMigration(address newAdapter) external onlyOwner {
        require(pendingAdapter == address(0), "migration already pending: cancel first");
        require(newAdapter != address(0), "zero adapter");
        require(newAdapter != address(adapter), "adapter: already active");
        require(
            IYieldAdapter(newAdapter).asset() == address(underlying),
            "adapter: underlying mismatch"
        );

        pendingAdapter             = newAdapter;
        adapterMigrationUnlockTime = block.timestamp + ADAPTER_MIGRATION_DELAY;
        migrationPending           = true;

        emit AdapterMigrationProposed(newAdapter, adapterMigrationUnlockTime);
    }

    /**
     * @notice Cancel a pending adapter migration. Deposits immediately re-open.
     */
    function cancelAdapterMigration() external onlyOwner {
        address prev = pendingAdapter;
        require(prev != address(0), "no pending migration");

        pendingAdapter             = address(0);
        adapterMigrationUnlockTime = 0;
        migrationPending           = false;

        emit AdapterMigrationCancelled(prev);
    }

    /**
     * @notice Step 2 of 2: execute the adapter migration after the delay has elapsed.
     *
     *         Atomically:
     *           1. Drains the old adapter (all underlying returns to this contract).
     *           2. Revokes old adapter approval, approves the new adapter.
     *           3. Deposits everything into the new adapter.
     *           4. Commits the adapter pointer.
     *           5. Verifies solvency of the new position.
     *
     *         Protected by nonReentrant — no pause required. The drain+refill is a
     *         single transaction so no concurrent withdrawal can race with it.
     *
     *         If totalSupply() == 0 (all users exited during the notice window), the
     *         new adapter is simply set with no assets to transfer.
     */
    function executeAdapterMigration() external onlyOwner nonReentrant {
        require(pendingAdapter != address(0), "no pending migration");
        require(block.timestamp >= adapterMigrationUnlockTime, "delay not elapsed");
        // Re-validate asset at execution time — a malicious pendingAdapter could have
        // changed its asset() response between proposal and execution.
        require(
            IYieldAdapter(pendingAdapter).asset() == address(underlying),
            "adapter: asset mismatch at execution"
        );

        IYieldAdapter oldAdapter = adapter;
        IYieldAdapter newAdapter = IYieldAdapter(pendingAdapter);

        // 1. Drain old adapter — all underlying returns to this contract.
        uint256 recovered = oldAdapter.withdrawAll(address(this));

        // 2. Update approvals.
        underlying.forceApprove(address(oldAdapter), 0);
        underlying.forceApprove(address(newAdapter), type(uint256).max);

        // 3. Deposit recovered assets into new adapter.
        if (recovered > 0) newAdapter.deposit(recovered);

        // 4. Commit.
        adapter                    = newAdapter;
        pendingAdapter             = address(0);
        adapterMigrationUnlockTime = 0;
        migrationPending           = false;

        // 5. Solvency guard.
        require(adapter.canCover(totalSupply()), "migration: insolvent post-migrate");

        emit AdapterMigrationExecuted(address(oldAdapter), address(newAdapter), recovered);
    }

    // ─── Owner actions ───────────────────────────────────────────────────────────

    /**
     * @notice Step 1 of 2: propose a new yield recipient.
     *         The change becomes applicable after YIELD_RECIPIENT_DELAY (2 days).
     */
    function proposeYieldRecipient(address newRecipient) external onlyOwner {
        require(newRecipient != address(0), "zero recipient");
        _requireValidRecipient(newRecipient, address(adapter), address(underlying));
        address prev = pendingYieldRecipient;
        if (prev != address(0)) emit YieldRecipientProposalCancelled(prev);
        pendingYieldRecipient    = newRecipient;
        yieldRecipientUnlockTime = block.timestamp + YIELD_RECIPIENT_DELAY;
        emit YieldRecipientProposed(newRecipient, yieldRecipientUnlockTime);
    }

    /**
     * @notice Cancel a pending yield recipient proposal.
     */
    function cancelPendingYieldRecipient() external onlyOwner {
        address prev = pendingYieldRecipient;
        require(prev != address(0), "no pending recipient");
        pendingYieldRecipient    = address(0);
        yieldRecipientUnlockTime = 0;
        emit YieldRecipientProposalCancelled(prev);
    }

    /**
     * @notice Step 2 of 2: apply the pending yield recipient after the time delay.
     *         Re-validates the recipient against the current adapter and underlying to
     *         guard against TOCTOU: if an adapter migration occurred during the delay,
     *         the new adapter address could otherwise become a valid (but dangerous) recipient.
     */
    function applyYieldRecipient() external onlyOwner {
        require(pendingYieldRecipient != address(0), "no pending recipient");
        require(block.timestamp >= yieldRecipientUnlockTime, "delay not elapsed");
        _requireValidRecipient(pendingYieldRecipient, address(adapter), address(underlying));
        address old       = yieldRecipient;
        yieldRecipient    = pendingYieldRecipient;
        pendingYieldRecipient    = address(0);
        yieldRecipientUnlockTime = 0;
        emit YieldRecipientUpdated(old, yieldRecipient);
    }

    /**
     * @notice Emergency: pause deposits and withdrawals.
     *         Pause auto-expires after MAX_PAUSE_DURATION (7 days).
     *         harvest() is intentionally unaffected by pause.
     */
    function pause() external onlyOwner {
        pauseExpiry = block.timestamp + MAX_PAUSE_DURATION;
        _pause();
    }

    /// @notice Resume normal operation before the auto-expiry.
    function unpause() external onlyOwner {
        pauseExpiry = 0;
        _unpause();
    }

    /**
     * @notice Disabled. Renouncing ownership would permanently brick pause/unpause,
     *         approval revocation, yieldRecipient changes, and rescueToken.
     */
    function renounceOwnership() public pure override {
        revert("renounceOwnership disabled");
    }

    /**
     * @notice Emergency: revoke the adapter's approval to pull underlying from this contract.
     *         Prevents new deposits from reaching the adapter until restoreApproval() is called.
     *         Does not affect existing positions already in the adapter.
     */
    function revokeApproval() external onlyOwner {
        IERC20(address(underlying)).forceApprove(address(adapter), 0);
        emit ApprovalRevoked();
    }

    /// @notice Restore the adapter's spending approval after revokeApproval().
    function restoreApproval() external onlyOwner {
        IERC20(address(underlying)).forceApprove(address(adapter), type(uint256).max);
        emit ApprovalRestored();
    }

    // ─── pUSD Game Feature Management ─────────────────────────────────────────

    /// @notice Set the reward hook contract (FeeDistributor).
    function setRewarder(address _rewarder) external onlyOwner {
        rewarder = _rewarder;
        emit RewarderSet(_rewarder);
    }

    /// @notice Exclude or include an address from eligible supply tracking.
    function setExcluded(address account, bool _excluded) external onlyOwner {
        require(excluded[account] != _excluded, "unchanged");
        excluded[account] = _excluded;
        uint256 bal = balanceOf(account);
        if (_excluded) {
            _eligibleSupply -= bal;
        } else {
            _eligibleSupply += bal;
        }
        emit ExcludedSet(account, _excluded);
    }

    /// @notice Circulating supply excluding protocol contracts.
    function eligibleSupply() external view returns (uint256) {
        return _eligibleSupply;
    }

    /**
     * @notice Rescue tokens accidentally sent directly to this contract.
     *
     *         Blocked tokens:
     *           - `underlying`: user principal
     *           - `address(adapter)`: position token (shares held in adapter, not here)
     *           - `address(this)`: receipt tokens redeemable for principal
     */
    function rescueToken(address token, uint256 amount, address to) external onlyOwner {
        require(token != address(underlying), "cannot rescue underlying");
        require(token != address(adapter), "cannot rescue adapter position");
        require(token != address(this), "cannot rescue receipts");
        require(to != address(0), "zero to");
        IERC20(token).safeTransfer(to, amount);
    }

    // ─── Views ───────────────────────────────────────────────────────────────────

    /**
     * @notice Returns true if the contract is currently blocking deposits and withdrawals.
     *         Reflects the auto-expiry logic (paused() may still be true after expiry).
     */
    function isEffectivelyPaused() public view returns (bool) {
        if (!paused()) return false;
        return pauseExpiry == 0 || block.timestamp < pauseExpiry;
    }

    /**
     * @notice Underlying value of harvestable yield — claimable via harvest().
     *
     *         Computed as adapter.pendingYield(totalSupply()). Rounds conservatively;
     *         at most 1 wei of dust may remain per harvest, collected on the next call.
     */
    function pendingYieldAssets() public view returns (uint256) {
        return adapter.pendingYield(totalSupply());
    }

    /**
     * @notice Total underlying value managed by this contract (principal + unrealized yield).
     *         Uses adapter.totalValue() — reflects current liquidation value.
     */
    function totalManagedAssets() external view returns (uint256) {
        return adapter.totalValue();
    }

    /// @inheritdoc ERC20
    function decimals() public view override returns (uint8) {
        return _decimals;
    }

    // ─── Internal helpers ────────────────────────────────────────────────────────

    /**
     * @dev OZ v5 ERC20 hook — fires on every mint, burn, and transfer.
     *      1. Calls rewarder.onBeforeTokenTransfer(from, to) so FeeDistributor
     *         can settle reward indices BEFORE balances change.
     *      2. Maintains _eligibleSupply in O(1).
     */
    function _update(address from, address to, uint256 value) internal override {
        if (rewarder != address(0)) {
            try IRewarder(rewarder).onBeforeTokenTransfer(from, to) {} catch {}
        }

        super._update(from, to, value);

        if (from == address(0)) {
            if (!excluded[to]) _eligibleSupply += value;
        } else if (to == address(0)) {
            if (!excluded[from]) _eligibleSupply -= value;
        } else {
            if (excluded[from] && !excluded[to]) _eligibleSupply += value;
            if (!excluded[from] && excluded[to]) _eligibleSupply -= value;
        }
    }

    /// @dev Shared guard: recipient must not be a system address that would lock or misroute yield.
    function _requireValidRecipient(address recipient, address _adapter, address _underlying) internal view {
        require(recipient != address(this), "recipient: self");
        require(recipient != _adapter, "recipient: adapter");
        if (_underlying != address(0)) {
            require(recipient != _underlying, "recipient: underlying");
        }
    }

    /**
     * @dev Override Pausable._requireNotPaused to enforce auto-expiry.
     *      If the pause has expired, behave as if unpaused even if _paused is true.
     */
    function _requireNotPaused() internal view override {
        if (paused()) {
            require(pauseExpiry != 0 && block.timestamp >= pauseExpiry, "Pausable: paused");
        }
    }
}
