// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title CellRegistry
/// @notice Onchain occupancy bitmap for the 100x100 (10,000) cell Pixeldeed grid.
/// 1 cell = 10x10 pixels. Rectangle claims are atomic: either every cell
/// in the requested rectangle is free and gets claimed, or the whole call reverts.
/// This is what prevents double-mint / overlap race conditions.
abstract contract CellRegistry {
 uint256 public constant GRID_SIZE = 100; // 100 x 100 cells
 uint256 public constant TOTAL_CELLS = 10_000;
 uint256 public constant WORDS = 40; // ceil(10000 / 256)

 /// @dev bitmap[wordIndex] => 256 bits, 1 = occupied
 mapping(uint256 => uint256) public bitmap;

 error CellOutOfBounds();
 error CellAlreadyOccupied(uint256 cellId);
 error InvalidRectangle();

 /// @notice Deterministic cell id for (x, y), row-major.
 function cellId(uint16 x, uint16 y) public pure returns (uint256) {
 if (x >= GRID_SIZE || y >= GRID_SIZE) revert CellOutOfBounds();
 return uint256(y) * GRID_SIZE + x;
 }

 function isOccupied(uint256 id) public view returns (bool) {
 uint256 word = id / 256;
 uint256 bit = id % 256;
 return (bitmap[word] >> bit) & 1 == 1;
 }

 function isRectangleFree(uint16 originX, uint16 originY, uint16 w, uint16 h) public view returns (bool) {
 if (w == 0 || h == 0 || originX + w > GRID_SIZE || originY + h > GRID_SIZE) {
 return false;
 }
 for (uint16 dy = 0; dy < h; dy++) {
 for (uint16 dx = 0; dx < w; dx++) {
 if (isOccupied(cellId(originX + dx, originY + dy))) {
 return false;
 }
 }
 }
 return true;
 }

 /// @dev Claims every cell in the rectangle. Checks-then-effects: first verifies
 /// the whole rectangle is free, then marks all cells occupied. Reverts atomically
 /// on any conflict so two colliding transactions can never both succeed.
 function _claimRectangle(uint16 originX, uint16 originY, uint16 w, uint16 h) internal {
 if (w == 0 || h == 0 || originX + w > GRID_SIZE || originY + h > GRID_SIZE) {
 revert InvalidRectangle();
 }
 // Step 1: verify every cell is free
 for (uint16 dy = 0; dy < h; dy++) {
 for (uint16 dx = 0; dx < w; dx++) {
 uint256 id = cellId(originX + dx, originY + dy);
 if (isOccupied(id)) revert CellAlreadyOccupied(id);
 }
 }
 // Step 2: mark all cells occupied
 for (uint16 dy = 0; dy < h; dy++) {
 for (uint16 dx = 0; dx < w; dx++) {
 uint256 id = cellId(originX + dx, originY + dy);
 uint256 mask = uint256(1) << (id % 256);
 bitmap[id / 256] |= mask;
 }
 }
 }

 /// @dev Frees every cell in the rectangle (used by burn/merge flows).
 function _freeRectangle(uint16 originX, uint16 originY, uint16 w, uint16 h) internal {
 for (uint16 dy = 0; dy < h; dy++) {
 for (uint16 dx = 0; dx < w; dx++) {
 uint256 id = cellId(originX + dx, originY + dy);
 uint256 mask = uint256(1) << (id % 256);
 bitmap[id / 256] &= ~mask;
 }
 }
 }
}
