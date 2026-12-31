// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function envUint(string calldata) external returns (uint256);
    function envOr(string calldata, uint256) external returns (uint256);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IDAO2 {
    function getProposal(uint256) external view returns (uint256, uint256, uint256, uint256, bool);
    function execute(uint256 proposalId) external;
}
/// @title Phase 2: permissionless execution of the two passed CreateDAO proposals after the 3-day voting period.
contract ExecuteProposals {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant DAO = 0x2FE3973e226269a83aC17bEeE782af7AfEf05407;
    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    function run() external {
        require(block.chainid == 8453, "ABORT: chainId must be Base (8453)");
        uint256 pid1 = vm.envUint("PROPOSAL_ID_1");
        uint256 pid2 = vm.envUint("PROPOSAL_ID_2");
        (,,, uint256 end1, bool ex1) = IDAO2(DAO).getProposal(pid1);
        (,,, uint256 end2, bool ex2) = IDAO2(DAO).getProposal(pid2);
        require(!ex1 && !ex2, "ABORT: already executed");
        require(block.timestamp >= end1 && block.timestamp >= end2, "ABORT: voting period not finished");
        uint256 confirm = vm.envOr("CONFIRM_BROADCAST", uint256(0));
        if (confirm == 1) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
            IDAO2(DAO).execute(pid1);
            IDAO2(DAO).execute(pid2);
            vm.stopBroadcast();
            emit log_named_string("mode", "BROADCAST");
        } else {
            emit log_named_string("mode", "DRY-RUN: proposals ready to execute");
        }
    }
}
