# EX-411 — Robin (RobinLand) — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T05:29:23Z / Robinhood Chain block **149,578,176** (hash `0x52344ae24e8be51592664b2e0d4794398ad232b52f0687ee2af6dcc0a2ae335a`)
**Dossier:** `extractables/executable_now/EX-411-robin-land-spot-oracle.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and live: `RobinLand.buy()` prices ERC-721 plots by converting USD cents → ETH via Chainlink and ETH → ROBIN using the **manipulable Uniswap v4 ETH/ROBIN spot** (`RobinQuote.weiToRobin` / `StateView.getSlot0`) with no TWAP or deviation bound. A fresh-pin fork at block **149,578,176** reproduces the 5 ETH attack: 20 plots are bought for net **0.3613264798643478 ETH ($567.94)**, whose protocol list value is **$6,390** (oracle value 4.059501411482669049 ETH at $1,574.08) — a **list-price discount of $5,821.24**.

**That discount is not cash.** The plots are ERC-721 tokens with **zero observed secondary transfers** (24 mints, 24 `PlotBought` events, **0 non-mint transfers** across the entire deployed history to block 149,578,176), no DEX/market bids found, and no protocol buyback/redemption. The only on-chain cash stream (RobinForest Seeds/ETH) for existing plots **ended before the pin** and is owed to existing plots; new plots start at weight 0 and only earn from a new stream funded 50% by the attacker's own purchase payment. Even with **100% capture** of that new stream, the entire 45.022M ROBIN deposit is worth only **$155.89** at the post-attack pool price vs **$567.94** acquisition cost; a realistic 20-plot farming attempt with cheapest names yields ≈$36.52 over 90 days while costing ≈$99.86 in name registrations. Uniswap v4 PoolManager flash accounting can borrow the gross 5 ETH (fee 0) but a fork test proves zero own capital reverts and **0.361326 ETH net cost** must be posted — still >$500 and unrecoverable. **Realizable profit now = $0; NO-GO**, confidence MEDIUM because the off-chain OpenSea bid book could not be queried (API key rejected/blocked) even though on-chain volume is provably zero.

## 1. Dossier re-derivation against live state

**Deployed code and live state at fresh pin 149,578,176** (raw calls `evidence/raw_reads_robin.json`, header `evidence/pin_block.json`, source at repo commit `aadbe38b8718a5a035bd1b9def3e8d9692c2136c` saved in `evidence/source/`):

- `RobinLand` `0xC492196998a04F716Fad2427cfCb58DD798f7385`: 15,995 B, codehash **`0x8229435f321e93306060018160dc71243f167a26e01d31794bf9748f866600f9`** (matches dossier). `robin=0x6278…cad1`, `feed=0x78F3…d3A9`, `stateView=0x0284…55F2`, `poolId=0xeacaf4b5c3744dd99cf3dcde50051e0b7f9b3d3489cdf1dab9c347949808f34d`, `forest=0x6101…b9EC`, `treasury/owner=Safe 0xD0d8…0a71`, `opensAt=1789014118`, `burnBps=5000`, `stepBps=200`, `reservedCount=0`.
- `RobinForest` `0x61011787860C7d06bBDb82F48261c2dcB28bb9EC`: 15,657 B, codehash **`0x1961a5104a0c2760de6b38c5b63dcd49f06f0cee85fd1c9c88367a3d3035ddac`** (matches dossier). `totalWeight=173500`, `robin.balanceOf(Forest)=66,358,145.698141025311614767`, ETH balance `0.01428970104206128`.
- `ROBIN` `0x627869916E7a9DB463679cAb838A614D8F09cad1`: 3,248 B, codehash `0xa888deb78c106c13e02b64235089532348bfd6a2c732bd92662263a846034423`; 1B total supply. PoolManager `0x8366a39CC670B4001A1121B8F6A443A643e40951`: 24,009 B, codehash `0xbd3881180b547f5fe817545743cfb4343e96b1bc6640dcd70c106b0066e95626`; ETH balance **17,776.94333826677**.
- Land regions at pin: released `[150,60,30,10]`, sold `[16,1,2,5]`, current prices `[6600,10200,20800,55000]` cents; **24 plots sold, 226 remaining purchase capacity**. `quote(482)=202,438,717,109,954,679,094,540,097` ROBIN ($550, 55,000 cents). ETH/USD feed `157,408,493,120` ($1,574.0849312), updatedAt `1798608148`, age 415 s (< 36 h maxFeedAge; valid). ETH market price $1,571.83.

**Bug path in deployed code** (`RobinLand.sol`, `RobinQuote.sol`):
```solidity
// RobinLand.quote(plotId)
usdCents = priceCents(regionOf(plotId));
(robinAmount,) = RobinQuote.usdCentsToRobin(usdCents, feed, maxFeedAge, stateView, poolId);
// RobinQuote.weiToRobin
(uint160 sqrtPriceX96,,,) = stateView.getSlot0(poolId);
uint256 q = Math.mulDiv(weiAmount, sqrtPriceX96, 1 << 96);
return Math.mulDiv(q, sqrtPriceX96, 1 << 96);   // spot only, no TWAP/deviation bound
// RobinLand.buy: robin.safeTransferFrom(msg.sender, address(this), price) where price = quote(plotId)
```
A same-transaction Uniswap v4 ETH→ROBIN swap pushes ROBIN's spot price up before `buy()`, reducing the ROBIN pulled per plot; the attacker unwinds remaining ROBIN back to ETH. No role/allowlist/pause on `buy`; `release`, `setPrices`, `rescue` correctly revert for non-owner (fork test PASS).

**Fresh fork proof** (`evidence/fork/fork_test.log`, 7/7 PASS at pin 149,578,176):
- `test_poc_5eth_20plots_fresh`: 5 ETH in, 4.6386735201356522 ETH out → **net cost 0.3613264798643478 ETH**; 20 plots (5 Aurora + 15 Highland), total cents 639,000; oracle plot value **4.059501411482669049 ETH**; list discount **3.698174931618321249 ETH = $5,821.24** at feed $1,574.0849. Post-attack quote(482) = 158,843,282,425,536,627,505,949,735 ROBIN (ROBIN price rises 1.274×).
- `test_poc_2eth_5plots_fresh`: net cost 0.41548740513668758 ETH ($653.0), oracle value 1.810575746905415773 ETH, discount 1.395088341768728195 ETH ($2,196.2).
- `test_poc_2eth_20plots_fresh`: net cost 1.220944485594419627 ETH, oracle value 4.059501411482669049 ETH (insufficient capital efficiency).
- `test_control_unmanipulated_quote`: quote 482 = 202,438,717,109,954,679,094,540,097 ROBIN for 55,000 cents; feed answer 157,408,493,120, updatedAt 1798608148.
- `test_negative_admin_surface_reverts`: non-owner release/setPrices/rescue all revert.
- Flash tests: `test_flashBorrow_v4_reverts_with_zero_own_capital` PASS (zero capital reverts); `test_flashBorrow_v4_works_but_requires_net_cost_capital` PASS — gross v4 `take` of 5 ETH + own 0.5 ETH → net own ETH consumed **0.3613264798643478 ETH**, exactly matching non-flash net cost.

**Dossier vs live difference table**

| Dossier claim | Fresh live observation (block 149,578,176) | Difference |
|---|---|---|
| Pin 149,350,000; ts 1798580202; feed $1,538.5203 @1798578558 | Pin 149,578,176; ts 1798608563 (2026-12-30T05:29:23Z); feed $1,574.0849312 @1798608148 (age 415 s) | +228,176 blocks; ETH price +2.31%; state unchanged otherwise |
| `quote(482)=207,118,316,088,694,852,704,944,724` | `quote(482)=202,438,717,109,954,679,094,540,097` | −2.26% due pool/price drift; still 55,000 cents |
| regions/sold/opensAt/poolId/codehashes | Identical (Land/Forest/ROBIN hashes match dossier) | none |
| Forest 66,358,145.698141025311614767 ROBIN + 0.01428970104206128 ETH; totalWeight 173,500 | Identical; streams ended: seeds periodFinish 1796836198, ethSeeds 1790356555; sum earned by 24 existing plots = 66,358,142.4084 ROBIN + 0.0142897010388 ETH | Old accrual already owed to existing plots; new plots cannot claim it |
| \(test_poc_5eth_20plots\) net cost 0.366188 ETH; oracle value 4.153341 ETH; discount $5,826.61 | net cost **0.361326 ETH**; oracle value **4.059501 ETH**; discount **$5,821.24** | Cost −1.33%, oracle value −2.26% (ETH price +2.31%); roughly same USD notional |
| "net USD after gas ≈ $5,826.41" / "executable_now" / "flash-fundable" | **Realizable cash $0.** 24 mints/24 Transfer/0 non-mint transfers; no bids/DEX/buyback; Forest stream cannot repay (max deposit value $155.89 < cost $567.94); v4 flash gross works but net 0.3613 ETH ($567.94) > $500 is still required | Dossier counted list-price mark as profit; no observable exit |
| "2–5 ETH capital" / "flash-funded" | Without flash 5 ETH = $7,859; with v4 flash own net 0.361326 ETH = **$567.94 > $500**; zero-capital flash reverts | Minimum capital for 20-plot attack exceeds $500 |
| Dossier projected "repeatable/scale" | Plot purchases permanently remove ROBIN from pool (burn 50%, Forest 50%); net ETH cost is sunk; only 226 purchase capacity remain; no resale exit | Not loopable profitably; drift makes later rounds costlier |

Bug still present? Yes — code live at fresh pin, quote uses spot, feed fresh, plots available; fork 7/7 PASS. But economically unrealizable.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum → Robinhood Chain (ETH is native gas token):** live LI.FI quote (LayerSwap, saved `evidence/bridge_quotes.json`): 0.5 ETH → 0.49872958 ETH, 2 ETH → 1.99491972 ETH, 5 ETH → 4.98730003 ETH (loss ≈0.254% = 0.25% LI.FI fee + LayerSwap fee; L1 send gas ≈$0.09–0.11; ~11 s). Source tx to LI.FI Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` on Ethereum; destination LayerSwap contract on Robinhood Chain `0xB477751B76CF82d00a686A1232f5fCD772414Af3`. **Fallback:** canonical Arbitrum bridge for Robinhood Chain — Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` on Ethereum calls `depositEth(address)` (selector `0x439370b1`), ~10 min deposit (L1 gas only; failed L2 leg retryable within 7 days); Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, L2 Gateway Router `0x1E324B9316138CA9a73F960213621AD1aaf01B89` (docs `https://docs.robinhood.com/chain/bridging`). Other documented routes: Relay, Across, Stargate OFT, Chainlink CCIP.
- **Robinhood Chain → Ethereum:** LI.FI LayerSwap: 1 ETH → 0.99722834 ETH (≈0.277%, ~21 s; destination Ethereum, source contract `0xB477751B76CF82d00a686A1232f5fCD772414Af3`, gas $0.0155); 4.6338 ETH → 4.62104624 ETH (≈0.276%). Fallback: canonical L2→L1 withdrawal (~**7-day challenge** then claim on Ethereum through Outbox; needs L1 gas) or Relay/Across. No profit exists to repatriate in this NO-GO; if attack executed, the net cost 0.3613 ETH is already on-chain (ETH gas token is the same asset as treasury, no bridge needed for the loss/plots).
- **Gas-token acquisition:** ETH on Robinhood Chain is the gas token; bridge output is native ETH, so no separate gas purchase. Bridging 0.5 ETH costs ~$0.0013 + L1 gas ~$0.1; exact quote saved. Net funding cost if executed: ~0.254% in + ~0.28% out (~$2–$20 for 0.5–5 ETH) — negligible vs the negative/null EV, but a real cost on any hypothetical brute-force exit.

