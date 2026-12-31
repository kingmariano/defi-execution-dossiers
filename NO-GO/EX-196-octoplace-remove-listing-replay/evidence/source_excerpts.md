# SwapFlat / DataFlat source excerpts (OCTOplace v1)
Source: GitHub `OCTOplace/contracts` master, `contracts/v1-deployed/SwapFlat.sol` and
`contracts/v1-deployed/DataFlat.sol` (retrieved 2026-12-24). Live runtime bytecode contains all
five selectors on both chains (Theta `0x6e4c...`, Kava `0x61f9...`):
- `createListing(uint256,address)` = `0x27425759`
- `removeListingById(uint256)` = `0xcf281535`
- `getTxCharge()` = `0x6c5a909e`
- `readListingById(uint256)` = `0xb81603ba`
- `readAllListings()` = `0xbf34ebc8`

```solidity
// SwapFlat.sol
function createListing(uint256 tokenId_, address nftContract_) external payable {
    IERC721 nftContract = IERC721(nftContract_);
    bool isApproved = nftContract.isApprovedForAll(_msgSender(), address(this));
    require(msg.value >= txCharge, "Insufficient tfuel sent for txCharge");
    require(isApproved, "Approval is required for Swap Contract before listing.");
    require(nftContract.ownerOf(tokenId_) == _msgSender(), "You are not the owner of the NFT");
    ISwapData.SwapListing memory listing;
    listing.listingId = 0;
    listing.tokenAddress = nftContract;
    listing.tokenId = tokenId_;
    listing.tokenOwner = _msgSender();
    listing.transactionChargeBips = 5000;
    listing.isCompleted = false;
    listing.isCancelled = false;
    listing.transactionCharge = txCharge;
    require(dataContract.addListing(listing), "Listing cannot be created");
    emit SwapListingCreated(address(nftContract), _msgSender(), tokenId_);
}

function removeListingById(uint256 id) external {
    ISwapData.SwapListing memory listing = dataContract.readListingById(id);
    require(_msgSender() == listing.tokenOwner, "Only listing creators can remove listings.");
    _safeTransferNative(_msgSender(), listing.transactionCharge);
    dataContract.removeListingById(id);
    emit SwapListingWithdraw(_msgSender(), id);
}
```

```solidity
// DataFlat.sol
function addListing(SwapListing memory listing) external onlyRole(DATA_WRITER) returns (bool) {
    listing.listingId = _listingIdTracker.current();
    _listings[_listingIdTracker.current()] = listing;
    _listingIdTracker.increment();
    emit SwapListingAdded(listing);
    return true;
}
function removeListingById(uint256 id) external onlyRole(DATA_WRITER) returns (bool) {
    _listings[id].isCancelled = true; // no isCancelled/isCompleted guard; amount not cleared
    emit SwapListingRemoved(id);
    return true;
}
function readAllListings() external view returns (SwapListing[] memory) {
    SwapListing[] memory listings = new SwapListing[](_listingIdTracker.current() - 1);
    for (uint256 i = 0; i < listings.length; i++) listings[i] = _listings[i + 1];
    return listings;
}
```

Dossier selector note: the dossier text mapped `0x4c8ed8ed` to `removeListingById` and `0xb81603ba`
to `getTxCharge`; live bytecode and `cast sig` show the correct selectors are `0xcf281535`
(`removeListingById`) and `0x6c5a909e` (`getTxCharge`). The vulnerability itself is unchanged.
