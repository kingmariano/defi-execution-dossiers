# EX-62 — Alt Fun — HyperEVM (chain 999)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:35:10Z (HyperEVM pin 54,538,575; head 54,540,176)
**Dossier:** `extractables/conditional/EX-62-alt-fun-direct-mint-preseed-subsidy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`Bonding.finalizeGraduation` still has the 1-bp direct-mint fallback
(`DIRECT_MINT_PRESEED_BPS = 1`, threshold `$9,000`, same deployed codehash at pin
54,514,660 → live 54,538,575) and the exact-source harness reproduces a bounded
pre-seed LP subsidy: **1 bp of `ltFromPair`**, i.e. **0.0001 × curve USD value** =
**$0.90 max at a $9,000 graduation** (the harness's rate-pumped $14,400 state gives
**$1.44**, not the dossier's $0.72 at 1:1). But live there are **zero `Graduating`
tokens**, 7,707 curve tokens max out at **$1,119.66** (NOPONS, 12.4% filled) versus
the **$9,000** threshold, `pairCount = 7,991` unchanged, zero launch/graduating/
graduated events in the 25,516-block pin→head window, and the latest graduation was
**2026-12-15 19:57Z** (~6.2 days ago). Buying NOPONS from 12.4% to $9,000 costs
~**$7,940 USDC** and loses ~**$2,300** after locked LP migration to win ≤$0.90.
Even if a future graduation appeared, the payout is **<$5** and bridge round-trip
fees (~$0.14) eat ~16%; forcing the gate is absurd. **Expected net now = $0;
theoretical max per graduation = $0.90; NO-GO.**

## 1. Dossier re-derivation against live state

**Chain / pins.** HyperEVM mainnet, chain ID **999**. Dossier pin **54,514,660**
(`0x94ecb578...`, 2026-12-21T18:36:46Z). Fresh pin **54,538,575**
(`0x4933186032e7f8cb054953efd6568920385ff6f0163b1ea78ef2debc07b2ebbf`,
timestamp `1797901729` = 2026-12-22T01:08:49Z, baseFee 100,000,000 wei = 0.1 gwei,
gasLimit 3,000,000, gasPrice 100,000,000 wei). Head at check **54,540,176**
(`0x736263b3...`, 2026-12-22T01:35:03Z). Headers `evidence/block_headers.json`;
raw calls `evidence/rpc_reads.json`.

**Addresses / code (live pin; `evidence/code_hashes.json`; all unchanged from dossier pin):**

| Role | Address | Code size / keccak256 |
|---|---|---|
| Bonding proxy | `0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB` | 163 B / `0x97b6d3ad...db72f4` (ERC-1967 proxy; impl slot `0xa86c...80Ec`) |
| Bonding implementation | `0xa86c98783D2ed24075BD22A699EFaf44941580Ec` | 24,418 B / `0x0995ad17...838098` |
| Zap proxy / impl | `0x693F12E9E6B35b34458793546065E8b08e0299d6` / `0xf457a883284851b1d92C07A098c2903B4D86c571` | proxy 163 B / `0x97b6...`; impl 12,972 B / `0x940d48c0...d25561` |
| Factory | `0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC` | 4,980 B / `0x413e5af3...8bf8ff2` |
| Curve Router | `0x70c7eC6f85B960379b7ee60Af72E0f419d915878` | 5,573 B / `0xdf835606...fb9e8d5` |
| LPLock proxy / impl | `0x8Deb9603d5F31471E993c23f73E4bDdB702a7476` / `0x5D4886E94160677C029Fcdb0e7c0734EBFA2B12f` | proxy `0x97b6...`; impl 3,904 B / `0x0015899f...7bfef9f` |
| FeeVault proxy / impl | `0xb4894380282533A86cb241145fac54AaAc995F18` / `0xEBE048d9478d2e6B9EDebb5030928326Af9BEfa2` | proxy `0x97b6...`; impl 6,523 B / `0xc563fc45...dffb692` |
| Token impl | `0xfbEc3D3c42427Dc2c08A2401e53758F02cecB540` | 5,454 B |
| Owner Safe 3/4 | `0xA9117ef9cDd376087e0847d1D10E915EABbf8a43` | owner of Bonding/Zap/FeeVault, feeTo |
| USDC | `0xb88339CB7199b77E23DB6E890353E22632Ba630f` | canonical HyperEVM USDC (6 dp) |
| BounceTech GlobalStorage | `0xa07d06383c1863c8A54d427aC890643d76cc03ff` | factory `0x65a3...9259`; minTransactionSize `10,000,000` ($10) |
| HyperSwap V2 factory / router | `0x724412C00059bf7d6ee7d4a1d0D5cd4de3ea1C48` / `0xb4a9c4e6...1240a` | `getPair` live; WHYPE `0x5555...5555` |

**Live state at pin 54,538,575 (`evidence/state_live_pin.json`, `rpc_reads.json`):**
- `graduationThresholdUsd() = 9,000,000,000,000,000,000,000` ($9,000e18);
  `DIRECT_MINT_PRESEED_BPS() = 1`; `getRouters() = [Zap]` (only Zap authorized);
  `Factory.pairCount() = 7,991` (same as dossier pin and head).
- `Zap.buyFeeBps = 75`, `sellFeeBps = 75`, `creatorFeeBps = 3333`,
  `minUsdcAmount = 10,000,000` ($10); `BounceTech.minTransactionSize = 10,000,000`
  ($10); `FeeVault` USDC balance `12,487,572,319` (12,487.57 USDC; backed).
- **No Graduating tokens:** live API `GET /api/v1/tokens?status=graduating&limit=100`
  → `status: success, data: [], dataSource: live` (`evidence/altfun_graduating_api.json`).
  API active list 7,804 rows = 7,707 `curve` + 97 `graduated`; `pendingGraduation: true`
  count 0; latest `graduatedAt = 2026-12-15T19:57:00Z`; max curve
  `curveFilled = 12.4066%`, max `curveRaisedUsd = $1,116.596962` (NOPONS
  `0x56bef6fe79ea2F83D2b833f89E02594b62c00000`). `evidence/altfun_api_stats.json`,
  `altfun_top_curve_tokens.json`.
- On-chain event scan 54,514,660..54,540,176 (official RPC, 1,000-block chunks;
  max block range 1,000) for `TokenLaunched` `0xfbc220...`, `TokenGraduating`
  `0x7e6830...`, `TokenGraduated` `0x76a119...`: **0 events** (`bonding_recent_logs.json`).
- NOPONS at pin via official RPC for precompile views (publicnode archive reverts
  `PrecompileLib__L1BlockNumberPrecompileFailed`): `isTrading = true`,
  `isGraduating = false`, `canGraduate = false`;
  pair `0xb6bec808...4e71` reserves `tokenReserve = 870,719,469.758653422556057131`
  tokens, `assetReserve = 3,445.426574452896880299` LT, `k = 3.0e48`,
  `TOTAL_SUPPLY = 1e27`, `virtualLtReserve = 3,000 LT`, `realLtRaised =
  445.426574452896880299` LT, LT `PONS1S` (1x short, 18 dp) `exchangeRate =
  2.513691295799475284` → **$1,119.664903** raised; `previewLtUntilGraduation =
  3,134.320034778443` LT → **$7,878.712990** additional to reach $9,000.
  If graduated now: `ltFromPair = 445.426574 LT`, `tokensForLP =
  112,567,074.741862850494412659` tokens, 1-bp `reserveToken = 11,256.707474`
  tokens, subsidy = **$0.111966**.

**Bug path in deployed code (source equivalence `evidence/source_equivalence.md`,
`equivalence_report.json`; source `Bonding.sol`, `Pair.sol`, `Factory.sol`):**
- Current Bonding impl 24,418 B normalized-equal to Guardian `src/Bonding.sol` commit
  9b83b55 + owner-only `adminTransferCreator`; Zap impl 12,972 B normalized-equal to
  `Zap.sol`; FeeVault/LPLock/Token/Router/Pair normalized-equal; Factory source
  byte-identical except embedded Pair metadata hash (32-byte diff). Verified at pin
  54,514,660 by `/tmp` independent rerun of `AltFunForkTest` (2/2 pass,
  `evidence/live_fork_test.log`): proxy impl slots, router owner Safe, pairCount 7991,
  FeeVault backed (`12,486.266579 USDC >= 12,367.357912 + 118.908667`), unauthorized
  calls revert.
- In `Bonding._seedUniswapV2Direct`, when HyperSwap pair `totalSupply() > 0` it calls
  `_seedRebalancing`. If **both** stored reserves are within 1 bp of LP-bound targets:
  `reserveToken * 10000 <= tokensForLP * 1` and
  `reserveLT * 10000 <= ltFromPair * 1`, it calls `_seedDirectMint`: transfer full
  `(tokensForLP, ltFromPair)` and `pair.mint(LPLock)`. V2 `mint` uses
  `min(amount0*S/r0, amount1*S/r1)` against pre-seeder LP `S`, so an attacker who
  seeds `reserveToken = floor(tokensForLP/10000)` and `reserveLT = 1 wei` retains a
  1/10001 share of the over-funded LT arm; fair-value subsidy is bounded by
  **1 bp × `ltFromPair`** (= 1 bp × curve USD value at graduation). Outside the band
  `_seedRebalancing` rebalances via direct `pair.swap` / router `addLiquidity` and the
  pre-seeder gets no donation (fuzz negative control).
- **Independent exact-source harness rerun (`evidence/local_poc.log`):**
  - `test_POC_direct_mint_subsidy_bound` PASS: `tokensForLP =
    207,606,520.1998399136548033`, `ltFromPair = 7,200.5 LT`, depositValue =
    0.72005 LT, claimValue = 1.440027992 LT, subsidy = 0.719977992 LT.
  - Harness `setUp` buys 7,200 LT at rate 1 then `_ratePumpForStagedGraduation()`
    sets rate = **2 USD/LT** → `ltFromPair` USD value = **$14,400.1**; subsidy USD =
    **$1.439956** (dossier's "$0.72 at 1:1" is wrong by 2× because it ignored the
    rate pump; production threshold $9,000 gives $0.90).
  - Negative/positive controls: `testFuzz_graduation_preseed_never_profits_never_bricks`
    (200 runs rerun; 1000 dossier) PASS; known-positive roundtrip/curve-drain controls
    PASS; fixed/expected Zap roundtrip negative.

**Fork / live execution limitation.** BounceTech LT `exchangeRate()` calls a HyperEVM
precompile not implemented by revm; local forge fork of `exchangeRate`/`canGraduate`
reverts `PrecompileLib__L1BlockNumberPrecompileFailed` (publicnode archive also).
Full live fork execution of `Zap.buy`/`finalizeGraduation` is therefore **UNVERIFIED**;
we used node `eth_call` at pin/head for precompile views, exact-source equivalence +
harness for behavior. This does not affect the NO-GO: even assuming the bug works
exactly as the exact-source harness proves, the max payout at $9,000 is $0.90 < $5
and no live Graduating token exists.

**Difference table (dossier vs live):**

| Claim | Dossier (pin 54,514,660 / harness) | Live (pin 54,538,575 / head 54,540,176) | Difference |
|---|---|---|---|
| Bonding/Zap/Factory etc. code hash | pinned | unchanged through head; fork 2/2 pass | no change |
| `DIRECT_MINT_PRESEED_BPS` | 1 | 1 | unchanged |
| threshold | $9,000 (`9,000e18`) | `9,000e18` | unchanged |
| `pairCount` | 7,991 | 7,991 (pin & head) | unchanged (no launches) |
| live Graduating tokens | dossier says timing race to pre-seed before `finalizeGraduation` | **0** live API rows; 0 recent `TokenGraduating` events | no eligible token now |
| max curve value | not measured live; dossier says scales ~1bp of ltFromPair at ~$9k | **$1,119.66** (NOPONS, 12.4% filled) vs $9,000 | needs ~$7,878.71 new value / 8× |
| harness subsidy USD | claims ~$0.72 at mock 1:1 LT/USD | **$1.439956** (rate pumped to 2 USD/LT; ltFromPair value $14,400.1) | dossier mispriced by 2× |
| production max subsidy at threshold | "~$0.72 ... tracks ~1bp ... ~$9,000" (ambiguous) | **$0.90** exact (`0.0001 × $9,000`); net after 75bps sell/swap fees ~$0.75–0.85 | still **<$5** |
| `LPLock` / FeeVault / roles / owner | pinned roles | owner Safe 3/4, FeeVault backed, routers=[Zap], `minTransactionSize=$10`, `minUsdcAmount=$10` | unchanged; min acquisition floor $10 verified |
| latest graduation | not given | **2026-12-15T19:57:00Z** (HYPEZEC) | ~6.2 days of no graduations |
| "positive-net secondary finding" | promoted EXTRACTABLE LOW | positive-net only if a token graduates; current live path blocked by no Graduating token + <$5 cap | **NO-GO** by campaign <$5 rule |

## 2. Cross-chain funding and repatriation (ETH treasury)

Full route table/quotes `evidence/funding_exit_routes.md`, raw `evidence/bridge_quotes.json`.

- **ETH → HyperEVM:** Relay live quote: 0.01 ETH ($14.79) → **0.2279186925 HYPE**
  ($14.68), fee relayer 0.0000344744 ETH + L1 gas 0.0000037122 ETH = **$0.1110**
  (0.75%), ~2 s, minOut 0.2233603187 HYPE, 1.99% slippage; deposit to
  `0x4cd00e387622c35bddb9b4c962c136462338bc31` on chain 1. Fallback: Ethereum/Arbitrum
  USDC → Hyperliquid legacy bridge `0x2df1c51e09aecf9cacb7bc98cb1742757f163df7` on
  Arbitrum (min **5 USDC**, <1 min; send less = lost) or Circle CCTP preferred;
  move HyperCore USDC/HYPE to HyperEVM via CoreDepositWallet
  `0x6b9e773128f453f5c2c60935ee2de2cbc5390a24` / system `0x2000...0000` (USDC) and
  `0x2222...2222` (HYPE); CEX fallback.
- **HyperEVM → ETH:** Relay 0.01 HYPE → **0.0004157817 ETH**, fee $0.026667 (4.54%),
  ~4 s, minOut 0.0003974874 ETH; 0.001 HYPE → 0.0000264629 ETH, fee $0.0250 (39.24%).
  Fallback Hyperliquid withdrawal to Arbitrum USDC (3–4 min, min 5 USDC) then
  Arbitrum→Ethereum Relay/CEX.
- **Gas token acquisition:** native HYPE. Either receive HYPE via Relay 1→999 above
  (0.01 ETH for 0.228 HYPE; gas at 0.1 gwei, 2.25M exact-source POC = 0.000225 HYPE
  ≈ **$0.0145**), or swap USDC→HYPE on HyperSwap V2 pair
  `0x3212945caaeeb8b9294fff87b191f8df7c7e8641` / router `0xb4a9c4e6...1240a`.
- **Net repatriated value:** best-case gross subsidy $0.90 − Relay round-trip
  $0.11+$0.03 − sell/swap ~$0.02 = ~**$0.74**; below $5. No live trigger; forcing
  it loses ~$2,300. No economical ETH→HyperEVM→ETH funding.

## 3. Private mempool / front-running

- **HyperEVM:** Hyperliquid L1 with permissioned validator/sequencer set; **no public
  mempool** and no documented Flashbots Protect / MEV Blocker / bloXroute / Merkle /
  Titan private endpoint for chain 999. Submit directly to official RPC
  `https://rpc.hyperliquid.xyz/evm` (default `BROADCAST_RPC_URL`) or own node. No
  public pending-tx front-running surface; RPC/sequencer sees submissions.
