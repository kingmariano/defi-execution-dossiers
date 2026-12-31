// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;
import {KaiaDrain} from "../src/KaiaDrain.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envAddress(string calldata) external view returns (address);
}

/// @notice Guarded broadcast entry for EX-367 (Kaia mainnet chain id 8217).
/// STEP=mint  : deploys KaiaDrain; constructor mints free curve tokens in block N.
/// STEP=drain : after block number increments, calls drain() to sell tokens, unwrap WKLAY->KAIA,
///              and forward KAIA to the sender.
/// Requires env: PRIVATE_KEY, RPC_URL, CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367,
///               STEP=mint|drain, and HELPER_ADDRESS for drain.
contract Ex367Script {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    event Deployed(address indexed helper, uint256 mintBlock);

    function run() external {
        require(block.chainid == 8217, "wrong chain");
        require(bytes(vm.envString("RPC_URL")).length > 0, "RPC_URL missing");
        require(
            keccak256(bytes(vm.envString("CONFIRM_BROADCAST"))) == keccak256(bytes("YES_I_UNDERSTAND_EX367")),
            "set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367"
        );
        uint256 pk = vm.envUint("PRIVATE_KEY");
        string memory step = vm.envString("STEP");
        if (keccak256(bytes(step)) == keccak256(bytes("mint"))) {
            vm.startBroadcast(pk);
            KaiaDrain h = new KaiaDrain();
            emit Deployed(address(h), h.mintBlock());
            vm.stopBroadcast();
        } else if (keccak256(bytes(step)) == keccak256(bytes("drain"))) {
            address helper = vm.envAddress("HELPER_ADDRESS");
            require(helper != address(0), "set HELPER_ADDRESS");
            KaiaDrain h = KaiaDrain(payable(helper));
            require(address(h).code.length > 0, "no helper code");
            vm.startBroadcast(pk);
            h.drain();
            vm.stopBroadcast();
        } else {
            revert("STEP must be mint or drain");
        }
    }
}
