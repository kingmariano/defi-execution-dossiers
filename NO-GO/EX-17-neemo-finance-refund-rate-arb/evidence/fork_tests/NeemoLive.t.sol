// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {ArbExecutor} from "../src/ArbExecutor.sol";
interface IERC20 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); }
interface IRefund { function refundStatus() external view returns (bool,uint256,uint256,uint256); }
interface Vm { function prank(address) external; function snapshotState() external returns (uint256); function revertToState(uint256) external returns (bool); function createSelectFork(string calldata, uint256) external returns (uint256); }
contract NeemoLiveTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address constant NS = 0xc67476893C166c537afd9bc6bc87b3f228b44337;
    address constant REFUND = 0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6;
    address constant POOL = 0xA220915d382D249FCD60E340cCD26958B17345cA;
    address constant VELO = 0xD756D54Ec07eb0dfd136c0D5749Cd22b67310066;
    address constant WHALE = 0xA0b7108f28b4449354152334E14140b7A6d2070B;
    ArbExecutor uni;
    ArbExecutor velo;
    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    function setUp() public {
        uni = new ArbExecutor(POOL);
        velo = new ArbExecutor(VELO);
        vm.prank(WHALE);
        IERC20(ASTR).transfer(address(this), 180000e18);
        IERC20(ASTR).approve(address(uni), type(uint256).max);
        IERC20(ASTR).approve(address(velo), type(uint256).max);
    }
    function _bal() internal view returns (uint256) { return IERC20(ASTR).balanceOf(address(this)); }
    function test_positive_2000() public {
        uint256 beforeA = _bal();
        (bool okAct,,,) = IRefund(REFUND).refundStatus();
        uint256 mgrBefore = IERC20(ASTR).balanceOf(REFUND);
        (uint256 profit, uint256 nsOut) = uni.execute(2000e18, 0);
        uint256 afterA = _bal();
        uint256 mgrAfter = IERC20(ASTR).balanceOf(REFUND);
        emit log_named_uint("active", okAct ? 1 : 0);
        emit log_named_uint("ns_bought", nsOut);
        emit log_named_uint("astr_spent", 2000e18);
        emit log_named_uint("astr_received_refund", afterA - beforeA + 2000e18);
        emit log_named_uint("profit_wei", profit);
        emit log_named_uint("manager_astr_before", mgrBefore);
        emit log_named_uint("manager_astr_after", mgrAfter);
        require(profit > 0, "not profitable");
    }
    function test_optimize_uni() public {
        uint256[16] memory sizes = [uint256(100e18),200e18,500e18,1000e18,1300e18,1600e18,1800e18,1950e18,2000e18,2050e18,2100e18,2200e18,2500e18,3000e18,3500e18,4000e18];
        uint256 snap = vm.snapshotState();
        for (uint i=0;i<sizes.length;i++) {
            (bool ok, bytes memory ret) = address(uni).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[i], 0));
            if (ok) {
                (uint256 profit, uint256 nsOut) = abi.decode(ret, (uint256,uint256));
                emit log_named_uint("size_wei", sizes[i]);
                emit log_named_uint("profit_wei", profit);
                emit log_named_uint("nsOut", nsOut);
            } else {
                emit log_named_uint("size_failed_wei", sizes[i]);
            }
            vm.revertToState(snap);
        }
    }
    function test_second_loop_unprofitable() public {
        uni.execute(2000e18, 0);
        (bool ok, bytes memory ret) = address(uni).call(abi.encodeWithSignature("execute(uint256,uint256)", 2000e18, 0));
        emit log_named_uint("second_loop_success", ok ? 1 : 0);
        if (!ok && ret.length >= 68) {
            // Error(string) selector + offset + length + data
            assembly { ret := add(ret, 0x44) }
            emit log_named_string("second_loop_revert", string(ret));
        }
        require(!ok, "second loop unexpectedly profitable");
    }
    function test_velo_sizes() public {
        uint256[9] memory sizes = [uint256(10e18),25e18,50e18,100e18,200e18,300e18,500e18,800e18,1200e18];
        uint256 snap = vm.snapshotState();
        for (uint i=0;i<sizes.length;i++) {
            (bool ok, bytes memory ret) = address(velo).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[i], 0));
            if (ok) {
                (uint256 profit, uint256 nsOut) = abi.decode(ret, (uint256,uint256));
                emit log_named_uint("velo_size_wei", sizes[i]);
                emit log_named_uint("velo_profit_wei", profit);
                emit log_named_uint("velo_nsOut", nsOut);
            } else {
                emit log_named_uint("velo_size_failed_wei", sizes[i]);
            }
            vm.revertToState(snap);
        }
    }
 }
