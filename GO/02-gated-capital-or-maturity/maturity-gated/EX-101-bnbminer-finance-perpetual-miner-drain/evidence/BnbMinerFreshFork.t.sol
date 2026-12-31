// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface VmF {
    function warp(uint256) external;
    function deal(address, uint256) external;
    function prank(address) external;
}

interface IMiner {
    function buyEggs(address ref) external payable;
    function sellEggs() external;
    function getBalance() external view returns (uint256);
    function marketEggs() external view returns (uint256);
    function hatcheryMiners(address) external view returns (uint256);
    function getMyEggs() external view returns (uint256);
}

contract BnbMinerFreshForkTest {
    VmF constant vm = VmF(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant MINER = 0xce93F9827813761665CE348e33768Cb1875a9704;
    address constant GOOSE = 0x3f542935598ca932A4a7279e30d797aca1e110b1;
    address constant ATK = address(0xA11CE);

    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);

    function _runCycles(address target, uint256 buyWei, uint256 cycles) internal returns (uint256 profit, uint256 gasBuy, uint256 gasSell) {
        IMiner m = IMiner(target);
        vm.deal(ATK, 10 ether);
        uint256 b0 = ATK.balance;
        uint256 g0 = gasleft();
        vm.prank(ATK);
        m.buyEggs{value: buyWei}(address(0));
        gasBuy = g0 - gasleft();
        uint256 gs = 0;
        for (uint256 i = 0; i < cycles; i++) {
            vm.warp(block.timestamp + (target == MINER ? 30 days : 1 days));
            uint256 g1 = gasleft();
            vm.prank(ATK);
            m.sellEggs();
            gs += g1 - gasleft();
        }
        gasSell = gs;
        uint256 b1 = ATK.balance;
        profit = b1 > b0 ? b1 - b0 : 0;
        emit log_named_uint("initial_wei", b0);
        emit log_named_uint("final_wei", b1);
        emit log_named_uint("profit_wei", b1 - b0);
        emit log_named_uint("contract_balance_after_wei", m.getBalance());
        emit log_named_uint("marketEggs_after", m.marketEggs());
        emit log_named_uint("gas_buy", gasBuy);
        emit log_named_uint("gas_sells_total", gasSell);
        if (target == MINER) { emit log_named_uint("miners", m.hatcheryMiners(ATK)); }
    }

    function testForkFresh_ImmediateSellReverts() public {
        IMiner m = IMiner(MINER);
        vm.deal(ATK, 10 ether);
        vm.prank(ATK);
        m.buyEggs{value: 0.33 ether}(address(0));
        vm.prank(ATK);
        (bool ok, bytes memory ret) = MINER.call(abi.encodeWithSelector(IMiner.sellEggs.selector));
        emit log_named_string("immediate_sell_success", ok ? "true" : "false");
        emit log_named_uint("ret_len", ret.length);
        require(!ok, "immediate sell must revert");
        emit log_named_uint("buyer_miners_after_buy", m.hatcheryMiners(ATK));
        emit log_named_uint("getMyEggs_immediate", m.getMyEggs());
    }

    function testForkFresh_Optimal2Cycles() public {
        (uint256 p, uint256 gb, uint256 gs) = _runCycles(MINER, 0.329 ether, 2);
        emit log_named_string("case", "BNBMiner 0.329 BNB 2 cycles (60d)");
        emit log_named_uint("gas_buy", gb);
        emit log_named_uint("gas_sells_total", gs);
        require(p > 0, "not profitable");
    }

    function testForkFresh_2CyclesDossierSize() public {
        (uint256 p, uint256 gb, uint256 gs) = _runCycles(MINER, 0.5 ether, 2);
        emit log_named_string("case", "BNBMiner 0.5 BNB 2 cycles (60d)");
        emit log_named_uint("gas_buy", gb);
        emit log_named_uint("gas_sells_total", gs);
        require(p > 0, "not profitable");
    }

    function testForkFresh_Optimal5Cycles() public {
        (uint256 p, uint256 gb, uint256 gs) = _runCycles(MINER, 0.679 ether, 5);
        emit log_named_string("case", "BNBMiner 0.679 BNB 5 cycles (150d)");
        emit log_named_uint("gas_buy", gb);
        emit log_named_uint("gas_sells_total", gs);
        require(p > 0, "not profitable");
    }

    function testForkFresh_Optimal12Cycles() public {
        (uint256 p, uint256 gb, uint256 gs) = _runCycles(MINER, 0.763 ether, 12);
        emit log_named_string("case", "BNBMiner 0.763 BNB 12 cycles (360d)");
        emit log_named_uint("gas_buy", gb);
        emit log_named_uint("gas_sells_total", gs);
        require(p > 0, "not profitable");
    }

    function testForkFresh_GooseMaxDust() public {
        (uint256 p, uint256 gb, uint256 gs) = _runCycles(GOOSE, 0.00037 ether, 2);
        emit log_named_string("case", "GooseFarmFinance 0.00037 BNB 2 cycles (2d)");
        emit log_named_uint("gas_buy", gb);
        emit log_named_uint("gas_sells_total", gs);
        require(p > 0, "not profitable");
    }
}
