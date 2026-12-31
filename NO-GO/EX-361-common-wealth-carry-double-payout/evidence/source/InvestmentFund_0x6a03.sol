// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import {ERC165Upgradeable, IERC165Upgradeable} from "@openzeppelin/contracts-upgradeable/utils/introspection/ERC165Upgradeable.sol";
import {MathUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/math/MathUpgradeable.sol";
import {EnumerableSetUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/structs/EnumerableSetUpgradeable.sol";
import {IInvestmentFund} from "./interfaces/IInvestmentFund.sol";
import {IInvestmentNFT} from "./interfaces/IInvestmentNFT.sol";
import {IStakingForDiscount} from "./interfaces/IStakingForDiscount.sol";
import {IProject} from "./interfaces/IProject.sol";
import {LibFund} from "./libraries/LibFund.sol";
import {BASIS_POINT_DIVISOR, LOWEST_CARRY_FEE} from "./libraries/Constants.sol";
import {_transfer, _transferFrom} from "./libraries/Utils.sol";
import {OwnablePausable} from "./OwnablePausable.sol";
import {StateMachine} from "./StateMachine.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IProposal} from "./interfaces/IProposal.sol";

error InvestmentFund__NotRegisteredProject(address project);
error InvestmentFund__ZeroProfitProvided();
error InvestmentFund__NoFundsAvailable(address investor);
error InvestmentFund__NotTheUnlocker(address account);
error InvestmentFund__NoPayoutToUnclock();
error InvestmentFund__PayoutIndexTooHigh();
error InvestmentFund__PayoutIndexTooLow();
error InvestmentFund__InvestmentTooLow();
error InvestmentFund__TotalInvestmentAboveCap(uint256 newTotalInvestment);
error InvestmentFund__NotEnoughTokensOnInvestmentFund();
error InvestmentFund__ProjectExist();
error InvestmentFund__ProjectZeroAddress();
error InvestmentFund__InvalidBlockNumber();
error InvestmentFund__UnlockerZeroAddress();
error InvestmentFund__CurrencyZeroAddress();
error InvestmentFund__InvestmentNftZeroAddress();
error InvestmentFund__StakingForDiscountZeroAddress();
error InvestmentFund__TreasuryZeroAddress();
error InvestmentFund__LpPoolZeroAddress();
error InvestmentFund__BurnZeroAddress();
error InvestmentFund__CommunityFundZeroAddress();
error InvestmentFund__GenesisNftRevenueZeroAddress();
error InvestmentFund__InvalidManagementFee();
error InvestmentFund__InvalidInvestmentCap();
error InvestmentFund__InvestmentNftInterfaceNotSupported();
error InvestmmentFund__MaxPercentageWalletInvestmentLimitReached();
error InvestmentFund__ProfitProviderZeroAddress();
error InvestmentFund__OperationNotAllowed(address account);
error InvestmentFund__WithdrawMoreThanInvested();
error InvestmentFund__ProposalAlreadyExists();
error InvestmentFund__ProposalWriterZeroAddress();
error InvestmentFund__ProposalHashZero();
error InvestmentFund__CannotReopenFromCurrentState();
error InvestmentFund__NotWhitelisted(address account);
error InvestmentFund__InvalidWhitelistInvestmentAmount(uint256 provided, uint256 expected);
error InvestmentFund__WhitelistAlreadyConfigured();
error InvestmentFund__InvalidWhitelistConfiguration();
error InvestmentFund__CarryNotReady();
error InvestmentFund__CarryAlreadyCollected();
error InvestmentFund__CarryCollectionNotRequired();
error InvestmentFund__ZeroCollectCount();

/**
 * @title Investment Fund contract
 */
contract InvestmentFund is
    OwnablePausable,
    StateMachine,
    IInvestmentFund,
    ReentrancyGuardUpgradeable,
    ERC165Upgradeable,
    IProposal
{
    using EnumerableSetUpgradeable for EnumerableSetUpgradeable.AddressSet;
    using SafeERC20 for IERC20;

    /**
     * @notice Management fee value
     */
    uint16 public s_managementFee;

    /**
     * @notice Address of Investment NFT contract
     */
    IInvestmentNFT internal s_investmentNft;

    /**
     * @notice Address of Staking Wlth contract
     */
    IStakingForDiscount public s_stakingWlth;

    /**
     * @notice Address of payout un
     */
    address private s_unlocker;

    /**
     * @notice Address of token collected from investors
     */
    address internal s_currency;

    /**
     * @notice Wallet collecting fees
     */
    address internal s_treasuryWallet;

    /**
     * @notice Wallet collecting fees
     */
    address private s_genesisNftRevenue;

    /**
     * @notice Wallet collecting fees
     */
    address internal s_lpPoolAddress;

    /**
     * @notice Wallet collecting fees
     */
    address internal s_burnAddress;

    /**
     * @notice The address of the community fund
     */
    address internal s_communityFund;

    /**
     * @notice Total income from sold project tokens
     */
    uint256 private s_totalIncome;

    /**
     * @notice The index of the next payout to unlock
     */
    uint256 private s_nextPayoutToUnlock;

    /**
     * @notice Maximum percentage of wallet investment limit
     */
    uint256 internal s_maxPercentageWalletInvestmentLimit;

    /**
     * @notice Minimum investment value
     */
    uint256 internal s_minimumInvestment;

    /**
     * @notice Fund name
     */
    string private s_name;

    /**
     * @notice Fund capacity above which collecting funds is stopped
     */
    uint256 internal s_cap;

    /**
     * @notice List of payouts (incomes from tokens sale)
     */
    Payout[] private s_payouts;

    /**
     * @notice Total withdrawn amount per user
     */
    mapping(address => uint256) private s_userTotalWithdrawal;

    /**
     * @dev The index of the next user payout
     */
    mapping(address => uint256) private s_userNextPayout;

    /**
     * @dev List of projects
     */
    EnumerableSetUpgradeable.AddressSet private s_projects;

    /**
     * @notice Address of profit provider
     */
    address public s_profitProvider;

    /**
     * @notice Total investment withdrawn
     */
    uint256 private s_investmentWithdrawn;

    /**
     * @notice Address of the address that can put proposals
     */
    address private s_proposalWriter;

    /**
     * @notice proposal data hash
     */
    mapping(uint256 => bytes32) private s_proposals;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initializes the contract
     * @param _owner Contract owner
     * @param _unlocker Address of payout unlocker
     * @param _name Investment fund name
     * @param _currency Address of currency for investments
     * @param _investmentNft Address of investment NFT contract
     * @param _stakingWlth Address of contract for staking WLTH
     * @param _feeDistributionAddresses Addresses of fee distribution wallets
     * @param _managementFee Management fee value
     * @param _cap Cap value
     * @param _maxPercentageWalletInvestmentLimit Maximum percentage of wallet investment limit
     * @param _minimumInvestment Minimum investment value
     * @param _profitProvider Address of profit provider
     */
    function initialize(
        address _owner,
        address _unlocker,
        string memory _name,
        address _currency,
        address _investmentNft,
        address _stakingWlth,
        FeeDistributionAddresses memory _feeDistributionAddresses,
        uint16 _managementFee,
        uint256 _cap,
        uint256 _maxPercentageWalletInvestmentLimit,
        uint256 _minimumInvestment,
        address _profitProvider
    ) public virtual initializer {
        // Call parent initializers in linearized order: OwnablePausable, StateMachine, ReentrancyGuardUpgradeable, ERC165Upgradeable
        __OwnablePausable_init(_owner);
        __StateMachine_init(LibFund.STATE_FUNDS_IN);
        __ReentrancyGuard_init();
        __ERC165_init();
        __Context_init();

        if (_unlocker == address(0)) revert InvestmentFund__UnlockerZeroAddress();
        if (_currency == address(0)) revert InvestmentFund__CurrencyZeroAddress();
        if (_investmentNft == address(0)) revert InvestmentFund__InvestmentNftZeroAddress();
        if (_stakingWlth == address(0)) revert InvestmentFund__StakingForDiscountZeroAddress();
        if (_feeDistributionAddresses.treasuryWallet == address(0)) revert InvestmentFund__TreasuryZeroAddress();
        if (_feeDistributionAddresses.lpPool == address(0)) revert InvestmentFund__LpPoolZeroAddress();
        if (_feeDistributionAddresses.burn == address(0)) revert InvestmentFund__BurnZeroAddress();
        if (_feeDistributionAddresses.communityFund == address(0)) revert InvestmentFund__CommunityFundZeroAddress();
        if (_feeDistributionAddresses.genesisNftRevenue == address(0))
            revert InvestmentFund__GenesisNftRevenueZeroAddress();
        if (_managementFee >= 10000) revert InvestmentFund__InvalidManagementFee();
        if (_cap <= 0) revert InvestmentFund__InvalidInvestmentCap();
        // ERC165 checks on upgradeable proxies can produce false negatives across implementations.
        // Validate the NFT dependency by probing a required IInvestmentNFT function instead.
        try IInvestmentNFT(_investmentNft).getTotalInvestmentValue() returns (uint256) {} catch {
            revert InvestmentFund__InvestmentNftInterfaceNotSupported();
        }

        s_unlocker = _unlocker;
        s_name = _name;
        s_currency = _currency;
        s_investmentNft = IInvestmentNFT(_investmentNft);
        s_stakingWlth = IStakingForDiscount(_stakingWlth);
        s_treasuryWallet = _feeDistributionAddresses.treasuryWallet;
        s_genesisNftRevenue = _feeDistributionAddresses.genesisNftRevenue;
        s_lpPoolAddress = _feeDistributionAddresses.lpPool;
        s_burnAddress = _feeDistributionAddresses.burn;
        s_communityFund = _feeDistributionAddresses.communityFund;
        // Force management fee to zero
        s_managementFee = 0;
        s_cap = _cap;
        s_maxPercentageWalletInvestmentLimit = _maxPercentageWalletInvestmentLimit;
        s_minimumInvestment = _minimumInvestment;
        s_profitProvider = _profitProvider;

        _initializeStates();
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function invest(uint240 _amount) external virtual onlyAllowedStates nonReentrant {
        address investor = _msgSender();

        IInvestmentNFT investmentNFT = s_investmentNft;
        uint256 value = investmentNFT.getInvestmentValue(investor);

        if (_isWhitelistPeriodActive()) {
            if (investor != owner()) {
                _applyWhitelistInvestment(investor, _amount);
            }
        } else if (investor != owner() && _amount < s_minimumInvestment) {
            revert InvestmentFund__InvestmentTooLow();
        }

        uint256 actualCap = s_cap;

        // Exempt contract owner from per-wallet investment limit
        if (_msgSender() != owner()) {
            uint256 limitByPercent = (actualCap * s_maxPercentageWalletInvestmentLimit) / BASIS_POINT_DIVISOR;
            uint256 effectiveLimit = s_maxWalletInvestmentLimit > 0 ? s_maxWalletInvestmentLimit : limitByPercent;
            if (value + _amount > effectiveLimit) {
                revert InvestmmentFund__MaxPercentageWalletInvestmentLimitReached();
            }
        }

        uint256 newTotalInvestment = investmentNFT.getTotalInvestmentValue() + _amount;
        if (newTotalInvestment > actualCap) revert InvestmentFund__TotalInvestmentAboveCap(newTotalInvestment);

        if (newTotalInvestment == actualCap) {
            currentState = LibFund.STATE_CAP_REACHED;
            emit CapReached(actualCap);
        }

        _invest(_msgSender(), _amount);
    }

    /**
     * @notice Configures the whitelist investment window for this fund.
     * @dev Each whitelisted wallet receives a personal allocation. The remaining fund cap
     *      becomes a shared unallocated pool open to all investors during the period.
     * @param _whitelistPeriodEnd Unix timestamp when the whitelist period ends
     * @param _wallets Wallets allowed to invest during the whitelist period
     * @param _amounts Per-wallet allocation limits during the whitelist period
     */
    function configureInvestmentWhitelist(
        uint256 _whitelistPeriodEnd,
        address[] calldata _wallets,
        uint256[] calldata _amounts
    ) external onlyOwner {
        if (s_whitelistPeriodEnd != 0) revert InvestmentFund__WhitelistAlreadyConfigured();
        if (_whitelistPeriodEnd <= block.timestamp) revert InvestmentFund__InvalidWhitelistConfiguration();

        s_whitelistPeriodEnd = _whitelistPeriodEnd;
        uint256 totalAllocation = _setWhitelistAllocations(_wallets, _amounts);

        emit InvestmentWhitelistConfigured(_whitelistPeriodEnd, totalAllocation, _wallets.length);
    }

    /**
     * @notice Reconfigures an existing investment whitelist window for this fund.
     * @param _whitelistPeriodEnd Unix timestamp when the whitelist period ends
     * @param _wallets Wallets allowed to invest during the whitelist period
     * @param _amounts Per-wallet allocation limits during the whitelist period
     */
    function reconfigureInvestmentWhitelist(
        uint256 _whitelistPeriodEnd,
        address[] calldata _wallets,
        uint256[] calldata _amounts
    ) external onlyOwner {
        if (s_whitelistPeriodEnd == 0) revert InvestmentFund__InvalidWhitelistConfiguration();
        if (_whitelistPeriodEnd <= block.timestamp) revert InvestmentFund__InvalidWhitelistConfiguration();

        s_whitelistPeriodEnd = _whitelistPeriodEnd;
        uint256 totalAllocation = _setWhitelistAllocations(_wallets, _amounts);

        emit InvestmentWhitelistReconfigured(_whitelistPeriodEnd, totalAllocation, _wallets.length);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function addInvestmentWhitelistWallets(
        address[] calldata _wallets,
        uint256[] calldata _amounts
    ) external onlyOwner {
        if (s_whitelistPeriodEnd == 0) revert InvestmentFund__InvalidWhitelistConfiguration();
        if (block.timestamp >= s_whitelistPeriodEnd) revert InvestmentFund__InvalidWhitelistConfiguration();
        if (_wallets.length != _amounts.length || _wallets.length == 0) {
            revert InvestmentFund__InvalidWhitelistConfiguration();
        }

        uint256 addedAllocation = 0;
        for (uint256 i = 0; i < _wallets.length; ) {
            address wallet = _wallets[i];
            uint256 amount = _amounts[i];
            if (wallet == address(0) || amount == 0 || amount < s_minimumInvestment) {
                revert InvestmentFund__InvalidWhitelistConfiguration();
            }

            addedAllocation += amount;
            s_whitelistAllocationLimit[wallet] += amount;
            s_whitelist[wallet] = true;
            s_whitelistedWalletSet.add(wallet);

            unchecked {
                i++;
            }
        }

        if (s_whitelistInvestmentAmount + addedAllocation > s_cap) {
            revert InvestmentFund__InvalidWhitelistConfiguration();
        }
        if (addedAllocation > s_unallocatedWhitelistRemaining) {
            revert InvestmentFund__InvalidWhitelistConfiguration();
        }

        s_whitelistInvestmentAmount += addedAllocation;
        s_unallocatedWhitelistRemaining -= addedAllocation;

        emit InvestmentWhitelistWalletsAdded(_wallets.length);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function findWhitelistedWallet(address[] calldata _wallets) external view returns (address whitelistedWallet) {
        uint256 length = _wallets.length;
        for (uint256 i = 0; i < length; ) {
            address wallet = _wallets[i];
            if (wallet != address(0) && s_whitelistAllocationLimit[wallet] > 0) {
                return wallet;
            }
            unchecked {
                i++;
            }
        }
        return address(0);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function unlockPayoutsTo(uint256 _index) external onlyAllowedStates {
        if (_msgSender() != s_unlocker) {
            revert InvestmentFund__NotTheUnlocker(_msgSender());
        }
        unlockPayouts(_index);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function withdraw() external onlyAllowedStates nonReentrant {
        (uint256 amount, uint256 carryFee, uint256 nextUserPayoutIndex) = getAvailableFundsDetails(_msgSender());

        s_userTotalWithdrawal[_msgSender()] += amount;
        s_userNextPayout[_msgSender()] = nextUserPayoutIndex;

        if (amount == 0) {
            revert InvestmentFund__NoFundsAvailable(_msgSender());
        }

        if (carryFee > 0) {
            _carryFeeDistribution(carryFee);
        }

        address currencyAddress = s_currency;
        _transfer(currencyAddress, _msgSender(), amount);

        emit ProfitWithdrawn(_msgSender(), currencyAddress, amount);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function addProject(address _project) external onlyAllowedStates onlyOwner {
        if (_project == address(0)) revert InvestmentFund__ProjectZeroAddress();
        if (s_projects.contains(_project)) revert InvestmentFund__ProjectExist();

        s_projects.add(_project);

        emit ProjectAdded(_msgSender(), _project);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function removeProject(address _project) external onlyAllowedStates onlyOwner {
        if (!s_projects.contains(_project)) revert InvestmentFund__NotRegisteredProject(_project);
        s_projects.remove(_project);
        emit ProjectRemoved(_msgSender(), _project);
    }

    function stopCollectingFunds() external onlyAllowedStates onlyOwner {
        currentState = LibFund.STATE_CAP_REACHED;

        emit CollectingFundsStopped();
    }

    // TODO: business logic clarification with client
    function deployFunds() external onlyAllowedStates onlyOwner {
        // for (uint256 i; i < _projects.length(); i++) {
        //     address project = _projects.at(i);
        //     uint256 amount = IProject(project).getFundsAllocation();
        //     if(IERC20(currency).balanceOf(address(this)) < amount) revert InvestmentFund__NotEnoughTokensOnInvestmentFund();
        //     IERC20(currency).approve(project, amount);
        //     IProject(project).deployFunds(amount);
        //     unchecked {i++;}
        // }
        currentState = LibFund.STATE_FUNDS_DEPLOYED;

        emit FundsDeployed();
    }

    // temporary manual deployment of funds to specified project
    /**
     * @inheritdoc IInvestmentFund
     */
    function deployFundsToProject(address _project, uint256 _amount) external onlyOwner {
        if (!s_projects.contains(_project)) revert InvestmentFund__NotRegisteredProject(_project);
        address currencyAddress = s_currency;
        if (IERC20(currencyAddress).balanceOf(address(this)) < _amount)
            revert InvestmentFund__NotEnoughTokensOnInvestmentFund();

        IERC20(currencyAddress).safeIncreaseAllowance(_project, _amount);
        IProject(_project).deployFunds(_amount);

        emit FundsDeployedToProject(address(this), _project, _amount);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function provideProfit(uint256 _amount, bool _unlockPayouts) external onlyAllowedStates nonReentrant {
        _provideProfit(_amount, _unlockPayouts, 0);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function provideProfit(
        uint256 _amount,
        bool _unlockPayouts,
        uint256 _assetReturnBps
    ) external onlyAllowedStates nonReentrant {
        _provideProfit(_amount, _unlockPayouts, _assetReturnBps);
    }

    function _provideProfit(uint256 _amount, bool _unlockPayouts, uint256 _assetReturnBps) private {
        if (!s_projects.contains(_msgSender()) && _msgSender() != s_profitProvider) {
            revert InvestmentFund__OperationNotAllowed(_msgSender());
        }
        if (_amount == 0) {
            revert InvestmentFund__ZeroProfitProvided();
        }

        Block memory blockData = Block(uint128(block.number), uint128(block.timestamp));

        uint256 currentTotalIncome = s_totalIncome;
        uint256 newTotalIncome = currentTotalIncome + _amount;
        uint256 totalInvestment = s_investmentNft.getTotalInvestmentValue();
        uint256 initialCarryFee;
        if (currentTotalIncome >= totalInvestment) {
            initialCarryFee = MathUpgradeable.mulDiv(_amount, LOWEST_CARRY_FEE, BASIS_POINT_DIVISOR);
            s_payouts.push(Payout(_amount, blockData, true, true));
            _snapshotTreasuryCarryInvestors(s_payouts.length - 1);
        } else {
            if (newTotalIncome > totalInvestment) {
                uint256 profitAboveBreakeven = newTotalIncome - totalInvestment;
                initialCarryFee = MathUpgradeable.mulDiv(profitAboveBreakeven, LOWEST_CARRY_FEE, BASIS_POINT_DIVISOR);

                s_payouts.push(Payout(_amount - profitAboveBreakeven, blockData, false, true));
                s_payouts.push(Payout(profitAboveBreakeven, blockData, true, true));
                _snapshotTreasuryCarryInvestors(s_payouts.length - 1);

                emit BreakevenReached(totalInvestment);
            } else {
                s_payouts.push(Payout(_amount, blockData, false, true));

                if (newTotalIncome == totalInvestment) {
                    emit BreakevenReached(totalInvestment);
                }
            }
        }

        s_totalIncome = newTotalIncome;

        emit ProfitProvided(address(this), _amount, initialCarryFee, blockData.number);

        if (_unlockPayouts) {
            unlockPayouts(s_payouts.length - 1);
        }

        _transferFrom(s_currency, _msgSender(), address(this), _amount);

        if (initialCarryFee > 0) {
            _carryFeeDistribution(initialCarryFee);
        }

        if (_assetReturnBps > 0) {
            s_investmentNft.applyAssetReturn(_assetReturnBps);
        }
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function collectCarryToTreasury(uint256 payoutIndex, uint256 count) external onlyOwner nonReentrant {
        if (count == 0) revert InvestmentFund__ZeroCollectCount();
        if (payoutIndex >= s_payouts.length) revert InvestmentFund__PayoutIndexTooHigh();

        Payout memory payoutData = s_payouts[payoutIndex];
        if (s_carryCollected[payoutIndex]) revert InvestmentFund__CarryAlreadyCollected();

        uint256 investorCount = s_payoutInvestors[payoutIndex].length;
        if (!payoutData.inProfit || investorCount == 0) revert InvestmentFund__CarryCollectionNotRequired();
        if (payoutData.blockData.number >= block.number) revert InvestmentFund__CarryNotReady();

        uint256 cursor = s_carryCollectionCursor[payoutIndex];
        uint256 end = cursor + count;
        if (end > investorCount) {
            end = investorCount;
        }

        uint256 fee;
        for (uint256 i = cursor; i < end; ) {
            fee += _payoutCarryFee(payoutData, s_payoutInvestors[payoutIndex][i]);
            unchecked {
                i++;
            }
        }

        s_carryCollectionCursor[payoutIndex] = end;
        if (end == investorCount) {
            s_carryCollected[payoutIndex] = true;
        }

        if (fee > 0) {
            _transfer(s_currency, s_treasuryWallet, fee);
        }

        emit CarryCollectedToTreasury(payoutIndex, fee, cursor, end);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function closeFund() external override onlyAllowedStates onlyOwner {
        currentState = LibFund.STATE_CLOSED;
        emit FundClosed();
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setStakingWlth(address _stakingWlth) external override onlyOwner {
        if (_stakingWlth == address(0)) {
            revert InvestmentFund__StakingForDiscountZeroAddress();
        }

        s_stakingWlth = IStakingForDiscount(_stakingWlth);
        emit StakingWlthSet(_stakingWlth);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setMaxPercentageWalletInvestmentLimit(
        uint256 _maxPercentageWalletInvestmentLimit
    ) external override onlyOwner {
        s_maxPercentageWalletInvestmentLimit = _maxPercentageWalletInvestmentLimit;
        emit MaxPercentageWalletInvestmentLimitSet(_maxPercentageWalletInvestmentLimit);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setMaxWalletInvestmentLimit(uint256 _maxWalletInvestmentLimit) external override onlyOwner {
        s_maxWalletInvestmentLimit = _maxWalletInvestmentLimit;
        emit MaxWalletInvestmentLimitSet(_maxWalletInvestmentLimit);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setMinimumInvestment(uint256 _minimumInvestment) external override onlyOwner {
        s_minimumInvestment = _minimumInvestment;
        emit MinimumInvestmentSet(_minimumInvestment);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setUnlocker(address _unlocker) external override onlyOwner {
        if (_unlocker == address(0)) {
            revert InvestmentFund__UnlockerZeroAddress();
        }

        s_unlocker = _unlocker;
        emit UnlockerSet(_unlocker);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setProfitProvider(address _profitProvider) external override onlyOwner {
        if (_profitProvider == address(0)) revert InvestmentFund__ProfitProviderZeroAddress();
        s_profitProvider = _profitProvider;
        emit ProfitProviderSet(_profitProvider);
    }

    function setBuybackAndBurnAddress(address _burnAddress) external override onlyOwner {
        if (_burnAddress == address(0)) revert InvestmentFund__BurnZeroAddress();
        s_burnAddress = _burnAddress;
        emit BuybackAndBurnAddressSet(_burnAddress);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function increaseCapTo(uint256 _cap) external onlyOwner {
        if (_cap <= s_cap) revert InvestmentFund__InvalidInvestmentCap();
        s_cap = _cap;
        emit CapIncreased(_cap);
    }

    function decreaseCapTo(uint256 _cap) external onlyOwner {
        if (_cap >= s_cap) revert InvestmentFund__InvalidInvestmentCap();
        uint256 totalInvestment = s_investmentNft.getTotalInvestmentValue();
        if (_cap < totalInvestment) revert InvestmentFund__InvalidInvestmentCap();
        s_cap = _cap;
        emit CapDecreased(_cap);
    }

    /**
     * @notice Reopens fund collection after cap has been increased
     * @dev Can only be called when in STATE_CAP_REACHED and total investment is below the new cap
     */
    function reopenFundsCollection() external onlyOwner {
        if (currentState != LibFund.STATE_CAP_REACHED) {
            revert InvestmentFund__CannotReopenFromCurrentState();
        }
        uint256 totalInvestment = s_investmentNft.getTotalInvestmentValue();
        if (totalInvestment >= s_cap) {
            revert InvestmentFund__TotalInvestmentAboveCap(totalInvestment);
        }
        currentState = LibFund.STATE_FUNDS_IN;
        emit FundsCollectionReopened();
    }

    function allowFunctionsInStates() external onlyOwner {
        allowFunction(LibFund.STATE_FUNDS_IN, this.invest.selector);
        allowFunction(LibFund.STATE_CAP_REACHED, this.addProject.selector);
        allowFunction(LibFund.STATE_CAP_REACHED, this.removeProject.selector);

        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.addProject.selector);
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.removeProject.selector);

        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, bytes4(keccak256("provideProfit(uint256,bool)")));
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, bytes4(keccak256("provideProfit(uint256,bool,uint256)")));

        emit FunctionsAllowed();
    }

    function withdrawInvestedFunds(address _wallet, uint256 _amount) external onlyOwner {
        uint256 _investmentWithdrawn = s_investmentWithdrawn;

        s_investmentWithdrawn = _amount + _investmentWithdrawn;
        emit InvestedFundsWithdrawn(_wallet, _amount);
        _transfer(s_currency, _wallet, _amount);
    }

    /**
     * @inheritdoc IProposal
     */
    function putProposalHash(uint256 _proposalId, bytes32 _keccakHash) external override {
        if (_msgSender() != s_proposalWriter && _msgSender() != owner()) {
            revert InvestmentFund__OperationNotAllowed(_msgSender());
        }
        if (_keccakHash == bytes32(0)) {
            revert InvestmentFund__ProposalHashZero();
        }
        if (s_proposals[_proposalId] != bytes32(0)) revert InvestmentFund__ProposalAlreadyExists();
        s_proposals[_proposalId] = _keccakHash;

        emit ProposalHashStored(_proposalId, _keccakHash);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function setProposalWriter(address _proposalWritter) external override onlyOwner {
        if (_proposalWritter == address(0)) revert InvestmentFund__ProposalWriterZeroAddress();
        address oldProposalWriter = s_proposalWriter;
        s_proposalWriter = _proposalWritter;

        emit ProposalWriterSet(oldProposalWriter, _proposalWritter);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function proposalWriter() external view override returns (address) {
        return s_proposalWriter;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function getPayoutsCount() external view returns (uint256) {
        return s_payouts.length;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function listProjects() external view returns (address[] memory) {
        return s_projects.values();
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function getProjectsCount() external view returns (uint256) {
        return s_projects.length();
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function isInProfit() external view returns (bool) {
        return s_totalIncome > s_investmentNft.getTotalInvestmentValue();
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function getDetails() external view returns (Details memory) {
        return
            Details(
                s_name,
                s_currency,
                address(s_investmentNft),
                s_treasuryWallet,
                s_genesisNftRevenue,
                s_lpPoolAddress,
                s_burnAddress,
                s_communityFund,
                s_managementFee,
                s_cap,
                s_investmentNft.getTotalInvestmentValue(),
                s_totalIncome,
                s_payouts,
                currentState,
                s_maxPercentageWalletInvestmentLimit,
                s_minimumInvestment
            );
    }

    /**
     * @inheritdoc IERC165Upgradeable
     */
    function supportsInterface(bytes4 _interfaceId) public view virtual override returns (bool) {
        return _interfaceId == type(IInvestmentFund).interfaceId || super.supportsInterface(_interfaceId);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function name() external view override returns (string memory) {
        return s_name;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function currency() external view override returns (address) {
        return s_currency;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function unlocker() external view override returns (address) {
        return s_unlocker;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function investmentNft() external view override returns (address) {
        return address(s_investmentNft);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function stakingWlth() external view override returns (address) {
        return address(s_stakingWlth);
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function treasuryWallet() external view override returns (address) {
        return s_treasuryWallet;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function genesisNftRevenue() external view override returns (address) {
        return s_genesisNftRevenue;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function lpPoolAddress() external view override returns (address) {
        return s_lpPoolAddress;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function burnAddress() external view override returns (address) {
        return s_burnAddress;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function managementFee() external view override returns (uint16) {
        return s_managementFee;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function communityFund() external view override returns (address) {
        return s_communityFund;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function cap() external view override returns (uint256) {
        return s_cap;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function totalIncome() external view override returns (uint256) {
        return s_totalIncome;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function nextPayoutToUnlock() external view override returns (uint256) {
        return s_nextPayoutToUnlock;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function userTotalWithdrawal(address _wallet) external view override returns (uint256) {
        return s_userTotalWithdrawal[_wallet];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function userNextPayout(address _wallet) external view override returns (uint256) {
        return s_userNextPayout[_wallet];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function carryCollected(uint256 payoutIndex) external view returns (bool) {
        return s_carryCollected[payoutIndex];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function carryCollectionCursor(uint256 payoutIndex) external view returns (uint256) {
        return s_carryCollectionCursor[payoutIndex];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function payoutInvestorCount(uint256 payoutIndex) external view returns (uint256) {
        return s_payoutInvestors[payoutIndex].length;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function maxPercentageWalletInvestmentLimit() external view override returns (uint256) {
        return s_maxPercentageWalletInvestmentLimit;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function maxWalletInvestmentLimit() external view override returns (uint256) {
        return s_maxWalletInvestmentLimit;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function minimumInvestment() external view override returns (uint256) {
        return s_minimumInvestment;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function payouts() external view override returns (Payout[] memory) {
        return s_payouts;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function payout(uint256 _index) external view override returns (Payout memory) {
        return s_payouts[_index];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function profitProvider() external view override returns (address) {
        return s_profitProvider;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function investmentWithdrawn() external view override returns (uint256) {
        return s_investmentWithdrawn;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function whitelistPeriodEnd() external view override returns (uint256) {
        return s_whitelistPeriodEnd;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function whitelistInvestmentAmount() external view override returns (uint256) {
        return s_whitelistInvestmentAmount;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function isInvestmentWhitelisted(address _wallet) external view returns (bool) {
        return s_whitelistAllocationLimit[_wallet] > 0;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function unallocatedWhitelistRemaining() external view returns (uint256) {
        return s_unallocatedWhitelistRemaining;
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function whitelistAllocationLimit(address _wallet) external view returns (uint256) {
        return s_whitelistAllocationLimit[_wallet];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function whitelistPersonalConsumed(address _wallet) external view returns (uint256) {
        return s_whitelistPersonalConsumed[_wallet];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function getWhitelistInvestmentBounds(
        address investor
    )
        external
        view
        returns (
            uint256 minAmount,
            uint256 maxAmount,
            bool isWhitelisted,
            uint256 personalRemaining,
            uint256 unallocatedRemaining
        )
    {
        minAmount = s_minimumInvestment;
        unallocatedRemaining = s_unallocatedWhitelistRemaining;
        isWhitelisted = s_whitelistAllocationLimit[investor] > 0;

        uint256 allocationLimit = s_whitelistAllocationLimit[investor];
        uint256 personalConsumed = s_whitelistPersonalConsumed[investor];
        personalRemaining = allocationLimit > personalConsumed ? allocationLimit - personalConsumed : 0;

        if (isWhitelisted) {
            maxAmount = personalRemaining + unallocatedRemaining;
        } else {
            maxAmount = unallocatedRemaining;
        }

        uint256 totalInvestment = s_investmentNft.getTotalInvestmentValue();
        if (totalInvestment >= s_cap) {
            maxAmount = 0;
        } else {
            uint256 fundRemaining = s_cap - totalInvestment;
            if (maxAmount > fundRemaining) {
                maxAmount = fundRemaining;
            }
        }

        if (investor != owner()) {
            uint256 walletValue = s_investmentNft.getInvestmentValue(investor);
            uint256 limitByPercent = (s_cap * s_maxPercentageWalletInvestmentLimit) / BASIS_POINT_DIVISOR;
            uint256 effectiveLimit = s_maxWalletInvestmentLimit > 0 ? s_maxWalletInvestmentLimit : limitByPercent;
            if (walletValue >= effectiveLimit) {
                maxAmount = 0;
            } else {
                uint256 walletRemaining = effectiveLimit - walletValue;
                if (maxAmount > walletRemaining) {
                    maxAmount = walletRemaining;
                }
            }
        }

        if (maxAmount > 0 && maxAmount < minAmount) {
            maxAmount = 0;
        }
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function isInvestmentWhitelistPeriodActive() public view returns (bool) {
        return _isWhitelistPeriodActive();
    }

    /**
     * @inheritdoc IProposal
     */
    function getProposalHash(uint256 _proposalId) external view override returns (bytes32) {
        return s_proposals[_proposalId];
    }

    /**
     * @inheritdoc IInvestmentFund
     */
    function getAvailableFundsDetails(
        address _account
    ) public view returns (uint256 _amount, uint256 _carryFee, uint256 _nextUserPayoutIndex) {
        _nextUserPayoutIndex = s_userNextPayout[_account];
        uint256 nextPayoutIndex = s_nextPayoutToUnlock;

        if (_nextUserPayoutIndex >= nextPayoutIndex) {
            return (0, 0, _nextUserPayoutIndex);
        }

        for (uint256 i = _nextUserPayoutIndex; i < nextPayoutIndex; ) {
            Payout memory payoutData = s_payouts[i];
            if (s_payoutInvestors[i].length > 0 && !s_carryCollected[i]) {
                return (_amount, _carryFee, i);
            }
            if (payoutData.inProfit) {
                uint256 userIncomeBeforeCarryFee = _calculateUserIncomeInBlock(
                    payoutData.value,
                    _account,
                    payoutData.blockData
                );

                uint256 carryFeeSize = _getCarryFeeSize(_account, payoutData.blockData.number);

                _amount +=
                    userIncomeBeforeCarryFee -
                    MathUpgradeable.mulDiv(userIncomeBeforeCarryFee, carryFeeSize, BASIS_POINT_DIVISOR);

                if (!s_carryCollected[i] && carryFeeSize > LOWEST_CARRY_FEE) {
                    carryFeeSize -= LOWEST_CARRY_FEE;
                    _carryFee += MathUpgradeable.mulDiv(userIncomeBeforeCarryFee, carryFeeSize, BASIS_POINT_DIVISOR);
                }
            } else {
                _amount += _calculateUserIncomeInBlock(payoutData.value, _account, payoutData.blockData);
            }
            unchecked {
                i++;
            }
        }
        return (_amount, _carryFee, nextPayoutIndex);
    }

    function unlockPayouts(uint256 _index) private {
        uint payoutsCount = s_payouts.length;
        uint256 nextPayout = s_nextPayoutToUnlock;

        if (nextPayout >= payoutsCount) {
            revert InvestmentFund__NoPayoutToUnclock();
        }
        if (_index < nextPayout) {
            revert InvestmentFund__PayoutIndexTooLow();
        }
        if (_index >= payoutsCount) {
            revert InvestmentFund__PayoutIndexTooHigh();
        }

        for (uint256 i = nextPayout; i <= _index; ) {
            s_payouts[i].locked = false;
            unchecked {
                i++;
            }
        }

        s_nextPayoutToUnlock = _index + 1;
        emit PayoutsUnlocked(nextPayout, _index);
    }

    function _initializeStates() private {
        allowFunction(LibFund.STATE_FUNDS_IN, this.addProject.selector);
        allowFunction(LibFund.STATE_FUNDS_IN, this.removeProject.selector);
        allowFunction(LibFund.STATE_FUNDS_IN, this.invest.selector);
        allowFunction(LibFund.STATE_FUNDS_IN, this.stopCollectingFunds.selector);
        allowFunction(LibFund.STATE_CAP_REACHED, this.deployFunds.selector);

        allowFunction(LibFund.STATE_FUNDS_IN, this.deployFundsToProject.selector);
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.deployFundsToProject.selector);

        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, bytes4(keccak256("provideProfit(uint256,bool)")));
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, bytes4(keccak256("provideProfit(uint256,bool,uint256)")));
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.unlockPayoutsTo.selector);
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.withdraw.selector);
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.closeFund.selector);

        allowFunction(LibFund.STATE_FUNDS_IN, this.addProject.selector);
        allowFunction(LibFund.STATE_FUNDS_IN, this.removeProject.selector);

        allowFunction(LibFund.STATE_CAP_REACHED, this.addProject.selector);
        allowFunction(LibFund.STATE_CAP_REACHED, this.removeProject.selector);

        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.addProject.selector);
        allowFunction(LibFund.STATE_FUNDS_DEPLOYED, this.removeProject.selector);
    }

    function _invest(address _investor, uint256 _amount) internal {
        uint256 fee = (uint256(_amount) * s_managementFee) / BASIS_POINT_DIVISOR;

        // Skip treasury transfer when fee is zero
        if (fee > 0) {
            _transferFrom(s_currency, _investor, s_treasuryWallet, fee);
        }
        _transferFrom(s_currency, _investor, address(this), _amount - fee);
        s_investmentNft.mint(_investor, _amount);

        emit Invested(_investor, s_currency, _amount, fee);
    }

    function _snapshotTreasuryCarryInvestors(uint256 payoutIndex) private {
        address[] memory investors = s_investmentNft.getInvestors();
        uint256 length = investors.length;
        if (length == 0) {
            s_carryCollected[payoutIndex] = true;
            return;
        }
        for (uint256 i; i < length; ) {
            s_payoutInvestors[payoutIndex].push(investors[i]);
            unchecked {
                i++;
            }
        }
    }

    function _payoutCarryFee(Payout memory payoutData, address account) private view returns (uint256) {
        uint256 userIncomeBeforeCarryFee = _calculateUserIncomeInBlock(
            payoutData.value,
            account,
            payoutData.blockData
        );
        uint256 carryFeeSize = _getCarryFeeSize(account, payoutData.blockData.number);
        if (carryFeeSize <= LOWEST_CARRY_FEE) {
            return 0;
        }
        return
            MathUpgradeable.mulDiv(
                userIncomeBeforeCarryFee,
                carryFeeSize - LOWEST_CARRY_FEE,
                BASIS_POINT_DIVISOR
            );
    }

    function _carryFeeDistribution(uint256 _carryFee) internal virtual {
        _transfer(s_currency, s_treasuryWallet, (_carryFee * 68) / 100);
        _transfer(s_currency, s_genesisNftRevenue, (_carryFee * 12) / 100);
        _transfer(s_currency, s_lpPoolAddress, (_carryFee * 99) / 1000);
        _transfer(s_currency, s_burnAddress, (_carryFee * 99) / 1000);
        _transfer(s_currency, s_communityFund, (_carryFee * 2) / 1000);
    }

    /**
     * @dev Returns carry fee in basis points for account in timestamp
     */
    function _getCarryFeeSize(address _account, uint256 _blockNumber) private view returns (uint256) {
        return
            MathUpgradeable.max(
                LibFund.DEFAULT_CARRY_FEE -
                    s_stakingWlth.calculateDiscountForPastInvestmentValue(_account, address(this), _blockNumber),
                LOWEST_CARRY_FEE
            );
    }

    function _calculateUserIncomeInBlock(
        uint256 _income,
        address _account,
        Block memory _blockData
    ) private view returns (uint256) {
        (uint256 userValue, uint256 totalValue) = s_investmentNft.getPastParticipation(_account, _blockData.number);
        if (totalValue > 0) {
            return (_income * userValue) / totalValue;
        } else {
            return 0;
        }
    }

    function _isWhitelistPeriodActive() private view returns (bool) {
        return s_whitelistPeriodEnd > 0 && block.timestamp < s_whitelistPeriodEnd;
    }

    function _isWalletWhitelisted(address _wallet) private view returns (bool) {
        return s_whitelistAllocationLimit[_wallet] > 0;
    }

    function _clearWhitelistState() private {
        uint256 length = s_whitelistedWalletSet.length();
        for (uint256 i = length; i > 0; ) {
            unchecked {
                i--;
            }
            address wallet = s_whitelistedWalletSet.at(i);
            s_whitelistAllocationLimit[wallet] = 0;
            s_whitelistPersonalConsumed[wallet] = 0;
            s_whitelist[wallet] = false;
            s_whitelistedWalletSet.remove(wallet);
        }
    }

    function _setWhitelistAllocations(
        address[] calldata _wallets,
        uint256[] calldata _amounts
    ) private returns (uint256 totalAllocation) {
        if (_wallets.length != _amounts.length || _wallets.length == 0) {
            revert InvestmentFund__InvalidWhitelistConfiguration();
        }

        _clearWhitelistState();
        totalAllocation = 0;

        for (uint256 i = 0; i < _wallets.length; ) {
            address wallet = _wallets[i];
            uint256 amount = _amounts[i];
            if (wallet == address(0) || amount == 0 || amount < s_minimumInvestment) {
                revert InvestmentFund__InvalidWhitelistConfiguration();
            }

            totalAllocation += amount;
            s_whitelistAllocationLimit[wallet] = amount;
            s_whitelistPersonalConsumed[wallet] = 0;
            s_whitelist[wallet] = true;
            s_whitelistedWalletSet.add(wallet);

            unchecked {
                i++;
            }
        }

        if (totalAllocation > s_cap) revert InvestmentFund__InvalidWhitelistConfiguration();

        s_whitelistInvestmentAmount = totalAllocation;
        s_unallocatedWhitelistRemaining = s_cap - totalAllocation;
    }

    function _applyWhitelistInvestment(address investor, uint256 _amount) private {
        if (_amount < s_minimumInvestment) revert InvestmentFund__InvestmentTooLow();

        uint256 allocationLimit = s_whitelistAllocationLimit[investor];
        if (_isWalletWhitelisted(investor)) {
            uint256 personalRemaining = allocationLimit > s_whitelistPersonalConsumed[investor]
                ? allocationLimit - s_whitelistPersonalConsumed[investor]
                : 0;
            uint256 fromPersonal = _amount <= personalRemaining ? _amount : personalRemaining;
            uint256 fromUnallocated = _amount - fromPersonal;

            if (fromUnallocated > s_unallocatedWhitelistRemaining) {
                revert InvestmentFund__InvalidWhitelistInvestmentAmount(
                    _amount,
                    personalRemaining + s_unallocatedWhitelistRemaining
                );
            }

            s_whitelistPersonalConsumed[investor] += fromPersonal;
            s_unallocatedWhitelistRemaining -= fromUnallocated;
        } else {
            if (_amount > s_unallocatedWhitelistRemaining) {
                revert InvestmentFund__InvalidWhitelistInvestmentAmount(
                    _amount,
                    s_unallocatedWhitelistRemaining
                );
            }

            s_unallocatedWhitelistRemaining -= _amount;
        }
    }

    // New variables must be appended before the gap for upgrade safety
    uint256 internal s_maxWalletInvestmentLimit;
    uint256 private s_whitelistPeriodEnd;
    uint256 private s_whitelistInvestmentAmount;
    mapping(address => bool) private s_whitelist;
    uint256 private s_unallocatedWhitelistRemaining;
    mapping(address => uint256) private s_whitelistAllocationLimit;
    mapping(address => uint256) private s_whitelistPersonalConsumed;
    EnumerableSetUpgradeable.AddressSet private s_whitelistedWalletSet;

    mapping(uint256 => address[]) private s_payoutInvestors;
    mapping(uint256 => uint256) private s_carryCollectionCursor;
    mapping(uint256 => bool) private s_carryCollected;

    uint256[32] private __gap;
}