- **Keeper race:** `finalizeGraduation` is permissionless; alt.fun keeper calls it
  within ~60 s of `TokenGraduating`. Attacker must pre-seed the HyperSwap pair before
  finalize; `ACTION=preseed` then `finalize`; if keeper finalizes between them, the
  attacker's LP already exists and can be burned (`ACTION=burn`), subsidy not lost.
- **Copycat:** HyperEVM has no public mempool; if another searcher observes the
  pre-seed tx, they would need to pre-create the pair and put reserves within 1 bp of
  target before finalize; preseed is one or two transactions and can be raced only by
  ordering; max gain <$1.5 makes MEV competition negligible but possible. The
  exact-source script includes `pair.totalSupply()==0` guard so two pre-seeders cannot
  both mint the 1-bp band cleanly.

## 4. Flashloan feasibility

- **Atomic flashloan of tokens (`tokensForLP/10000`):** **impossible** — these are
  arbitrary launched microcap tokens with no lending/flashloan market; no Aave/Balancer/
  Morpho/Euler listing for them; cannot borrow the token leg atomically.
- **Atomic flashloan of 1 wei LT / USDC to mint LT:** technically unnecessary/irrelevant:
  LT is $2.5/LT and 1 wei is dust; BounceTech mint minimum $10; if you borrow $10 USDC
  to mint LT you still need the pre-existing token leg; there is no token flashloan.
  No atomic full path exists because the token must be acquired before/around the
  graduation trigger and held in the preseed; non-atomic acquisition required.
