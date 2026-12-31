// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {KommunitasDrain} from "../src/KommunitasDrain.sol";

interface IERC20View {
    function balanceOf(address who) external view returns (uint256);
}

interface ISaleView {
    function owner() external view returns (address);
    function factory() external view returns (address);
}

/// @notice EX-369 guarded broadcast script (Polygon PoS chain id 137).
///         Default DRY_RUN=1 simulates the atomic deployment against live state.
///         Live broadcast requires DRY_RUN=0 AND CONFIRM_BROADCAST=YES.
///         PRIVATE_KEY is read only from env and never printed.
contract DrainScript is Script {
    uint256 constant CHAIN_ID = 137;
    address constant SALE_IMPL = 0x3cD886be588685484528cbF6494729922E4e89c6;
    address constant KOM = 0xC004e2318722EA2b15499D6375905d75Ee5390B8;
    bytes32 constant EXPECTED_CODEHASH =
        0x8b50ebca9af29cd824bb494fb782ee265d3a7960ce29efecb3616bef4d6fdcce;
    uint256 constant MIN_BALANCE = 3_000_000_000_000; // must still hold material KOM

    function run() external {
        require(block.chainid == CHAIN_ID, "ABORT: wrong chain, need Polygon 137");

        uint256 pk = vm.envUint("PRIVATE_KEY");
        address caller = vm.addr(pk);
        bool dryRun = vm.envOr("DRY_RUN", true);

        if (!dryRun) {
            require(
                keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) ==
                    keccak256(bytes("YES")),
                "ABORT: set CONFIRM_BROADCAST=YES for live broadcast"
            );
        }

        bytes32 codehash = keccak256(SALE_IMPL.code);
        require(codehash == EXPECTED_CODEHASH, "ABORT: implementation codehash changed");
        require(ISaleView(SALE_IMPL).owner() == address(0), "ABORT: already initialized (owner != 0)");
        require(ISaleView(SALE_IMPL).factory() == address(0), "ABORT: already initialized (factory != 0)");

        uint256 beforeBal = IERC20View(KOM).balanceOf(SALE_IMPL);
        require(beforeBal >= MIN_BALANCE, "ABORT: implementation KOM balance gone/below minimum");

        console2.log("chain_id:", block.chainid);
        console2.log("caller:", caller);
        console2.log("sale_impl_codehash_ok:", true);
        console2.log("sale_impl_KOM_balance_raw:", beforeBal);
        console2.log("dry_run:", dryRun);

        if (dryRun) {
            // Simulate the atomic constructor deployment as the caller without broadcasting.
            vm.startPrank(caller);
            KommunitasDrain drain = new KommunitasDrain();
            vm.stopPrank();
            uint256 afterBal = IERC20View(KOM).balanceOf(SALE_IMPL);
            uint256 got = IERC20View(KOM).balanceOf(caller);
            require(afterBal == 0, "DRY-RUN: impl still holds KOM");
            require(got == beforeBal, "DRY-RUN: caller did not receive KOM");
            require(ISaleView(SALE_IMPL).owner() != address(0), "DRY-RUN: no owner set");
            console2.log("dry_run_drain_contract:", address(drain));
            console2.log("dry_run_caller_KOM_received_raw:", got);
        } else {
            vm.startBroadcast(pk);
            KommunitasDrain drain = new KommunitasDrain();
            vm.stopBroadcast();
            console2.log("broadcast_drain_contract:", address(drain));
            uint256 afterBal = IERC20View(KOM).balanceOf(SALE_IMPL);
            uint256 got = IERC20View(KOM).balanceOf(caller);
            console2.log("impl_balance_after_raw:", afterBal);
            console2.log("caller_KOM_received_raw:", got);
        }
    }
}
