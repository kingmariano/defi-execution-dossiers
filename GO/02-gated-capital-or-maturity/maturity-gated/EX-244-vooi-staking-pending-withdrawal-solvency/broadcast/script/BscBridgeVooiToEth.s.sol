// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";

interface IERC20BB {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface ICCIPRouterB {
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

/// @notice EX-244 acquisition bridge (BSC -> Ethereum): burn BSC VOOI via Chainlink CCIP and release Ethereum VOOI.
/// Run against BSC chain id 56 with PRIVATE_KEY/RPC_URL_BSC in env; dry-run first without --broadcast.
contract BscBridgeVooiToEth is Script {
    address constant VOOI_BSC = 0x876cEcb73c9ED1B1526F8e35C6a5a51a31BCF341;
    address constant ROUTER_BSC = 0x34B03Cb9086d7D758AC55af71584F81A598759FE;
    address constant ETH_POOL = 0x8B8461F822FDb00943C2c7d42aa17e1CDd5626F1;
    uint64 constant ETH_SELECTOR = 5009297550715157269;

    function run() external {
        require(block.chainid == 56, "wrong chain id (BSC 56)");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        uint256 bal = IERC20BB(VOOI_BSC).balanceOf(sender);
        uint256 amount = vm.envOr("BRIDGE_AMOUNT", bal);
        require(amount > 0 && amount <= bal, "bad bridge amount");

        ICCIPRouterB.EVMTokenAmount[] memory tas = new ICCIPRouterB.EVMTokenAmount[](1);
        tas[0] = ICCIPRouterB.EVMTokenAmount({token: VOOI_BSC, amount: amount});
        ICCIPRouterB.EVM2AnyMessage memory msgReq = ICCIPRouterB.EVM2AnyMessage({
            receiver: abi.encode(ETH_POOL),
            data: hex"",
            tokenAmounts: tas,
            feeToken: address(0),
            extraArgs: hex""
        });
        uint256 fee = ICCIPRouterB(ROUTER_BSC).getFee(ETH_SELECTOR, msgReq);
        require(sender.balance >= fee, "insufficient BNB for CCIP fee");
        console2.log("BSC->ETH CCIP VOOI", amount);
        console2.log("CCIP fee wei BNB", fee);
        console2.log("sender BNB", sender.balance);

        vm.startBroadcast(pk);
        IERC20BB(VOOI_BSC).approve(ROUTER_BSC, amount);
        bytes32 messageId = ICCIPRouterB(ROUTER_BSC).ccipSend{value: fee}(ETH_SELECTOR, msgReq);
        vm.stopBroadcast();
        console2.logBytes32(messageId);
    }
}
