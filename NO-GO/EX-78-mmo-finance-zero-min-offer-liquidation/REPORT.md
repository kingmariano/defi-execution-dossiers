# EX-78 — MMO Finance stale-accrual + zero-min-offer liquidation — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:23:35Z / Ethereum block **26,682,625** (live head 26,682,712 at 01:41:12Z)
**Dossier:** `extractables/conditional/EX-78-mmo-finance-zero-min-offer-liquidation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The Solidity bug path is real and still live at block **26,682,625**: Glasses mEther `accrualBlockNumber = 16,204,860` (2022), debt **0.515659660501559961 ETH** at oracle 1.0 ETH / CF 0.8, `liquidateERC721Allowed = 3` before accrual. A permissionless `accrueInterest(ethId)` from an unprivileged caller raises debt to **1.942187753597837913 ETH**, shortfall **1.142187753597837913 ETH**, allowed → **0**. `startGracePeriod` is permissionless (10,000 blocks), legacy `TokenAuction.addOfferETH{value: 0.01 ether}(mToken)` records only bid, and after grace roll the attacker liquidates the mNFT and redeems underlying Glasses NFT #4, spending **0.01 ETH** (fork-reproduced at live pin; `evidence/fork_test.log`).
- **Why NO-GO:** the acquired asset has **zero observable exit liquidity**. The Glasses underlying is MMO's own `TestNFT` contract `0xe1A6...` (name "Glasses", symbol "GLSS", created by MMO deployer at block 14,503,692 in 2022): only **9 tokens ever minted (ids 0–8)**, **0 secondary-market sales** (14 transfer logs = 9 mints + 5 mNFT transfers), only two external holder addresses (tokens 2,3,5,6,7,8 all at `0xd757...`; tokens 0,1,4 in mNFT custody). OpenSea returns **DelistedCollection** for slug `mmo-glasses` and **DelistedItem** for token #4; CoinGecko NFT API 404; Blur 404. The oracle price **1.0 ETH** (mark-to-market and 0.8 ETH collateral value) is not realizable.
- **Expected net now = -$15.08** (realizable exit $0; bid 0.01 ETH = $14.785 at ETH $1,478.50 + ~$0.30 gas/buffer) vs the dossier's claimed +$1,459.6 (which assumed a 0.05–0.10 ETH floor). **Max realizable profit = $0** (oracle-marked +$1,463.42 is purely notional). The 0.01 ETH bid is locked ~33.3h in the auction and is worse if outbid.
- **Bug / gate not the blocker:** even ignoring exit, realization requires 10,000 blocks (~33.33h, 1.3889 days) after T0 start; maturity from pin **2026-12-23T10:43:35Z**. No shortcut on-chain. No sibling live liquidatable position: Glasses token 0/1 remain healthy after accrual (allowed=3); Sandbox token 1 is underwater on debt (0.30678→1.26865 ETH) but its borrower has extra collateral so account liquidity stays **+0.335328 ETH** (allowed=3); Milady healthy; no loop (one NFT).
- **Decisive blocker:** non-realizable NFT / no path to repatriate value → **NO-GO `no_go`**. What flips: a verifiable live exit (active bid/listing/sale or collateral venue) above ~0.02 ETH net of costs.

## 1. Dossier re-derivation against live state

**Protocol / chain / addresses (verified live at block 26,682,625; proxy + dossier-listed implementation hashes identical at dossier pin 26,681,460 and live pin):**

| Role | Address | Live verification |
|---|---|---|
| Glasses Mtroller | `0xB960a46A104bA43d20007a2A63C327F58AFbCa40` | code size 2,925; codehash `0x726e258e42bd1c71e31cd392bf433f631706cbab37b50dd24846d8923a5b4ab5`; oracle `0x3bfD3dC23d7764F969D4dB3230a5cC03666bB519`; closeFactor 0.2e18; liqIncentive 1.1e18 |
| Glasses mEther proxy | `0xDdf26F3529CA4dC30f484b4F9d3A7ce0b7BD1562` | code size 2,925; codehash `0x562d7d5882bacd83a927bf6dd025df9c9e15271f716902c4ed56ce828424b896`; impl `0xADED364eC6432B20c46a3C8aaa63f4cb01202e39` codehash `0xde961a41...56e33c` (unchanged) |
| Glasses mNFT proxy | `0x628edd22D7064f8983674cc10b667288E4a3C968` | code size 2,925; codehash `0x46ce55959f3f4efafaffa1520db0cf571e3e3bd97bf9b873b6bbe69b1dc9a526`; impl `0x3ca04c78aE5259b1C2D4C189F178Ed2882d73E33` codehash `0x6d9f5927...f3011b` (old unverified impl; decompiled source in evidence) |
| Glasses TokenAuction (old impl, proxy) | `0xEAAd05Ad0D315f4c9D01D523Ded8bc5a84117396` | code size 7,553; codehash `0x69bd2e36...8de424`; ETH balance 0.1 ETH (100,000,000,000,000,000 wei; attribution not investigated/not counted) |
| Underlying Glasses NFT (`name()` Glasses, `symbol()` GLSS; Etherscan **TestNFT**) | `0xe1A6c315Ea52cC5A80AC312096fEAf490E80a410` | code size 7,169; codehash `0x28cd42e2dc53aee6399e436c925df240998ffa5fd3b011498d8ee7c7a7c3dcba`; 9 minted tokens 0–8; token #4 owner = mNFT custody before, attacker after redeem |
| mNFT token ID / underlying ID | `0x2000000000000000003628EDd22D7064F8983674cc10b667288e4a3c968` / tokenId **4** | `underlyingIDs(mToken)=4`; `ownerOf(mToken)=0x8d4814...` (borrower) before |
| Borrower / collateral owner | `0x8d481496C355f5D4318618A8365aB1D51D440a2C` | debt `515659660501559961`; account liquidity `+284340339498440039`; shortfall 0; allowed=3 |
| Glasses oracle | `0x3bfD3dC23d7764F969D4dB3230a5cC03666bB519` | code size 401; `getPrice(mToken)=1e18` (1.0 ETH); CF `0.8e18` |
| Deployer / Glasses admin EOA | `0xac184d1ca1977688ee68b611fb587eeffb2124ab` / `0xc90b162011575a890c52f54b24959b552f67267e` | deployer created Glasses contracts + TestNFT + proxy admin is EOA |

**Exact bug path in deployed code (fork-reproduced at live pin, `evidence/fork_test.log`):**
1. **Permissionless stale interest:** `mEther.accrueInterest(uint240 ethId)` is callable by anyone; `accrualBlockNumber(ethId)=16,204,860` while block is 26,682,625 (10,477,765 blocks elapsed), `borrowRatePerBlock=264,027,106,808`, `borrowIndex=1,342,702,717,340,488,715`. Accrual multiplies debt by `1 + 0.000000264027106808 × 10,477,765 = 3.7664099`:
   - debt before `515,659,660,501,559,961` wei → after **`1,942,187,753,597,837,913` wei** (fork-measured);
   - `getAccountLiquidity(borrower)` before `(0, 284,340,339,498,440,039, 0)` → after shortfall **`1,142,187,753,597,837,913` wei**;
   - `liquidateERC721Allowed(mToken)` **3 → 0**.
2. **Zero-min-offer old TokenAuction:** `mEther.auctionGracePeriod()=10000`, `minimumOfferMantissa()=0`; `mNFT.lastBlockGracePeriod(mToken)=0` and `offerCount=0` at pin. `startGracePeriod(mToken)` is permissionless; first caller becomes preferred liquidator and sets `lastBlockGracePeriod = block.number + 10000` (fork: 26,682,625 + 10,000 = 26,692,625). Legacy old auction `addOfferETH(uint240)` at `0xEAAd...` accepts `0.01 ETH` from any caller (`0x93ccb45f`, decompiled in evidence; verified selector/call in fork).
3. After block > graceEnd, preferred attacker calls `liquidateToPaymentToken(mToken)` (err 0) selling the borrower's mNFT wrapper for 0.01 ETH; attacker owns mNFT; calls `redeem(mToken)` (err 0) burning wrapper and transferring underlying Glasses NFT #4 to attacker. Borrower debt remains **~1.947 ETH** bad debt (1,947,422,120,658,961,727 after one more block accrual in liquidation); attacker spent exactly `0.01 ETH` (`10,000,000,000,000,000` wei).
4. No admin/role/signature/oracle manipulation is used; only permissionless `accrueInterest`, `startGracePeriod`, legacy auction bid, `liquidateToPaymentToken`, `redeem`.

**Live raw reads (`evidence/rpc_reads_live.json`, block 26,682,625; no URL/key stored):**
```
eth_call mEther.accrualBlockNumber(ethId) @ 0x1972501 -> 0x...f7443c = 16204860
eth_call mEther.borrowBalanceStored(borrower,ethId) -> 0x...0727fdbaa931aa99 = 515659660501559961
eth_call Mtroller.getAccountLiquidity(borrower) -> (0, 284340339498440039, 0)
eth_call Mtroller.liquidateERC721Allowed(mToken) -> 3
eth_call TokenAuction.getCurrentOfferCount(mToken) -> 0 ; getMaxOffer(mToken) -> 0
eth_call mNFT.lastBlockGracePeriod(mToken) -> 0 ; ownerOf(mToken) -> 0x8d4814...
eth_call mEther.accrueInterest(ethId) [eth_call simulation] -> 0 (success)
eth_getBalance(TokenAuction) -> 100000000000000000 wei (0.1 ETH)
```
Fork test negative controls (all PASS): (a) liquidation before accrual fails and NFT stays in mNFT; (b) after accrual but before startGracePeriod liquidation fails; (c) after `startGracePeriod` but before grace expiry liquidation with bid fails; (d) without any bid, liquidation after grace fails ("No valid offer found"/caught error); (e) after graceEnd+1 with bid, liquidation + redeem succeed and attacker owns underlying #4. `test_glasses_other_borrowers_and_sandbox_sibling` verifies Glasses token0/token1 remain `allowed=3` after accrual and Sandbox remains healthy.

**Difference table — dossier vs live:**

| Dossier claim (pin 26,681,460, timestamp 1,797,888,623) | Live observation (pin 26,682,625, timestamp 1,797,902,615) | Difference |
|---|---|---|
| `accrualBlockNumber=16,204,860`, `borrowIndex=1.342702717340488715`, `borrowRatePerBlock=264,027,106,808`, debt `515,659,660,501,559,961`, liquidity `+284,340,339,498,440,039`, allowed=3, grace=0, offers=0, owner=borrower | exact same all values at live pin | state unchanged in 1,165 blocks; no accrual/grace/bid/liquidation occurred |
| post-accrual debt `1,942,029,141,028,415,220`, shortfall `1,142,029,141,028,415,220` | post-accrual debt `1,942,187,753,597,837,913`, shortfall `1,142,187,753,597,837,913` | +0.0001586 ETH due to 1,165 additional blocks of stale interest; mechanism exact |
| code hashes old Glasses impl/auction/proxies | proxies + impl hashes identical at both pins (evidence `code_hashes.json`); old mNFT/auction impl source decompiled | unchanged; no upgrade |
| Glasses oracle price 1.0 ETH; "Even if Glasses NFT market floor is only 0.05–0.10 ETH, 0.01 bid is 5–10× below floor"; net edge ≈ 0.99 ETH ≈ $1,459.6 | **No floor/market exists for contract `0xe1A6...`**: 9 minted, 0 secondary sales, 2 external holders + mNFT; OpenSea DelistedCollection/DelistedItem, CoinGecko 404, Blur 404; oracle price is a protocol setting (PriceOracleV0_2) not a sale quote | dossier's floor assumption is false/unverifiable; realizable exit = $0; oracle-marked net +$1,463.42 is notional only |
| "All 8 collections share minOffer=0 and stale accrual ... same pattern applies to any collection with a borrower undercollateralized after permissionless accrual; Glasses is proven instance" | minOffer=0/grace config verified across state snapshot; **only Glasses token3/underlying4 is underwater and liquidatable after accrual**: Glasses token0/1 remain allowed=3; Sandbox token1 debt rises 0.30678→1.26865 ETH but extra collateral keeps account liquidity **+0.335328 ETH** (allowed=3, fork-proven); Milady healthy; Pudgy/LilPudgy/Beanz/ENS/Meebits no material underwater debt | systemic claim overstates live siblings; no additional live liquidatable position found |
| requires 10,000-block grace (~33h) | 10,000 blocks × 12s = 120,000s = 33.33h = 1.3889d; maturity from pin 2026-12-23T10:43:35Z | exact; gate not yet started at pin (lastBlockGracePeriod=0) |
| 0.1 ETH already in auction contract | live 0.1 ETH confirmed; attribution/withdrawability not established; not counted as attacker profit | dossier mentions but doesn't rely; flagged UNVERIFIED |

**Still live / reachable?** Yes mechanically: permissionless accrual/grace/bid/liquidation/redeem all succeed on live fork, code unchanged, no pause/guard, no prior explorer/liquidator action (state identical to dossier). The finding is **live but not economically realizable** because the collateral asset is an illiquid/delisted MMO TestNFT with no market.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none — target is Ethereum mainnet (chain id 1), the treasury chain itself. Gas and bid are native ETH; no bridge, no bridge fee, instant, no minimum. Gas token is native ETH already available.
- **Target chain → ETH:** none needed for ETH principal; target chain = Ethereum. However the **profit asset is MMO Glasses NFT #4**, not ETH/USD, and there is **no observable exit market** (OpenSea delisted, CoinGecko 404, Blur 404, 9 minted, 0 secondary sales, tokens held only by two borrower EOAs + mNFT). Therefore there is **no path to realize/repatriate value**: the 0.01 ETH bid + gas would be converted into an NFT with no observable buyer; ETH spent is not recoverable. Holding the NFT has no verifiable USD mark. Fallback venues checked: OpenSea (DelistedCollection/DelistedItem), CoinGecko NFT (404), Blur (404); authenticated OpenSea API was 401/UNVERIFIED. MMO's own Glasses mEther market has only **0.000206 ETH cash** vs 0.729059 ETH borrows, so even re-collateralizing cannot borrow meaningful ETH (and the protocol can't lend what it doesn't have); not a viable exit.
- **Net repatriated value after all costs:** $0 exit − $14.79 bid − ~$0.30 gas = **−$15.08**. This is the decisive NO-GO blocker; a bridge route cannot fix an asset with no buyer.

## 3. Private mempool / front-running

- **Ethereum mainnet private route (mandatory):** use **Flashbots Protect** RPC `REDACTED` (set `BROADCAST_RPC_URL` default in `run.sh`; no API key) or **MEV Blocker** `https://rpc.mevblocker.io`; bundle submission via `eth_sendBundle` to `https://relay.flashbots.net`. Exact command pattern:
  `RPC_URL="<eth-read-rpc>" BROADCAST_RPC_URL="REDACTED" PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST="YES_BROADCAST_EX78" ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_EXIT_EX78" ./run.sh --broadcast --stage 1`
  (never submit stage 1/2 to a public mempool). Stage 1 is atomic inside `Ex78Executor.stage1()` (accrue + startGrace + bid in one tx); stage 2 is atomic inside `Ex78Executor.stage2()` (liquidate + redeem + transfer in one tx) and cannot be bundled with stage 1 because 10,000 blocks (~33.3h) separate them.
