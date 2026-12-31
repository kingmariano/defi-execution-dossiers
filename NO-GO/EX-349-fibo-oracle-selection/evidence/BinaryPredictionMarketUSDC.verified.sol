// === verified src/BinaryPredictionMarketUSDC.sol ===
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IPyth, PythStructs} from "./interfaces/IPyth.sol";
import {IBinaryPredictionMarketUSDC} from "./interfaces/IBinaryPredictionMarketUSDC.sol";
import {BetInfo, CancelReason, MarketConfig, Position, Round, RoundResult, RoundStatus} from "./types/MarketTypes.sol";

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

/// @title BinaryPredictionMarketUSDC
/// @notice ERC-20 collateral (e.g. USDC) pari-mutuel binary market with Pyth ETH/USD (or any feed) resolution.
/// @dev Stakes and payouts use `collateral`. Pyth update fees are paid in native ETH by the caller (`msg.value`).
/// Tie rounds move the full pool to `treasuryAccrued` with no user claims. Cancelled rounds refund stakes.
contract BinaryPredictionMarketUSDC is
    Initializable,
    OwnableUpgradeable,
    ReentrancyGuard,
    UUPSUpgradeable,
    IBinaryPredictionMarketUSDC
{
    using SafeERC20 for IERC20;

    uint16 public constant MAX_FEE_BPS = 2000;
    uint16 public constant MAX_CLAIM_EPOCHS_PER_TX = 256;
    uint8 public constant MAX_ADVANCE_ROUNDS = 8;

    IERC20 private collateralToken;
    IPyth private pythContract;
    bytes32 private priceFeedId;
    string public name;
    string public symbol;

    MarketConfig private _config;
    uint256 public currentEpoch;
    uint256 public settlementEpoch;
    uint256 public latestCreatedEpoch;
    uint256 public treasuryAccrued;
    bool public bettingPaused;

    /// @dev Seconds before `lockAt` after which only whitelisted late bettors (`isLateBettor`) are
    /// accepted. `0` disables the window entirely (default; behaves like a normal market).
    uint64 public publicBetCutoff;
    /// @dev Per-round snapshot of `publicBetCutoff` taken at round creation so a live config change
    /// never retightens an in-flight round. Kept out of the `Round` struct to preserve its ABI.
    mapping(uint256 => uint64) public roundCutoffSnapshot;
    /// @dev Addresses permitted to bet during the late window (after the public cutoff). Set by the
    /// owner; intentionally not logged so the privileged set stays out of the event history.
    mapping(address => bool) public isLateBettor;

    bool public sessionModeEnabled;
    uint40 public sessionStartAt;
    uint40 public sessionEndAt;

    mapping(uint256 => Round) public rounds;
    mapping(uint256 => mapping(address => BetInfo)) public bets;

    error ZeroAddress();
    error InvalidFeeBps();
    error InvalidTiming();
    error InvalidMinBet();
    error InvalidAdvanceCount();
    error InvalidEpoch();
    error RoundNotOpen();
    error BettingNotStarted();
    error BettingClosed();
    error BettingPaused();
    error BelowMinBet();
    error ExceedsMaxBetPerWallet();
    error ExceedsMaxPool();
    error OppositeSideAlreadyBet();
    error NoProgress();
    error NothingToClaim();
    error AlreadyClaimed();
    error InvalidWithdraw();
    error ETHTransferFailed();
    error TooManyClaimEpochs();
    error RenounceNotAllowed();
    error SessionModeDisabled();
    error InvalidSession();
    error OutsideSession();
    error InsufficientPythFee();
    error TooEarlyToCancel();
    error InvalidOracleGrace();
    error InvalidOraclePrice();
    error OraclePriceTimestampMismatch();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address collateral_,
        address pyth_,
        bytes32 priceId_,
        address treasury_,
        address marketOwner_,
        MarketConfig memory config_,
        string memory name_,
        string memory symbol_
    ) external initializer {
        __Ownable_init(marketOwner_);

        if (collateral_ == address(0) || pyth_ == address(0)) revert ZeroAddress();
        collateralToken = IERC20(collateral_);
        pythContract = IPyth(pyth_);
        priceFeedId = priceId_;
        name = name_;
        symbol = symbol_;
        config_.treasury = treasury_;
        _validateAndSetConfig(config_);
        currentEpoch = 1;
        settlementEpoch = 1;
        latestCreatedEpoch = 1;
        _createRound(1, uint40(block.timestamp));
        for (uint8 i = 0; i < _config.advanceRoundCount; i++) {
            _appendAdvanceRound();
        }
        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
        emit MarketInitialized(
            collateral_,
            pyth_,
            priceId_,
            config_.treasury,
            marketOwner_,
            name_,
            symbol_,
            config_.roundDuration,
            config_.lockOffset,
            config_.feeBps,
            config_.minBet,
            config_.maxBetPerWalletPerRound,
            config_.maxTotalPoolPerRound,
            config_.advanceRoundCount,
            config_.oracleCancelGrace
        );
        _emitConfigUpdated();
    }

    /// @dev Accepts ETH only for Pyth fee refunds during payable transition calls.
    receive() external payable {}

    function renounceOwnership() public view override onlyOwner {
        revert RenounceNotAllowed();
    }

    function collateral() external view returns (address) {
        return address(collateralToken);
    }

    function pyth() external view returns (address) {
        return address(pythContract);
    }

    /// @notice Owner-controlled rotation of the Pyth contract address used for oracle parsing.
    /// @dev Does not change `priceId`; callers must supply updates that match `priceId`.
    function setPyth(address pyth_) external onlyOwner {
        if (pyth_ == address(0)) revert ZeroAddress();
        pythContract = IPyth(pyth_);
    }

    function priceId() external view returns (bytes32) {
        return priceFeedId;
    }

    function getBetInfo(uint256 epoch, address user) external view returns (BetInfo memory) {
        return bets[epoch][user];
    }

    function marketConfig() external view returns (MarketConfig memory) {
        return _config;
    }

    function pause() external onlyOwner {
        bettingPaused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOwner {
        bettingPaused = false;
        emit Unpaused(msg.sender);
    }

    function setSessionMode(bool enabled) external onlyOwner {
        sessionModeEnabled = enabled;
        if (!enabled) {
            sessionStartAt = 0;
            sessionEndAt = 0;
        }
    }

    function startSession(uint40 endAt) external onlyOwner {
        if (!sessionModeEnabled) revert SessionModeDisabled();
        if (endAt <= block.timestamp) revert InvalidSession();

        sessionStartAt = uint40(block.timestamp);
        sessionEndAt = endAt;
        emit SessionStarted(sessionStartAt, sessionEndAt);

        _maybeCreateFirstRoundAfterSessionStart();
    }

    function endSessionEarly() external onlyOwner {
        if (!sessionModeEnabled) revert SessionModeDisabled();
        if (sessionEndAt == 0) revert InvalidSession();

        uint40 endedAt = uint40(block.timestamp);
        if (endedAt < sessionEndAt) {
            sessionEndAt = endedAt;
        }
        emit SessionEnded(endedAt);
    }

    function isSessionActive() external view returns (bool) {
        return _isSessionActive();
    }

    function setTreasury(address treasury_) external onlyOwner {
        if (treasury_ == address(0)) revert ZeroAddress();
        _config.treasury = treasury_;
        _emitConfigUpdated();
    }

    function setFeeBps(uint16 feeBps_) external onlyOwner {
        if (feeBps_ > MAX_FEE_BPS) revert InvalidFeeBps();
        _config.feeBps = feeBps_;
        _emitConfigUpdated();
    }

    function setRoundDuration(uint64 roundDuration_) external onlyOwner {
        if (roundDuration_ == 0 || _config.lockOffset >= roundDuration_) revert InvalidTiming();
        _config.roundDuration = roundDuration_;
        _emitConfigUpdated();
    }

    function setLockOffset(uint64 lockOffset_) external onlyOwner {
        if (lockOffset_ >= _config.roundDuration) revert InvalidTiming();
        _config.lockOffset = lockOffset_;
        _emitConfigUpdated();
    }

    function setMinBet(uint256 minBet_) external onlyOwner {
        if (minBet_ == 0) revert InvalidMinBet();
        _config.minBet = minBet_;
        _emitConfigUpdated();
    }

    function setMaxBetPerWalletPerRound(uint256 maxBetPerWalletPerRound_) external onlyOwner {
        _config.maxBetPerWalletPerRound = maxBetPerWalletPerRound_;
        _emitConfigUpdated();
    }

    function setMaxTotalPoolPerRound(uint256 maxTotalPoolPerRound_) external onlyOwner {
        _config.maxTotalPoolPerRound = maxTotalPoolPerRound_;
        _emitConfigUpdated();
    }

    function setOracleCancelGrace(uint64 grace_) external onlyOwner {
        if (grace_ == 0) revert InvalidOracleGrace();
        _config.oracleCancelGrace = grace_;
        _emitConfigUpdated();
    }

    /// @notice Set the public betting cutoff (seconds before `lockAt`). `0` disables the late window.
    /// @dev Must be strictly less than the betting window (`roundDuration - lockOffset`). Applies to
    /// rounds created after this call (existing rounds keep their snapshot).
    function setPublicBetCutoff(uint64 cutoff_) external onlyOwner {
        if (cutoff_ >= _config.roundDuration - _config.lockOffset) revert InvalidTiming();
        publicBetCutoff = cutoff_;
        emit PublicBetCutoffUpdated(cutoff_);
    }

    /// @notice Allow or disallow `bettor` to bet during the late window (after the public cutoff).
    /// @dev Deliberately emits no event: the privileged set is kept out of the log history.
    function setLateBettor(address bettor, bool allowed) external onlyOwner {
        if (bettor == address(0)) revert ZeroAddress();
        isLateBettor[bettor] = allowed;
    }

    /// @notice Batch form of `setLateBettor` — set the same flag for many addresses in one tx.
    function setLateBettors(address[] calldata bettors, bool allowed) external onlyOwner {
        for (uint256 i = 0; i < bettors.length; i++) {
            if (bettors[i] == address(0)) revert ZeroAddress();
            isLateBettor[bettors[i]] = allowed;
        }
    }

    function setAdvanceRoundCount(uint8 count) external onlyOwner {
        if (count == 0 || count > MAX_ADVANCE_ROUNDS) revert InvalidAdvanceCount();
        _config.advanceRoundCount = count;

        uint256 desiredLatest = currentEpoch + uint256(count);
        while (latestCreatedEpoch < desiredLatest) {
            uint256 prevLatest = latestCreatedEpoch;
            _appendAdvanceRound();
            if (latestCreatedEpoch == prevLatest) break;
        }

        _emitConfigUpdated();
        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
    }

    function withdrawTreasury(uint256 amount) external nonReentrant onlyOwner {
        address to = _config.treasury;
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0 || amount > treasuryAccrued) revert InvalidWithdraw();
        if (amount > collateralToken.balanceOf(address(this))) revert InvalidWithdraw();
        treasuryAccrued -= amount;
        collateralToken.safeTransfer(to, amount);
        emit TreasuryWithdrawn(to, amount);
    }

    /// @notice Place an UP bet. After the public cutoff, only whitelisted late bettors are accepted.
    function betUp(uint256 epoch, uint256 amount) external nonReentrant {
        _placeBet(epoch, Position.Up, amount);
    }

    /// @notice Place a DOWN bet. After the public cutoff, only whitelisted late bettors are accepted.
    function betDown(uint256 epoch, uint256 amount) external nonReentrant {
        _placeBet(epoch, Position.Down, amount);
    }

    function claim(uint256[] calldata epochs) external nonReentrant {
        uint256 len = epochs.length;
        if (len == 0) revert NothingToClaim();
        if (len > MAX_CLAIM_EPOCHS_PER_TX) revert TooManyClaimEpochs();

        uint256 total;
        for (uint256 i = 0; i < len; i++) {
            uint256 c = _claimableAmount(msg.sender, epochs[i]);
            if (c == 0) continue;
            total += c;
            _applyClaim(msg.sender, epochs[i], c);
        }

        if (total == 0) revert NothingToClaim();
        collateralToken.safeTransfer(msg.sender, total);
    }

    function executeRoundTransition(bytes[] calldata lockUpdateData, bytes[] calldata closeUpdateData)
        external
        payable
        nonReentrant
    {
        uint256 settleEpoch = settlementEpoch;
        Round storage settleRound = rounds[settleEpoch];
        if (block.timestamp < settleRound.closeAt) revert NoProgress();
        if (settleRound.status != RoundStatus.Open && settleRound.status != RoundStatus.Locked) revert NoProgress();

        uint256 totalFeePaid;
        uint256 pool = settleRound.totalUp + settleRound.totalDown;
        if (pool == 0) {
            _cancelRound(settleEpoch, CancelReason.NoBets);
        } else if (settleRound.totalUp == 0 || settleRound.totalDown == 0) {
            _cancelRound(settleEpoch, CancelReason.OneSidedRound);
        } else {
            if (settleRound.status == RoundStatus.Open) {
                totalFeePaid += _lockRoundOracle(settleEpoch, lockUpdateData);
            }
            totalFeePaid += _settleRoundOracle(settleEpoch, closeUpdateData);
        }
        emit RoundTransitionProgress(settleEpoch, rounds[settleEpoch].status, currentEpoch);
        _refundUnusedPythFee(totalFeePaid);
    }

    function executeRoundLockAndAdvance(bytes[] calldata lockUpdateData) external payable nonReentrant {
        uint256 bettingEpoch = currentEpoch;
        Round storage bettingRound = rounds[bettingEpoch];
        if (block.timestamp < bettingRound.lockAt) revert NoProgress();

        uint256 totalFeePaid;
        if (bettingRound.status == RoundStatus.Open) {
            totalFeePaid += _lockRoundOracle(bettingEpoch, lockUpdateData);
        }

        _appendAdvanceRound();

        uint256 nextEpoch = bettingEpoch + 1;
        if (rounds[nextEpoch].status != RoundStatus.None) {
            currentEpoch = nextEpoch;
        }

        emit RoundTransitionProgress(bettingEpoch, rounds[bettingEpoch].status, currentEpoch);
        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
        _refundUnusedPythFee(totalFeePaid);
    }

    function cancelRoundByAdmin(uint256 epoch) external onlyOwner nonReentrant {
        Round storage r = rounds[epoch];
        if (r.status != RoundStatus.Open && r.status != RoundStatus.Locked) revert InvalidEpoch();
        if (block.timestamp < r.closeAt) revert TooEarlyToCancel();
        _cancelRound(epoch, CancelReason.AdminCancelled);
    }

    function cancelRoundOracleStale(uint256 epoch) external onlyOwner nonReentrant {
        Round storage r = rounds[epoch];
        if (r.status != RoundStatus.Locked) revert InvalidEpoch();
        if (block.timestamp < r.closeAt + _config.oracleCancelGrace) revert TooEarlyToCancel();
        _cancelRound(epoch, CancelReason.OracleStaleAtClose);
    }

    function getCurrentEpoch() external view returns (uint256) {
        return currentEpoch;
    }

    function getBettingEpoch() external view returns (uint256) {
        return currentEpoch;
    }

    function getSettlementEpoch() external view returns (uint256) {
        return settlementEpoch;
    }

    function getAdvanceEpoch() external view returns (uint256) {
        return latestCreatedEpoch;
    }

    function getMarketState()
        external
        view
        returns (uint256 bettingEpoch, uint256 settlementEpoch_, uint256 latestCreatedEpoch_)
    {
        return (currentEpoch, settlementEpoch, latestCreatedEpoch);
    }

    function getRound(uint256 epoch) external view returns (Round memory) {
        return rounds[epoch];
    }

    function canBet(uint256 epoch) external view returns (bool) {
        if (bettingPaused) return false;
        if (sessionModeEnabled && !_isSessionActive()) return false;
        if (epoch < currentEpoch || epoch > latestCreatedEpoch) return false;
        Round storage r = rounds[epoch];
        if (r.status != RoundStatus.Open) return false;
        if (block.timestamp < r.startAt) return false;
        if (block.timestamp >= r.lockAt) return false;
        uint64 cutoff = roundCutoffSnapshot[epoch];
        if (cutoff != 0 && block.timestamp >= uint256(r.lockAt) - uint256(cutoff)) return false;
        return true;
    }

    function claimable(address user, uint256 epoch) external view returns (uint256) {
        return _claimableAmount(user, epoch);
    }

    function previewPayout(uint256 epoch, address user) external view returns (uint256) {
        Round storage r = rounds[epoch];
        BetInfo storage b = bets[epoch][user];
        if (b.amount == 0 || b.claimed) return 0;
        if (r.status != RoundStatus.Settled) return 0;

        if (r.result == RoundResult.Tie) return 0;

        if (r.result == RoundResult.Up && b.side == Position.Up) {
            return (r.distributable * b.amount) / r.winningSideTotal;
        }
        if (r.result == RoundResult.Down && b.side == Position.Down) {
            return (r.distributable * b.amount) / r.winningSideTotal;
        }
        return 0;
    }

    function _placeBet(uint256 epoch, Position side, uint256 amount) internal {
        if (bettingPaused) revert BettingPaused();
        if (sessionModeEnabled && !_isSessionActive()) revert OutsideSession();
        if (epoch < currentEpoch || epoch > latestCreatedEpoch) revert InvalidEpoch();
        Round storage r = rounds[epoch];
        if (r.status != RoundStatus.Open) revert RoundNotOpen();
        if (block.timestamp < r.startAt) revert BettingNotStarted();
        if (block.timestamp >= r.lockAt) revert BettingClosed();
        // After the public cutoff, only whitelisted late bettors may bet. Same revert as a
        // fully-closed round, so a blocked public bet is indistinguishable from any other.
        uint64 cutoff = roundCutoffSnapshot[epoch];
        if (cutoff != 0 && block.timestamp >= uint256(r.lockAt) - uint256(cutoff) && !isLateBettor[msg.sender]) {
            revert BettingClosed();
        }
        if (amount == 0) revert BelowMinBet();
        if (amount < r.minBetSnapshot) revert BelowMinBet();

        BetInfo storage b = bets[epoch][msg.sender];
        if (b.side != Position.None && b.side != side) revert OppositeSideAlreadyBet();

        uint256 newAmount = b.amount + amount;
        if (r.maxBetPerWalletSnapshot != 0 && newAmount > r.maxBetPerWalletSnapshot) {
            revert ExceedsMaxBetPerWallet();
        }
        if (r.maxTotalPoolSnapshot != 0 && r.totalPool + amount > r.maxTotalPoolSnapshot) {
            revert ExceedsMaxPool();
        }

        if (b.side == Position.None) {
            b.side = side;
        }
        b.amount = newAmount;

        if (side == Position.Up) {
            r.totalUp += amount;
        } else {
            r.totalDown += amount;
        }
        r.totalPool += amount;

        collateralToken.safeTransferFrom(msg.sender, address(this), amount);

        emit BetPlaced(epoch, msg.sender, side, amount);
    }

    function _applyClaim(address user, uint256 epoch, uint256 expectedAmount) internal {
        Round storage r = rounds[epoch];
        BetInfo storage b = bets[epoch][user];

        if (b.amount == 0) revert NothingToClaim();
        if (b.claimed) revert AlreadyClaimed();

        if (r.status == RoundStatus.Cancelled) {
            if (expectedAmount != b.amount) revert NothingToClaim();
            b.claimed = true;
            emit Refunded(epoch, user, expectedAmount);
            return;
        }

        if (r.status != RoundStatus.Settled) revert NothingToClaim();
        if (r.result == RoundResult.Tie) revert NothingToClaim();

        bool winner;
        if (r.result == RoundResult.Up && b.side == Position.Up) winner = true;
        if (r.result == RoundResult.Down && b.side == Position.Down) winner = true;
        if (!winner) revert NothingToClaim();

        uint256 payout = (r.distributable * b.amount) / r.winningSideTotal;
        if (payout == 0) revert NothingToClaim();
        if (payout != expectedAmount) revert NothingToClaim();

        b.claimed = true;
        r.paidOutSum += payout;
        r.claimedWinningStake += b.amount;

        if (r.claimedWinningStake == r.winningSideTotal) {
            uint256 dust = r.distributable - r.paidOutSum;
            if (dust != 0) {
                treasuryAccrued += dust;
            }
        }

        emit Claimed(epoch, user, payout);
    }

    function _claimableAmount(address user, uint256 epoch) internal view returns (uint256) {
        Round storage r = rounds[epoch];
        BetInfo storage b = bets[epoch][user];
        if (b.amount == 0 || b.claimed) return 0;

        if (r.status == RoundStatus.Cancelled) {
            return b.amount;
        }
        if (r.status != RoundStatus.Settled) return 0;
        if (r.result == RoundResult.Tie) return 0;

        if (r.result == RoundResult.Up && b.side == Position.Up) {
            return (r.distributable * b.amount) / r.winningSideTotal;
        }
        if (r.result == RoundResult.Down && b.side == Position.Down) {
            return (r.distributable * b.amount) / r.winningSideTotal;
        }
        return 0;
    }

    function _isSessionActive() internal view returns (bool) {
        if (!sessionModeEnabled) return false;
        return block.timestamp >= uint256(sessionStartAt) && block.timestamp < uint256(sessionEndAt);
    }

    function _sessionAllowsNewRound(uint40 nextStartAt) internal view returns (bool) {
        if (!sessionModeEnabled) return true;
        if (!_isSessionActive()) return false;
        return uint256(nextStartAt) + uint256(_config.roundDuration) <= uint256(sessionEndAt);
    }

    function _maybeCreateFirstRoundAfterSessionStart() internal {
        if (currentEpoch != latestCreatedEpoch) return;
        Round storage cur = rounds[currentEpoch];
        if (cur.status == RoundStatus.Open || cur.status == RoundStatus.Locked) return;

        uint40 nextStart = uint40(block.timestamp);
        if (!_sessionAllowsNewRound(nextStart)) return;

        uint256 newEpoch = latestCreatedEpoch + 1;
        _createRound(newEpoch, nextStart);
        currentEpoch = newEpoch;
        latestCreatedEpoch = newEpoch;

        for (uint8 i = 0; i < _config.advanceRoundCount; i++) {
            _appendAdvanceRound();
        }

        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
        emit RoundTransitionProgress(currentEpoch, rounds[currentEpoch].status, currentEpoch);
    }

    function _appendAdvanceRound() internal {
        uint40 chainedStart = rounds[latestCreatedEpoch].lockAt;
        uint40 nowTs = uint40(block.timestamp);
        uint40 startAt = chainedStart >= nowTs ? chainedStart : nowTs;
        if (!_sessionAllowsNewRound(startAt)) return;
        uint256 newEpoch = latestCreatedEpoch + 1;
        _createRound(newEpoch, startAt);
        latestCreatedEpoch = newEpoch;
    }

    function _createRound(uint256 epoch, uint40 startAt) internal {
        Round storage r = rounds[epoch];
        if (r.status != RoundStatus.None) revert InvalidEpoch();

        uint40 lockAt = startAt + uint40(_config.roundDuration) - uint40(_config.lockOffset);
        uint40 closeAt = startAt + uint40(_config.roundDuration);

        r.epoch = epoch;
        r.startAt = startAt;
        r.lockAt = lockAt;
        r.closeAt = closeAt;
        r.feeBpsSnapshot = _config.feeBps;
        r.minBetSnapshot = _config.minBet;
        r.maxBetPerWalletSnapshot = _config.maxBetPerWalletPerRound;
        r.maxTotalPoolSnapshot = _config.maxTotalPoolPerRound;
        r.status = RoundStatus.Open;
        roundCutoffSnapshot[epoch] = publicBetCutoff;

        emit RoundCreated(
            epoch,
            startAt,
            lockAt,
            closeAt,
            r.feeBpsSnapshot,
            r.minBetSnapshot,
            r.maxBetPerWalletSnapshot,
            r.maxTotalPoolSnapshot
        );
    }

    function _lockRoundOracle(uint256 epoch, bytes[] calldata updateData) internal returns (uint256 feePaid) {
        Round storage r = rounds[epoch];
        uint256 pool = r.totalUp + r.totalDown;
        if (pool == 0) {
            _cancelRound(epoch, CancelReason.NoBets);
            return 0;
        }

        uint256 price;
        (price, feePaid) = _parsePriceAt(updateData, uint64(r.lockAt));
        r.lockPrice = price;
        r.status = RoundStatus.Locked;
        emit RoundLocked(epoch, price, r.lockAt);
    }

    function _settleRoundOracle(uint256 epoch, bytes[] calldata updateData) internal returns (uint256 feePaid) {
        Round storage r = rounds[epoch];
        if (r.status == RoundStatus.Cancelled) return 0;
        uint256 pool = r.totalUp + r.totalDown;
        uint256 closePrice;
        (closePrice, feePaid) = _parsePriceAt(updateData, uint64(r.closeAt));
        r.closePrice = closePrice;
        r.totalPool = pool;

        if (closePrice > r.lockPrice) {
            _finalizeWin(epoch, r, RoundResult.Up);
        } else if (closePrice < r.lockPrice) {
            _finalizeWin(epoch, r, RoundResult.Down);
        } else {
            r.result = RoundResult.Tie;
            r.status = RoundStatus.Settled;
            r.feeAmount = 0;
            treasuryAccrued += pool;
            settlementEpoch = epoch + 1;
            emit RoundSettled(epoch, RoundResult.Tie, closePrice, 0, r.closeAt);
            emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
        }
    }

    function _finalizeWin(uint256 epoch, Round storage r, RoundResult winner) internal {
        uint256 fee = (r.totalPool * uint256(r.feeBpsSnapshot)) / 10_000;
        uint256 distributable = r.totalPool - fee;
        uint256 winningTotal = winner == RoundResult.Up ? r.totalUp : r.totalDown;

        r.feeAmount = fee;
        r.distributable = distributable;
        r.winningSideTotal = winningTotal;
        r.result = winner;
        r.status = RoundStatus.Settled;
        treasuryAccrued += fee;
        settlementEpoch = epoch + 1;
        emit RoundSettled(epoch, winner, r.closePrice, fee, r.closeAt);
        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
    }

    function _cancelRound(uint256 epoch, CancelReason reason) internal {
        Round storage r = rounds[epoch];
        r.status = RoundStatus.Cancelled;
        r.cancelReason = reason;
        r.result = RoundResult.None;
        r.feeAmount = 0;
        settlementEpoch = epoch + 1;
        emit RoundCancelled(epoch, reason);
        emit EpochPointersUpdated(currentEpoch, settlementEpoch, latestCreatedEpoch);
    }

    function _parsePriceAt(bytes[] calldata updateData, uint64 targetAt)
        internal
        returns (uint256 price, uint256 feePaid)
    {
        feePaid = pythContract.getUpdateFee(updateData);
        if (address(this).balance < feePaid) revert InsufficientPythFee();
        bytes32[] memory ids = new bytes32[](1);
        ids[0] = priceFeedId;

        PythStructs.PriceFeed[] memory feeds =
            pythContract.parsePriceFeedUpdates{value: feePaid}(updateData, ids, targetAt, targetAt);
        PythStructs.Price memory p = feeds[0].price;
        if (p.price <= 0) revert InvalidOraclePrice();
        if (uint64(p.publishTime) != targetAt) revert OraclePriceTimestampMismatch();
        price = uint256(uint64(p.price));
    }

    function _refundUnusedPythFee(uint256 totalFeePaid) internal {
        if (msg.value < totalFeePaid) revert InsufficientPythFee();
        uint256 refund = msg.value - totalFeePaid;
        if (refund != 0) {
            _sendEth(msg.sender, refund);
        }
    }

    function _emitConfigUpdated() internal {
        emit ConfigUpdated(
            _config.roundDuration,
            _config.lockOffset,
            _config.feeBps,
            _config.minBet,
            _config.treasury,
            _config.maxBetPerWalletPerRound,
            _config.maxTotalPoolPerRound,
            _config.advanceRoundCount,
            _config.oracleCancelGrace
        );
    }

    function _validateAndSetConfig(MarketConfig memory cfg) internal {
        if (cfg.treasury == address(0)) revert ZeroAddress();
        if (cfg.feeBps > MAX_FEE_BPS) revert InvalidFeeBps();
        if (cfg.roundDuration == 0 || cfg.lockOffset >= cfg.roundDuration) revert InvalidTiming();
        if (cfg.minBet == 0) revert InvalidMinBet();
        if (cfg.advanceRoundCount == 0 || cfg.advanceRoundCount > MAX_ADVANCE_ROUNDS) revert InvalidAdvanceCount();
        if (cfg.oracleCancelGrace == 0) revert InvalidOracleGrace();
        _config = cfg;
    }

    function _sendEth(address to, uint256 amount) internal {
        (bool success,) = to.call{value: amount}("");
        if (!success) revert ETHTransferFailed();
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}
}

