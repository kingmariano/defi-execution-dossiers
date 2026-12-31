// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console2} from "forge-std/Script.sol";

interface IERC20X { function balanceOf(address) external view returns (uint256); }
interface IFundX {
    function getAvailableFundsDetails(address) external view returns (uint256 amount, uint256 carryFee, uint256 nextUserPayoutIndex);
    function withdraw() external;
    function userNextPayout(address) external view returns (uint256);
    function carryCollected(uint256) external view returns (bool);
    function payoutInvestorCount(uint256) external view returns (uint256);
    function getPayoutsCount() external view returns (uint256);
    function currentState() external view returns (bytes32);
    function investmentNft() external view returns (address);
}
struct StakingPosition { uint256 amount; uint256 value; uint256 duration; uint256 startTimestamp; }
interface IStakingX {
    function stakeDetails(address,address) external view returns (StakingPosition memory);
    function unstake(address) external;
    function calculateDiscountForPastInvestmentValue(address,address,uint256) external view returns (uint256);
    function previousStakes(address,address) external view returns (uint256[] memory); // not used in script ABI-safe path
}
interface INFTX {
    function getInvestmentValue(address) external view returns (uint256);
    function getPastInvestmentValue(address,uint256) external view returns (uint256);
}

/// @notice EX-361 Common Wealth carry-fee double-payout via ended-stake PreviousStake.
/// NO-GO for an unprivileged third-party attacker: unstake()/withdraw() use msg.sender
/// and only an account that already held the InvestmentNFT at the payout snapshot
/// AND has a stake/ended stake can realize the extra USDC. The default package
/// caller has no entitlement (fresh address returns 0; unstake/withdraw revert).
/// Broadcast is gated by double confirmation and requires PRIVATE_KEY of a
/// qualifying existing investor account.
contract CommonWealthCarry is Script {
    address constant FUND = 0xdddf2D5BD302eBdf72CA29800Cd55B4d27787069;
    address constant STAKING = 0x5E71a0c7022D02639dFfAA386a0044c51b3B339b;
    address constant NFT = 0x70D1ba374e89Be5bB863e35E409f4F47af2c8040;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant WLTH = 0x99b2B1A2aDB02B38222ADcD057783D7e5D1FCC7D;
    address constant HOLDER = 0xA6e5Fde4e6D81FbDa6184cC56E9E031825231d85;
    bytes32 constant IMPL_SLOT = 0x360894a13BA1A3210667c828492Db98dcA3e2076cc3735a920a3ca505d382bbc;
    address constant FUND_IMPL = 0x6A03EF8156ca0D239518b975aA4619729876dd8E;
    address constant STAKING_IMPL = 0xed7b975A6E1a73122cF30267A597D655a7fc4A8f;
    address constant NFT_IMPL = 0xC175DaE30e8194080060EbF6221B1B6810C8afCC;
    bytes32 constant H_PROXY = 0x4D9BE648c5BF39973670d9f8b481d5D0B971e6a2db2deccc6b98cde21c5dd83e;
    bytes32 constant H_FUND_IMPL = 0x0a0F6f244eb82d6032B3bc61ab456426f7a0ac0Fd0ccdecab7ac132e81811d1a;
    bytes32 constant H_STAKING_IMPL = 0xb136e589975AB1dD409C9875342160D043C29a67ceaa5e0fdd75a759e1bed651;
    bytes32 constant H_NFT_IMPL = 0x90b25C0b18b2f7D2D049b14cf6545610165dB3c0f63565cf721344a199298824;

    function _eq(string memory a, string memory b) internal pure returns (bool) { return keccak256(bytes(a)) == keccak256(bytes(b)); }

    function _logAccount(address who, string memory tag) internal view {
        StakingPosition memory pos = IStakingX(STAKING).stakeDetails(who, FUND);
        (uint256 avail, uint256 carry, uint256 nextGlobal) = IFundX(FUND).getAvailableFundsDetails(who);
        console2.log(tag, who);
        console2.log("  stake_amount_wlth", pos.amount);
        console2.log("  stake_value_usdc6", pos.value);
        console2.log("  stake_start", pos.startTimestamp);
        console2.log("  stake_duration", pos.duration);
        console2.log("  stake_ended", (pos.startTimestamp + pos.duration <= block.timestamp) ? 1 : 0);
        console2.log("  nft_value_usdc6", INFTX(NFT).getInvestmentValue(who));
        console2.log("  nft_past_value_70000000", INFTX(NFT).getPastInvestmentValue(who, 70_000_000));
        console2.log("  available_usdc6", avail);
        console2.log("  carry_fee_usdc6", carry);
        console2.log("  global_next_unlock", nextGlobal);
        console2.log("  userNextPayout", IFundX(FUND).userNextPayout(who));
    }

    function run() external {
        require(block.chainid == 8453, "wrong chain: Base 8453 required");
        require(FUND.codehash == H_PROXY && STAKING.codehash == H_PROXY && NFT.codehash == H_PROXY, "proxy codehash changed");
        address fImpl = address(uint160(uint256(vm.load(FUND, IMPL_SLOT))));
        address sImpl = address(uint160(uint256(vm.load(STAKING, IMPL_SLOT))));
        address nImpl = address(uint160(uint256(vm.load(NFT, IMPL_SLOT))));
        require(fImpl == FUND_IMPL && fImpl.codehash == H_FUND_IMPL, "fund impl changed");
        require(sImpl == STAKING_IMPL && sImpl.codehash == H_STAKING_IMPL, "staking impl changed");
        require(nImpl == NFT_IMPL && nImpl.codehash == H_NFT_IMPL, "nft impl changed");
        require(IFundX(FUND).currentState() == bytes32("FundsDeployed"), "fund not in FundsDeployed state");
        require(IFundX(FUND).getPayoutsCount() == 8, "payout count changed");
        require(IFundX(FUND).carryCollected(4) && IFundX(FUND).carryCollected(5) && IFundX(FUND).carryCollected(6) && IFundX(FUND).carryCollected(7), "carryCollected 4..7 changed");
        console2.log("chainid", block.chainid);
        console2.log("block.timestamp", block.timestamp);
        console2.log("fund_usdc_balance", IERC20X(USDC).balanceOf(FUND));
        console2.log("NO-GO: holder-only path; fresh unprivileged addresses have 0 entitlement"); 
        _logAccount(HOLDER, "REFERENCE_HOLDER_0xA6e5");

        string memory stage = vm.envOr("STAGE", string("both"));
        bool confirmed = _eq(vm.envOr("CONFIRM_BROADCAST", string("")), "YES")
            && _eq(vm.envOr("ALLOW_NOGO_EX361", string("")), "YES");

        if (!confirmed) {
            address caller = vm.envOr("CALLER", address(0));
            if (caller != address(0)) { _logAccount(caller, "CALLER_PROBE"); }
            console2.log("DRY-RUN (default): read-only preflight only, no key read, no transaction sent");
            console2.log("Holder path is fork-proven: unstake turns ended stake into PreviousStake (discount 633->1995 bps), withdraw pays +199.160941 USDC extra vs pre-unstake.");
            console2.log("No permissionless path: fresh address available=0, past NFT value=0, unstake/withdraw revert; buying/transferring NFT does not transfer historical checkpoint.");
            console2.log("DRY-RUN COMPLETE");
            return;
        }

        uint256 pk = vm.envUint("PRIVATE_KEY"); // env only, never printed
        address sender = vm.addr(pk);
        console2.log("broadcast sender", sender);
        console2.log("stage", stage);
        StakingPosition memory pos = IStakingX(STAKING).stakeDetails(sender, FUND);
        (uint256 avail, , ) = IFundX(FUND).getAvailableFundsDetails(sender);
        require(pos.startTimestamp > 0, "sender has no staking position in tSPAX");
        require(pos.startTimestamp + pos.duration <= block.timestamp, "sender stake not ended");
        require(avail > 0, "sender has no unclaimed entitlement");
        require(IERC20X(USDC).balanceOf(FUND) >= avail, "fund USDC insufficient");

        if (_eq(stage, "unstake")) {
            console2.log("unstaking ended position into PreviousStake");
            vm.startBroadcast(pk);
            IStakingX(STAKING).unstake(FUND);
            vm.stopBroadcast();
        } else if (_eq(stage, "withdraw")) {
            console2.log("withdrawing recomputed entitlement");
            vm.startBroadcast(pk);
            IFundX(FUND).withdraw();
            vm.stopBroadcast();
        } else if (_eq(stage, "both")) {
            console2.log("unstake then withdraw in one broadcast batch (2 sequential txs)");
            vm.startBroadcast(pk);
            IStakingX(STAKING).unstake(FUND);
            IFundX(FUND).withdraw();
            vm.stopBroadcast();
        } else {
            revert("unknown STAGE: use unstake|withdraw|both");
        }
        console2.log("done");
    }
}
