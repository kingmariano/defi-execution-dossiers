# EX-369 — Kommunitas — Polygon PoS

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:05:36Z (pinned block 99,932,000; latest cross-check 99,935,764)
**Dossier:** `extractables/executable_now/EX-369-kommunitas-uninit-govsale.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The verified Polygon implementation `PublicGovSaleEmergency3` at `0x3cD886be588685484528cbF6494729922E4e89c6`
is still uninitialized (`owner()=0`, `factory()=0`, storage slot 0 = 0) and still holds
**3,045,866,564,380 raw KOM = 30,458.6656438 KOM** at fresh pinned block **99,932,000**. The atomic
drain is real and fork-proven (5/5 tests pass; `init()` + `forceMoveFund()` in one deployment tx sends
all KOM to the attacker). However, the dossier's **~$11.75** value is wrong for the repayable exit: the
only permissionless on-chain exit is Polygon QuickSwap KOM/WPOL, where 30,458.6656438 KOM sells for
**7.011808 WPOL = $0.3777 gross**. After Polygon gas (`$0.0196`) it is **$0.3582 net** if already
funded on Polygon, or **$0.3155 net** funded from an ETH treasury (Across fee + L1 gas). Even bridging
through the manual Kommunitas bridge to BSC would only reach the one BSC new-KOM pool, worth **$2.37
gross** for this size. The nominal $11–17 only appears in off-chain/CEX marks (TokoCrypto $0.000553)
or the dossier's stale/incorrect price, and requires manual 3–4 day bridge processing by the
Kommunitas team plus KYC/CEX acceptance. **Expected net now: $0.32; verdict NO-GO because the
permissionless realizable value is <$5 (and below fixed costs at meaningful size).**

## 1. Dossier re-derivation against live state

- **Chain / contract:** Polygon PoS, chain id 137. Target implementation
  `0x3cD886be588685484528cbF6494729922E4e89c6`; runtime **24,407 bytes**, keccak
  `0x8b50ebca9af29cd824bb494fb782ee265d3a7960ce29efecb3616bef4d6fdcce`. Sourcify v2 reports
  **exact_match** runtime for `contracts/sale/PublicGovSaleEmergency3.sol` with compiler
  `0.8.13+commit.abaa5c0e`, optimizer 200; raw source/metadata saved in
  `evidence/kommunitas_impl_sourcify.json`.
- **Fresh pinned state (block 99,932,000, 2026-12-30T04:05:36Z, hash
  `0xdb2cf799becf4280f180aa9e4382fae8041d03227294653d80ec7477015e032b`):**
  - `owner() = 0x000...000`; `factory() = 0x000...000`; `slot0 = 0x0`; `paused() = false`;
    `sale() = 0`; `payment() = 0x0`.
  - `KOM.balanceOf(0x3cD886...) = 3,045,866,564,380` raw (8 decimals = 30,458.6656438 KOM).
  - Raw JSON-RPC request/response pairs: `evidence/polygon_pinned_state.json` (53 calls).
  - Latest cross-check at block 99,935,764: owner/factory still zero, KOM balance still
    `3,045,866,564,380` (`evidence/latest_crosscheck.json`).
- **Bug path in deployed verified code:**
  - `PublicGovSale.init(...)` is `external override initializer` with no access control and no
    constructor `_disableInitializers()` on the implementation. It sets
    `factory = IGovFactory(_msgSender())`, reads `factory.saleGateway()`/`factory.owner()` from that
    caller, and `_transferOwnership(factory.owner())`.
  - `forceMoveFund()` has no `whenPaused` guard, calls `_isEligible()` requiring
    `_msgSender() == factory.savior() || _msgSender() == owner()`, then
    `_releaseToken(factory.operational(), payment.balanceOf(address(this)))`.
  - Attacker deploys `FakeGovFactory` (runtime code is required because `init()` staticcalls
    `factory.saleGateway()`), calls `init()` with `payment = KOM`, then `forceMoveFund()` sends the
    full KOM balance to `operational()` = attacker. `KommunitasDrain` runs both inside its
    constructor in one atomic tx (`broadcast/src/KommunitasDrain.sol`).
- **Fork reproduction at pin (`evidence/fork_drain_test.log`):** `forge test --fork-url
  https://polygon.gateway.tenderly.co --fork-block-number 99932000 -vvv` -> **5/5 PASS**.
  - `test_live_state_at_fresh_pin`: asserts codehash, owner=0, factory=0, paused=false, KOM balance
    `3,045,866,564,380`, slot0=0.
  - `test_atomic_drain_at_pin`: impl balance goes to 0; attacker receives full balance; second
    `new KommunitasDrain()` reverts (already initialized).
  - Exit tests: Quick KOM/WPOL -> `7011808269094596286` WPOL; Quick KOM/USDC -> `248704` raw USDC;
    Sushi KOM/WPOL -> `4046885127132407087` WPOL.
  - Gas estimate via `cast estimate --create`: **921,190** gas.
