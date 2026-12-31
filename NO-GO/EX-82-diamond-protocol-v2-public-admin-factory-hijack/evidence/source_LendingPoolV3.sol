// Sourcify exact_match source (Arbitrum 42161) for LendingPoolV3 implementation 0x191fd9fca876d45ddf9d87c2f0055f2a5b6ae6b3

pragma solidity 0.7.6;
pragma experimental ABIEncoderV2;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeMath} from "@openzeppelin/contracts/math/SafeMath.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/SafeERC20.sol";
import "../interfaces/ILendingPoolV3.sol";
import "../interfaces/IInterestModel.sol";
import "../storage/LendingPoolV3Storage.sol";

contract LendingPoolV3 is
    ERC20Upgradeable,
    OwnableUpgradeable,
    ReentrancyGuardUpgradeable,
    ILendingPoolV3,
    LendingPoolV3Storage
{
    using SafeMath for uint256;
    using SafeERC20 for IERC20;

    /*=====================
     *       Events       *
     *====================*/

    event Deposit(
        address indexed account,
        uint256 amountDeposited,
        uint256 shareMinted
    );

    event Withdraw(
        address indexed account,
        uint256 amountWithdrawn,
        uint256 shareBurned
    );

    event Borrow(
        uint256 indexed borrowId,
        address indexed account,
        uint256 borrowAmount
    );

    event RepayBorrow(
        uint256 indexed borrowId,
        address indexed account,
        uint256 borrowAmount,
        uint256 repayAmount
    );

    event AccrueInterest(
        uint256 totalBorrows,
        uint256 borrowIndexNew,
        uint256 accumulatedFee,
        uint256 cash,
        uint256 totalSupply
    );

    event CollectFee(uint256 amount);

    constructor(
        string memory _tokenName,
        string memory _tokenSymbol,
        address _want,
        address _interestModel
    ) {
        init(
            _tokenName,
            _tokenSymbol,
            _want,
            _interestModel
        );
    }

    /**
     * @dev function to init the lending pool
     * @param _tokenName name of the share given to depositors of this lending pool
     * @param _tokenSymbol symbol of the share given to depositors of this lending pool
     * @param _want want token address
     * @param _interestModel interest model address;
     */
    function init(
        string memory _tokenName,
        string memory _tokenSymbol,
        address _want,
        address _interestModel
    ) public initializer {
        __ERC20_init(_tokenName, _tokenSymbol);
        __Ownable_init();
        __ReentrancyGuard_init();
        
        want = _want;
        interestModel = _interestModel;
        lastInterestUpdateTimestamp = block.timestamp;

        performanceFee = 1000;
        borrowIndex = 1e18;
    }

    /*==========================
     *   Internal Functions  *
     *==========================*/

    /**
     * @notice a view version of accureInterest, will calculate how much interest should accumulated
     */
    function calculateInterest() internal view returns (uint256 totalBorrowsNew, uint256 borrowIndexNew, uint256 accumulatedFeeNew) {
        uint256 currentBlockTime = block.timestamp;
        uint256 timeDiff = currentBlockTime.sub(lastInterestUpdateTimestamp);

        uint256 borrowsPrior = totalBorrows;
        uint256 borrowIndexPrior = borrowIndex;

        uint256 borrowRate = getBorrowRate();

        uint256 interestAccumulated = borrowsPrior
            .mul(borrowRate)
            .mul(timeDiff)
            .div(1e18);
        uint256 fee = interestAccumulated.mul(performanceFee).div(BPS);

        totalBorrowsNew = interestAccumulated.add(borrowsPrior);
        borrowIndexNew = borrowIndexPrior
            .mul(borrowRate)
            .mul(timeDiff)
            .div(1e18)
            .add(borrowIndexPrior);
        accumulatedFeeNew = accumulatedFee.add(fee);

        return (totalBorrowsNew, borrowIndexNew, accumulatedFeeNew);
    }

    /**
     * @notice calculate how much interest accumulated and update the variables
     */
    function accrueInterest() internal {
        uint256 currentBlockTime = block.timestamp;
        uint256 timeDiff = currentBlockTime.sub(lastInterestUpdateTimestamp);

        if (timeDiff != 0) {
            (
                uint256 totalBorrowsNew,
                uint256 borrowIndexNew,
                uint256 accumulatedFeeNew
            ) = calculateInterest();
            lastInterestUpdateTimestamp = currentBlockTime;
            borrowIndex = borrowIndexNew;
            totalBorrows = totalBorrowsNew;
            accumulatedFee = accumulatedFeeNew;
            emit AccrueInterest(totalBorrows, borrowIndexNew, accumulatedFee, getCash(), totalSupply());
        }
    }

    /*==========================
     *   External Functions  *
     *==========================*/

    /// @inheritdoc ILendingPoolV3
    function setPerformanceFee(uint256 _performanceFee)
        external
        override
        onlyOwner
    {
        require(2000 >= _performanceFee, "Invalid performanceFee");
        performanceFee = _performanceFee;
    }

    /// @inheritdoc ILendingPoolV3
    function addWhitelist(address _whitelistAddress)
        external
        override
        onlyOwner
    {
        whitelist[_whitelistAddress] = true;
    }

    /// @inheritdoc ILendingPoolV3
    function removeWhitelist(address _whitelistAddress)
        external
        override
        onlyOwner
    {
        whitelist[_whitelistAddress] = false;
    }

    /// @inheritdoc ILendingPoolV3
    function getCash() public view override returns (uint256) {
        return IERC20(want).balanceOf(address(this));
    }

    /// @inheritdoc ILendingPoolV3
    function getBorrowRate() public view override returns (uint256) {
        return
            IInterestModel(interestModel).getBorrowRate(
                getCash(),
                totalBorrows,
                accumulatedFee
            );
    }

    /// @inheritdoc ILendingPoolV3
    function getLendingRate() public view override returns (uint256) {
        return
            IInterestModel(interestModel).getLendingRate(
                getCash(),
                totalBorrows,
                accumulatedFee
            );
    }

    /// @inheritdoc ILendingPoolV3
    function exchangeRateStored() public view override returns (uint256) {
        uint256 _totalSupply = totalSupply();
        if (_totalSupply == 0) {
            return 1e18;
        } else {
            uint256 totalCash = getCash();
            uint256 totalAsset = totalCash.add(totalBorrows).sub(accumulatedFee);
            uint256 exchangeRate = totalAsset.mul(1e18).div(_totalSupply);

            return exchangeRate;
        }
    }

    /// @inheritdoc ILendingPoolV3
    function getEstimatedExchangeRate()
        external
        view
        override
        returns (uint256)
    {
        uint256 _totalSupply = totalSupply();
        if (_totalSupply == 0) {
            return 1e18;
        } else {
            uint256 totalCash = getCash();
            (uint256 totalBorrowsNew, , uint256 accumulatedFeeNew) = calculateInterest();
            uint256 totalAsset = totalCash.add(totalBorrowsNew).sub(accumulatedFeeNew);
            uint256 exchangeRate = totalAsset.mul(1e18).div(_totalSupply);

            return exchangeRate;
        }
    }

    /// @inheritdoc ILendingPoolV3
    function deposit(uint256 _amount) external override nonReentrant {
        accrueInterest();
        uint256 exchangeRate = exchangeRateStored();
        IERC20(want).safeTransferFrom(msg.sender, address(this), _amount);
        uint256 mintShare = _amount.mul(1e18).div(exchangeRate);
        _mint(msg.sender, mintShare);
        emit Deposit(msg.sender, _amount, mintShare);
    }

    /// @inheritdoc ILendingPoolV3
    function withdraw(uint256 _share) external override nonReentrant {
        accrueInterest();
        uint256 exchangeRate = exchangeRateStored();
        uint256 withdrawAmount = _share.mul(exchangeRate).div(1e18);
        require(withdrawAmount <= getCash(), "Insufficient Balance");
        _burn(msg.sender, _share);
        IERC20(want).safeTransfer(msg.sender, withdrawAmount);
        emit Withdraw(msg.sender, withdrawAmount, _share);
    }

    /// @inheritdoc ILendingPoolV3
    function borrow(uint256 _amount)
        external
        override
        nonReentrant
        returns (uint256 borrowId)
    {
        require(whitelist[msg.sender], "Not in whitelist");
        require(getCash() >= _amount, "Borrow amount exceed cash");
        accrueInterest();
        totalBorrows = totalBorrows.add(_amount);

        uint256 borrowId = _nextBorrowId;
        accountBorrows[msg.sender][borrowId].principal = _amount;
        accountBorrows[msg.sender][borrowId].interestIndex = borrowIndex;
        _nextBorrowId = _nextBorrowId.add(1);
        IERC20(want).safeTransfer(msg.sender, _amount);

        emit Borrow(borrowId, msg.sender, _amount);
        return borrowId;
    }

    /// @inheritdoc ILendingPoolV3
    function getBorrowAmount(address _vault, uint256 _borrowId)
        public
        view
        override
        returns (uint256)
    {
        BorrowSnapshot storage borrowSnapshot = accountBorrows[_vault][
            _borrowId
        ];
        if (borrowSnapshot.principal == 0) {
            return 0;
        }
        uint256 currentBlockTime = block.timestamp;
        uint256 timeDiff = currentBlockTime.sub(lastInterestUpdateTimestamp);
        uint256 latestBorrowIndex = borrowIndex;
        if (timeDiff > 0) {
            (, latestBorrowIndex,) = calculateInterest();
        }
        uint256 principalTimesIndex = borrowSnapshot.principal.mul(
            latestBorrowIndex
        );
        return principalTimesIndex.div(borrowSnapshot.interestIndex);
    }

    /// @inheritdoc ILendingPoolV3
    function repayBorrow(
        uint256 _amount,
        address _vault,
        uint256 _borrowId
    ) external override nonReentrant {
        require(
            whitelist[msg.sender] || getBorrowAmount(msg.sender, _borrowId) > 0,
            "Not valid repayer"
        );
        accrueInterest();
        uint256 accountBorrowsPrev = getBorrowAmount(_vault, _borrowId);
        uint256 repayAmount = accountBorrowsPrev > _amount
            ? _amount
            : accountBorrowsPrev;
        uint256 accountBorrowsNew = accountBorrowsPrev.sub(repayAmount);
        // in case interest is not exactly precise
        uint256 totalBorrowsNew = repayAmount > totalBorrows
            ? 0
            : totalBorrows.sub(repayAmount);

        IERC20(want).safeTransferFrom(
            msg.sender,
            address(this),
            repayAmount
        );

        accountBorrows[_vault][_borrowId].principal = accountBorrowsNew;
        accountBorrows[_vault][_borrowId].interestIndex = borrowIndex;
        totalBorrows = totalBorrowsNew;

        emit RepayBorrow(_borrowId, msg.sender, accountBorrowsPrev, _amount);
    }

    /// @inheritdoc ILendingPoolV3
    function sweep(address _token, uint256 _amount)
        external
        override
        onlyOwner
    {
        require(want != _token, "can't sweep want token");
        IERC20(_token).safeTransfer(msg.sender, _amount);
    }

    /// @inheritdoc ILendingPoolV3
    function collectFee(uint256 _amount) external override onlyOwner{
        require(accumulatedFee >= _amount, "Collect amount exceed accumulated fee");
        require(getCash() >= _amount, "Collect amount exceed cash");
        accumulatedFee = accumulatedFee.sub(_amount);
        IERC20(want).safeTransfer(owner(), _amount);
        emit CollectFee(_amount);
    }
}
