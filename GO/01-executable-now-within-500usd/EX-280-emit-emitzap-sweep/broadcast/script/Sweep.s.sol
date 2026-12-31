// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {EmitSweeper} from "../src/EmitSweeper.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envOr(string calldata, uint256) external view returns (uint256);
    function envOr(string calldata, string calldata) external view returns (string memory);
    function addr(uint256) external view returns (address);
    function deal(address, uint256) external;
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

interface IERC20View {
    function balanceOf(address) external view returns (uint256);
}

/// @notice Guarded Foundry script. Dry-run is the default; broadcasting requires CONFIRM_BROADCAST=YES.
///         Run with: RPC_URL=<PulseChain RPC> ./run.sh
///         Broadcast: RPC_URL=<private PulseChain RPC> CONFIRM_BROADCAST=YES PRIVATE_KEY=<key> ./run.sh --broadcast
contract Sweep {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant ZAP = 0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF;
    address constant WETH = 0x02DcdD04e3F455D838cd1249292C58f3B79e3C3C;
    uint256 constant PIN_WETH = 14_647_856_750_286_778;

    event log_named_string(string key, string val);
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    event log_named_address(string key, address val);

    receive() external payable {}

    function _run(EmitSweeper sweeper) internal {
        sweeper.start{value: 5_100_000e18}();

        sweeper.processWplsPools();

        {
            uint256[] memory pids = new uint256[](10);
            address[] memory toks = new address[](10);
            pids[0]=86; toks[0]=0x02DcdD04e3F455D838cd1249292C58f3B79e3C3C;
            pids[1]=71; toks[1]=0xb17D901469B9208B17d916112988A3FeD19b5cA1;
            pids[2]=31; toks[2]=0x616cb6a245Ed4c11216Ec58D10B6A2E87271845d;
            pids[3]=82; toks[3]=0xF6f8Db0aBa00007681F8fAF16A0FDa1c9B030b11;
            pids[4]=49; toks[4]=0xc10A4Ed9b4042222d69ff0B374eddd47ed90fC1F;
            pids[5]=40; toks[5]=0x85DF7cE20A4CE0cF859804b45cB540FFE42074Da;
            pids[6]=1;  toks[6]=0x2fa878Ab3F87CC1C9737Fc071108F904c0B0C95d;
            pids[7]=2;  toks[7]=0x95B303987A60C71504D99Aa1b13B4DA07b0790ab;
            pids[8]=76; toks[8]=0x2b591e99afE9f32eAA6214f7B7629768c40Eeb39;
            pids[9]=15; toks[9]=0x5EE84583f67D5EcEa5420dBb42b462896E7f8D06;
            sweeper.processEmitBatch(pids, toks);
        }
        {
            uint256[] memory pids = new uint256[](10);
            address[] memory toks = new address[](10);
            pids[0]=79; toks[0]=0xCA942990EF21446Db490532E66992eD1EF76A82b;
            pids[1]=73; toks[1]=0xAeC4C07537B03E3E62fc066EC62401Aed5Fdd361;
            pids[2]=89; toks[2]=0xa52c3b6274dAbceF628Dc08AA80303Dca1399FE2;
            pids[3]=32; toks[3]=0xE08FC6Ce880D36a1167701028c0ae84dc3e82b8f;
            pids[4]=46; toks[4]=0x94534EeEe131840b1c0F61847c572228bdfDDE93;
            pids[5]=22; toks[5]=0x290D95b17873F75B6897844844BD204173ad25AA;
            pids[6]=53; toks[6]=0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599;
            pids[7]=12; toks[7]=0xefD766cCb38EaF1dfd701853BFCe31359239F305;
            pids[8]=93; toks[8]=0xC0372486fCab952aA2B7998876d6aa79d4Fc1938;
            pids[9]=30; toks[9]=0x4013abBf94A745EfA7cc848989Ee83424A770060;
            sweeper.processEmitBatch(pids, toks);
        }
        {
            uint256[] memory pids = new uint256[](7);
            address[] memory toks = new address[](7);
            pids[0]=33; toks[0]=0x8Da17Db850315A34532108f0f5458fc0401525f6;
            pids[1]=29; toks[1]=0x12828D4cdA7CBfAcd7586E54708A9b9674641bEd;
            pids[2]=59; toks[2]=0xD34f5ADC24d8Cc55C1e832Bdf65fFfDF80D1314f;
            pids[3]=47; toks[3]=0x456548A9B56eFBbD89Ca0309edd17a9E20b04018;
            pids[4]=20; toks[4]=0x4F076f7861f030e01db82bD60000db5d4D4D657B;
            pids[5]=43; toks[5]=0xfc56F3098533446b2226E9D526780cF40018D4c4;
            pids[6]=64; toks[6]=0xfd4d3A2fd12C7f3146428a2ebDCb489550Ae9bea;
            sweeper.processEmitBatch(pids, toks);
        }

        sweeper.sweepResidualWpls(150_000e18);
        sweeper.finalize(new address[](0));
    }

    function run() external {
        bool confirmed = keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) == keccak256(bytes("YES"));
        uint256 pk = 1;
        if (confirmed) pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        require(block.chainid == 369, "PulseChain chainId 369 required");
        require(ZAP.code.length > 0, "EmitZap code missing");
        uint256 wethBal = IERC20View(WETH).balanceOf(ZAP);
        require(wethBal >= PIN_WETH * 995 / 1000, "EmitZap WETH balance changed; re-verify state");
        if (!confirmed) {
            vm.deal(sender, 100_000_000e18);
            emit log_named_string("mode", "DRY-RUN local script execution; no broadcast");
        } else {
            emit log_named_string("mode", "BROADCAST with CONFIRM_BROADCAST=YES");
        }
        uint256 startBal = sender.balance;
        emit log_named_uint("chainid", block.chainid);
        emit log_named_address("sender", sender);
        emit log_named_uint("Zap WETH balance", wethBal);

        vm.startBroadcast(pk);
        EmitSweeper sweeper = new EmitSweeper();
        _run(sweeper);
        vm.stopBroadcast();

        emit log_named_uint("sender PLS balance after", sender.balance);
        emit log_named_int("net PLS delta (excl gas)", int256(sender.balance) - int256(startBal));
    }
}