- **Copycat/front-run analysis:** anyone watching can call `startGracePeriod(mToken)` first after or before accrual; first caller becomes preferred liquidator and gets the 500-block preferred headstart (constants in old MERC721TokenUser: `preferredHeadstart=500`, grace=10000). If a copycat sees stage 1 in public mempool, they can front-run `startGracePeriod` or outbid the 0.01 ETH offer via `addOfferETH` (any caller can offer; highest offer wins at liquidation); your 0.01 ETH could be stuck/outbid. Private submission hides stage 1 until inclusion, but a separate searcher can still start grace after inclusion; stage 2 is not stealable if you are highest bidder/preferred liquidator, but if outbid during the ~33h window you must raise the bid (reducing already-negative net) or lose. At current state there is no profit, so copycat risk is secondary to the exit blocker.

## 4. Flashloan feasibility

Hypotheses:

| Hypothesis | Provider / asset / amount | Fee / repayment | Result |
|---|---|---|---|
| Atomic flashloan of required ETH | Aave V3 WETH / Balancer etc.; bid is native `msg.value` 0.01 ETH | 5 bps + WETH wrap/unwrap + gas; must repay from proceeds | **Unnecessary / impossible to repay from asset:** bid is $14.79 dust below $500; proceeds are an illiquid NFT worth $0 observable → no flashloan can repay. Flashloan unnecessary; state "capital is dust." |
| Acquisition-only | Flash borrow ETH/WETH to fund bid | same | Same; no profit to repay; not needed (own 0.01 ETH is trivially within budget). |
| LP/receipt/PT token flashloan | No relevant LP/receipt for this NFT; mNFT wrapper not liquid/redeemable externally; no pUSD-like receipt | N/A | Not applicable. |
| Collateralized loop | Acquire NFT → post as collateral in Glasses mEther to borrow ETH | mEther cash only 0.000206 ETH vs 0.729 borrows; max borrow dust | Not viable; cannot scale / loop; no ETH liquidity. |
| Non-atomic substitute | Own 0.01 ETH bid + gas; 10,000-block wait | no flash fee | Only route; min capital $15.08; **NO-GO due $0 exit**, not due funding. |

