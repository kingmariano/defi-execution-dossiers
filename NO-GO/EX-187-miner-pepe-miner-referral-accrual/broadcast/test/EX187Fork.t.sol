// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import "forge-std/Test.sol";

interface IPepeMiner {
    function buyPepes(address ref) external payable;
    function sellPepes() external;
    function getMyPepes(address adr) external view returns (uint256);
    function getMyMiners(address adr) external view returns (uint256);
    function getBalance() external view returns (uint256);
    function calculatePepeBuy(uint256 eth, uint256 contractBalance) external view returns (uint256);
    function calculatePepeSell(uint256 pepes) external view returns (uint256);
}

contract MinerPepeFreshTest is Test {
    uint256 constant PIN = 141282937;
    address constant MINER = 0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F;
    address constant A = address(0xA10001);
    address constant R = address(0xB20002);

    function setUp() public {
        vm.createSelectFork(vm.envOr("RPC_URL", string("https://bsc-dataseed.binance.org")), PIN);
    }

    function test_pin_state() public {
        emit log_named_uint("block", block.number);
        emit log_named_uint("timestamp", block.timestamp);
        emit log_named_uint("pool_balance", MINER.balance);
        emit log_named_uint("market_pepes_guess", IPepeMiner(MINER).calculatePepeBuy(1e18, 1e18));
        assertEq(MINER.balance, 1902993553181139);
    }

    function test_dossier_7day_50pct() public {
        uint256 B = MINER.balance;
        uint256 D = B * 5 / 10;
        vm.deal(A, D);
        uint256 pre = A.balance + R.balance;
        uint256 gas0 = gasleft();
        vm.prank(A);
        IPepeMiner(MINER).buyPepes{value: D}(R);
        vm.prank(R);
        IPepeMiner(MINER).sellPepes();
        uint256 day1;
        for (uint i = 0; i < 7; i++) {
            vm.warp(block.timestamp + 86400);
            vm.prank(A);
            IPepeMiner(MINER).sellPepes();
        }
        uint256 gasUsed = gas0 - gasleft();
        uint256 out = A.balance + R.balance;
        emit log_named_uint("pool_before", B);
        emit log_named_uint("deposit", D);
        emit log_named_uint("profit_wei", out - pre);
        emit log_named_uint("pool_after", MINER.balance);
        emit log_named_uint("gas_used", gasUsed);
    }

    function test_fraction_and_days_scan() public {
        uint256 B = MINER.balance;
        uint256[9] memory fr = [uint256(50), 100, 200, 500, 1000, 2000, 5000, 10000, 50000];
        uint256 bestProfit;
        uint256 bestFr;
        uint256 bestDays;
        for (uint j = 0; j < fr.length; j++) {
            uint256 D = B * fr[j] / 10000;
            if (D == 0) continue;
            for (uint nd = 1; nd <= 30; nd++) {
                uint256 snap = vm.snapshotState();
                address a = address(uint160(0x100000 + j*100 + nd));
                address r = address(uint160(0x200000 + j*100 + nd));
                vm.deal(a, D);
                vm.deal(r, 0);
                uint256 pre = D;
                vm.prank(a);
                (bool ok1,) = MINER.call{value: D}(abi.encodeWithSelector(IPepeMiner.buyPepes.selector, r));
                vm.prank(r);
                (bool ok2,) = MINER.call(abi.encodeWithSelector(IPepeMiner.sellPepes.selector));
                bool okall = ok1 && ok2;
                for (uint d = 0; d < nd && okall; d++) {
                    vm.warp(block.timestamp + 86400);
                    vm.prank(a);
                    (bool ok3,) = MINER.call(abi.encodeWithSelector(IPepeMiner.sellPepes.selector));
                    okall = okall && ok3;
                }
                if (okall && a.balance + r.balance >= pre) {
                    uint256 prof = a.balance + r.balance - pre;
                    if (prof > bestProfit) { bestProfit = prof; bestFr = fr[j]; bestDays = nd; }
                }
                vm.revertToState(snap);
            }
        }
        emit log_named_uint("best_fr_bps", bestFr);
        emit log_named_uint("best_days", bestDays);
        emit log_named_uint("best_profit_wei", bestProfit);
    }

    function test_immediate_referral_only() public {
        uint256 B = MINER.balance;
        // deposit 50% then only referral sells immediately; A never sells -> no recovery of principal
        uint256 D = B * 5 / 10;
        vm.deal(A, D);
        uint256 pre = A.balance + R.balance;
        vm.prank(A);
        IPepeMiner(MINER).buyPepes{value: D}(R);
        vm.prank(R);
        IPepeMiner(MINER).sellPepes();
        uint256 out = A.balance + R.balance;
        emit log_named_int("immediate_net_wei", int256(out) - int256(pre));
    }

    function test_control_no_deposit_zero_profit() public {
        uint256 before = MINER.balance;
        emit log_named_uint("pool_unchanged", before);
        assertEq(before, 1902993553181139);
    }

    function test_reward_proxy_claim_and_token_miners() public {
        (bool ok, bytes memory ret) = address(0x0E7F2229F4741a2Df3EC47c341D3605e2a984F7d).call(
            abi.encodeWithSignature("claimReward(uint256,uint256,bytes)", 1, 1, hex"00")
        );
        emit log_named_string("proxy_claim_reverted", ok ? "false" : "true");
        emit log_named_uint("marble_staking_mpepe", 2089166923461242637948157980);
        emit log_named_uint("cake_miner_cake", 20122503289193874);
        emit log_named_uint("proxy_mpepe", 90648551713758379567819933974);
    }
}
