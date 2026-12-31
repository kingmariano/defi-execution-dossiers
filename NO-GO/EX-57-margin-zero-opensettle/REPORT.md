# EX-57 — Margin Zero (`OpenSettlement.openSettle`) — Sonic mainnet (chain 146)

**Verdict:** **NO-GO** · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:05:42Z / pinned Sonic block **84,437,256**
**Dossier:** `extractables/executable_now/EX-57-margin-zero-opensettle.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and still live.** `OpenSettlement.openSettle(market, optionId, settleParams)` settles
  `settleParams.optionId` but pays `market.ownerOf(optionId)` without checking the two IDs match.
  At pinned Sonic block **84,437,256**, option **3** (put, owner `0x1349865F...`) is still expired
  and unsettled (`optionIds()=3`, `opTickMap(3,0).liquidityToUse=20242720515177556895393`), and
  `eth_call openSettle` still returns profit **245.706481782616840725 GOGLZ**.
- **Execution re-derived on a fresh pinned fork + atomic executor:** minting a cheap LP position +
  sink option NFT and settling victim option 3 while exiting all GOGLZ→wS→native S yields
  **40.539496829573174773 S net profit** (`execute()` return; gross **$0.968322**, gas **$0.003794**
  at pinned 50 gwei / S $0.02388588).
- **Net now from the Ethereum treasury after Relay funding + repatriation: ~$0.910423**
  (0.0002 ETH in $0.295311 → 11.4266 S; 51.79 S out → $1.2053; fees $0.0226 + $0.0306).
  In-kind if S is already on Sonic: **$0.964527**. All-in minimum capital **$0.295311** (fits $500).
- **NO-GO:** the bug is not a false positive, but current extractable value is **~$0.91 net**
  (gross $0.968) — **4.09× below the $5 campaign threshold** — and it is **one-shot / not loopable**
  (options 1–2 have zero profit; other markets hold only dust or are frozen; no new profitable
  option exists now). Even the full option-3 collateral balance (66.6667 wS ≈ $1.61) bounds any
  variant on this option below $5. Complete guarded broadcast package is included for simulation or
  knowingly-accepted dust execution.

## 1. Dossier re-derivation against live state

**Chain / pin / liveness:** Sonic mainnet chain ID **146**; pinned block **84,437,256**
(`0x89cc8daea0b38f9e673541936609c16412f8d367c21c8657dd6279f62de985df`, timestamp
`1797901542` = 2026-12-22T01:05:42Z, baseFeePerGas **50 gwei**, gasLimit 5,000,000,000). Live head
advanced to ~84,437,943 during packaging (`evidence/liveness.json`, `evidence/block_84437256.json`).

**Pinned runtime code hashes (all unchanged vs dossier; `evidence/code_hashes.txt`):**

| Role | Address | Runtime codehash @ 84437256 | Bytes |
|---|---|---|---:|
| `OpenSettlement` | `0x7Da345f6c8746d1E3818410846f480De4f17A722` | `0x3177cae194a17dec2bfa653ab432d199a38f8d9ffb804cbdda1518f2cafaaa7d` | 4,084 |
| Active `OptionMarketOTMFE` | `0x76D6253c915721F62DDaDB2491cD10dB1DACD652` | `0xd4cb108f80f61eec4a9c9f3585c1bc683daafe730af6d772961f551278622246` | 23,439 |
| `ShadowV3Handler` | `0x6a5660a471AE692f4342e167F38697528159fbf5` | `0x61e0d3949328381583c532462a10cbbb7e2d44c6565e588886bbb4aa76622fc1` | 21,156 |
| `SwapRouterShadow` | `0x9AC5B1D73011a75C8D34155F69560A7a2a7D33e0` | `0x39dfd078008838d5d1602cdd4b2762edef7a5168bc3a5de27f894222e192c192` | 1,971 |
| `PositionManager` | `0xC87520C85c56Eb83122ABA145912A5F7a7f927c5` | `0x5e8209ecc4a1ffee78ed3d6429b49394576230d9d80dc0ad47bc2f7c54dd6690` | 7,621 |
| `GOGLZ` | `0x9fDbC3f8Abc05Fa8f3Ad3C17D2F806c1230c4564` | `0x39d77671f212faecba54cfe8334747b3be103b6f9fbedbe5945e15cc1b5bcc0c` | 13,226 |
| `wS` | `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38` | `0xfbd5d84b325c1e0a582f906715f0bb83fa2fa5a67c3c35d7839cb969bbc7f331` | 2,636 |
| Shadow v3 pool wS/GOGLZ fee 100 | `0x1f4eFC47e5A5Ab6539d95A76e2dDE6d74462acEa` | `0x64280a9c8c87b138cbc49fabb2fe3f2ed5f4456119a1d7199138eff00b6f9e10` | 22,933 |
| Hook `BoundedTTLHook_0Day` | `0xDb0Da9A929aC30E123695EEa8E44B1e167213dCb` | `0xaab9ad2dc8b79ef18ad3d712e99cb87bc526e8901431fcce39af2100c4b8ea92` | 1,317 |

**Exact bug path in deployed source (`evidence/source/OpenSettlement.sol`, `OptionMarketOTMFE.sol`):**
- `openSettle(market, optionId, settleParams)` calls `market.settleOption(settleParams)`; after
  `ac.isSettle`, if `ac.totalProfit > 0` and `settleFeeProtocol == 0`, it transfers `totalProfit` to
  `market.ownerOf(optionId)` — the **separate** `optionId` argument — without requiring
  `optionId == settleParams.optionId`.
- `market.settleOption` validates `msg.sender` is a whitelisted settler (`market.settlers[OpenSettlement] == true`),
  settles `settleParams.optionId`, and transfers `totalProfit` to `msg.sender` (OpenSettlement).
- `OpenSettlement` is permissionless (no caller allowlist; `settleFeeProtocol = settleFeePublic = 0`).
  Any caller can pass `optionId = <own option NFT>` and `settleParams.optionId = 3` (victim expired
  option) to redirect option 3's profit to themselves.

**Live state reads (raw in `evidence/rpc_reads.json`, block 84437256):**
- `market.optionIds()` = **3**; `ownerOf(3)` = `0x1349865F3f1F4caA7B77778E9bc9d30D9E4F1f71`.
- `opData(3)` = `(opTickArrayLen=1, expiry=1750406400, tickLower=8300, tickUpper=8400, isCall=false)`.
- `opTickMap(3,0)` = `(handler=0x6a56..., pool=0x1f4e..., hook=0xdb0d..., 8300, 8400, liquidity=20242720515177556895393)`.
- `settleFeeProtocol()` = `0`; `settleFeePublic()` = `0`; `settlers(OpenSettlement)` = `true`;
  `approvedSwapper(0x9AC5...)` = `true`; `approvedHooks(0xDb0D...)` = `true`; `approvedPools(0x1f4e...)` = `true`;
  `approvedTTLs(86400)` = `true`; `whitelistedHandlers(0x6a56...)` = `true`.
- Market balances: wS **66.666666666666689997**; GOGLZ **28.572428571428576996** (option 1/2
  virtual relock amounts; see siblings).
- Pool state: token0=wS, token1=GOGLZ, fee=100 (1%), `slot0` tick **21761**, liquidity
  **77631518970344298**, wS balance **111.209825730903032751**, GOGLZ balance **281,216.179754118446008402**.
- `openSettle(..., optionId=3, settleParams.optionId=3)` `eth_call` return:
  `(totalProfit=245706481782616840725, totalAssetRelocked=66666666666666689997, assetToUse=wS, assetToGet=GOGLZ, isSettle=true)`.
- Option 1/2 full-liquidity `openSettle` simulations both return `totalProfit=0` (option 1 relocks
  28.5714 GOGLZ, option 2 relocks 0.001 GOGLZ). No other profit on the active market.
- `Owners`: OpenSettlement owner = Market owner = `0x71E4Cf78D8842c452DE813EB78E13C0db463Fed9`;
  no pause/upgrade path observed on the target contracts (immutable runtime hashes; owner-only fee/
  whitelist setters on OpenSettlement exist but no pause).

**Bug still present / path reachable?** Yes: all codehashes and state unchanged (option 3 not settled),
fees 0, whitelists true, path permissionless. No prior exploit found in live state (optionIds still 3,
option 3 owner unchanged, market wS collateral still present).

**Difference table — dossier vs live pinned state:**

| Item | Dossier (block 84,423,275) | Live (block 84,437,256) | Difference |
|---|---|---|---|
| Code hashes / contracts | listed above | identical runtime hashes | unchanged |
| `optionIds()` / option 3 owner | 3 / `0x1349865F...` | 3 / `0x1349865F...` | unchanged |
| `opData(3)` / `opTickMap(3,0)` liquidity | expiry 1750406400; range 8300–8400; liq 20242720515177556895393 | identical | unchanged |
| `openSettle` option-3 profit | `245,706,481,782,616,840,725` wei GOGLZ | same exact value | unchanged |
| `settleFeeProtocol` / `settleFeePublic` | 0 / 0 | 0 / 0 | unchanged |
| `settlers(OpenSettlement)` | true | true | unchanged |
| Pool tick / liquidity | tick 21,761 | tick 21,761; liquidity 7.763e16 | unchanged |
| Market GOGLZ balance | "dust/other" | 28.572428571428576996 GOGLZ (options 1/2 relock; not stealable profit) | clarified live |
| Option 1/2 profit | not separately quantified | 0 / 0 (simulated with full liquidity) | no sibling profit |
| GOGLZ / wS price | $0.002545576 / $0.0242291 (Llama) | $0.002505742 / $0.024158775 (Llama) | -1.57% / -0.29% |
| S price | not stated | $0.02388588 (CoinGecko) / $0.02388050 (Llama) | live |
| Dossier net | ~+$0.622 in-kind at Llama GOGLZ price | gross exit **40.5394968 S = $0.968322**; net from ETH **$0.910423** | dossier undervalued same-pool exit (~$0.97) but omitted gas/bridge and full-cycle price impact; still < $5 |
| Loopability | "repeatable while option 3 unsettled; any future expired profitable option" | **one-shot**: only option 3; after settlement no other profit; options 1/2 = 0; old markets dust/frozen | no current loop |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → Sonic (primary verified: Relay, captured 2026-12-22T01:39Z in `evidence/routes_prices_fees.json`):**
- Route: Relay cross-chain quote `originChainId=1 → destinationChainId=146`, native ETH → native S;
  quote returns deposit `to=0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum (regenerate quote
  at execution).