- **Acquisition-only flashloan (USDC for token buy / LT mint):** possible in principle
  if a HyperEVM USDC lender offers flashloans (none needed: capital is only ~$20,
  mostly recoverable; verified no flashloan market dependency required). But token leg
  cannot be flash-borrowed; acquisition is non-atomic. Could use own ~$21.
- **LP/receipt/PT token flashloan:** no receipt/PT for ungraduated launch tokens; LP
  doesn't exist before preseed; not applicable.
- **Collateralized loop / non-atomic substitute:** no loop; per-graduation bounded
  subsidy ≤$0.90; collateralized borrowing for $20 capital unnecessary; best non-atomic
  funding is own $20 USDC + gas (bridge ~$0.11) — under $500 but not economic.
- **Verdict:** flashloan unnecessary (capital dust ~$21) and atomic impossible
  (unborrowable launched token); any USDC flashloan fee/gas would exceed $0.90.
  No provider/asset/fee required; if a future token is Graduating, pre-held token +
  1 wei LT is sufficient; **flashloan_feasible=false, fee=$0**.

## 5. Minimum capital and loopability

- **All-in minimum (hypothetical future eligible token):** token acquisition via Zap
  min $10 USDC (buy ≥ reserveToken tokens; reserveToken value at $9k graduation ≈
  $0.90 but min trade $10), plus BounceTech LT mint min **$10 USDC** to obtain 1 wei LT
  (no HyperSwap LT market guaranteed; minTransactionSize $10), plus gas ~$0.015–$0.02,
  plus Relay HYPE funding/return fees ~$0.14–$0.20 → **~$21.5 all-in minimum**.
  Using the quoted 0.01 ETH ($14.79) HYPE leg plus separate USDC funding means
  ~$35 up-front (leftover HYPE mostly recoverable). **Fits $500**;
  no capital shortfall; binding constraint is **no live trigger + upside <$5**.
