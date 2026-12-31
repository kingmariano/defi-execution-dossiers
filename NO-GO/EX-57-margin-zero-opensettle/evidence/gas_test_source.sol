// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.26;
import {Test} from "forge-std/Test.sol";
import {EX57Executor} from "../src/EX57Executor.sol";
contract GasTest is Test {
 receive() external payable {}
 function setUp() public { vm.createSelectFork("https://sonic-rpc.publicnode.com", 84437256); }
 function test_gas_executor() public {
   vm.deal(address(this), 1 ether);
   uint256 g0 = gasleft();
   EX57Executor ex = new EX57Executor();
   uint256 g1 = gasleft();
   uint256 p = ex.execute{value: 0.002 ether}();
   uint256 g2 = gasleft();
   emit log_named_uint("deploy_gas_upper", g0 - g1);
   emit log_named_uint("execute_gas_upper", g1 - g2);
   emit log_named_uint("netProfit_s_wei", p);
   require(p > 40e18, "profit");
 }
}
