// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import {Vm} from "./Common.sol";
import {InoAttack} from "../src/InoAttack.sol";
contract Deploy {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    function run() external returns (address addr) {
        bool confirm = vm.envOr("CONFIRM_BROADCAST", false);
        if (confirm) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
        } else {
            address sender = vm.envAddress("ATTACKER_ADDRESS");
            vm.startBroadcast(sender);
        }
        InoAttack a = new InoAttack();
        vm.stopBroadcast();
        addr = address(a);
    }
}