- Size/fee/time: **0.0002 ETH** (input USD **$0.295311**) → **11.426620636201101313 S** (output USD
  **$0.272696**); total impact **-$0.022615 (-7.66%)**; time estimate **~1 s**. Itemized quote:
  gas 0.0000034 ETH ($0.0050), relayer 0.0000147 ETH ($0.0217), relayerGas/Service small; total
  impact is authoritative.
- Minimum/fallbacks: 0.0002 ETH quote accepted and provides 11.43 S (>= 0.002 S executor value +
  ~0.159 S gas). Fallback **Sonic Gateway native bridge**: Ethereum deposit finalization ~15 min,
  heartbeat ~10 min ETH→Sonic (~1 h Sonic→ETH), Fast Lane fee optional (exact fee/min not published
  → `UNVERIFIED`); alternative aggregator LayerHop/LI.FI or Relay quote refresh. Failure modes:
  relayer quote expiry/pause, ETH gas spike, S price move.
- Gas-token acquisition: native S output is the gas token; no separate swap needed.

**Sonic → ETH (primary verified: Relay, captured same time):**
- Route: Relay `146 → 1`, native S → native ETH (deposit address from live quote).
- Size/fee/time: **51.79 S** (input USD **$1.235968**) → **0.000816314587945554 ETH** (output USD
  **$1.205332**); total impact **-$0.030636 (-2.48%)**; time ~4.5 s. Fees: S gas 0.02964 S
  ($0.000707) + USDC relayer components (quote total impact authoritative).
