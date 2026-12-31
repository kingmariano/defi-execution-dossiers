# EX-386 — Betmoar.fun PolyLend — Polygon

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:56:03Z / Polygon block **99,934,018** (hash `0x0e2a900bbf62ab555d8ad95206b353be31d5dc97d0b0cf52b00e70921dc16606`)
**Dossier:** `extractables/conditional/EX-386-betmoar.fun-polylend-repay-reentrancy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- PolyLend `repay()` really does transfer ERC-1155 CTF collateral to the borrower **before** zeroing `loans[_loanId].borrower` (verified v5 source L331–L341); a contract borrower can self-loan `loanAmount=0` and re-enter `repay()` from `onERC1155Received`, draining **all CTF collateral of that position held by the pool for other loans**. Fork tests reproduce the live nested path on deployed v4/v3/v2 bytecode at block **99,934,018**.
- **Current extraction is $0.** Every repay-enabled v2–v5 contract holds only collateral resolving to payout 0: v5 holds 0 (loan2 400M f169 obligation was drained), v4 holds 1,000,000 9912 (payout `[0,1]`) and 0 of 72db/3011, v3 and v2 each hold 5,000,000 b872 (payout `[0,1]`). Fork drain of v4/v3/v2 returns **only the attacker's own split capital** (1,000,000 raw in, 1,000,000 raw out; nested successes 1/5/5; net $0 before gas).
- The only positive-value PolyLend-held collateral is **10,000,000 raw 72db (payout 1) in v1 `0xa08c…` = 10 WCOL ≈ $10**, but v1 is **frozen**: deployed bytecode links `InterestLib` at `0xd9145CCE52D386f254917e481eB44e9943F39138`, which has **code `0x` and nonce 0** at pin; a pranked borrower `repay(0, now)` reverts (fork test PASS), and `repay` is borrower-only anyway. No permissionless function moves v1 collateral.
- Historical on-chain obligations are consistent with the dossier's **$412 already stolen** (v5 400 f169 + v4 12 72db/3011 obligations remain active with **0 CTF balance** in those contracts); that value is gone, not extractable. Realization of new value requires a future third-party deposit of a **winning-outcome CTF position into an active loan on v2–v5**.
- **Flashloan:** Aave V3 Polygon USDC.e aToken holds 1,731,266.679061 USDC.e (premium 5 bps), Balancer V2 Vault holds 400,526.986453 USDC.e (flash fee 0), Uniswap V3 0.01% pool holds 115,270.815083 USDC.e; WCOL has `wrap`/`unwrap` 1:1. Lenders exist, but atomic profit is impossible at current state: no positive-value target in v2–v5 and v1 frozen; a self-loan against zero-value collateral returns own capital only. **Verdict NO-GO (`no_go`)**; flips only if a new positive-value collateral deposit appears in v2–v5.

## 1. Dossier re-derivation against live state

- **Chain/addresses/code (fresh pin block 99,934,018, ts 1798606563 = 2026-12-30T04:56:03Z; raw reads `evidence/raw_reads_polygon.json`):**
  - All five PolyLend deployments are direct CREATEs by EOA `0x5bc2c49a1c81e360b0117c46da56e0933ae30d68` (total 275 txs, **exactly 5 creations**; `evidence/deployer_creations.json`), no factory/proxy/upgrade/pause:
    - v5 `0x5a7624fBd9Ee6baF806c0C01E90e52025fE9e4Df` 11,698 B, codehash `0x996abe23aa11396fc27a52fdfadf8aa95cc7bafb3a7ed3c32bc1f1a668de7e9e` (verified PolyLend v0.8.26 source; Etherscan sources in `evidence/source_polylend_v5.json`).
    - v4 `0x7C4F0540706b794da456Dc49fc4E76517E2F1281` 11,698 B `0x4aa6e70bcedc246f18e8c666b51166a65680a5a8d837e864e3ea348f3bc0fdd6` (verified v4).
    - v3 `0x4da214E6F0e53d44e6A08D29A67AF0CE0B1f9B7d` 11,746 B `0xeb13ea1cae3c482908696317eaf4ca0aaea8dc6d47ba3107c2465c4df9df01c8` (unverified source on Etherscan, same selector set; deployed behavior fork-tested).
    - v2 `0xe69C6088516cA18094985FC7f15A0162A9ee9e34` 11,708 B `0xcc093023117431ee5955cb2c0c1b63f0d107dc1d89c139195505527aab0ee8b7` (verified v2).
    - v1 `0xa08c06A875e25fe58DFF61383be728324ce5554D` 11,649 B `0x3141065f66d791953546aa581ab2bbdd87118d48909f22b31c4bad72e9c0b175` (unverified; embeds library `0xd914…`).
  - Dependencies: CTF `0x4D97DCd97eC945f40cF65F87097ACe5EA0476045` 15,007 B `0xbe524e094025c2a1122ccfbe3264e29fe662d7e0ae518b6926135c814405eceb`; WCOL `0x3A3BD7bb9528E159577F7C2e685CC81A765002E2` 4,914 B `0x99c62168488983e6ac023c62a6dca53acc7e8e902849fb72a9b08f29545dc474` (6 dec, underlying USDC.e `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`; verified `WrappedCollateral` has `wrap`/`unwrap`; holds **127,130,949.793303 USDC.e** backing 27,039,290,186.024007 raw WCOL totalSupply); library `0xd914…` code `0x`, nonce 0.
- **Bug path in deployed code:** `repay` (v5 `PolyLend.sol` L308–342): checks `loans[id].borrower == msg.sender`; computes `amountOwed`; `usdc.transferFrom(msg.sender, lender, amountOwed)` (self-to-self 0 when attacker is both borrower and lender via `offer(_rate=1e18+1, _loanAmount=0)`, allowed because `balanceOf >= 0` and `allowance >= 0`); then `conditionalTokens.safeTransferFrom(address(this), msg.sender, positionId, collateralAmount, "")` at L334–336 **before** `loans[id].borrower = address(0)` at L339. CTF calls attacker's `onERC1155Received`, which calls `repay` again; each nested frame transfers `collateralAmount` of `positionId` from the pool to the attacker while state is still live; terminal frame reverts and is caught by `try/catch`, unwinding one transfer? On-chain fork confirms the pool's full CTF balance is drained over nested frames: v4 loan4 1M 9912 drained (1 nested), v3/v2 5M b872 drained (5 nested).
- **Live state at fresh pin (active loans enumerated across all `nextLoanId`):**

| Contract | Active loans | CTF balance at fresh pin | Payout at pin | Current realizable USD |
|---|---|---:|---|---:|
| v5 `0x5a76` | loan2 400,000,000 f169 (borrower `0xa102…`, lender same) | **0** | f169 `[1,0]` | $0 (already drained) |
| v4 `0x7c4f` | loan0 5M 72db; loan1 5M 3011; loan2 2M 3011; loan4 1M 9912 | **0 / 0 / 0 / 1,000,000** | 72db `[1,0]`, 3011 `[1,0]`, 9912 `[0,1]` | **$0** |
| v3 `0x4da2` | loan5 5,000,000 b872 | **5,000,000** | b872 `[0,1]` (Keycat Yes loses) | **$0** |
| v2 `0xe69c` | loan2 5,000,000 b872 | **5,000,000** | b872 `[0,1]` | **$0** |
| v1 `0xa08c` | loan0 10,000,000 72db | **10,000,000** | 72db `[1,0]` = **$10** | **$0 frozen** (repay reverts; borrower-only) |
| **Total** | 7 active obligations | — | — | **$0** |

  All five contracts hold 0 USDC and 0 native; no active accepted offers or requests carry collateral (requests are unaccepted; collateral remains with borrowers). Condition IDs verified via CTF + Polymarket Gamma match (`evidence/raw_reads_polygon.json`: b872 Yes = `0x6b47a7cf…a7ac` "Will Keycat reach $1b first?" payout `[0,1]`; 3011 Yes = `0xdd22472e…0917` "Will Donald Trump win the 2024 US Presidential Election?" payout `[1,0]`; 72db `0x7ade8b93…4c32` payout `[1,0]`; 9912 `0xc6485bb7…1638` payout `[0,1]`; f169 `0xc1a4830e…a986` payout `[1,0]`).
- **Fork verification at pin (`evidence/PolyLendRecheck.t.sol`, `evidence/fork_recheck.log`, 6/6 PASS):** `test_v4_9912_live_reentrancy_zero_value`, `test_v3_b872…`, `test_v2_b872…` each split 1 WCOL (1,000,000 raw) and drained the pool's losing collateral with nested successes 1/5/5, but `redeemAndUnwrap` returned **only 1,000,000 raw = own capital** (gain==c; zero profit); `test_v1_repay_reverts_missing_library` pranked `0x9a90…` borrower and `repay(0,now)` reverted leaving 10M 72db in place; `test_negative_control_no_reentrancy` leaves v4 untouched; `test_state_pin_and_values` asserts every loan/balance/payout. The dossier's CI harness `BetmoarAudit.t.sol` (read in full) was re-run under the updated `vm.store` WCOL balance model; our test re-derives it from live state.
- **Difference table — dossier vs live:**

| Claim | Dossier (block 99,883,945) | Live (block 99,934,018) | Reconciliation |
|---|---|---|---|
| Chain / 5 PolyLend addresses / codehashes | matches | identical codehashes and 5 creations | unchanged |
| v5 loan2 400M f169, CTF balance 0 | yes | yes (loan2 400,000,000, balance 0; `nextLoanId=18`) | no change |
| v4 loans 0/1/2 drained; loan4 1M 9912 held | yes | yes (0 / 0 for 72db/3011, 1,000,000 9912) | no change |
| v3/v2 5M b872 each (payout 0); v1 10M 72db frozen | yes | yes (5M / 5M; v1 10M; library no code) | no change |
| WCOL backing | 130,923,495 USDC at dossier pin | **127,130,949.793303 USDC.e** | −3,792,545.21 USDC.e over ~36h from other redemptions; WCOL still fully solvent for $10 and CTF total WCOL 27.039e15 raw |
| Condition payouts | f169/72db/3011 yes=1; 9912/b872 yes=0 | same (on-chain `payoutNumerators/Denominator` at pin, condition IDs confirmed via Gamma) | confirmed |
| Historical theft ~$412 | reported realized | obligations present with zero contract CTF balance; exact attacker tx hashes not re-fetched (`UNVERIFIED` historical tx detail only) | consistent; $412 not extractable |
| Current extractable | $0 | **$0** | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (gas + any future attack capital):** live Relay quote `0.001 ETH → 27.963400012306811999 POL` via Relay deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum (`evidence/bridge_quotes_polygon.json`), total impact −2.21% (fixed-fee dominated at $1.57), source gas `0.0000493386 ETH`; ETA ~1s. Fallbacks: Polygon PoS canonical PoS bridge (RootChainManager/ERC20Predicate, ~30–60 min checkpoint + claim), LayerZero/Stargate, or CEX POL withdrawal (KYC/fee UNVERIFIED). POL is the native gas token; ETH could also bridge to WETH/USDC.e and swap.
- **Polygon → ETH (exit/repatriation):** any WCOL redeemed from CTF unwraps 1:1 to USDC.e (`WCOL.unwrap`); live Relay quote `10 USDC.e → 0.006272469943817998 ETH` (impact −1.10%, source gas 0.0463 POL) or `10 USDC.e → 9.820694 USDC` on Ethereum (impact −1.79%) (`evidence/bridge_quotes_polygon.json`). Fallbacks: Circle CCTP V2 (Polygon is supported; USDC.e→native USDC wrap/swap then depositForBurn), Polygon PoS bridge withdrawal (~3 h–7 days challenge), or CEX. With current $0 extraction there is nothing to repatriate.
- **Net:** current expected net from ETH treasury = **$0**; attempting zero-value residual paths costs ≈ Polygon gas (~$0.01–0.02 per fork-sized attack tx) and returns own capital only. Conditional future path: if a new victim position worth `V` is deposited into v2–v5, own split capital ≈ `0.1V` (PoC 40 WCOL = $40 vs 400 WCOL = $400 victim; 10% optimal; could be lower/higher depending recursion gas) plus ~$0.1 gas/funding; for V≥$50 all-in <$10 and fits $500; current min deployable capital is $0 (no positive target).

## 3. Private mempool / front-running

- Polygon PoS uses a public Bor mempool; there is **no permissionless Flashbots Protect/MEV-Blocker relay** on Polygon (Flashbots Protect is Ethereum mainnet). Private routes: bloXroute Polygon BDN/Protect (`https://polygon.rpc.blxrbdn.com`, authenticated; set `PRIVATE_RPC_URL` in env), 48 Club/validator private RPC, or own Bor node; otherwise direct submission. For any future broadcast the package submits `deploy Attacker → attack() → redeemAndUnwrap()` as sequential txs; `attack()` itself is atomic (one tx drains and state unwinds), but deploy/redeem are separate; a searcher seeing a new positive-value deposit could copy the reentrancy with its own contract in the same/next block. At current state there is nothing to steal and worst-case loss is gas (~$0.02); no public-mempool submission is recommended even for dry runs.
- **Copycat bound:** if a new valuable position appears, a copycat can drain it first with identical code; mitigation is monitor CTF balance and private submission; worst-case conditional loss is own split capital (`c` WCOL; PoC 40 WCOL = $40) if another drains first; currently $0.

