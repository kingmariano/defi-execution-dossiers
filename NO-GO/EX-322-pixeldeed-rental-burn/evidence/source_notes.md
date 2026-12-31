# EX-322 source notes

- `source/PixeldeedNFT.sol`: `burnForMerge(uint256 tokenId) external { if (ownerOf(tokenId) != msg.sender) revert NotTokenOwner(); _burnAndFree(tokenId); }`
  has **no rental guard**; `_burnAndFree` clears cells, burns NFT, deletes position/metadata, leaves `RentalManager.rentalOf[tokenId]` untouched.
- `source/MergeController.sol`: `_requireNotRented(tokenId)` checks `rentalManager.userOf(tokenId) != address(0)` and reverts `TokenCurrentlyRented`; called in `merge()` and `split()` but not in `burnForMerge`. `rentalManager` is wired to `0xF26B…603f7` at pin.
- `source/RentalManager.sol`: `rent(tokenId, numDays) external payable nonReentrant whenNotPaused` requires active listing, `numDays` range, no unexpired current rental, `msg.value >= pricePerDay*numDays`; pays 97.5% to `nft.ownerOf(tokenId)` immediately and 2.5% to treasury, stores `rentalOf[tokenId] = (msg.sender, expiresAt)`; no escrow/refund/cancel. `userOf` returns renter while unexpired. `editAdAsRenter` only checks rental record and expiry, then calls `nft.updateMetadataViaRental` (which only checks `RENTAL_MANAGER_ROLE`, not existence of token).
- `source/Marketplace.sol`: `listForSale` requires owner + approval; `buy` re-validates owner==seller, splits price (5.5% platform fee + 2.5% ERC-2981 royalty), refunds overpay; no same bug.
- Fresh `rpc_state.json`: roles DEFAULT_ADMIN_ROLE = deployer `0x99eAA018…` only; ADMIN_MINTER_ROLE = deployer only; MERGE_CONTROLLER_ROLE = MergeController only; RENTAL_MANAGER_ROLE = RentalManager only; MODERATOR_ROLE = none of checked; contracts not paused; codehashes byte-identical to dossier.
- Fork test `PixelDeedFork.t.sol` at fresh pin 149470150, 5/5 PASS:
  - `test_bug_still_live_rent_burn_remint` (rent 0.01 ETH -> owner gets 0.00975; burnForMerge succeeds; ownerOf reverts; userOf still renter; editAdAsRenter still succeeds; fresh address mintPublic mints token 1632 same cells) — bug live.
  - `test_self_rental_is_net_loss` (attacker owner loses 0.00025 ETH protocol fee).
  - `test_no_third_party_can_be_forced_to_rent` (rent with no value reverts InsufficientPayment; userOf remains 0).
  - `test_negative_merge_and_split_are_guarded` (MergeController split reverts; burnForMerge succeeds).
  - `test_fresh_pin_state` (all four contracts 0 ETH; 10,000 cells occupied; no rental record for token 1).
