// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
interface Vm {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function deal(address who, uint256 newBalance) external;
    function warp(uint256 newTimestamp) external;
    function envOr(string calldata, string calldata) external view returns (string memory);
}
