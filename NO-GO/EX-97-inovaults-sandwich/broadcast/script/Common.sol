// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
interface Vm {
    function createSelectFork(string calldata) external returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function envUint(string calldata) external view returns (uint256);
    function envAddress(string calldata) external view returns (address);
    function envOr(string calldata, uint256) external view returns (uint256);
    function envOr(string calldata, bool) external view returns (bool);
    function startBroadcast(address) external;
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IEscrowPF { function rounds(uint64) external view returns (uint64,uint64,uint128,bool); }
interface IMarketPF { function marketFloorBps() external view returns (uint256); function ADAPTER() external view returns (address); }
interface IGamePF { function deactivated() external view returns (bool); }
