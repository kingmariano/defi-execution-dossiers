// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";

interface IVooiStakingC {
    function claimWithdraw() external;
    function paused() external view returns (bool);
    function withdrawRequests(address) external view returns (uint256 amount, uint256 availableTimestamp);
    function balanceOf(address) external view returns (uint256);
}

interface IERC20C { function balanceOf(address) external view returns (uint256); }

/// @notice EX-244 stage 3 (Ethereum mainnet): claimWithdraw once the 7-day cooldown has elapsed.
contract ClaimVooi is Script {
    address constant VOOI = 0xb31561F0e2aaC72406103b1926356D756F07A481;
    address constant STAKING = 0xC02aCddce5A54E47615c2B908707d79eCd188373;

    function run() external {
        require(block.chainid == 1, "wrong chain id");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        IVooiStakingC staking = IVooiStakingC(STAKING);
        require(!staking.paused(), "paused");
        (uint256 amount, uint256 ts) = staking.withdrawRequests(sender);
        require(amount > 0, "no withdrawal request");
        require(block.timestamp >= ts, "cooldown not elapsed");
        console2.log("stage claim sender", sender);
        console2.log("claim VOOI", amount);
        console2.log("availableTimestamp", ts);
        console2.log("now", block.timestamp);

        vm.startBroadcast(pk);
        staking.claimWithdraw();
        vm.stopBroadcast();

        console2.log("VOOI wallet after", IERC20C(VOOI).balanceOf(sender));
    }
}