**Verdict:** **not feasible/useful** (`flashloan_feasible=false`); flashloan is unnecessary (capital dust) and would require repayment from an unmarketable NFT. Exact numbers: bid 0.01 ETH, gas ~$0.30, oracle-marked 1.0 ETH not realizable.

## 5. Minimum capital and loopability

- **All-in minimum:** principal bid **0.01 ETH = $14.785** (ETH $1,478.50 DefiLlama timestamp 1797902638; CoinGecko $1,480.21); gas: basefee at pin 56,874,496 wei (0.0569 gwei); stage1+stage2 estimate ~1,000,000 gas → ~0.000057 ETH (~$0.08) plus conservative buffer 0.0002 ETH (~$0.30); no bridge, no token acquisition, no flash fee; lock = bid sits in old TokenAuction for the ~33.3h grace period (cannot be reused/cancelled observed; if outbid funds at risk). **Min capital ≈ $15.08**, fits **$500** with ~$484.92 spare. Exact shortfall none (but expected loss is the whole $15.08 due zero exit).
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint: only one underwater NFT (Glasses token3/underlying4) and no market exit; after liquidation the borrower's debt stays ~1.947 ETH as bad debt, no second token becomes liquidatable (tokens 0/1 healthy); other collections no live underwater liquidatable positions (Sandbox healthy after accrual; Milady healthy). Profit per loop at current state is **−$15.08**; cumulative decays/loses; stop condition: do not execute absent an exit market > ~0.02 ETH net. No decay curve because no positive loop.

