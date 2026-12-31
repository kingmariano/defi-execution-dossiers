# EX-302 — AirNFTs — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:01:16Z / BSC block 142284175 (hash `0x6f60a426bd3213f37d7c531c70d729ccde2152fa0c6eb48ddef2a0ae1989c572`)
**Dossier:** `extractables/executable_now/EX-302-airnfts-cancelled-listing.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real at the fresh pin: AirNFTs V2 `buy(uint256)` on BSC `0x1EafA94080dc90DBf604F5f88284EAaa77A45216` never checks `listing.status`, so cancelled listings (status 3) remain fillable at stale prices while the seller still owns the NFT and has approved the marketplace. Fresh state: 2,529 listings, 178 cancelled, 81 fillable cancelled entries, 47 stale same-token pairs. **The dossier's ~$5,109 "profit" is unrealizable paper spread**: the seller's newer 11.3 BNB ask is an ask, not a bid; the legacy collection has 1,704 active asks with a 0.0001 BNB minimum ask, NFTScan shows 0 sales in 24h, and the last 5,000 blocks contain zero NFT or marketplace logs. Buying id 816 at 0.031 BNB ($14.16) against a $0.05 floor ask is a loss; **expected net now = $0, max realizable = $0**. Min capital for the cheapest fillable candidate is ~$0.09 (id 816 needs ~$14.19). NO-GO: no observable exit/bid, no economic profit.

## 1. Dossier re-derivation against live state

- Protocol: AirNFTs V2 marketplace, BSC chain id 56. Target `0x1EafA94080dc90DBf604F5f88284EAaa77A45216`; runtime 6,423 B, codehash `0xa52184f09b68c558083f166d9ad7ca3f91c5476aa08f3b214c9fb27b2767ab29` — unchanged from the dossier. Legacy NFT `0xF5db804101d8600c26598A1Ba465166c33CdAA4b` 15,564 B, codehash `0x279afe90d169e611f226b677441f884290f70111d289c6136e9e9793666f0808` — unchanged. AIRT and AIRT staking codehashes also unchanged (evidence `live_state_header.json`).
- Fresh pin: BSC block 142284175, timestamp 1798596076 (2026-12-30T02:01:16Z), hash in header. Inventory count `0xdd6fa499` = 2,529. Full enumeration of `inventories(1..2529)` decoded to status counts 1/2/3 = 2,072/279/178 (same as dossier).
- The vulnerable path is confirmed in the decompiled 6,423-byte runtime (`evidence/` decompilation from Heimdall and fork test): `buy(uint256)` (`0xd96a094a`) checks `msg.value >= price` and `msg.sender != seller`, then calls NFT `transferFrom(seller, buyer, tokenId)` and pays the seller `price - price/fee` (fee=40 → 2.5%); it never reads `storage_map_b[id].status`. `cancelListing` (`0x95f136ac`) sets status=3 without clearing ownership/approval. Preconditions at fresh pin for id 816: status=3; `ownerOf(277442)` = seller `0x26eb...4121`; `isApprovedForAll(seller, market)` = true. Same for id 63.
- Fresh fork test at block 142284175 against deployed bytecode: both `buy(63)` and `buy(816)` PASS (gas 338,878 / 338,907), seller receives 97.5%, attacker receives the NFT, and the seller's newer active listing becomes stale/unfillable. Evidence `fork_airnfts_fresh.log`. The path is live and unprivileged; no pause/upgrade/role gate.
- **Difference table**

| Item | Dossier (block 141954360, ts 1798447433) | Fresh (block 142284175, ts 1798596076) | Difference |
|---|---|---|---|
| Codehash / size | `0xa52184...ab29` / 6,423 B | identical | none |
| Inventory / statuses | 2,529; 2,072/279/178 | 2,529; 2,072/279/178 | none |
| Fillable cancelled / stale pairs | dossier enumerated 178 cancelled and listed 15 stale pairs | 81 fillable cancelled (owner=seller & approved); 47 same-token pairs, 13 positive spread | dossier's "15 pairs" was a subset; fresh count is 47 |
| Headline spread | id816 paper spread 11.269 BNB = $5,116.83 gross, "net ≈$5,109.14" | same paper spread, but **realizable $0**: no bids, min ask 0.0001 BNB, 24h sales 0 | dossier counted an active self-ask as profit; corrected net $0 |
| Collection floor | "common items ~0.0001 BNB" | on-chain min active ask 0.0001 BNB ($0.0456); external NFTScan floor 0.001 BNB, 24h sales 0 | confirms no bid/exit; id816 price is 31–310× floor |
| Dossier economic claim | "any sale above stale purchase price is net-positive" / "recovers on resale or holds" | no observed buyer, zero 24h volume, no DEX/bid; holding is not cash | realizable value $0 |
| Flashloan | "no flash loan ... required" | Aave V3 BSC 124,925.96 WBNB 5 bps; Balancer 0.000435 WBNB 0% fee verified | lenders checked; no atomic NFT exit; capital dust |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC gas token (BNB)**: Relay live quote (2026-12-30): 0.001 ETH -> 0.003317494866986044 BNB, relayer fee 0.0000170995 ETH + gas 0.0000037989 ETH = ~$0.032, ~1s; 0.01 ETH -> 0.033573212 BNB, fee ~$0.081, ~1s. Fallback: Stargate V2/LayerZero route or CEX (Binance BNB deposit), or a centralized bridge; fixed fees dominate dust amounts. Native BNB is the BSC gas token and the purchase asset.
- **BSC → ETH**: Relay 0.1 BNB -> 0.029395142203423419 ETH, relayer fee 0.000261138 BNB ($0.119) + gas 0.00000230 BNB, ~4.5s. Fallback: CEX (Binance/OKX withdraw ETH) or Stargate/other cross-chain swap. For small BNB amounts the fixed relayer fee is a large percentage; with zero profit there is nothing to repatriate.
- **Gas-token acquisition**: bridge any small ETH amount to BNB via Relay; 0.001 ETH yields ~0.0033 BNB, enough for the cheapest 0.0001 BNB buy + ~0.000034 BNB gas, but not enough for id 816 (needs ~0.0112 ETH to get 0.031 BNB + gas). If using id816 gross proceeds, net repatriated value after bridge fee would be negative/loss.
- **All-in net**: no positive exit asset; net repatriated value = $0.

## 3. Private mempool / front-running

- BSC has a public mempool. Exact private route: **bloXroute Protect RPC `https://bsc.rpc.blxrbdn.com`** (verified live `eth_chainId` = `0x38`; set as `RPC_URL` for `run.sh`/`submit.sh`). Alternative: bloXroute Cloud API `bsc_private_tx` at `https://api.blxrbdn.com` (Authorization from env, paid/dedicated; supports `mev_builders` list) or another protected BSC RPC.
- Copycat analysis: `buy(listingId)` is atomic and sends the NFT to `msg.sender` and payment to the fixed seller, so a copycat cannot steal the NFT already bought in the same tx; a searcher can only race to fill the same stale listing first if it sees the tx publicly. Since there is no observable exit and the purchase is loss-making at market, there is no positive MEV edge to steal. Never submit to a public mempool if a positive edge existed.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (BNB/WBNB)**: Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` verified live (1,933 B proxy), `FLASHLOAN_PREMIUM_TOTAL()` = 5 bps, WBNB aToken `0x9b00a09492a626678e5a3009982191586c444df9` holds 124,925.9597 WBNB (~$57.0M) at block 142289330. Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` verified (24,512 B) with protocol flashloan fee 0 bp and only 0.000435 WBNB (plus 6.338 native BNB in contract balance, not directly flashloanable as native). Aave can technically lend enough WBNB for id 816 (0.031 BNB) with fee 0.0000155 BNB = $0.0071; but **atomic repayment is impossible** because the acquired NFT has no same-tx buyer/exit to convert back to WBNB; you would have to repay from pre-existing capital, which defeats the loan.
2. **Acquisition-only flashloan**: borrow 0.031 BNB, buy id816, then must repay 0.0310155 WBNB in the same tx; no same-tx NFT buyer exists (0 bids/0 24h sales), so it reverts unless funded by outside capital. Not feasible.
3. **LP/receipt/PT token flashloan**: no relevant LP/receipt/PT token is the required asset; the asset is the collection NFT itself, not a fungible LP/receipt token. Not applicable.
4. **Flashloan + collateralized loop**: the NFT cannot be collateralized in a verified same-tx lending market with observable bid; no loop exists.
5. **Cross-chain / non-atomic variant**: non-atomic ETH->BNB funding via Relay works, but does not create an exit; the NFT must be held/listed and sold to a future buyer at unknown price.
6. **Final determination: unnecessary (capital is dust) + impossible for atomic repayment.** Required capital is $0.0456 (cheapest id 2264) or $14.16 (id 816), far below the $500 budget; a 5 bps fee on $14.16 is $0.0071, while there is no repaying sale. Recorded `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum for cheapest fillable cancelled listing (id 2264, price 0.0001 BNB): purchase $0.0456 + gas 338,907 × 0.1 gwei = 0.0000339 BNB ($0.0155) + minimum Relay bridge fee ~$0.032 = **~$0.09 capital at risk**; the 0.001 ETH bridge input ($1.54) returns ~0.0033 BNB retained. Headline id 816 all-in: 0.031 BNB ($14.14) + gas $0.0155 + bridge fee ~$0.032 = **~$14.19**. Both are far below $500; no shortfall. If using an existing BNB balance, min capital is ~$0.06 (id2264) / ~$14.16 (id816).
- Loopability: **false**. The bug is a one-time fill per cancelled listing (81 fillable entries; each fill removes that listing's value). Profit per fill is negative-to-zero at realizable prices (no bids); repeated fills multiply losses/lock-up, not profit. Binding constraint: absence of a buyer/exit market and 0.0001 BNB min ask vs stale prices; no decay curve or break-even because there is no revenue stream.

## 6. Maximum profit and siblings

- Live-liquidity-capped maximum extractable = **$0**: there are no bids/offers accessible to a new owner (AirNFTs `acceptOffer` is seller-only for the listing seller; offers are keyed to listing IDs, not transferable to a new owner), zero 24h sales per external NFTScan page, and zero NFT/market logs in the last 5,000 blocks (`recent_logs_check.json`). On-chain min ask is 0.0001 BNB; buying id2264 at 0.0001 BNB then paying gas to re-list/sell at the same ask is negative; even an optimistic 0.001 BNB NFTScan floor sale after 2.5% fee yields only ~$0.38 gross-to-net before buyer risk, < $5 and no buyer exists. For id 816, floor valuation is $0.046–$0.456, a loss of $13.7–$14.1 on a $14.16 cost.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| AirNFTs V2 market (same code) | BSC | `0x1EafA94080dc90DBf604F5f88284EAaa77A45216` | 0.0051 BNB contract; 81 fillable cancelled | $0 realizable (0 bids) | live, bug confirmed | `airnfts_live_listings.json`, fork log |
| AirNFTs V2 market | Ethereum | `0xfe0711df6c8d6a91eb7199eb7BB61213207A9E3D` | 39 inventory entries; same codehash | not economically evaluated; no evidence of bid depth; expected $0 | live same runtime | `airnfts_siblings_onchain.json` |
| AirNFTs V2 market | Polygon | `0xf57b25eA48e3050BF969dbBE35a78b1d2e33461b` | 305 inventory entries; same codehash | same: no bid/exit proof; expected $0 | live same runtime | `airnfts_siblings_onchain.json` |
| AirNFTs V2 market | Polygon | `0xd521bad4e21317bf6bf380e6ebff2baa59fc15e1` | invCount 0 | $0 | live, empty | `airnfts_siblings_onchain.json` |
| AirNFTs legacy market v1 | BSC | `0xb0ea948281a9626bf3440e04d0d64c3481c8ffb1` | invCount 0, codehash `0x66d5...fa0f` | $0 | live, empty | `airnfts_siblings_onchain.json` |
| Fantom V2 | Fantom | `0xBCD287ca1C614Ecd8c5Ca95bFf3c13c392192df5` | UNVERIFIED (public RPC unavailable) | unknown; same runtime per dossier | UNVERIFIED | dossier lineage; fresh RPC failed |
| Other collections on BSC market | BSC | 9 other collections; 10 fillable cancelled outside legacy NFT | ≤$0.2 asks | $0 realizable | live | `airnfts_live_listings.json` |

- Cap on total: realizable exit liquidity (zero observed bids/volume) and floor ask 0.0001 BNB; sibling chains share the same fundamental "ask ≠ bid" issue and were not shown to have a liquid bid market. Overlap checks: `pocs/INDEX.csv` has only EX-302 for AirNFTs; no existing EX-01..EX-223 report or verdict mentions AirNFTs (`grep` over execution-campaign reports returned no matches). No duplicate GO.

## 7. Timing, locks and maturity

- No gate/lock/time dependency: `buy(listingId)` is immediate and atomic at any block while seller owns/approves. The best execution window is not applicable because there is no positive expected value; if ever a real bid appears above the stale price + gas, the fill must race other buyers and be private. Locks: none (NFT delivered atomically), but resale liquidity is the issue. Maturity 0 days; no dated calendar needed beyond T0 preflight → atomic buy → no guaranteed exit. If a real bid existed, be first by monitoring `inventories` status and using private submission; the current 81 fillable entries could be sniped by anyone, and 24h sales = 0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert/upgrade/hidden guard) | L | M | Codehash/size unchanged; fork both ids PASS; preflight checks status/owner/approval | L |
| Market (no bid/exit; active ask not cash; floor collapse) | H | H | Count realizable at $0, not paper ask; verify no sales/bids; do not execute | H |
| Execution (gas/RPC/nonce/key) | L | L | Dry-run default, preflight, atomic buy, low BSC gas (~$0.015); env-only keys | L |
| MEV/front-running (copycat races stale listing) | M | L | Use bloXroute Protect `https://bsc.rpc.blxrbdn.com`; no positive edge here so loss bounded to stale price | L |
| Bridge (fixed fee, delay, wrapped asset) | M | M | Relay quote verified; for sub-$1 amounts fixed fee > edge; fallback CEX/Stargate; no profit to bridge | L |
| Regulatory/legal (NFT marketplace terms, sanctions) | L | L | Ordinary marketplace purchase; comply with local law/ToS; no KYC in contract | L |
| Counterparty/admin (owner pause/withdraw) | L | L | Contract immutable runtime; no admin path in buy; market owner cannot block already-listed fill except via NFT approval revoke | L |
| Token behavior (NFT ownership/approval revokes; ERC-721 edge) | M | M | Preflight checks `ownerOf`/`isApprovedForAll` immediately before tx; atomicity | L |
| Accounting false positive (counting active ask as profit) | H | H | Corrected net to $0; lets not repeat dossier error; no broadcast for profit | L |