## 3. Private mempool / front-running

There is **no documented Flashbots Protect / MEV Blocker / bloXroute private relay** for Robinhood Chain (chain 4663). It is an Arbitrum Orbit L2 with a single sequencer (block miner `0xa4b000000000000000000073657175656e636572` = ASCII `"sequencer"`), whose official RPC is `https://rpc.mainnet.chain.robinhood.com`; no public P2P mempool exists. Mitigation if this were viable: submit the single atomic `unlock` transaction directly to the sequencer RPC or your own/dedicated node via `PRIVATE_RPC_URL`, randomize timing, keep calldata tiny; sequencer still sees and can reorder/censor. Copycat analysis: a searcher seeing the pending `unlock` call can copy it (the attack is permissionless and deterministic given pool state) and push the price first, reducing or eliminating the original attacker's discount — but there is no cash exit for copycat either; risk is mainly wasted gas/net cost. Because the only value is illiquid plot list price, MEV theft has no cash payoff. **No private-mempool claim is needed for the NO-GO.**

## 4. Flashloan feasibility

Hypotheses tested with live balances/interface and fresh fork:

1. **Atomic flashloan of required asset (ETH):** Uniswap v4 `PoolManager` `0x8366a39CC670B4001A1121B8F6A443A643e40951` holds **17,776.94333826677 ETH** at pin. Uniswap v4 flash accounting (`unlock` → `take(currency0, attacker, 5 ETH)` → swaps/buys → `settle`) fee 0; **fork-proven** (`test_flashBorrow_v4_works_but_requires_net_cost_capital` PASS). Gross borrowing of 5 ETH works only if the attacker supplies **0.3613264798643478 ETH** of own capital to cover the net pool ETH gain (`owed = 2*5 − 4.6386735201356522 = 5.3613264798643478 ETH`; the 5 ETH borrowed covers 5 ETH, leaving 0.3613264798643478 ETH shortfall). With zero own capital `test_flashBorrow_v4_reverts_with_zero_own_capital` PASS (unlock reverts). Even when it succeeds, the output is **20 illiquid ERC-721 plots**, no same-tx cash repayment, and no next-tx buyer; atomic profit impossible.
2. **Acquisition-only flashloan:** borrow the 0.3613 ETH net cost and repay from same-tx plot proceeds — impossible because there is no plot buyer/DEX/redemption in the transaction (or at all observed). No atomic exit; realizable value $0.
3. **LP/receipt/PT token flashloan:** not applicable — ETH/ROBIN liquidity is a Uniswap v4 pool whose LP positions are ERC-721 NFTs / v4 position state, not a fungible receipt token; no PT/YT/receipt token exists. ROBIN itself is flash-borrowable via v4, but selling borrowed ROBIN pushes its price down (opposite direction) and must be repaid; no path.
4. **Flashloan + collateralized loop:** no lending venue found on chain 4663: Aave V3 Pool, Morpho Blue, Compound Comet, Uniswap V2 factory have 0 code at canonical addresses; `0xBA1222…F2C8` (canonical Balancer Vault address) and `0x1F9843…F984` (Uniswap V3 factory address) hold unrelated 2,109-byte code (calls revert; not the real protocols; no ETH/ROBIN balances). No market accepts plots as collateral. Even if a lender existed, net cost $567.94 > $500 and stream yield < cost.
5. **Cross-chain / non-atomic substitute:** bridge ETH via LI.FI/LayerSwap or canonical bridge (quotes in §2); non-atomic own capital 5 ETH ($7,859) or 0.3613 ETH net with v4 flash ($567.94), both > $500 budget for 20 plots; smaller plot counts may fit $500 but still produce only illiquid NFTs and negative Forest economics.
6. **Final determination:** **feasible for gross flash accounting only** (Uniswap v4 PoolManager, asset ETH, amount 5 ETH, fee 0, repayment 5.3613264798643478 ETH including 0.3613264798643478 ETH own net cost, fork-proven) — but **atomic extraction is impossible** (no exit) and the 0.3613 ETH net capital still costs $567.94 > $500 with no recovery. Recorded `flashloan_feasible=true` only for the gross leg; fee $0; full-path profit impossible.

