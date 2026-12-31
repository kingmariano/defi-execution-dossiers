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
        external
        view
        returns (uint256 tokensIn, uint256 outcomeNewExp, uint256 newExpSum);

    function buyExactOut(address marketProxy, uint256 outcomeIdx, uint256 sharesOut, uint256 maxTokensIn)
        external
        returns (uint256 tokensIn, uint256 outcomeNewExp, uint256 newExpSum);

    function settlementLocked(address marketProxy) external view returns (bool);
    function oracleRelayer() external view returns (address);
}

interface ILmsrMarket {
    function marketStatus() external view returns (uint8);
    function balanceOf(address owner, uint256 id) external view returns (uint256);
}

/// @title EX-340 Delphi LMSR terminal-price liquidation - buy leg
/// @notice Gensyn Mainnet (chain id 685689), Super Bowl LXI LMSR market.
///         Default mode is SIMULATE=true (fork simulation, no key required, no tx sent).
///         Broadcast requires SIMULATE=false, PRIVATE_KEY in env, and run.sh/submit.sh
///         with CONFIRM_BROADCAST=YES (forge --broadcast).
contract Broadcast is Script, StdCheats {
    uint256 constant CHAIN_ID = 685689;
    address constant USDC = 0x5b32c997211621d55a89Cc5abAF1cC21F3A6ddF5;
    address constant GATEWAY = 0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747;
    address constant MARKET = 0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac;
    uint256 constant OUTCOME = 0;
    uint8 constant STATUS_OPEN = 0;

    function run() external {
        string memory rpcUrl = vm.envString("RPC_URL");
        bool simulate = vm.envOr("SIMULATE", true);
        uint256 sharesOut = vm.envOr("SHARES", uint256(121e18));
        uint256 slippageBps = vm.envOr("SLIPPAGE_BPS", uint256(50));

        ILmsrGateway gw = ILmsrGateway(GATEWAY);
        require(block.chainid == CHAIN_ID || simulate, "wrong chain id");

        address actor;
        if (simulate) {
            vm.createSelectFork(rpcUrl);
            require(block.chainid == CHAIN_ID, "fork chain id mismatch");
            actor = address(0xA11CE);
            deal(USDC, actor, 1_000e6);
            vm.startPrank(actor);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            actor = vm.addr(pk);
            vm.startBroadcast(pk);
        }

        require(ILmsrMarket(MARKET).marketStatus() == STATUS_OPEN, "market not OPEN");
        require(!gw.settlementLocked(MARKET), "settlement already locked");

        (uint256 quotedIn,,) = gw.quoteBuyExactOut(MARKET, OUTCOME, sharesOut);
        uint256 maxTokensIn = (quotedIn * (10_000 + slippageBps)) / 10_000;
        require(IERC20(USDC).balanceOf(actor) >= quotedIn, "insufficient USDC; fund wallet on Gensyn");
        IERC20(USDC).approve(MARKET, quotedIn);
        (uint256 tokensIn, uint256 outcomeNewExp, uint256 newExpSum) =
            gw.buyExactOut(MARKET, OUTCOME, sharesOut, maxTokensIn);

        console2.log("actor", actor);
        console2.log("sharesOut", sharesOut);
        console2.log("quotedIn", quotedIn);
        console2.log("tokensIn", tokensIn);
        console2.log("maxTokensIn", maxTokensIn);
        console2.log("outcomeNewExp", outcomeNewExp);
        console2.log("newExpSum", newExpSum);
        console2.log("sharesHeld", ILmsrMarket(MARKET).balanceOf(actor, OUTCOME));
        console2.log("hold until earliestResolveTime 1802620800 then run Settle.s.sol");

        if (simulate) vm.stopPrank();
        else vm.stopBroadcast();
    }
}