- Worst-case loss: if the demo buy lands and the NFT cannot be sold, loss = stale purchase price + gas + bridge fee = **~$14.21 for id 816** (or ~$0.10 for cheapest id2264, plus the $1.54 bridge input retained as BNB if repatriated with another fee). No leverage/lock/collateral exposure. With current state and rational behavior, expected loss if broadcast as "profit" is the full $14.16+ because there is no bid.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/script/AirNFTsCancelledListingDemo.s.sol`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/tx_unsigned.json`; evidence under `evidence/`.
- Exact commands:
```bash
cd execution-campaign/reports/EX-302-airnfts-cancelled-listing/broadcast
export RPC_URL="https://bsc-rpc.publicnode.com"
bash run.sh                    # dry-run/preflight; no tx
# broadcast only after reading report (NO-GO demo):
export PRIVATE_KEY="<env only>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX302_NO_GO bash submit.sh
```
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `LISTING_ID` (default 816), `MIN_OUT_WEI` (must be 0). No keys/secrets in files or URLs.
- Preflight/abort: chain 56; market size 6,423 and codehash match; listing status 3; NFT matches; seller owns token; seller approved market; price <=0.031 BNB; confirm + key env for broadcast; otherwise abort.
- Expected dry-run output is in `evidence/broadcast_dryrun.log`: preflight OK with listing 816 status 3/seller/tokenId/priceWei, then `DRY_RUN... VERDICT NO-GO`. Fork simulation evidence: `evidence/fork_airnfts_fresh.log` (2/2 PASS at fresh pin, buys cancelled listings).
- Private-mempool submission: set `RPC_URL=https://bsc.rpc.blxrbdn.com` (bloXroute Protect BSC, chain id 0x38) or use `bsc_private_tx` Cloud API with Authorization from env.
- Rollback/exit: demo is atomic; revert = no state change; if landed, the sender owns the NFT and can list it, but no guaranteed buyer. There is no on-chain swap/exit; worst case hold unsold NFT. Do not approve/sell to untrusted contracts; revoke any legacy approval only if needed.