## 6. Maximum profit and siblings

- **Live-liquidity-capped optimum:** realizable exit = $0 → max net = **−$15.08** (do nothing = $0; `max_profit_usd=0`). Oracle-marked notional if 1.0 ETH were liquid: `1.0 − 0.01 − gas(~0.0002) = 0.9898 ETH = $1,463.42`; that is **not** a market price and cannot be exited. Dossier's $1,459.6 is not defensible.
- **Sibling table (all 8 MMO collections + Glasses tokens):**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| **Glasses token3 / underlying NFT #4 (target)** | Ethereum | Mtroller `0xB960...`, mEther `0xDdf2...`, mNFT `0x628e...`, auction `0xEAAd...`, NFT `0xe1A6...` | mEther cash 0.000206 ETH / borrows 0.729059 ETH; NFT oracle 1.0 ETH (collateral 0.8); observable market $0 | **$0 realizable** (oracle notional +$1,463 net) | live bug, fork-reproduced; **exit dead**; grace 33.3h | `evidence/fork_test.log`, `exit_liquidity_checks.json` |
| Glasses token0 (underlying id 0) | Ethereum | mNFT `0x628e...` token `0x2000...0001...` | borrower 0x3118 debt 0.06697 ETH; liquidity +0.733929 ETH | 0 | healthy after accrual; allowed=3 | `evidence/sibling_scan.json`, fork test |
| Glasses token1 (underlying id 1) | Ethereum | mNFT `0x628e...` token `0x2000...0002...` | borrower 0xd757 debt 0.146157 ETH; liquidity +0.653843 ETH | 0 | healthy after accrual; allowed=3 | `evidence/sibling_scan.json`, fork test |
| Sandbox token1 / LAND 53135 | Ethereum | Mtroller `0xedf0...`, mEther `0xa487...`, mNFT `0x0179...`, auction `0x4669...` | borrower `0x1c9c...` debt 0.30678→1.26865 ETH after accrual; oracle 1.2 ETH, CF 0.5 | 0 | **not liquidatable:** account liquidity remains +0.335328 ETH (extra collateral), allowed=3 | `evidence/fork_test.log`, sibling scan |
| Milady (2 active positions) | Ethereum | Mtroller `0x4eb7...`, mEther `0x9eaa...`, mNFT `0x9142...` | debts 0.61178 / 0.10500 ETH; factor 1.075 | 0 | healthy, allowed=3 | `evidence/sibling_scan.json` |
| Pudgy / LilPudgy / Beanz / ENS / Meebits | Ethereum | per `addresses/mmo-finance.json` | no active debt or dust/healthy positions (e.g., LilPudgy token2428 debt 0; Beanz token690 debt 0; ENS debt 0.0001 ETH vs 0.0004 liq) | 0 | no liquidatable positions after accrual | `evidence/sibling_scan.json` |
| Cross-chain / other MMO deployments | — | deployer 0xac184d... created 141 contracts on Ethereum only; no other chains found in dossier | — | 0 | no cross-chain siblings; duplicate check: no other EX dossier for MMO/Glasses/Sandbox | `pocs/INDEX.csv`, grep over `extractables/` |