- **Path still reachable?** Yes. No pause, no upgrade (plain verified implementation, not a proxy),
  no role/allowlist/signature gate. Race risk: any caller can call `init()` first; live state confirms
  not yet taken.
- **Difference table (dossier vs live):**

| Item | Dossier claim | Live observation at block 99,932,000 / latest 99,935,764 | Difference |
|---|---|---|---|
| Owner/factory | 0 / 0 | 0 / 0 | none |
| KOM balance | 3,045,866,564,380 raw | 3,045,866,564,380 raw | none |
| Pinned block | 99,849,287 (2026-12-28) | 99,932,000 (2026-12-30T04:05:36Z) | +82,713 blocks, state unchanged |
| Codehash | verified source | `0x8b50ebca...`, 24,407 B exact_match | independently verified |
| KOM price used | $0.0003856718 → $11.75 gross | Polygon on-chain DEX price ≈ **$0.00001259** (QuickSwap reserves); DefiLlama returns $0.0005525 (CEX/aggregator) | **Dossier mispriced realizable exit ~30x**; on-chain sale = **$0.3777**, not $11.75 |
| Exit liquidity | "PancakeSwap LP on BSC and Polygon/BSC bridge liquidity; even a small swap leaves positive net" | Polygon QuickSwap pools hold 31.34M KOM / 7,244 WPOL etc; BSC new-KOM pool only 18.25M KOM / 3.133 WBNB and h24 volume 0; Kommunitas bridge `bridge()` burns on Polygon and `releaseKom()` on BSC is **onlyExecutor** with self-service disabled and 3–4 day manual processing | Dossier overstated liquidity and omitted manual counterparty gate |
| Profit | ≈$11.74 net, positive | Best permissionless net **$0.3582** (prefunded) / **$0.3155** (from ETH); below $5 | Dossier wrong by ~35x |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (funding + POL gas):** Across v3 SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`.
  Live `/suggested-fees` quote (raw in `evidence/bridge_quotes.json`): 10 USDC deposit, total relay
  fee **5,755 raw = $0.005755**, fill ~1 s, min deposit 500,143 raw (0.500143 USDC).
  Fallback: official Polygon PoS bridge (slower, higher fixed L1 gas) or CEX withdrawal to Polygon.
  Gas token POL is acquired by swapping a small part of the bridged USDC to POL on QuickSwap/Sushi
  (or bridge native POL via a route that supports it); ~$0.02 of gas is needed for the drain + swap.
- **Polygon → ETH (profit repatriation):** Across Polygon SpokePool `0x9295ee1d...` → Ethereum
  `0x5c7BCd6E...`. Live quote 1 USDC: total relay fee **16,877 raw = $0.016877**, fill ~7 s, min
  deposit 0.500143 USDC (`evidence/bridge_quotes.json`). Fallback: CCTP/USDC or official bridge
  (slower, more L1 gas), or retain USDC on Polygon.
- **Gas token acquisition:** POL via swap on Polygon inside the same funding operation; if the wallet
  already holds POL, funding cost is zero.
- **Net repatriated value (arithmetic):** gross optimized sale $0.377747 (`7.011808 WPOL ×
  $0.053873`); drain gas 921,190 + ~400k swap gas at 275 gwei = 0.3634 POL = $0.01957; Across fees
  $0.005755 + $0.016877; estimated L1 calldata gas ~$0.02 → **net $0.3155** from ETH treasury;
  **$0.3582** if already funded on Polygon. L1 gas is an estimate; even with all costs zero the gross
  $0.3777 is far below $5.

## 3. Private mempool / front-running

- **EVM route:** Polygon's 2026 **Private Mempool** routes transaction submission directly to elected
  block producers (paid tiers/request access; reads stay on normal RPC), and **bloXroute** offers
  `polygon_private_tx` on `api.blxrbdn.com` with an Authorization header (prepaid balance). Use a
  private RPC for submission and never send the drain deployment to a public RPC.
- **Exact private submission command:** sign locally with `PRIVATE_KEY` from env, then either point
  `submit.sh --broadcast` at `PRIVATE_RPC_URL` or submit the raw signed tx privately:
  `curl -X POST https://api.blxrbdn.com/ -H "Authorization: ${BLOXR_AUTH}" -H "Content-Type:
  application/json" -d '{"jsonrpc":"2.0","id":1,"method":"polygon_private_tx","params":{"transaction":"<raw_no_0x>"}}'`.
