// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import { Test } from "forge-std/Test.sol";
import { SuperBoringSweeper } from "../src/SuperBoringSweeper.sol";

contract SweeperFreshTest is Test {
    address constant TOREX = 0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be;
    address constant OUT_POOL = 0x818fFED19191CB7d0514601E8293E7839B165B61;
    address constant ETHX = 0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93;
    address constant SUP = 0xa69f80524381275A7fFdb3AE01c54150644c8792;

    receive() external payable {}

    function setUp() public {
        vm.createSelectFork("https://mainnet.base.org", 77013600);
    }

    function test_sweep_fresh() public {
        address beneficiary = address(0xBEEF);
        vm.deal(beneficiary, 0.001 ether);
        SuperBoringSweeper sweeper = new SuperBoringSweeper(payable(beneficiary));
        emit log_named_uint("sweeper deployment code size", address(sweeper).code.length);
        uint256 ethBefore = beneficiary.balance;
        uint256 ethxBefore = IERC20(ETHX).balanceOf(TOREX);
        uint256 g0 = gasleft();
        vm.prank(beneficiary);
        sweeper.sweep{value: 1e9}();
        uint256 gasUsed = g0 - gasleft();
        uint256 ethGain = beneficiary.balance - ethBefore;
        emit log_named_uint("beneficiary ETH gain (wei)", ethGain);
        emit log_named_uint("gas used incl test overhead", gasUsed);
        emit log_named_uint("TOREX ETHx remaining", IERC20(ETHX).balanceOf(TOREX));
        emit log_named_uint("ETHx before", ethxBefore);
        emit log_named_uint("SUP leftover beneficiary", IERC20(SUP).balanceOf(beneficiary));
        require(ethGain > 15_000_000_000_000_000, "gain");
    }
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}
