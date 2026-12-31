// Verified via Etherscan V2 getSourceCode chainid=8453 address=0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F (Compiler v0.8.28+commit.7893614a)
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IIncentiveMarket {
    function owner() external view returns (address);
    function openIncentive() external view returns (address);
}

interface IIncentiveSafe {
    function isOwner(address account) external view returns (bool);
}

interface IIncentiveVaultFactory {
    function isPool(address account) external view returns (bool);
}

interface IIncentiveUsdc {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
}

/// @notice Premium rebate on opens for whitelisted buyers. The market calls
///         onOpen after minting a premium-paying open (Open, OpenStrategy);
///         this contract pays the buyer's bpsOf share of the fee-exclusive
///         premium back from its own USDC; buyers not on the list get nothing.
///         A dHEDGE vault (vaultFactory.isPool) with no rate of its own is
///         whitelisted at vaultBps without being listed.
///         The balance is the budget: when it runs dry rebates stop, and
///         topping it up is a plain USDC transfer. Governed by the market's
///         owner so there is one admin to rotate.
///
///         Rates are capped at MAX_BPS, and total payout per UTC day at
///         dailyCap6. Any signer of the owner Safe, or the keeper, may lower a
///         rate but never raise one, so a farmer is cut off without waiting on
///         a threshold. The keeper's rule (positions held 24h) is enforced
///         off-chain. Vaults are cut off together: zeroing one vault's bpsOf
///         leaves it on vaultBps.
///
///         `setup` may also set rates, but only while the market is
///         not using this contract: it loads the whitelist before the owner
///         attaches it, so a large list costs the Safe one transaction.
contract OpenIncentive {
    error Unauthorized();
    error InvalidConfiguration();
    error TransferFailed();

    uint256 internal constant BPS = 10_000;
    uint256 public constant MAX_BPS = 1_000;

    IIncentiveUsdc public immutable usdc;
    address public immutable market;
    address public immutable setup;
    IIncentiveVaultFactory public immutable vaultFactory; // dHEDGE PoolFactory; zero = vaults are not auto-whitelisted
    uint256 public vaultBps;
    uint256 public dailyCap6;
    address public keeper;
    mapping(address => uint256) public bpsOf;
    uint64 public currentDay;
    uint192 public spentToday6;

    event DailyCapSet(uint256 cap6);
    event KeeperSet(address keeper);
    event UserBpsSet(address indexed user, uint256 bps);
    event VaultBpsSet(uint256 bps);
    event Rebated(address indexed user, uint256 premium6, uint256 rebate6);
    event Withdrawn(address indexed to, uint256 amount6);

    constructor(
        IIncentiveUsdc _usdc,
        address _market,
        uint256 _dailyCap6,
        address _keeper,
        address _setup,
        IIncentiveVaultFactory _vaultFactory,
        uint256 _vaultBps
    ) {
        if (address(_usdc) == address(0) || _market == address(0) || _vaultBps > MAX_BPS) {
            revert InvalidConfiguration();
        }
        vaultFactory = _vaultFactory;
        vaultBps = _vaultBps;
        emit VaultBpsSet(_vaultBps);
        usdc = _usdc;
        market = _market;
        setup = _setup;
        dailyCap6 = _dailyCap6;
        keeper = _keeper;
        emit KeeperSet(_keeper);
    }

    modifier onlyOwner() {
        if (msg.sender != IIncentiveMarket(market).owner()) revert Unauthorized();
        _;
    }

    /// @notice Pays the rebate, clamped to what is left of today's cap and
    ///         of the budget.
    function onOpen(address user, uint256 premium6) external {
        if (msg.sender != market) revert Unauthorized();
        uint256 bps = bpsOf[user];
        if (bps == 0 && address(vaultFactory) != address(0) && vaultFactory.isPool(user)) bps = vaultBps;
        if (bps == 0) return;
        uint256 rebate6 = premium6 * bps / BPS;
        uint256 day = block.timestamp / 1 days;
        uint256 spent6 = day == currentDay ? spentToday6 : 0;
        uint256 left6 = dailyCap6 > spent6 ? dailyCap6 - spent6 : 0;
        if (rebate6 > left6) rebate6 = left6;
        uint256 balance6 = usdc.balanceOf(address(this));
        if (rebate6 > balance6) rebate6 = balance6;
        if (rebate6 == 0) return;
        currentDay = uint64(day);
        spentToday6 = uint192(spent6 + rebate6);
        if (!usdc.transfer(user, rebate6)) revert TransferFailed();
        emit Rebated(user, premium6, rebate6);
    }

    /// @notice Most USDC paid out per UTC day, all buyers together.
    function setDailyCap(uint256 cap6) external onlyOwner {
        dailyCap6 = cap6;
        emit DailyCapSet(cap6);
    }

    function setKeeper(address _keeper) external onlyOwner {
        keeper = _keeper;
        emit KeeperSet(_keeper);
    }

    /// @notice Sets buyers' rates; 0 removes them from the whitelist. The
    ///         owner, or setup before the
    ///         market uses this contract, may set any rate up to MAX_BPS; a
    ///         Safe signer or the keeper may only lower one.
    function setUserBps(address[] calldata users, uint256 bps) external {
        if (bps > MAX_BPS) revert InvalidConfiguration();
        bool canRaise = msg.sender == IIncentiveMarket(market).owner()
            || (msg.sender == setup && IIncentiveMarket(market).openIncentive() != address(this));
        if (!canRaise && msg.sender != keeper && !_isSafeSigner(msg.sender)) revert Unauthorized();
        for (uint256 i; i < users.length; ++i) {
            if (!canRaise && bps > bpsOf[users[i]]) revert Unauthorized();
            bpsOf[users[i]] = bps;
            emit UserBpsSet(users[i], bps);
        }
    }

    /// @notice Rate for dHEDGE vaults with no rate of their own; 0 stops the
    ///         automatic whitelist. Same roles as setUserBps.
    function setVaultBps(uint256 bps) external {
        if (bps > MAX_BPS) revert InvalidConfiguration();
        if (msg.sender != IIncentiveMarket(market).owner()) {
            if (bps > vaultBps || (msg.sender != keeper && !_isSafeSigner(msg.sender))) revert Unauthorized();
        }
        vaultBps = bps;
        emit VaultBpsSet(bps);
    }

    /// @dev False while the owner is an EOA: the gate degrades to owner-only.
    function _isSafeSigner(address account) private view returns (bool) {
        address owner = IIncentiveMarket(market).owner();
        if (owner.code.length == 0) return false;
        try IIncentiveSafe(owner).isOwner(account) returns (bool yes) {
            return yes;
        } catch {
            return false;
        }
    }

    /// @notice Pulls unused budget out; amount 0 withdraws the whole balance.
    function withdraw(address to, uint256 amount6) external onlyOwner {
        if (amount6 == 0) amount6 = usdc.balanceOf(address(this));
        if (!usdc.transfer(to, amount6)) revert TransferFailed();
        emit Withdrawn(to, amount6);
    }
}

