// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {ERC2981} from "@openzeppelin/contracts/token/common/ERC2981.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {MerkleProof} from "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import {CellRegistry} from "./CellRegistry.sol";

/// @title PixeldeedNFT
/// @notice Core ownership contract for the Pixeldeed grid. Deliberately NOT upgradeable:
/// Master Prompt Part 2 requires that "ownership can never be rug-pulled" — only
/// the Marketplace/Rental layer (separate contracts) may be upgraded later.
/// @dev ERC-721 + ERC-2981 (marketplace royalty standard). Grid math constants MUST
/// stay identical to packages/types/src/grid.ts.
///
/// Mint drop structure (all phases are FREE — no ETH is collected on mint):
/// 1. AdminOnly — up to ADMIN_PHASE_CELL_CAP cells total, minted only by
/// wallets holding ADMIN_MINTER_ROLE (the 2 project wallets).
/// 2. Whitelist1 — Collab wallets + existing holders. Merkle leaf encodes
/// (address, maxAllocation); each address may claim up to
/// maxAllocation cells total, across one or more mints.
/// 3. Whitelist2 — Merkle leaf encodes (address) only; exactly one mint
/// (of any block size) per address.
/// 4. PublicPhase — anyone; exactly one mint (of any block size) per address.
///
/// name/symbol are constructor params (not hardcoded) so the exact same audited
/// bytecode can be deployed under a distinct name/ticker for a mainnet rehearsal
/// deploy before the real "Pixeldeed"/"PXD" launch — purely cosmetic, no behavior
/// differs between a rehearsal and a real deploy.
contract PixeldeedNFT is ERC721, ERC2981, AccessControl, Pausable, ReentrancyGuard, CellRegistry {
 bytes32 public constant MODERATOR_ROLE = keccak256("MODERATOR_ROLE");
 bytes32 public constant MERGE_CONTROLLER_ROLE = keccak256("MERGE_CONTROLLER_ROLE");
 bytes32 public constant RENTAL_MANAGER_ROLE = keccak256("RENTAL_MANAGER_ROLE");

 /// @notice Role allowed to mint during the AdminOnly phase. Granted to the admin
 /// address in the constructor, and to a second wallet post-deploy via
 /// grantRole(ADMIN_MINTER_ROLE, wallet2) — kept separate from
 /// DEFAULT_ADMIN_ROLE so the second wallet does NOT get pause/role/phase
 /// control, only mint access.
 bytes32 public constant ADMIN_MINTER_ROLE = keccak256("ADMIN_MINTER_ROLE");

 /// @dev Gas guard: a single mint tx cannot claim more than 50x50 = 2,500 cells.
 uint256 public constant MAX_CELLS_PER_MINT = 2_500;

 /// @dev Total cells reserved for Phase 1 (Admin), shared across every
 /// ADMIN_MINTER_ROLE wallet combined.
 uint256 public constant ADMIN_PHASE_CELL_CAP = 1_000;

 /// @dev Creator (original minter) royalty: 2.5% forever, per Master Prompt Part 1 Sec 3.4.
 uint96 public constant CREATOR_ROYALTY_BPS = 250;

 address public treasury;

 /// @notice Base URL our backend serves ERC-721/OpenSea-standard metadata JSON from,
 /// e.g. "https://api.pixeldeed.xyz/metadata/". tokenURI(id) = base + id.
 /// Dynamic (not static IPFS JSON) because ad content can change after mint.
 string public baseMetadataURI;

 enum MintPhase {
 NotStarted,
 AdminOnly,
 Whitelist1,
 Whitelist2,
 PublicPhase
 }

 /// @notice Current mint phase. Moved forward only by an admin, one direction at a
 /// time is the intended flow (setPhase is not restricted to +1 so an admin
 /// can pause a drop by moving back to NotStarted if needed).
 MintPhase public currentPhase;

 /// @notice Root of the Whitelist1 Merkle tree. Leaves are
 /// keccak256(bytes.concat(keccak256(abi.encode(address account, uint256 maxAllocation)))),
 /// matching the OpenZeppelin "merkle-tree" JS StandardMerkleTree format.
 bytes32 public whitelist1Root;

 /// @notice Root of the Whitelist2 Merkle tree. Leaves are
 /// keccak256(bytes.concat(keccak256(abi.encode(address account)))).
 bytes32 public whitelist2Root;

 /// @dev Cumulative cells each Whitelist1 address has claimed so far.
 mapping(address => uint256) public whitelist1Minted;
 /// @dev One-shot claim flag for Whitelist2 (max 1 block per wallet).
 mapping(address => bool) public whitelist2Claimed;
 /// @dev One-shot claim flag for PublicPhase (max 1 block per wallet).
 mapping(address => bool) public publicClaimed;

 /// @dev Running total of cells minted during the AdminOnly phase, checked against
 /// ADMIN_PHASE_CELL_CAP.
 uint256 public adminPhaseCellsMinted;

 struct BlockPosition {
 uint16 originX;
 uint16 originY;
 uint16 widthCells;
 uint16 heightCells;
 address originalCreator; // 2.5% royalty flows here forever
 }

 struct PixelMetadata {
 string title;
 string linkURI;
 string imageBlobId; // Walrus blob ID or IPFS CID
 string description;
 string twitter;
 string telegram;
 string discord;
 uint40 updatedAt;
 bool verified; // only settable by MODERATOR_ROLE
 }

 uint256 public nextTokenId;
 mapping(uint256 => BlockPosition) public positionOf;
 mapping(uint256 => PixelMetadata) public metadataOf;

 event BlockMinted(
 uint256 indexed tokenId, address indexed owner, uint16 x, uint16 y, uint16 w, uint16 h, uint256 pricePaid
 );
 event MetadataUpdated(uint256 indexed tokenId, address indexed updater);
 event Verified(uint256 indexed tokenId, bool status);
 event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);
 event PhaseUpdated(MintPhase oldPhase, MintPhase newPhase);
 event Whitelist1RootUpdated(bytes32 newRoot);
 event Whitelist2RootUpdated(bytes32 newRoot);

 error InvalidBlockSize();
 error NotTokenOwner();
 error ZeroAddress();
 error WrongPhase();
 error InvalidProof();
 error AllocationExceeded();
 error AlreadyClaimed();
 error AdminCapExceeded();

 constructor(address admin, address _treasury, string memory name_, string memory symbol_) ERC721(name_, symbol_) {
 if (admin == address(0) || _treasury == address(0)) revert ZeroAddress();
 _grantRole(DEFAULT_ADMIN_ROLE, admin);
 _grantRole(ADMIN_MINTER_ROLE, admin);
 treasury = _treasury;
 }

 // ---------------------------------------------------------------------
 // Phase administration
 // ---------------------------------------------------------------------

 /// @notice Move the drop to a new phase. Intended sequence:
 /// NotStarted -> AdminOnly -> Whitelist1 -> Whitelist2 -> PublicPhase.
 function setPhase(MintPhase newPhase) external onlyRole(DEFAULT_ADMIN_ROLE) {
 emit PhaseUpdated(currentPhase, newPhase);
 currentPhase = newPhase;
 }

 /// @notice Set (or update) the Whitelist1 Merkle root. Safe to update even after
 /// some claims have been made — whitelist1Minted tracks progress per address
 /// independently of the root.
 function setWhitelist1Root(bytes32 root) external onlyRole(DEFAULT_ADMIN_ROLE) {
 whitelist1Root = root;
 emit Whitelist1RootUpdated(root);
 }

 function setWhitelist2Root(bytes32 root) external onlyRole(DEFAULT_ADMIN_ROLE) {
 whitelist2Root = root;
 emit Whitelist2RootUpdated(root);
 }

 // ---------------------------------------------------------------------
 // Phase 1: Admin-only mint
 // ---------------------------------------------------------------------

 /// @notice Mint a block during the AdminOnly phase. Restricted to ADMIN_MINTER_ROLE
 /// (the 2 project wallets), capped at ADMIN_PHASE_CELL_CAP cells in total.
 function mintAdmin(address to, uint16 originX, uint16 originY, uint16 w, uint16 h)
 external
 onlyRole(ADMIN_MINTER_ROLE)
 whenNotPaused
 nonReentrant
 returns (uint256 tokenId)
 {
 if (currentPhase != MintPhase.AdminOnly) revert WrongPhase();
 uint256 totalCells = _validateBlockSize(w, h);
 if (adminPhaseCellsMinted + totalCells > ADMIN_PHASE_CELL_CAP) revert AdminCapExceeded();
 adminPhaseCellsMinted += totalCells;

 tokenId = _mintBlock(to, originX, originY, w, h);
 }

 // ---------------------------------------------------------------------
 // Phase 2: Whitelist1 (Collab wallets + existing holders), per-address allocation
 // ---------------------------------------------------------------------

 /// @notice Mint a block during the Whitelist1 phase. `maxAllocation` and the proof
 /// must match the value encoded for `msg.sender` in whitelist1Root. Callers
 /// may mint multiple times as long as their cumulative cells stay within
 /// maxAllocation.
 function mintWhitelist1(
 uint16 originX,
 uint16 originY,
 uint16 w,
 uint16 h,
 uint256 maxAllocation,
 bytes32[] calldata proof
 ) external whenNotPaused nonReentrant returns (uint256 tokenId) {
 if (currentPhase != MintPhase.Whitelist1) revert WrongPhase();
 if (!MerkleProof.verify(proof, whitelist1Root, leafWhitelist1(msg.sender, maxAllocation))) {
 revert InvalidProof();
 }

 uint256 totalCells = _validateBlockSize(w, h);
 if (whitelist1Minted[msg.sender] + totalCells > maxAllocation) revert AllocationExceeded();
 whitelist1Minted[msg.sender] += totalCells;

 tokenId = _mintBlock(msg.sender, originX, originY, w, h);
 }

 // ---------------------------------------------------------------------
 // Phase 3: Whitelist2 (~20,000 wallets), 1 block per wallet
 // ---------------------------------------------------------------------

 function mintWhitelist2(uint16 originX, uint16 originY, uint16 w, uint16 h, bytes32[] calldata proof)
 external
 whenNotPaused
 nonReentrant
 returns (uint256 tokenId)
 {
 if (currentPhase != MintPhase.Whitelist2) revert WrongPhase();
 if (whitelist2Claimed[msg.sender]) revert AlreadyClaimed();
 if (!MerkleProof.verify(proof, whitelist2Root, leafWhitelist2(msg.sender))) revert InvalidProof();

 _validateBlockSize(w, h);
 whitelist2Claimed[msg.sender] = true;

 tokenId = _mintBlock(msg.sender, originX, originY, w, h);
 }

 // ---------------------------------------------------------------------
 // Phase 4: Public, 1 block per wallet
 // ---------------------------------------------------------------------

 function mintPublic(uint16 originX, uint16 originY, uint16 w, uint16 h)
 external
 whenNotPaused
 nonReentrant
 returns (uint256 tokenId)
 {
 if (currentPhase != MintPhase.PublicPhase) revert WrongPhase();
 if (publicClaimed[msg.sender]) revert AlreadyClaimed();

 _validateBlockSize(w, h);
 publicClaimed[msg.sender] = true;

 tokenId = _mintBlock(msg.sender, originX, originY, w, h);
 }

 // ---------------------------------------------------------------------
 // Merkle leaf helpers (pure — for off-chain scripts to sanity-check tree generation)
 // ---------------------------------------------------------------------

 function leafWhitelist1(address account, uint256 maxAllocation) public pure returns (bytes32) {
 return keccak256(bytes.concat(keccak256(abi.encode(account, maxAllocation))));
 }

 function leafWhitelist2(address account) public pure returns (bytes32) {
 return keccak256(bytes.concat(keccak256(abi.encode(account))));
 }

 // ---------------------------------------------------------------------
 // Shared mint internals
 // ---------------------------------------------------------------------

 function _validateBlockSize(uint16 w, uint16 h) internal pure returns (uint256 totalCells) {
 totalCells = uint256(w) * uint256(h);
 if (totalCells == 0 || totalCells > MAX_CELLS_PER_MINT) revert InvalidBlockSize();
 }

 /// @dev Free mint: claims the rectangle, mints the token to `to`, sets the
 /// 2.5%-forever creator royalty to `to`, and emits BlockMinted with
 /// pricePaid = 0 (this entire drop is free — no ETH changes hands on mint).
 function _mintBlock(address to, uint16 originX, uint16 originY, uint16 w, uint16 h)
 internal
 returns (uint256 tokenId)
 {
 _claimRectangle(originX, originY, w, h);

 tokenId = ++nextTokenId;
 positionOf[tokenId] = BlockPosition(originX, originY, w, h, to);
 _safeMint(to, tokenId);

 // Per-token royalty: creator = original minter, 2.5% forever (ERC-2981).
 _setTokenRoyalty(tokenId, to, CREATOR_ROYALTY_BPS);

 emit BlockMinted(tokenId, to, originX, originY, w, h, 0);
 }

 /// @notice Only the current NFT owner may update ad content (F-02 Edit Ad Flow).
 /// `verified` in the input struct is ignored — only setVerified() may change it.
 function updateMetadata(uint256 tokenId, PixelMetadata calldata newMeta) external whenNotPaused {
 if (ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 PixelMetadata storage m = metadataOf[tokenId];
 m.title = newMeta.title;
 m.linkURI = newMeta.linkURI;
 m.imageBlobId = newMeta.imageBlobId;
 m.description = newMeta.description;
 m.twitter = newMeta.twitter;
 m.telegram = newMeta.telegram;
 m.discord = newMeta.discord;
 m.updatedAt = uint40(block.timestamp);
 emit MetadataUpdated(tokenId, msg.sender);
 }

 /// @notice Ad-content update on behalf of a temporary renter (F-05 Rental Flow,
 /// ERC-4907-style). Only callable by a trusted RentalManager contract, which
 /// is responsible for verifying `renter` currently holds an active,
 /// non-expired rental for `tokenId` before calling this. Ownership of the
 /// underlying NFT never changes — only ad content control is delegated.
 function updateMetadataViaRental(uint256 tokenId, PixelMetadata calldata newMeta, address renter)
 external
 onlyRole(RENTAL_MANAGER_ROLE)
 {
 PixelMetadata storage m = metadataOf[tokenId];
 m.title = newMeta.title;
 m.linkURI = newMeta.linkURI;
 m.imageBlobId = newMeta.imageBlobId;
 m.description = newMeta.description;
 m.twitter = newMeta.twitter;
 m.telegram = newMeta.telegram;
 m.discord = newMeta.discord;
 m.updatedAt = uint40(block.timestamp);
 emit MetadataUpdated(tokenId, renter);
 }

 function setVerified(uint256 tokenId, bool status) external onlyRole(MODERATOR_ROLE) {
 metadataOf[tokenId].verified = status;
 emit Verified(tokenId, status);
 }

 function setTreasury(address newTreasury) external onlyRole(DEFAULT_ADMIN_ROLE) {
 if (newTreasury == address(0)) revert ZeroAddress();
 emit TreasuryUpdated(treasury, newTreasury);
 treasury = newTreasury;
 }

 /// @notice Admin-settable base URL for token metadata (OpenSea/Blur read this via
 /// the standard tokenURI() — see _baseURI() override below).
 function setBaseMetadataURI(string calldata newBaseURI) external onlyRole(DEFAULT_ADMIN_ROLE) {
 baseMetadataURI = newBaseURI;
 }

 function _baseURI() internal view override returns (string memory) {
 return baseMetadataURI;
 }

 /// @notice OpenSea's collection-level metadata convention (banner, description,
 /// royalty fallback) — see https://docs.opensea.io/docs/contract-level-metadata
 function contractURI() external view returns (string memory) {
 return string.concat(baseMetadataURI, "contract");
 }

 function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _pause();
 }

 function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
 _unpause();
 }

 /// @notice Owner-initiated burn (e.g. voluntarily giving up a block). Frees the
 /// underlying cells so they can be re-minted by anyone.
 function burnForMerge(uint256 tokenId) external {
 if (ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
 _burnAndFree(tokenId);
 }

 /// @notice Trusted-controller burn used by MergeController.sol (F-04 Merge Flow).
 /// MergeController itself verifies caller ownership of all component tokens
 /// before calling this, so no owner check is repeated here.
 function burnByController(uint256 tokenId) external onlyRole(MERGE_CONTROLLER_ROLE) returns (BlockPosition memory pos) {
 pos = positionOf[tokenId];
 _burnAndFree(tokenId);
 }

 /// @notice Mints a new block directly to `to` without payment, used by
 /// MergeController.sol once component tokens have been burned and their
 /// cells verified to exactly tile the requested rectangle.
 function mintMerged(address to, uint16 originX, uint16 originY, uint16 w, uint16 h, address originalCreator)
 external
 onlyRole(MERGE_CONTROLLER_ROLE)
 returns (uint256 tokenId)
 {
 _claimRectangle(originX, originY, w, h);
 tokenId = ++nextTokenId;
 positionOf[tokenId] = BlockPosition(originX, originY, w, h, originalCreator);
 _safeMint(to, tokenId);
 _setTokenRoyalty(tokenId, originalCreator, CREATOR_ROYALTY_BPS);
 emit BlockMinted(tokenId, to, originX, originY, w, h, 0);
 }

 function _burnAndFree(uint256 tokenId) internal {
 BlockPosition memory pos = positionOf[tokenId];
 _freeRectangle(pos.originX, pos.originY, pos.widthCells, pos.heightCells);
 _burn(tokenId);
 delete positionOf[tokenId];
 delete metadataOf[tokenId];
 }

 function supportsInterface(bytes4 interfaceId)
 public
 view
 override(ERC721, ERC2981, AccessControl)
 returns (bool)
 {
 return super.supportsInterface(interfaceId);
 }
}
