// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Attacker-deployed no-value ERC20 used to trigger Fliperino V2 selector 0x90062da5.
contract MockTokenFresh {
    mapping(address => uint256) public balanceOf;
    function transferFrom(address, address, uint256) external pure returns (bool) { return true; }
    function transfer(address, uint256) external pure returns (bool) { return true; }
}
