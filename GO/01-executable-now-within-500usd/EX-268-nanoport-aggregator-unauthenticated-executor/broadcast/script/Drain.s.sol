// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {NanoPortDrainer} from "../src/NanoPortDrainer.sol";

/// @notice One-transaction atomic drain of NanoPort helper residuals on Base or Arbitrum.
/// Dry-run (default): forge script script/Drain.s.sol:DrainScript --rpc-url $RPC_URL --sender $SENDER
/// Broadcast (explicit): requires PRIVATE_KEY in env and --broadcast.
contract DrainScript is Script {
    address constant E46C = 0xe46cD81f44f83f599C5B1959F14EF37301bA9EF6;
    address constant B904 = 0xb9049427AA8AD8A82f91E6639cCA8EE4b8B55884;
    address constant F3CE = 0xf3CECfB9dcFf84EED2f13A634AAC1a506626cA56;

    function run() external {
        uint256 chainId = block.chainid;
        address[] memory targets;
        address usdc;
        address weth;
        if (chainId == 8453) {
            targets = new address[](3);
            targets[0] = E46C;
            targets[1] = B904;
            targets[2] = F3CE;
            usdc = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
            weth = 0x4200000000000000000000000000000000000006;
        } else if (chainId == 42161) {
            targets = new address[](2);
            targets[0] = E46C;
            targets[1] = B904;
            usdc = 0xaf88d065e77c8cC2239327C5EDb3A432268e5831;
            weth = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
        } else {
            revert("unsupported chain: use Base 8453 or Arbitrum 42161");
        }

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        if (pk != 0) {
            vm.startBroadcast(pk);
        } else {
            address sender = vm.envOr("SENDER", address(0x0000000000000000000000000000000000000711));
            vm.startBroadcast(sender);
        }
        new NanoPortDrainer(targets, usdc, weth);
        vm.stopBroadcast();
    }
}