## 4. Flashloan feasibility

All hypotheses tested with live reads at pin **99,934,018** (`evidence/lenders_polygon.json`) and fork tests (`evidence/fork_recheck.log`):

| Hypothesis | Provider / interface / asset / live liquidity at pin | Fee / repayment math | Result |
|---|---|---|---|
| 1. Atomic flashloan of required asset (USDC.e / WCOL) | **Aave V3 Polygon Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD`, `FLASHLOAN_PREMIUM_TOTAL()=5` bps; aToken USDC.e `0x625E7708f30cA75bfd92586e17077590C60eb4cD` holds **1,731,266.679061 USDC.e** (WCOL balance 0; WCOL wraps 1:1). **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **400,526.986453 USDC.e** (and 24.12 native USDC), WCOL 0, `getFlashLoanFeePercentage()=0`. **Uniswap V3 USDC.e/USDC 0.01% pool** `0xd36ec33c8bed5a9f7b6630855f1533455b98a418` holds **115,270.815083 USDC.e** + 99,131.196493 USDC. | Hypothetical 40 USDC.e flash: Aave fee `40*5/10000=0.02 USDC.e`, repay `40.02`; Balancer fee `0`, repay `40`; V3 fee 1 bp = 0.004 USDC.e, repay 40.004. All can repay only if the same tx realizes profit. Current state: all v2–v5 collateral pays 0; v4/v3/v2 fork attempts drain losing collateral and return own 1,000,000 raw = $0 net (v4/v5/v2 nested successes 1/5/5; gain==c). Positive-value v1 10M 72db is frozen (repay reverts missing library) and borrower-only. | **Lenders feasible for liquidity but atomic profit impossible at current state; flashloan unnecessary/loss-making after gas** |
| 2. Acquisition-only flashloan | Borrow USDC.e/WCOL to mint/split CTF positions and self-loan against existing victim collateral | Current victim collateral in repay-enabled pools is 0-value (`b872` 10M yes payout 0; `9912` 1M yes payout 0); v1 72db 10M cannot be drained because v1 repay reverts. Splitting WCOL mints Yes+No pair; redeem of winning No returns own capital only, no victim surplus. | **No positive-value victim position; impossible to profit** |
| 3. LP/receipt/PT token flashloan | PolyLend has no LP/receipt/PT token; positions are CTF ERC-1155 ids (not ERC-3156/Uniswap LP) | Not applicable; no flash lender for PolyLend claims | **Not applicable** |
| 4. Flashloan + collateralized loop | No market accepts PolyLend loan claims or CTF outcome tokens as collateral; attacker uses 0 USDC loan self-lending | No loop/lender; loanAmount=0 requires no USDC | **Not applicable** |
| 5. Cross-chain / non-atomic variant | All 5 PolyLend contracts are Polygon-only (deployer 5/5 creations; DefiLlama Betmoar no chains; no cross-chain bytecode/factory found) | Non-atomic needs own WCOL split (1 WCOL = $1 for zero-value test; ~40 WCOL = $40 for hypothetical $400 victim); no current profit; ETH→Polygon funding via Relay quote 0.001 ETH → 27.9634 POL | **Best route is own capital, but only conditional on future deposit; current $0** |
| 6. Final determination | `flashloan_feasible=false`, `flashloan_fee_usd=0`, provider notes list tested Aave/Balancer/V3 live liquidity | Atomic self-loan drain on zero-value collateral returns only own capital; positive-value 10 WCOL frozen; no atomic profit | **Impossible now; unnecessary (no positive target)** |

## 5. Minimum capital and loopability

- **All-in minimum capital now:** **$0** — there is no positive-value target in repay-enabled v2–v5. Cherry-picking zero-value paths to "exercise" the bug requires splitting ≥1 raw WCOL unit (min collateralAmount>0) plus gas; fork tests use 1,000,000 raw (1 WCOL = $1) and recover exactly 1 USDC.e minus gas, net ≈ −$0.01 to −$0.02. Fits the $500 budget trivially but yields **$0 profit**. Conditional future min capital: attacker collateral `c` roughly 10% of victim position size to balance recursion depth vs gas (`c=40 WCOL` drains `400 WCOL`; c=80 WCOL also fuzz-passed in dossier; c=1 WCOL drains 5M b872 with 5 nested frames) + bridge/gas ~$0.2–0.5; for a $400 victim ~$40.5 all-in.
- **Loopability:** **no (`loopable=false`, `loops=0`)**. A single exploit drains the target pool's entire CTF balance of the chosen position; no time accrual or repeatable emission. Repeating requires new victim collateral deposited into the same active-loan position/each new accepted loan; not a live stream. Binding constraints: zero positive-value collateral now, v1 frozen by missing library + borrower-only gate; no way to manufacture a victim (attacker-supplied collateral only returns own funds).

## 6. Maximum profit and siblings

- **Current maximum extractable value = $0** (realizable). Gross nominal value of frozen v1 10M 72db = 10 WCOL ≈ $10, but unreachable without code at `0xd914…`; all other CTF balances resolve payout 0 (`b872` 10M × 0, `9912` 1M × 0) or are already 0.
- **Sibling table (all 5 creations by deployer, full discovery; no other chains/factory):**

| Target | Chain | Address | CTF balance / TVL at pin | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| PolyLend v5 (`/lend` UI) | Polygon | `0x5a7624fBd9Ee6baF806c0C01E90e52025fE9e4Df` | 0 USDC; loan2 400M f169 obligation, CTF balance 0 | $0 | drained historically; bug live but no collateral | raw_reads_polygon, fork test |
| PolyLend v4 | Polygon | `0x7C4F0540706b794da456Dc49fc4E76517E2F1281` | 1M 9912 (payout 0), 0 winning | $0 | bug live; nested drain proven but zero value | fork test |
| PolyLend v3 | Polygon | `0x4da214E6F0e53d44e6A08D29A67AF0CE0B1f9B7d` | 5M b872 (payout 0) | $0 | bug live; zero value | fork test |
| PolyLend v2 | Polygon | `0xe69C6088516cA18094985FC7f15A0162A9ee9e34` | 5M b872 (payout 0) | $0 | bug live; zero value | fork test |
| PolyLend v1 | Polygon | `0xa08c06A875e25fe58DFF61383be728324ce5554D` | 10M 72db (payout 1 = **$10**) | **$0 frozen** | repay reverts: linked InterestLib `0xd914…` code `0x`, nonce 0; borrower-only | fork test, raw reads |
| Other chains | — | — | none; deployer nonce 5 creations all above; no factory/proxy | $0 | no sibling found | deployer_creations.json |
- **Cap:** real liquidity of the only positive position is 10M raw = $10, entirely frozen; no aggregate other target. **Duplicate/overlap:** `pocs/INDEX.csv` contains only EX-386 for Betmoar.fun/PolyLend; `grep` across extractables/pocs/reports found no other EX dossier/report sharing PolyLend addresses (`0x5a76…`, `0x7c4f…`, `0x4da2…`, `0xe69c…`, `0xa08c…`); DefiLlama "Betmoar.fun" has no chains/TVL; no overlap. Historical $412 is already realized by prior attackers and not a new GO.

## 7. Timing, locks and maturity

- No time gate, epoch, oracle print, keeper, or victim action needed for the bug itself; it is permissionless and atomic within one transaction. **Current blocker is state/value**, not time: no positive-value CTF collateral in repay-enabled v2–v5 at pin, and no new LoanAccepted with winning collateral since dossier pin (`nextLoanId` v5=18, v4=16, v3=6, v2=3, v1=1; active loans enumerated).
- **Maturity:** none (`maturity_days=0`, `maturity_date=""`). **What would flip the verdict:** (a) any borrower/lender accepting a loan on v2–v5 whose positionId is a CTF outcome with `payoutNumerator/denominator > 0` and CTF balance held by the pool (then permissionless self-loan + reentrant repay drains it within one tx; monitor `LoanAccepted`/CTF `TransferSingle` to PolyLend), or (b) code becomes executable at `0xd914…` (nonce 0, no preimage path; not permissionless) which would unfreeze v1's $10 (still below $5 after gas? $10 >$5 if achievable, so re-check), or (c) CTF condition resolution changes to positive for held b872/9912 (already resolved payout 0; immutable unless oracle fraud). Dated calendar: T0 = any future trigger block/time; execute atomically; no lock >24h. Monitor monthly; current state has no calendar.
- **Ways to shorten/bypass v1 freeze:** none permissionless; `0xd914…` is not deployable by CREATE from known deployer without knowing preimage; v1 `transfer`/`reclaim` require active called loan + lender=0x9a90, cannot move collateral to attacker; `accept` requires borrower; `repay` reverts before any transfer.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: reentrancy path removed/changed/upgraded (no proxy; codehash check) | L | H | Verify all 5 codehashes + CTF/WCOL at pin before any tx; abort on mismatch | L |
| State/value: no positive collateral now; new deposit may not arrive or be drained by copycat | H | H | Current NO-GO; monitor CTF `LoanAccepted`/balances; require positive payout proof in preflight | H (current) |
| Frozen v1 library: `0xd914…` still code=0, nonce 0; no recovery path | H | M ($10 frozen) | Abort if library gets code and re-evaluate; do not expect $10 | M |
| Market: WCOL/USDC.e depeg/liquidity; WCOL backing 127.13M USDC.e | L | L | WCOL unwrap 1:1 verified; USDC.e deep; $10 max | L |
| Execution: gas/nonce/order, recursive repay out-of-gas depends on c vs victim size | M | L | Fork-test chosen c; 10% rule; private RPC; dry-run/preflight; failed tx costs gas only | L |
| MEV/front-run: public Polygon mempool; copycat sees new deposit | M | H | Private bloXroute/own Bor RPC; atomic attack+redeem; monitor and execute first; current no value | M |
| Bridge/funding: Relay outage/fee, Polygon PoS bridge delay, CEX KYC | L | L | Live Relay quote 0.001 ETH→27.96 POL; fallbacks CCTP/PoS/CEX; current $0 so no bridge needed | L |
| Regulatory/legal: exploiting a P2P lending bug; jurisdiction/sanctions | M | H | Legal review before any future broadcast; on-chain permissionless but off-ramp KYC applies | M |
| Counterparty/admin: no owner/pause/upgrade on PolyLend; third-party Polymarket CTF oracle resolution immutable | L | M | Verified no proxy/owner; CTF/WCOL third-party codehash; condition payouts resolved | L |
| Token behavior: CTF ERC-1155 receiver callback semantics; WCOL wrap/unwrap; USDC.e blacklist | M | L | Fork-proven callback; WCOL standard verified; tiny amounts; abort on revert | L |
| **Worst-case loss** | — | — | Current state: $0 expected profit, **$0 at risk unless you choose to spend gas**; any zero-value test costs ~$0.01–0.02 gas. Conditional new deposit: own split capital `c` (~10% of victim; $40 on $400) plus ~$0.2 bridge/gas at risk if copycat/out-of-gas/revert before redeem; cap at $500 budget | **$0 now; conditional ~$40–50 per $400 target** |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/EX386PolyLend.s.sol` (`PolyLendAttacker` + read-only preflight/broadcast script with codehash checks and positive-value gate), `broadcast/test/EX386Fork.t.sol` (6-test fork recheck), `broadcast/unsigned_txs.json` (deploy/attack/redeem templates, no secrets).
- **Exact commands (copy-pasteable; env names only):**
  ```bash
  cd execution-campaign/reports/EX-386-betmoar.fun-polylend-repay-reentrancy/broadcast
  chmod +x run.sh submit.sh
  RPC_URL="https://polygon.gateway.tenderly.co" ./run.sh --dry-run
  ```
  Expected output (`evidence/broadcast_dryrun.log`): `6 passed`, logs `v2_b872_gain_raw: 1000000`, `v3_b872_gain_raw: 1000000`, `v4_9912_gain_raw: 1000000`, `v1_repay_reverted_retlen: 0`, script logs `ctf_balance_pool: 1000000`, `payout_numerator_yes: 0`, `victim_value_raw_usdc6: 0`, `RESULT_DRY_RUN_NO_TX: 1`, `DRY-RUN complete`.
