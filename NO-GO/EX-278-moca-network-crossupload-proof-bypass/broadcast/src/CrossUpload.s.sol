// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

// Guarded broadcast script for EX-278 Moca Network UniversalVerifier.crossUploadStatus.
// Default mode is simulation (forge script without --broadcast).
// Broadcast requires PRIVATE_KEY in env and explicit CONFIRM_BROADCAST=YES via run.sh.

interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function addr(uint256 privateKey) external returns (address);
    function deal(address who, uint256 newBalance) external;
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IUniversalVerifier {
    struct ProofStatus { bool isVerified; string validatorVersion; uint256 blockNumber; uint256 blockTimestamp; }
    function requestIdExists(uint64 requestId) external view returns (bool);
    function isProofVerified(address user, uint64 requestId) external view returns (bool);
    function getProofStatus(address user, uint64 requestId) external view returns (ProofStatus memory);
    function crossUploadStatus(address userAddress, uint64 requestId) external;
}

contract CrossUpload {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant UV = 0xf409D1b4951332eb8AEd487bC0e1cEba8D016a21;
    uint64 constant DEFAULT_RID = 1797564050861386345; // newest enabled request at pin 39467530

    event Preflight(address sender, address user, uint64 requestId, bool existedBefore, bool verifiedBefore);

    function run() external {
        uint256 configuredPk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool realKey = configuredPk != 0;
        uint256 pk = realKey ? configuredPk : uint256(1);
        address sender = vm.addr(pk);
        if (!realKey) vm.deal(sender, 1 ether); // simulation only

        address user = vm.envOr("TARGET_USER", address(0));
        if (user == address(0)) user = sender;
        uint64 rid = uint64(vm.envOr("REQUEST_ID", uint256(DEFAULT_RID)));

        IUniversalVerifier uv = IUniversalVerifier(UV);
        bool existed = uv.requestIdExists(rid);
        bool before = uv.isProofVerified(user, rid);
        emit Preflight(sender, user, rid, existed, before);

        vm.startBroadcast(pk);
        uv.crossUploadStatus(user, rid);
        vm.stopBroadcast();

        // The state write is expected to be true after the call in simulation/broadcast.
        require(uv.isProofVerified(user, rid), "postcondition failed: proof status not forged");
    }
}
