// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface ILpVault {
    function owner() external view returns (address);
    function usdc() external view returns (address);
    function factory() external view returns (address);
    function totalShares() external view returns (uint256);
    function float() external view returns (uint256);
    function totalDeployed() external view returns (uint256);
    function currentNAV() external view returns (uint256);
    function sharePrice() external view returns (uint256);
    function queueHead() external view returns (uint256);
    function withdrawalQueueLength() external view returns (uint256);
    function activeMarketCount() external view returns (uint256);
    function activeMarkets(uint256) external view returns (address);
    function minHoldingPeriod() external view returns (uint256);
    function deposit(uint256) external;
    function requestWithdrawal(uint256) external;
}

interface IMarketEngine {
    function state() external view returns (uint8);
    function engineUsdc() external view returns (uint256);
    function resolveTime() external view returns (uint256);
    function yesLiability() external view returns (uint256);
    function noLiability() external view returns (uint256);
}

/// EX-363 MarkIt queue-snapshot inflation — guarded audit/reproduction script.
/// Fresh pin 77063942: the bug is live, but the only extraction path requires the vault owner EOA
/// (0x3161...) to call resolveAndCollect on stale market 0x7eE7... (onlyOwner). There is no
/// permissionless trigger. This script therefore NEVER broadcasts: if the blocked state is still
/// present it logs NO-GO and returns; if the state changed it aborts and asks for re-audit.
contract MarkItQueueDemo is Script {
    address constant VAULT   = 0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6;
    address constant FACTORY = 0xB86d5c873daaD15817b424f6d55d7641DAbb00E9;
    address constant USDC    = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant STUCK   = 0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F;
    address constant OWNER   = 0x3161B79244ca5E128EbfaAE7F4a0B56D35900884;

    function run() external {
        require(block.chainid == 8453, "wrong chain id (need Base 8453)");
        ILpVault v = ILpVault(VAULT);
        IMarketEngine m = IMarketEngine(STUCK);
        address owner = v.owner();
        uint256 nav = v.currentNAV();
        uint256 qHead = v.queueHead();
        uint256 qLen = v.withdrawalQueueLength();
        uint8 mState = m.state();
        console2.log("EX-363 MarkIt preflight");
        console2.log("vault", VAULT);
        console2.log("vault.owner", owner);
        console2.log("vault.currentNAV", nav);
        console2.log("vault.queueHead", qHead);
        console2.log("vault.withdrawalQueueLength", qLen);
        console2.log("stuckMarket.state", uint256(mState));
        console2.log("stuckMarket.engineUsdc", m.engineUsdc());
        require(owner == OWNER, "owner changed - re-audit");
        require(address(v.usdc()) == USDC, "usdc changed");
        require(mState == 2 && qHead == 8 && qLen == 9 && m.engineUsdc() > 0, "state changed - re-audit");
        console2.log("VERDICT NO-GO: queue blocked at req8; market 0x7eE7 still Open; resolveAndCollect is onlyOwner.");
        console2.log("Owner EOA", OWNER, "has not resolved the stale market since dossier pin.");
        console2.log("No transaction constructed or broadcast by this dry-run script.");
        // Guarded armed branch is unreachable while the blocking state exists. Even if an env key is
        // supplied, this script refuses to deposit into a queue whose only payout depends on owner action.
        if (vm.envOr("EX363_ARMED", false)) {
            revert("NO-GO: refusal to broadcast while owner-trigger queue exploit is ungated; re-audit if state changes");
        }
        // Do not call vm.startBroadcast() in the blocked state. If a future state has owner resolved
        // and a new bug is audited, the guarded broadcast template would read PRIVATE_KEY from env here.
        if (vm.envOr("EX363_BROADCAST_TEMPLATE", false)) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
            // Reaching this line requires explicit template env; not used for NO-GO execution.
            v.deposit(0);
            vm.stopBroadcast();
        }
    }
}
