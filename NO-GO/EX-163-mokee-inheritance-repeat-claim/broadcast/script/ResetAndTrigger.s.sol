// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IMokeeV3R {
    function registerInheritance(address[] calldata _heirWallets, uint256[] calldata _sharePercents, uint256 _thresholdMinutes, address _nominee) external;
    function triggerInheritance(address _owner) external;
    function getPlan(address) external view returns (bool,uint256,uint256,uint256,uint256,bool,uint256,bool,address,uint256);
    function paused() external view returns (bool);
}

contract ResetAndTrigger is Script {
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
        IMokeeV3R m = IMokeeV3R(vaultAddr());
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address owner;
        address heir;
        if (pk == 0) {
            owner = SIM_OWNER;
            heir = vm.envOr("HEIR_ADDRESS", SIM_HEIR);
            vm.deal(owner, 100 ether);
        } else {
            owner = vm.addr(pk);
            heir = vm.envOr("HEIR_ADDRESS", address(0));
            require(heir != address(0), "ABORT: HEIR_ADDRESS env required");
        }
        require(!m.paused(), "ABORT: paused");
        (bool active,, uint256 thrMin, uint256 lastCheckIn, , bool triggered, , bool frozen, , ) = m.getPlan(owner);
        require(active, "ABORT: no active plan");
        require(!frozen, "ABORT: plan frozen");
        require(triggered, "ABORT: first claim cycle not triggered/complete");
        require(block.timestamp >= lastCheckIn + thrMin * 60, "ABORT: threshold not passed for immediate retrigger");
        console2.log("chainId", block.chainid);
        console2.log("vault", address(m));
        console2.log("owner", owner);
        console2.log("heir", heir);
        console2.log("lastCheckIn (preserved on update)", lastCheckIn);
        console2.log("wait after this stage (seconds)", uint256(120));
        address[] memory heirs = new address[](1);
        heirs[0] = heir;
        uint256[] memory shares = new uint256[](1);
        shares[0] = 10000;
        if (pk == 0) vm.startBroadcast(owner); else vm.startBroadcast(pk);
        m.registerInheritance(heirs, shares, 1, address(0));
        m.triggerInheritance(owner);
        vm.stopBroadcast();
    }
}
