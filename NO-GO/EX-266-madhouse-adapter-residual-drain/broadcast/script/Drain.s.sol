// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Script, console2} from "forge-std/Script.sol";
import {MadhouseDrainer, IERC20M} from "../src/MadhouseDrainer.sol";

/// @notice Guarded execution script. Run without --broadcast for simulation.
///         submit.sh requires CONFIRM_BROADCAST=YES before passing --broadcast.
contract DrainScript is Script {
    address constant WMON = 0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A;
    address constant USDC = 0x754704Bc059F8C67012fEd69BC8A327a5aafb603;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);

        console2.log("chain id:", block.chainid);
        console2.log("sender:", sender);
        console2.log("WMON balance:", IERC20M(WMON).balanceOf(sender));
        console2.log("USDC balance:", IERC20M(USDC).balanceOf(sender));

        // Preflight abort conditions (mirror README).
        require(block.chainid == 143, "wrong chain: expected Monad 143");
        require(sender.balance >= 5 ether, "need >=5 MON for WMON LP seed + gas");
        require(IERC20M(USDC).balanceOf(sender) >= 2_000_000, "need >=2 USDC for USDC LP seed");
        require(
            IERC20M(WMON).balanceOf(0x478152a1F8cD3FDd75309CC642376ef9655d50b1) > 0,
            "adapter WMON residue already rescued/drained"
        );
        require(
            IERC20M(USDC).balanceOf(0x478152a1F8cD3FDd75309CC642376ef9655d50b1) > 0,
            "adapter USDC residue already rescued/drained"
        );

        vm.startBroadcast(pk);
        MadhouseDrainer drainer = new MadhouseDrainer();
        drainer.drainWMON{value: 5 ether}(sender);
        IERC20M(USDC).approve(address(drainer), 2_000_000);
        drainer.drainUSDC(2_000_000, sender);
        vm.stopBroadcast();
    }
}