- **Loopability:** not loopable. Binding limit = one bounded ~1-bp subsidy per
  graduation; each new token requires separate token holding/pre-seed and a future
  third-party buy/LT appreciation to graduate. No live tokens near threshold; zero
  Graduating; current max curve $1,119.66 vs $9,000. loops=0. Stop condition: no
  graduatable token or computed subsidy ≤ gas/fees.

## 6. Maximum profit and siblings

- **Current live expected net = $0** (zero Graduating tokens; `canGraduate=false` for
  NOPONS and all 7,707 curve tokens; no trigger).
- **Optimized theoretical max per graduation at threshold:**
  `subsidy = 1 bp × ltFromPair × rate = 0.0001 × $9,000 = $0.90` gross; after Zap
  75-bps sell + HyperSwap 0.3% + BounceTech redeem fee (unverified) net ~$0.75–$0.85.
  Harness at rate-pumped $14,400: **$1.439956** gross. Both **<$5**.
- **Forcing graduation on current top token NOPONS** (`evidence/calculations.md`):
  need +3,134.97 LT ≈ $7,880.34 net ($7,939.88 gross with 75-bps fee); buying yields
  ~414.82M tokens; at graduation pool has ~248.06M tokens / 3,580.39 LT; selling
  414.82M tokens back returns ~2,240.57 LT ≈ $5,632.10 ($5,589.86 after 75-bps sell
  fee) → **loss ~$2,308–$2,350** for a $0.90 subsidy. Not viable.
