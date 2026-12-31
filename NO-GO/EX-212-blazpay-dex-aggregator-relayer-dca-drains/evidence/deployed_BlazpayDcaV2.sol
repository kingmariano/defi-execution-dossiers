// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Types.sol";

interface IWETH {
    function deposit() external payable;
    function withdraw(uint256 amount) external;
}

/// @title Blazpay DCA — V2 implementation (UUPS upgrade of DCAInvestment)
/// @notice Upgrade goals:
///   1. Credit users the ACTUAL swap output (balance delta), not the
///      executor-supplied `returnTokenValue`. The old implementation credited
///      whatever the executor claimed, which stranded funds when the value was
///      too low and over-credited (making claims insolvent) when too high.
///      `returnTokenValue` is now enforced as a minimum-output floor only.
///   2. Auto-claim: users prepay a small ETH escrow per position; the
///      executor pushes proceeds straight to their wallet each cycle (or at
///      completion) and deducts a flat per-claim fee — the platform's margin
///      over the gas it spends.
///   3. Fix V1 bugs: cancelling an ETH-target position with a claimable
///      balance reverted (IERC20 call on address(0)); `.transfer`'s 2300 gas
///      stipend broke smart-contract wallets; `executor` existed but nothing
///      used it (everything was onlyOwner).
/// @dev STORAGE LAYOUT: slots 0-7 replicate V1 exactly. New variables are
///      appended only. Never reorder.
contract DCAInvestmentV2 is
    Initializable,
    OwnableUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    // ───────────────────────── V1 storage (do not touch) ─────────────────────
    address public executor;
    uint256 public feeAutoBuy;
    uint256 public feeDepositOnly;
    address public wEthAddress;

    mapping(address => mapping(uint256 => Investment)) public userPosition;
    mapping(address => mapping(uint256 => uint256))
        public userWithdrawablePerPosition;
    mapping(address => mapping(uint256 => uint256))
        public userClaimedAmountPerPosition;
    mapping(address => uint256) public higestPosition;

    // ───────────────────────── V2 storage (append only) ──────────────────────
    /// @notice Prepaid auto-claim gas escrow (wei) per user position.
    mapping(address => mapping(uint256 => uint256)) public autoClaimPrepaid;
    /// @notice Flat fee (wei) deducted from the escrow per executed auto-claim.
    ///         Owner-tuned to ~3x the executor's real gas cost.
    uint256 public autoClaimFeePerClaim;
    /// @notice Accumulated auto-claim fees, withdrawable by the owner.
    uint256 public platformEarnings;

    // ───────────────────────── V2 events / errors ─────────────────────────────
    event AutoClaimEnabled(
        address indexed user,
        uint256 indexed positionId,
        uint256 prepaid
    );
    event AutoClaimDisabled(
        address indexed user,
        uint256 indexed positionId,
        uint256 refunded
    );
    event AutoClaimed(
        address indexed user,
        uint256 indexed positionId,
        uint256 amount,
        uint256 fee
    );
    event AutoClaimFeeUpdated(uint256 fee);
    event EarningsWithdrawn(address indexed owner, uint256 amount);

    error OutputBelowMinimum(uint256 actual, uint256 minimum);
    error NotAuthorized(address caller);
    error NothingToClaim(address user, uint256 positionId);
    error PrepaidExhausted(address user, uint256 positionId);

    modifier onlyOwnerOrExecutor() {
        if (msg.sender != owner() && msg.sender != executor)
            revert NotAuthorized(msg.sender);
        _;
    }

    /// @dev Lock the implementation so it can never be initialized directly.
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address initialOwner,
        address _executor,
        address _wEth
    ) public initializer {
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();
        __Pausable_init();
        executor = _executor;
        feeAutoBuy = 0;
        feeDepositOnly = 0;
        wEthAddress = _wEth;
    }

    receive() external payable {}

    // ───────────────────────── position creation (V1-compatible ABI) ─────────
    /// @notice Any `msg.value` beyond the required deposit is escrowed for
    ///         auto-claim in the SAME transaction — no second signature. For
    ///         ERC20-funded positions the whole msg.value is escrow; for
    ///         ETH-funded ones it's the excess over amount+fee.
    function CreatePositionAutoBuy(
        PositionArgs memory position
    ) external payable whenNotPaused {
        if (position.amount == 0) revert InvalidAmount(position.amount);
        if (position.frequency == 0) revert InvalidAmount(position.frequency);

        uint256 requiredValue = 0;
        if (position.fromToken != address(0)) {
            IERC20(position.fromToken).transferFrom(
                msg.sender,
                address(this),
                position.amount + (feeAutoBuy * position.amount) / 100
            );
        } else {
            requiredValue =
                position.amount +
                (feeAutoBuy * position.amount) /
                100;
            if (msg.value < requiredValue) revert LowValue(msg.value);
            // V1 wrapped the ENTIRE msg.value (swallowing overpayment); only
            // the deposit is wrapped now — the excess becomes escrow below.
            IWETH(wEthAddress).deposit{value: requiredValue}();
        }

        savePosition(position, TypeOfInvestment.AutoBuy);
        uint256 positionId = higestPosition[msg.sender];

        uint256 escrow = msg.value - requiredValue;
        if (escrow > 0) {
            autoClaimPrepaid[msg.sender][positionId] += escrow;
            emit AutoClaimEnabled(msg.sender, positionId, escrow);
        }

        emit PositionCreated(
            msg.sender,
            positionId,
            position.amount,
            position.fromToken,
            position.toToken
        );
    }

    function CreatePositionDepositOnly(
        PositionArgs memory position
    ) external whenNotPaused {
        if (position.amount == 0) revert InvalidAmount(position.amount);
        if (position.frequency == 0) revert InvalidAmount(position.frequency);
        if (position.fromToken == address(0))
            revert InvalidFromToken(position.fromToken);

        uint256 allowance = IERC20(position.fromToken).allowance(
            msg.sender,
            address(this)
        );
        if (position.amount + feeDepositOnly > allowance)
            revert LowAllowance(position.fromToken, msg.sender);

        savePosition(position, TypeOfInvestment.DepositOnly);
        emit PositionCreated(
            msg.sender,
            higestPosition[msg.sender],
            position.amount,
            position.fromToken,
            position.toToken
        );
    }

    function removePosition(uint256 positionId) external nonReentrant {
        Investment memory investment = userPosition[msg.sender][positionId];
        if (
            investment.fromToken == address(0) &&
            investment.toToken == address(0)
        ) revert PositionNotFound(positionId);
        if (investment.status != PositionStatus.PENDING)
            revert AlreadyHandled(msg.sender, positionId);

        uint256 withdrawable = userWithdrawablePerPosition[msg.sender][
            positionId
        ];
        userPosition[msg.sender][positionId].status = PositionStatus.CANCELLED;

        if (withdrawable > 0) {
            userWithdrawablePerPosition[msg.sender][positionId] = 0;
            userClaimedAmountPerPosition[msg.sender][positionId] += withdrawable;
            // V1 bug fix: honours native-ETH target tokens (was IERC20(0)).
            _payout(investment.toToken, msg.sender, withdrawable);
        }

        uint256 returnAmount = (investment.amount *
            (investment.frequency - investment.processed)) /
            investment.frequency;
        if (returnAmount > 0) {
            if (investment.fromToken == address(0)) {
                IWETH(wEthAddress).withdraw(returnAmount);
                _payout(address(0), msg.sender, returnAmount);
            } else {
                IERC20(investment.fromToken).transfer(msg.sender, returnAmount);
            }
        }

        _refundPrepaid(msg.sender, positionId);
    }

    // ───────────────────────── execution ─────────────────────────────────────
    function batchExecuteDeposit(
        WithdrawParams[] memory withdrawParams
    ) external onlyOwnerOrExecutor nonReentrant whenNotPaused {
        for (uint256 i = 0; i < withdrawParams.length; i++) {
            Investment memory position = userPosition[withdrawParams[i].user][
                withdrawParams[i].positionId
            ];
            if (position.status == PositionStatus.PENDING) {
                if (position.depositType == TypeOfInvestment.DepositOnly)
                    executeDepositOnly(withdrawParams[i], position);
                else executeAutoBuy(withdrawParams[i], position);
                emit DCACycleComplete(
                    withdrawParams[i].user,
                    withdrawParams[i].positionId,
                    position.processed + 1
                );
            }
        }
    }

    function executeDepositOnly(
        WithdrawParams memory withdrawParams,
        Investment memory position
    ) private {
        IERC20(position.fromToken).transferFrom(
            withdrawParams.user,
            address(this),
            (position.amount / position.frequency)
        );
        uint256 baseAmount = position.amount / position.frequency;
        uint256 interest = (baseAmount * position.interestRate) / 100;
        updateUserPosition(
            withdrawParams.user,
            withdrawParams.positionId,
            baseAmount + interest,
            position.interestRate
        );
    }

    /// @dev V2: credits the MEASURED output of the swap. `returnTokenValue`
    ///      acts purely as the minimum-output floor (slippage protection).
    function executeAutoBuy(
        WithdrawParams memory withdrawParams,
        Investment memory position
    ) private {
        uint256 balanceBefore = _selfBalance(position.toToken);
        executeMetaTransactionSwap(withdrawParams, position);
        uint256 received = _selfBalance(position.toToken) - balanceBefore;

        if (received < withdrawParams.returnTokenValue)
            revert OutputBelowMinimum(
                received,
                withdrawParams.returnTokenValue
            );

        updateUserPosition(
            withdrawParams.user,
            withdrawParams.positionId,
            received,
            position.interestRate
        );
    }

    // ───────────────────────── claims ─────────────────────────────────────────
    function withdrawWithPositionId(
        uint256 positionId,
        uint256 amount
    ) public nonReentrant whenNotPaused {
        if (higestPosition[msg.sender] < positionId)
            revert PositionNotFound(positionId);

        Investment memory investment = userPosition[msg.sender][positionId];

        if (userWithdrawablePerPosition[msg.sender][positionId] == amount)
            userPosition[msg.sender][positionId].status = PositionStatus
                .CLAIMED;

        userClaimedAmountPerPosition[msg.sender][positionId] += amount;
        userWithdrawablePerPosition[msg.sender][positionId] -= amount;

        address token = investment.depositType == TypeOfInvestment.DepositOnly
            ? investment.fromToken
            : investment.toToken;

        _payout(token, msg.sender, amount);

        if (
            userPosition[msg.sender][positionId].status ==
            PositionStatus.CLAIMED
        ) _refundPrepaid(msg.sender, positionId);

        emit Withdrawal(msg.sender, token, amount, positionId);
    }

    function withdrawExactAmount(uint256 amount) external whenNotPaused {
        PoolAmount[] memory pools = getPositionsAndAmount(msg.sender, amount);
        for (uint256 i = 0; i < pools.length; i++) {
            withdrawWithPositionId(pools[i].positionId, pools[i].amount);
        }
    }

    // ───────────────────────── auto-claim (V2) ────────────────────────────────
    /// @notice Opt a position into auto-claim by escrowing ETH for executor
    ///         gas + fee. The frontend prices this at ~3x expected gas per
    ///         remaining cycle. Top up any time; withdraw the rest any time.
    function enableAutoClaim(uint256 positionId) external payable whenNotPaused {
        if (higestPosition[msg.sender] < positionId)
            revert PositionNotFound(positionId);
        if (msg.value == 0) revert LowValue(0);
        autoClaimPrepaid[msg.sender][positionId] += msg.value;
        emit AutoClaimEnabled(
            msg.sender,
            positionId,
            autoClaimPrepaid[msg.sender][positionId]
        );
    }

    /// @notice Opt out and reclaim the remaining escrow.
    function disableAutoClaim(uint256 positionId) external nonReentrant {
        uint256 refunded = _refundPrepaid(msg.sender, positionId);
        emit AutoClaimDisabled(msg.sender, positionId, refunded);
    }

    /// @notice Executor pushes a position's entire claimable balance straight
    ///         to the user's wallet, deducting the flat per-claim fee from the
    ///         user's escrow. Reverts if the escrow can't cover the fee.
    function autoClaimFor(
        address user,
        uint256 positionId
    ) external onlyOwnerOrExecutor nonReentrant whenNotPaused {
        uint256 amount = userWithdrawablePerPosition[user][positionId];
        if (amount == 0) revert NothingToClaim(user, positionId);

        uint256 fee = autoClaimFeePerClaim;
        uint256 prepaid = autoClaimPrepaid[user][positionId];
        if (prepaid < fee) revert PrepaidExhausted(user, positionId);

        autoClaimPrepaid[user][positionId] = prepaid - fee;
        platformEarnings += fee;

        Investment memory investment = userPosition[user][positionId];
        userClaimedAmountPerPosition[user][positionId] += amount;
        userWithdrawablePerPosition[user][positionId] = 0;

        bool completed = investment.processed >= investment.frequency;
        if (completed)
            userPosition[user][positionId].status = PositionStatus.CLAIMED;

        address token = investment.depositType == TypeOfInvestment.DepositOnly
            ? investment.fromToken
            : investment.toToken;
        _payout(token, user, amount);

        if (completed) _refundPrepaidTo(user, positionId);

        emit AutoClaimed(user, positionId, amount, fee);
    }

    // ───────────────────────── views / internals ─────────────────────────────
    function getPositionsAndAmount(
        address user,
        uint256 amount
    ) public view returns (PoolAmount[] memory) {
        uint256 userHighest = higestPosition[user];
        uint256 totalAvailable = 0;
        PoolAmount[] memory tempPool = new PoolAmount[](userHighest);
        uint256 tempIndex = 0;

        for (uint256 i = 1; i <= userHighest; i++) {
            uint256 available = userWithdrawablePerPosition[user][i];
            if (available > 0) {
                if (totalAvailable + available <= amount) {
                    tempPool[tempIndex] = PoolAmount({
                        positionId: i,
                        amount: available
                    });
                    unchecked {
                        totalAvailable += available;
                    }
                    tempIndex++;
                    if (totalAvailable == amount) break;
                } else {
                    tempPool[tempIndex] = PoolAmount({
                        positionId: i,
                        amount: amount - totalAvailable
                    });
                    tempIndex++;
                    break;
                }
            }
        }
        PoolAmount[] memory poolAvailable = new PoolAmount[](tempIndex);
        for (uint256 j = 0; j < tempIndex; j++) {
            poolAvailable[j] = tempPool[j];
        }
        return poolAvailable;
    }

    function updateUserPosition(
        address user,
        uint256 positionId,
        uint256 amount,
        uint256 interestRate
    ) private {
        userWithdrawablePerPosition[user][positionId] += amount;
        userPosition[user][positionId].interestRate = interestRate;
        if (
            userPosition[user][positionId].frequency ==
            userPosition[user][positionId].processed + 1
        ) userPosition[user][positionId].status = PositionStatus.SUCCESS;
        userPosition[user][positionId].processed++;
    }

    function savePosition(
        PositionArgs memory position,
        TypeOfInvestment typeOfInvestment
    ) private {
        higestPosition[msg.sender] += 1;
        userPosition[msg.sender][higestPosition[msg.sender]] = Investment({
            amount: position.amount,
            interestRate: 0,
            depositTime: block.timestamp,
            interval: position.interval,
            fromToken: position.fromToken,
            toToken: position.toToken,
            status: PositionStatus.PENDING,
            depositType: typeOfInvestment,
            frequency: position.frequency,
            processed: 0
        });
    }

    function executeMetaTransactionSwap(
        WithdrawParams memory withdrawParams,
        Investment memory position
    ) private {
        uint256 amount = (position.amount / position.frequency);
        IERC20(withdrawParams.fromToken).approve(
            withdrawParams.spender,
            amount
        );
        (bool success, bytes memory returnData) = withdrawParams
            .targetContract
            .call(withdrawParams.data);
        if (!success) {
            if (returnData.length > 0) {
                assembly {
                    let returnData_size := mload(returnData)
                    revert(add(32, returnData), returnData_size)
                }
            } else {
                revert("Transaction execution failed");
            }
        }
        emit MetaTransactionExecuted(
            withdrawParams.user,
            withdrawParams.targetContract,
            withdrawParams.data,
            amount
        );
    }

    function getInvestments(
        address user
    ) external view returns (Investment[] memory) {
        Investment[] memory positions = new Investment[](higestPosition[user]);
        for (uint32 i = 0; i < higestPosition[user]; i++) {
            positions[i] = userPosition[user][i + 1];
        }
        return positions;
    }

    function _selfBalance(address token) private view returns (uint256) {
        return
            token == address(0)
                ? address(this).balance
                : IERC20(token).balanceOf(address(this));
    }

    /// @dev call-based payout: works for native ETH and for smart-contract
    ///      wallets (V1's `.transfer` 2300-gas stipend did not).
    function _payout(address token, address to, uint256 amount) private {
        if (token == address(0)) {
            (bool ok, ) = payable(to).call{value: amount}("");
            require(ok, "ETH payout failed");
        } else {
            IERC20(token).transfer(to, amount);
        }
    }

    function _refundPrepaid(
        address user,
        uint256 positionId
    ) private returns (uint256 bal) {
        bal = autoClaimPrepaid[user][positionId];
        if (bal > 0) {
            autoClaimPrepaid[user][positionId] = 0;
            (bool ok, ) = payable(user).call{value: bal}("");
            require(ok, "refund failed");
        }
    }

    function _refundPrepaidTo(address user, uint256 positionId) private {
        _refundPrepaid(user, positionId);
    }

    // ───────────────────────── owner ops ──────────────────────────────────────
    function withdrawEarnings() external onlyOwner nonReentrant {
        uint256 amount = platformEarnings;
        platformEarnings = 0;
        (bool ok, ) = payable(msg.sender).call{value: amount}("");
        require(ok, "withdraw failed");
        emit EarningsWithdrawn(msg.sender, amount);
    }

    function setAutoClaimFee(uint256 fee) external onlyOwner {
        autoClaimFeePerClaim = fee;
        emit AutoClaimFeeUpdated(fee);
    }

    function withdrawEth(uint256 amount) external onlyOwner nonReentrant {
        require(address(this).balance >= amount, "Insufficient balance");
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Withdrawal failed");
        emit WithdrawEth(msg.sender, amount);
    }

    function withdrawToken(
        address token,
        uint256 amount
    ) external onlyOwner nonReentrant {
        uint256 balance = IERC20(token).balanceOf(address(this));
        require(balance >= amount, "Insufficient balance");
        IERC20(token).transfer(msg.sender, amount);
        emit WithdrawTokens(msg.sender, token, amount);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function setExecutor(address _executor) external onlyOwner {
        require(_executor != address(0), "Blazpay DCA: Invalid executor");
        executor = _executor;
        emit NewExecutor(_executor);
    }

    function setFee(
        uint256 _feeAutoBuy,
        uint256 _feeDepositOnly
    ) external onlyOwner {
        feeAutoBuy = _feeAutoBuy;
        feeDepositOnly = _feeDepositOnly;
        emit FeeUpdated(_feeAutoBuy, _feeDepositOnly);
    }

    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyOwner {}
}
