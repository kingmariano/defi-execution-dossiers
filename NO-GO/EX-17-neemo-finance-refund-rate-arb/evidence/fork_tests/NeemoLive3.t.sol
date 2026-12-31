// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {V2Executor} from "../src/V2Executor.sol";
interface Vm3 { function prank(address) external; function snapshotState() external returns (uint256); function revertToState(uint256) external returns (bool); }
interface IERC20z { function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); }
contract NeemoLive3Test {
    Vm3 constant vm = Vm3(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address constant WHALE = 0xA0b7108f28b4449354152334E14140b7A6d2070B;
    event log_named_uint(string key, uint256 val);
    function test_v2_opt() public {
        V2Executor ex = new V2Executor(0xd818B4DE18E7d657e24E7398631fE4Bc60F7810E, 3);
        vm.prank(WHALE); IERC20z(ASTR).transfer(address(this), 10000e18);
        IERC20z(ASTR).approve(address(ex), type(uint256).max);
        uint256 snap = vm.snapshotState();
        uint256[8] memory sizes = [uint256(40e18),50e18,55e18,60e18,65e18,70e18,80e18,90e18];
        for (uint i=0;i<sizes.length;i++) {
            (bool ok, bytes memory ret) = address(ex).call(abi.encodeWithSignature("execute(uint256,uint256)", sizes[i], 0));
            if (ok) { (uint256 p,) = abi.decode(ret,(uint256,uint256)); emit log_named_uint("size",sizes[i]); emit log_named_uint("profit",p); }
            vm.revertToState(snap);
        }
    }
}