- **Caps:** threshold/gate ($9,000), 1-bp band, no Graduating tokens, <$5 cap,
  bridge/gas fees, locked protocol LP.

**Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Alt Fun Bonding / NOPONS (top curve) | HyperEVM | Bonding `0xb688...2FcB`; NOPONS `0x56be...0000` | curve value $1,119.66; pair LP none (not graduated) | $0 now; $0.112 if graduated now; $0.90 max at $9k | curve, 12.4% filled, canGraduate=false | `state_live_pin.json`, `nopons_calc.json`, API |
| Alt Fun all 7,707 curve tokens | HyperEVM | Factory pairCount 7,991 | max curve value $1,116.60 (API) vs $9,000 | 0 live; ≤$0.90/theoretical graduation | none Graduating; latest graduation 2026-12-15 | `altfun_api_stats.json`, `bonding_recent_logs.json` |
| Alt Fun 97 graduated tokens | HyperEVM | latest HYPEZEC `0x2D6d...0000` | post-grad pools already seeded/LP locked | 0 (bug only at finalize) | graduated; subsidy already passed | `altfun_top_curve_tokens.json`, fork source |
| Same code on other chains | n/a | none found | n/a | 0 | single-chain HyperEVM deployment; no other chain found in DefiLlama/address recon | dossier + addresses/alt-fun.json |
| Other EX dossiers overlap | n/a | EX-01..EX-83 | n/a | n/a | no duplicate for Alt Fun; EX-51 fan.fun is HyperEVM but distinct protocol/contracts; grep found only EX-62 | `grep -Ril alt-fun extractables/` |

