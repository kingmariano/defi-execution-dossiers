# EX-70 deployed code / source verification (Arbitrum One, pin 535522070)

- Vulnerability is in the verified ResolutionFacet implementations used by the 53 pools (Etherscan V2 source, codehash matches live at pin):
  - v1 current `0x11525B5a7029c31663d0F730dd4e0feC7eA9a62c`: 8,030 B, codehash `0x3606b7c91c889afb1c361e2ab5945656abb89cc1b6c8362008b28e99134185c1` (dossier hash matches).
  - v1 earlier `0xfcc85893f66adf3657b7ffdd6ce034bb6cf23763`: 8,439 B, codehash `0xc583c6d1b89726b295fe622d0b1317207174b235e0c5d8068ec9d56fa4061898`.
  - v2 current `0x50B53163686f760427BE67b212003dCC023f6b3C`: 9,042 B, codehash `0x5c0ba221f5c426a8d7606a25e78c8192984659ed4e0a03afd3b1eb7c88a5ac33` (dossier hash matches).
  - v2 earlier `0x61b09c9ea08575f91fff6de32bf3579dff05d572` and `0x17182c0b525bc94d45f8d1a8f425ae2cf45a90f9`: 8,065 B, codehash `0x16db23341080e11016a390794a7b22dc395aa4ce70a83af4aea96ab7ac085bef`.
- `ResolutionFacet.closePool(uint256 proposedWinner)` (verified source):
  - checks `block.timestamp <= ds.startTime` (not `endTime`);
  - sets `ds.winner = proposedWinner` and `ds.proposedWinner = proposedWinner` with **no `1..numberOfOptions` range check** (contrast `chooseWinner(uint256)` which checks `option <= ds.numberOfOptions`);
  - `_calculateAndEscrowBond()` computes bond `allFunds/1000` clamped by RESOLUTION_FEE_MIN/MAX via oracle quotes; measured bonds vary by pool version (10 / 20 / 100 USDT; 5,973.86 / 56,202.08 RAIN).
- Claim facets: v1 `0x9603561F8c3CD24b34BDA135fCBf4A8f2D3E73dC` (10,580 B, hash `0xe13ac51e…1e6f`), v2 `0xabF0E9DBa8C8eC99a8e4f7c9C3E24fE1C8F99d11` (11,368 B, hash `0x9f4a4691…4cc7`). Claim pays `resolverShare` + `closingShare` (0.3% total on invalid-winner path) and refunds bond only if `proposedWinner == winner` and undisputed; resolves rewards using `userVotes[winner]`.
- Dispute facets: v1 `0xdaf99BCD…B2A` (hash `0x1b222d…71b36`), v2/newer `0xda29a919af3d84d3b8b8f5f7421b77bf11b55399` (hash `0xa4f738…8977`) implement `openDispute()` with `userVotes[i][msg.sender] > 0` participation check; min dispute fees 10 USDT/10 RAIN scale, refundable to disputer when winner changes.
- Dossier's key factual claims verified: missing endTime check (live non-AI pool ends 2029, callable now), missing winner range check (fork `closePool(999)` succeeds on 0x729b and big RAIN), 2h `DISPUTE_WINDOW=7200`, 0.3% fee payout, 4.458062 USDT live-pool profit, 1.192948 USDT on 0x729b. Dossier errors: uniform 10 USDT bond assumption (actually $3,790 USDT + 186,528 RAIN across all pools), and it did not test RAIN-base claim/bond path (we did: works, but bond is 56,202.0775 RAIN ~$93.4).
