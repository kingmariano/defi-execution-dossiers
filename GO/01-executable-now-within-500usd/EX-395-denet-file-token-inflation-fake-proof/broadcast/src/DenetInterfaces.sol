// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20D {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
}
interface IPoS {
    function makeDeposit(uint256 amount) external;
    function closeDeposit() external;
    function sendProof(address user, uint32 blockNumber, bytes32 root, uint64 size, uint64 nonce, bytes calldata sig, bytes calldata file, bytes32[] calldata proof) external;
    function sendProofFrom(address node, address user, uint32 blockNumber, bytes32 root, uint64 size, uint64 nonce, bytes calldata sig, bytes calldata file, bytes32[] calldata proof) external;
    function min_storage_require() external view returns (uint256);
    function getDifficulty() external view returns (uint256);
}
interface IStaker2 {
    function Borrow(uint256 amount, uint256 duration, uint256 maxInterest) external;
    function getInterest(uint256 amount, uint256 duration) external view returns (uint256);
}
interface INodeNFT {
    function createNode(uint8[4] calldata ip, uint16 port) external returns (uint256);
    function nextNodeID() external view returns (uint256);
    function nodeByAddress(address) external view returns (uint256);
}
interface ITBY is IERC20D {
    function totalSupply() external view returns (uint256);
    function pairTokenBalance() external view returns (uint256);
    function getSystemReward() external view returns (uint256);
    function lastProofTime() external view returns (uint256);
    function minTimeToInflation() external view returns (uint256);
}
interface IUserStorage {
    function getPeriodFromLastProof(address user) external view returns (uint256);
    function getUserRootHash(address user) external view returns (bytes32, uint256);
}
interface IWETH is IERC20D {
    function deposit() external payable;
}
