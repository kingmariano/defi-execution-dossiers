// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../src/WeldDrainer.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

contract PreAge {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external {
        require(block.chainid == 2222, "chainId != 2222");
        require(keccak256(bytes(vm.envString("CONFIRM_BROADCAST"))) == keccak256(bytes("YES")), "set CONFIRM_BROADCAST=YES");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        WeldDrainer d = new WeldDrainer();
        d.preAge();
        vm.stopBroadcast();
    }
}