## 7. Timing, locks and maturity

- **Gate:** no deterministic gate. To realise the bug, a token must be in
  `Lifecycle.Graduating` (phase 1 done, `pendingGraduation` populated) before
  `finalizeGraduation`; currently 0 tokens. Alternatively a curve token must reach
  `canGraduate == true` (threshold $9,000 or all curve tokens sold); max live is
  $1,119.66, requiring $7,878.71 of added LT value (or ~8× LT appreciation, e.g.,
  NOPONS PONS1S 1x short underlying drop ~87.5%; not triggerable permissionlessly
  without spending ~$7,940). `triggerGraduation` is permissionless once `canGraduate`
  is true; finalize is permissionless and keeper-driven within ~60 s.
- **Maturity/locks >24h:** none intrinsic once Graduating; if waiting for LT
  appreciation/buyers, gate is unknown/indefinite (now >6.2 days since last
  graduation). No dated maturity; `maturity_days=0`, no expected date. Ways to
  shorten: none economic; buying to threshold loses ~$2.3k; waiting for third-party
  flow is not controllable.
- **Dated execution calendar (if a future token becomes Graduating):**
  T0 pre-acquire `floor(tokensForLP/10000)` tokens (via Zap min $10) + ≥1 wei LT
  (BounceTech min $10) and HYPE gas; T0+0 observe `TokenGraduating`/call
  `triggerGraduation`; T0+same block (or next) `preseed` HyperSwap pair with
  reserveToken + 1 wei LT and `pair.mint(caller)`; T0+same/next `finalizeGraduation`
  (or keeper does it); T0+next `pair.burn(caller)` → sell tokens into pair for LT →
  `Zap.sell`/redeem LT to USDC → bridge USDC/HYPE to Ethereum (Relay ~4 s) → ETH;
  no >24h lock. Current state: calendar stops at T0 because no eligible token.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: no live Graduating token / gate not triggerable | H | H | monitor API/logs; canGraduate check; run.sh aborts if not eligible; preflight prints NO-GO | H: decisive blocker now |