- Fallbacks: Sonic Gateway native bridge (Sonic→Ethereum heartbeat ~1 h, Fast Lane fee optional) or
  swap S→USDC on Sonic (Shadow v2/v3 or Defive) then Relay/CCTP; failure modes: bridge/relay pause,
  S depeg, ETH destination gas. If the profit asset cannot be repatriated economically, hold native
  S; at <$1 gross the fixed bridge cost ~$0.06 round trip is already a large share.
- **Net repatriated value:** initial ETH **$0.295311**; end S = 11.426620636 + 40.53949683 -
  0.15884745 gas = **51.807270016 S**; pro-rata Relay output **$1.205734**; **net +$0.910423** after
  all gas and bridge fees. Gross on-chain = $0.968322; if S already on Sonic in-kind = $0.964527;
  exit-only via Relay = $0.940620. Detail: `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **EVM private route:** Sonic mainnet (chain 146). No Flashbots Protect / MEV Blocker / verified
  bloXroute protected RPC or private sequencer endpoint was found for Sonic in public docs during
  this pass. Exact submission route: `BROADCAST_RPC_URL` (default `https://rpc.soniclabs.com`)
  via `forge script ... --rpc-url "$BROADCAST_RPC_URL" --broadcast`; if your RPC provider offers a
  private/validator submission endpoint, set `BROADCAST_RPC_URL` to it.
