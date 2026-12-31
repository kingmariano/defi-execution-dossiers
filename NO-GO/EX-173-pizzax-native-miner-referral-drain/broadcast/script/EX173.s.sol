// SPDX-License-Identifier: MIT
pragma solidity 0.8.18;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {PizzaXRunner, IPizzaXNativeMiner, IERC20Runner} from "../src/PizzaXRunner.sol";

/// @notice EX-173 PizzaX native miner accrual/referral drain. VERDICT: NO-GO.
/// Default DRY_RUN=true simulates the full 180-day optimal (bps=2500) cycle on a local fork
/// with no key and no broadcast. Broadcast is explicitly gated by run.sh/submit.sh env vars.
contract EX173Script is Script {
    address constant NATIVE_MINER = 0x0c869D0de4F0f3119b96221C0Ef4849cb1f1E583;
    address constant MINER_OWNER  = 0x699230c665aEbeF64B8bB4E9218b16cB4a5FFF0a;
    address constant PIZZAX_TOKEN = 0x488739D593DC2BC13Fd738CBaa35498bad5F8556;
    bytes32 constant NATIVE_KECCAK = 0xa3c9018f2c6ec4c285120cd777e48c4b98de4ffce58656d200c5be25a322d528;
    bytes32 constant TOKEN_KECCAK  = 0x5392488d3b8a2e76f252a46fc8086f381568dd4899803e803206d287abf18992;
    uint256 constant BPS = 10000;
    address constant SIM = address(0xA77AC);

    function _preflight() internal view {
        require(block.chainid == 56, "EX173: chain id must be 56");
        require(keccak256(NATIVE_MINER.code) == NATIVE_KECCAK, "EX173: native miner code changed");
        require(keccak256(PIZZAX_TOKEN.code) == TOKEN_KECCAK, "EX173: PizzaX code changed");
        require(address(NATIVE_MINER).balance > 0, "EX173: native miner empty");
        // owner() selector 0x8da5cb5b
        (bool ok, bytes memory r) = NATIVE_MINER.staticcall(abi.encodeWithSelector(bytes4(0x8da5cb5b)));
        require(ok && r.length >= 32, "EX173: owner read failed");
        require(abi.decode(r, (address)) == MINER_OWNER, "EX173: owner changed");
    }

    function run() external {
        _preflight();
        bool dryRun = vm.envOr("DRY_RUN", true);
        if (dryRun) {
            uint256 bps = vm.envOr("EX173_BPS", uint256(3000));
            uint256 days_ = vm.envOr("EX173_DAYS", uint256(120));
            require(bps > 0 && bps <= 10000, "EX173: bps range");
            uint256 B = address(NATIVE_MINER).balance;
            uint256 A = B * bps / BPS;
            vm.deal(SIM, A);
            vm.startPrank(SIM);
            PizzaXRunner runner = new PizzaXRunner();
            runner.start{value: A}();
            for (uint256 i = 0; i < days_; i++) {
                vm.warp(block.timestamp + 86400);
                runner.sell();
            }
            vm.stopPrank();
            uint256 endBal = SIM.balance;
            uint256 profit = endBal > A ? endBal - A : 0;
            console2.log("EX173_DRY_RUN block", block.number);
            console2.log("EX173_DRY_RUN bps", bps);
            console2.log("EX173_DRY_RUN days", days_);
            console2.log("EX173_DRY_RUN deposit_wei", A);
            console2.log("EX173_DRY_RUN profit_wei", profit);
            console2.log("EX173_DRY_RUN pool_after_wei", address(NATIVE_MINER).balance);
            require(profit > 0, "EX173: no profit");
            console2.log("EX173_DRY_RUN complete: no transaction signed or broadcast");
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            address sender = vm.addr(pk);
            string memory stage = vm.envString("EX173_STAGE");
            if (keccak256(bytes(stage)) == keccak256(bytes("start"))) {
                uint256 bps = vm.envOr("EX173_BPS", uint256(3000));
                uint256 B = address(NATIVE_MINER).balance;
                uint256 A = B * bps / BPS;
                require(A > 0, "EX173: zero deposit");
                require(sender.balance >= A + 0.0002 ether, "EX173: sender needs deposit + gas buffer");
                vm.startBroadcast(pk);
                PizzaXRunner runner = new PizzaXRunner();
                runner.start{value: A}();
                vm.stopBroadcast();
                console2.log("EX173_RUNNER", address(runner));
                console2.log("EX173_STAGE start complete; call --broadcast-sell daily after each 24h");
            } else if (keccak256(bytes(stage)) == keccak256(bytes("sell"))) {
                address runner = vm.envAddress("EX173_RUNNER");
                require(runner.code.length > 0, "EX173: runner has no code");
                vm.startBroadcast(pk);
                PizzaXRunner(payable(runner)).sell();
                vm.stopBroadcast();
                console2.log("EX173_STAGE sell complete", runner);
            } else {
                revert("EX173: EX173_STAGE must be start or sell");
            }
        }
    }
}
