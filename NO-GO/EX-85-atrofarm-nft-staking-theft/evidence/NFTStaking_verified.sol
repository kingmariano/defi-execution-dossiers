// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/Context.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract NFTStaking is Context, IERC721Receiver, Ownable {
    IERC721 public nft;

    struct Tiers {
        uint256 id;
        uint256 tier;
    }

    bool locked;

    mapping(address => uint256[]) idStakedPerAddress;
    mapping(uint256 => address) private stakedTokens;
    mapping(address => uint256) public balanceOf;
    mapping(address => uint256) public lastUpdateTime;
    mapping(address => uint256) private reward;

    mapping(uint256 => uint256) public rarityTiers;
    //address to rarity tier to quantity ie. how many nft per tier for given address
    mapping(address => mapping(uint256 => uint256)) public nftPerTiers;

    constructor(address nftAddress) Ownable(msg.sender) {
        nft = IERC721(nftAddress);
    }

    function stake(uint256[] memory tokenIds) external {
        for(uint256 i; i<tokenIds.length; i++) {
        nft.safeTransferFrom(msg.sender, address(this), tokenIds[i]);
        }
    }

    function withdraw(uint256[] memory tokenIds) external {
        require(!locked, "Unstaking is locked");
        for(uint256 i; i<tokenIds.length; i++) {
            require(stakedTokens[tokenIds[i]] == msg.sender, "Token is not staked.");
            delete stakedTokens[tokenIds[i]];
            balanceOf[msg.sender]--;

            uint256 rarity = rarityTiers[tokenIds[i]];
            nftPerTiers[msg.sender][rarity]--;

            uint256 index = _findIndex(tokenIds[i]);
            _removeTokenId(index);
            nft.transferFrom(address(this), msg.sender, tokenIds[i]);
        }
    }

    // Lock/unlock nft unstaking to use during a presale
    function changeLockStatus(bool _locked) external onlyOwner {
        locked = _locked;
    }

    //Load NFTs rarity tiers into the contract
    function loadTiers(Tiers[] memory _tiers) external onlyOwner{
        for(uint256 i=0; i<_tiers.length; i++) {
            rarityTiers[_tiers[i].id] = _tiers[i].tier;
        }
    }

    function onERC721Received(
        address,
        address from,
        uint256 tokenId,
        bytes calldata
        ) external returns (bytes4) {
        idStakedPerAddress[from].push(tokenId);
        stakedTokens[tokenId] = from;
        uint256 rarity = rarityTiers[tokenId];
        nftPerTiers[from][rarity]++;
        balanceOf[from]++;
        return IERC721Receiver.onERC721Received.selector;
    }

    function getIdStaked(address _user) external view returns(uint256[] memory) {
        uint256[] memory idStaked = new uint256[](idStakedPerAddress[_user].length);

        for(uint256 i; i<idStakedPerAddress[_user].length; i++) {
            idStaked[i] = idStakedPerAddress[_user][i];
        }
        return idStaked;
    }

    function _findIndex(uint256 _tokenId) internal view returns(uint256 i) {
        for(i=0; i<idStakedPerAddress[msg.sender].length; i++) {
            if(idStakedPerAddress[msg.sender][i] == _tokenId) {
                return i;
            }
        }
    }

    function _removeTokenId(uint256 _index) internal {
        idStakedPerAddress[msg.sender][_index] = 
            idStakedPerAddress[msg.sender][idStakedPerAddress[msg.sender].length - 1];
        
        idStakedPerAddress[msg.sender].pop();
    }
}   


