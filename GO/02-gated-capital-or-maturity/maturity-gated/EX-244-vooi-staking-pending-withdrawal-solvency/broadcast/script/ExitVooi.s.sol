// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";

interface IVooiStakingX {
    function exit() external;
    function balanceOf(address) external view returns (uint256);
    function paused() external view returns (bool);
    function withdrawRequests(address) external view returns (uint256 amount, uint256 availableTimestamp);
}

/// @notice EX-244 stage 2 (Ethereum mainnet): exit() compounds accrued reward and withdraws all VS.
/// Creates a 7-day withdrawal request. Dry-run default; guarded broadcast via run.sh.
contract ExitVooi is Script {
    address constant STAKING = 0xC02aCddce5A54E47615c2B908707d79eCd188373;

    function run() external {
        require(block.chainid == 1, "wrong chain id");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        IVooiStakingX staking = IVooiStakingX(STAKING);
        require(!staking.paused(), "paused");
        uint256 shares = staking.balanceOf(sender);
        require(shares > 0, "no VS shares to exit");
        console2.log("stage exit sender", sender);
        console2.log("VS shares", shares);
        console2.log("cooldown seconds", uint256(7 days));

        vm.startBroadcast(pk);
        staking.exit();
        vm.stopBroadcast();

        (uint256 amount, uint256 ts) = staking.withdrawRequests(sender);
        require(amount > 0, "no withdrawal request created");
        console2.log("withdraw request VOOI", amount);
        console2.log("availableTimestamp", ts);
    }
}
