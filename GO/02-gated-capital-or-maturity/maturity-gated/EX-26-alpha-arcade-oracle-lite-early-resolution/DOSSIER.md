# Alpha Arcade — Oracle-Lite premature resolution via unset `earliest_propose_ts` / ignored `resolution_time` (EXTRACTABLE, HIGH)

**Target:** Alpha Arcade (`alpha-arcade`, DefiLlama category Prediction Market, prediction-launchpad track; wave 8 agent 6, queue/audit rank 361).
**Chain:** Algorand mainnet only. **Pinned state round:** `68087948` (ledger timestamp 2026-12-21 10:38:28 UTC = `1797849508`; simulation run at round `68088166`, timestamp `1797850126`).
**Verdict:** `EXTRACTABLE` / `HIGH`. **Dossier path:** `extractables/alpha-arcade-oracle-lite-early-resolution.md`.

## 1. Protocol and deployed addresses

Alpha Arcade is an on-chain prediction market on Algorand. Its DefiLlama adapter (`projects/alpha-arcade/index.js`) counts USDC collateral in markets created by `MARKET_CREATOR = 5P5Y6HTWUNG2E3VXBQDZN3ENZD3JPAIR5PKT3LOYJAPAUKOLFD6KANYTRY` and open-order escrow apps. Full discovery (`waves/wave_8/work/alpha-arcade/recon/`, `addresses/alpha-arcade.json`) enumerated **24,141 apps created by 5P5Y**, **463 apps by YJR4D3EDL2LIBM4CWF2JH5GRPJHKZ4BHPS3HVHA5A6TGLL7UN2UUENLRMI**, and **2 perps apps by RGUFYXU3HZX63LVWSRXOYPVQWQ27KDCSH67E7OEQH5SGKLPUL4RAOSUWKA**:

| Role | Address / app ID | Evidence |
|---|---|---|
| Market creator/factory | `5P5Y6HTWUNG2E3VXBQDZN3ENZD3JPAIR5PKT3LOYJAPAUKOLFD6KANYTRY` | Adapter constant + indexer `created-applications` = 24,141 apps (22,309 markets across 17 code clusters, 1,068 Oracle-Lite apps, 5 staking pools, matcher, alt matcher, rewards distributor) |
| Target market app | app `3705323992` → `I3CTHWFOI7K66QVSL6ADFWOWTPBU6V7ZK5Q5BEIROUXWOZQAAH2TXM7VOA` | `a84548401814...` runtime 7,341 bytes; USDC collateral `4,260,099,627` micro; `yes_supply=no_supply=4,224,715,990`; `resolution_time=1798779540` (2027-01-01 04:59 UTC); `oracle_address=3BHSC...`; title “US announces end of Iranian blockade by...? : December 31, 2026” |
| Target Oracle-Lite app | app `3705322818` → `3BHSC6OETUKZAL3LGKLIWAPXHLRX7AUMX4K2CUQQYKHQCVWE4V2F4GBCX4` | `e1a3fd4fe0fc...` runtime 2,676 bytes; current Oracle-Lite family (1,050 apps); `is_setup=1, is_linked=1, status=0, earliest_propose_ts=0, dispute_window=86400, base_bond=25000000 (25 USDC), collateral=31566704, market_app_id=3705323992, ext_u1=3683917541, market_creator=5P5Y, market_friend=arbiter=YJR4` |
| Collateral | USDC ASA `31566704` (6 decimals) | Market and oracle both opt in; oracle app USDC balance 0 at pin, able to receive bond |
| ALPHA ASA | `2726252423` | Creator/manager `ARCADEBETGK6UX3OQEKAFQ5RYIQEOKFTAIYEDL5GLMAEHKCOB6CLSW36LA` |
| Oracle-Lite reward vault | app `3683917541` | Created by YJR4; holds 23,450 ALPHA; pays 50 ALPHA reward on `finalize_undisputed` to proposer if opted into ALPHA |
| Matcher | apps `3078581851` (SDK default) and `3542786691` (alt) | Compiled source hash equals deployed matcher bytecode; stateless orchestrators |

Oracle-Lite markets are identified by the market’s `oracle_address` being an application address. At the pin, **921 active unresolved markets use 921 Oracle-Lite app instances**; **626 of those** (total matched collateral **$43,267.97**) are linked, `status=0`, have `earliest_propose_ts=0`, and have a `resolution_time` still in the future (`waves/wave_8/work/alpha-arcade/recon/early_propose_scan.json`). The lead time ranges from hours to **9,018 hours** (e.g. market `3781347367`, resolution `1830315540`). All four deployed Oracle-Lite code clusters (`e1a3fd4fe0fc`, `3c48938271d6`, `46b44c9df274`, `695d5910853e`, `b38c613811f5`) contain `earliest_propose_ts` checks and **zero occurrences of `resolution_time`**.

## 2. Bug

Oracle-Lite `propose(uint8 outcome)` only gates proposal timing on the oracle app’s stored `earliest_propose_ts`:

