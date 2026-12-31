// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function envAddress(string calldata) external view returns (address);
    function envBytes(string calldata) external view returns (bytes memory);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

/// @notice Guarded broadcaster for one pre-built ScroogeRouter swap calldata entry.
/// Reads TARGET, CALLDATA, EXPECTED_CHAIN_ID, PRIVATE_KEY and CONFIRM_BROADCAST from env.
/// Never contains a key. Refuses to run unless CONFIRM_BROADCAST=YES.
contract SweepScrooge {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external {
        require(
            keccak256(bytes(vm.envString("CONFIRM_BROADCAST"))) == keccak256(bytes("YES")),
            "Refusing: set CONFIRM_BROADCAST=YES"
        );
        uint256 expectedChainId = vm.envUint("EXPECTED_CHAIN_ID");
        require(block.chainid == expectedChainId, "wrong chain id");
        address target = vm.envAddress("TARGET");
        bytes memory data = vm.envBytes("CALLDATA");
        require(target.code.length > 0, "target has no code");
        require(data.length > 0, "empty calldata");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        (bool ok, bytes memory ret) = target.call(data);
        require(ok, string(ret));
        vm.stopBroadcast();
    }
}