## 10. Verdict and reasoning

- **NO-GO, category no_go.** Decisive verified blockers: (1) no observable bid/exit for the acquired NFT — active asks are not bids; legacy min ask is 0.0001 BNB, NFTScan 24h sales 0, recent 5,000-block NFT/market logs are 0, and AirNFTs offers are not accessible to a new owner; (2) actual realizable net at current state = $0; the dossier's ~$5,109 figure is an unrealizable self-ask spread and buying id816 at 0.031 BNB is a ~$14 loss vs floor, while even the cheapest fillable 0.0001 BNB listing has no $5 spread; (3) flashloans do not fix the absence of a same-tx exit, and capital is dust anyway.
- What would change the verdict: a live, verifiable bid/order book (not an ask) with executable buyer demand and verified exit price above stale price + gas + bridge, ideally on a liquid collection with observable recent sales; verification of actual sale fillable above cost. Even then, the max realistic per-listing edge must exceed $5 net after costs.
- Residual caveats for parent: Fantom runtime not re-read (UNVERIFIED, public RPC unavailable); Ethereum/Polygon siblings share codehash but were not checked for bids; external NFTScan/OpenSea observations are website values and are labeled external, not raw on-chain receipts. No keys were used; no tx signed or broadcast.

## 11. Evidence index