- **Mitigation / copycat analysis:** the exploit is packaged as one atomic `EX57Executor.execute()`
  tx (plus a harmless deployment tx). A searcher cannot steal a partial state or approvals from the
  executor; a copier would have to replicate the full option-3 mismatch attack in its own contract
  and land first, causing our `execute()` to revert (loss ~$0.004 gas). The executor is `onlyOwner`
  and holds no funds between txs. Residual: first-settlement race on a public node; keep calldata
  private and preflight immediately before broadcast; at <$1 gross, copycat incentive is tiny.
- No public-mempool submission is recommended without acknowledging this race; private orderflow
  is not natively available on Sonic.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Result / math |
|---|---|---|
| Atomic flashloan of required asset | Any Sonic lender (e.g. Aave V3/Balancer V2 if present); asset S/wS; fee 0–0.05% | **Unnecessary (capital is dust):** exploit needs only ~0.002 S working value + ~0.159 S gas ≈ $0.004; flashloan adds fee/approval/callback gas and cannot improve fixed option-3 profit. No flashloan used. |
| Acquisition-only flashloan | Borrow wS/GOGLZ to buy 0.0015 S of GOGLZ | **Unnecessary:** acquisition is 0.0015 S ≈ $0.000036; flashloan repayment/gas > cost. |
| LP / receipt token flashloan | Borrow ERC6909 LP shares or option NFT | **Not applicable:** attacker needs only mint 1e18 LP liquidity costing ~0.00759 GOGLZ (~$0.000019); no external LP/receipt lender needed or used. |
| Collateralized loop | Borrow/loop capital to increase size | **No benefit:** option 3 settlement is fixed-size (one option, 66.6667 wS collateral); maximum extraction capped by pool/option; looping only adds fees. |
| Non-atomic substitute | Own S working capital from ETH via Relay | **Feasible and atomic:** one executor tx; capital $0.295311 from ETH (or $0.00384 if S pre-held); no flashloan. |

**Verdict:** flashloan **unnecessary (capital is dust)**; fee = **$0**. No atomic/collateralized loop
can increase the fixed option-3 payout. (Flashloan feasibility flag in verdict.json = false because
unused/not required.)

## 5. Minimum capital and loopability

- **All-in minimum capital (from ETH treasury):** funding **$0.295311** (0.0002 ETH via Relay →
  11.4266 S). This covers 0.002 S executor msg.value, 0.15884745 S gas at pinned 50 gwei, and
  leaves ~11.27 S that is returned/bridged back. **Fits the $500 budget** with **$499.70 spare**.
  If S is already on Sonic: **$0.003842** (0.1608 S = gas + 0.002 S working value). No shortfall.
