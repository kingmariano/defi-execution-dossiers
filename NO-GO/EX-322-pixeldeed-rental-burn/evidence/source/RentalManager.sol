// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PixeldeedNFT} from "./PixeldeedNFT.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title RentalManager
/// @notice Implements F-05 Rental Flow in an ERC-4907-like style, kept as a separate
/// contract (rather than baked into PixeldeedNFT) so the core ownership contract
/// stays immutable. Ownership never moves during a rental — only the right to
/// edit ad content is temporarily delegated to the renter, and automatically
/// reverts to the owner once `expiresAt` passes.
/// @dev Requires RENTAL_MANAGER_ROLE on PixeldeedNFT to be granted to this contract.
contract RentalManager is ReentrancyGuard, Pausable, AccessControl {
 PixeldeedNFT public immutable nft;

 /// @notice Protocol fee taken on every rental payment, on top of the owner's cut.
 uint96 public constant PLATFORM_FEE_BPS = 250; // 2.5%

 address public treasury;

 struct RentalListing {
 uint256 pricePerDayWei;
 uint32 minDays;
 uint32 maxDays;
 bool active;
 }

 struct ActiveRental {
 address renter;
 uint64 expiresAt; // 0 = no active rental
 }

 mapping(uint256 => RentalListing) public listingOf;
 mapping(uint256 => ActiveRental) public rentalOf;

 event ListedForRent(uint256 indexed tokenId, uint256 pricePerDayWei, uint32 minDays, uint32 maxDays);
 event RentalListingCancelled(uint256 indexed tokenId);
 event Rented(
 uint256 indexed tokenId,
 address indexed renter,
 uint32 numDays,
 uint64 expiresAt,
 uint256 paidWei,
 uint256 platformFeeAmount
 );
 event RentalEnded(uint256 indexed tokenId);
 event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

 error NotTokenOwner();
 error ListingNotActive();
 error DaysOutOfRange();
 error InsufficientPayment();
 error TokenCurrentlyRented();
 error NotCurrentRenter();
 error RentalExpired();
 error PaymentFailed();
 error PriceMustBePositive();
 error ZeroAddress();

 constructor(address _nft, address admin, address _treasury) {
 if (_treasury == address(0)) revert ZeroAddress();
 nft = PixeldeedNFT(_nft);
 treasury = _treasury;
 _grantRole(DEFAULT_ADMIN_ROLE, admin);
 }

 function setTreasury(address newTreasury) external onlyRole(DEFAULT_ADMIN_ROLE) {
 if (newTreasury == address(0)) revert ZeroAddress();
 emit TreasuryUpdated(treasury, newTreasury);
 treasury = newTreasury;
 }

 /// @notice Owner offers a block for short-term rental (F-05).
 function listForRent(uint256 tokenId, uint256 pricePerDayWei, uint32 minDays, uint32 maxDays)
 external
 whenNotPaused
 {
 if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 if (pricePerDayWei == 0) revert PriceMustBePositive();
 if (minDays == 0 || minDays > maxDays) revert DaysOutOfRange();

 listingOf[tokenId] = RentalListing({
 pricePerDayWei: pricePerDayWei,
 minDays: minDays,
 maxDays: maxDays,
 active: true
 });
 emit ListedForRent(tokenId, pricePerDayWei, minDays, maxDays);
 }

 function cancelRentalListing(uint256 tokenId) external {
 if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 listingOf[tokenId].active = false;
 emit RentalListingCancelled(tokenId);
 }

 /// @notice Rent a listed block for `numDays`. Reverts if currently rented by someone
 /// else and not yet expired. Pays the full amount to the current owner upfront.
 function rent(uint256 tokenId, uint32 numDays) external payable nonReentrant whenNotPaused {
 RentalListing memory listing = listingOf[tokenId];
 if (!listing.active) revert ListingNotActive();
 if (numDays < listing.minDays || numDays > listing.maxDays) revert DaysOutOfRange();

 ActiveRental memory current = rentalOf[tokenId];
 if (current.expiresAt > block.timestamp) revert TokenCurrentlyRented();

 uint256 price = listing.pricePerDayWei * numDays;
 if (msg.value < price) revert InsufficientPayment();

 address owner = nft.ownerOf(tokenId);
 uint64 expiresAt = uint64(block.timestamp + uint256(numDays) * 1 days);
 rentalOf[tokenId] = ActiveRental({renter: msg.sender, expiresAt: expiresAt});

 uint256 platformFeeAmount = (price * PLATFORM_FEE_BPS) / 10_000;
 uint256 ownerProceeds = price - platformFeeAmount;

 if (platformFeeAmount > 0) {
 (bool feeSent,) = treasury.call{value: platformFeeAmount}("");
 if (!feeSent) revert PaymentFailed();
 }
 (bool sent,) = owner.call{value: ownerProceeds}("");
 if (!sent) revert PaymentFailed();

 if (msg.value > price) {
 (bool refunded,) = msg.sender.call{value: msg.value - price}("");
 if (!refunded) revert PaymentFailed();
 }

 emit Rented(tokenId, msg.sender, numDays, expiresAt, price, platformFeeAmount);
 }

 /// @notice Current renter (if any and not expired) edits ad content for the
 /// duration of their rental. Ownership is untouched.
 function editAdAsRenter(uint256 tokenId, PixeldeedNFT.PixelMetadata calldata newMeta) external whenNotPaused {
 ActiveRental memory current = rentalOf[tokenId];
 if (current.renter != msg.sender) revert NotCurrentRenter();
 if (current.expiresAt <= block.timestamp) revert RentalExpired();

 nft.updateMetadataViaRental(tokenId, newMeta, msg.sender);
 }

 /// @notice Returns the current renter, or address(0) if none / expired
 /// (mirrors ERC-4907's `userOf`).
 function userOf(uint256 tokenId) external view returns (address) {
 ActiveRental memory current = rentalOf[tokenId];
 if (current.expiresAt <= block.timestamp) return address(0);
 return current.renter;
 }

 function userExpires(uint256 tokenId) external view returns (uint64) {
 return rentalOf[tokenId].expiresAt;
 }

 function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _pause();
 }

 function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _unpause();
 }
}