- `evidence/live_state_header.json` — fresh pin 142284175, code lengths/hashes, invCount=2529, market balance, gas price.
- `evidence/airnfts_live_listings.json` — all 2,529 listings decoded, statuses, 81 fillable cancelled, 47 stale pairs, collection floors, owner/approval checks.
- `evidence/raw_rpc_reads.json` — raw JSON-RPC calls/responses (block, code, inventories 63/816, ownerOf, approval, gas, Aave/Balancer checks).
- `evidence/recent_logs_check.json` — raw `eth_getLogs` over last 5,000 blocks for NFT and market: 0 results.
- `evidence/airnfts_siblings_onchain.json` — Ethereum/Polygon/BSC v1 codehashes and inventory counts; Fantom UNVERIFIED.
- `evidence/live_econ_and_lenders.json` — BNB price, pin, Aave V3 BSC Pool 5 bps/124,925.96 WBNB, Balancer V2 vault 0%/0.000435 WBNB.
- `evidence/bridge_quotes.json` — Relay live quote responses ETH→BSC and BSC→ETH.
- `evidence/market_exit_observations.json` — external NFTScan floor/sales and URLs; labeled external.
- `evidence/fork_airnfts_fresh.log` — Foundry fork test at block 142284175, 2/2 PASS.
- `evidence/broadcast_dryrun.log` — `run.sh` dry-run preflight output (no tx).
- `evidence/calculations.json`, `evidence/calculations.md` — all arithmetic and assumptions.
- UNVERIFIED: Fantom V2 inventory/exit (RPC unavailable); no evidence of any real bid above 0.0001 BNB in the legacy collection; external website read is not an on-chain receipt.
