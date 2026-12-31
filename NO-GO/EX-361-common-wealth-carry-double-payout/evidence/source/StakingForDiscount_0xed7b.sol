// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.18;

import {IStakingForDiscount} from "./interfaces/IStakingForDiscount.sol";
import {EnumerableSetUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/structs/EnumerableSetUpgradeable.sol";
import {EnumerableMapUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/structs/EnumerableMapUpgradeable.sol";
import {IInvestmentNFT} from "./interfaces/IInvestmentNFT.sol";
import {IInvestmentFund} from "./interfaces/IInvestmentFund.sol";
import {IUniswapWlthPrice} from "./interfaces/IUniswapWlthPrice.sol";
import {BASIS_POINT_DIVISOR, EXTRA_EIGHTEEN_ZEROS, TRANSACTION_FEE} from "./libraries/Constants.sol";
import {MathUpgradeable as Math} from "@openzeppelin/contracts-upgradeable/utils/math/MathUpgradeable.sol";
import {IERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/IERC20Upgradeable.sol";
import {SafeERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/utils/SafeERC20Upgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

error StakingForDiscount__DurationCoeffecientsSetError();
error StakingForDiscount__DurationsAndCoefficientsLengthNotMatch();
error StakingForDiscount__FundNotRegistered(address fund);
error StakingForDiscount__ZeroAmount();
error StakingForDiscount__InvalidStakingDuration(uint256 duration);
error StakingForDiscount__ZeroAddress();
error StakingForDiscount__StakingNotExists();
error StakingForDiscount__StakingAlreadyExists();
error StakingForDiscount__LessOrEqualThanPreviousStake();
error StakingForDiscount__MoreOrEquelThenPreviousStake();
error StakingForDiscount__DurationTooShort();
error StakingForDiscount__AmountExceedsMaxiumAmount();
error StakingForDiscount__InvestmentFundAlreadyRegistered(address fund);
error StakingForDiscount__NoOvestakedTokens();
error StakingForDiscount__WalletsAndPositionsLengthNotMatch();
error StakingForDiscount__TheSameDuration();
error StakingForDiscount__StakingEnded();
error StakingForDiscount__NoInvestment();
error StakingForDiscount__MaximumDiscountAlreadyReached();
error StakingForDiscount__Paused();
error StakingForDiscount__NothingToUnstake();

contract StakingForDiscount is IStakingForDiscount, OwnableUpgradeable {
    using EnumerableSetUpgradeable for EnumerableSetUpgradeable.AddressSet;
    using EnumerableMapUpgradeable for EnumerableMapUpgradeable.UintToUintMap;
    using SafeERC20Upgradeable for IERC20Upgradeable;

    /**
     * @notice Maximum discount value in basis points
     */
    uint256 private constant MAX_DISCOUNT = 2000;

    /**
     * @notice One WLTH token
     */
    uint256 private constant ONE_WLTH = 1e18;

    /**
     * @notice One month in seconds
     */
    uint256 private constant MONTH = 30 days;

    /**
     * @notice Minimum staking duration
     */
    uint256 private constant MIN_STAKING_DURATION = 6 * MONTH;

    /**
     * @notice Discount from the active stake vests linearly from stake start until stake end.
     * For stakes that started on or before this timestamp, accrual is evaluated no later than this time
     * (after this time on-chain, their discount stays as it was at cutoff). Stakes starting after this
     * time accrue on the normal block timeline.
     * @dev 1770922800 = 2026-02-12 19:00:00 UTC. Change if your policy uses another timezone.
     */
    uint256 public constant DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP = 1770922800;

    /// @dev Kept for ABI compatibility; early unstaking penalties are disabled.
    uint256 public constant MAX_UNSTAKING_PENALTY = 0;

    /**
     * @notice Amount after fee in basis points
     */
    uint256 public constant REST_AFTER_FEE = 9900;

    /**
     * @notice WLTH token
     */
    IERC20Upgradeable private s_wlth;

    /**
     * @notice Uniswap WLTH price oracle
     */
    IUniswapWlthPrice private s_uniswapWlthPriceOracle;

    /**
     * @notice Secondary sales wallet
     */
    address private s_secondarySalesWallet;

    /**
     * @notice Registered funds
     */
    EnumerableSetUpgradeable.AddressSet private s_registeredFunds;

    /**
     * @notice Duration coefficients mapping
     */
    EnumerableMapUpgradeable.UintToUintMap private s_durationCoefficients;

    /**
     * @notice Wallets which have staked
     */
    EnumerableSetUpgradeable.AddressSet private s_stakingAccounts;

    /**
     * @notice User staking position
     */
    mapping(address => mapping(address => StakingPosition)) private s_stakes;

    /**
     * @notice Previous stakes
     */
    mapping(address => mapping(address => PreviousStake[])) private s_previousStakes;

    /**
     * @notice Paused flag
     */
    bool private s_paused;

    /**
     * @notice Emitted when the contract is paused
     */
    event Paused(address account);

    /**
     * @notice Emitted when the contract is unpaused
     */
    event Unpaused(address account);

    /**
     * @notice Modifier to make a function callable only when the contract is not paused.
     */
    modifier whenNotPaused() {
        if (s_paused) revert StakingForDiscount__Paused();
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initializes the contract
     * @param _owner Address of the contract owner
     * @param _wlth Address of the WLTH token
     * @param _uniswapWlthPriceOracle Address of the Uniswap WLTH price oracle
     * @param _secondarySalesWallet Address of the secondary sales wallet
     * @param _durations Array of staking durations
     * @param _coefficients Array of coefficients for each duration
     */
    function initialize(
        address _owner,
        address _wlth,
        address _uniswapWlthPriceOracle,
        address _secondarySalesWallet,
        uint256[] memory _durations,
        uint256[] memory _coefficients
    ) public initializer {
        if (_owner == address(0)) revert StakingForDiscount__ZeroAddress();
        if (_wlth == address(0)) revert StakingForDiscount__ZeroAddress();
        if (_uniswapWlthPriceOracle == address(0)) revert StakingForDiscount__ZeroAddress();
        if (_secondarySalesWallet == address(0)) revert StakingForDiscount__ZeroAddress();

        s_wlth = IERC20Upgradeable(_wlth);
        s_uniswapWlthPriceOracle = IUniswapWlthPrice(_uniswapWlthPriceOracle);
        s_secondarySalesWallet = _secondarySalesWallet;

        __Context_init();
        __Ownable_init();
        _transferOwnership(_owner);

        if (_durations.length != _coefficients.length)
            revert StakingForDiscount__DurationsAndCoefficientsLengthNotMatch();
        for (uint256 i; i < _durations.length; ) {
            if (!s_durationCoefficients.set(_durations[i], _coefficients[i]))
                revert StakingForDiscount__DurationCoeffecientsSetError();
            unchecked {
                i++;
            }
        }
    }

    /**
     * @notice Pauses contract - disables staking operations
     */
    function pause() external onlyOwner {
        if (!s_paused) {
            s_paused = true;
            emit Paused(_msgSender());
        }
    }

    /**
     * @notice Unpauses contract - enables staking operations
     */
    function unpause() external onlyOwner {
        if (s_paused) {
            s_paused = false;
            emit Unpaused(_msgSender());
        }
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function stake(address _fund, uint256 _amount, uint256 _duration) external override whenNotPaused {
        (, uint256 amountToStake, uint256 stakeValueInUsdc, uint256 fee) = _prepareStake(
            msg.sender,
            _fund,
            _amount,
            _duration
        );
        s_stakes[msg.sender][_fund] = StakingPosition({
            amount: amountToStake,
            value: stakeValueInUsdc,
            duration: _duration,
            startTimestamp: block.timestamp
        });

        s_stakingAccounts.add(_msgSender());

        emit StakingCreated(msg.sender, _fund, amountToStake, block.timestamp, _duration, fee);

        s_wlth.safeTransferFrom(msg.sender, address(this), amountToStake - fee);
        s_wlth.safeTransferFrom(msg.sender, s_secondarySalesWallet, fee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function unstake(address _fund) external override whenNotPaused {
        (uint256 returned, uint256 fee) = _processUnstake(msg.sender, _fund);
        if (returned > 0) {
            s_wlth.safeTransfer(msg.sender, returned);
        }
        if (fee > 0) {
            s_wlth.safeTransfer(s_secondarySalesWallet, fee);
        }
        _removeStakingAccountIfNoActiveStakes(msg.sender);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function unstakeAllFunds() external override whenNotPaused {
        address account = msg.sender;
        address[] memory funds = s_registeredFunds.values();
        uint256 totalReturned;
        uint256 totalFee;
        uint256 unstakedFunds;
        for (uint256 i; i < funds.length; ) {
            if (s_stakes[account][funds[i]].amount > 0) {
                (uint256 returned, uint256 fee) = _processUnstake(account, funds[i]);
                totalReturned += returned;
                totalFee += fee;
                unchecked {
                    unstakedFunds++;
                }
            }
            unchecked {
                i++;
            }
        }
        if (unstakedFunds == 0) revert StakingForDiscount__NothingToUnstake();

        if (totalReturned > 0) {
            s_wlth.safeTransfer(account, totalReturned);
        }
        if (totalFee > 0) {
            s_wlth.safeTransfer(s_secondarySalesWallet, totalFee);
        }

        _removeStakingAccountIfNoActiveStakes(account);
        emit AllFundsUnstaked(account, totalReturned, totalFee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function increaseStaking(address _fund, uint256 _amount, uint256 _duration) external override whenNotPaused {
        (uint256 difference, uint256 value, , uint256 fee) = _prepareIncreaseStaking(
            msg.sender,
            _fund,
            _amount,
            _duration
        );
        if (s_stakes[msg.sender][_fund].duration != _duration) {
            s_stakes[msg.sender][_fund].duration = _duration;
        }

        s_stakes[msg.sender][_fund].amount = _amount;
        s_stakes[msg.sender][_fund].value = value;

        emit StakingIncreased(msg.sender, _fund, _amount, value, difference, _duration, fee);

        s_wlth.safeTransferFrom(msg.sender, address(this), difference - fee);
        s_wlth.safeTransferFrom(msg.sender, s_secondarySalesWallet, fee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function decreaseStaking(address _fund, uint256 _amount, uint256 _duration) external override whenNotPaused {
        PrepareStakingDecreaseReult memory result = _prepareDecreaseStaking(msg.sender, _fund, _amount, _duration);
        if (s_stakes[msg.sender][_fund].duration != _duration) {
            s_stakes[msg.sender][_fund].duration = _duration;
        }

        s_stakes[msg.sender][_fund].amount = _amount;
        s_stakes[msg.sender][_fund].value = result.value;

        emit StakingDecreased(
            msg.sender,
            _fund,
            _amount,
            result.value,
            result.difference,
            _duration,
            result.penalty,
            result.fee
        );

        s_wlth.safeTransfer(msg.sender, result.returned);
        s_wlth.safeTransfer(s_secondarySalesWallet, result.fee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function changeDuration(address _fund, uint256 _duration) external override whenNotPaused {
        prepareChangeDuration(msg.sender, _fund, _duration);
        s_stakes[msg.sender][_fund].duration = _duration;

        emit StakingDurationChanged(msg.sender, _fund, _duration);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function claimOverstakedTokens(address _fund) external override whenNotPaused {
        _checkIfFundIsRegistered(_fund);
        _checkIfStakingExists(msg.sender, _fund);
        uint256 amount = s_stakes[msg.sender][_fund].amount;

        uint256 toClaim = _estimateOverstakedTokens(msg.sender, _fund, amount, s_stakes[msg.sender][_fund].duration);

        if (toClaim == 0) {
            revert StakingForDiscount__NoOvestakedTokens();
        }

        uint256 stakedTokensWlthPrice = (s_stakes[msg.sender][_fund].value * ONE_WLTH) / amount;
        uint256 afterPreviousFee = _reduceByPreviousFee(toClaim);
        uint fee = _calculateFee(afterPreviousFee);
        s_stakes[msg.sender][_fund].amount -= toClaim;
        s_stakes[msg.sender][_fund].value -= (toClaim * stakedTokensWlthPrice) / ONE_WLTH;

        emit OverstakedTokensClaimed(msg.sender, _fund, afterPreviousFee, fee);

        s_wlth.safeTransfer(msg.sender, afterPreviousFee - fee);
        s_wlth.safeTransfer(s_secondarySalesWallet, fee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function registerFund(address _fund) external override onlyOwner {
        if (!s_registeredFunds.add(_fund)) revert StakingForDiscount__InvestmentFundAlreadyRegistered(_fund);

        emit FundRegistered(_fund);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function unregisterFund(address _fund) external override onlyOwner {
        if (!s_registeredFunds.contains(_fund)) revert StakingForDiscount__FundNotRegistered(_fund);
        s_registeredFunds.remove(_fund);

        emit FundUnregistered(_fund);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateStake(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) external view override returns (uint256 _discount, uint256 _fee) {
        (_discount, , , _fee) = _prepareStake(_account, _fund, _amount, _duration);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateUnstake(
        address _account,
        address _fund
    ) external view override returns (uint256 _discount, uint256 _returned, uint256 _penalty, uint256 _fee) {
        (_discount, _returned, _penalty, _fee) = _prepareUnstake(_account, _fund);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateUnstakeAll(
        address _account
    ) external view override returns (uint256 totalReturned, uint256 totalFee) {
        address[] memory funds = s_registeredFunds.values();
        for (uint256 i; i < funds.length; ) {
            if (s_stakes[_account][funds[i]].amount > 0) {
                (, uint256 returned, , uint256 fee) = _prepareUnstake(_account, funds[i]);
                totalReturned += returned;
                totalFee += fee;
            }
            unchecked {
                i++;
            }
        }
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateIncreaseStaking(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) external view override returns (uint256 _discount, uint256 _fee) {
        (, , _discount, _fee) = _prepareIncreaseStaking(_account, _fund, _amount, _duration);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateDecreaseStaking(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) external view override returns (uint256 _discount, uint256 _returned, uint256 _penalty, uint256 _fee) {
        PrepareStakingDecreaseReult memory result = _prepareDecreaseStaking(_account, _fund, _amount, _duration);
        return (result.discount, result.returned, result.penalty, result.fee);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function simulateChangeDuration(
        address _account,
        address _fund,
        uint256 _duration
    ) external view override returns (uint256 _discount) {
        return prepareChangeDuration(_account, _fund, _duration);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function wlth() external view override returns (address) {
        return address(s_wlth);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function uniswapWlthPriceOracle() external view override returns (address) {
        return address(s_uniswapWlthPriceOracle);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function secondarySalesWallet() external view override returns (address) {
        return s_secondarySalesWallet;
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function registeredFunds() external view override returns (address[] memory) {
        return s_registeredFunds.values();
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function stakingAccounts() external view override returns (address[] memory) {
        return s_stakingAccounts.values();
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function coefficient(uint256 _duration) external view override returns (uint256) {
        return s_durationCoefficients.get(_duration);
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function previousStakes(address _account, address _fund) external view returns (PreviousStake[] memory) {
        return s_previousStakes[_account][_fund];
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function calculateDiscount(address _account, address _fund) external view override returns (uint256) {
        _checkIfFundIsRegistered(_fund);
        StakingPosition memory stakingPosition = s_stakes[_account][_fund];
        if (stakingPosition.amount == 0 && s_previousStakes[_account][_fund].length == 0) {
            return 0;
        }
        uint256 investment = _getCurrentInvestment(_account, _fund);
        return
            _calculateDiscount(
                _account,
                _fund,
                stakingPosition.value,
                stakingPosition.duration,
                investment,
                stakingPosition.startTimestamp
            );
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function calculateDiscountForPastInvestmentValue(
        address _account,
        address _fund,
        uint256 _blockNumber
    ) external view returns (uint256) {
        _checkIfFundIsRegistered(_fund);

        StakingPosition memory stakingPosition = s_stakes[_account][_fund];
        if (stakingPosition.amount == 0 && s_previousStakes[_account][_fund].length == 0) {
            return 0;
        }

        uint256 investment = _getInvestmentInBlock(_account, _fund, _blockNumber);
        return
            _calculateDiscount(
                _account,
                _fund,
                stakingPosition.value,
                stakingPosition.duration,
                investment,
                stakingPosition.startTimestamp
            );
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function stakeDetails(address _account, address _fund) external view override returns (StakingPosition memory) {
        _checkIfFundIsRegistered(_fund);
        return s_stakes[_account][_fund];
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function stakeDetailsWithDiscount(
        address _account,
        address _fund
    ) external view override returns (StakingPositionWithDiscount memory) {
        _checkIfFundIsRegistered(_fund);
        return
            StakingPositionWithDiscount(
                s_stakes[_account][_fund],
                _calculateDiscount(
                    _account,
                    _fund,
                    s_stakes[_account][_fund].value,
                    s_stakes[_account][_fund].duration,
                    _getCurrentInvestment(_account, _fund),
                    s_stakes[_account][_fund].startTimestamp
                )
            );
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function getStakedTokens(address _account) external view override returns (uint256 _staked) {
        address[] memory funds = s_registeredFunds.values();
        for (uint i = 0; i < funds.length; ) {
            if (s_stakes[_account][funds[i]].amount > 0) {
                _staked += s_stakes[_account][funds[i]].amount;
            }
            unchecked {
                i++;
            }
        }
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function estimateOverstakedTokens(address _account, address _fund) external view override returns (uint256) {
        _checkIfFundIsRegistered(_fund);
        if (s_stakes[_account][_fund].amount == 0) {
            return 0;
        }
        return
            _reduceByPreviousFee(
                _estimateOverstakedTokens(
                    _account,
                    _fund,
                    s_stakes[_account][_fund].amount,
                    s_stakes[_account][_fund].duration
                )
            );
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function estimateStakeForMaxDiscountInUsdc(
        address _account,
        address _fund,
        uint256 _stakeDuration
    ) external view override returns (uint256) {
        _checkIfFundIsRegistered(_fund);
        _checkIfDurationIsAllowed(_stakeDuration);

        uint256 investment = _getCurrentInvestment(_account, _fund);
        uint256 previousDiscount = _caluclateDiscountFromPreviousStakes(_account, _fund, investment);

        return
            Math.mulDiv(
                _estimateStakeForMaxDiscountInUsdc(investment, _stakeDuration),
                MAX_DISCOUNT - previousDiscount,
                MAX_DISCOUNT
            );
    }

    /**
     * @inheritdoc IStakingForDiscount
     */
    function estimateStakeForMaxDiscount(
        address _account,
        address _fund,
        uint256 _stakeDuration
    ) external view override returns (uint256) {
        _checkIfFundIsRegistered(_fund);
        _checkIfDurationIsAllowed(_stakeDuration);
        return _estimateStakeForMaxDiscount(_account, _fund, _getCurrentInvestment(_account, _fund), _stakeDuration);
    }

    function _prepareStake(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) private view returns (uint256 _discount, uint256 _amountToStake, uint256 _stakeValueInUsdc, uint256 _fee) {
        _checkIfNotZeroAmount(_amount);
        _checkIfFundIsRegistered(_fund);
        _checkIfDurationIsAllowed(_duration);
        _checkIfStakingNotExists(_account, _fund);

        uint256 investment = _getCurrentInvestment(_account, _fund);
        if (investment == 0) {
            revert StakingForDiscount__NoInvestment();
        }
        uint256 wlthPrice = s_uniswapWlthPriceOracle.estimateAmountOut(uint128(1e18));

        uint256 amountRequiredForMaxDiscount = _estimateStakeForMaxDiscount(_account, _fund, investment, _duration);

        if (amountRequiredForMaxDiscount == 0) {
            revert StakingForDiscount__MaximumDiscountAlreadyReached();
        }

        _amountToStake = amountRequiredForMaxDiscount < _amount ? amountRequiredForMaxDiscount : _amount;
        _stakeValueInUsdc = (_amountToStake * wlthPrice) / ONE_WLTH;
        _fee = _calculateFee(_amountToStake);

        _discount = _calculateDiscount(_account, _fund, _stakeValueInUsdc, _duration, investment, block.timestamp);
    }

    function _prepareUnstake(
        address _account,
        address _fund
    ) private view returns (uint256 _discount, uint256 _returned, uint256 _penalty, uint256 _fee) {
        _checkIfFundIsRegistered(_fund);
        _checkIfStakingExists(_account, _fund);

        uint256 amount = s_stakes[_account][_fund].amount;
        uint256 duration = s_stakes[_account][_fund].duration;

        uint256 overstakedReduceByPreviousFee = _reduceByPreviousFee(
            _estimateOverstakedTokens(_account, _fund, amount, duration)
        );
        uint256 subjectedToPenalty = _reduceByPreviousFee(amount) - overstakedReduceByPreviousFee;
        _penalty = 0;

        // Unstaking has no transaction fee; user receives the full unstake slice after REST_AFTER_FEE logic.
        _fee = 0;
        _returned = subjectedToPenalty + overstakedReduceByPreviousFee;
        _discount = _calculateDiscount(_account, _fund, 0, 0, _getCurrentInvestment(_account, _fund), 0);
    }

    /**
     * @dev Clears the stake, updates previous stakes if period ended, emits Unstaked. Does not transfer WLTH.
     */
    function _processUnstake(address account, address fund) private returns (uint256 returned, uint256 fee) {
        (, returned, , fee) = _prepareUnstake(account, fund);
        StakingPosition memory pos = s_stakes[account][fund];

        if (pos.startTimestamp + pos.duration <= block.timestamp) {
            s_previousStakes[account][fund].push(PreviousStake(pos.value, pos.duration));
        }

        emit Unstaked(account, fund, pos.amount, 0, fee);
        s_stakes[account][fund] = StakingPosition(0, 0, 0, 0);
    }

    function _removeStakingAccountIfNoActiveStakes(address account) private {
        address[] memory funds = s_registeredFunds.values();
        for (uint256 i; i < funds.length; ) {
            if (s_stakes[account][funds[i]].amount > 0) {
                return;
            }
            unchecked {
                i++;
            }
        }
        s_stakingAccounts.remove(account);
    }

    function _prepareIncreaseStaking(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) private view returns (uint256 _difference, uint256 _value, uint256 _discount, uint256 _fee) {
        _checkIfFundIsRegistered(_fund);
        _checkIfDurationIsAllowed(_duration);
        _checkIfStakingExists(_account, _fund);
        _checkIfStakingInProgress(_account, _fund);
        _checkIfNewDurationHigherThanMinimumRequired(_account, _fund, _duration);

        StakingPosition memory stakingPosition = s_stakes[_account][_fund];
        if (_amount <= stakingPosition.amount) {
            revert StakingForDiscount__LessOrEqualThanPreviousStake();
        }

        uint256 investment = _getCurrentInvestment(_account, _fund);

        _difference = _amount - stakingPosition.amount;
        uint256 differenceValue = s_uniswapWlthPriceOracle.estimateAmountOut(uint128(_difference));

        uint256 amountRequiredForMaxDiscount = _estimateStakeForMaxDiscount(_account, _fund, investment, _duration);

        if (_amount > amountRequiredForMaxDiscount) {
            revert StakingForDiscount__AmountExceedsMaxiumAmount();
        }

        _fee = _calculateFee(_difference);
        _value = stakingPosition.value + differenceValue;
        stakingPosition.amount = _amount;

        _discount = _calculateDiscount(
            _account,
            _fund,
            _value,
            _duration,
            investment,
            stakingPosition.startTimestamp
        );
    }

    function _prepareDecreaseStaking(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) private view returns (PrepareStakingDecreaseReult memory result) {
        _checkIfNotZeroAmount(_amount);
        _checkIfFundIsRegistered(_fund);
        _checkIfDurationIsAllowed(_duration);
        _checkIfStakingExists(_account, _fund);
        _checkIfStakingInProgress(_account, _fund);
        _checkIfNewDurationHigherThanMinimumRequired(_account, _fund, _duration);

        StakingPosition memory stakingPosition = s_stakes[_account][_fund];
        if (_amount >= stakingPosition.amount) {
            revert StakingForDiscount__MoreOrEquelThenPreviousStake();
        }

        uint256 investment = _getCurrentInvestment(_account, _fund);
        uint256 stakedWlthPrice = (stakingPosition.value * ONE_WLTH) / stakingPosition.amount;
        uint256 amountRequiredForMaxDiscount = _estimateStakeForMaxDiscount(_account, _fund, investment, _duration);

        if (_amount > amountRequiredForMaxDiscount) {
            revert StakingForDiscount__AmountExceedsMaxiumAmount();
        }

        (result.difference, result.returned, result.penalty, result.fee) = _calculateDecreseStakingValues(
            stakingPosition,
            _amount,
            amountRequiredForMaxDiscount
        );

        result.value = stakingPosition.value - (result.difference * stakedWlthPrice) / ONE_WLTH;

        result.discount = _calculateDiscount(
            _account,
            _fund,
            result.value,
            _duration,
            investment,
            stakingPosition.startTimestamp
        );
    }

    function prepareChangeDuration(
        address _account,
        address _fund,
        uint256 _duration
    ) private view returns (uint256 _discount) {
        _checkIfFundIsRegistered(_fund);
        _checkIfStakingExists(_account, _fund);
        _checkIfDurationIsAllowed(_duration);
        _checkIfStakingInProgress(_account, _fund);
        _checkIfNewDurationHigherThanMinimumRequired(_account, _fund, _duration);

        uint256 currentDuration = s_stakes[_account][_fund].duration;

        if (currentDuration == _duration) {
            revert StakingForDiscount__TheSameDuration();
        }

        StakingPosition memory pos = s_stakes[_account][_fund];
        _discount = _calculateDiscount(
            _account,
            _fund,
            pos.value,
            _duration,
            _getCurrentInvestment(_account, _fund),
            pos.startTimestamp
        );
    }

    function _getCurrentInvestment(address _account, address _fund) private view returns (uint256) {
        return IInvestmentNFT(IInvestmentFund(_fund).investmentNft()).getInvestmentValue(_account);
    }

    function _getInvestmentInBlock(
        address _account,
        address _fund,
        uint256 _blockNumber
    ) private view returns (uint256) {
        return IInvestmentNFT(IInvestmentFund(_fund).investmentNft()).getPastInvestmentValue(_account, _blockNumber);
    }

    function _calculateDiscount(
        address _account,
        address _fund,
        uint256 _amountInUsdc,
        uint256 _stakeDuration,
        uint256 _investment,
        uint256 _activeStakeStartTimestamp
    ) private view returns (uint256 _discount) {
        _discount = _caluclateDiscountFromPreviousStakes(_account, _fund, _investment);
        if (_stakeDuration != 0) {
            _discount += _calculateDiscountForSingleStake(
                _amountInUsdc,
                _stakeDuration,
                _investment,
                _activeStakeStartTimestamp
            );
        }

        return Math.min(_discount, MAX_DISCOUNT);
    }

    /// @notice Effective time for linear discount accrual for one stake (see DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP).
    function _discountEvaluationTime(uint256 startTimestamp, uint256 stakeEndTimestamp) private view returns (uint256) {
        if (block.timestamp <= DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP) {
            return block.timestamp;
        }
        if (startTimestamp <= DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP) {
            uint256 cap = DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP;
            return stakeEndTimestamp < cap ? stakeEndTimestamp : cap;
        }
        return block.timestamp;
    }

    function _caluclateDiscountFromPreviousStakes(
        address _account,
        address _fund,
        uint256 _investment
    ) private view returns (uint256 _discount) {
        PreviousStake[] memory previous = s_previousStakes[_account][_fund];
        for (uint256 i = 0; i < previous.length; ) {
            _discount += _calculateDiscountForSingleStake(previous[i].value, previous[i].duration, _investment, 0);
            unchecked {
                i++;
            }
        }
        return Math.min(_discount, MAX_DISCOUNT);
    }

    /// @param _startTimestamp Zero means "fully accrued" (used for `PreviousStake` entries, which have no start time).
    function _calculateDiscountForSingleStake(
        uint256 _amountInUsdc,
        uint256 _stakeDuration,
        uint256 _investment,
        uint256 _startTimestamp
    ) private view returns (uint256) {
        uint256 amountForMaxDiscountInUsdc = _estimateStakeForMaxDiscountInUsdc(_investment, _stakeDuration);
        if (amountForMaxDiscountInUsdc == 0) {
            return 0;
        }

        uint256 fullDiscount = Math.mulDiv(_amountInUsdc, MAX_DISCOUNT, amountForMaxDiscountInUsdc);
        if (fullDiscount == 0) {
            return 0;
        }

        if (_startTimestamp == 0) {
            return fullDiscount;
        }

        uint256 stakeEnd = _startTimestamp + _stakeDuration;
        uint256 ref = _discountEvaluationTime(_startTimestamp, stakeEnd);
        if (ref <= _startTimestamp) {
            return 0;
        }
        if (ref >= stakeEnd) {
            return fullDiscount;
        }

        uint256 elapsed = ref - _startTimestamp;
        return Math.mulDiv(fullDiscount, elapsed, _stakeDuration);
    }

    function _estimateOverstakedTokens(
        address _account,
        address _fund,
        uint256 _amount,
        uint256 _duration
    ) private view returns (uint256) {
        uint256 maxStake = _estimateStakeForMaxDiscount(
            _account,
            _fund,
            _getCurrentInvestment(_account, _fund),
            _duration
        );

        return _amount > maxStake ? _amount - maxStake : 0;
    }

    function _estimateStakeForMaxDiscount(
        address _account,
        address _fund,
        uint256 _investment,
        uint256 _stakeDuration
    ) private view returns (uint256) {
        uint previousDiscount = _caluclateDiscountFromPreviousStakes(_account, _fund, _investment);

        if (previousDiscount == MAX_DISCOUNT) {
            return 0;
        }

        uint256 maxAfterPreviousApplied = MAX_DISCOUNT - previousDiscount;

        uint256 currentDiscount = _calculateDiscountForSingleStake(
            s_stakes[_account][_fund].value,
            _stakeDuration,
            _investment,
            s_stakes[_account][_fund].startTimestamp
        );

        if (currentDiscount == maxAfterPreviousApplied) {
            return s_stakes[_account][_fund].amount;
        } else if (currentDiscount > maxAfterPreviousApplied) {
            uint256 wlthPrice = (s_stakes[_account][_fund].value * ONE_WLTH) / s_stakes[_account][_fund].amount;
            return
                (s_durationCoefficients.get(_stakeDuration) *
                    _investment *
                    ONE_WLTH *
                    (MAX_DISCOUNT - previousDiscount)) /
                MAX_DISCOUNT /
                wlthPrice /
                BASIS_POINT_DIVISOR;
        } else {
            uint256 wlthPrice = s_uniswapWlthPriceOracle.estimateAmountOut(uint128(1e18));
            uint256 existingStaking = _investment == 0 ? 0 : s_stakes[_account][_fund].amount;

            return
                existingStaking +
                ((s_durationCoefficients.get(_stakeDuration) *
                    _investment *
                    ONE_WLTH *
                    (maxAfterPreviousApplied - currentDiscount)) /
                    MAX_DISCOUNT /
                    wlthPrice /
                    BASIS_POINT_DIVISOR);
        }
    }

    function _estimateStakeForMaxDiscountInUsdc(
        uint256 _investment,
        uint256 _stakeDuration
    ) private view returns (uint256) {
        return Math.mulDiv(s_durationCoefficients.get(_stakeDuration), _investment, BASIS_POINT_DIVISOR);
    }

    function _calculateDecreseStakingValues(
        StakingPosition memory _stakingPosition,
        uint256 _newAmount,
        uint256 _amountRequiredForMaxDiscount
    ) private pure returns (uint256 difference, uint256 toReturn, uint256 penalty, uint256 totalFee) {
        uint256 withoutPenalty = _stakingPosition.amount > _amountRequiredForMaxDiscount
            ? _stakingPosition.amount - _amountRequiredForMaxDiscount
            : 0;
        difference = _stakingPosition.amount - _newAmount;

        uint256 differenceAfterStakedFee = _reduceByPreviousFee(difference);
        uint256 subjectedToPenalty = _reduceByPreviousFee(difference - withoutPenalty);

        uint256 withoutPenaltyFee = _calculateFee(_reduceByPreviousFee(withoutPenalty));
        uint256 subjectedToPenaltyFee = _calculateFee(subjectedToPenalty);
        totalFee = withoutPenaltyFee + subjectedToPenaltyFee;

        penalty = 0;
        toReturn = differenceAfterStakedFee - totalFee;
    }

    function _calculateFee(uint256 _amount) private pure returns (uint256) {
        return Math.mulDiv(_amount, TRANSACTION_FEE, BASIS_POINT_DIVISOR);
    }

    function _reduceByPreviousFee(uint256 _amount) private pure returns (uint256) {
        return Math.mulDiv(_amount, REST_AFTER_FEE, BASIS_POINT_DIVISOR);
    }

    function _checkIfNewDurationHigherThanMinimumRequired(
        address _account,
        address _fund,
        uint256 _duration
    ) private view {
        uint256 duration = s_stakes[_account][_fund].duration;
        uint256 startTimestamp = s_stakes[_account][_fund].startTimestamp;

        if (duration != _duration) {
            uint256 timeElasped = block.timestamp - startTimestamp;
            if (_duration < timeElasped + MIN_STAKING_DURATION - MONTH) {
                revert StakingForDiscount__DurationTooShort();
            }
        }
    }

    function _checkIfNotZeroAmount(uint256 _amount) private pure {
        if (_amount == 0) {
            revert StakingForDiscount__ZeroAmount();
        }
    }

    function _checkIfFundIsRegistered(address _fund) private view {
        if (!s_registeredFunds.contains(_fund)) revert StakingForDiscount__FundNotRegistered(_fund);
    }

    function _checkIfDurationIsAllowed(uint256 _duration) private view {
        if (!s_durationCoefficients.contains(_duration)) revert StakingForDiscount__InvalidStakingDuration(_duration);
    }

    function _checkIfStakingExists(address _account, address _fund) private view {
        if (s_stakes[_account][_fund].amount == 0) revert StakingForDiscount__StakingNotExists();
    }

    function _checkIfStakingNotExists(address _account, address _fund) private view {
        if (s_stakes[_account][_fund].amount != 0) revert StakingForDiscount__StakingAlreadyExists();
    }

    function _checkIfStakingInProgress(address _account, address _fund) private view {
        if (s_stakes[_account][_fund].startTimestamp + s_stakes[_account][_fund].duration <= block.timestamp) {
            revert StakingForDiscount__StakingEnded();
        }
    }
}
