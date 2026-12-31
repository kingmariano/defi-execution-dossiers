// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IPFWA, IBondingCurveToken} from "../src/PfwaClaim.sol";

/// @notice EX-132 PFWA legacy market 0. Reads PRIVATE_KEY/RPC_URL from env only
///         (RPC via --rpc-url). NO-GO package: broadcast requires PRIVATE_KEY,
///         CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132 and CONFIRM_NO_GO_OVERRIDE=YES.
///         Actions: status | buy | claim
contract Execute is Script {
    address constant FACTORY = 0xFd8c213013144922Ed0f9Bc29195DE20a1Fd0D57;
    address constant IMPL = 0x5d7280c76D1497af55dAf71D48C84fA429Bc3aaa;
    address constant YES_TOKEN = 0x86F1895b12211F2385F128c5F99E46d2223C057F;
    address constant NO_TOKEN = 0x507C5052E5493746Fac99b2b8E74371B02d50800;
    address constant OWNER = 0x420944b441715E34Dd672AE0Eb4526A7AD7d1EEF;
    address constant RELAYER = 0x4f77C413e6B2c6463812EFAa2033373c075cd7d9;
    uint256 constant YES_POOL_EXPECTED = 941_718_365_738_548;
    uint256 constant YES_SUPPLY_EXPECTED = 249_563_812_994_953_333_332;

    bytes32 constant H_FACTORY = 0x76ba0150ff6600cb416841f53e16ccef91c3a4212e1e73255f1a30873d1234f8;
    bytes32 constant H_IMPL = 0xaffe770252b633d29b7728bceb8bcd7f5fa1bb2ef3ab1ca0fdd0e706f471a18f;
    bytes32 constant H_TOKEN_CLONE = 0xcc983f097211159d67733f8cf79f9e87abbe2f316c693480802cfd426737e786;

    function _eq(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }

    function preflightChecks() public view {
        require(block.chainid == 4663, "ABORT: chain id != Robinhood 4663");
        require(keccak256(FACTORY.code) == H_FACTORY, "ABORT: factory codehash changed");
        require(keccak256(IMPL.code) == H_IMPL, "ABORT: impl codehash changed");
        require(keccak256(YES_TOKEN.code) == H_TOKEN_CLONE, "ABORT: YES clone codehash changed");
        require(keccak256(NO_TOKEN.code) == H_TOKEN_CLONE, "ABORT: NO clone codehash changed");
        require(IPFWA(FACTORY).owner() == OWNER, "ABORT: owner changed");
        require(IPFWA(FACTORY).relayer() == RELAYER, "ABORT: relayer changed");
        require(IPFWA(FACTORY).postExpirationGrace() == 172800, "ABORT: grace changed");
        (string memory nm, uint8 mtype, uint256 expiry, bool resolved, address creator, uint256 winOpt, uint256 optCount) = IPFWA(FACTORY).getMarket(0);
        require(mtype == 2 && expiry == 1788303260 && !resolved && creator == OWNER && winOpt == 0 && optCount == 2, "ABORT: market0 changed");
        require(bytes(nm).length > 0, "ABORT: empty market name");
        address[] memory opts = IPFWA(FACTORY).getOptionTokenAddresses(0);
        require(opts.length == 2 && opts[0] == YES_TOKEN && opts[1] == NO_TOKEN, "ABORT: option tokens changed");
        require(expiry + IPFWA(FACTORY).postExpirationGrace() < block.timestamp, "ABORT: not past grace");
        require(IBondingCurveToken(YES_TOKEN).marketResolved() == false, "ABORT: YES resolved");
        require(IBondingCurveToken(NO_TOKEN).marketResolved() == false, "ABORT: NO resolved");
        require(IBondingCurveToken(YES_TOKEN).totalSupply() == YES_SUPPLY_EXPECTED, "ABORT: YES supply changed");
        require(YES_TOKEN.balance == YES_POOL_EXPECTED, "ABORT: YES pool changed");
        require(NO_TOKEN.balance == 0, "ABORT: NO pool changed");
        require(IBondingCurveToken(NO_TOKEN).costToBuy(1) == 0, "ABORT: NO costToBuy(1) != 0");
        require(IBondingCurveToken(NO_TOKEN).costToBuyWithFee(1) == 0, "ABORT: NO costToBuyWithFee(1) != 0");
        require(IBondingCurveToken(YES_TOKEN).fixedRedemptionPrice() == 0, "ABORT: YES fixed price set");
        require(IBondingCurveToken(NO_TOKEN).fixedRedemptionPrice() == 0, "ABORT: NO fixed price set");
    }

    function run() external {
        uint256 dryRun = vm.envOr("DRY_RUN", uint256(1));
        string memory action = vm.envOr("ACTION", string("status"));
        preflightChecks();
        if (_eq(action, "status")) {
            (, , uint256 expiry, bool resolved, , , ) = IPFWA(FACTORY).getMarket(0);
            console2.log("EX132-chain-id", block.chainid);
            console2.log("EX132-market-resolved", resolved);
            console2.log("EX132-expiry", expiry);
            console2.log("EX132-yes-pool-wei", YES_TOKEN.balance);
            console2.log("EX132-no-supply", IBondingCurveToken(NO_TOKEN).totalSupply());
            console2.log("EX132-no-costToBuy1", IBondingCurveToken(NO_TOKEN).costToBuy(1));
            console2.log("EX132-no-costToBuyWithFee1", IBondingCurveToken(NO_TOKEN).costToBuyWithFee(1));
            console2.log("EX132-no-resolved", IBondingCurveToken(NO_TOKEN).marketResolved());
            console2.log("EX132-STATUS_OK");
            return;
        }
        require(_eq(action, "buy") || _eq(action, "claim"), "ABORT: unknown ACTION");

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender = vm.envOr("SENDER_ADDRESS", address(0));
        if (sender == address(0) && pk != 0) sender = vm.addr(pk);
        if (sender == address(0)) sender = address(0x000000000000000000000000000000000000bEEF);
        bool broadcast = dryRun == 0;
        if (broadcast) {
            require(pk != 0, "ABORT: PRIVATE_KEY required");
            require(
                keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) ==
                    keccak256(bytes("YES_I_UNDERSTAND_EX132")),
                "ABORT: CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132 required"
            );
            require(
                keccak256(bytes(vm.envOr("CONFIRM_NO_GO_OVERRIDE", string("")))) ==
                    keccak256(bytes("YES")),
                "ABORT: NO-GO package requires CONFIRM_NO_GO_OVERRIDE=YES"
            );
            require(sender == vm.addr(pk), "ABORT: SENDER_ADDRESS != PRIVATE_KEY address");
            vm.startBroadcast(pk);
        } else {
            vm.startPrank(sender);
        }

        if (_eq(action, "buy")) {
            require(IBondingCurveToken(NO_TOKEN).totalSupply() == 0, "ABORT: NO supply already minted (race lost)");
            require(IBondingCurveToken(NO_TOKEN).balanceOf(sender) == 0, "ABORT: sender already holds NO");
            IBondingCurveToken(NO_TOKEN).buy{value: 0}(1);
            require(IBondingCurveToken(NO_TOKEN).balanceOf(sender) == 1, "buy failed");
            console2.log("EX132-buy-minted-1wei-NO-to", sender);
        } else {
            require(IBondingCurveToken(NO_TOKEN).marketResolved(), "ABORT: market not resolved yet (resolver is owner/relayer only)");
            require(IBondingCurveToken(NO_TOKEN).balanceOf(sender) >= 1, "ABORT: sender has no NO dust");
            uint256 beforeBal = sender.balance;
            IBondingCurveToken(NO_TOKEN).claimWinnings();
            console2.log("EX132-claim-payout-wei", sender.balance - beforeBal);
        }

        if (broadcast) vm.stopBroadcast(); else vm.stopPrank();
    }
}