- Disassembly `work/alpha-arcade/recon/sources/oracle_e1a3.dis.teal` lines 645–814 (`label46`, `propose`):
  - asserts `is_linked == 1`, `status == 0`, `global LatestTimestamp >= earliest_propose_ts` (lines 662–666), outcome ∈ {0,1,2}, linked market’s `is_resolved == 0`;
  - verifies a grouped USDC bond transfer `>= base_bond` and `<= 2^62`;
  - sets `status=1`, `proposed_outcome=outcome`, `deadline=LatestTimestamp+dispute_window`, `p_addr=txn.Sender`, `p_amount=axfer amount`.
  - It reads the market app’s `is_resolved` only (`label31`), **never** the market app’s `resolution_time`.
- `link_market` (`label44`, lines 522–607) accepts a caller-supplied `earliest_propose_ts` and writes it directly (`bytec 26`); on 626 live markets this value is **0** (and on 26 other linked markets it is set nonzero). The protocol linked these long-dated markets with no time lock.
- `finalize_undisputed()` (`label49`, lines 941–984) only checks `status==1` and `LatestTimestamp >= deadline` (24h/48h dispute window), sets `status=3`, `winner=proposed_outcome`, calls inner `market.resolve_market(proposed_outcome)`, and optionally calls the reward vault.
- Market app `resolve_market(uint8)` (source `market_app_approval.teal` lines 1327–1348; deployed `a84548401814` differs from compiled SDK `e1d6eac87092` by exactly one constant `956500→963500`) only asserts `txn.Sender == oracle_address`, then writes `outcome` and `is_resolved=1`. **No `resolution_time` check exists in the market app either.**

Result: anyone can call `propose(outcome)` today on 626 markets whose events are days/months in the future, wait the dispute window (86400s / 172800s), and call `finalize_undisputed()` to resolve the market to the attacker-chosen outcome. The only defense is an off-chain actor noticing and posting a 2× bond dispute (50 USDC) within the window; the contracts themselves permit premature, arbitrary resolution.

## 3. Exploit path (unprivileged attacker)

Target example: market `3705323992`, oracle app `3705322818`, `resolution_time=1798779540` (2027-01-01 04:59 UTC), ledger at simulation `1797850126` (**10.76 days early**). Attacker has no role (any account).

1. **Acquire the cheap side via split + sell the expensive side into existing bids.**
   - Target market has three live maker bids for NO (position 0, side 1) at 0.9720, 0.9715, and 0.97145 USDC/share, total **519.527236 shares** (`work/.../recon/target_market_3705323992.json`):
     - escrow `3817454411`: 100.000000 NO @ 0.972000
     - escrow `3817625549`: 319.527236 NO @ 0.971500
     - escrow `3819565193`: 100.000000 NO @ 0.971450
   - Attacker opts into YES/NO ASAs, calls `split_shares()` with `519,527,236` micro USDC (mints `519.527236` YES + `519.527236` NO) and sells all NO tokens into those maker bids (taker sell NO escrow + matcher `propose_a_match` against each bid). The maker NO bids pay the attacker at each bid price; taker seller pays the market fee (price-based fee `fee_base_percent=70000`, fee = `qty*P*(1e6-P)*70000/1e18`), netting **503.761764 USDC** while attacker keeps all **519.527236 YES**.
   - Net cost of the YES position = 519.527236 − 503.761764 = **15.765472 USDC**; bond lock is an additional 25 USDC.
2. **Propose YES now.** Build atomic group `[USDC axfer 25,000,000 micro to oracle app 3705322818, oracle.propose(1)]` with foreign app `3705323992`. `propose` succeeds despite `now (1797850126) < resolution_time (1798779540)`. Simulated transaction result: state delta sets `status=1`, `proposed_outcome=1`, `deadline=1797936526`, `p_addr=KQCO...`, `p_amount=25,000,000`; ARC4 log `0x151f7c7501` (proposal index 1).
3. **Wait `dispute_window` = 86400s (24h).** If no one disputes, call `finalize_undisputed()` (permissionless; caller can be attacker). It sets `status=3`, `winner=1`, `resolved_ts`, invokes `market.resolve_market(1)` (market sets `is_resolved=1`, `outcome=1`), and pays 50 ALPHA proposer reward (optional).
4. **Claim YES.** Send the 519.527236 YES tokens to market app `3705323992` and call `claim()`. Market pays `AssetAmount` USDC (1 USDC/share); yes_supply decreases. Attacker receives **519.527236 USDC**, recovers 25 USDC bond via `claim_bond()`, netting **+503.761764 USDC** on this single market after gas (Algorand txn fees are ~microALGO; ~0.01–0.05 ALGO).

**State snapshot at pin:** market `is_activated=1, is_resolved=0, outcome=0, yes_supply=no_supply=4,224,715,990`; market collateral balance `4,260,099,627` micro USDC; oracle app `status=0, earliest_propose_ts=0, dispute_window=86400, base_bond=25,000,000`; oracle app opted into USDC with 0 balance; `resolution_time` 10.76 days after ledger time.

