// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function envAddress(string calldata) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

struct AttesterState {
    uint64 registrationBlock;
    uint64 exitCooldownStartBlock;
    uint8 status;
}

struct StakeMetrics {
    uint96 stakedAmount;
    uint96 penalties;
    uint96 slashes;
    uint96 igraAttesterScore;
    uint128 gasRefunded;
}

interface IIgraDiamond {
    function getAttesterState(address attester) external view returns (AttesterState memory);
    function getAttesterStats(address attester) external view returns (StakeMetrics memory, uint256, uint256);
    function getTotalEffectiveStake() external view returns (uint256);
    function penalizeMissed(address attester, uint32 l2BlockNumber, uint64 nextWindowDaaScore, uint32 daaScoreDelta) external;
}

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
}

/// @title EX-31 Igra Attestation penalizeMissed guarded broadcaster
/// @notice Reads PRIVATE_KEY and RPC_URL from env. Run without --broadcast for a dry-run.
contract PenalizeMissedScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant DIAMOND = 0xc24Df70E408739aeF6bF594fd41db4632dF49188;
    address constant IGRA = 0x093d77d397F8acCbaee0820345E9E700B1233cD1;
    uint256 constant CHAIN_ID = 38833;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        string memory rpc = vm.envString("RPC_URL");
        require(bytes(rpc).length > 0, "RPC_URL empty");
        require(block.chainid == CHAIN_ID, "wrong chain id: need 38833");
        require(DIAMOND.code.length > 0, "diamond has no code");

        address attester = vm.envAddress("ATTESTER");
        uint32 l2BlockNumber = uint32(vm.envUint("L2_BLOCK_NUMBER"));
        uint64 nextWindowDaaScore = uint64(vm.envUint("NEXT_WINDOW_DAA_SCORE"));
        uint32 daaScoreDelta = uint32(vm.envUint("DAA_SCORE_DELTA"));

        IIgraDiamond d = IIgraDiamond(DIAMOND);
        AttesterState memory s = d.getAttesterState(attester);
        require(s.status == 1, "attester not Active now");
        (StakeMetrics memory m, , ) = d.getAttesterStats(attester);
        require(m.stakedAmount > m.slashes, "no effective stake");
        uint256 penalty = (uint256(m.stakedAmount) * 1) / 11520;
        uint256 reward = (penalty * 1) / 2;
        require(reward > 0, "reward is zero");
        require(IERC20(IGRA).balanceOf(DIAMOND) >= reward, "diamond IGRA balance below reward");

        vm.startBroadcast(pk);
        d.penalizeMissed(attester, l2BlockNumber, nextWindowDaaScore, daaScoreDelta);
        vm.stopBroadcast();
    }
}
