// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {ArbExecutor} from "../src/ArbExecutor.sol";
import {V2Executor} from "../src/V2Executor.sol";
interface IERC20x { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); }
interface Vm2 { function prank(address) external; function snapshotState() external returns (uint256); function revertToState(uint256) external returns (bool); }
contract NeemoLive2Test {
    Vm2 constant vm = Vm2(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address constant POOL = 0xA220915d382D249FCD60E340cCD26958B17345cA;
    address constant VELO = 0xD756D54Ec07eb0dfd136c0D5749Cd22b67310066;
    address constant WHALE = 0xA0b7108f28b4449354152334E14140b7A6d2070B;
    ArbExecutor uni; ArbExecutor velo;
    event log_named_uint(string key, uint256 val);
    event log_named_bytes(string key, bytes val);
    function setUp() public {
        uni = new ArbExecutor(POOL); velo = new ArbExecutor(VELO);
        vm.prank(WHALE);
        IERC20x(ASTR).transfer(address(this), 180000e18);
        IERC20x(ASTR).approve(address(uni), type(uint256).max);
        IERC20x(ASTR).approve(address(velo), type(uint256).max);
    }
    function test_fine_uni() public {
        uint256[13] memory sizes = [uint256(1650e18),1700e18,1725e18,1750e18,1775e18,1800e18,1810e18,1820e18,1825e18,1850e18,1875e18,1900e18,1925e18];
        uint256 snap = vm.snapshotState();
        for (uint i=0;i<sizes.length;i++) {
            (bool ok, bytes memory ret) = address(uni).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[i], 0));
            if (ok) { (uint256 p, uint256 n) = abi.decode(ret,(uint256,uint256)); emit log_named_uint("size",sizes[i]); emit log_named_uint("profit",p); emit log_named_uint("ns",n); }
            vm.revertToState(snap);
        }
    }
    function test_fine_velo() public {
        uint256[10] memory sizes = [uint256(1e18),2e18,3e18,5e18,7e18,10e18,12e18,15e18,20e18,30e18];
        uint256 snap = vm.snapshotState();
        for (uint i=0;i<sizes.length;i++) {
            (bool ok, bytes memory ret) = address(velo).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[i], 0));
            if (ok) { (uint256 p, uint256 n) = abi.decode(ret,(uint256,uint256)); emit log_named_uint("vsize",sizes[i]); emit log_named_uint("vprofit",p); emit log_named_uint("vns",n); }
            else { emit log_named_uint("vfail",sizes[i]); }
            vm.revertToState(snap);
        }
    }
    function test_gas() public {
        uint256 g0 = gasleft();
        ArbExecutor e = new ArbExecutor(POOL);
        emit log_named_uint("deploy_gas", g0 - gasleft());
        IERC20x(ASTR).approve(address(e), type(uint256).max);
        uint256 g1 = gasleft();
        e.execute(1820e18, 0);
        emit log_named_uint("execute_gas", g1 - gasleft());
        emit log_named_uint("velo_deploy_gas", 0);
    }
    function test_v2_pools() public {
        address[2] memory pairs = [0xd818B4DE18E7d657e24E7398631fE4Bc60F7810E, 0x5261ae3FC3Cc53f6Df36f37B11cf80b07FE2A366];
        uint256[2] memory fees = [uint256(3), uint256(3)];
        for (uint i=0;i<2;i++) {
            V2Executor ex = new V2Executor(pairs[i], fees[i]);
            IERC20x(ASTR).approve(address(ex), type(uint256).max);
            uint256 snap = vm.snapshotState();
            uint256[6] memory sizes = [uint256(2e18),5e18,10e18,20e18,50e18,100e18];
            for (uint j=0;j<sizes.length;j++) {
                (bool ok, bytes memory ret) = address(ex).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[j], 0));
                if (ok) { (uint256 p, uint256 n) = abi.decode(ret,(uint256,uint256)); emit log_named_uint("pair_idx", i); emit log_named_uint("size",sizes[j]); emit log_named_uint("profit",p); emit log_named_uint("ns",n); }
                else { emit log_named_uint("pair_fail_idx", i); emit log_named_uint("fail_size", sizes[j]); }
                vm.revertToState(snap);
            }
        }
    }
}