- **What caps total:** exit liquidity ($0 observable) and single-token uniqueness; oracle price does not create a buyer. Even if a private OTC buyer paid 0.02 ETH, net after bid+gas ~$14.79 would be ~$29.57 − $15.08 = $14.49 (would flip economics only with verifiable buyer).

## 7. Timing, locks and maturity

- **Gate:** `accrueInterest(ethId)` is permissionless and immediate; `startGracePeriod(mToken)` is permissionless and immediate (first caller becomes preferred liquidator); legacy `addOfferETH` immediate. **Liquidation gate = 10,000 blocks** after `startGracePeriod` (`auctionGracePeriod=10000`); at Ethereum 12s blocks = **120,000s = 33.333h = 1.3889 days**. Maturity from pinned start block/timestamp = **2026-12-23T10:43:35Z** (block 26,692,625 = pin + 10,000). No admin/role to shorten; another caller starting grace earlier could shorten wall time only if you can still bid and liquidate, but if they are preferred they get 500-block exclusive headstart (not verified for non-preferred liquidation path; UNVERIFIED). No secondary market to sell the mNFT/mortgage early.
- **Locks >24h:** 0.01 ETH bid is locked in TokenAuction for the ~33.3h grace period; cannot reuse; if outbid/auction not cleared, timing/counterparty risk. No profit at maturity due $0 exit.

**Dated calendar:**

