// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../src/WeldDrainer.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envAddress(string calldata) external view returns (address);
    function envString(string calldata) external view returns (string memory);
    function envOr(string calldata, uint256) external view returns (uint256);
    function envOr(string calldata, string calldata) external view returns (string memory);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

contract Execute {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external {
        require(block.chainid == 2222, "chainId != 2222");
        require(keccak256(bytes(vm.envString("CONFIRM_BROADCAST"))) == keccak256(bytes("YES")), "set CONFIRM_BROADCAST=YES");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address drainer = vm.envAddress("DRAINER_ADDRESS");
        address recipient = vm.envAddress("RECIPIENT");
        uint256 fee = vm.envOr("BRIDGE_FEE_WEI", uint256(4_000_000_000_000_000_000)); // 4 KAVA default
        string memory step = vm.envOr("STEP", string("all"));

        vm.startBroadcast(pk);
        WeldDrainer d = WeldDrainer(drainer);
        if (eq(step, "all") || eq(step, "execute")) d.executeAtMaturity();
        if (eq(step, "all") || eq(step, "exit")) d.exitToAxlUSDC();
        if (eq(step, "all") || eq(step, "bridge")) d.bridgeToEthereum{value: fee}(recipient, fee);
        vm.stopBroadcast();
    }

    function eq(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }
}