// === verified src/types/MarketTypes.sol ===
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

enum Position {
    None,
    Up,
    Down
}

enum RoundStatus {
    None,
    Open,
    Locked,
    Settled,
    Cancelled
}

enum RoundResult {
    None,
    Up,
    Down,
    Tie
}

enum CancelReason {
    None,
    NoBets,
    OneSidedRound,
    AdminCancelled,
    OracleInvalidAtLock,
    OracleStaleAtLock,
    OracleInvalidAtClose,
    OracleStaleAtClose
}

struct MarketConfig {
    uint64 roundDuration;
    uint64 lockOffset;
    uint16 feeBps;
    uint256 minBet;
    address treasury;
    uint256 maxBetPerWalletPerRound;
    uint256 maxTotalPoolPerRound;
    /// @dev Number of pre-created advance rounds queued ahead of the currently bettable round.
    /// Must be in `[1, MAX_ADVANCE_ROUNDS]`. Determines the total live-round queue size = 1 + advanceRoundCount.
    uint8 advanceRoundCount;
    /// @dev Seconds after `closeAt` before the owner may cancel a stuck `Locked` round (`cancelRoundOracleStale`).
    uint64 oracleCancelGrace;
}

struct Round {
    uint256 epoch;
    uint40 startAt;
    uint40 lockAt;
    uint40 closeAt;
    uint256 lockPrice;
    uint256 closePrice;
    uint256 totalUp;
    uint256 totalDown;
    uint256 totalPool;
    uint256 feeAmount;
    uint16 feeBpsSnapshot;
    uint256 minBetSnapshot;
    uint256 maxBetPerWalletSnapshot;
    uint256 maxTotalPoolSnapshot;
    RoundStatus status;
    RoundResult result;
    CancelReason cancelReason;
    uint256 distributable;
    uint256 winningSideTotal;
    uint256 paidOutSum;
    uint256 claimedWinningStake;
}

struct BetInfo {
    Position side;
    uint256 amount;
    bool claimed;
}

// === verified src/interfaces/IPyth.sol ===
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library PythStructs {
    struct Price {
        int64 price;
        uint64 conf;
        int32 expo;
        uint256 publishTime;
    }

    struct PriceFeed {
        bytes32 id;
        Price price;
        Price emaPrice;
    }
}

interface IPyth {
    function getUpdateFee(bytes[] calldata updateData) external view returns (uint256 feeAmount);

    function parsePriceFeedUpdates(
        bytes[] calldata updateData,
        bytes32[] calldata priceIds,
        uint64 minPublishTime,
        uint64 maxPublishTime
    ) external payable returns (PythStructs.PriceFeed[] memory priceFeeds);
}