| Date/time (UTC) | Event |
|---|---|
| 2026-12-22T01:23:35Z | Live pin block 26,682,625; NO-GO (exit $0); T0 could deploy `Ex78Executor` + call `stage1()` (atomic accrue+startGrace+bid 0.01 ETH), setting `graceEnd = block.number + 10,000` |
| 2026-12-23T10:43:35Z | Earliest maturity (+33.33h / 10,000 blocks nominal); call `stage2()` atomically liquidate + redeem + transfer Glasses NFT #4 to owner |
| After maturity | No exit venue: OpenSea DelistedCollection/DelistedItem, CoinGecko 404, Blur 404, 0 secondary sales; hold NFT = unrealized/zero observable USD; 0.01 ETH bid lost |
| If exit market appears | Re-check floor/bid and gas; only if verifiable net > ~$5 after all costs reconsider (would still need stage 1/2 timing and fresh preflight) |

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old unverified TokenAuction/mNFT implementation, legacy auction quirks, revert in liquidate/redeem | M | H | Fork-tested exact path at live pin (tests PASS); codehash checks incl. implementations in script/run.sh; abort on mismatch; stage2 atomic | Old impl unverified source (decompiled); possible hidden state/edge; no live exploit coverage |
| Smart contract/upgrade: proxy admin EOA `0xc90b...` / deployer `0xac18...` can upgrade, pause, or rescue; oracle fixed 1.0 ETH setting | L | H | Proxy + impl codehash guards; preflight admin/oracle/grace/minOffer checks; monitor during 33h grace; abort if changed | Centralized admin EOA could upgrade mid-grace or change oracle/auction; borrower could repay? borrower debt already far underwater and no action seen |
| Market/exit: Glasses NFT has no observable market; delisted on OpenSea, 9 minted, 0 secondary sales, only 2 holders + mNFT; oracle 1 ETH not realizable | **H** | **H** | Do not execute; treat realizable value $0; if pursuing, require verified active bid/listing/sale >0.02 ETH first; size capped to $0 | **Binding blocker**; private OTC buyer UNVERIFIED; secondary floor may simply not exist |
| Market/oracle: oracle 1.0 ETH fixed vs market; collateral value 0.8 ETH; borrower debt accrual exact | L | M | Recompute debt/liq/shortfall on live fork; oracle/liquidation checks in script; abort if allowed≠0 or shortfall=0 | Oracle may be stale/manipulated; debt accrual changes with block; no exit anyway |
| Execution: gas/basefee spike, RPC/nonce/key handling, two-stage 33h gap, wrong chain, failed deployment | M | M | Chain-id 1 + codehash preflight; env-only key; dry-run default; flashbots/private RPC; atomic stage1/stage2; gas buffer | Basefee spike can raise loss; key handling/user error; RPC/censorship |
| MEV/front-running: copycat calls startGracePeriod first (preferred 500-block headstart), or outbids 0.01 ETH during 33h grace; public mempool exposure | M | M | Private Flashbots Protect/MEV Blocker submission; atomic stage1; immediate stage2 after grace; monitor maxOffer/maxOfferor; abort if outbid | First-caller race; outbid risk; 0.01 ETH bid may be stuck/lost; stage gap cannot be bundled |
| Bridge: none (Ethereum mainnet native ETH) | L | L | No bridge in path; keep ETH on mainnet | No bridge risk |
| Regulatory/legal: NFT liquidation / consumer protection, sanctions, jurisdiction | L | M | Permissionless public contracts; user confirms jurisdiction; small size; not legal advice | NFT lending/liquidation legal characterization varies; no KYC on-chain |
| Counterparty: centralized admin/deployer, old auction contract holding 0.1 ETH, borrower/other bidders, oracle operator | M | M | Read-only preflight; don't count 0.1 ETH auction balance; monitor state; no reliance on borrower action | Admin/deployer control; auction contract pre-existing 0.1 ETH attribution UNVERIFIED; borrower could act? |

**Worst-case loss:** **~$15.08** (0.01 ETH bid + ~$0.30 gas/buffer) plus higher gas if basefee spikes; if outbid during grace and forced to raise bid, loss can grow beyond $15 (cap by deciding not to chase); if stage1 lands and stage2 never succeeds, bid remains in old auction and is at risk. No leverage/flash fee; no bridge loss.

## 9. Execution package

