// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IAABondsStage2 {
    function bonds(uint256 bondId) external view returns (uint256, address, string memory, uint256, uint256, uint256, uint256, bool, bool);
    function distributeBond(uint256 bondId) external;
    function DISTRIBUTION_TIMELOCK() external view returns (uint256);
    function paused() external view returns (bool);
}

/// @notice Vaultfire AIAccountabilityBondsV2 Stage 2: distribute after the 7-day timelock.
/// Requires BOND_ID from Stage 1. Dry-run can warp the fork with SIM_WARP_TO_TIMELOCK=YES.
contract Stage2Distribute is Script {
    address constant SIM_SENDER = address(0xA11CE);

    function run() external {
        address bondsAddr = vm.envOr("BONDS_ADDRESS", address(0xdB54B8925664816187646174bdBb6Ac658A55a5F));
        uint256 bondId = vm.envUint("BOND_ID");
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender;
        if (pk == 0) {
            sender = SIM_SENDER;
        } else {
            sender = vm.addr(pk);
        }

        IAABondsStage2 b = IAABondsStage2(bondsAddr);
        require(!b.paused(), "ABORT: contract paused");
        (uint256 id_, address aiCompany, , , , , uint256 requestedAt, bool pending, ) = b.bonds(bondId);
        require(id_ == bondId, "ABORT: bond missing");
        require(pending, "ABORT: distributionPending is false (already distributed or never requested)");
        require(aiCompany == sender, "ABORT: signer is not the bond aiCompany");

        uint256 timelock = b.DISTRIBUTION_TIMELOCK();
        require(timelock == 7 days, "ABORT: unexpected timelock value");
        if (pk == 0 && vm.envOr("SIM_WARP_TO_TIMELOCK", false)) {
            vm.warp(requestedAt + timelock + 1);
        }
        require(block.timestamp >= requestedAt + timelock, "ABORT: 7-day timelock not expired");

        console2.log("chainId", block.chainid);
        console2.log("bonds", bondsAddr);
        console2.log("sender", sender);
        console2.log("bondId", bondId);
        console2.log("requestedAt", requestedAt);
        console2.log("earliestDistributeAt", requestedAt + timelock);
        console2.log("blockTimestamp", block.timestamp);

        if (pk == 0) vm.startBroadcast(sender); else vm.startBroadcast(pk);
        b.distributeBond(bondId);
        vm.stopBroadcast();
    }
}
