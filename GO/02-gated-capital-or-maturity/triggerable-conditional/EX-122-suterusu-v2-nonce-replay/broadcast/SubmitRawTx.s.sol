// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function envBytes32(string calldata) external view returns (bytes32);
    function envString(string calldata) external view returns (string memory);
    function envUint(string calldata) external view returns (uint256);
    function envBytes(string calldata) external view returns (bytes memory);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

/// Guarded generic sender for a pre-built calldata payload.
/// Reads PRIVATE_KEY from env; RPC_URL is supplied via --rpc-url "$RPC_URL".
/// Dry-run: forge script ... (without --broadcast) simulates only.
contract SubmitRawTx {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external {
        require(bytes(vm.envString("RPC_URL")).length > 0, "RPC_URL env required");
        uint256 pk = uint256(vm.envBytes32("PRIVATE_KEY"));
        address to = address(uint160(uint256(vm.envBytes32("TX_TO"))));
        uint256 value = vm.envUint("TX_VALUE");
        bytes memory data = vm.envBytes("TX_DATA");
        vm.startBroadcast(pk);
        (bool ok,) = to.call{value: value}(data);
        require(ok, "call failed");
        vm.stopBroadcast();
    }
}
