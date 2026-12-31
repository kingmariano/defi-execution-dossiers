// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";
import "../src/Common.sol";

/// Step 2: after >= 96h and <= 216h from T0 (and only if YES is still the finalized answer),
/// execute the approved Disbursement.withdraw(attacker, withdrawAmount) through the Safe module.
contract ExecuteProposal is Script, GnosisRealityCommon {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address attacker = vm.addr(pk);
        _checkCommon(true);

        string memory path = vm.envOr("PLAN_PATH", string("./plan.json"));
        string memory json = vm.readFile(path);
        string memory proposalId = vm.parseJsonString(json, ".proposalId");
        bytes32 questionHash = vm.parseJsonBytes32(json, ".questionHash");
        bytes32 questionId = vm.parseJsonBytes32(json, ".questionId");
        uint256 withdrawAmount = vm.parseJsonUint(json, ".withdrawAmountWei");
        address planAttacker = vm.parseJsonAddress(json, ".attacker");
        require(planAttacker == attacker, "plan attacker != PRIVATE_KEY address");

        IRealityModule module = IRealityModule(MODULE);
        IDisbursement disp = IDisbursement(DISB);
        IRealityOracle oracle = IRealityOracle(ORACLE);
        require(module.questionIds(questionHash) == questionId, "question id mismatch");
        require(oracle.resultFor(questionId) == bytes32(uint256(1)), "question not finalized YES");
        require(oracle.getBond(questionId) >= 100 ether, "bond below minimum");
        uint32 fin = oracle.getFinalizeTS(questionId);
        require(uint256(fin) + 172800 < block.timestamp, "cooldown not elapsed");
        require(uint256(fin) + 604800 >= block.timestamp, "answer expired");
        require(disp.calcMaxWithdraw() >= withdrawAmount, "withdraw exceeds vested max");
        require(IERC20(GNO).balanceOf(DISB) >= withdrawAmount, "insufficient GNO balance");

        bytes memory data = abi.encodeWithSelector(IDisbursement.withdraw.selector, attacker, withdrawAmount);
        bytes32[] memory txHashes = new bytes32[](1);
        txHashes[0] = module.getTransactionHash(DISB, 0, data, 0, 0);
        require(!module.executedProposalTransactions(questionHash, txHashes[0]), "already executed");

        console2.log("executing proposal, withdraw GNO", withdrawAmount / 1e18);
        vm.startBroadcast(pk);
        module.executeProposalWithIndex(proposalId, txHashes, DISB, 0, data, 0, 0);
        vm.stopBroadcast();
    }
}
