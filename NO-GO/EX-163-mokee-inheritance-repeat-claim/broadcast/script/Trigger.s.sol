// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IMokeeV3T {
    function triggerInheritance(address _owner) external;
    function getPlan(address) external view returns (bool,uint256,uint256,uint256,uint256,bool,uint256,bool,address,uint256);
    function paused() external view returns (bool);
}

contract Trigger is Script {
    address constant SIM_OWNER = address(0xA11CE);

    function vaultAddr() internal view returns (address) {
        address env = vm.envOr("VAULT_ADDRESS", address(0));
        if (env != address(0)) return env;
        if (block.chainid == 8453) return 0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089;
        if (block.chainid == 56) return 0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73;
        if (block.chainid == 1) return 0x2B343FE5d93B92939Ebf26EDBe7f248f5e029695;
        revert("ABORT: unsupported chainId; set VAULT_ADDRESS");
    }

    function run() external {
        IMokeeV3T m = IMokeeV3T(vaultAddr());
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address owner = pk == 0 ? SIM_OWNER : vm.addr(pk);
        require(!m.paused(), "ABORT: paused");
        (bool active,, uint256 thrMin, uint256 lastCheckIn, , bool triggered, , bool frozen, , ) = m.getPlan(owner);
        require(active, "ABORT: no active plan for owner");
        require(!triggered, "ABORT: already triggered");
        require(!frozen, "ABORT: plan frozen");
        if (pk == 0 && vm.envOr("SIM_WARP_TO_TRIGGER", false)) vm.warp(lastCheckIn + thrMin * 60 + 1);
        require(block.timestamp >= lastCheckIn + thrMin * 60, "ABORT: inactivity threshold not reached yet");
        console2.log("chainId", block.chainid);
        console2.log("vault", address(m));
        console2.log("owner", owner);
        console2.log("lastCheckIn", lastCheckIn);
        console2.log("thresholdSeconds", thrMin * 60);
        console2.log("wait after this stage (seconds)", uint256(120));
        if (pk == 0) vm.startBroadcast(owner); else vm.startBroadcast(pk);
        m.triggerInheritance(owner);
        vm.stopBroadcast();
    }
}
