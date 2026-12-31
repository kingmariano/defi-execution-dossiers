// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {PearSandwich} from "../src/PearSandwich.sol";

interface Vm {
    function envUint(string calldata name) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface IPearVaultView {
    function getConfig(bytes32 key) external view returns (uint256);
}

/// @notice Guarded Foundry broadcast script for EX-81 (BSC, chain id 56).
/// @dev Reads PRIVATE_KEY, RPC_URL and PEX_AMOUNT from env. Run WITHOUT --broadcast for a dry-run.
///      The script refuses to run on any chain other than 56 and verifies the caller holds PEX_AMOUNT.
///      The live state is currently capital-gated: the caller must already control ~0.84M-3.49M PEX.
contract Execute {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant PEX  = 0x6a0b66710567b6beb81A71F7e9466450a91a384b;
    address constant VAULT = 0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C;
    bytes32 constant REBASE_TIME_KEY = bytes32("rebaseTime");

    function run() external {
        require(block.chainid == 56, "WRONG_CHAIN_ID_EXPECT_56");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        uint256 pexAmount = vm.envUint("PEX_AMOUNT");
        address sender = vm.addr(pk);
        require(IERC20(PEX).balanceOf(sender) >= pexAmount, "INSUFFICIENT_PEX");
        // Rebase gate must be stale (live rebaseTime = 1680393600; chain time > 1797900000).
        require(IPearVaultView(VAULT).getConfig(REBASE_TIME_KEY) <= block.timestamp, "REBASE_NOT_READY");

        vm.startBroadcast(pk);
        PearSandwich helper = new PearSandwich();
        require(IERC20(PEX).approve(address(helper), pexAmount), "APPROVE_FAILED");
        uint256 profit = helper.execute(pexAmount);
        require(profit > 0, "NO_PROFIT");
        vm.stopBroadcast();
    }
}
