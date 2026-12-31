// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
interface Vm { function createSelectFork(string calldata, uint256) external returns (uint256); function prank(address) external; function expectRevert(bytes calldata) external; }
interface IERC20 { function balanceOf(address) external view returns (uint256); }
interface IStrat { function harvest() external; }
contract ContractCaller { function go(address s) external { IStrat(s).harvest(); } }
contract Negatives {
  Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
  address constant GHOGVAULT_STRAT = 0x05974c4fD29c05906cE08891DE502AEb859FCCc8;
  address constant HOG_STRAT = 0xA5dFe9fB3E56845c31cd9C086a604aD86cb57e52;
  address constant OS = 0xb1e25689D55734FD3ffFc939c4C3Eb52DFf8A794;
  address constant ATTACKER = 0x00000000000000000000000000000000000A11cE;
  event log_named_uint(string key, uint256 val);
  function test_contract_caller_reverts() public {
    vm.createSelectFork("https://sonic-rpc.publicnode.com", 84793680);
    ContractCaller c = new ContractCaller();
    vm.expectRevert(bytes("!contract"));
    c.go(HOG_STRAT);
  }
  function test_no_deposit_harvest_callfee() public {
    vm.createSelectFork("https://sonic-rpc.publicnode.com", 84793680);
    uint256 beforeBal = IERC20(OS).balanceOf(ATTACKER);
    vm.prank(ATTACKER); IStrat(HOG_STRAT).harvest();
    uint256 afterBal = IERC20(OS).balanceOf(ATTACKER);
    emit log_named_uint("no_deposit_callfee_OS", afterBal-beforeBal);
  }
  function test_ghogvault_harvest_reverts() public {
    vm.createSelectFork("https://sonic-rpc.publicnode.com", 84793680);
    vm.prank(ATTACKER);
    vm.expectRevert(bytes("BaseV1Router: INSUFFICIENT_A_AMOUNT"));
    IStrat(GHOGVAULT_STRAT).harvest();
  }
}