Files (all under `broadcast/`):
- `script/Ex78Executor.sol` — owner-only helper; `stage1()` atomically calls `accrueInterest(ETH_ID)`, checks shortfall/allowed, `startGracePeriod(MTOKEN)`, sends 0.01 ETH via legacy `addOfferETH`; `stage2()` after grace atomically `liquidateToPaymentToken`, `redeem`, transfers underlying Glasses NFT #4 to owner; implements `onERC721Received`.
- `script/Ex78Liquidation.s.sol` — guarded Foundry script (`EX78_STAGE=1|2`, `DRY_RUN=1` default); reads `PRIVATE_KEY` only via env; codehash checks for 5 proxies + 3 impls; checks chain 1, grace=10000, minOffer=0, underlying ID 4; stage 1 preflight owner/grace/offers; stage 2 preflight candidate `EX78_EXECUTOR`, owner match, grace elapsed, highest bidder/maxOffer 0.01 ETH, allowed=0; dry-run uses test ETH balance and pranked attacker (no broadcast); broadcast requires `EX78_ACK_NO_GO=1` and `DRY_RUN=0`.
- `run.sh` — preflight + chain-id 1 + codehash + dry-run default; `--stage 1|2`; stage 2 dry-run aborts before grace; broadcast requires `CONFIRM_BROADCAST=YES_BROADCAST_EX78`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_EXIT_EX78`, `PRIVATE_KEY`, optional `EX78_EXECUTOR` for stage 2; default `BROADCAST_RPC_URL=REDACTED`.
- `submit.sh` — gated broadcast wrapper.
- `unsigned_tx.json` — unsigned deploy bytecode for `Ex78Executor(owner)` (placeholder owner 0x...a11ce), `stage1()` calldata `0xcff3d4d8`, `stage2()` calldata `0xa1fcc3bc`, values/gas hints.
- `test/Ex78Fork.t.sol` — full exploit + negative controls + Sandbox sibling; `foundry.toml`.

**Exact commands** (from `broadcast/`; env names only):
```bash
export RPC_URL="<Ethereum-mainnet-read-rpc>"   # chain id 1; no key stored in files
./run.sh --dry-run --stage 1                   # preflight + local fork simulation (no broadcast)
./run.sh --dry-run --stage 2                   # expected abort: grace not started/elapsed at live state
FORK_RPC_URL="$RPC_URL" LIVE_BLOCK=26682625 forge test --match-path test/Ex78Fork.t.sol -vv

# Broadcast is NO-GO (guarded); only with explicit no-exit acknowledgement:
export PRIVATE_KEY="0x..."                     # local shell only
export CONFIRM_BROADCAST="YES_BROADCAST_EX78"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_EXIT_EX78"
export BROADCAST_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
./run.sh --broadcast --stage 1                 # deploy Ex78Executor + atomic stage1 (bid 0.01 ETH)
export EX78_EXECUTOR="0x<deployed Ex78Executor>"
# wait until block > lastBlockGracePeriod (~10,000 blocks / ~33.3h), re-run preflight
./run.sh --broadcast --stage 2                 # atomic liquidate + redeem + NFT #4 to owner
```
Expected live output: preflight prints `chain_id=1 block=<head> basefee_wei=... stage=1`, `accrualBlock=16204860 debt=515659660501559961 liquidateAllowed=3 price_oracle=1000000000000000000`, `grace_end=0 offers=0 maxOffer=0 mNFT_owner=0x8d48... nft4_owner=0x628e...`, `NO-GO: MMO Glasses NFT #4 has no observable exit market...`; dry-run stage1 simulates `accrueInterest`, `startGracePeriod` (sets graceEnd=block+10000), `addOfferETH{value:0.01 ether}` and succeeds (`Script ran successfully.`, no broadcast). Stage2 dry-run at live state aborts: `ABORT: stage 2 requires block > grace_end (0)`. Guard revert/negative controls in `evidence/fork_test.log`; `broadcast_dryrun_stage1.log`; `broadcast_dryrun_stage2_abort.log`.

**Preflight checks / abort conditions:** RPC chain id ≠ 1; any codehash mismatch (5 proxies + 3 impls); `auctionGracePeriod != 10000`; `minimumOfferMantissa != 0`; `underlyingIDs != 4`; stage1 if `mNFT.ownerOf != borrower`, `lastBlockGracePeriod != 0` (someone else started grace), `offerCount != 0`/`maxOffer !=0`; stage2 if no `EX78_EXECUTOR`, owner mismatch, `block.number <= graceEnd`, maxOffer !=0.01 ETH or maxOfferor != executor, `liquidateERC721Allowed != 0`, mNFT owner changed; missing `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO`/`PRIVATE_KEY`/chain id on broadcast RPC. **Fork evidence:** `evidence/fork_test.log` (3/3 PASS), `evidence/broadcast_dryrun_stage1.log`, `evidence/broadcast_dryrun_stage2_abort.log`.

