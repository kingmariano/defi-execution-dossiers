# EX-358 — CircleWarp (Warp) — Arc

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:45:43Z / Arc block 39,018,330
**Dossier:** `extractables/conditional/EX-358-circlewarp-preseed-pair-migration-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy CircleWarp bonding-curve template trusts a pre-existing WarpDex pair at graduation: an attacker can buy seed tokens, create/seed the WarpDex pair with 1 micro-USDC, and when another buyer pushes the curve over the 69,000 USDC mcap threshold, migration sends the curve's USDC and tokens into the attacker-seeded pair and mints burned LP on top; the attacker burns LP and dumps tokens, capturing most migrated USDC. I re-derived the deployed runtime, exact curve math and the finder PoC live at Arc block 39,018,330: all dossier addresses/code hashes are unchanged, and the same sequence with a 15,000 USDC victim buy yields **13,704.168091 USDC** profit at current state (validated in a fresh fork).

**But the finding is NOT executable now:** all 690 launch curves were scanned at the fresh pin; the highest non-graduated curve has marketCap **3,850.93 USDC** vs the **69,000 USDC** graduation threshold (minimum headroom **65,149.07 USDC**), the 5 graduated curves are all migrated, and no victim/live buyer exists. Self-triggering graduation yourself is a verified net loss: fork grid gives minimum **-108.78 USDC** on the best legacy curve (and **-133.49 USDC** on FEF3). Net realizable now is **$0**; a zero-fee flashloan cannot fix a negative-return self-trigger. Verdict NO-GO with decisive on-chain blockers below.

## 1. Dossier re-derivation against live state

- **Chain/pin:** Arc mainnet chain id 5042; fresh pin **39,018,330** (`0x2535f5a`), hash `0x9574ce2b9f4f4119f14877d815de39e4ae281e91f2e8f873d6b6cbbf7f12c73a`, timestamp `1798602343` (`2026-12-30T03:45:43Z`). Dossier pin was 38,753,200 (`0x24f53b0`) hash `0x914958...`, ts 1,798,469,778.
- **Deployed code (all hashes match dossier at fresh pin; raw in `evidence/arc_code_hashes.json`):**
  - Launch factory UUPS proxy `0x0dCad158e98bC24455f9e94F46709d8a5F6D1255` (179 B, `0xb434177b...`); EIP-1967 impl slot = `0xb3b6...` (`0xb3b6fce7a8cc4442a43d52350851137fedfb334f`, 12,697 B, keccak `0x1b7b05a1a886a2451a54c3970644278c5019616720b2b561086b97dd8cea5193`).
  - Legacy launch impl `0x34988939648578a1d90Db742bc1C903fD6F7c1b0` 19,934 B `0xd01276fe...`.
  - WarpDex factory proxy `0x32330C2400a6e0830D56661169eBB6C147E3577a` (impl slot `0xea4bf...`, 15,308 B, keccak `0x41f12159c024d3e9abffcb2bee2775f6507a00ef1bca62f5abf20c16019fc270`); router `0x9D93c1B22E3fa6C817835513E76082089E98A9D7` (6,718 B, `0x6512cce0...`).
  - WarpDex pair WARP/USDC `0x507a494fdE26960cB36d50912cab83c71Ecc7ea7` 10,739 B `0xcc9c7894...`; CCTP router `0x2093...` 3,133 B `0x8858e41a...`; WARP token `0x384c...` 1,734 B `0x796a2f8e...`; FEF3 token `0xFEF3...` 1,734 B `0x155d48d9...`; FEF3 curve `0x73115...` 7,517 B `0x596f309b...`; USDC facade `0x3600...` 1,798 B `0xc9987bd3...`.
- **Bug path in deployed legacy curve (7,517-byte runtime):** `getState()`/`buy()`/`migrate()` math and migration path were re-executed against exact bytecode in a fresh fork. `WarpDexFactory.createPair(token,USDC,feeOwner)` selector `0x76f79738` is permissionless and stores attacker as `creatorOf[pair]`; `WarpDexPair.mint/burn` are standard Uniswap-V2-fork public entry points. At graduation, curve reads `WarpDexFactory.getPair(token,USDC)`; if already non-zero it does **not** create a fresh pair and does not check reserves/creator; it transfers `token.balanceOf(curve)` and `usdcReserve/1e12` USDC to that pair and calls `pair.mint(0xdEaD)`. Attacker-seeded pair captures the migration mint/arbitrage.
- **Live state FEF3 (fresh pin vs dossier pin):** `vUsdc=3281657682037435847836`, `vTokens=980906697739864668226014963`, `usdcReserve=281657682037435847836`, `graduated=false`, `migrated=false`, `pair()=0`, WarpDex `getPair(FEF3,USDC)=0`, `creatorOf` etc unchanged; curve is **exactly unchanged** since dossier pin (no trades for ~1.5 days). `tokenCount()=690`, WarpDex `allPairsLength()=4` (both match dossier).
- **New finding — multiple curve templates:** The dossier only describes the 7,517-byte curve template (sample FEF3). Of the 690 curves at pin, the top-TVL curve `0xac89E022FF8De2dad11893e4A5c03fe51254B676` (token `0xcD303...`, reserve 520.81 USDC, mcap 3,850.93) is a **7,649-byte** template (189 classified of this size) that migrates into Uniswap-v4 via PositionManager `0xAD06940Ec8A86eaD05e4D4565a521845001D7293`, **not** a WarpDex pair; the 7,517-byte WarpDex-pair template accounts for at least 74 curves in the state scan (410 code sizes were rate-limited at zero in the batch RPC but all 690 states were resolved). The WarpDex pre-seed bug does not apply to the newer v4-migration template. All 7,517-byte curves share the same logic; the largest legacy reserve is 312.04507370359164352 USDC on token `0x00004E97d6F986BAC5549dE4e97Bc5Cb7EB349eC`/curve `0x722c659337d676D156992D4dB45CE7c41a2AAB4C`, mcap 3,407.78 USDC.
- **Difference table (dossier vs live):**

| Item | Dossier claim at 38,753,200 | Live at 39,018,330 | Difference / result |
|---|---|---|---|
| FEF3 curve state | vUsdc 3281657682037435847836; vTokens 980906697739864668226014963; reserve 281657682037435847836; grad false | identical | unchanged, no trades |
| FEF3 pair | getPair=0 | getPair=0 | unchanged; preseed possible |
| WarpDex pairs | 4 | 4 | unchanged |
| Token count | 690 | 690 | unchanged |
| Curve templates | implied single template (sample 7,517 B) | 7,517 B legacy + 7,649 B v4-migration + 7,979 B + unresolved code sizes | **dossier incomplete**: top TVL/MC curve is newer template; not this bug |
| No curve near graduation | not stated | max non-grad mcap 3,850.93; min headroom 65,149.07 USDC | no live victim; 5 graduated all migrated=true |
| Self-trigger profitability | not tested (only victim 15k) | min loss -108.78 USDC on top legacy curve; -133.49 USDC on FEF3 | self-trigger unprofitable; conditional only |

## 2. Cross-chain funding and repatriation (ETH treasury)

Arc native gas is **USDC** (18-decimal native balance; ERC-20 facade `0x3600000000000000000000000000000000000000`, 6 decimals). There is no native ETH on Arc; fund the treasury by bridging USDC.

- **ETH(USDC) → Arc:** Relay (live quote 2026-12-30, `api.relay.link/quote`, 50 USDC from Ethereum USDC `0xa0b8...eB48` to Arc USDC `0x3600...`): output **49.973179 USDC**, relay fee **0.026821 USDC (0.0536%)**, ~1 s, 2 steps. Fallback: Circle CCTP USDC burn/mint to Arc (USDC is native gas), or Arc App Kit. Minimum/slippage and contract risk are bridge risk; quote raw in `evidence/arc_cross_chain_quotes.json`.
- **Arc → Ethereum:** Relay quote 50 Arc USDC → Ethereum USDC: output **49.769672 USDC**, fee **0.230328 USDC (0.4607%)**, ~5 s, 2 steps. Fallback: Circle CCTP Arc USDC → Ethereum USDC (then swap/keep); CEX USDC withdrawal as secondary.
- **Gas token acquisition:** bridged native USDC pays Arc gas directly; no ETH swap needed. For an attacker working in USDC, gas is the same asset as principal.
- **Net repatriated value:** for the conditional 13,704 USDC profit, proportional relay round-trip ≈ 0.51% (~$70); still economically positive **if** a victim existed. For current state expected profit is **$0**, so no bridge should be sent.

## 3. Private mempool / front-running

- Arc has no documented public Flashbots Protect / MEV Blocker / bloXroute / Merkle private endpoint for this chain; no public pending-transaction mempool comparable to Ethereum was verified. The mitigation is direct submission through an own node or trusted Arc RPC, atomic single transaction for the self-trigger sequence, and monitoring of graduation events.
- **Copycat/front-run:** `createPair(token,USDC,attacker)` is a public transaction that sets `creatorOf`; any observer can see the attacker's preseed transaction and either (a) race to pre-seed the same pair with their own `feeOwner` before the attacker's `mint`, or (b) simply avoid buying the token. The exploit is **not** atomic with the victim's graduation buy (attacker must act before the victim), so the attacker has inventory/pair risk. The conditional victim tx is public if sent to a shared RPC; a copycat can also pre-create the pair first and capture the victim's graduation. Worst-case conditional loss is the seed buy+gas (~$1,000+ at dossier size, or ~1–10 USDC if dust-seeding), plus locked seed tokens if no graduation (unwind at ~1–2% curve fee loss). Atomic self-trigger is not profitable so no private route fixes it.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / math | Result |
|---|---|---|
| Atomic flashloan of required asset (USDC) | No Aave V3/Balancer/Morpho/Euler/Uniswap-v4 flash lender found on Arc; even **zero-fee** flashloan of 11,739.12 USDC to self-trigger loses **-108.78 USDC** (top legacy curve `0x722c...`, total gross spend 11,708.43 threshold + buffer) / **-133.49 USDC** on FEF3 (11,739.12 gross). Cannot repay principal from exits. | **Impossible/unusable**: must repay > borrowed; exact fork grid in `evidence/arc_fork_top_vuln_curve_self_trigger_grid.log` and `arc_fork_FEF3_self_trigger_grid_near_threshold.log`. |
| Acquisition-only flashloan | Borrow b1 USDC to buy tokens and seed pair, repay in same tx from selling tokens back. Curve charges 1% buy fee + 1% sell fee/slippage; preseed without graduation recovers <100%, loses ~1–2% (e.g., 1,000 USDC round-trip loses ~10–20 USDC) and yields no profit. A separate victim buy cannot be atomically guaranteed. | **Infeasible/unprofitable** (no atomic graduation trigger). |
| LP / receipt / PT token flashloan | No LP token exists before pair creation; after preseed attacker's LP is not listed/lendable on Arc (no lending market found). No PT/receipt token for WarpDex. | **Not applicable**. |
| Flashloan + collateralized loop | No verified collateral market/lender on Arc; loop would add liquidation/interest risk and still needs victim. | **Not applicable**. |
| Cross-chain / non-atomic substitute | Bridge USDC from Ethereum and preseed pair in one tx/block; wait for external buyer to cross 69,000 mcap. No permitted trigger; all curves >65k USDC away. | **Only theoretical path; requires victim**. |

**Final determination:** atomic flashloan cannot make the exploit profitable (self-trigger loses >= $108.78 even at 0% fee, no Arc lender verified); non-atomic victim capture requires ~$1+ seed capital (dust works; 1 USDC fork grid gave +$83.87 only if a 15k victim arrives) and has no live trigger. Flashloan feasibility = **false** (no feasible profitable flashloan).

## 5. Minimum capital and loopability

- **Conditional preseed:** minimum dust capital to create/seed pair and buy tokens is ~**1 USDC** (fork victim grid at b1=1 USDC yields +83.870065 USDC profit if a 15,000 USDC buyer arrives; b1=10 → +806.60; b1=100 → +5,775.65; b1=1,000 → +13,704.17). Plus gas (Arc native USDC gas, small) — well under the $500 budget. Dossier's 1,000 USDC is not required; dust seeding works. However, a victim buy is required; **current executable capital/profit is $0 net** (no trigger).
- **Self-trigger:** requires **11,708.43–11,739.12 USDC** gross (legacy curves), which exceeds the $500 wallet budget by ~$11,208; and loses **$108.78–$133.49** before bridge/funding. Not viable at any size.
- **Loopability:** none. Once a curve graduates it is permanently `migrated=true` (one-shot). There is no repeatable loop/epoch/referral/vesting; attacker cannot loop or accrue. If a buyer existed, one extraction per token (690 curves, 74 legacy classified; only 5 graduated already all migrated). Binding constraint: absence of buying flow/victim and 69k mcap isolation. Stop condition: no curve within ~65k USDC of threshold; self-trigger IRR negative.

## 6. Maximum profit and siblings

- **Current-state maximum extractable = $0** (no curve within 65,149 USDC of graduation; no victim tx; self-trigger negative). Max conditional if a 15,000 USDC victim buy appears after a 1,000 USDC attacker preseed on FEF3 = **13,704.168091 USDC** net (fork-reproduced exactly, including 1% curve fee and WarpDex swap slippage). With 1 USDC preseed it is 83.87 USDC; with 500 USDC 12,124.74; with 1,000 USDC 13,704.17. Larger victim buys increase captured reserve only up to curve reserve + victim deposit; capped by the ~16,121 USDC migrated pool at 15k buy; max if victim buys arbitrarily more is bounded by the curve's USDC reserve plus victim's buy, but attacker's LP share/dead LP and dump slippage reduce it (~70%+ share; curve reserve at pin only $281.66).
- **Sibling table (live at pin 39,018,330; full scan 690 states in `evidence/arc_curve_scan_summary.json` / `arc_all_curves_scan.json`):**

| Target | Chain | Address (curve/token) | TVL / mcap | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| FEF3 legacy 7,517B | Arc | curve `0x73115...` / token `0xFEF3...` | reserve 281.66 USDC; mcap 3,345.53 | $0 now; $13,704 if 15k victim | live, ungraduated, pair=0 | `arc_fork_FEF3_victim_15k.log` |
| Top legacy 7,517B | Arc | curve `0x722c...` / token `0x00004E97...` | reserve 312.05 USDC; mcap 3,407.78 | $0 now; self-trigger loses 108.78 | live, ungraduated, pair=0 | `arc_fork_top_vuln_curve_self_trigger_grid.log` |
| Top mcap/v4-migration 7,649B | Arc | curve `0xac89...` / token `0xcD303...` | reserve 520.81 USDC; mcap 3,850.93 | $0 (different template, Uniswap-v4 migration, no WarpDex pair) | live, ungraduated | `arc_live_reads.json`, `arc_curve_scan_summary.json` |
| Other legacy 7,517B curves | Arc | up to 74 classified (e.g. `0x3454...`, `0x5329...`, `0x1fa6...`) | reserves 0–119.33 USDC; mcap <=3,022 | $0 now; all need >=65k buyer | live | `arc_all_curves_scan.json` |
| Graduated curves (5) | Arc | e.g. `0x991d...`, `0xff32...`, `0x05ab...`, `0x3daf...`, `0x96f8...` | migrated | $0 (all `migrated()=true`, reserve=0) | closed | `arc_live_reads.json` |
| Other 7,979-byte template (17) | Arc | curves in scan | small | not this bug | scan only | `arc_curve_scan_summary.json` |

- **Duplicate/overlap check:** `pocs/INDEX.csv` contains only EX-358 for CircleWarp; no other EX dossier/report references CircleWarp/WarpDex. Known batch overlap candidates (EX-400/401 Keys vs EX-51; EX-371 vs EX-150) are unrelated. No duplicate GO created.
- **Caps:** realizable value capped by live exit after graduation: WarpDex router swap of dumped tokens (1% LP fee + 0.3% protocol/creator split; already included in fork result). If no curve ever reaches graduation, realizable value is $0.

## 7. Timing, locks and maturity

- **Gate:** a buyer must push `marketCap = totalSupply*vUsdc/vTokens` from **max 3,850.93** to `graduationMcap = 69,000e18` (69,000 USDC). Exact formula: `x_needed = sqrt(69,000e18 * x0*y0 / totalSupply)`; minimum external net USDC needed is **11,621.731... USDC** net / **11,739.12 USDC gross** on FEF3, and **11,708.43 USDC gross** on top legacy curve `0x722c...`. Attacker cannot manufacture it profitably (self-trigger grid).
- **Permissionless trigger?** No: attacker can cause graduation by spending ≥11.7k USDC itself, but loses money; any profitable trigger requires a third-party buyer (victim) not present at pin.
- **Locks >24h:** none for attacker capital except locked preseed tokens until graduation/unwind; no maturity date. Maturity_date empty, maturity_days 0.
- **Dated calendar:** T0 now (2026-12-30): no live victim/gate. To execute conditionally: (1) preseed pair on chosen legacy token with 1–1,000 USDC dust (tx in one block), (2) monitor `curve.graduated()`/buys; if no graduation, unwind seed via sell/burn (loss ~1–2% + gas), (3) when a buy crosses 69k mcap, victim tx already includes inline migration; same/next tx burn LP + swap tokens via WarpDex router (atomic exit), (4) bridge USDC Arc→Ethereum via Relay/CCTP (~5 s, 0.46%). No scheduled gate/epoch exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: curve/factory upgrade or pause; legacy vs v4 template mismatch; WarpDex pair code | L | H | Verified code hashes at fresh pin; only target 7,517-byte template; fork-execute exact runtime with mock at USDC facade | M |
| Market: no victim/graduation; token/curve illiquidity; price impact | H | H | Decisive blocker: max mcap 3,850 vs 69,000; no trades since dossier pin; unwind seed if no graduation | H (no GO) |
| Execution: tx revert/gas spike; Arc native-USDC precompile unsupported by revm; nonce/ordering | M | M | Fresh fork with mock facade; preflight reads; own node; keep gas buffer; abort if not graduated | M |
| MEV/front-running: copycat pre-seeds same pair / avoids token; public pair creation | M | H | Private RPC/direct node; atomic preseed tx; monitor; tiny dust exposure; do not race large inventory | M–H |
| Bridge: Relay/CCTP contract/latency; wrapped USDC mint/burn; minimum amounts | L | M | Live Relay quote 0.054%/0.461%; fallback CCTP; only bridge after profit; small amounts okay | L |
| Regulatory/legal: market manipulation/token launchpad; sanctions/allowlist; Arc permissioning | L | M | USD-stable pair, no securities sale; check jurisdiction/ToS; irrelevant for $0 NO-GO | L |
| Counterparty: factory owner upgrade/admin; creator fee claim; hook/MEV module; USD stable issuer | M | M | Curves deployed immutable; factory upgraded independently; pin/hash verify; no privileged role needed | L–M |
| Token behavior: non-standard ERC20/revert/fee-on-transfer; hooks pause trading | L | M | Fork exact token runtime; test mint/burn/transfer; abort on unexpected behavior | L |

**Worst-case loss:** conditional preseed with 1 USDC + gas loses ~$1.02 if no graduation/unwind (or ~$10–20 on a 1,000 USDC seed); self-trigger with 11,739.12 USDC loses **$108.78–$133.49** plus gas and bridge (~$55–70 round-trip at 0.51% => ~$165–$205 total loss). With 1,000 USDC conditional preseed and bridge, worst-case ~$1,010 if token illiquid; no borrowing needed. At current state best action is do nothing; no funds sent.

## 9. Execution package

- Files: `broadcast/README.md` (commands, addresses, abort conditions, explorer links, cross-chain and private-mempool notes), `broadcast/submit.sh` (dry-run default; chain-id and env guards; broadcast deliberately blocked for NO-GO), `broadcast/run.sh` (wrapper), `broadcast/arc_execute.py` (chain-native dry-run/unsigned tx planner; reads `RPC_URL`, optional `TARGET_TOKEN`,`TARGET_CURVE`,`B1_USDC_WEI`; never prints keys), `broadcast/ArcExploit.s.sol` (auditable Foundry reference for fork tests; Arc native-USDC precompile `0x1800...` is not revm-executable so fork evidence uses mock at `0x3600...` facade), `broadcast/unsigned_txs.json`, `broadcast/foundry.toml`.
- Exact dry-run command: `cd execution-campaign/reports/EX-358-circlewarp-preseed-pair-migration-theft/broadcast && RPC_URL="https://rpc.mainnet.arc.io" ./submit.sh --dry-run --stage preseed`. Expected output: JSON with chain_id 5042, Live state fields (vUsdc/vTokens/usdcReserve/graduated/getPair), preseed 5-step plan; exits with “DRY-RUN ONLY”. Captured in `evidence/broadcast_dry_run.log`.
- Preflight/abort: chain id 5042; `curve.token()==TARGET_TOKEN`; if `graduated()` or WarpDex `getPair!=0` preseed aborts; exit stage requires graduated; self-trigger requires `ALLOW_SELF_TRIGGER=YES` (loss warning); broadcast requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` env and still aborts as NO-GO.
- Simulation/fork evidence: `evidence/arc_fork_FEF3_victim_15k.log`, `arc_fork_FEF3_victim_grid.log`, `arc_fork_FEF3_self_trigger_grid_near_threshold.log`, `arc_fork_top_vuln_curve_self_trigger_grid.log`.
- Private-mempool submission: no documented Arc private relay; use own node/direct RPC with private key in env only; never public mempool. If ever GO on a conditional victim, submit preseed and exit via private node and monitor; because no live trigger this is dormant.
- Rollback/exit: if seeded pair does not graduate, sell seed tokens back to curve (`sell` at ~1% fee + slippage) and/or burn LP; the script does not sign/send any transaction; no approvals are left because exit approvals are scoped to WarpDex router.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **No reachable gate at fresh pin 39,018,330:** 690/690 curve states scanned; max non-graduated market cap **$3,850.93** vs **$69,000** graduation threshold; minimum headroom **$65,149.07**; the only 5 graduated curves all have `migrated()=true` and reserve 0; FEF3 state unchanged since dossier pin (~1.5 days).
2. **Self-trigger is not an economic trigger:** fresh fork grid on top legacy curve shows minimum loss **-$108.78** at ~$11,708–$11,740 gross spend; FEF3 minimum loss **-$133.49**; even a zero-fee flashloan cannot repay itself, and no Arc flash lender was verified.
3. **Profit requires a third-party buyer** spending ≥$11.7k–$65k to cross graduation after an attacker preseed; no such victim/volume exists or is scheduled. Conditional max 13,704.168091 USDC (15k victim, 1k seed) is realizable only if that buyer appears; current realizable net = **$0**.
4. Dossier omitted template variants: the top TVL/MC curve and 189 curves are a newer 7,649-byte Uniswap-v4-migration template with no WarpDex pair, so not affected by this bug; the legacy template is the 7,517-byte curve sample.