- **Binding constraint:** available profit in expired option 3 (fixed 245.706 GOGLZ → 40.54 S exit
  value) and Shadow v3 pool exit liquidity (~$3k pool; option 3 trade itself moves tick). Not
  capital, not gas.
- **Loopability:** **not loopable; loops = 0**. One execution consumes option 3 (`liquidityToUse`
  becomes 0); no other expired option has profit (options 1/2 simulate `totalProfit=0`); old
  markets hold only dust or are frozen by `whitelistedHandlersWithApp`. Decay curve: loop 1 net
  **+$0.910** (from ETH); loop 2+ **$0** unless a new profitable expired option appears. Stop
  condition: option 3 settled / `liquidityToUse=0` / `openSettle` profit 0 / state change. Future
  options are not controllable and not counted.

## 6. Maximum profit and siblings

**Optimized size:** option 3 is fixed-size; live `eth_call` profit = **245.706481782616840725 GOGLZ**
(totalAssetRelocked 66.666666666666689997 wS). Realistic full-cycle execution with 0.0015 S
acquisition + mint LP/option + settlement + Shadow v3 exit yields **40.539496829573174773 S net**
(`EX57Executor.execute()` return; fork test with 0.001 S buy yielded 40.539506697628385177 S gross
delta and 245.703967851320323177 GOGLZ settlement profit because the tiny buy moved tick).

**Arithmetic (pinned state, `evidence/economics_calc.json`):**
- Gross S: **40.539496829573174773 S × $0.02388588 = $0.968322** (Llama $0.02388050 → $0.968103).
- Gas: deploy upper 1,144,797 + execute upper 2,032,152 = **3,176,949 gas** × 50 gwei =
  **0.15884745 S = $0.003794**.
- Net if S pre-held: $0.968322 − $0.003794 = **$0.964527** (in-kind) / **$0.940620** after Relay exit.
- From ETH: $1.205734 final USD − $0.295311 initial USD = **$0.910423 net**.
- **Upper bound on any option-3 variant:** the option's entire collateral is 66.6667 wS ≈ **$1.61**;
  even ignoring relock requirement and pool mechanics, option 3 cannot yield >$1.61, so it cannot
  cross the $5 threshold. Other market balances are dust/frozen.
- **Dossier vs live net:** dossier's ~$0.622 was GOGLZ valued at Llama spot ($0.0025456), but the
  actual same-pool exit realizes 40.54 S = $0.968; after full ETH round trip and gas the net is
  $0.910 (higher in-kind value than dossier, still < $5). Dossier's "repeatable" note is wrong for
  current state: no loop.