## 5. Minimum capital and loopability

- **All-in minimum capital:** for the 20-plot dossier strategy, 5 ETH gross = **$7,859.16** without flash; with v4 PoolManager flash accounting the minimum own capital is the unavoidable net settlement **0.3613264798643478 ETH = $567.94**, plus gas ~$0.21 (6,695,349 gas × 20,030,000 wei = 0.000134 ETH; L1 data fee small) → **≈$568.15 > $500** (shortfall ≈$68 for the 20-plot route). Smaller plot counts (e.g., 1 plot) could fit <$500 capital, but there is no observable exit and Forest reward economics are worse (fixed name/gas costs dominate).
- **Fits $500?** No for the 20-plot route ($568 > $500; shortfall ~$68). Cannot rely on flashloan to fix the shortfall: the net ETH cost must be posted by the attacker.
- **Loopability:** not loopable. After buying, plots are owned; the only potential stream requires registering at least one `.robin` name per plot; cheapest 5+ letter names cost **$5/yr = 0.0031764487684944 ETH each** (live `rentPrice`) → 20 names cost **$99.86**. The Forest seeds stream for 45.022M ROBIN deposited by the purchase pays over 90 days pro-rata to total weight; existing `totalWeight=173,500`; 20 plots (5 Aurora×2000 + 15 Highland×1500 = 32,500 weight sapling, 65,000 grown after 30 days) have time-weighted share ≈ **23.43%** over 90 days, yielding ≈ **10.54M ROBIN ≈ $36.52** at post-attack price — less than the $99.86 names and far below the $567.94 cost. Even 100% capture of the entire deposit is worth **$155.89** < cost. No cumulative path ever reaches break-even, let alone +$5; break-even would require ~3.6× deposit value growth with 100% share (impossible with existing 173.5k weight) or >15× realistic share. ETH stream is ended (periodFinish 1790356555) and not restarted by plot purchases; old 66.36M ROBIN/0.0143 ETH accrual belongs to existing perched plots, not new plots.