| Smart contract: pre-seed LP theft/loss if pair already has LP or rebalance path taken | M | M | script requires pair totalSupply==0; band check is contract logic; negative fuzz proves outside band no profit | L: 1 wei LT/token dust at risk |
| Smart contract: upgrade/pause by owner Safe (UUPS, 3/4 Safe) or BounceTech mint pause | L | H | live codehash checks in run.sh; owner Safe verified; monitor | M: trusted admin can change rules |
| Market: token/LT price moves, LT redemption buffer/liquidity, 12.4% curve needs 8× appreciation | H | H | exact reserve math; previewLtUntilGraduation; do not force graduation | H: wait indefinite; loss ~$2.3k if forced |
| Execution: HyperEVM precompile unsupported by revm; local forge fork fails; gas/block limit 3M | H | M | use node eth_call for precompile reads; exact-source equivalence; `cast send` alternative; preflight checks chain/code; dry-run catches | M: full live finalize unverified (UNVERIFIED) |
| MEV/front-running/keeper race: keeper finalizes within ~60s; copycat pre-seeds pair first | M | M | preseed before/with trigger; HyperEVM no public mempool; direct RPC; burn LP after keeper finalize | M: ordering/race, max gain <$1.5 |
| Bridge: Relay/Hyperliquid bridge fee/min/delay; USDC bridge min 5; small HYPE quotes fixed fee | M | L | live quotes saved; fallback Hyperliquid bridge/CCTP/CEX; only ~$20 capital | L: fees eat ~$0.14 of $0.90 |
| Regulatory/legal: permissionless LP seed/subsidy; launchpad/perp regulatory status; KYC if CEX | L | M | on-chain public permissionless; no victim action; read-only; no broadcast | L: small, but legal risk dominates micro profit |
| Counterparty: BounceTech LT/GlobalStorage, HyperCore precompile/validator dependence, alt.fun keeper | H | M | direct node calls; min tx/size checks; if LT paused/insolvent, path fails | M: external dependency for live execution |
| Worst-case loss: ~$21.5 all-in (10 USDC token + 10 USDC LT + gas ~$0.02 + bridge ~$0.14–$0.20); if 0.01 ETH HYPE buffer from Ethereum, ~$35 up-front mostly recoverable HYPE; gas if forced-graduation attempt ~$0.02 | M | M | default dry-run; NO-GO gate; double confirmation; never expose key | M if user ignores NO-GO; still <$500 |

## 9. Execution package

Files in `broadcast/`: `README.md` (exact commands/env names/addresses/expected
output/abort conditions/explorer links/private-mempool/MEV route/bridge routes/
rollback), `run.sh` (preflight + chain-id 999 + codehash + threshold/bps/min checks +
lifecycle/subsidy + dry-run default + double confirmation), `submit.sh` (delegates
`run.sh --broadcast`), `foundry.toml`, `script/EX62AltFunPreseed.s.sol` (no-dependency
Foundry script with `vm.startBroadcast(pk)` for plan/preseed/trigger/finalize/burn/full;
plan read-only local fork dry-run), `unsigned_tx.json`, `calldata.txt`.

Exact commands (copy-paste; full detail README):

```bash
cd execution-campaign/reports/EX-62-alt-fun-direct-mint-preseed-subsidy/broadcast
export RPC_URL="<hyperevm-mainnet-read-rpc>"
unset TOKEN_ADDRESS
./run.sh --dry-run                    # default; no PRIVATE_KEY; prints NO-GO
TOKEN_ADDRESS="0x56bef6fe79ea2F83D2b833f89E02594b62c00000" ./run.sh --dry-run
# Broadcast (NOT RECOMMENDED / NO-GO; only for future Graduating token):
export PRIVATE_KEY="<attacker-key-in-env>"
export BROADCAST_RPC_URL="https://rpc.hyperliquid.xyz/evm"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_GO"
TOKEN_ADDRESS="<graduating-token>" ACTION=preseed ./run.sh --broadcast
TOKEN_ADDRESS="<graduating-token>" ACTION=finalize ./run.sh --broadcast
TOKEN_ADDRESS="<graduating-token>" ACTION=burn ./run.sh --broadcast
# or TOKEN_ADDRESS="<graduating-token>" ACTION=full ./run.sh --broadcast
```

Preflight checks/aborts: chain id ≠ 999, codehash mismatch (BondingProxy/ZapProxy/
Impls/Factory/Router), threshold ≠ 9,000e18, `DIRECT_MINT_PRESEED_BPS != 1`,
minUsdcAmount/minTransactionSize mismatch, missing env/double confirmation, broadcast
RPC chain id; script aborts on no token/not eligible/pair already has LP/caller lacks
token or 1 wei LT. Dry-run runs local fork `ACTION=plan`; with NOPONS it catches the
HyperEVM precompile revert and emits
`CAN_GRADUATE_UNAVAILABLE: HyperEVM precompile unsupported by local revm` (no broadcast).
Evidence logs: `evidence/local_poc.log`, `evidence/live_fork_test.log`,
`evidence/state_live_pin.json`, `evidence/nopons_calc.json`. Private-mempool
submission command: direct official RPC via `cast send --rpc-url "$BROADCAST_RPC_URL"
--private-key "$PRIVATE_KEY" ...` or `forge script ... --rpc-url "$BROADCAST_RPC_URL"
--broadcast` as run.sh does (note revm precompile caveat for trigger/plan; preseed/
finalize on already-Graduating token uses cached state and no precompile). Rollback:
if preseed lands but finalize fails/keeper beats, `ACTION=burn` recovers LP
proportional reserves; if trigger lands and graduation never completes, burn pair or
retain tokens; worst-case loss ~$20–$21. **Complete guarded package exists even though
NO-GO.**

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

