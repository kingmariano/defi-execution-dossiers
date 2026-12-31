// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Script.sol";
import "forge-std/console2.sol";
import "../src/SuperBoringSweeper.sol";

interface IGDAUnits {
    function getTotalUnits() external view returns (uint128);
}

/// @notice EX-236 — SuperBoring TOREX stranded ETHx sweep (Base, chain id 8453).
/// Default mode is DRY_RUN=true (simulation only, dummy signer, no broadcast).
/// Broadcast requires DRY_RUN=false, PRIVATE_KEY, RPC_URL and CONFIRM_BROADCAST.
contract EX236Sweep is Script {
    address constant TOREX = 0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be;
    address constant OUT_POOL = 0x818fFED19191CB7d0514601E8293E7839B165B61;
    address constant ETHX = 0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93;
    bytes32 constant EXPECTED_TOREX_CODEHASH =
        0xdf4d509babc2ea73f92e15636c87dad024a50fa5dd3cf350ad0b58e5c93397df;
    uint256 constant EXPECTED_CHAIN_ID = 8453;

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", true);
        string memory rpc = vm.envString("RPC_URL");
        require(bytes(rpc).length > 0, "RPC_URL empty");
        if (!dryRun) {
            require(
                keccak256(bytes(vm.envString("CONFIRM_BROADCAST"))) == keccak256(bytes("YES_SWEEP_EX236")),
                "CONFIRM_BROADCAST=YES_SWEEP_EX236 required"
            );
        }
        require(block.chainid == EXPECTED_CHAIN_ID, "wrong chain id (expected Base 8453)");
        require(TOREX.codehash == EXPECTED_TOREX_CODEHASH, "TOREX codehash changed");
        require(IERC20Like(ETHX).balanceOf(TOREX) >= 15_000_000_000_000_000, "TOREX ETHx already swept");
        require(IGDAUnits(OUT_POOL).getTotalUnits() == 0, "outTokenDistributionPool already has units");

        uint256 pk = vm.envUint("PRIVATE_KEY");
        address payable sender = payable(vm.addr(pk));
        uint256 sweepValue = vm.envOr("SWEEP_VALUE_WEI", uint256(1_000_000_000));
        address existing = vm.envOr("SWEEPER_ADDRESS", address(0));

        console2.log("chainId", block.chainid);
        console2.log("sender", sender);
        console2.log("dryRun", dryRun);
        console2.log("TOREX ETHx balance before", IERC20Like(ETHX).balanceOf(TOREX));
        console2.log("outTokenDistributionPool totalUnits", IGDAUnits(OUT_POOL).getTotalUnits());
        console2.log("sweep msg.value wei", sweepValue);

        if (dryRun) {
            vm.deal(sender, 1 ether);
            vm.startPrank(sender, sender);
            if (existing == address(0)) {
                SuperBoringSweeper sweeper = new SuperBoringSweeper(sender);
                console2.log("simulated deployed sweeper", address(sweeper));
                sweeper.sweep{value: sweepValue}();
            } else {
                SuperBoringSweeper(payable(existing)).sweep{value: sweepValue}();
            }
            vm.stopPrank();
            console2.log("TOREX ETHx balance after", IERC20Like(ETHX).balanceOf(TOREX));
            console2.log("sender ETH balance after", sender.balance);
            console2.log("DRY-RUN complete; no transaction broadcast.");
        } else {
            vm.startBroadcast(pk);
            SuperBoringSweeper sweeper;
            if (existing == address(0)) {
                sweeper = new SuperBoringSweeper(sender);
                console2.log("deployed sweeper", address(sweeper));
            } else {
                sweeper = SuperBoringSweeper(payable(existing));
            }
            sweeper.sweep{value: sweepValue}();
            vm.stopBroadcast();
            console2.log("TOREX ETHx balance after", IERC20Like(ETHX).balanceOf(TOREX));
            console2.log("BROADCAST submitted; verify ETH gain at beneficiary", sender);
        }
    }
}
