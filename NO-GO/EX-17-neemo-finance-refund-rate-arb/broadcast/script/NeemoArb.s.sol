// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {NeemoArbExecutor, IERC20} from "../src/NeemoArbExecutor.sol";

interface Vm {
    function envOr(string calldata, uint256) external returns (uint256);
    function envAddress(string calldata) external returns (address);
    function envString(string calldata) external returns (string memory);
    function addr(uint256) external returns (address);
    function startBroadcast(uint256) external;
    function startBroadcast(address) external;
    function stopBroadcast() external;
}

interface IRefundView {
    function refundStatus() external view returns (bool, uint256, uint256, uint256);
    function paused() external view returns (bool);
}

/// @notice Soneium (chain 1868) broadcast script for EX-17.
///         Default usage is simulation only (run.sh never passes --broadcast
///         unless CONFIRM_BROADCAST=YES and the user explicitly requests broadcast).
contract NeemoArbScript {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address internal constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address internal constant REFUND_MANAGER = 0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6;
    address internal constant SONEX_V3_POOL = 0xA220915d382D249FCD60E340cCD26958B17345cA; // Sonex ASTR/nsASTR fee 500
    uint256 internal constant EXPECTED_RATE = 868625700000000000; // 0.8686257 ASTR per nsASTR

    event Preflight(address indexed sender, uint256 amountIn, bool active, uint256 rate, uint256 astrBalance);
    event Result(address indexed executor, uint256 amountIn, uint256 nsOut, uint256 profit, uint256 minProfit);

    function run() external {
        require(block.chainid == 1868, "wrong chain: expect 1868");
        require(bytes(vm.envString("RPC_URL")).length > 0, "RPC_URL unset");

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender = pk != 0 ? vm.addr(pk) : vm.envAddress("SENDER_ADDRESS");
        require(sender != address(0), "sender=0");

        uint256 amountIn = vm.envOr("ASTR_IN", uint256(1725e18));
        uint256 minProfit = vm.envOr("MIN_PROFIT_WEI", uint256(8e18));
        require(amountIn > 0 && amountIn <= 3000e18, "ASTR_IN bounds 1..3000 ASTR");
        require(minProfit > 0, "MIN_PROFIT_WEI>0");

        (bool active, uint256 rate,,) = IRefundView(REFUND_MANAGER).refundStatus();
        require(active, "refund inactive");
        require(!IRefundView(REFUND_MANAGER).paused(), "refund manager paused");
        require(rate == EXPECTED_RATE, "refund rate changed");
        uint256 bal = IERC20(ASTR).balanceOf(sender);
        require(bal >= amountIn, "insufficient ASTR at sender");

        emit Preflight(sender, amountIn, active, rate, bal);

        // In simulation mode (no --broadcast) startBroadcast(address) impersonates
        // the configured sender. In broadcast mode run.sh requires PRIVATE_KEY.
        if (pk != 0) {
            vm.startBroadcast(pk);
        } else {
            vm.startBroadcast(sender);
        }

        NeemoArbExecutor executor = new NeemoArbExecutor(SONEX_V3_POOL);
        IERC20(ASTR).approve(address(executor), amountIn);
        (uint256 profit, uint256 nsOut) = executor.execute(amountIn, minProfit);
        vm.stopBroadcast();

        emit Result(address(executor), amountIn, nsOut, profit, minProfit);
    }
}
