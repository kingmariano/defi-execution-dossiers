// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Test.sol";
import {CronosBetDrainer} from "../src/CronosBetDrainer.sol";

contract DryRunTest is Test {
    address constant P1 = 0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b;
    receive() external payable {}

    function test_dryrun_full_drain_at_pin() public {
        string memory rpc = vm.envOr("RPC_URL", string("https://evm.cronos.org"));
        uint256 pin = vm.envOr("FORK_BLOCK", uint256(113835014));
        vm.createSelectFork(rpc, pin);
        uint256 p0 = P1.balance;
        uint256 g0 = gasleft();
        CronosBetDrainer d = new CronosBetDrainer();
        d.drain();
        uint256 drainGas = g0 - gasleft();
        uint256 preSweep = address(d).balance;
        emit log_named_uint("fork_block", block.number);
        emit log_named_uint("pool_before", p0);
        emit log_named_uint("pool_after", P1.balance);
        emit log_named_uint("pool_loss", p0 - P1.balance);
        emit log_named_uint("wins", d.wins());
        emit log_named_uint("attempts", d.attempts());
        emit log_named_uint("profit_before_gas", preSweep);
        emit log_named_uint("gas_units", drainGas);
        // measured drain+deploy gas plus 2 tx intrinsic bases at 378.75 gwei
        uint256 gasCostWei = (drainGas + 42_000) * 378.75 gwei;
        emit log_named_uint("gas_cost_cro_wei", gasCostWei);
        emit log_named_uint("net_after_gas_wei", preSweep - gasCostWei);
        d.sweep();
        emit log_named_uint("owner_received", address(this).balance);
        assertGt(preSweep, 100 ether);
        assertLt(P1.balance, 1 ether);
    }
}