**Broader impact:** 626 eligible active unresolved markets hold **$43,267.97** matched collateral (`early_propose_scan.json`); each market in `status=0` can be proposed once and, if undisputed, resolved arbitrarily early. Attackers can parallelize proposals across many markets (25 USDC bond each, returned on finalize) targeting order-book liquidity. Example far-dated market `3781347367` (“Jensen Huang out as NVIDIA CEO again by...? : December 31, 2027”, resolution `1830315540`, yes_supply 1,294.76) is proposable immediately today.

## 4. Economics (exact, target market)

| NO bid escrow | qty (shares) | price micro | gross USDC | fee micro | net proceeds USDC |
|---|---:|---:|---:|---:|---:|
| `3817454411` | 100.000000 | 972000 | 97.200000 | 0.190512 | 97.009488 |
| `3817625549` | 319.527236 | 971500 | 310.420709 | 0.619289 | 309.801420 |
| `3819565193` | 100.000000 | 971450 | 97.145000 | 0.194144 | 96.950856 |
| **Total** | **519.527236** | — | **504.765709** | **1.003945** | **503.761764** |

- Split cost: 519.527236 USDC; NO-sale proceeds: 503.761764 USDC; residual YES cost 15.765472 USDC.
- Proposal bond: 25 USDC (returned via `claim_bond` after finalize); capital locked 24h only.
- YES payout: 519.527236 USDC. **Net profit = 503.761764 USDC** (+50 ALPHA reward if opted into ALPHA; not counted). Gas: ~10–30 Algorand txns at 1000 microALGO flat → <0.001 ALGO; positive by orders of magnitude.
- **Risk/gate:** a bonded disputer can post 50 USDC with a differing outcome (`dispute`) within 86400s; the dispute goes to arbiter `YJR4` (`resolve`). If arbiter chooses disputed outcome, proposer forfeits 25 USDC bond; if KEEP_OPEN (3), status resets and market remains unresolved. Thus extraction requires no timely dispute. There is no on-chain automatic dispute or time check; 626 markets can be spammed. Off-chain watcher coverage is the only social gate and is not contract-enforced.

## 5. Before / after state and reproduction

| State | Before (round 68087948) | After `propose(1)` simulation (round 68088166) | After `finalize_undisputed` + claims (code path) |
|---|---|---|---|
| Oracle `status` | 0 | 1 | 3 |
| Oracle `proposed_outcome` | 0 (absent) | 1 | 1 (winner=1) |
| Oracle `deadline` | 0 | 1797936526 | 1797936526 |
| `p_addr` / `p_amount` | 0 / 0 | `KQCO...` / 25,000,000 | `p_claimable=25,000,000` until claim_bond |
| Market `is_resolved` / `outcome` | 0 / 0 | 0 / 0 | 1 / 1 |
| Attacker YES / USDC | 0 / 0 | holds YES (from split); paid 25 bond + 519.53 split; received 503.76 from NO bids | claims 519.527236 USDC + 25 bond = net +503.761764 USDC |

**Reproduction (read-only):**
- Exact simulated group script: `waves/wave_8/work/alpha-arcade/recon/repro_simulate_propose.py` (`python3 repro_simulate_propose.py`); output captured in `sim_propose_success.json` and `sim_repro_output.json`.
- Pinned state/evidence: `target_market_3705323992.json` (market/oracle state, all live escrows with balances/remaining quantity, fee math), `early_propose_scan.json` (626 eligible markets), `families.json` (29 code clusters), `sources/` (full TEAL sources/disassemblies and `SOURCES_EQUIVALENCE.txt` with compile hashes).
- Source equivalence: SDK `market_app.ts` compiled → `e1d6eac87092...` (deployed 4,668 markets); deployed target family `a84548401814...` differs only by constant `956500→963500`; SDK `escrow_app.ts` → `2fa38be0c2ea...`; SDK `matcher_app.ts` → `544646a33b16...`. Oracle-Lite `e1a3fd4fe0fc...` disassembly shows the exact missing check.
- To reproduce the full lifecycle locally: deploy the same `e1a3fd4fe0fc` oracle app and `a84548401814` market app (or fork Algorand state), seed USDC collateral and NO bids, execute [constructor/setup + link_market(earliest=0) + split_shares + sell NO to bid + propose(1)], advance ledger timestamp 86400s, call `finalize_undisputed()`, then send YES to market and `claim()`; assert attacker USDC delta ≈ +503.76 USDC and market outcome=1 before original `resolution_time`.

## 6. Suggested fix

1. In `propose`, enforce `LatestTimestamp >= max(earliest_propose_ts, market.resolution_time)` by reading the linked market app’s `resolution_time` (it is already a global key) before accepting proposals; alternatively set `earliest_propose_ts = market.resolution_time` in `link_market` and require nonzero `earliest_propose_ts` for all linked markets.
2. Consider rejecting `earliest_propose_ts == 0` in `link_market` for markets with a future `resolution_time`, and/or adjusting `finalize_undisputed`/`resolve` to reject resolution before `market.resolution_time`.
3. Add an explicit admin/upgrade path to fix the 626 existing `e1a3...` oracle apps and linked market configs (note `on_update` is market_friend-gated and already exists).
