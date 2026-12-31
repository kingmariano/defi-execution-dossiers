// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;
import {Test} from "forge-std/Test.sol";

interface IERC20 { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); }
interface IOpenIncentive { function bpsOf(address) external view returns(uint256); function vaultBps() external view returns(uint256); function dailyCap6() external view returns(uint256); function currentDay() external view returns(uint64); function spentToday6() external view returns(uint192); function onOpen(address,uint256) external; }
struct InstrumentId { address optionAsset; uint96 subId; }
interface IMarket {
  function bsBand(InstrumentId calldata) external view returns(uint256 lo,uint256 hi);
  function instruments(bytes32) external view returns(bool allowed,bool isCall,uint64 expiry,uint128 strike);
  function instrumentKey(InstrumentId calldata) external pure returns(bytes32);
  function submitIntent(uint8 kind, InstrumentId calldata instrument, uint256 amount, uint256 limit) external returns(uint256);
  function intents(uint256) external view returns(address user,uint8 kind,uint8 state,uint64 createdAt,uint16 feeBps,uint64 deadline,bytes32 key,uint256 amount,uint256 limit);
  function refundIntent(uint256 id) external;
}
interface IFactory { struct Asset { address asset; bool isDeposit; } function createFund(bool,address,string calldata,string calldata,string calldata,uint256,uint256,uint256,uint256,Asset[] calldata) external returns(address); function isPool(address) external view returns(bool); function isPaused() external view returns(bool); function getExitCooldown() external view returns(uint256); }
interface IPool { function deposit(address,uint256) external returns(uint256); function withdraw(uint256) external; function execTransaction(address,bytes calldata) external returns(bool); function balanceOf(address) external view returns(uint256); function totalSupply() external view returns(uint256); }
interface IOracle { function hasPrice(bytes32) external view returns(bool); function getUpdatedAt(bytes32) external view returns(uint256); function maxPriceAge() external view returns(uint256); }
interface IAH { function assetMaxPriceAge(address) external view returns(uint256); }

