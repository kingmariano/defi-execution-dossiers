// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";

interface IERC20B {
    function balanceOf(address) external view returns (uint256);
}

interface IMarketB {
    function safeTransferFrom(address from, address to, uint256 id, uint256 amount, bytes calldata data) external;
    function balanceOf(address account, uint256 id) external view returns (uint256);
    function claimWinnings() external returns (uint256);
    function claimWinningsFor(address user) external returns (uint256);
    function hasUserClaimed(address) external view returns (bool);
    function getClaimableWinnings(address) external view returns (uint256);
    function winningPool() external view returns (uint256);
    function getTotalSharesByOutcome(uint8) external view returns (uint256);
    function getMarketInfo() external view returns (string memory,uint256,string memory,uint256,uint256,bool,bool,uint8,string[] memory,bool);
}

interface IBeacon {
    function implementation() external view returns (address);
}

contract PunkForkTest is Test {
    IMarketB constant M = IMarketB(0xbF47883c111f42E5709651aFA1c027503Ec0B237);
    IERC20B constant USDT = IERC20B(0x55d398326f99059fF775485246999027B3197955);
    IBeacon constant BEACON = IBeacon(0x0d5D1685c82E933fF0cB50454B2E10b32e40a157);
    address constant STALE = 0x8eA73656A890F600d1116028B29CfA9ba2AC169f;

    function test_state_at_pin() public {
        emit log_named_uint("block.number", block.number);
        emit log_named_uint("block.timestamp", block.timestamp);
        emit log_named_address("beacon implementation", BEACON.implementation());
        emit log_named_uint("STALE code length", STALE.code.length);
        emit log_named_uint("hasUserClaimed(STALE)", M.hasUserClaimed(STALE) ? 1 : 0);
        emit log_named_uint("balanceOf(STALE,1)", M.balanceOf(STALE, 1));
        emit log_named_uint("getClaimableWinnings(STALE)", M.getClaimableWinnings(STALE));
        emit log_named_uint("winningPool", M.winningPool());
        emit log_named_uint("totalSharesByOutcome(1)", M.getTotalSharesByOutcome(1));
        emit log_named_uint("market USDT balance", USDT.balanceOf(address(M)));
        emit log_named_uint("fresh sample claimable", M.getClaimableWinnings(0x500000000F34216B6AFD1A32818115584A68a176));
    }

    function test_stale_claim_reproduces() public {
        (, , , , , bool resolved, bool aborted, uint8 win, , ) = M.getMarketInfo();
        assertTrue(resolved && !aborted && win == 1);
        assertTrue(M.hasUserClaimed(STALE), "STALE already claimed pre-upgrade");
        assertEq(M.balanceOf(STALE, 1), 5e18, "stale shares retained");
        assertEq(M.getTotalSharesByOutcome(1), 35.5e18);
        assertEq(M.winningPool(), 39588750000000000000);
        uint256 marketBefore = USDT.balanceOf(address(M));
        emit log_named_uint("market USDT before", marketBefore);

        address fresh = makeAddr("freshClaimer");
        vm.prank(STALE);
        M.safeTransferFrom(STALE, fresh, 1, 5e18, "");
        assertEq(M.balanceOf(fresh, 1), 5e18);
        assertFalse(M.hasUserClaimed(fresh));
        uint256 claimable = M.getClaimableWinnings(fresh);
        emit log_named_uint("fresh claimable", claimable);
        assertEq(claimable, 5575880281690140845);
        vm.prank(fresh);
        uint256 paid = M.claimWinnings();
        emit log_named_uint("paid duplicate", paid);
        assertEq(paid, claimable);
        assertEq(USDT.balanceOf(fresh), paid);
        assertEq(USDT.balanceOf(address(M)), marketBefore - paid);
        emit log_named_uint("market USDT after", USDT.balanceOf(address(M)));
        assertEq(M.balanceOf(fresh, 1), 0, "shares burned on claim");
        vm.prank(fresh);
        vm.expectRevert();
        M.claimWinnings();
    }

    function test_negative_attacker_cannot_move_stale_shares() public {
        address attacker = makeAddr("attacker");
        vm.prank(attacker);
        vm.expectRevert();
        M.safeTransferFrom(STALE, attacker, 1, 5e18, "");
        assertEq(M.balanceOf(STALE, 1), 5e18, "stale shares unmoved");
        assertEq(M.balanceOf(attacker, 1), 0);
        vm.prank(attacker);
        vm.expectRevert();
        M.claimWinnings();
        vm.prank(attacker);
        vm.expectRevert();
        M.claimWinningsFor(STALE);
        emit log_named_uint("attacker_negative_controls_reverted", 1);
    }

    function test_stale_direct_claim_succeeds_without_transfer() public {
        uint256 marketBefore = USDT.balanceOf(address(M));
        uint256 staleBefore = USDT.balanceOf(STALE);
        assertTrue(M.hasUserClaimed(STALE), "already claimed legacy");
        assertEq(M.balanceOf(STALE, 1), 5e18);
        emit log_named_uint("market USDT before", marketBefore);
        emit log_named_uint("STALE USDT before", staleBefore);
        vm.prank(STALE);
        uint256 paid = M.claimWinnings();
        emit log_named_uint("STALE direct duplicate paid", paid);
        emit log_named_uint("market USDT after", USDT.balanceOf(address(M)));
        emit log_named_uint("STALE shares after", M.balanceOf(STALE, 1));
        assertEq(paid, 5575880281690140845);
        assertEq(USDT.balanceOf(STALE), staleBefore + paid);
        assertEq(USDT.balanceOf(address(M)), marketBefore - paid);
        assertEq(M.balanceOf(STALE, 1), 0, "shares burned");
    }

    function test_negative_fresh_address_cannot_claim_without_shares() public {
        address fresh = makeAddr("noShares");
        assertEq(M.balanceOf(fresh, 1), 0);
        vm.prank(fresh);
        vm.expectRevert();
        M.claimWinnings();
        emit log_named_uint("no_shares_claim_reverted", 1);
    }
}
