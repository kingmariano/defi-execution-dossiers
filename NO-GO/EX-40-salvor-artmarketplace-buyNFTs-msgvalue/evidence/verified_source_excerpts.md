# EX-40 verified source / bytecode evidence

## Live bytecode hashes (identical at dossier pin 103721411 and live pin 103755700)
See `code_hash_pin_comparison.json` and `live_state_avax.json`.

- ArtMarketplace proxy `0x64813357113500b9829Fd47956E6fa58EbB56f66`: 2,112 bytes; keccak256 `0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5`.
- ArtMarketplace impl `0x3B56C9985CE06934109d4F60c47377F31C389eEB`: 24,504 bytes; keccak256 `0xdb0806ed799c551e5d18325f2173fb8a186c89b6188c6445ff8c97454ab68e7e`.
- PaymentManager proxy `0xd106ec6e81E9B7F5Bd33A6091A3c3e45B6183dc3`: 2,141 bytes; impl `0x0b43046401a5ba5f20213e6a413299500d71163b`; verified `PaymentManager` solc 0.8.16.
- ChunkMunkz pool `0x544995dc5A744cAfC646517F5ae813C61F023873`: ERC721; 15,165 bytes at live pin.
- EIP-1967 implementation slot of ArtMarketplace proxy = `0x3b56c9985ce06934109d4f60c47377f31c389eeb` at pin; admin slot resolves to `0x5b4b02219a5bcb2c2dfef905ee5a42faa2c47299` (ProxyAdmin) in deployments metadata; live `owner()=0x5fc60df02F92627eAc69952F85d05A5B3479f77C`.

## Verified source provenance
Snowtrace/Etherscan-compatible verified `ArtMarketplace` source, solc `0.8.16`; local snapshot in `research/campaigns/remaining-defi-categories/waves/wave_10/work/salvor/src/ArtMarketplace_flat.sol` (SHA-256 `84c06560e5d1c3d598eec8d8a5b9d5c04c06472528704c82f96d7d2e7358ef95`) and `impl_PaymentManager.sol` (SHA-256 `292330bbb543042786b9a666a3a7546dc6ffe23ad949f5683e289d5822460e4f`) (read-only harness artifacts). Live impl runtime hash matches dossier pin; fork tests execute the deployed proxy/impl bytecode at pin 103755700.

## Exact vulnerable code

```solidity
// ArtMarketplace
function buyNFTs(address[] calldata _lpAddresses, uint256[] calldata _tokenIds) external payable {
    uint256 len = _lpAddresses.length;
    require(len <= 100, "exceeded the limits");
    for (uint64 i; i < len; ++i) {
        buyNFT(_lpAddresses[i], _tokenIds[i]); // same msg.value forwarded to every internal call
    }
}

function buyNFT(address _lpAddress, uint256 _tokenId) public payable nonReentrant whenNotPaused {
    Order memory listedNFT = listedNFTs[_lpAddress][_tokenId];
    require(listedNFT.seller != address(0x0), "The NFT with this token ID is not currently listed on this liquidity pool.");
    require(listedNFT.seller != msg.sender, "Cannot buy your own NFT");
    require(msg.value >= listedNFT.price, "Incorrect payment amount"); // same msg.value checked each iteration
    ...
    IPaymentManager(paymentManager).payout{ value: listedNFT.price }( // pulls price from ArtMarketplace balance
        payable(listedNFT.seller), _lpAddress, _tokenId, _shareholders, listedNFT.commissionPercentage
    );
}
```

`depositNFT` lets the owner of an NFT list at `_price <= allowableMaxPrice = floor * (10000 + floorPriceIncreasePercentage)/10000`; two free inactive node slots 0 and 1 exist for `tokenId 70` and `184`.

## PaymentManager payout split (live config at pin)
- `pool.commissionPercentage = 1000` (10%); `veARTPercentage = 10000`, so 100% of commission goes to VeArt (`0x72b73fa1569dF9fF1aE9b29CD5b164Af6c02EbaA`).
- `collectionRoyalties(pool)` disabled (receiver 0, percentage 0, enabled false), so PaymentManager falls back to EIP-2981: `royaltyInfo(70, 0.143e18)` and `(184, 0.143e18)` return receiver `0xAe9cda1d8EE9718Be130aE545019496ae1413258`, amount `0x1966e31a24e000` = `7,150,000,000,000,000 wei` = 5.0%.
- New seller address has 0 veArt balance -> `userShare=0` -> commission remains 10%. Remaining 85% goes to seller.
- Fork proof at pin: seller payout `148,818,000,000,000,000 wei = 1.7P`; VeArt `2 * 0.1P = 0.2P`; royalty `2 * 0.05P = 0.1P`; ArtMarketplace balance `D -> 0`.
