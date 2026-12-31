// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PausableUpgradeable.sol";
import "openzeppelin-contracts/token/ERC20/SafeERC20.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

import "./interfaces/IVooiStaking.sol";

/* ========== CUSTOM ERRORS ========== */

error CannotStakeZero();
error CannotWithdrawZero();
error CannotWithdrawStakingToken(address attemptedToken);
error WithdrawAmountExceedsBalance(uint256 amount, uint256 balance);
error WithdrawNotReady(uint256 currentTime, uint256 availableTime);
error NoWithdrawRequest();
error CooldownTooLong(uint256 requestedCooldown, uint256 maxCooldown);
error TransferNotAllowed();
error InvalidAddress();
error InsufficientRewardBuffer(uint256 required, uint256 available);

contract VooiStaking is IVooiStaking, ERC20PausableUpgradeable, ReentrancyGuardUpgradeable, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    /* ========== STATE VARIABLES ========== */

    IERC20 public stakingToken;
    uint256 public targetRewardApr;
    uint256 public rewardRate;
    uint256 public lastUpdateTime;
    uint256 public rewardPerTokenStored;
    uint256 public cooldownPeriod; 
    uint256 public rewardBuffer;
    uint256 public constant MAX_COOLDOWN = 90 days;

    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;
    
    struct WithdrawRequest {
        uint256 amount;
        uint256 availableTimestamp;
    }
    mapping(address => WithdrawRequest) public withdrawRequests;

    /* ========== INITIALIZER ========== */

    function initialize(address _owner, address _stakingToken) public initializer {
        if (_owner == address(0) || _stakingToken == address(0)) {
            revert InvalidAddress();
        }
        
        __ERC20_init("VooiStaking", "VS");
        
        __Pausable_init();
        
        __ERC20Pausable_init();
        
        __ReentrancyGuard_init();
        
        __Ownable_init(_owner);
        
        stakingToken = IERC20(_stakingToken);
        lastUpdateTime = block.timestamp;
        targetRewardApr = 0;
        rewardRate = 0;
        cooldownPeriod = 7 days;
    }

    /* ========== VIEWS ========== */

    function rewardPerToken() public view returns (uint256) {
        return rewardPerTokenStored + (block.timestamp - lastUpdateTime) * rewardRate;
    }

    function getAccumulatedReward(address account) public view override returns (uint256) {
        return (balanceOf(account) * (rewardPerToken() - userRewardPerTokenPaid[account])) / 1e18 + rewards[account];
    }

    function getWithdrawRequest(address account) public view returns (uint256 amount, uint256 availableTimestamp) {
        WithdrawRequest memory request = withdrawRequests[account];
        return (request.amount, request.availableTimestamp);
    }

    /* ========== MUTATIVE FUNCTIONS ========== */

    function stake(uint256 amount)
        external
        override
        nonReentrant
        updateReward(msg.sender)
        whenNotPaused
    {
        if (amount == 0) revert CannotStakeZero();

        stakingToken.safeTransferFrom(msg.sender, address(this), amount);
        (bool isValid, uint256 required, uint256 available) = _checkRewardBuffer(amount);
        if (!isValid) {
            revert InsufficientRewardBuffer(required, available);
        }
        _mint(msg.sender, amount);
        emit Staked(msg.sender, amount);
    }

    function withdraw(uint256 amount)
        public
        override
        nonReentrant
        updateReward(msg.sender)
        whenNotPaused
    {
        if (amount == 0) revert CannotWithdrawZero();
        if (amount > balanceOf(msg.sender)) revert WithdrawAmountExceedsBalance(amount, balanceOf(msg.sender));

        if (withdrawRequests[msg.sender].amount > 0) {
            withdrawRequests[msg.sender].amount += amount;
            withdrawRequests[msg.sender].availableTimestamp = block.timestamp + cooldownPeriod;
        } else {
            withdrawRequests[msg.sender] = WithdrawRequest({
                amount: amount,
                availableTimestamp: block.timestamp + cooldownPeriod
            });
        }

        _burn(msg.sender, amount);
        emit WithdrawRequested(msg.sender, amount, withdrawRequests[msg.sender].availableTimestamp);
    }

    function cancelWithdraw() external override nonReentrant updateReward(msg.sender) whenNotPaused {
        WithdrawRequest memory request = withdrawRequests[msg.sender];
        if (request.amount == 0) revert NoWithdrawRequest();

        delete withdrawRequests[msg.sender];
        (bool isValid, uint256 required, uint256 available) = _checkRewardBuffer(request.amount);
        if (!isValid) {
            revert InsufficientRewardBuffer(required, available);
        }
        _mint(msg.sender, request.amount);

        emit WithdrawCancelled(msg.sender, request.amount);
    }

    function claimWithdraw() external nonReentrant whenNotPaused {
        WithdrawRequest memory request = withdrawRequests[msg.sender];
        
        if (request.amount == 0) revert NoWithdrawRequest();
        if (block.timestamp < request.availableTimestamp) {
            revert WithdrawNotReady(block.timestamp, request.availableTimestamp);
        }

        uint256 amount = request.amount;
        delete withdrawRequests[msg.sender];

        stakingToken.safeTransfer(msg.sender, amount);
        
        emit Withdrawn(msg.sender, amount);
    }

    function compound() external nonReentrant updateReward(msg.sender) whenNotPaused {
        uint256 reward = rewards[msg.sender];
        if (reward > 0) {
            (bool isValid, uint256 required, uint256 available) = _checkRewardBuffer(reward);
            if (!isValid) {
                revert InsufficientRewardBuffer(required, available);
            }
            _compoundInternal(msg.sender, reward);
        }
    }

    function exit() external override updateReward(msg.sender) whenNotPaused {
        _tryCompound(msg.sender);
        
        uint256 balance = balanceOf(msg.sender);
        if (balance > 0) {
            withdraw(balance);
        }
    }

    /* ========== RESTRICTED FUNCTIONS ========== */

    function setRewardRate(uint256 rewardApr) external onlyOwner updateReward(address(0)) {
        targetRewardApr = rewardApr;
        _rebalance();
        emit RewardRateSet(rewardApr);
    }

    function setRewardBuffer(uint256 _rewardBuffer) external onlyOwner updateReward(address(0)) {
        rewardBuffer = _rewardBuffer;
        emit RewardBufferSet(_rewardBuffer);
    }

    function setCooldownPeriod(uint256 _cooldownPeriod) external onlyOwner {
        if (_cooldownPeriod > MAX_COOLDOWN) {
            revert CooldownTooLong(_cooldownPeriod, MAX_COOLDOWN);
        }
        cooldownPeriod = _cooldownPeriod;
        emit CooldownPeriodSet(_cooldownPeriod);
    }


    function recoverERC20(address tokenAddress, uint256 tokenAmount) external onlyOwner {
        if (tokenAddress == address(stakingToken)) revert CannotWithdrawStakingToken(tokenAddress);
        IERC20(tokenAddress).safeTransfer(owner(), tokenAmount);
        emit Recovered(tokenAddress, tokenAmount);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    /* ========== INTERNAL FUNCTIONS ========== */
    function _rebalance() internal {
        if (targetRewardApr > 0) {
            rewardRate = targetRewardApr * 1e18 / 365 days / 10000;
        } else {
            rewardRate = 0;
        }
    }

    function _update(address from, address to, uint256 amount) internal override {
        if (from != address(0) && to != address(0)) {
            revert TransferNotAllowed();
        }
        
        _updateRewardInternal(from);
        _updateRewardInternal(to);
        
        super._update(from, to, amount);
    }

    /* ========== MODIFIERS ========== */

    modifier updateReward(address account) {
        _updateRewardInternal(account);
        _;
    }

    function _updateRewardInternal(address account) internal {
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = block.timestamp;
        if (account != address(0)) {
            rewards[account] = getAccumulatedReward(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
    }

    function _tryCompound(address account) internal {
        uint256 reward = rewards[account];
        if (reward == 0) {
            return;
        }
        
        (bool isValid,,) = _checkRewardBuffer(reward);
        if (!isValid) {
            return;
        }
        
        _compoundInternal(account, reward);
    }

    function _compoundInternal(address account, uint256 reward) internal {
        rewards[account] = 0;
        _mint(account, reward);
        emit RewardCompounded(account, reward);
    }
    
    function _checkRewardBuffer(uint256 amountAdded) internal view returns (bool isValid, uint256 required, uint256 available) {
        if (targetRewardApr == 0) {
            return (true, 0, 0);
        }

        uint256 newTotalSupply = totalSupply() + amountAdded;
        uint256 contractBalance = stakingToken.balanceOf(address(this));
        
        if (contractBalance < newTotalSupply) {
            return (false, 0, 0);
        }

        required = (newTotalSupply * targetRewardApr * rewardBuffer) / (365 days * 10000);
        available = contractBalance - newTotalSupply;
        isValid = available >= required;
    }


    /* ========== EVENTS ========== */

    event RewardAdded(uint256 reward);
    event Staked(address indexed user, uint256 amount);
    event WithdrawRequested(address indexed user, uint256 amount, uint256 availableTimestamp);
    event WithdrawCancelled(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event RewardPaid(address indexed user, uint256 reward);
    event RewardCompounded(address indexed user, uint256 amount);
    event Recovered(address token, uint256 amount);
    event RewardRateSet(uint256 apr);
    event RewardBufferSet(uint256 buffer);
    event CooldownPeriodSet(uint256 cooldownPeriod);
}