- **Copycat analysis:** `init()` is permissionless and the calldata/creation bytecode reveals the
  target. Any searcher who sees the tx in a public mempool can send their own initializer first and
  steal the KOM. Our deployment+init+forceMoveFund is atomic inside one tx, so once included no
  interleaving is possible; a competitor only wins by getting an earlier transaction included.
  Worst-case loss if front-run: only deployment gas (~$0.014), because our constructor reverts on the
  already-initialized implementation.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** **not needed / unnecessary**. The exploit requires **zero
  principal** — only deployment gas (921,190 gas ≈ 0.2533 POL ≈ **$0.0137** at 275 gwei, POL
  $0.05387). There is no loan to repay. Borrowing KOM would be strictly harmful (the implementation
  only holds 30,458.6656438 KOM; a KOM flashloan would have to be repaid plus fee, and the exploit
  adds no KOM). Even if a fee-free lender existed, it would not improve net.
- **Acquisition-only flashloan:** not applicable; no token acquisition is needed to call `init` and
  `forceMoveFund`.
- **LP / receipt / PT token flashloan:** not applicable. EventCenter/KOM here has no receipt or
  principal-token wrapper; QuickSwap/Sushi KOM LP tokens exist but there is no flash lender for them
  on Polygon that changes the economics, and borrowing LP tokens does not help initialize the sale.
- **Flashloan + collateralized loop:** not applicable; no collateral/debt position is created; the
  extracted asset is a one-time contract balance, so looping is impossible.
- **Cross-chain / non-atomic variant:** the drain itself is atomic on Polygon. Non-atomic parts are
  only funding (Across USDC) and optional off-chain migration/CEX; both add cost/time, not leverage.
