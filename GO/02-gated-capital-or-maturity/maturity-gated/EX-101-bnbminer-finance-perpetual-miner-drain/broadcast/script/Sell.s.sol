// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
}

interface IMiner {
    function initialized() external view returns (bool);
    function sellEggs() external;
    function getMyEggs() external view returns (uint256);
}

/// @notice Unprivileged BNBMiner sellEggs after >= 30 days since lastHatch.
/// Reads PRIVATE_KEY from env only; caller must be the account that bought/holds miners.
contract Sell {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    IMiner constant MINER = IMiner(0xce93F9827813761665CE348e33768Cb1875a9704);
    uint256 constant CHAIN_ID = 56;

    event log_named_uint(string key, uint256 val);

    function run() external {
        require(block.chainid == CHAIN_ID, "wrong chain: expected BSC 56");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        require(MINER.initialized(), "BNBMiner not initialized");
        emit log_named_uint("chainid", block.chainid);
        vm.startBroadcast(pk);
        MINER.sellEggs();
        vm.stopBroadcast();
    }
}
