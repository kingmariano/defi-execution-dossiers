// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PixeldeedNFT} from "./PixeldeedNFT.sol";
import {RentalManager} from "./RentalManager.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title MergeController
/// @notice Implements F-04 Merge Flow (N adjacent blocks → 1) and its inverse,
/// Split (1 block → N sub-rectangles that exactly tile it). Old
/// tokenIds are burned; new tokens are minted with no additional
/// payment (cells are already owned either way).
contract MergeController is Pausable, AccessControl, ReentrancyGuard {
 PixeldeedNFT public immutable nft;

 /// @notice Wired up post-deploy via setRentalManager() so merge()/split() can
 /// block a token that's currently rented out — burning a token mid-rental
 /// would silently orphan the renter's paid-for, still-active rental record
 /// (RentalManager keys rentals by tokenId; the new token from a merge/split
 /// has a different id), letting an owner merge/split out from under a renter
 /// who already paid. Left unset (address(0)), the check is skipped — see
 /// script/Deploy.s.sol, which wires this up automatically at deploy time.
 RentalManager public rentalManager;

 /// @dev A single target sub-rectangle for split().
 struct Rect {
 uint16 originX;
 uint16 originY;
 uint16 widthCells;
 uint16 heightCells;
 }

 event Merged(uint256[] burnedTokenIds, uint256 indexed newTokenId, address indexed owner);
 event Split(uint256 indexed burnedTokenId, uint256[] newTokenIds, address indexed owner);
 event RentalManagerUpdated(address indexed newRentalManager);

 error TooFewTokens();
 error TooFewPieces();
 error NotTokenOwner();
 error TokensDoNotTileARectangle();
 error PieceOutOfBounds();
 error TokenCurrentlyRented(uint256 tokenId);

 constructor(address _nft, address admin) {
 nft = PixeldeedNFT(_nft);
 _grantRole(DEFAULT_ADMIN_ROLE, admin);
 }

 /// @notice Point this controller at the deployed RentalManager so merge()/split()
 /// can check for active rentals. MUST be called before mainnet launch —
 /// left unset, a token can be merged/split out from under an active renter.
 function setRentalManager(address _rentalManager) external onlyRole(DEFAULT_ADMIN_ROLE) {
 rentalManager = RentalManager(_rentalManager);
 emit RentalManagerUpdated(_rentalManager);
 }

 /// @dev Reverts if `tokenId` currently has an active renter. Skipped entirely if
 /// rentalManager hasn't been wired up yet (address(0)).
 function _requireNotRented(uint256 tokenId) internal view {
 if (address(rentalManager) == address(0)) return;
 if (rentalManager.userOf(tokenId) != address(0)) revert TokenCurrentlyRented(tokenId);
 }

 /// @notice Merge 2+ owned, adjacent blocks into a single new token covering their
 /// combined rectangle. Reverts if the blocks don't exactly tile a rectangle
 /// (no gaps, no overlaps, no owner mismatch), or if any component token is
 /// currently rented out.
 function merge(uint256[] calldata tokenIds) external whenNotPaused nonReentrant returns (uint256 newTokenId) {
 if (tokenIds.length < 2) revert TooFewTokens();

 uint16 minX = type(uint16).max;
 uint16 minY = type(uint16).max;
 uint16 maxX = 0;
 uint16 maxY = 0;
 uint256 totalArea = 0;

 // Pass 1: validate ownership + rental status, compute bounding box + total
 // component area.
 for (uint256 i = 0; i < tokenIds.length; i++) {
 if (nft.ownerOf(tokenIds[i]) != msg.sender) revert NotTokenOwner();
 _requireNotRented(tokenIds[i]);

 (uint16 x, uint16 y, uint16 w, uint16 h,) = nft.positionOf(tokenIds[i]);
 if (x < minX) minX = x;
 if (y < minY) minY = y;
 if (x + w > maxX) maxX = x + w;
 if (y + h > maxY) maxY = y + h;
 totalArea += uint256(w) * uint256(h);
 }

 uint16 boundingW = maxX - minX;
 uint16 boundingH = maxY - minY;

 // If the component blocks' combined area doesn't exactly equal the bounding
 // rectangle's area, they either overlap (impossible onchain) or leave gaps —
 // either way they don't form a clean mergeable rectangle.
 if (totalArea != uint256(boundingW) * uint256(boundingH)) revert TokensDoNotTileARectangle();

 // Pass 2: burn all component tokens (frees their cells).
 for (uint256 i = 0; i < tokenIds.length; i++) {
 nft.burnByController(tokenIds[i]);
 }

 // Mint the new merged token covering the exact bounding rectangle.
 newTokenId = nft.mintMerged(msg.sender, minX, minY, boundingW, boundingH, msg.sender);

 emit Merged(tokenIds, newTokenId, msg.sender);
 }

 /// @notice Split one owned block into 2+ sub-rectangles that exactly tile it
 /// (no gaps, no overlaps, each fully inside the original block's bounds).
 /// The inverse of merge(): same tiling-area proof, applied in reverse.
 /// Reverts if the token is currently rented out.
 function split(uint256 tokenId, Rect[] calldata pieces)
 external
 whenNotPaused
 nonReentrant
 returns (uint256[] memory newTokenIds)
 {
 if (pieces.length < 2) revert TooFewPieces();
 if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 _requireNotRented(tokenId);

 (uint16 origX, uint16 origY, uint16 origW, uint16 origH,) = nft.positionOf(tokenId);

 uint256 totalArea = 0;
 for (uint256 i = 0; i < pieces.length; i++) {
 Rect calldata p = pieces[i];
 if (p.widthCells == 0 || p.heightCells == 0) revert PieceOutOfBounds();
 if (
 p.originX < origX || p.originY < origY || p.originX + p.widthCells > origX + origW
 || p.originY + p.heightCells > origY + origH
 ) revert PieceOutOfBounds();

 // Pairwise overlap check against every earlier piece.
 for (uint256 j = 0; j < i; j++) {
 Rect calldata q = pieces[j];
 bool overlap = p.originX < q.originX + q.widthCells && p.originX + p.widthCells > q.originX
 && p.originY < q.originY + q.heightCells && p.originY + p.heightCells > q.originY;
 if (overlap) revert TokensDoNotTileARectangle();
 }

 totalArea += uint256(p.widthCells) * uint256(p.heightCells);
 }

 // Every piece fits inside the original bounds and none overlap; if their
 // combined area also equals the original block's area, they must exactly
 // tile it with no gaps (same proof as merge's tiling check, in reverse).
 if (totalArea != uint256(origW) * uint256(origH)) revert TokensDoNotTileARectangle();

 nft.burnByController(tokenId);

 newTokenIds = new uint256[](pieces.length);
 for (uint256 i = 0; i < pieces.length; i++) {
 Rect calldata p = pieces[i];
 newTokenIds[i] = nft.mintMerged(msg.sender, p.originX, p.originY, p.widthCells, p.heightCells, msg.sender);
 }

 emit Split(tokenId, newTokenIds, msg.sender);
 }

 function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _pause();
 }

 function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _unpause();
 }
}
