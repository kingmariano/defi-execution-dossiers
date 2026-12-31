// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IMokeeV3C {
    function claimInheritance(address _owner) external;
    function getPlan(address) external view returns (bool,uint256,uint256,uint256,uint256,bool,uint256,bool,address,uint256);
    function challengePeriod() external view returns (uint256);
    function paused() external view returns (bool);
}

contract Claim is Script {
    address constant SIM_OWNER = address(0xA11CE);
    address constant SIM_HEIR = address(0xB0B);

    function vaultAddr() internal view returns (address) {
        address env = vm.envOr("VAULT_ADDRESS", address(0));
        if (env != address(0)) return env;
        if (block.chainid == 8453) return 0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089;
        if (block.chainid == 56) return 0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73;
        if (block.chainid == 1) return 0x2B343FE5d93B92939Ebf26EDBe7f248f5e029695;
        revert("ABORT: unsupported chainId; set VAULT_ADDRESS");
    }

    function run() external {
        IMokeeV3C m = IMokeeV3C(vaultAddr());
        uint256 hpk = vm.envOr("HEIR_PRIVATE_KEY", uint256(0));
        address heir;
        address owner;
        if (hpk == 0) {
            heir = SIM_HEIR;
            owner = vm.envOr("OWNER_ADDRESS", SIM_OWNER);
        } else {
            heir = vm.addr(hpk);
            owner = vm.envOr("OWNER_ADDRESS", address(0));
            require(owner != address(0), "ABORT: OWNER_ADDRESS env required for claim broadcast");
        }
        require(!m.paused(), "ABORT: paused");
        (bool active, uint256 natBal,,, uint256 triggeredAt, bool triggered, , bool frozen, , ) = m.getPlan(owner);
        require(active, "ABORT: no active plan");
        require(!frozen, "ABORT: plan frozen");
        require(triggered, "ABORT: plan not triggered");
        require(natBal > 0, "ABORT: plan nativeBalance is zero");
        uint256 cp = m.challengePeriod();
        if (hpk == 0 && vm.envOr("SIM_WARP_TO_CHALLENGE", false)) vm.warp(triggeredAt + cp + 1);
        require(block.timestamp >= triggeredAt + cp, "ABORT: 120s challenge period not over");
        console2.log("chainId", block.chainid);
        console2.log("vault", address(m));
        console2.log("owner", owner);
        console2.log("heir", heir);
        console2.log("plan.nativeBalance", natBal);
        console2.log("triggeredAt", triggeredAt);
        console2.log("challengePeriod", cp);
        if (hpk == 0) vm.startBroadcast(heir); else vm.startBroadcast(hpk);
        m.claimInheritance(owner);
        vm.stopBroadcast();
    }
}
