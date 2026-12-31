// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IPolyStake {
    function invest(address referrer, uint8 plan) external payable;
    function withdraw() external;
    function getPercent(uint8) external view returns (uint256);
    function getUserDividends(address) external view returns (uint256);
    function INVEST_MIN_AMOUNT() external view returns (uint256);
    function owner() external view returns (address);
}

contract PolyStakeScript is Script {
    address constant STAKE = 0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181;
    uint256 constant PIN = 99629000;

    function run() external {
        uint256 dry = vm.envOr("DRY_RUN", uint256(1));
        if (dry == 1) { _simulate(); return; }
        require(block.chainid == 137, "ABORT: chain id != 137");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        require(pk != 0, "ABORT: PRIVATE_KEY unset");
        uint256 st = vm.envUint("STAGE");
        if (st == 1) {
            vm.startBroadcast(pk);
            IPolyStake(STAKE).invest{value: 10 ether}(address(0), 0);
            vm.stopBroadcast();
        } else if (st == 2) {
            IPolyStake s = IPolyStake(STAKE);
            uint256 div = s.getUserDividends(vm.addr(pk));
            require(div > 10 ether, "ABORT: dividends <= 10 POL deposit (wait >= ~6.05h)");
            console2.log("poly withdraw preflight dividends wei", div);
            vm.startBroadcast(pk);
            s.withdraw();
            vm.stopBroadcast();
        } else {
            revert("ABORT: STAGE 1..2");
        }
    }

    function _simulate() internal {
        vm.createSelectFork(vm.envString("RPC_URL"), vm.envOr("FORK_BLOCK", PIN));
        IPolyStake s = IPolyStake(STAKE);
        address attacker = address(0xBEEF);
        uint256 poolBefore = STAKE.balance;
        require(s.INVEST_MIN_AMOUNT() == 10 ether, "ABORT: min deposit changed");
        vm.deal(attacker, 10 ether);
        uint256 before = attacker.balance;
        vm.prank(attacker); s.invest{value: 10 ether}(address(0), 0);
        uint256 poolAfterInvest = STAKE.balance;
        vm.warp(block.timestamp + 7 hours);
        uint256 div = s.getUserDividends(attacker);
        vm.prank(attacker); s.withdraw();
        uint256 net = attacker.balance - before;
        console2.log("poolBefore", poolBefore);
        console2.log("poolAfterInvest", poolAfterInvest);
        console2.log("getPercent0", s.getPercent(0));
        console2.log("7h raw dividends", div);
        console2.log("net POL", net);
        console2.log("poolAfterWithdraw", STAKE.balance);
        require(net == 5.032140625 ether, "ABORT: unexpected net");
        console2.log("DRY-RUN OK: Polygon fork", vm.envOr("FORK_BLOCK", PIN));
    }
}
