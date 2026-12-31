// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC2981} from "@openzeppelin/contracts/interfaces/IERC2981.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title Marketplace
/// @notice Secondary-sale marketplace for Pixeldeed blocks (F-03 Resell Flow).
/// Reads royalty info from the NFT contract's ERC-2981 implementation, so the
/// 2.5%-forever-to-original-creator split (set once at mint time) is honored
/// automatically on every resale — sellers cannot bypass it.
/// @dev This contract is a natural candidate for UUPS upgradeability later (Master Prompt
/// Part 2 architecture), unlike the core PixeldeedNFT which is deliberately immutable.
contract Marketplace is ReentrancyGuard, Pausable, AccessControl {
 IERC721 public immutable nft;

 /// @notice Protocol fee taken on every secondary sale, on top of the
 /// creator's ERC-2981 royalty. Goes to `treasury`, not the seller.
 uint96 public constant PLATFORM_FEE_BPS = 550; // 5.5%

 address public treasury;

 struct Listing {
 address seller;
 uint256 priceWei;
 uint64 createdAt;
 bool active;
 }

 /// @dev tokenId => active listing
 mapping(uint256 => Listing) public listings;

 event Listed(uint256 indexed tokenId, address indexed seller, uint256 priceWei);
 event ListingCancelled(uint256 indexed tokenId, address indexed seller);
 event Sold(
 uint256 indexed tokenId,
 address indexed seller,
 address indexed buyer,
 uint256 priceWei,
 address royaltyReceiver,
 uint256 royaltyAmount,
 uint256 platformFeeAmount
 );
 event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

 error NotTokenOwner();
 error MarketplaceNotApproved();
 error ListingNotActive();
 error InsufficientPayment();
 error PriceMustBePositive();
 error PaymentFailed();
 error ZeroAddress();

 constructor(address _nft, address admin, address _treasury) {
 if (_treasury == address(0)) revert ZeroAddress();
 nft = IERC721(_nft);
 treasury = _treasury;
 _grantRole(DEFAULT_ADMIN_ROLE, admin);
 }

 function setTreasury(address newTreasury) external onlyRole(DEFAULT_ADMIN_ROLE) {
 if (newTreasury == address(0)) revert ZeroAddress();
 emit TreasuryUpdated(treasury, newTreasury);
 treasury = newTreasury;
 }

 /// @notice Seller creates or updates a listing. Requires prior ERC-721 approval
 /// (`approve(marketplace, tokenId)` or `setApprovalForAll`) so the contract
 /// can execute the transfer atomically inside `buy()`.
 function listForSale(uint256 tokenId, uint256 priceWei) external whenNotPaused {
 if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 if (priceWei == 0) revert PriceMustBePositive();
 if (nft.getApproved(tokenId) != address(this) && !nft.isApprovedForAll(msg.sender, address(this))) {
 revert MarketplaceNotApproved();
 }

 listings[tokenId] = Listing({seller: msg.sender, priceWei: priceWei, createdAt: uint64(block.timestamp), active: true});
 emit Listed(tokenId, msg.sender, priceWei);
 }

 function cancelListing(uint256 tokenId) external {
 Listing storage l = listings[tokenId];
 if (!l.active) revert ListingNotActive();
 if (l.seller != msg.sender) revert NotTokenOwner();
 l.active = false;
 emit ListingCancelled(tokenId, msg.sender);
 }

 /// @notice Buy a listed block. Splits payment atomically: royalty (2.5% to the
 /// original creator, per ERC-2981) + remainder to the seller, all inside
 /// a single transaction (F-03 acceptance criterion).
 function buy(uint256 tokenId) external payable nonReentrant whenNotPaused {
 Listing memory l = listings[tokenId];
 if (!l.active) revert ListingNotActive();
 if (msg.value < l.priceWei) revert InsufficientPayment();

 // Current owner may have changed the listed price is still honored at the
 // listing snapshot; re-validate ownership hasn't drifted (e.g. transferred elsewhere).
 if (nft.ownerOf(tokenId) != l.seller) revert NotTokenOwner();

 listings[tokenId].active = false;

 (address royaltyReceiver, uint256 royaltyAmount) = IERC2981(address(nft)).royaltyInfo(tokenId, l.priceWei);
 uint256 platformFeeAmount = (l.priceWei * PLATFORM_FEE_BPS) / 10_000;
 uint256 sellerProceeds = l.priceWei - royaltyAmount - platformFeeAmount;

 // Effects before interactions: transfer NFT first, then settle funds.
 nft.safeTransferFrom(l.seller, msg.sender, tokenId);

 if (royaltyAmount > 0 && royaltyReceiver != address(0)) {
 (bool royaltySent,) = royaltyReceiver.call{value: royaltyAmount}("");
 if (!royaltySent) revert PaymentFailed();
 }
 if (platformFeeAmount > 0) {
 (bool feeSent,) = treasury.call{value: platformFeeAmount}("");
 if (!feeSent) revert PaymentFailed();
 }
 (bool sellerSent,) = l.seller.call{value: sellerProceeds}("");
 if (!sellerSent) revert PaymentFailed();

 // Refund overpayment
 if (msg.value > l.priceWei) {
 (bool refunded,) = msg.sender.call{value: msg.value - l.priceWei}("");
 if (!refunded) revert PaymentFailed();
 }

 emit Sold(tokenId, l.seller, msg.sender, l.priceWei, royaltyReceiver, royaltyAmount, platformFeeAmount);
 }

 function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _pause();
 }

 function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _unpause();
 }
}