## 6. Maximum profit and siblings

- **Realizable profit now:** **$0** (max $0) — no observable buyer, DEX, bid, protocol buyback, or redemption for the ERC-721 plots; list/oracle mark is not cash. **Theoretical non-cash list discount:** 3.698174931618321249 ETH = **$5,821.24** at feed $1,574.08 on 20 plots (fresh pin), but this is protocol list-value of 20 illiquid NFTs, not realizable. Full Forest stream upper bound **$155.89** (100% share) and realistic 90-day share **$36.52** minus names $99.86; net execution EV ≈ **−$568** (plus gas) or ≈−$632 if farming names.
- **Sibling table** (`evidence/siblings_overlap.json`):

| Target | Chain | Address | Liquidity / state | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| `RobinLand` | Robinhood 4663 | `0xC492196998a04F716Fad2427cfCb58DD798f7385` | 15,995 B; 24 sold/226 cap; pool quote 202.44M ROBIN/$550 | $0 realizable (list discount not cash) | **Primary**; NO-GO | raw_reads; fork PASS |
| `RobinForest.water` | Robinhood 4663 | `0x61011787860C7d06bBDb82F48261c2dcB28bb9EC` | 15,657 B; streams ended; totalWeight 173,500; 66.36M ROBIN/0.01429 ETH owed to existing plots | $0 (burns ROBIN for growth; same quote bug) | Same root cause, not separately extractable | raw_reads; source |
| `RobinRegistrarControllerV2` | Robinhood 4663 | `0x11F41e936dcE2FE7df7Db79bc8A88aB316fa2171` | 19,593 B; `rentPrice` long $5/4-letter $25/3-letter $100; uses `_spotRobin` | $0 (name purchases, no secondary bids) | Related spot-oracle exposure; not a cash path | raw_reads |
| Old ROBIN `0x4f3b…ac7c` | Robinhood 4663 | `0x4f3b422051a7d183a017898179961c9e9d50ac7c` | legacy pre-relaunch token | $0 | Not used by Land/Forest | dossier lineage |
| Other chains | — | — | repo deployments only robinhood; docs single-chain | — | No cross-chain siblings | contracts/deployments |
| Overlap check | all 416 pocs / EX reports | — | no other dossier/report targets `0xC492…`, `0x6101…`, `0x6278…`; EX-109 RobinFun / EX-200 RobinIndex / EX-375 RobinFlow unrelated | — | No duplicate | pocs/INDEX.csv; reports grep |