Decisive facts: (1) live **0 Graduating tokens**, 0 raw `TokenGraduating/Launched/
Graduated` events over 25,516 blocks, 7,707 curve tokens max **$1,119.66** vs
**$9,000** threshold; latest graduation 6.2 days ago; (2) maximum theoretical subsidy
at a $9,000 graduation is **$0.90** (harness rate-pumped $14,400 state: $1.44) —
**far below the $5 GO floor** even before bridge/sell fees (~$0.14+); (3) forcing the
gate on the top token costs ~$7,940 USDC and loses ~**$2,300** due locked LP; (4)
dossier's harness USD ~$0.72 is miscomputed because setUp doubles the LT exchange
rate to $2; production max is $0.90; (5) live-revm precompile limitation prevents full
live fork finalize (UNVERIFIED), but even granting exact-source behavior the payout
is <$5 and no trigger exists. Dossier's "positive-net secondary finding" is only
positive in the exact-source harness at ~$1.44; live it is blocked and economically
irrelevant.

**What would flip to GO:** a token reaches `canGraduate`/is `Graduating` with
`ltFromPair × exchangeRate > $50,000` (so 1 bp > $5), or multiple concurrent
graduations with pre-seeded pairs and a distribution mechanism; or protocol raises
`DIRECT_MINT_PRESEED_BPS` above 1 such that subsidy >$5 (band change would alter
code/constant — monitor codehash/bps). For normal $9,000 graduations this remains
NO-GO.

## 11. Evidence index

- `evidence/block_headers.json` — HyperEVM dossier pin 54,514,660, live pin 54,538,575,
  head 54,540,176 with hashes/timestamps/baseFee/gas.
- `evidence/state_live_pin.json`, `evidence/rpc_reads.json` — live parameter/role/
  NOPONS reserve/exchange rates/canGraduate/API-independent reads; precompile views
  via official archive RPC recorded.
- `evidence/code_hashes.json` — runtime sizes/keccak all core proxies/impls/factory/
  router/token/USDC/GlobalStorage at pin and head (unchanged).
- `evidence/source_equivalence.md`, `equivalence_report.json`, `Bonding.sol`,
  `Pair.sol`, `Factory.sol` — exact-source equivalence and vulnerable code.
- `evidence/local_poc.log`, `evidence/live_fork_test.log`, `test_AltFunAudit.t.sol` —
  independent harness rerun (POC + negative/positive controls) and real-pin fork
  roles/proxy/code checks.
- `evidence/altfun_api_stats.json`, `altfun_top_curve_tokens.json`,
  `altfun_graduating_api.json`, `bonding_recent_logs.json` — live API counts/top
  curve tokens/zero graduating and 0 recent events.
- `evidence/nopons_calc.json`, `calculations.md` — exact subsidy math, threshold delta,
  force-graduation loss, capital/loop analysis.
- `evidence/bridge_quotes.json`, `funding_exit_routes.md` — live Relay quotes,
  Hyperliquid bridge/CCTP fallback, gas token acquisition, net.
- `evidence/UNVERIFIED.md` — precompile/revm, no-live-Graduating, API-unindexed pairs,
  harness rate discrepancy, Relay rate-limited quotes, future token liquidity caveats.

**UNVERIFIED blockers:** full live fork of `Zap.buy`/`finalizeGraduation` (BounceTech
HyperCore precompile unimplemented in revm); 187 of 7,991 factory pairs not returned
by API active list (unindexed; recent events zero, any such token still <$5 max if
normal graduation); exact BounceTech redemption fee/HyperSwap per-pair fee not queried
(already <$5 at zero fees); Relay 0.1 ETH/USDC quotes rate-limited; future token/LT
liquidity for min $10 acquisition not testable without an eligible token. None flips
NO-GO.
