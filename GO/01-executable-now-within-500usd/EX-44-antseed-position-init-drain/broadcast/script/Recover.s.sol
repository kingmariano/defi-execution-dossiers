// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AntseedDrainer} from "../src/AntseedDrainer.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envAddress(string calldata) external view returns (address);
    function addr(uint256) external view returns (address);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

/// @notice Rescue/exit path if a batch fails after deployment.
///         Use: DRAINER_ADDRESS=0x... forge script script/Recover.s.sol:RecoverScript --rpc-url "$RPC_URL" [--broadcast]
///         Only withdraws all USDC/ANTS held by the helper back to the owner (sender).
contract RecoverScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    function run() external {
        require(block.chainid == 8453, "wrong chain id (need Base 8453)");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        address drainer = vm.envAddress("DRAINER_ADDRESS");
        require(drainer.code.length > 0, "no code at drainer");
        vm.startBroadcast(pk);
        AntseedDrainer(drainer).withdrawAll(sender);
        vm.stopBroadcast();
    }
}
