# EX-319 UNVERIFIED items and blockers

1. **Exact cross-chain quote at ~$7 size** (Symbiosis / STON.fi Omniston / Layerswap /
   Stargate) was not fetched (API rate-limited/not exposed in this pass). Live Binance
   network fees/minima are verified (`bridge_fees_binance.json`). This is not a blocker:
   on-chain net is $0.0449, below $5 even with zero bridge cost, and round-trip fixed costs
   (0.30 USDT TON withdraw + 0.00015 ETH withdraw ≈ $0.53 before swap/gas) make ETH-treasury
   net negative.
2. **Full chain-wide code-hash scan for any additional Master instances** was not re-run from
   scratch. The dossier's 27 Master / 25 Helper mapping was re-verified live: all 27 masters
   read active at fresh pin with the same code hash `xBf368...`, all 25 helpers read with code
   hash `Xg1bx...`; no new instance was observed in the mapped set. If an unmapped open Master
   existed it would add at most ~0.13 TON ($0.09) each; not enough to reach $5 absent a liquid
   NFT buyer.
3. **NFT exit liquidity**: no active on-chain sale/order/bid for `satoshifriends88.ton` at
   fresh state; an off-market private buyer is unobservable and excluded. Historical Feb-2025
   auction purchase ~2.7 TON is cited only as context, not a live exit; even at that old price
   total <$5.
4. **Deployed code vs repo HEAD**: the GitHub repo HEAD wrappers (`Master.ts`) include a
   newer helper storage field/random tail and do not exactly match deployed storage; the
   deployed Master/Helper BOC hashes were independently verified against on-chain code
   (`xBf368...` / `Xg1bx...`) and the local sandbox test uses the exact deployed BOC code
   (`ooia_deployed_codes.ts`) with the live storage layout decoded from the victim account.
   Source logic (helper.fc `recv_external`, master.fc `make_offer`/`give_away_nft`) matches the
   reproduced behavior; exact deployed BOC execution is the primary proof.
5. **TON network stability / validator censorship** at execution time is not pre-verified;
   routine TON liveness risk.
