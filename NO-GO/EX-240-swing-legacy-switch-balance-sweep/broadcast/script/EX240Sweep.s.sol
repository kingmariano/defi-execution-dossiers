// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}

interface ISwitchLegacy {
    function swap(
        address fromToken,
        address destToken,
        uint256 amount,
        uint256 minReturn,
        uint256[] calldata distribution,
        uint256 flags
    ) external payable returns (uint256 returnAmount);

    function getExpectedReturn(
        address fromToken,
        address destToken,
        uint256 amount,
        uint256 parts,
        uint256 flags
    ) external view returns (uint256 returnAmount, uint256[] memory distribution);
}

/// @title EX-240 Swing legacy Switch residual-balance sweep (Polygon PoS chain id 137)
/// @notice NO-GO: live contract holds exactly 1 MATIC; permissionless swap(amount=0)
/// pays ~53,946 micro USDC.e gross, ~$0.050 net after gas -- far below $5 and not repeatable.
/// Dry-run default; broadcast only with PRIVATE_KEY env + CONFIRM_BROADCAST=YES.
contract EX240Sweep is Script {
    address constant SWITCH = 0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85;
    address constant ETH_MOCK = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;
    address constant USDC_E = 0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174;

    function run() external {
        require(block.chainid == 137, "wrong chain: expected Polygon 137");
        bool dry = vm.envOr("EXECUTION_DRY_RUN", false);
        address sender;
        if (dry) {
            sender = vm.envOr("SENDER_ADDRESS", address(0x000000000000000000000000000000000000bEEF));
            vm.deal(sender, 1 ether);
            vm.startBroadcast(sender);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            sender = vm.addr(pk);
            require(sender != address(0), "bad sender");
            require(sender.balance >= 0.06 ether, "sender needs >=0.06 MATIC for gas");
            vm.startBroadcast(pk);
        }

        uint256 balBefore = SWITCH.balance;
        require(balBefore > 0, "contract native balance is zero");
        (uint256 quoted, uint256[] memory dist) =
            ISwitchLegacy(SWITCH).getExpectedReturn(ETH_MOCK, USDC_E, balBefore, 1, 0);
        require(quoted > 0, "zero quote");
        uint256 minOut = vm.envOr("MIN_OUT_USDC6", uint256(0));
        require(quoted >= minOut, "quote below MIN_OUT_USDC6");

        uint256 usdcBefore = IERC20(USDC_E).balanceOf(sender);
        uint256 out = ISwitchLegacy(SWITCH).swap(ETH_MOCK, USDC_E, 0, 0, dist, 0);
        require(out > 0, "sweep returned zero");
        require(IERC20(USDC_E).balanceOf(sender) - usdcBefore == out, "USDC.e balance mismatch");
        require(SWITCH.balance == 0, "contract balance not swept");
        require(IERC20(USDC_E).balanceOf(SWITCH) == 0, "residual USDC.e left in contract");

        console2.log("pinned/execution chainId", block.chainid);
        console2.log("contract native before", balBefore);
        console2.log("contract native after", SWITCH.balance);
        console2.log("getExpectedReturn quote (USDC.e 6dec)", quoted);
        console2.log("swept output (USDC.e 6dec)", out);
        console2.log("sender USDC.e gain", IERC20(USDC_E).balanceOf(sender) - usdcBefore);
        vm.stopBroadcast();
    }
}
