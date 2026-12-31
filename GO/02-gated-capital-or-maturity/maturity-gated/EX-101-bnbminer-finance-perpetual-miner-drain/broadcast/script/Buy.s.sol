// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
}

interface IMiner {
    function initialized() external view returns (bool);
    function marketEggs() external view returns (uint256);
    function buyEggs(address ref) external payable;
}

/// @notice Unprivileged BNBMiner purchase: buys eggs and hatches them into miners for msg.sender.
/// Reads PRIVATE_KEY and BUY_AMOUNT_WEI from env only; never hardcode keys.
contract Buy {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    IMiner constant MINER = IMiner(0xce93F9827813761665CE348e33768Cb1875a9704);
    uint256 constant CHAIN_ID = 56;

    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);

    function run() external {
        require(block.chainid == CHAIN_ID, "wrong chain: expected BSC 56");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        uint256 amount = vm.envUint("BUY_AMOUNT_WEI");
        require(amount > 0, "BUY_AMOUNT_WEI must be > 0");
        require(MINER.initialized(), "BNBMiner not initialized");
        uint256 me = MINER.marketEggs();
        require(me > 0, "marketEggs zero");
        emit log_named_uint("chainid", block.chainid);
        emit log_named_uint("buy_amount_wei", amount);
        emit log_named_uint("marketEggs_before", me);
        vm.startBroadcast(pk);
        MINER.buyEggs{value: amount}(address(0));
        vm.stopBroadcast();
        emit log_named_uint("marketEggs_after", MINER.marketEggs());
    }
}
