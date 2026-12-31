# EX-35 independent controls and live checks (pinned block 26682333, 2026-12-22T00:24:59Z)

- Positive live control: `test_liveVictimNft_forgedSellerDrain` drained live Gods Unchained tokenId 101452356 from victim `0xb8efFE...5bCa2` (ownerOf + isApprovedForAll live, isTradable=true) via Magic Eden open forwarder `0x5ebc...5642` to attacker.
- Positive live control #2: tokenId 101452355 drained from the same victim; second victim `0xc43a...cF41` tokenId 146990017 is non-tradable (`isTradable=false`) and reverts with `0xf40863ff` (PaymentProcessor__DispensingTokenWasUnsuccessful). Target selection must screen tradability.
- Independent negative control: direct call to PPv2 with the identical malformed-offset payload reverts (`0xf40863ff`) and victim keeps token; only trusted-forwarder path appends a 20-byte sender and reaches `_msgSender()`.
- Live ERC20 mirror: victim `0x6401694dbA7B91a105B0653Ce167cf5527B80456` has 7,500,000,000,000 wei WETH and max allowance to PPv2; crafted `buyListing` through the forwarder pulls exactly that dust; direct-call control reverts and victim WETH unchanged.
- Blocked valuable collection discovered: 5 live approved Terraforms (0x4E1f41...0e56) tokens across 4 victims. Token transferFrom succeeds, then PPv2 `royaltyInfo` staticcall hits Terraforms `fallback() external payable {}` and returns empty success data; ABI decode reverts inside PPv2. Terraforms is NOT drainable through PPv2. Direct-call control also reverts and owner unchanged.
- Major-collection scan (30 blue-chip collections): zero live approved holders with balance for BAYC, MAYC, Azuki, Doodles, CloneX, Pudgy, Moonbirds, Otherdeed, Beanz, Nakamigos, Captainz, Terraforms, Art Blocks, Dickbutts, Forgotten Runes, Sappy Seals, Meebits, Milady, CoolCats, WoW, etc. ENS scan (83 owners/286 names) was all expired (ownerOf reverts; nameExpires < now); not drainable.
- Live WETH/USDC/DAI allowance scan: all 7,198 latest-nonzero WETH approvers checked (2 dust hits total 8.833e12 wei); 138 USDC latest-nonzero approvers checked (0 hits); DAI 1 approver zero balance. Historical ~660 WETH Sep-2026 drain and revocations explain dust-only ERC20 surface.
- Long-tail live survivors from active-drainer victim sample: 9/9 selected targets drained on fork: GoT token 3281, XRC 6304/5235, Merge 1804, Escher 11849, Marshmello 1, Rarity Garden 4499, Pepe 28106, Boring Apes 1297. Floors vary; conservative expected set uses GoT+XRC+Merge+Escher.
- Active drainer bots observed: `0x844C...F013` (nonce 3249, 1.30 ETH, 3,048 incoming NFTs, 1,062 GU balance) and `0x9749...E7DE`; 3,092 AcceptOfferERC721 zero-price events in blocks 26,680,000-26,682,333 (51 collections, 158 sellers). This is live ongoing exploitation and also copycat/front-running competition.


## Follow-up ownership/marketplace check (block 26682799, 2026-12-22)
- All 9 target tokens still owned by original victims with isApprovedForAll(victim, PPv2)=true.
- Royalties: GoT 6%, Escher 0.5%; XRC/Merge royaltyInfo revert.
- Public OpenSea data: GoT floor 0.0008399 ETH, 30d 19 sales avg 0.000249 ETH (7d $3.61); XRC floor 0.0009444 ETH, 7d $0; Merge no floor, 7d $0; Escher floor 0.0002 ETH, 7d $0. No verified public bids/exact-token sales; revised expected net $2.52, max evidence-based $4.82, both <$5 → NO-GO.
