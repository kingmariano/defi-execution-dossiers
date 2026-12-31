// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";

interface IERC20V {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function allowance(address, address) external view returns (uint256);
}

interface IVooiStakingS {
    function stake(uint256 amount) external;
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function targetRewardApr() external view returns (uint256);
    function cooldownPeriod() external view returns (uint256);
    function rewardBuffer() external view returns (uint256);
    function paused() external view returns (bool);
    function owner() external view returns (address);
    function stakingToken() external view returns (address);
}

/// @notice EX-244 stage 1 (Ethereum mainnet): approve exact VOOI and stake it in VooiStaking.
/// Dry-run default via run.sh; broadcast requires --broadcast + CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX244.
contract StakeVooi is Script {
    address constant VOOI = 0xb31561F0e2aaC72406103b1926356D756F07A481;
    address constant STAKING = 0xC02aCddce5A54E47615c2B908707d79eCd188373;
    uint256 constant DEFAULT_AMOUNT = 59822306873029302354793; // Kyber BSC 300 USDT buy quote

    function run() external {
        require(block.chainid == 1, "wrong chain id");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        uint256 amount = vm.envOr("AMOUNT_VOOI", DEFAULT_AMOUNT);

        IVooiStakingS staking = IVooiStakingS(STAKING);
        require(staking.owner() == 0xa33B473770aFf999Dd661F819F0D5AF101482cA0, "owner changed");
        require(staking.stakingToken() == VOOI, "staking token changed");
        require(!staking.paused(), "paused");
        require(staking.targetRewardApr() == 2000, "APR changed from 2000");
        require(staking.cooldownPeriod() == 7 days, "cooldown changed");
        require(staking.rewardBuffer() == 0, "rewardBuffer changed");
        require(IERC20V(VOOI).balanceOf(sender) >= amount, "insufficient VOOI");
        console2.log("stage stake chainId", block.chainid);
        console2.log("sender", sender);
        console2.log("amount VOOI", amount);
        console2.log("apr", staking.targetRewardApr());
        console2.log("cooldown", staking.cooldownPeriod());
        console2.log("paused", staking.paused());

        vm.startBroadcast(pk);
        IERC20V(VOOI).approve(STAKING, amount);
        staking.stake(amount);
        vm.stopBroadcast();

        console2.log("staked VS balance", staking.balanceOf(sender));
        console2.log("total supply after", staking.totalSupply());
    }
}
