// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm100 {
    function envOr(string calldata, uint256) external view returns (uint256);
    function envUint(string calldata) external view returns (uint256);
}

interface IPayyView {
    function version() external view returns (uint8);
    function blockHeight() external view returns (uint256);
    function currentRootHash() external view returns (bytes32);
    function owner() external view returns (address);
    function zkVerifierKeys(uint256) external view returns (bytes32);
    function getZkVerifier(bytes32) external view returns (address, uint32);
}

interface IERC20_100 {
    function balanceOf(address) external view returns (uint256);
}

/// @notice Dry-run gate probe for EX-100 Payy. Executes verifyRollup from a non-prover contract
/// and requires revert "You are not a prover". No state changes; never broadcast.
contract PayyProbeHarness {
    struct Signature { bytes32 r; bytes32 s; uint256 v; }
    address constant PROXY = 0x367C1eAF14AA06b78ce76bd0243297de79d85270;
    bytes32 constant KEY = 0x0701c58cb73e870b8da74294bb1a820e346546e4d3cdca393aa84d3716d3787c;

    event GateRevert(bool success, string reason);

    function _decodeError(bytes memory ret) internal pure returns (string memory) {
        if (ret.length >= 68 && bytes4(ret) == 0x08c379a0) {
            uint256 len;
            assembly { len := mload(add(ret, 0x44)) }
            if (ret.length >= 68 + len) {
                bytes memory out = new bytes(len);
                for (uint256 i = 0; i < len; i++) out[i] = ret[68 + i];
                return string(out);
            }
        }
        return "non-standard revert";
    }

    function probe() external returns (bool ok, string memory reason) {
        bytes memory data = abi.encodeWithSignature(
            "verifyRollup(uint256,bytes32,bytes,bytes32[],bytes32,(bytes32,bytes32,uint256)[])",
            uint256(33216760),
            KEY,
            bytes(""),
            new bytes32[](0),
            bytes32(0),
            new Signature[](0)
        );
        bytes memory ret;
        (ok, ret) = PROXY.call(data);
        if (!ok) {
            reason = _decodeError(ret);
        } else {
            reason = "UNEXPECTED: verifyRollup call succeeded from non-prover";
        }
        emit GateRevert(ok, reason);
        require(!ok, "UNEXPECTED: non-prover passed gate");
        require(keccak256(bytes(reason)) == keccak256(bytes("You are not a prover")), "unexpected revert reason");
        return (ok, reason);
    }
}

/// @notice EX-100 Payy ZK verifier burn-proof package (Ethereum mainnet, chain id 1).
/// Verdict NO-GO: RollupV1.verifyRollup is onlyProver (provers[msg.sender]==1) with validator
/// signature gate; prover 0x5343... is offline since the Sep-24-2026 exploit. There is no
/// permissionless call path for an unprivileged EOA. This script only reproduces the blocker.
/// DRY_RUN=1 (default): reads live state, runs PayyProbeHarness.probe() and requires the
/// "You are not a prover" revert. No transaction sent; PRIVATE_KEY must be unset.
/// Broadcast mode is intentionally disabled for NO-GO (no executable transaction exists).
contract EX100Payy {
    Vm100 constant vm = Vm100(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant PROXY = 0x367C1eAF14AA06b78ce76bd0243297de79d85270;
    address constant IMPL = 0x7d8837b547F4FEa0053571CB149e845FC58e9B2D;
    address constant VERIFIER = 0x14DACD534ddc676601B27f41Eb541a7951524a2F;
    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant SAFE = 0x230Dfb03F078B0d5E705F4624fCC915f3126B40f;
    bytes32 constant KEY = 0x0701c58cb73e870b8da74294bb1a820e346546e4d3cdca393aa84d3716d3787c;

    event LiveState(
        uint8 version,
        uint256 blockHeight,
        bytes32 rootHash,
        address owner,
        bytes32 key0,
        address verifier,
        uint32 messagesLength,
        uint256 usdcBalance
    );
    event ProbeResult(bool ok, string reason);

    function run() external {
        _preflight();
        uint256 dry = vm.envOr("DRY_RUN", uint256(1));
        if (dry == 0) {
            // NO-GO: there is no valid permissionless broadcast. Abort before touching any key.
            revert("NO-GO: Payy RollupV1.verifyRollup is onlyProver; prover/validator service offline; no permissionless broadcast");
        }
        require(vm.envOr("PRIVATE_KEY", uint256(0)) == 0, "DRY_RUN=1: unset PRIVATE_KEY");
        _dryRun();
    }

    function _preflight() internal view {
        require(PROXY.code.length > 0 && IMPL.code.length > 0 && VERIFIER.code.length > 0, "no code");
        IPayyView p = IPayyView(PROXY);
        require(p.version() == 2, "version mismatch");
        require(p.blockHeight() == 33216759, "blockHeight changed");
        require(p.currentRootHash() == 0x0a02e932ec73cc74a38dc6437e1bc19c81cf7e88906f6553e0a8f4a500797a02, "root changed");
        require(p.owner() == SAFE, "owner changed");
        require(p.zkVerifierKeys(0) == KEY, "verifier key changed");
        (address v, uint32 len) = p.getZkVerifier(KEY);
        require(v == VERIFIER && len == 1000, "verifier mapping changed");
        require(IERC20_100(USDC).balanceOf(PROXY) == 710762302, "bridge balance changed");
    }

    function _dryRun() internal {
        IPayyView p = IPayyView(PROXY);
        (address v, uint32 len) = p.getZkVerifier(KEY);
        emit LiveState(p.version(), p.blockHeight(), p.currentRootHash(), p.owner(), p.zkVerifierKeys(0), v, len, IERC20_100(USDC).balanceOf(PROXY));
        PayyProbeHarness h = new PayyProbeHarness();
        (bool ok, string memory reason) = h.probe();
        emit ProbeResult(ok, reason);
        require(!ok, "gate unexpectedly open");
        require(keccak256(bytes(reason)) == keccak256(bytes("You are not a prover")), "wrong revert reason");
    }
}