**Private-mempool submission:** Flashbots Protect `REDACTED` (default `BROADCAST_RPC_URL`) or MEV Blocker `https://rpc.mevblocker.io`; bundle via `eth_sendBundle` to `https://relay.flashbots.net`. Stage 1 and stage 2 cannot be bundled together (10,000 blocks); submit each privately. **Rollback/exit if first tx lands but second fails:** stage1 atomic; if deployment succeeds but stage1 reverts, no state change (only gas lost). If stage1 lands and stage2 fails/reverts (grace not elapsed, outbid, mNFT moved), 0.01 ETH bid is held in legacy auction; do not blindly retry once outbid; monitor `getMaxOfferor(mToken)` and `lastBlockGracePeriod`; raise bid only if economically justified (not at $0 exit); if borrower repays/debt changes before stage2, liquidation may revert and bid remains stuck until another liquidator clears or auction logic returns; no on-chain cancel function verified. Stage2 is atomic: if any step fails, liquidate/redeem roll back together (only gas lost). If stage2 succeeds, NFT #4 is transferred to owner; there is no profitable exit; keep as illiquid collectible or seek OTC buyer (UNVERIFIED).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The vulnerability path is live and fork-proven at block 26,682,625 (debt 0.51566→1.94219 ETH, shortfall 1.14219 ETH, allowed 3→0, 0.01 ETH bid + 10,000-block grace acquires mNFT and redeems Glasses NFT #4; all negative controls pass). But the acquired asset is MMO's own `TestNFT` Glasses contract with **9 minted tokens, 0 secondary sales, only two external holder EOAs, and OpenSea DelistedCollection/DelistedItem / CoinGecko 404 / Blur 404**. The oracle price of 1.0 ETH is not a market quote; live-liquidity-capped realizable exit is **$0**, so expected net is **−$15.08** (0.01 ETH bid $14.79 + ~$0.30 gas) and max realizable profit is **$0**. The 10,000-block (~33.3h) grace period and outbid/first-caller race add execution risk but are not the decisive blocker. **What changes the verdict:** a verifiable live bid/listing/sale or other collateral venue that can realize the NFT above ~$20 gross (e.g., active buyer >0.02 ETH net of fees/gas) and a confirmed exit route; additionally if another Glasses borrower becomes liquidatable with a liquid underlying (none currently) or if the protocol's old auction/other state changes. Absent that, do not broadcast.

**Residual caveats for parent:** old Glasses mNFT/TokenAuction implementations are unverified source (decompiled source in evidence; bytecode hashes exact); off-chain orderbook checks beyond OpenSea delisting/CoinGecko/Blur are UNVERIFIED (OpenSea API key invalid 401); the pre-existing 0.1 ETH in TokenAuction is not attributed/counted; exact gas is an estimate; proxy implementation slot is non-EIP1967 but listed impl hashes unchanged and behavior matches live reads.

## 11. Evidence index

- `evidence/block_26682625.json` — pinned Ethereum block header (`0x33cac322...`, timestamp 1797902615).
- `evidence/block_26681460.json` — dossier pin block header (`0x401dc2c5...`, timestamp 1797888623).
- `evidence/rpc_reads_live.json` — raw RPC calls/results at pin and dossier pin: accrualBlock 16204860, debt 515659660501559961, liquidity (0,284340339498440039,0), allowed 3, price 1e18, cf 0.8e18, grace 0, offers 0, maxOffer 0, ownerOf, accrueInterest simulation 0, auction ETH 0.1 ETH, code sizes/hashes inputs.
- `evidence/code_hashes.json` — proxy + implementation code hashes at both pins; source transition note.
- `evidence/fork_test.log` — Foundry fork 3/3 PASS: live exploit with negative controls, no-bid control, Glasses other borrowers + Sandbox sibling.
- `evidence/broadcast_dryrun_stage1.log`, `evidence/broadcast_dryrun_stage2_abort.log` — guarded dry-run outputs.
- `evidence/calculations.json` — exact accrual math, capital, gas, oracle-vs-realizable economics, maturity, sibling summary.
- `evidence/exit_liquidity_checks.json` — OpenSea DelistedCollection/DelistedItem, CoinGecko 404, Blur 404, 9 mints/0 secondary sales, holder distribution, oracle 1.0 ETH, realizable $0.
- `evidence/glasses_holders.json` — current owners of tokens 0–8 at pin.
- `evidence/sibling_scan.json` — live scan of all 8 MMO collections/active mNFT tokens, accrual factors, debt/liquidity/shortfall.
- `evidence/decompiled_TokenAuction_0xeaad.sol`, `evidence/decompiled_MERC721TokenUser_0x3ca0.sol` — decompiled old Glasses implementations.
- `evidence/liveness.json` — live head 26,682,712 at 2026-12-22T01:41:12Z, chain id 1, pin lag 87 blocks.
- `evidence/UNVERIFIED.md` — off-chain orderbook (OpenSea API 401), non-EIP1967 proxy impl slot, 0.1 ETH auction balance attribution, exact gas, sibling approximation.
- **UNVERIFIED:** authenticated OpenSea floor/offers (401; page SSR shows DelistedCollection/DelistedItem), private OTC buyer existence, non-EIP1967 proxy implementation slot proof (behavior + impl code hashes verified), attribution/withdrawability of TokenAuction's 0.1 ETH, exact gas total, non-preferred-liquidation headstart path.
