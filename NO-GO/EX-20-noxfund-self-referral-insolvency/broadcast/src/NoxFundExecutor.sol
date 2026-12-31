// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface INoxFund {
    function deposit(uint256 _amount, address _ref) external;
    function withdrawROI(uint256 _index) external;
    function withdrawPrincipal(uint256 _index) external;
    function withdrawReferral() external;
    function contractInfo() external view returns (uint256,uint256,uint256,uint256,uint256,uint256,uint256);
    function pendingROI(address _user, uint256 _index) external view returns (uint256, uint256);
    function timeUntilUnlock(address _user, uint256 _index) external view returns (uint256);
}

/// @notice One fresh address in the 7-level referral chain (plus big depositor).
contract NoxActor {
    INoxFund public constant FUND = INoxFund(0x433830E36585bdACC840E1caB419C4211bBf13f5);
    IERC20 public constant USDT = IERC20(0x55d398326f99059fF775485246999027B3197955);
    address public immutable owner;
    modifier onlyOwner() { require(msg.sender == owner, "not actor owner"); _; }

    constructor() { owner = msg.sender; }

    function deposit(uint256 amount, address ref) external onlyOwner {
        USDT.approve(address(FUND), type(uint256).max);
        FUND.deposit(amount, ref);
    }
    function withdrawReferral() external onlyOwner { FUND.withdrawReferral(); }
    function withdrawROI(uint256 index) external onlyOwner { FUND.withdrawROI(index); }
    function withdrawPrincipal(uint256 index) external onlyOwner { FUND.withdrawPrincipal(index); }
    function sweep(address to) external onlyOwner {
        uint256 b = USDT.balanceOf(address(this));
        if (b > 0) require(USDT.transfer(to, b), "sweep transfer failed");
    }
}

/// @notice Permissionless NoxFund self-referral chain + 45-day principal lock executor.
/// @dev Owner is the deploying EOA. After enter(), funds are locked in NoxFund for 45 days.
contract NoxFundExecutor {
    INoxFund public constant FUND = INoxFund(0x433830E36585bdACC840E1caB419C4211bBf13f5);
    IERC20 public constant USDT = IERC20(0x55d398326f99059fF775485246999027B3197955);
    uint256 public constant SETUP_COUNT = 7;
    uint256 public constant SETUP_AMOUNT = 1e18;
    uint256 public constant LOCK_PERIOD = 45 days;

    address public immutable owner;
    address[8] public act;
    NoxActor[8] private _actors;

    uint256 public enteredAt;
    uint256 public bigDeposit;

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }
    receive() external payable {}

    constructor() {
        owner = msg.sender;
        for (uint256 i = 0; i < 8; i++) {
            _actors[i] = new NoxActor();
            act[i] = address(_actors[i]);
        }
    }

    /// @notice All USDT must already be held by this executor. Executes 7 setup deposits + big deposit and pulls referrals to owner.
    function enter(uint256 bigAmount) external onlyOwner {
        require(enteredAt == 0, "already entered");
        require(bigAmount >= 1e18, "bigAmount below MIN_DEPOSIT");
        uint256 need = bigAmount + SETUP_COUNT * SETUP_AMOUNT;
        require(USDT.balanceOf(address(this)) >= need, "executor USDT insufficient");
        for (uint256 i = 0; i < 7; i++) {
            require(USDT.transfer(act[i], SETUP_AMOUNT), "setup transfer failed");
            address ref = i == 0 ? address(0) : act[i - 1];
            _actors[i].deposit(SETUP_AMOUNT, ref);
        }
        require(USDT.transfer(act[7], bigAmount), "big transfer failed");
        _actors[7].deposit(bigAmount, act[6]);
        for (uint256 i = 0; i < 7; i++) {
            _actors[i].withdrawReferral();
            _actors[i].sweep(owner);
        }
        enteredAt = block.timestamp;
        bigDeposit = bigAmount;
    }

    /// @notice Optional: call once per day (or any day) to claim ROI for all 8 actors and sweep to owner.
    function claimROI() external onlyOwner {
        require(enteredAt > 0, "not entered");
        for (uint256 i = 0; i < 8; i++) {
            try _actors[i].withdrawROI(0) {} catch {}
        }
        for (uint256 i = 0; i < 8; i++) {
            _actors[i].sweep(owner);
        }
    }

    /// @notice After 45 days: withdraw big principal (and ROI if available), try setup principals, sweep all USDT to owner.
    function exitAll() external onlyOwner {
        require(enteredAt > 0, "not entered");
        require(block.timestamp >= enteredAt + LOCK_PERIOD, "45-day principal lock active");
        _actors[7].withdrawPrincipal(0);
        for (uint256 i = 0; i < 7; i++) {
            try _actors[i].withdrawPrincipal(0) {} catch {}
        }
        for (uint256 i = 0; i < 8; i++) {
            _actors[i].sweep(owner);
        }
    }

    /// @notice Rescue any USDT sent to the executor (only before/after an aborted enter).
    function rescueUSDT(address to) external onlyOwner {
        require(to != address(0), "zero to");
        uint256 b = USDT.balanceOf(address(this));
        if (b > 0) require(USDT.transfer(to, b), "rescue failed");
    }
}
