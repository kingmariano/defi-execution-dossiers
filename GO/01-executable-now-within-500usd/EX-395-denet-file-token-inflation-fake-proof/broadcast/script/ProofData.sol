// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Placeholder. Run `python3 prepare.py` with RPC_URL/PRIVATE_KEY to regenerate
/// fresh proof constants for the current blockhash and attacker address.
library ProofData {
    address internal constant B = address(0);
    uint32 internal constant PROOF_BLOCK = 0;
    uint64 internal constant SIZE1 = 116517;
    uint64 internal constant SIZE2 = 1;
    function ROOT_A() internal pure returns (bytes32) { return bytes32(0); }
    function ROOT_B() internal pure returns (bytes32) { return bytes32(0); }
    function SIG_A() internal pure returns (bytes memory) { return ""; }
    function SIG_B() internal pure returns (bytes memory) { return ""; }
    function FILE_A() internal pure returns (bytes memory) { return ""; }
    function FILE_B() internal pure returns (bytes memory) { return ""; }
    function PROOF_A() internal pure returns (bytes32[] memory p) { p = new bytes32[](2); }
    function PROOF_B() internal pure returns (bytes32[] memory p) { p = new bytes32[](2); }
}
