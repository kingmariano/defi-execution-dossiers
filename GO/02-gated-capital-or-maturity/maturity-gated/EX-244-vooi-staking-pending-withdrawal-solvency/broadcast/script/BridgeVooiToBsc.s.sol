// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";

interface IERC20B {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface ICCIPRouter {
    struct EVMTokenAmount { address token; uint256 amount; }
    struct EVM2AnyMessage {
        bytes receiver;
        bytes data;
        EVMTokenAmount[] tokenAmounts;
        address feeToken;
        bytes extraArgs;
    }
    function getFee(uint64 destinationChainSelector, EVM2AnyMessage calldata message) external view returns (uint256);
    function ccipSend(uint64 destinationChainSelector, EVM2AnyMessage calldata message) external payable returns (bytes32);
}

/// @notice EX-244 stage 4 (Ethereum mainnet): bridge claimed VOOI back to BSC via Chainlink CCIP.
/// Destination selector 11344663589394136015 (BSC), receiver = BSC BurnMintTokenPool; fee paid in ETH.
contract BridgeVooiToBsc is Script {
    address constant VOOI = 0xb31561F0e2aaC72406103b1926356D756F07A481;
    address constant ROUTER = 0x80226fc0Ee2b096224EeAc085Bb9a8cba1146f7D;
    address constant BSC_POOL = 0x4D275A287B86E423E01CceE66F4e3313B5F47Cf7;
    uint64 constant BSC_SELECTOR = 11344663589394136015;

    function run() external {
        require(block.chainid == 1, "wrong chain id");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        uint256 bal = IERC20B(VOOI).balanceOf(sender);
        uint256 amount = vm.envOr("BRIDGE_AMOUNT", bal);
        require(amount > 0 && amount <= bal, "bad bridge amount");

        ICCIPRouter.EVMTokenAmount[] memory tas = new ICCIPRouter.EVMTokenAmount[](1);
        tas[0] = ICCIPRouter.EVMTokenAmount({token: VOOI, amount: amount});
        ICCIPRouter.EVM2AnyMessage memory msgReq = ICCIPRouter.EVM2AnyMessage({
            receiver: abi.encode(BSC_POOL),
            data: hex"",
            tokenAmounts: tas,
            feeToken: address(0),
            extraArgs: hex"" // CCIP default 200k gas limit when empty
        });
        uint256 fee = ICCIPRouter(ROUTER).getFee(BSC_SELECTOR, msgReq);
        require(sender.balance >= fee, "insufficient ETH for CCIP fee");
        console2.log("stage bridge VOOI", amount);
        console2.log("CCIP fee wei", fee);
        console2.log("sender ETH", sender.balance);

        vm.startBroadcast(pk);
        IERC20B(VOOI).approve(ROUTER, amount);
        bytes32 messageId = ICCIPRouter(ROUTER).ccipSend{value: fee}(BSC_SELECTOR, msgReq);
        vm.stopBroadcast();
        console2.logBytes32(messageId);
    }
}
