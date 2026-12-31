// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IAABondsStage1 {
    function nextBondId() external view returns (uint256);
    function yieldPool() external view returns (uint256);
    function minimumYieldPoolBalance() external view returns (uint256);
    function yieldPoolEnforced() external view returns (bool);
    function paused() external view returns (bool);
    function fundYieldPool() external payable;
    function createBond(string calldata companyName, uint256 quarterlyRevenue) external payable returns (uint256);
    function submitMetrics(uint256 bondId, uint256 incomeDistributionScore, uint256 povertyRateScore, uint256 healthOutcomesScore, uint256 mentalHealthScore, uint256 educationAccessScore, uint256 purposeAgencyScore) external;
    function requestDistribution(uint256 bondId) external;
}

/// @notice Vaultfire AIAccountabilityBondsV2 Stage 1: create bond, submit max self-reported metrics, request distribution.
/// Default is simulation only. Set CONFIRM_BROADCAST=YES via run.sh to sign/send with PRIVATE_KEY.
contract Stage1CreateAndRequest is Script {
    address constant SIM_SENDER = address(0xA11CE);

    function run() external {
        address bondsAddr = vm.envOr("BONDS_ADDRESS", address(0xdB54B8925664816187646174bdBb6Ac658A55a5F));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender;
        if (pk == 0) {
            sender = SIM_SENDER;
            vm.deal(sender, 100 ether);
        } else {
            sender = vm.addr(pk);
        }

        IAABondsStage1 b = IAABondsStage1(bondsAddr);
        require(!b.paused(), "ABORT: contract paused");
        require(b.yieldPoolEnforced(), "ABORT: yieldPoolEnforced is false (unexpected state change)");

        uint256 y0 = b.yieldPool();
        uint256 minY = b.minimumYieldPoolBalance();
        uint256 topup = 0;
        if (y0 < minY) {
            require(y0 > 0, "ABORT: yieldPool is zero; top-up economics invalid");
            topup = minY - y0;
        }
        uint256 y1 = y0 + topup;
        uint256 stakeS = y1 / 3;
        require(stakeS > 0, "ABORT: stake is zero");

        uint256 app = 3 * stakeS;
        uint256 humanShare = (app + 1) / 2;
        uint256 aiShare = app - humanShare;
        uint256 expectedNet = aiShare - stakeS - topup;
        require(expectedNet > 0, "ABORT: top-up + stake + 50/50 split produces non-positive net");

        console2.log("chainId", block.chainid);
        console2.log("bonds", bondsAddr);
        console2.log("sender", sender);
        console2.log("yieldPool", y0);
        console2.log("minimumYieldPoolBalance", minY);
        console2.log("topup", topup);
        console2.log("stakeS", stakeS);
        console2.log("expected humanShare", humanShare);
        console2.log("expected aiShare", aiShare);
        console2.log("expectedNetNative (before gas)", expectedNet);
        console2.log("nextBondId", b.nextBondId());

        require(sender.balance >= stakeS + topup, "ABORT: sender balance below stake + topup");

        uint256 bondId = b.nextBondId();
        if (pk == 0) vm.startBroadcast(sender); else vm.startBroadcast(pk);
        if (topup > 0) b.fundYieldPool{value: topup}();
        b.createBond{value: stakeS}("VaultfireYieldPoolExit", 0);
        b.submitMetrics(bondId, 10000, 10000, 10000, 10000, 10000, 10000);
        b.requestDistribution(bondId);
        vm.stopBroadcast();

        console2.log("BOND_ID_TO_USE_AFTER_7_DAYS", bondId);
    }
}