- **Final determination:** **unnecessary** — capital is dust ($0.0137 deploy gas + ~$0.5–1 funding),
  no flashloan required or beneficial. `flashloan_feasible=false`, fee `$0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** if already funded with POL on Polygon, **~$0.014** gas. From an ETH
  treasury: Across min deposit **0.500143 USDC** + ~$0.02 L1 gas + ~$0.20 of that USDC swapped to POL
  for gas + $0.0058 Across fee ≈ **$0.75** total; well below the $500 wallet budget (shortfall $0).
- **Budget fit:** yes; capital is not the binding constraint. The binding constraint is **exit
  liquidity/price**, not capital.
- **Loopability:** **not loopable (0 loops)**. The vulnerability is a one-time uninitialized
  implementation whose entire KOM balance is drained on the first successful `init`. Once `init` is
  called, `initializer` is consumed and the implementation cannot be re-initialized; its balance
  becomes 0. There is no recurring stream, epoch, referral, or compounding mechanism. After the drain
  the only remaining action is exiting KOM once. Any future KOM accidentally sent to the same
  implementation is unrecoverable by a second init (the attacker-controlled factory is permanently
  set to the first caller, unless that caller calls forceMoveFund again).

## 6. Maximum profit and siblings

- **Live valuation and exit arithmetic (pinned block 99,932,000):**
  - Gross extracted: **30,458.6656438 KOM**.
  - QuickSwap KOM/WPOL `0xe0a1...`: reserves 7,244.473014567895 WPOL / 31,344,565.10004233 KOM;
    selling all 30,458.6656438 KOM → **7.011808269 WPOL × $0.05387294 = $0.377747**.
  - QuickSwap KOM/QUICK `0x082b...`: 0.049111145 QUICK × $7.573766 = **$0.371956**.
  - QuickSwap KOM/USDC `0xC4EA...`: **0.248704 USDC**.
  - Sushi KOM/WPOL `0xcE95...`: 4.046885127 WPOL × $0.053873 = **$0.218018**.
  - Uni V3 0.05% `0x61c9...` holds only 57.05 KOM / 0.0822 WPOL (~$0.004); Uni V3 1% `0x3CB7...`
    holds 39,629 KOM / 2.547 WPOL at a worse price; not meaningful liquidity.
  - **Best permissionless realizable gross = $0.377747** (all KOM into Quick KOM/WPOL; splitting
    across pools does not improve because the alternative pools have worse prices/thin quote reserves).
  - **Net:** $0.35817 pre-funded, **$0.31554** from ETH treasury.
- **What caps total:** on-chain KOM price **~$0.0000126/KOM** and ~$785 total QuickSwap pool liquidity;
  the 30,458 KOM balance is only ~0.1% of the KOM reserve in the deepest pool, so even the entire
  balance realizes <$0.40. The nominal $11.75–$16.83 requires abandoning the on-chain exit.
- **BSC after manual bridge:** KommunitasBridge on Polygon `0xf58489b6...` has `bridge()` live
  (`paused=false`) that burns caller KOM and emits `KomBridged`, but destination `releaseKom()` is
  `onlyExecutor`; Polygon proxy has `dstToken=0`, `dstBridge=0`, `executorNumber=0`, and the official
  migration page states self-service swap is disabled and requests are processed manually in 3–4 days.
  If released to BSC new KOM `0x3cD886...`, the only indexed pool
  `0xa8e9f3eC7DA538257aCdE903D9f628dAe586a31b` has 18,254,475.71 KOM / 3.133337 WBNB and h24 volume
  $0; selling 30,458.6656438 KOM yields 0.005206 WBNB × $455.408 = **$2.371** gross — still <$5.
- **CEX:** CoinGecko shows TokoCrypto KOM/USDT at **$0.00055298** (24h volume ~$159k) with nominal
  value ~$16.83, but this is not a permissionless on-chain bid; requires CEX account/KYC, verification
  that new BSC KOM deposit is supported, compliance review of exploited funds, and manual bridge.

### Sibling / duplicate table

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| `PublicGovSaleEmergency3` implementation (primary) | Polygon 137 | `0x3cD886...` | 30,458.6656438 KOM; uninitialized | permissionless **$0.358 net**; nominal $11–17 only via manual bridge+CEX | live, fork-proven; `evidence/polygon_pinned_state.json`, `fork_drain_test.log` |
| Same-hex address on BSC | BSC 56 | `0x3cD886...` | ERC1967Proxy KOM token, impl `0x1ec2f188...`, 8 decimals | $0 (not sale implementation) | distinct contract; `siblings_duplicates.json` |
| Kommunitas Vesting/other children | Polygon / BSC / Arbitrum | 336 enumerated in dossier recon | dust / initialized | 0 verified | dossier recon; not re-swept live (`UNVERIFIED.md`) |
| Other EX dossiers / reports | all | 416 `pocs/INDEX.csv` rows | n/a | no duplicate | only EX-369 matches Kommunitas/0x3cD886; no EX report overlaps |

## 7. Timing, locks and maturity

- **Gate:** none — `init()` + `forceMoveFund()` are permissionless and atomic any time. The only
  "timing" is winning the race against any other caller; state was still open at latest block
  99,935,764 (2026-12-30 ~05:20Z).
- **Maturity / lock:** none; no funds locked by the exploit, `maturity_days=0`, `maturity_date=""`.
- **Alternative manual route timing:** if the drained KOM is burned through KommunitasBridge, the BSC
  `releaseKom` depends on a Kommunitas executor; official page says 3–4 days, valid until 31 July
  2027. That is an off-chain counterparty process, not a deterministic maturity, and even at maturity
  BSC DEX value is ~$2.37.
- **Dated execution calendar (if someone executes):** T0 = deploy atomic `KommunitasDrain` through
  private mempool (same block/next block); T0+~1 block = swap KOM→WPOL/USDC on QuickSwap; T0+~1 min =
  swap WPOL→USDC; T0+~7 s–minutes = Across USDC Polygon→Ethereum. If manual migration attempted:
  T0 burn via bridge() → T+3–4 days team release on BSC → BSC DEX or CEX (KYC). No lock >24h for the
  permissionless path.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: implementation upgraded/changed or already initialized | L | H | Codehash exact_match + owner/factory/slot0 preflight; abort on mismatch | Low; race remains |
| Smart contract: `init` staticcall decodes fake factory getters; revert on missing getter | L | L | Fork-proven FakeGovFactory with complete IGovFactory view surface; constructor atomic reverts all on failure | Low |
| Market: KOM exit price/liquidity collapses or is far below dossier mark | H | H | Live reserves checked; best exit $0.378 gross; do not count CEX/NAV mark as cash | Decisive blocker; realized <$1 |
| Execution: gas spike / RPC failure / deployment revert | L | L | 921k gas estimate, 275 gwei pin gas ≈ $0.014; preflight; private RPC retry | Low |
| MEV / copycat: another caller initializes implementation first | M | H | Atomic deployment; private mempool/bloXroute; abort if owner/factory non-zero | Race risk; only gas lost on revert |
| Bridge / funding: Across failure, L1 gas spike, min deposit | L | L | Across 7s/1s quotes; official bridge fallback; only ~$1 at risk | Low cost, no economic upside |
| Regulatory/legal: MEV/drain classification, CEX KYC/AML freeze | M | M | Permissionless public contract; no KYC in on-chain path; avoid CEX/manual route | CEX route not viable/reliable |
| Counterparty/admin: Kommunitas team controls manual bridge/CEX processing | H | H | Do not rely on manual bridge; on-chain DEX path independent | Blocks value >$0.38 |
| Worst-case loss: gas only (~$0.014) if already funded; ~$0.75 if funding from ETH; manual bridge burn could strand 30,458 KOM worth ~$0.38 on-chain (or ~$16 nominal if CEX ever accepts) | M | L/M | Guarded dry-run; abort checks; do not call manual bridge unless team commits | Bounded by gas/funding on permissionless path |

## 9. Execution package

- **Files:** `broadcast/src/KommunitasDrain.sol` (atomic outer launcher + `FakeGovFactory`),
  `broadcast/script/Drain.s.sol` (guarded Forge script), `broadcast/test/KommunitasLive.t.sol`
  (5 fork tests at pin), `broadcast/unsigned_tx.json` (unsigned creation tx template, gas estimate),
  `broadcast/submit.sh`, `broadcast/run.sh`, `broadcast/README.md`, `broadcast/foundry.toml`,
  `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/`.
- **Env vars (names only):** `PRIVATE_KEY`, `POLYGON_RPC_URL`/`RPC_URL`, `PRIVATE_RPC_URL`,
  `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT`.
- **Exact commands:** `cd .../EX-369-kommunitas-uninit-govsale/broadcast; set -a; . ../../../../.env;
  set +a; export RPC_URL=<Polygon RPC>; export PRIVATE_KEY=<from env>; ./run.sh --dry-run` (default
  dry-run runs pinned fork tests + script preflight; no broadcast). Broadcast after review:
  `export PRIVATE_RPC_URL=<private Polygon RPC>; export CONFIRM_BROADCAST=YES;
  export ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT; ./submit.sh --broadcast`.
- **Preflight / expected output / abort conditions:** see `broadcast/README.md`; dry-run output is
  `evidence/broadcast_dryrun.log` (5 tests pass, `sale_impl_KOM_balance_raw: 3045866564380`,
  `dry_run_caller_KOM_received_raw: 3045866564380`). Abort on chain id !=137, codehash mismatch,
  owner/factory != 0, balance <30,000 KOM, or missing confirmation envs/private RPC.
- **Simulation / fork evidence:** `evidence/fork_drain_test.log`,
  `evidence/broadcast_dryrun.log`, `evidence/calculations.json`.
- **Private-mempool submission:** Polygon Private Mempool / bloXroute `polygon_private_tx` (see §3
  and README for exact command).
- **Rollback / exit plan:** atomic constructor means failure reverts everything (only gas lost). After
  success, KOM is in deployer wallet; exit via QuickSwap KOM→WPOL/USDC (7.01 WPOL / 0.2487 USDC) or
  accept the manual/CEX path risks. If front-run, tx reverts and loses ~$0.014 gas only.

## 10. Verdict and reasoning

- **NO-GO (category `no_go`).** Decisive live numbers at block 99,932,000: drain is live and works
  (30,458.6656438 KOM), but the only permissionless on-chain exit yields **$0.3777 gross / $0.3155
  net from ETH treasury** (or $0.3582 if pre-funded), far below the **$5** GO threshold. The dossier's
  **$11.75** relies on a wrong KOM mark (Polygon DEX ≈$0.0000126 vs dossier $0.0003857; DefiLlama
  aggregator $0.0005525 reflects CEX/cross-chain marks) and on an unverified "bridge liquidity" claim.
- **Secondary blockers:** the official bridge is manual (burn on Polygon; BSC `releaseKom` is
  `onlyExecutor`; self-service disabled; 3–4 day team process), and the only BSC new-KOM pool returns
  ~$2.37 gross for the whole balance; CEX exit (~$16.83 nominal) needs KYC and manual bridge; anyone
  can `init()` first, and KOM is not held by any verified flashloan/repay mechanism (no principal
  needed anyway).
- **What would flip the verdict:** (a) a permissionless Polygon DEX/market where 30,458 KOM sells for
  ≥$5 net (KOM price ≥ ~$0.00018 with depth), or (b) Kommunitas enabling permissionless/on-chain
  bridge release AND either BSC pool price/depth or an accepted CEX route giving ≥$5 net after all
  costs, or (c) written team commitment to process the 3–4 day migration and verified CEX acceptance —
  in case (b)/(c) it would be `maturity_gated` (3–4 days, nominal $11–17) or `capital_gated` if
  operational/legal hurdles are quantified.
- **Residual caveats for parent:** exhaustive re-sweep of 336 other Kommunitas children was not
  re-run (`UNVERIFIED.md`); confidence is MEDIUM because the only route to >$5 is off-chain and
  unverified, while the permissionless NO-GO blocker is high-confidence.

## 11. Evidence index

- `evidence/polygon_pinned_state.json` — 53 raw JSON-RPC calls at block 99,932,000 (header, code,
  codehash, owner/factory, KOM balance, pool reserves/balances, bridge state, Uni V3 pools).
- `evidence/latest_crosscheck.json` — latest read at block 99,935,764 confirming still uninitialized
  and balance unchanged.
- `evidence/kommunitas_impl_sourcify.json` — Sourcify v2 exact-match verified source/metadata.
- `evidence/kommunitas_bridge_sourcify.json` — verified KommunitasBridge implementation source.
- `evidence/fork_drain_test.log` — 5/5 fork test output at block 99,932,000.
- `evidence/broadcast_dryrun.log` — guarded dry-run output (no tx broadcast).
- `evidence/calculations.json` — exact gross/net arithmetic, pool quotes, BSC/CEX comparisons.
- `evidence/bridge_quotes.json` — Across live quotes ETH↔Polygon USDC (raw responses).
- `evidence/prices_and_venues.json` — DEX/CEX/venue notes and manual bridge facts.
- `evidence/defillama_prices.json`, `coingecko_tickers.json`, `dexscreener_polygon_kom.json`,
  `geckoterminal_bsc_kom.json`, `geckoterminal_polygon_kom.json` — raw market reads.
- `evidence/siblings_duplicates.json` — 416-row INDEX overlap check and sibling table.
- `evidence/UNVERIFIED.md` — exact blockers for off-chain/manual bridge, CEX, other children, private
  mempool access, and L1 gas estimate.