- **What caps total:** plot exit demand (none observed), protocol list prices ($6,390 for 20 plots; 226 plots max remaining capacity, total remaining list ≈$37.4k if all bought), shallow ETH/ROBIN v4 pool (PM holds 17.78k ETH across all pools; 5 ETH trade moves quote ~26%), and Forest stream pool value ($156 max for attacker's own deposit). No cap can be converted to cash.

## 7. Timing, locks and maturity

- **Gate:** none needed to acquire plots (`opensAt=1789014118` already passed; `buy` permissionless; feed age 415 s < 36 h). The only time element is optional Forest farming: growth accrues 1 point/s while perched, 30 days to `grown` (doubles weight) or watering burns $2-equivalent ROBIN per 5 days. Not a profitable maturity; no time gate makes this GO.
- **Locks >24 h:** none for acquisition; Forest stream runs 90 days after deposit (new stream starts at purchase because `notifyReward` is called; periodFinish reset to now+90d) and ETH stream stays ended unless ETH name revenue arrives. Growth 30 days if farming. **No useful maturity date**; cumulative net never reaches $5 (negative from day 1 and at all horizons).
- **Dated calendar if one insisted (not recommended):** T0 2026-12-30T05:30Z — bridge 5 ETH → Robinhood (~11 s, fee 0.25%); same tx/shortly after: attack buys 20 plots, net 0.3613 ETH sunk; T0+30d (2027-01-29) trees grown if names purchased and perched; T0+90d (2027-03-30) Seeds stream ends, cumulative yield ≈$36 vs $668 spent; no cash exit at any date. What would flip verdict: observable plot buyer/bids at ≥~$568 for 20 plots (≥8.9% of $6,390 list), a protocol buyback, or third-party plot sales funding the Forest stream enough to exceed cost.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Market: no observable plot exit / floor $0 | **H** | **H** | Do not execute; on-chain proof 0 non-mint transfers, no bids/DEX/buyback; only Forest yield exists and is far below cost | Decisive; NO-GO |
| Smart contract: admin Safe changes prices/opensAt/forest/quote dependencies | L | H | Codehashes/owner/feed checked at pin; Safe `0xD0d8…`; no pause; monitor before any action | Low but owner can set prices/opensAt (affects list value only) |
| Smart contract: oracle feed stale/negative or pool state changes | L | M | `maxFeedAge=36h`, feed checks in quote; preflight validates answer>0, age, quote cents=55000; fork-tested | Low |
| Execution: gas/L1 data fee, RPC/rate limits (drpc 429 observed), contract deploy/revert | M | L | Preflight code hashes/balances; dry-run; fee budget <$0.5; use official RPC or PON; not material to NO-GO | Low |
| MEV/front-running: copycat copies atomic tx, sequencer reorders, no private relay | M | M | Single atomic tx; direct sequencer RPC/own node via PRIVATE_RPC_URL; randomized timing; no value to steal in cash terms | Low economic impact |
| Market: ROBIN price / shallow pool impact | M | M | Fork-optimized size; post-attack price logged; list discount not cash; pool moves ~26% on 5 ETH | Discount not realizable |
| Bridge: LI.FI/LayerSwap failure or canonical 7-day withdrawal | L | M | Live quotes 0.254–0.277%; canonical Arbitrum bridge fallback (10 min in / 7 day out) documented; rely on intents for speed | Bridge fees/7-day risk if canonical |
| Counterparty: Robinhood Chain sequencer centralization / log indexer/API unavailable | M | M | No private relay; docs/RPC are public; off-chain indexer api.dotrobin.xyz DNS dead at check; read chain directly | Medium |
| Token behavior: ROBIN fixed 1B, burns, no external demand; plots ERC-721 illiquid | H | H | Do not value plot at list; Forest math proves stream value $156 max vs $568 cost | Decisive |
| Regulatory/legal: NFT sale/yield could be securities/gambling in some jurisdictions | L | M | Permissionless on-chain protocol; small size; evaluate jurisdiction | Low–medium |

**Worst-case loss:** if executed as 20-plot attack: **0.361326 ETH ($567.94)** sunk + gas ~$0.21 + bridge round trip ~$0.3–$20 depending route ≈ **$568–$588**; if also registering 20 cheapest names ($99.86) and farming 90 days, **≈$668–$688** with zero cash recovery. If abandoning after bridging before attack: bridge round-trip spread/fees ~$0.01–$0.1 on 0.5 ETH + L1 gas ~$0.2.

## 9. Execution package

Files in `broadcast/`: `README.md` (NO-GO warning, commands, addresses, bridges, abort conditions, private-mempool note, rollback), `run.sh` (dry-run default at pin 149,578,176; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `ACKNOWLEDGE_NEGATIVE_EV=YES` + `PRIVATE_KEY` + signer ≥5.001 ETH), `submit.sh` (guarded entry submitter), `unsigned_txs.json` (deploy generic `RobinLandBuyer` bytecode, `attack(20)` with 5 ETH, optional `sweepEth`), `script/RobinLandOps.s.sol` (Foundry script with `RobinLandBuyer` and fork simulation), `foundry.toml`.

Dry-run command: `cd broadcast && RPC_URL="https://robinhood.drpc.org" ./run.sh`. Output (executed): `sim_pin_block 149578176`, `sim_net_eth_cost_wei 361326479864347800`, `sim_plots_bought 20`, `sim_quote_482_before 202438717109954679094540097`, `sim_quote_482_after 158843282425536627505949735`, `mode DRY_RUN_FORK_SIMULATION_ONLY_NO_BROADCAST_NO_GO`. Preflight enforces chain 4663, Land/Forest/PM codehashes, 36 h feed freshness, `quote(482).usdCents==55000`. Fork evidence: `evidence/fork/fork_test.log` (7/7 PASS incl. v4 flash tests). **Do not broadcast**: package exists for auditability only; broadcast path requires double acknowledgement and still loses ~$568 for illiquid NFTs.

**Rollback/exit plan:** no on-chain rollback. Do not execute. If executed anyway: `sweepEth(owner)` in `RobinLandBuyer` recovers the ~4.6387 ETH unwound portion; the net 0.3613 ETH is sunk. `rescuePlots(to)` transfers the 20 plots to your EOA; they have zero observable cash exit and Forest yield far below cost. Worst-case sunk cost = 0.3613 ETH + gas + any names/water spent.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blocker: **no observable exit / realizable value $0**. Across the entire contract history (deployment block 58,682,722 → pin 149,578,176, 90.9M blocks) there are exactly 24 `PlotBought` mints and 24 `Transfer` events with **0 non-mint transfers**; there is no DEX pair, no protocol buyback/redemption function, and public web search / OpenSea API could not find a plot collection/orderbook (API key rejected; off-chain bid book UNVERIFIED, hence MEDIUM confidence). The dossier's $5,826 "profit" is a list-price/oracle mark on illiquid ERC-721 plots; per the campaign standard it is $0 realizable cash. Secondary economics confirm: even if one farms the Forest stream funded by the same purchase, the entire 45.022M ROBIN deposit is worth at most **$155.89** at post-attack price vs **$567.94** cost (actual 90-day share ≈$36.52 vs $99.86 names). Flashloan: v4 PoolManager gross 5 ETH borrow is fork-feasible at fee 0, but requires 0.361326 ETH ($567.94 > $500) own net capital and has no atomic exit; zero-capital flash reverts. No lender/loop exists. **What would change the verdict:** verified secondary-market bids or DEX/lending exit for these plots at ≥≈$568 for the 20-plot set (≥8.9% of $6,390 list) with real buyer depth, or a protocol buyback/redemption, or enough third-party plot-sale volume paying the Forest stream to exceed acquisition cost. **Residual caveats for parent:** off-chain OpenSea/bid book unverified; source verified via repo commit + runtime hash rather than fresh compile; plots could have undeclared OTC value but no evidence exists.

## 11. Evidence index

- `evidence/pin_block.json` — Robinhood Chain 4663, pin 149,578,176, hash `0x52344ae2…e335a`, timestamp 1798608563 (2026-12-30T05:29:23Z), gasPrice 20,030,000 wei.
- `evidence/raw_reads_robin.json` — 75 raw eth_call/code/balance reads at pin (Land/Forest/ROBIN/PoolManager/StateView/Feed/Controller), 24 sold plot states (sum earned 66,358,142.4084 ROBIN + 0.0142897010 ETH owed), lender canonical-address code checks (all 0 / unrelated 2,109-byte stubs), PM ETH balance 17,776.94333826677.
- `evidence/land_logs.json` — full Land `PlotBought` + `Transfer` logs block 58,682,722 → 149,578,176: 24 mints, 0 non-mint transfers; sold ids and first/last buy blocks 59,114,981–59,570,718.
- `evidence/exit_liquidity.json` — exit analysis, stream end timestamps, old accrual, OpenSea unverified note.
- `evidence/reward_model.json` — fresh-pin economics, deposit value at post-attack price $155.89, realistic 90-day farming yield $36.52, name cost $99.86, break-even analysis.
- `evidence/economics.json` — scenarios (5 ETH/20 plots, 2 ETH/5, 2 ETH/20), realizable $0, min capital $567.94, flash fork results, gas.
- `evidence/bridge_quotes.json` — raw LI.FI/LayerSwap quotes ETH↔Robinhood (0.5/2/5 ETH in; 1/4.6338 ETH out) + canonical Arbitrum bridge contracts/docs.
- `evidence/live_prices.json` — ETH market $1,571.83 and feed $1,574.0849312 at pin.
- `evidence/siblings_overlap.json` — sibling table (Forest.water, ControllerV2, old ROBIN, other chains) and overlap check.
- `evidence/source/RobinLand.sol`, `RobinQuote.sol`, `RobinForest.sol`, `IRobinForest.sol`, `evidence/source_verification.json` — repo commit `aadbe38b…`, sha256 hashes, deployed codehashes.
- `evidence/fork/RobinExploitFresh.t.sol`, `evidence/fork/foundry.toml`, `evidence/fork/fork_test.log` — fresh-pin 7/7 PASS incl. PoC scenarios, admin negative control, v4 flash zero-capital revert and funded net-cost proof.
- `evidence/UNVERIFIED`: OpenSea orderbook/bids (API returned HTTP 401 UNAUTHORIZED with local key; site blocked; public web search found no collection for contract 0xC492…); off-chain OTC plot market cannot be ruled out, but no on-chain transfer/volume exists and protocol has no buyback.
