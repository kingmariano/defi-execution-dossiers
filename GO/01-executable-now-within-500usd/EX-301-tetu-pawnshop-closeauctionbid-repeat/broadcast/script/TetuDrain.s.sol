// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";
import {TetuAtomicDeployer} from "../src/TetuPawnshopDrain.sol";

/// @notice Deploys TetuAtomicDeployer in ONE transaction. Its constructor executes the
///         complete Balancer-flashloan-funded drain and forwards all profit tokens to the sender.
/// Reads PRIVATE_KEY from env only; never prints or stores it.
contract TetuDrainScript is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address owner = vm.addr(pk);
        vm.startBroadcast(pk);
        TetuAtomicDeployer deployer = new TetuAtomicDeployer();
        vm.stopBroadcast();
        console2.log("atomic_deployer", address(deployer));
        console2.log("beneficiary", owner);
    }
}