- **Broadcast (only after new positive collateral + user confirmation; never run by analysis):** set env `RPC_URL` (private/keyless), `PRIVATE_KEY` (env only), `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`, and `TARGET_POOL`, `POSITION_ID`, `CONDITION_ID`, optional `COLLATERAL_UNITS`; run `./run.sh --broadcast`. `run.sh` refuses key-bearing URLs, refuses v1, refuses when `ctf_balance * payout_yes / den == 0`, and verifies all codehashes/chainid. `forge script ...` does `vm.startBroadcast(pk)`, deploys `PolyLendAttacker`, calls `attack(c,true)`, then `redeemAndUnwrap()`; `submit.sh` is guarded for `unsigned_txs.json` templates (dry-run default, requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO`, key env, refuses placeholder `to`).
- **Preflight/abort:** wrong chain/hash/library presence→abort; zero value→abort before broadcast; insufficient c→recursion may under-drain; abort if any receipt reverts; if deploy succeeds but attack reverts, attacker contract has no funds; reclaim not needed (no state left); worst-case gas only.
- **Private mempool:** no permissionless Polygon private relay; use bloXroute Polygon Protect/BDN (`PRIVATE_RPC_URL`) or own Bor node; direct public submission not recommended; atomic attack reduces partial-steal risk.
- **Simulation evidence:** `evidence/fork_recheck.log`, `evidence/PolyLendRecheck.t.sol`, `evidence/broadcast_dryrun.log`.

## 10. Verdict and reasoning

**NO-GO — `no_go` (confidence HIGH).** Decisive verified blockers: (1) every repay-enabled PolyLend v2–v5 contract holds only CTF collateral whose condition pays 0 (`b872` 5M×2, `9912` 1M; v5/v4 winning positions balance 0) — live fork reentrancy drains them but returns only own capital ($0 net); (2) the sole positive-value position, 10M 72db = 10 WCOL ≈ $10 in v1 `0xa08c…`, is frozen because its linked `InterestLib` at `0xd914…` has no code/nonce 0 and `repay()` reverts, and only borrower `0x9a90…` can call `repay`; no permissionless function can move it; (3) historical $412 (v5 400 f169 + v4 12 72db/3011) is already gone (obligations remain with zero contract CTF balance). Flashloan liquidity exists (Aave V3 1.73M USDC.e, Balancer 400.5k, V3 115k) but cannot create a positive-value target and atomic repayment is impossible against zero-value/frozen collateral. `expected_profit_now_usd=0`, `max_profit_usd=0`, `min_capital_usd=0` (current deployable outlay; zero-value test costs ~$1 capital recovered minus ~$0.01 gas). **What would change the verdict:** a new accepted loan on v2–v5 holding winning-outcome CTF collateral with positive `payoutNumerators/denominator` and CTF balance in the pool — then this exact package drains it permissionlessly in one tx (verify with preflight; min capital ~10% of victim value; ≤$500 budget for victims up to ~$5,000). Residual caveat: historical $412 tx hashes not re-fetched (only on-chain obligations/zero balances verified); condition resolution and code hashes are exact at pin.

## 11. Evidence index

- `evidence/raw_reads_polygon.json` — block header pin 99,934,018 (`0x0e2a90…6606`, ts 1798606563 / 2026-12-30T04:56:03Z), chain id 137, codehashes/sizes for all 5 PolyLend + CTF/WCOL/USDC/InterestLib nonce/code, WCOL supply/backing, all active loans across all `nextLoanId`s, CTF balances, condition payouts/numerators/denominators, USDC/native balances.
- `evidence/PolyLendRecheck.t.sol` + `evidence/fork_recheck.log` — forge fork at pin 99,934,018, 6/6 PASS: state values, v4/v3/v2 live reentrancy zero-value drains, v1 repay missing-library revert, negative control.
- `evidence/lenders_polygon.json` — Aave V3 Polygon premium 5 bps + USDC.e aToken balance 1,731,266.679061; Balancer Vault 400,526.986453 USDC.e, fee 0; Uniswap V3 USDC.e/USDC pools balances at pin.
- `evidence/bridge_quotes_polygon.json` — live Relay quotes ETH→POL 0.001 ETH, USDC.e→ETH 10, USDC.e→USDC 10.
- `evidence/calculations.json` — all economics, active loan values, flashloan hypotheses, min capital, verdict reasoning.
- `evidence/deployer_creations.json` — deployer `0x5bc2…` 275 tx/5 creations (all five PolyLend addresses/txs); no factory/other chain.
- `evidence/source_polylend_v1.json` … `v5.json` — Etherscan V2 source/ABI responses (v1/v3 empty source, deployed bytecode still verified by codehash/fork behavior; v2/v4/v5 verified sources).
- `evidence/broadcast_dryrun.log` — executed `run.sh --dry-run` output (6/6 PASS + preflight script zero value).
- **UNVERIFIED:** exact historical attacker transaction hashes/amounts for the $412 realized drain (dossier cites blocks 96,278,687–96,279,133 and 98,364,410–98,364,418; we verified the resulting obligations and zero balances but did not independently trace all historical tx hashes); exact future third-party deposit behavior (unknowable). Everything else above is pinned live-state or fork-verified.