**Sibling / duplicate table (`evidence/siblings_live.txt`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Active market option 3 (this) | Sonic | market `0x76D6...652`; option 3 owner `0x1349...f71` | 66.6667 wS collateral; pool $2.99k (111.21 wS / 281,216 GOGLZ) | **$0.910 net from ETH** ($0.968 gross; bound $1.61 collateral) | live, expired, profit 245.706 GOGLZ | pinned calls + fork + executor dry-run |
| Active market option 1 | Sonic | market `0x76D6...` / owner `0xf04B...EfE` | liq `3.957e21` range 7300–7400 | $0 (profit 0; relocks 28.5714 GOGLZ) | no profit | `rpc_reads.json` openSettle sim |
| Active market option 2 | Sonic | market `0x76D6...` / owner `0x0792...28b` | liq `1.344e17` range 7900–8000 | $0 (profit 0; relocks 0.001 GOGLZ) | no profit | `rpc_reads.json` openSettle sim |
| Old market 0x73b9 (oldB handler whitelisted with app, `settlers=true`) | Sonic | `0x73b9...dd2` | optionIds 3; GOGLZ/wS balances 0; options 1–3 liq 0 | $0 | no live collateral/profit | live balances + dossier liq check |
| Old markets 0x14a1 / 0x184a / 0x2be4 / 0x4b9b / 0x9d548 / 0xb834 | Sonic | lineage addresses | optionIds 736/50/15/1789/470/355; balances only dust (15 wei wS; 1.2 wS; 92 wei GOGLZ+17 wei wS; others 0) | $0 (not whitelisted for known handlers) | frozen/dust | `siblings_live.txt` |
| Other chains | — | DefiLlama `margin-zero` chains = `["Sonic"]` only | — | $0 | no sibling deployment | DefiLlama protocol JSON |
| Duplicate EX check | — | EX-01..EX-83 | — | none | only EX-57 covers Margin Zero | grep `extractables/`, reports |

**What caps total:** option 3 fixed profit + Shadow v3 pool depth/price impact; no other live
profitable option; no loop; bridge fixed fees (~$0.053 round trip) and gas.

## 7. Timing, locks and maturity

- **Gate:** none. Option 3 expired at `expiry=1750406400` (2025-06-20), well before pinned block
  timestamp `1797901542`; `openSettle` is permissionless now. No oracle/epoch/keeper/victim action.
  Best window: any block before another actor settles option 3; preflight immediately before
  broadcast because settlement is first-come and our sink must be minted atomically.
- **Locks >24 h:** none. `maturity_days = 0`, `maturity_date = ""`. No lock/vesting/epoch.
- **Dated execution calendar (hypothetical, NO-GO):**
  - `T0` (now): preflight codehashes/state/fees/whitelists at latest Sonic block; refresh Relay
    quote; fund 0.0002 ETH → 11.4266 S via Relay (~1 s) or use pre-held S.
  - `T0 + ~1–5 min`: `./run.sh --broadcast` sends deploy + atomic `execute()` via Sonic RPC; roll
    back if option 3 was settled first (gas loss only).
  - `T0 + ~5–10 min`: refresh Relay S→ETH quote (or Sonic Gateway heartbeat ~1 h / S→USDC→CCTP),
    bridge ~51.8 S → ~0.000816 ETH; confirm receipt; net ~+$0.910.
  - Stop/abort: option 3 settled/liquidity 0/profit 0/codehash changed/fees nonzero/whitelists off.
- **Ways to shorten/bypass:** not applicable (no lock). No wait gate to manufacture.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: solver/owner changes fees, whitelists or upgrades before tx | L | M | preflight checks 9 codehashes, fees=0, whitelists/settlers/hook/pool/TTL; abort on mismatch | owner `0x71E4...` can change fee/whitelist; limited exposure |
| Smart contract: option 3 already settled/consumed; new option id/owner changes | M (public race) | L (dust) | preflight optionIds/owner/expiry/liquidityToUse/openSettle call; atomic executor mints its own sink and reverts if profit 0; private submission | first-settlement race; loss gas only |
| Smart contract: ERC721 receiver / Shadow router behavior | L | M | executor implements `onERC721Received`; fork + script dry-run passed; router/token codehash checked | residual unknown proxies negligible |
| Market: GOGLZ/wS/S price or pool price impact moves exit value | M | L | fork-measured same-pool exit 40.54 S; DEX alternatives quoted; small size; `amountOutMinimum=0` in shadow swap in executor (no min-out guard) | pool manipulation/price move can reduce S output; still dust |
| Execution: gas spike / RPC rate-limit / nonce / key handling | M | L | pinned base fee 50 gwei gas $0.0038; script reads key from env only; dry-run default; balance reserve check 0.2 S | gas spike could exceed gross if >~200 gwei; preflight warning; key handling user side |
| MEV/front-running: copycat replicates attack or races settlement; no private mempool on Sonic | M | L (profit lost, gas only) | atomic executor onlyOwner; preflight immediately; low value; use private/validator RPC if available | first-settlement race; public relay unavailable |
| Bridge: Relay/Sonic Gateway failure, pause, quote expiry, wrapped asset | L | M (funding stuck/held) | small $0.295 funding; fallback Sonic Gateway ~10 min heartbeat / LayerHop / hold S; verify quote fresh | bridge risk > profit; S remains transferable if bridged |
| Regulatory/legal: unauthorized protocol access characterization, jurisdiction | L | M | public bug / dust value; no KYC on EVM DEX route; do not broadcast for material gain; not legal advice | legal/operational risk can dominate even at dust |
| Counterparty: Margin Zero owner/admin key (`0x71E4...`) pause/fee/whitelist action | L | M | codehash/state preflight; no admin action needed; abort if changed | owner could front-run/change fee; low likelihood |
| Token behavior: GOGLZ/wS transfer quirks or pool failure | L | M | runtime codehash, fork swaps/approvals and balance deltas verified; exact profit measured | none observed |

**Worst-case loss:** gas + deployment **~$0.004–0.005** (0.002 S working capital is returned
atomically on success or reverted on failure); if bridge funding succeeds but exploit reverts, S
remains in user wallet (~$0.295); if bridge fails, funds remain recoverable via fallback/held S.
No principal is locked. At extreme gas (>~200 gwei) or bridge fee spike, abandon before broadcast.
Not a false positive; NO-GO is purely economic (<$5, one-shot).

## 9. Execution package

Files under `broadcast/`:
- `src/EX57Executor.sol` — atomic executor (wrap S→wS, Shadow v3 buy GOGLZ, mint LP + sink option,
  `openSettle` victim option 3 to sink owner, sell GOGLZ→wS, unwrap, return S; `onERC721Received`).
- `script/EX57Exploit.s.sol` — Foundry script reading `PRIVATE_KEY` (broadcast), `DRY_RUN=1` local
  simulation, chain-id 146 check, `EXEC_VALUE_WEI` default 0.002 S; deploys executor + executes.
- `run.sh` — preflight/guard launcher (default `--dry-run`); codehash/state/whitelist/fee checks;
  `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, PRIVATE_KEY, chain 146, balance reserve.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `tx.json`, `calldata.txt` — unsigned example `execute()` call (selector `0x61461954`) to deployed
  executor; script does deploy+execute.
- `foundry.toml` — solc 0.8.26/cancun/via_ir; `lib/forge-std/` vendored (not in verdict files).

Exact commands (from `broadcast/`):
```bash
export RPC_URL="<sonic-mainnet-rpc-chain-146>"
./run.sh --dry-run                     # keyless local simulation, no broadcast
PIN_BLOCK=84437256 ./run.sh --dry-run  # pinned evidence replay
export PRIVATE_KEY="<key-from-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
BROADCAST_RPC_URL="https://rpc.soniclabs.com" ./run.sh --broadcast
```
Preflight/expected output: `evidence/run_sh_dry_run.log` (codehashes OK; option 3 details;
simulated profit 245706481782616840725 wei GOGLZ; dry-run netProfit 40539496829573174773 S).
Fork/sim evidence: `evidence/fork_test.log` (4/4 pass, block 84437256; positive full cycle +
independent negative controls), `evidence/gas_test.log`, `evidence/forge_script_dry_run.log`.
Abort conditions: chain id ≠146; any codehash mismatch; option 3 not expired/owner zero/liquidity
already consumed; fees nonzero; whitelist false; profit ≤0; broadcast missing confirm/key/balance.
Private-mempool submission command: same `run.sh --broadcast` with `BROADCAST_RPC_URL` set to your
private/validator Sonic endpoint if available; otherwise direct `https://rpc.soniclabs.com` with
atomic executor and immediate preflight. No relay available/verified.
Rollback/exit plan: deploy+execute atomic; if execute reverts only gas/deployment spent; no tokens
left in executor; if option 3 settled by competitor, abandon (loss ≤$0.005); if exit swap fails,
whole tx reverts (no partial state); after success swap S→ETH via Relay or fallback; see
`broadcast/README.md`.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive numbers:
- Live bug: **245.706481782616840725 GOGLZ** option-3 profit; realistic full-cycle net
  **40.539496829573174773 S**.
- Gross **$0.968322**; net from ETH treasury after gas + Relay funding/repatriation **$0.910423**;
  in-kind if S pre-held **$0.964527**.
- Minimum capital **$0.295311** (fits $500; flashloan unnecessary); **0 loops**/one-shot;
  maturity 0 days; **token acquirable** (Relay ETH→S; wS/GOGLZ via Shadow v3; exit same pool).
- **Decisive blocker:** expected net extractable value is **~$0.91**, far below the **$5** campaign
  NO-GO threshold, and the option-3 collateral itself bounds any variant below **$1.61**; no other
  profitable expired option or loop exists now. The bug is real and live (not a false positive);
  dossier's *Extractable* status is correct, but its economics (~$0.622 in-kind at spot GOGLZ,
  ignoring same-pool exit/bridge/gas) and "repeatable" claim are incomplete.