contract FreshTorosTest is Test {
  address constant MARKET=0xcC3f04C5AF8dFa03a829C5648d05AC3713A7c9b8;
  address constant INCENTIVE=0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F;
  address constant ORACLE=0x8fFa842026874259b47603fcB2394Dccb530A25C;
  address constant FACTORY=0x49Afe3abCf66CF09Fab86cb1139D8811C8afe56F;
  address constant USDC=0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
  address constant AH=0x559082da2Be5b23bF4339Fd610Cd4404Fe5f8013;
  address constant OPT_ETH=0x4BB4C3CDc7562f08e9910A0C7D8bB7e108861eB4;
  uint96 constant SUB_ETH=39614082287924319838578023168;
  address constant ATTACKER=address(0xBEEF);

  function _createPool() internal returns(address pool) {
    vm.prank(ATTACKER);
    IFactory.Asset[] memory a=new IFactory.Asset[](2);
    a[0]=IFactory.Asset(USDC,true); a[1]=IFactory.Asset(MARKET,false);
    pool=IFactory(FACTORY).createFund(true,ATTACKER,"attacker","Rebate Farm","FARM",0,0,0,0,a);
  }
  function test_fresh_state() public {
    InstrumentId memory inst=InstrumentId(OPT_ETH,SUB_ETH);
    bytes32 key=IMarket(MARKET).instrumentKey(inst);
    uint256 markAge=block.timestamp-IOracle(ORACLE).getUpdatedAt(key);
    uint256 ahAge=IAH(AH).assetMaxPriceAge(MARKET);
    emit log_named_uint("block.timestamp",block.timestamp);
    emit log_named_uint("mark updatedAt",IOracle(ORACLE).getUpdatedAt(key));
    emit log_named_uint("mark age",markAge);
    emit log_named_uint("assetMaxPriceAge(MARKET)",ahAge);
    emit log_named_uint("oracle.maxPriceAge",IOracle(ORACLE).maxPriceAge());
    emit log_named_uint("hasPrice",IOracle(ORACLE).hasPrice(key)?1:0);
    emit log_named_uint("vaultBps",IOpenIncentive(INCENTIVE).vaultBps());
    emit log_named_uint("dailyCap6",IOpenIncentive(INCENTIVE).dailyCap6());
    emit log_named_uint("currentDay",IOpenIncentive(INCENTIVE).currentDay());
    emit log_named_uint("spentToday6",IOpenIncentive(INCENTIVE).spentToday6());
    emit log_named_uint("incUSDC",IERC20(USDC).balanceOf(INCENTIVE));
    emit log_named_uint("factoryPaused",IFactory(FACTORY).isPaused()?1:0);
  }
  function test_create_pool_fresh() public {
    address pool=_createPool();
    emit log_named_address("pool",pool);
    assertTrue(IFactory(FACTORY).isPool(pool));
    assertEq(IOpenIncentive(INCENTIVE).bpsOf(pool),0);
    deal(USDC,ATTACKER,500e6,true);
    vm.startPrank(ATTACKER);
    IERC20(USDC).approve(pool,type(uint256).max);
    IPool(pool).deposit(USDC,500e6);
    vm.stopPrank();
    assertEq(IERC20(USDC).balanceOf(pool),500e6);
    emit log_named_uint("deposited",IERC20(USDC).balanceOf(pool));
  }
  function test_submit_intent_fresh() public {
    address pool=_createPool();
    deal(USDC,ATTACKER,500e6,true);
    vm.startPrank(ATTACKER);
    IERC20(USDC).approve(pool,type(uint256).max);
    IPool(pool).deposit(USDC,500e6);
    IPool(pool).execTransaction(USDC,abi.encodeWithSelector(IERC20.approve.selector,MARKET,type(uint256).max));
    InstrumentId memory inst=InstrumentId(OPT_ETH,SUB_ETH);
    (uint256 lo,uint256 hi)=IMarket(MARKET).bsBand(inst);
    emit log_named_uint("lo",lo); emit log_named_uint("hi",hi);
    uint256 perUnit=hi/2;
    uint256 amount=1e18;
    uint256 limit=amount*perUnit/1e30;
    emit log_named_uint("limit",limit);
    bytes memory data=abi.encodeWithSignature("submitIntent(uint8,(address,uint96),uint256,uint256)",uint8(0),inst,amount,limit);
    bool ok=IPool(pool).execTransaction(MARKET,data);
    vm.stopPrank();
    emit log_named_uint("submit ok",ok?1:0);
    assertTrue(ok);
  }
  function test_rebate_prank_market() public {
    address pool=_createPool();
    uint256 beforeBal=IERC20(USDC).balanceOf(pool);
    uint256 incBefore=IERC20(USDC).balanceOf(INCENTIVE);
    vm.prank(MARKET);
    IOpenIncentive(INCENTIVE).onOpen(pool,1000e6);
    emit log_named_uint("rebate",IERC20(USDC).balanceOf(pool)-beforeBal);
    emit log_named_uint("inc spent",incBefore-IERC20(USDC).balanceOf(INCENTIVE));
  }
  function test_cooldown() public {
    address pool=_createPool();
    deal(USDC,ATTACKER,500e6,true);
    vm.startPrank(ATTACKER);
    IERC20(USDC).approve(pool,type(uint256).max);
    IPool(pool).deposit(USDC,500e6);
    uint256 tokens=IPool(pool).balanceOf(ATTACKER);
    vm.expectRevert(bytes("dh11"));
    IPool(pool).withdraw(tokens);
    vm.stopPrank();
    vm.warp(block.timestamp+86400+1);
    vm.prank(ATTACKER);
    IPool(pool).withdraw(tokens);
    emit log_named_uint("postWithdrawBal",IERC20(USDC).balanceOf(pool));
  }
}
