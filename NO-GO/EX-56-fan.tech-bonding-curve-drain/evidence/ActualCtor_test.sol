// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
import {FanTechDrain} from "./FanTechDrainActual.sol";
contract ActualCtorTest is Test {
    function test_ctor() public {
        address att = address(0xA11CE);
        vm.deal(att, 100 ether);
        address[] memory subs = new address[](3);
        subs[0]=0xd1ECf659e88d0195Dc59B5F888aFa375394642f4;
        subs[1]=0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38;
        subs[2]=0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6;
        uint256[] memory buys = new uint256[](3);
        buys[0]=1; buys[1]=1; buys[2]=2;
        uint256 start=att.balance;
        vm.prank(att,att);
        uint256 g0=gasleft();
        new FanTechDrain{value: 9.02 ether}(subs, buys);
        uint256 gasUsed=g0-gasleft();
        emit log_named_int("net_wei", int256(att.balance)-int256(start));
        emit log_named_uint("tx_gas", gasUsed);
    }
}
