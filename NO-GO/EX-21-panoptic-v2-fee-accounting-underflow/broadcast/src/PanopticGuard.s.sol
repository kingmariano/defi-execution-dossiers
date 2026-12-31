// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.24;

interface Vm {
    function startBroadcast() external;
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envString(string calldata name) external view returns (string memory);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
}

interface IPanopticPool {
    function isSafeMode() external view returns (uint8);
    function numberOfLegs(address user) external view returns (uint256);
    function dispatch(
        uint256[] calldata positionIdList,
        uint256[] calldata finalPositionIdList,
        uint128[] calldata positionSizes,
        int24[3][] calldata tickAndSpreadLimits,
        bool usePremiaAsCollateral,
        uint256 builderCode
    ) external;
}

interface IBeacon {
    function implementation() external view returns (address);
}

/// @title PanopticGuard — EX-21 NO-GO preflight guard.
/// @notice At LIVE_STATE the pool is guardian-locked (safeMode == 3), new mints
///         revert StaleOracle, and a fresh sender owns no existing position so
///         cannot settle/burn another account's position. This script aborts in
///         preflight before startBroadcast() on current live state.
contract PanopticGuardScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant POOL = 0x00000000000011a63e9aDe4C4983F3Da97D2ca9D;
    address constant BEACON = 0x000000000000B0EDEAEEEB30dD448DD4afdB9BAB;
    address constant EXPECTED_IMPL = 0x000000000000fb2D57fc55f94a69cFfD01d13268;
    uint256 constant CHAIN_ID = 1;

    event PreflightObserved(uint256 chainId, uint256 blockNumber, uint8 safeMode, address implementation, uint256 senderLegs);


    function _parseKey(string memory s) internal pure returns (uint256 v) {
        bytes memory b = bytes(s);
        if (b.length == 0) return 0;
        uint256 i = 0;
        if (b.length >= 2 && b[0] == "0" && (b[1] == "x" || b[1] == "X")) i = 2;
        require(b.length > i && b.length - i <= 64, "bad key length");
        for (; i < b.length; i++) {
            uint8 c = uint8(b[i]);
            uint8 d;
            if (c >= 48 && c <= 57) d = c - 48;
            else if (c >= 97 && c <= 102) d = c - 87;
            else if (c >= 65 && c <= 70) d = c - 55;
            else revert("bad hex key");
            v = v * 16 + d;
        }
    }
    function run() external {
        string memory rpc = vm.envString("RPC_URL");
        require(bytes(rpc).length > 0, "RPC_URL required");
        require(block.chainid == CHAIN_ID, "wrong chain id");

        uint8 safeMode = IPanopticPool(POOL).isSafeMode();
        address impl = IBeacon(BEACON).implementation();
        uint256 legs = IPanopticPool(POOL).numberOfLegs(msg.sender);
        emit PreflightObserved(block.chainid, block.number, safeMode, impl, legs);

        // Decisive live blockers: guardian lock blocks new positions; fresh sender has no position to settle.
        require(safeMode <= 2, "NO-GO: pool guardian-locked (safeMode>2); fresh mints revert StaleOracle");
        require(impl == EXPECTED_IMPL, "ABORT: implementation changed");
        require(legs > 0, "NO-GO: sender owns no existing Panoptic position; cannot settle others' positions");

        // Unreachable on pinned live state. Kept so the guarded package is complete if state ever flips.
        uint256 pk = _parseKey(vm.envOr("PRIVATE_KEY", string("0")));
        if (pk == 0) {
            vm.startBroadcast();
        } else {
            vm.startBroadcast(pk);
        }
        vm.stopBroadcast();
    }
}
