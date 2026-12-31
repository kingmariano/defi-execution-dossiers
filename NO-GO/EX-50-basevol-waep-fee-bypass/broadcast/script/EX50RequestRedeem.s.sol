// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// Minimal cheatcode interface (no forge-std dependency vendored).
interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function prank(address sender) external;
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function addr(uint256 privateKey) external view returns (address);
}

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
}

interface IVault {
    function getCurrentEpoch() external view returns (uint256);
    function requestRedeem(uint256 shares, address controller, address owner) external returns (uint256);
    function pendingRedeemRequest(uint256 requestId, address controller) external view returns (uint256);
}

/// EX-50 — BaseVol Under101 fresh-controller ERC-7540 redeem request (fee bypass path).
///
/// VERDICT: NO-GO. Settlement on Under101 has been frozen at epoch 359 since
/// 2026-06-26 because onRoundSettled reverts in strategy withdrawal
/// ("Withdraw from ClearingHouse failed"); onRoundSettled is also keeper-only.
/// Submitting requestRedeem burns the owner's shares into an UNPROCESSABLE request.
/// This script exists only as the complete guarded artifact for the dossier; default
/// DRY_RUN=1 simulates on a fork without broadcasting.
///
/// Env: OWNER_ADDRESS (required), FRESH_CONTROLLER (required, != owner),
///      SHARES (optional, default owner balance), PRIVATE_KEY (broadcast only),
///      DRY_RUN (default 1).
contract EX50RequestRedeem {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant VAULT = 0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4;

    event PlannedRequestRedeem(
        address indexed vault,
        address indexed owner,
        address indexed controller,
        uint256 shares,
        uint256 epoch
    );

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address owner = vm.envOr("OWNER_ADDRESS", address(0));
        address controller = vm.envOr("FRESH_CONTROLLER", address(0));

        if (owner == address(0) && pk != 0) owner = vm.addr(pk);
        require(owner != address(0), "OWNER_ADDRESS or PRIVATE_KEY required");
        require(controller != address(0), "FRESH_CONTROLLER required");
        require(controller != owner, "FRESH_CONTROLLER must differ from owner");

        uint256 shares = vm.envOr("SHARES", uint256(0));
        if (shares == 0) shares = IERC20(VAULT).balanceOf(owner);
        require(shares > 0, "owner has no vault shares");

        uint256 epoch = IVault(VAULT).getCurrentEpoch();
        emit PlannedRequestRedeem(VAULT, owner, controller, shares, epoch);

        if (dryRun) {
            require(pk == 0, "DRY_RUN=1: do not supply PRIVATE_KEY for dry run");
            // Local fork simulation as the owner; no state persisted.
            vm.prank(owner);
            uint256 reqId = IVault(VAULT).requestRedeem(shares, controller, owner);
            require(reqId == epoch, "unexpected request epoch");
            require(
                IVault(VAULT).pendingRedeemRequest(reqId, controller) >= shares,
                "pending redeem request not recorded"
            );
        } else {
            require(pk != 0, "PRIVATE_KEY required for broadcast");
            vm.startBroadcast(pk);
            IVault(VAULT).requestRedeem(shares, controller, owner);
            vm.stopBroadcast();
        }
    }
}
