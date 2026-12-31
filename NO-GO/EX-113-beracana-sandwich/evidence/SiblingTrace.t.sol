// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;
import {Test, console2} from "forge-std/Test.sol";
interface IERC20 { function balanceOf(address) external view returns (uint256); }
interface IVaultX { function reinvest() external; function totalFunds() external view returns (uint256); function totalSupply() external view returns (uint256); }

contract SiblingTraceTest is Test {
    uint256 constant PIN = 30564265;
    address constant IBGT = 0xac03CABA51e17c86c921E1f6CBFBdC91F8BB2E6b;
    address constant WBERA = 0x6969696969696969696969696969696969696969;
    function setUp() public { vm.createSelectFork("https://rpc.berachain.com", PIN); }
    function _call(string memory tag, address v) internal {
        uint256 ib0 = IERC20(IBGT).balanceOf(v);
        uint256 w0 = IERC20(WBERA).balanceOf(v);
        console2.log("=== BEFORE", tag, v);
        console2.log("  vault iBGT", ib0);
        console2.log("  vault WBERA", w0);
        uint256 g0 = gasleft();
        IVaultX(v).reinvest();
        uint256 gu = g0 - gasleft();
        console2.log("  reinvest gas", gu);
        console2.log("  vault iBGT after", IERC20(IBGT).balanceOf(v));
        console2.log("  vault WBERA after", IERC20(WBERA).balanceOf(v));
    }
    function test_trace_1b0f_v3() public { _call("1b0f_vCANA_V3", 0x1B0FbC8a12B51b0fEc6b965a32BE449EA3243051); }
    function test_trace_4335_s5() public { _call("4335_vCANA_S5", 0x43356c9d76FBAe290d5e80A13a32fc0128ddf4c9); }
    function test_trace_740f_s1() public { _call("740f_s1", 0x740FEDa9Fd4f712c4BB24Fc602c9158Da8105706); }
    function test_trace_e57f_v2() public { _call("e57f_v2", 0xE57fD6aB3eC266b15fF8eB1692678341d97bF887); }
    function test_trace_68de_v1() public { _call("68de_v1", 0x68de03e6A8114DC053C9484e0f70377502E45417); }
    function test_trace_8045_v1g2() public { _call("8045_v1g2", 0x8045e2694b936D2342A2Ed926b76f47b31F541dA); }
}

contract SiblingTraceTest2 is SiblingTraceTest {
    function test_trace_0dd3_v1() public { _call("0dd3_v1", 0x0dD3443C86bD674A00DC90d900319FC89016f5CC); }
    function test_trace_dd0a_s6() public { _call("dd0a_s6", 0xDD0a122d047A5CE87CbA2d147EBb20139Ea72555); }
    function test_trace_2bb4_v5() public { _call("2bb4_v5", 0x2bb415F6431Ae3b10D250e304F01d5f3f808Fc0f); }
    function test_trace_9ad6_v5() public { _call("9ad6_v5", 0x9AD65438168D6469B848Bc9B7958C2aD8c44522B); }
    function test_trace_8045_dup() public { _call("8045_dup", 0x8045e2694b936D2342A2Ed926b76f47b31F541dA); }
}