What would flip to GO: a legacy 7,517-byte curve approaching graduation (market cap near 69,000) with a real buyer/volume already present and a live pending buy transaction/observable trigger; then preseed pair with dust (≤$500) and exit atomically; category likely `triggerable_conditional` if attacker can front-run/observe the trigger, or `executable_within_budget` only if a permissionless profitable trigger exists (currently none). Residual caveats for parent: 410 curve code sizes were rate-limited (`code_size=0`) though all 690 states resolved; template classification count of legacy curves is a lower bound; arc precompile exact native-USDC behavior verified by live RPC state/facade and dossier PoC mock, not by revm execution of `0x1800...` (documented `UNVERIFIED` revm limitation).

## 11. Evidence index

- `evidence/arc_pinned_block.json` — Arc block 39,018,330 header/hash/timestamp.
- `evidence/arc_code_hashes.json` — raw runtimes, byte sizes and keccak hashes for all key contracts at pin.
- `evidence/arc_live_reads.json` — raw `eth_call` responses at pin: factory tokenCount, WarpDex allPairsLength, FEF3/top-vuln/top-7649 getState/migrated/pair/usdcReserve, 5 graduated migrated=1, getPair=0 for targets.
- `evidence/arc_all_curves_scan.json` (690 rows) + `evidence/arc_curve_scan_summary.json` — all-curve scan; max non-grad 3,850.93, graduated count 5, template counts/limits.
- `evidence/arc_fork_FEF3_victim_15k.log` — fork reproduction at 39,018,330: attacker +13,704.168091 USDC; pair 0xd28C..., reserves 16,121.657683 USDC / 322.678M tokens.
- `evidence/arc_fork_FEF3_victim_grid.log` — victim grid (b1=1 → +83.87; 10 → +806.60; 100 → +5,775.65; 500 → +12,124.74; 1000 → +13,704.17).
- `evidence/arc_fork_FEF3_self_trigger_grid_near_threshold.log` — FEF3 self-trigger losses (-133.49 min).
- `evidence/arc_fork_top_vuln_curve_self_trigger_grid.log` — top legacy 0x722c self-trigger losses (-108.78 min).
- `evidence/arc_calculations.json` — exact curve formula/threshold arithmetic, economics, flashloan matrix, cross-chain quotes.
- `evidence/arc_cross_chain_quotes.json` — live Relay ETH→Arc / Arc→ETH USDC quotes.
- `evidence/broadcast_dry_run.log` — captured chain-native dry-run output (no tx signed/sent).
- **UNVERIFIED blockers:** (1) exact Arc native-USDC precompile `0x1800...` cannot be executed in revm; verified via live RPC state and dossier mock at facade; all affected contracts otherwise exact; (2) 410/690 curve code sizes not returned by batch `eth_getCode` due Arc RPC rate limit (states all 690 resolved; no curve near graduation); (3) identity/behavior of any future buyer is unknown; (4) dust Relay minimum for <$0.05 amounts not tested (conditional profit path only).