**What flips the verdict to GO:** a new expired option / market sibling with profit large enough
for net > $5 after costs — at current GOGLZ price ~**1,995 GOGLZ gross** (~8.1× current option 3)
or option collateral > ~$5 with an exit route, or a material change in GOGLZ/S price or pool depth
so current option-3 net exceeds $5 (would require ~5.5× current price/exit value, not present), or
if the campaign threshold is lowered. Not a GO at current state.

**Residual caveats for parent:** no secrets used; all calls read-only/eth_call/fork; broadcast
package dry-run tested; `EX57Executor` leaves ~90% of the tiny 1e18 LP ERC6909 shares in the
executor contract (unclaimed residual <$0.00002, conservative; not included in profit); Sonic has
no verified private relay; Relay quotes time-sensitive; source→bytecode compile equivalence not
re-run (codehash/runtime proven). This NO-GO does not claim the contract is safe.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/block_84437256.json` | raw block header at pinned Sonic block 84437256 |
| `evidence/liveness.json` | chain id 146, pinned/latest block, base fee |
| `evidence/rpc_reads.json` | raw cast calls at pin: optionIds/owners/opData/opTickMap, fees, whitelists, pool state, balances, `openSettle` simulations for options 1/2/3 |
| `evidence/code_hashes.txt`, `evidence/bytecode_OpenSettlement.txt`, `evidence/bytecode_Market.txt` | runtime hashes/bytecode |
| `evidence/source/*` | verified-source lineage: OpenSettlement.sol, OptionMarketOTMFE.sol, SwapRouterShadow.sol, PositionManager.sol + provenance README |
| `evidence/fork_test_source.sol`, `evidence/fork_test.log` | Foundry fork at 84437256: 4 tests pass (realistic full cycle, correct-id pays victim control, nonexistent sink revert, options 1/2 zero profit) |
| `evidence/gas_test_source.sol`, `evidence/gas_test.log` | executor deploy/execute gas upper bounds 1,144,797 + 2,032,152 and profit |
| `evidence/forge_script_dry_run.log`, `evidence/run_sh_dry_run.log` | guarded script dry-run output/preflight |
| `evidence/routes_prices_fees.json` | Relay quotes (ETH→S, S→ETH), CoinGecko/DefiLlama prices, DexScreener pools, Sonic Gateway docs |
| `evidence/exit_liquidity.json`, `evidence/siblings_live.txt` | pool balances, exit swap, sibling market/handler scan |
| `evidence/economics_calc.json` | exact arithmetic for gross/net/min-cap/shortfall/bound |
| `evidence/funding_exit_routes.md` | full cross-chain routes, fees, time, min, fallbacks, net |
| `evidence/UNVERIFIED.md` | source equivalence, Relay time-sensitivity, Sonic Gateway fee, exit model, priority fee, future options, private mempool |

**UNVERIFIED blockers:** (1) source-to-bytecode compiler equivalence not independently recompiled
(blocker: verified-source cache only; runtime hash/behavior proven); (2) Relay quote time-sensitive
and Sonic Gateway Fast Lane exact fee/min not published; (3) same-pool exit amount model depends on
settlement tick impact (fork-measured; no off-chain guarantee); (4) priority fee/inclusion price not
pinned; (5) future profitable options unknown; (6) no protected Sonic private relay verified.
