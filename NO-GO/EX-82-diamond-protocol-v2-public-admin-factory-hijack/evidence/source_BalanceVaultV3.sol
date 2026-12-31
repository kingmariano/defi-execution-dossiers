// Sourcify exact_match source (Arbitrum 42161) for BalanceVaultV3 implementation 0xb864982af462db5e4f68f8abc3a4ed46b927b856

pragma solidity 0.7.6;
pragma experimental ABIEncoderV2;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeMath} from "@openzeppelin/contracts/math/SafeMath.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/SafeERC20.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "../interfaces/IBalanceVaultV3.sol";

contract BalanceVaultV3 is
    IBalanceVaultV3,
    ReentrancyGuardUpgradeable,
    OwnableUpgradeable
{
    using SafeMath for uint256;
    using SafeERC20 for IERC20;

    /// @inheritdoc IBalanceVaultV3
    bool public override isEmergency;

    /// @inheritdoc IBalanceVaultV3
    mapping(address => bool) public override supportTokens;

    /// @notice proxy deployer address, only owner and this address can call addWhiteFactory
    address public proxyDeployer;

    /// @inheritdoc IBalanceVaultV3
    mapping(address => mapping(address => uint256)) public override balances;

    /// @inheritdoc IBalanceVaultV3
    mapping(address => mapping(address => bool)) public override whiteFactories;

    /// @inheritdoc IBalanceVaultV3
    mapping(address => mapping(address => bool))
        public
        override userApproveFactories;

    /*=====================
     *       Events       *
     *====================*/

    event Deposit(address indexed account, address _token, uint256 amount);
    event Withdraw(address indexed account, address _token, uint256 amount);
    event TransferBalanceFromVault(
        address indexed account,
        address factory,
        address _token,
        uint256 amount
    );
    event TransferBalanceToVault(
        address indexed account,
        address factory,
        address _token,
        uint256 amount
    );
    event SetEmergencyState(address indexed account, bool state);
    event SetProxyDeployer(address indexed proxyDeployer);

    /*=====================
     *     Modifiers      *
     *====================*/

    /**
     * @dev can only be executed in non-emergency state
     */
    modifier notEmergency() {
        require(!isEmergency, "Invalid operation when in emergency");
        _;
    }

    /*=================
     *   Initialize   *
     *================*/

    /**
     * @notice constructor to init this implementation contract
     */
    constructor() {
        init();
    }

    function init() public initializer {
        __Ownable_init();
        __ReentrancyGuard_init();
    }

    /*==========================
     *   BalanceVault Functions  *
     *==========================*/

    /// @inheritdoc IBalanceVaultV3
    function setEmergencyState(bool _isEmergency) external override onlyOwner {
        isEmergency = _isEmergency;
        emit SetEmergencyState(msg.sender, _isEmergency);
    }

    /// @inheritdoc IBalanceVaultV3
    function addSupportToken(address _token) external override onlyOwner {
        require(_token != address(0), "Invalid address");
        supportTokens[_token] = true;
    }

    /// @inheritdoc IBalanceVaultV3
    function removeSupportToken(address _token) external override onlyOwner {
        require(
            IERC20(_token).balanceOf(address(this)) == 0,
            "non zero balance token"
        );
        supportTokens[_token] = false;
    }

    /// @inheritdoc IBalanceVaultV3
    function addWhiteFactory(address _factory, address _token)
        external
        override
    {
        require(
            msg.sender == proxyDeployer ||
            msg.sender == owner(),
            "Invalid sender"
        );
        require(
            _factory != address(0) &&
            supportTokens[_token],
            "Invalid address"
        );
        whiteFactories[_factory][_token] = true;
    }

    /// @inheritdoc IBalanceVaultV3
    function removeWhiteFactory(address _factory, address _token)
        external
        override
        onlyOwner
    {
        whiteFactories[_factory][_token] = false;
    }

    /// @inheritdoc IBalanceVaultV3
    function approve(address _factory, address _token) external override {
        require(whiteFactories[_factory][_token], "Invalid factory");
        userApproveFactories[msg.sender][_factory] = true;
    }

    /**
    * @notice set commitedProxyDeployer as proxyDeployer
    */
    function setProxyDeployer(address _proxyDeployer) external override onlyOwner {
        require(_proxyDeployer != address(0), "Invalid proxy deployer");
        proxyDeployer = _proxyDeployer;
        emit SetProxyDeployer(_proxyDeployer);
    }

    /// @inheritdoc IBalanceVaultV3
    function disapprove(address _factory, address _token) external override {
        require(whiteFactories[_factory][_token], "Invalid factory");
        userApproveFactories[msg.sender][_factory] = false;
    }

    /// @inheritdoc IBalanceVaultV3
    function getAccountBalance(address _account, address _token)
        external
        view
        override
        returns (uint256 balance)
    {
        require(supportTokens[_token], "Invalid token");
        return balances[_token][_account];
    }

    /// @inheritdoc IBalanceVaultV3
    function deposit(address _token, uint256 _amount)
        external
        override
        notEmergency
        nonReentrant
    {
        require(supportTokens[_token], "Invalid token");
        uint256 balanceBefore = IERC20(_token).balanceOf(address(this));
        IERC20(_token).safeTransferFrom(msg.sender, address(this), _amount);
        uint256 receivedAmount = IERC20(_token).balanceOf(address(this)).sub(
            balanceBefore
        );
        require(receivedAmount == _amount, "Unsafe receive");
        balances[_token][msg.sender] = balances[_token][msg.sender].add(
            _amount
        );
        emit Deposit(msg.sender, _token, _amount);
    }

    /// @inheritdoc IBalanceVaultV3
    function withdraw(address _token, uint256 _amount)
        external
        override
        notEmergency
        nonReentrant
    {
        require(supportTokens[_token], "Invalid token");
        require(balances[_token][msg.sender] >= _amount, "Balance not enough");
        balances[_token][msg.sender] = balances[_token][msg.sender].sub(
            _amount
        );
        uint256 balanceBefore = IERC20(_token).balanceOf(address(this));
        IERC20(_token).safeTransfer(msg.sender, _amount);
        uint256 transferredAmount = balanceBefore.sub(
            IERC20(_token).balanceOf(address(this))
        );
        require(transferredAmount == _amount, "Unsafe transfer");
        emit Withdraw(msg.sender, _token, _amount);
    }

    /// @inheritdoc IBalanceVaultV3
    function transferBalanceFromVault(
        address _account,
        address _token,
        uint256 _amount
    ) external override notEmergency nonReentrant {
        require(
            userApproveFactories[_account][msg.sender],
            "Disapproved factory"
        );
        require(supportTokens[_token], "Invalid token");
        require(whiteFactories[msg.sender][_token], "Invalid factory");
        require(balances[_token][_account] >= _amount, "Balance not enough");
        balances[_token][_account] = balances[_token][_account].sub(_amount);
        uint256 balanceBefore = IERC20(_token).balanceOf(address(this));
        IERC20(_token).safeTransfer(msg.sender, _amount);
        uint256 transferredAmount = balanceBefore.sub(
            IERC20(_token).balanceOf(address(this))
        );
        require(transferredAmount == _amount, "Unsafe transfer");
        emit TransferBalanceFromVault(_account, msg.sender, _token, _amount);
    }

    /// @inheritdoc IBalanceVaultV3
    function transferBalanceToVault(
        address _account,
        address _token,
        uint256 _amount
    ) external override nonReentrant {
        require(supportTokens[_token], "Invalid token");
        require(whiteFactories[msg.sender][_token], "Invalid factory");
        uint256 balanceBefore = IERC20(_token).balanceOf(address(this));
        IERC20(_token).safeTransferFrom(msg.sender, address(this), _amount);
        uint256 receivedAmount = IERC20(_token).balanceOf(address(this)).sub(
            balanceBefore
        );
        require(receivedAmount == _amount, "Unsafe receive");
        balances[_token][_account] = balances[_token][_account].add(_amount);
        emit TransferBalanceToVault(_account, msg.sender, _token, _amount);
    }

    /// @inheritdoc IBalanceVaultV3
    function sweep(address _token, uint256 _amount)
        external
        override
        onlyOwner
    {
        // Can't be used to steal what this Vault is protecting
        require(!supportTokens[_token], "unsupported token only");
        IERC20(_token).safeTransfer(msg.sender, _amount);
    }
}
