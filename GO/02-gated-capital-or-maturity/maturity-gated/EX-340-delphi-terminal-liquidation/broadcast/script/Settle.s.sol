// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {console2} from "forge-std/console2.sol";

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface ILmsrGateway {
    function quoteBuyExactOut(address marketProxy, uint256 outcomeIdx, uint256 sharesOut)
        external view returns (uint256 tokensIn, uint256 outcomeNewExp, uint256 newExpSum);
    function buyExactOut(address marketProxy, uint256 outcomeIdx, uint256 sharesOut, uint256 maxTokensIn)
        external returns (uint256 tokensIn, uint256 outcomeNewExp, uint256 newExpSum);
    function resolveMarket(address marketProxy) external;
    function failMarket(address marketProxy) external;
    function liquidate(address marketProxy, uint256[] calldata outcomeIndices)
        external returns (uint256[] memory sharesIn, uint256 totalTokensOut);
    function settlementLocked(address marketProxy) external view returns (bool);
    function oracleRelayer() external view returns (address);
}

interface ILmsrMarket {
    function marketStatus() external view returns (uint8);
    function balanceOf(address owner, uint256 id) external view returns (uint256);
}

/// @title EX-340 Delphi LMSR terminal-price liquidation - resolve / liquidate legs
/// @notice ACTION=resolve (permissionless at/after earliestResolveTime=1802620800)
///         or ACTION=liquidate (after relayer sets FAILED/EXPIRED).
///         Default SIMULATE=true forks state and models the full lifecycle (including the
///         relayer failure boundary as in the historical no-mock replay); it sends no tx.
///         Broadcast requires SIMULATE=false + PRIVATE_KEY + CONFIRM_BROADCAST=YES.
contract Settle is Script, StdCheats {
    uint256 constant CHAIN_ID = 685689;
    uint256 constant EARLIEST_RESOLVE = 1_802_620_800;
    address constant USDC = 0x5b32c997211621d55a89Cc5abAF1cC21F3A6ddF5;
    address constant GATEWAY = 0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747;
    address constant MARKET = 0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac;
    uint256 constant OUTCOME = 0;
    uint8 constant STATUS_FAILED = 4;

    function run() external {
        string memory rpcUrl = vm.envString("RPC_URL");
        bool simulate = vm.envOr("SIMULATE", true);
        string memory action = vm.envOr("ACTION", string("resolve"));
        ILmsrGateway gw = ILmsrGateway(GATEWAY);
        address actor;

        if (simulate) {
            vm.createSelectFork(rpcUrl);
            require(block.chainid == CHAIN_ID, "fork chain id mismatch");
            actor = address(0xA11CE);
            deal(USDC, actor, 1_000e6);
            if (keccak256(bytes(action)) == keccak256("liquidate") && ILmsrMarket(MARKET).balanceOf(actor, OUTCOME) == 0) {
                uint256 sharesOut = vm.envOr("SHARES", uint256(121e18));
                (uint256 q,,) = gw.quoteBuyExactOut(MARKET, OUTCOME, sharesOut);
                vm.startPrank(actor);
                IERC20(USDC).approve(MARKET, q);
                gw.buyExactOut(MARKET, OUTCOME, sharesOut, q);
                vm.stopPrank();
                console2.log("simulated buy shares", sharesOut);
                console2.log("simulated buy cost micro-USDC", q);
            }
            vm.warp(EARLIEST_RESOLVE + 1);
            vm.mockCall(gw.oracleRelayer(), abi.encodeWithSignature("resolveMarket(address)", MARKET), abi.encode());
            vm.startPrank(actor);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            actor = vm.addr(pk);
            vm.startBroadcast(pk);
        }

        if (keccak256(bytes(action)) == keccak256("resolve")) {
            require(block.timestamp >= EARLIEST_RESOLVE, "before earliestResolveTime");
            require(!gw.settlementLocked(MARKET), "already settlement locked");
            gw.resolveMarket(MARKET);
            console2.log("resolveMarket sent; wait for marketStatus=4 FAILED");
        } else if (keccak256(bytes(action)) == keccak256("liquidate")) {
            if (simulate) {
                require(block.timestamp >= EARLIEST_RESOLVE, "before earliest");
                if (!gw.settlementLocked(MARKET)) gw.resolveMarket(MARKET);
                if (ILmsrMarket(MARKET).marketStatus() != STATUS_FAILED) {
                    vm.stopPrank();
                    vm.prank(gw.oracleRelayer());
                    gw.failMarket(MARKET);
                    vm.startPrank(actor);
                }
            } else {
                require(ILmsrMarket(MARKET).marketStatus() == STATUS_FAILED, "market not FAILED");
            }
            uint256[] memory ids = new uint256[](1);
            ids[0] = OUTCOME;
            uint256 sharesBefore = ILmsrMarket(MARKET).balanceOf(actor, OUTCOME);
            (uint256[] memory sharesIn, uint256 tokensOut) = gw.liquidate(MARKET, ids);
            console2.log("actor", actor);
            console2.log("sharesBefore", sharesBefore);
            console2.log("sharesLiquidated", sharesIn[0]);
            console2.log("payout_micro_USDC", tokensOut);
        } else {
            revert("ACTION must be resolve or liquidate");
        }

        if (simulate) vm.stopPrank();
        else vm.stopBroadcast();
    }
}
