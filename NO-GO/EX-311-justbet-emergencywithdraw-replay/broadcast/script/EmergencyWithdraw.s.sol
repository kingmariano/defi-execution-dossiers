// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface Vm {
    function envAddress(string calldata) external view returns (address);
    function envUint(string calldata) external view returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function envOr(string calldata, string calldata) external view returns (string memory);
    function envOr(string calldata, uint256) external view returns (uint256);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function prank(address) external;
    function deal(address, uint256) external;
}

interface IWINREscrow {
    function emergencyWithdraw(uint256 amount, uint256 epoch, bytes32[] calldata proof) external;
    function currentEpoch() external view returns (uint256);
    function merkleRoots(uint256 epoch) external view returns (bytes32);
    function emergencyWithdrawn(address user, uint256 epoch) external view returns (bool);
    function settler() external view returns (address);
    function paused() external view returns (bool);
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}

/// @notice Guarded replay/simulation script for EX-311 JustBet WINREscrow.emergencyWithdraw.
///         Default is dry-run/simulation; --broadcast requires CONFIRM_BROADCAST and PRIVATE_KEY env.
///         NO-GO: live Merkle proof for attacker's own leaf is not publicly obtainable; script aborts if
///         PROOF_HEX is absent. Never commit keys or key-bearing RPC URLs.
contract EmergencyWithdrawScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant ESCROW = 0xD75a51364440dAF83B78B9888D2b8F28eaC0D280;
    address constant WINR = 0xD77B108d4f6cefaa0Cae9506A934e825BEccA46E;
    uint256 constant CHAIN_ID = 42161;

    event Preflight(
        address attacker,
        uint256 chainId,
        uint256 currentEpoch,
        uint256 requestedEpoch,
        bytes32 root,
        bool alreadyWithdrawn,
        bool paused,
        uint256 amount,
        uint256 escrowWinrBalance,
        uint256 proofBytes
    );
    event Simulated(address attacker, uint256 amount, uint256 epoch, uint256 escrowWinrAfter);

    function _hexToBytes(string memory s) internal pure returns (bytes memory out) {
        bytes memory b = bytes(s);
        uint256 start = (b.length >= 2 && b[0] == "0" && (b[1] == "x" || b[1] == "X")) ? 2 : 0;
        uint256 n = (b.length - start) / 2;
        require((b.length - start) % 2 == 0, "PROOF_HEX odd length");
        out = new bytes(n);
        for (uint256 i = 0; i < n; i++) {
            uint8 hi = uint8(b[start + 2 * i]);
            uint8 lo = uint8(b[start + 2 * i + 1]);
            if (hi >= 48 && hi <= 57) hi = hi - 48;
            else if (hi >= 65 && hi <= 70) hi = hi - 55;
            else if (hi >= 97 && hi <= 102) hi = hi - 87;
            else revert("BAD_HEX");
            if (lo >= 48 && lo <= 57) lo = lo - 48;
            else if (lo >= 65 && lo <= 70) lo = lo - 55;
            else if (lo >= 97 && lo <= 102) lo = lo - 87;
            else revert("BAD_HEX");
            out[i] = bytes1((hi << 4) | lo);
        }
    }

    function _proofFromHex(string memory hexStr) internal pure returns (bytes32[] memory proof) {
        bytes memory raw = _hexToBytes(hexStr);
        require(raw.length > 0 && raw.length % 32 == 0, "PROOF_HEX must be concatenated 32-byte nodes");
        uint256 n = raw.length / 32;
        proof = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            bytes32 word;
            assembly { word := mload(add(add(raw, 0x20), mul(i, 32))) }
            proof[i] = word;
        }
    }

    function run() external {
        require(block.chainid == CHAIN_ID, "WRONG_CHAIN: expected 42161");
        address attacker = vm.envAddress("ATTACKER");
        uint256 amount = vm.envUint("AMOUNT_WEI");
        uint256 epoch = vm.envUint("EPOCH");
        string memory proofHex = vm.envOr("PROOF_HEX", string(""));
        string memory broadcastMode = vm.envOr("BROADCAST_MODE", string("NO"));
        IWINREscrow escrow = IWINREscrow(ESCROW);

        require(amount > 0, "AMOUNT_WEI must be > 0");
        uint256 currentEpoch = escrow.currentEpoch();
        bytes32 root = escrow.merkleRoots(epoch);
        bool already = escrow.emergencyWithdrawn(attacker, epoch);
        bool paused = escrow.paused();
        uint256 escrowBal = IERC20(WINR).balanceOf(ESCROW);
        uint256 proofLen = bytes(proofHex).length;
        emit Preflight(attacker, block.chainid, currentEpoch, epoch, root, already, paused, amount, escrowBal, proofLen);

        require(epoch <= currentEpoch, "ABORT: epoch > currentEpoch");
        require(root != bytes32(0), "ABORT: no merkle root for epoch");
        require(!already, "ABORT: already withdrawn for (attacker, epoch)");
        require(escrowBal >= amount, "ABORT: escrow balance < amount");
        require(proofLen > 0, "ABORT: NO_PROOF_SUPPLIED - off-chain own-leaf Merkle proof unavailable; NO-GO blocker");

        bytes32[] memory proof = _proofFromHex(proofHex);
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        if (keccak256(bytes(broadcastMode)) == keccak256(bytes("YES"))) {
            require(pk != 0, "ABORT: broadcast requires PRIVATE_KEY env (never on CLI)");
            vm.startBroadcast(pk);
            escrow.emergencyWithdraw(amount, epoch, proof);
            vm.stopBroadcast();
            emit Simulated(attacker, amount, epoch, IERC20(WINR).balanceOf(ESCROW));
        } else {
            vm.deal(attacker, 1 ether);
            vm.prank(attacker);
            escrow.emergencyWithdraw(amount, epoch, proof);
            emit Simulated(attacker, amount, epoch, IERC20(WINR).balanceOf(ESCROW));
        }
    }
}
