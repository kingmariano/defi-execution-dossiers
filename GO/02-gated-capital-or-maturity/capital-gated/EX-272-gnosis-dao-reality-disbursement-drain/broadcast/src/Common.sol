// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function allowance(address, address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function totalSupply() external view returns (uint256);
}

interface ISafe {
    function getThreshold() external view returns (uint256);
    function getModulesPaginated(address start, uint256 pageSize) external view returns (address[] memory array, address next);
}

interface IDisbursement {
    function receiver() external view returns (address);
    function token() external view returns (address);
    function calcMaxWithdraw() external view returns (uint256);
    function withdrawnTokens() external view returns (uint256);
    function withdraw(address to, uint256 value) external;
}

interface IRealityModule {
    function owner() external view returns (address);
    function avatar() external view returns (address);
    function target() external view returns (address);
    function oracle() external view returns (address);
    function minimumBond() external view returns (uint256);
    function questionTimeout() external view returns (uint32);
    function questionCooldown() external view returns (uint32);
    function answerExpiration() external view returns (uint32);
    function questionArbitrator() external view returns (address);
    function template() external view returns (uint256);
    function buildQuestion(string calldata proposalId, bytes32[] calldata txHashes) external pure returns (string memory);
    function getQuestionId(string calldata question, uint256 nonce) external view returns (bytes32);
    function getTransactionHash(address to, uint256 value, bytes calldata data, uint8 operation, uint256 nonce) external view returns (bytes32);
    function addProposal(string calldata proposalId, bytes32[] calldata txHashes) external;
    function executeProposalWithIndex(string calldata proposalId, bytes32[] calldata txHashes, address to, uint256 value, bytes calldata data, uint8 operation, uint256 txIndex) external;
    function questionIds(bytes32 questionHash) external view returns (bytes32);
    function executedProposalTransactions(bytes32 questionHash, bytes32 txHash) external view returns (bool);
}

interface IRealityOracle {
    function submitAnswerERC20(bytes32 questionId, bytes32 answer, uint256 maxPrevious, uint256 tokens) external;
    function resultFor(bytes32 questionId) external view returns (bytes32);
    function isFinalized(bytes32 questionId) external view returns (bool);
    function getFinalizeTS(bytes32 questionId) external view returns (uint32);
    function getBond(bytes32 questionId) external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function claimWinnings(bytes32 questionId, bytes32[] memory historyHashes, address[] memory addrs, uint256[] memory bonds, bytes32[] memory answers) external;
    function withdraw() external;
}

abstract contract GnosisRealityCommon {
    address constant SAFE     = 0x0DA0C3e52C977Ed3cBc641fF02DD271c3ED55aFe;
    address constant MODULE   = 0x0d70332CEB7F3C94b061cda48327891E3449A9E1;
    address constant ORACLE   = 0x33aA365A53a4C9bA777fB5F450901a8EEF73F0A9;
    address constant ARBITRATOR = 0x5b7dD1E86623548AF054A4985F7fc8Ccbb554E2c;
    address constant GNO      = 0x6810e776880C02933D47DB1b9fc05908e5386b96;
    address constant DISB     = 0xeC83f750adfe0e52A8b0DbA6eeB6be5Ba0beE535;
    address constant MODULE_IMPL = 0x6f628F0c3A3Ff75c39CF310901f10d79692Ed889;
    bytes32 constant MODULE_IMPL_KECCAK = 0xbd65d06b1aca18cf7736f4cd6d73cd9bc8d9ba12cd8e11120ec7b35c18f6ae3f;
    bytes32 constant DISB_KECCAK = 0x17f6fc3060a079b8ec281e38a75f51b4da52242f6f27afdb3ce0ba63ad90c931;
    bytes32 constant ORACLE_KECCAK = 0x117c3b28a0e5aae3f83093b8842c68ffdb412148270c24d591074a522c69e9ca;
    bytes32 constant GNO_KECCAK = 0xe648613a94b5db10fc0bb665e7e9961440a9d75876ddc9b3dbec1f9e0e2dc43a;
    uint256 constant ANSWER_YES = 1;
    uint256 constant WITHDRAW_BUFFER = 10_800 ether;

    function _checkCommon(bool requireEnabled) internal view {
        require(block.chainid == 1, "wrong chain (must be Ethereum mainnet 1)");
        require(keccak256(MODULE_IMPL.code) == MODULE_IMPL_KECCAK, "module impl codehash mismatch");
        require(keccak256(DISB.code) == DISB_KECCAK, "disbursement codehash mismatch");
        require(keccak256(ORACLE.code) == ORACLE_KECCAK, "oracle codehash mismatch");
        require(keccak256(GNO.code) == GNO_KECCAK, "GNO codehash mismatch");
        IRealityModule m = IRealityModule(MODULE);
        IDisbursement d = IDisbursement(DISB);
        require(m.owner() == SAFE && m.avatar() == SAFE && m.target() == SAFE, "module owner/avatar/target changed");
        require(m.oracle() == ORACLE, "oracle changed");
        require(m.questionArbitrator() == ARBITRATOR, "arbitrator changed");
        require(m.minimumBond() == 100 ether, "minimum bond changed");
        require(m.questionTimeout() == 172800 && m.questionCooldown() == 172800 && m.answerExpiration() == 604800, "module timeouts changed");
        require(d.receiver() == SAFE, "disbursement receiver changed");
        require(d.token() == GNO, "disbursement token changed");
        if (requireEnabled) {
            ISafe s = ISafe(SAFE);
            require(s.getThreshold() == 3, "safe threshold changed");
            (address[] memory mods,) = s.getModulesPaginated(address(0x1), 20);
            require(mods.length == 1 && mods[0] == MODULE, "module no longer enabled on Safe");
        }
    }
}
