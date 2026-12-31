# EX-74 Firebird Vault verified source excerpts (Etherscan V2 chainid 137)

Contract `Vault` at `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e`; solc `v0.6.12+commit.27d51765`, optimizer on (runs=999999). Runtime bytecode hash recorded in `evidence/code_hashes.json` `0x6cec1dd8fe671066d66eec118cc41ab03b1b8e83ca459dc8999e4cae2d45dbc4` (22,528 B), identical at blocks 99453000, 99465144, 99465274.

## VaultBase._deposit — first deposit ignores pre-existing `_pool`
```solidity
function _deposit(
    address _mintTo,
    uint256 _pool,
    uint256 _amount
  ) internal returns (uint256 _shares) {
    basedToken.safeTransferFrom(msg.sender, address(this), _amount);
    if (earnBefore) {
      earn();
    }
    uint256 _after = balance();
    _amount = _after.sub(_pool); // additional check for deflationary tokens
    require(depositLimit == 0 || _amount <= depositLimit, ">depositLimit");
    require(_amount > 0, "no token");

    if (totalSupply() == 0) {
      _shares = _amount;
    } else {
      _shares = (_amount.mul(totalSupply())).div(_pool);
    }

    _minterBlock = keccak256(abi.encodePacked(tx.origin, block.number));
    _mint(_mintTo, _shares);
    if (!earnBefore) {
      earn();
    }
  }

  // Used to swap any borrowed reserve over the debt limit to liquidate to 'token'
  function harvest(address reserve, uint256 amount) external override _non_reentrant_ {
    require(msg.sender == controller, "!controller");
    require(reserve != address(basedToken), "basedToken");
    IERC20(reserve).safeTransfer(controller, amount);
  }

  function harvestStrategy(address _strategy) external override _non_reentrant_ {
    if (!openHarvest) {
      require(msg.sender == governance || msg.sender == vaultMaster.bank(address(this)) || msg.sender == vaultMaster.bankMaster(), "!governance && !bank");
    }
    IController(controller).harvestStrategy(_strategy);
  }

  function harvestAllStrategies() external overrid
```

## VaultBase.withdrawFor — pro-rata output + same-block guard + checkContract
```solidity
function withdrawFor(
    address _account,
    uint256 _shares,
    uint256 _min_output_amount
  ) external returns (uint256 _output_amount);

  function harvestStrategy(address _strategy) external;

  function harvestAllStrategies() external;
}

interface IVaultMaster {
  event UpdateBank(address bank, address vault);
  event UpdateVault(address vault, bool isAdd);
  event UpdateController(address controller, bool isAdd);
  event UpdateStrategy(address strategy, bool isAdd);
  event LogNewGovernance(address governance);

  function bankMaster() external view returns (address);

  function bank(address) external view returns (address);

  function isVault(address) external view returns (bool);

  function isController(address) external view returns (bool);

  function isStrategy(address) external view returns (bool);

  function slippage(address) external view returns (uint256);

  function convertSlippage(address _input, address _output) external view returns (uint256);

  function reserveFund() external view returns (address);

  function performanceReward() external view returns (address);

  function performanceFee() external view returns (uint256);

  function gasFee() external view returns (uint256);

  function withdrawalProtectionFee() external view returns (uint256);
}

interface IController {
  function vault() external view returns (IVault);

  function getStrategyCount() external view returns (uint256);

  function strategies(uint256 _stratId)
    external
    view
    returns (
      address _strategy,
      uint256 _quota,
      uint256 _percent
    );

  function getBestStrategy() external view returns (address _strategy);

  function want() external view returns (address);

  function balanceOf() external view returns (uint256);

  function withdraw_fee(uint256 _amount) external view retur
```

## balance / pendingCompound / getPricePerFullShare
```solidity
function balance() public view override returns (uint256 _balance) {
    _balance = basedToken.balanceOf(address(this)).add(IController(controller).balanceOf()).sub(pendingCompound());
  }

  function setGovernance(address _governance) external onlyGovernance {
    governance = _governance;
    emit LogNewGovernance(governance);
  }

  function setTimelock(address _timelock) external onlyTimelock {
    timelock = _timelock;
    emit LogNewTimelock(timelock);
  }

  function setCont
```

## checkContract / _minterBlock / _non_reentrant_
```solidity
modifier checkContract(address _account) {
    if (!acceptContractDepositor && !whitelistedContract[_account] && _account != vaultMaster.bank(address(this)) && _account != vaultMaster.bankMaster()) {
      require(!address(_account).isContract() && _account == tx.origin, "contract not support");
    }
    _;
  }

  modifier _non_reentrant_() {
    require(!_mutex, "reentry");
    _mutex = true;
    _;
    _mutex = false;
  }

  modifier onlyGovernance() {
    require(msg.sender == governance, "!governance");
    _;
  }

  modifier onlyTimelock() {
    require(msg.sender == timelock, "!timelock");
    _;
  }

  function setAcceptContractDepositor(bool _acceptContractDepositor) external onlyGovernance {
    acceptContractDepositor = _acceptContractDepositor;
  }

  function whitelistContract(address _contract) external onlyGovernance {
    whitelistedContract[_contract] = true;
  }

  function unwhitelistContract(address _contract) external onlyGovernance {
    whitelistedContract[_contract] = false;
  }

  function setPauseDeposit(bool _depositPaused) external onlyGovernance {
    depositPaused = _depositPaused;
  }

  function setPauseWithdraw(bool _withdrawPaused) external onlyGovernance {
    withdrawPaused = _withdrawPaused;
  }

  function cap() external view override returns (uint256) {
    return totalDepositCap;
  }

  function getVaultMaster() external view override returns (address) {
    return address(vaultMaster);

```
