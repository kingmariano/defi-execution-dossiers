// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Minimal ERC721 used only as the attacker-owned listing token in buyListing mode.
contract ReceiptNFT {
    string public constant name = "DrainReceipt";
    string public constant symbol = "RCPT";
    mapping(uint256 => address) public ownerOf;
    mapping(address => mapping(address => bool)) public isApprovedForAll;

    function mint(address to, uint256 id) external {
        require(ownerOf[id] == address(0), "minted");
        ownerOf[id] = to;
    }

    function setApprovalForAll(address operator, bool ok) external {
        isApprovedForAll[msg.sender][operator] = ok;
    }

    function transferFrom(address from, address to, uint256 id) external {
        require(ownerOf[id] == from, "not owner");
        require(msg.sender == from || isApprovedForAll[from][msg.sender], "not approved");
        ownerOf[id] = to;
    }
}
