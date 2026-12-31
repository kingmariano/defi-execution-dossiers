# EX-302 AirNFTs cancelled-listing fill — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. The bug is real and live: `buy(uint256)` on the BSC V2 marketplace
`0x1EafA94080dc90DBf604F5f88284EAaa77A45216` never checks `listing.status`, so cancelled listings
(status 3) can still be filled at the stale price while the seller still owns and approves the NFT.
Fresh BSC block 142284175 read 2,529 listings, 178 cancelled, 81 fillable cancelled entries, and
47 stale same-token pairs. However, the acquired NFT has **no observable bid / cash exit**: the
headline "11.3 BNB active ask" is an ask, not a sale; the legacy collection `0xF5db...` has 1,704
active asks with min ask 0.0001 BNB, the NFTScan page shows 0 sales in 24h and floor 0.001 BNB,
and recent 5,000-block logs on both the NFT and marketplace are empty. Buying id 816 at 0.031 BNB
($14.16) against a 0.0001 BNB min ask ($0.046) is a loss; realizable value is $0. Do not broadcast
as an income strategy; it is included so the path is auditable.

## Addresses (BSC, chain id 56)
- AirNFTs V2 marketplace: `0x1EafA94080dc90DBf604F5f88284EAaa77A45216` (6,423 B, codehash
  `0xa52184f09b68c558083f166d9ad7ca3f91c5476aa08f3b214c9fb27b2767ab29`, owner `0x4f2575...`)
- Legacy NFT collection: `0xF5db804101d8600c26598A1Ba465166c33CdAA4b` (15,564 B, codehash
  `0x279afe90d169e611f226b677441f884290f70111d289c6136e9e9793666f0808`)
- Smoke targets: listing 816 (token 277442, status 3, stale 0.031 BNB, seller
  `0x26eb44141b4607662e668a27b7384ce854b04121`, active ask 11.3 BNB); listing 63 (token 278873,
  status 3, stale 0.001 BNB, active ask 0.1 BNB); cheapest fillable listing 2264 (0.0001 BNB).
- Explorer: https://bscscan.com/address/0x1EafA94080dc90DBf604F5f88284EAaa77A45216
- Market balance at pin: 0.0051 BNB (~$2.33); no unprivileged sweep/withdraw function.

## Files
- `script/AirNFTsCancelledListingDemo.s.sol` — preflight reads; dry-run by default; performs
  `buy(listingId)` only when both `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX302_NO_GO` and `PRIVATE_KEY`
  are set in env. Whitelisted LISTING_ID values: 816, 63, 2264.
- `foundry.toml` — solc 0.8.25, via_ir=true, no external libs.
- `run.sh` — chain/code-size/codehash/listing-status/owner/approval preflight, dry-run default,
  explicit broadcast path.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX302_NO_GO`, `PRIVATE_KEY`, and
  `RPC_URL` are provided by env.
- `tx_unsigned.json` — unsigned illustrative template for listing 816 (not signed, not broadcast).

## Exact commands
```bash
cd execution-campaign/reports/EX-302-airnfts-cancelled-listing/broadcast
export RPC_URL="https://bsc-rpc.publicnode.com"   # or private RPC; no key embedded in files
bash run.sh                                       # DRY-RUN preflight + simulation by default; sends nothing
# Only if you deliberately want to reproduce the loss-making demo tx:
export PRIVATE_KEY="<from your own env>"          # never commit; never echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX302_NO_GO bash submit.sh
```
Optional env vars (names only): `LISTING_ID` (default 816), `MIN_OUT_WEI` (must remain 0; no resale
leg exists). Env names: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `LISTING_ID`, `MIN_OUT_WEI`.

## Expected output (dry-run)
`Preflight OK: chain=56 market=0x1EafA94080dc90DBf604F5f88284EAaa77A45216 size=6423 listing=816
status=3 seller=0x26Eb44141b4607662E668A27B7384Ce854b04121 tokenId=277442
priceWei=31000000000000000`
then `DRY_RUN: preflight OK. Cancelled listing is fillable... VERDICT NO-GO`. No tx is sent.
If armed, the demo buys listing 816 for 0.031 BNB and the sender receives token 277442; expected
P&L is approximately -$13.70 vs the 0.001 BNB external floor mark and -$14.10 vs the on-chain
0.0001 BNB min ask, before gas. Never broadcast for profit.

## Abort conditions
- chain id != 56; market code size != 6,423 B; codehash changed; listing status != 3; unexpected
  NFT; seller no longer owns token; seller `isApprovedForAll` false; price > 0.031 BNB; LISTING_ID
  not in {63, 816, 2264}; `CONFIRM_BROADCAST` missing/wrong; `PRIVATE_KEY` missing for broadcast;
  any RPC/decode failure.

## Private mempool / ordering
- BSC has a public mempool. Use **bloXroute Protect RPC** `https://bsc.rpc.blxrbdn.com`
  (verified live `eth_chainId` = 0x38) as `RPC_URL`; alternative is bloXroute Cloud API
  `bsc_private_tx` at `https://api.blxrbdn.com` (Authorization from env; paid/dedicated plan) or
  another protected/private BSC endpoint. Do not submit to a public mempool if a positive edge
  ever existed: a copycat can see the `buy(listingId)` call and race the same stale listing, though
  the NFT and payment recipient are fixed by the contract. Here there is no positive edge to steal.

## Rollback / exit plan
- The demo is one atomic `buy` call. If it reverts, no state changes. If it lands, the sender owns
  the NFT and has paid the stale price + gas; there is no guaranteed buyer. Exit would require
  creating a listing and finding a buyer at or above cost; no observable bid/volume exists, so
  treat the realized value as $0 (worst-case loss = full stale price + gas + bridge fee, e.g.
  ~$14.21 for id 816 / ~$0.10 for id 2264 if funded from ETH via Relay).
