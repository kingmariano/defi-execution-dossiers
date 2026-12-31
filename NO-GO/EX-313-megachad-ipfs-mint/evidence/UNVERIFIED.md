# EX-313 UNVERIFIED items and exact blockers

1. **Valid 3-field POST response / production minter config (UNVERIFIED).**
   Exact blocker: sending a valid payload `{burnerAddress, burnTxHash, metadataUrl}` to
   `https://megachad.xyz/api/ipfs-mint` triggers the production server's `MINTER_PRIVATE_KEY`
   to sign and send `MEGACHADNFT.mint(...)` on MegaETH mainnet — a state change. The campaign
   rule forbids signing/broadcasting/moving funds, so we only sent read-only GET (405) and
   malformed POSTs (400) and compared repo source commit `044aaf5` (unchanged on main). We did not
   observe a 200/tokenId nor independently confirm `MINTER_PRIVATE_KEY`/`NEXT_PUBLIC_NFT_CONTRACT`/
   Redis env values on the Vercel deployment.
2. **NFT secondary market floor/bids (UNVERIFIED / none observed).**
   Exact blocker: OpenSea API returned UNAUTHORIZED with the workspace key; DexScreener has no
   pairs; on-chain NFT Transfer logs (39 total) show 29 mints + 10 secondary transfers that are
   deployer distributions (9) and one user transfer without any observable sale/marketplace
   contract. No on-chain bids/offer contract was found in the protocol address set. Realizable
   NFT value is treated as $0 per brief; if a private/external buyer exists, that is off-chain.
3. **Production deployment commit vs repo (partially verified).**
   Live 405/400 and route path match repo main commit `044aaf5c`; `x-matched-path: /api/ipfs-mint`
   confirms route. Deployment hash not independently observable.
