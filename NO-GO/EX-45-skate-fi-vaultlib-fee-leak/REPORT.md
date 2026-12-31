# EX-45 — Skate Fi / Range Protocol VaultLib `burn()` fee leak — Mantle

**Verdict:** **NO-GO** · **Category:** `no_go` · **Confidence:** HIGH
**State checked at:** 2026-12-22T00:24:10Z, Mantle block **104,884,369** (dossier pin 104,868,643 also re-read and byte-identical)
**Dossier:** `extractables/executable_now/EX-45-skate-fi-vaultlib-fee-leak.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live.** VaultLib `burn()` caches `managerBalanceX/Y` before `_withdraw()` collects pool fees, then `_applyPerformanceFee()` increases `managerBalance`, but `burn()` subtracts the **old cached** balance from the post-collection passive balance. The burner receives `f * performanceFee/10000 * grossFee` of the manager's newly booked performance fee.
- **State unchanged since the dossier:** all 15 target state reads (`totalSupply`, `getUnderlyingBalances`, `getCurrentFees`, `managerBalanceX/Y`, `paused`, impl slot, etc.) are byte-identical between blocks 104,868,643 and 104,884,369 (15,726 blocks / 8h44m); proxy and implementation bytecode unchanged; `paused=false`.
- **Live fork result on exact deployed bytecode (pinned 104,884,369):** at `mult=1` (`f=1/2`) profit = **36,685 USDT units + 66,895,096,716,978,363 WMNT wei = $0.049458 gross**, **$0.034523 net on Mantle after package gas** ($0.014934); at `mult=12` (~$457.71 capital, the $500-budget optimum) profit = **$0.091306 gross / $0.076372 net on Mantle**. Theoretical `f→1` cap = **$0.098915 gross** (fork `mult=1000` gives $0.098816) and old `managerBalance` (~$218.3) is **not** stealable (negative controls prove it).
- **Decisive blockers:** maximum extractable value **$0.0989 < $5** threshold; even total across all priced live siblings is **~$0.397 < $5**; and cross-chain funding/repatriation from Ethereum costs **$0.23–$1.33 one-way** (more than the entire leak), so **all-in net from the ETH treasury is negative**.
- **Expected net now:** **$0.034523** on Mantle at `mult=1` (broadcast default), **$0.076372** at `mult=12`; **negative** after bridge/swap costs from ETH.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Skate Fi (formerly Range Protocol), Liquidity Manager; Mantle mainnet chain id **5000**.
- **Addresses (all live-verified):**
  - Vault proxy (EIP-1967 UUPS): `0x9cB639eB1320552B3f5a288549A5b6aB0BE9623B`, runtime 680 B, keccak `0x47306120746ee5ae11a4ea8e75e1e77047ab5cc526bc706330007703375489de`.
  - Implementation: `0xfd1bFd323332002403A299Ea061305251B400fA8` (verified `RangeProtocolVault`, solc 0.8.4), runtime **14,276 B**, keccak `0x2d797c5402d2f4b65f1d8aea363f8d47f4b63118272f3efbf00547fbdfa4694a`. **Dossier discrepancy:** dossier states "runtime 11,182 B"; live runtime is 14,276 B. EIP-1967 slot is the same `0xfd1bFd...` at both pins; linked library `VaultLib` is `0xe621D00cB578bCaC68896E55D60a20317c893E55` (18,018 B). Dossier's size claim is wrong/outdated but its implementation address and bug derivation are correct.
  - Factory `0xCCA961F89a03997F834eB5a0104efd9ba1f5800E`; factory owner `0x56D9901451A7A753ac8251F355951E582691d3a0` (contract, 6,754 B; exact timelock/owner identity UNVERIFIED).
  - Manager `0x84b43ce5fB1FAF013181FEA96ffA4af6179e396a` (EOA, 0 B code).
  - tokenX USDT `0x201EBa5CC46D216Ce6DC03F6a759e8E766e956aE` (6 dec); tokenY WMNT `0x78c1b0C915c4FAA5FffA6CAbf0219DA63d7f4cb8` (18 dec); iZiSwap pool `0xCddf50c3DfAc95939167eff4c05D38781f549Ea9`; leftPoint 267180 / rightPoint 287220.
- **Exact bug path in deployed code** (verified source `contracts/libraries/VaultLib.sol:burn()` at official verifier; full excerpt in evidence):
  1. `burn()` reads `burnVars.managerBalanceX/Y = state.managerBalanceX/Y` **before** `_withdraw(liquidityBurned)`.
  2. `_withdraw()` burns pool liquidity and `pool.collect()` transfers gross fees `fee0/fee1` into the vault; `state.pool.collect` sweeps all accrued fees.
  3. `_applyPerformanceFee(state, fee0, fee1)` adds `fee * performanceFee / 10_000` to `state.managerBalance`, then `_netPerformanceFees` computes net fees.
  4. `passiveBalanceX = tokenX.balanceOf(this) - burn0` uses the **pre-collection** cached `burnVars.managerBalanceX` in `if (passiveBalanceX > managerBalanceX) passiveBalanceX -= managerBalanceX;`. The new performance fee is never removed from `passiveBalanceX/Y`.
  5. `amountX = burn0 + floor(passiveBalanceX * burnAmount / totalSupply)` pays the burner `f` of gross fees rather than net; excess is `f * perfFee/10000 * grossFee` for `f = burnAmount / (totalSupply + mintAmount)` after the attacker's mint.
  - The strict `>` equality edge (V-RMV-VUL-004) is **not reachable** at current state: vault token balances strictly exceed manager balances (`195,804,148 > 186,433,381` USDT units; `174,763,661,346,860,455,899 > 167,159,638,787,582,000,040` WMNT wei). Negative controls confirm old manager balance is unchanged by the leak (it only increases by the new performance fee).
- **Live state read at pinned block 104,884,369** (raw JSON in `evidence/mantle_live_state_raw_104884369.json`; block header `mantle_block_104884369.json`):
  - `totalSupply() = 18,779,244,839`
  - `getUnderlyingBalances() = (10,031,104 USDT units, 146,848,141,073,480,852,269 WMNT wei)`
  - `getCurrentFees() = (660,337 USDT units, 1,204,111,740,905,610,563 WMNT wei)`
  - `performanceFee() = 1000`, `managingFee() = 0`, `paused() = false`, `mintStarted() = true`, `inThePosition() = true`
  - `managerBalanceX() = 186,433,381`; `managerBalanceY() = 167,159,638,787,582,000,040`
  - Vault token balances: USDT `195,804,148`, WMNT `174,763,661,346,860,455,899`
  - Pool liquidity (position `0xb5b203...`): `6,325,296,618` (enough depth for $38-$500 round trip).
- **Reachability:** `mint`/`burn` are external `nonReentrant whenNotPaused`, unprivileged; `paused=false`; manager/factory roles only pause/upgrade/collect, not needed. No prior exploitation: fees and manager balances are identical to the dossier pin; no fee collection happened.
- **Fork verification:** `broadcast/test/SkateForkControls.t.sol` on exact deployed proxy/impl at block 104,884,369 — 7/7 tests pass, including 1000-run fuzz `mult∈[1,12]`. Log `evidence/fork_test_104884369.log`.
  - `mult=1`: profit X `36,685`, profit Y `66,895,096,716,978,363`; gas deploy 740,526 + approvals 99,090 + execute 720,084 = **1,559,700 gas**; at 50.001 gwei = 0.0779814 MNT = **$0.014934**; gross **$0.049458**; net on Mantle **$0.034523**.
  - `mult=12`: profit X `67,726`, profit Y `123,498,631,699,235,607`; gross **$0.091306**; net after gas **$0.076372**.
  - `mult=1000` (f→1, ~$38k capital): gross **$0.0988157**; below the computed bound $0.098915.
  - Negative controls (all pass): (a) fees already pulled / performance-fee zero → profit X=0, Y=-1 wei; (b) second mint/burn cycle after fees zero → X=0, Y=-10,911,741,783 wei; (c) manager collects old balance first → identical leak 36,685 / 66,895,096,716,978,363 (proves old managerBalance not stolen); (d) balance > managerBalance strict guard; (e) large-mult second cycle cannot recover old manager balance.

### Difference table (dossier vs live)

| Item | Dossier at 104,868,643 | Live at 104,884,369 | Difference |
|---|---|---|---|
| Block / time | 104,868,643 / 2026-12-21 15:39:58Z | 104,884,369 / 2026-12-22 00:24:10Z | +15,726 blocks / 8h44m |
| Impl address / slot | `0xfd1bFd...` | `0xfd1bFd...` | same |
| Proxy/impl code | unchanged | keccak as above; identical at both pins | same |
| Claimed impl runtime | 11,182 B | **14,276 B** | **dossier size claim wrong** |
| totalSupply | 18,779,244,839 | 18,779,244,839 | same |
| Underlying [USDT units, WMNT wei] | [10,031,104, 146,848,141,073,480,852,269] | identical | same |
| Net fees [units, wei] | [660,337, 1,204,111,740,905,610,563] | identical | same |
| performanceFee / managingFee / paused | 1000 / 0 / false | 1000 / 0 / false | same |
| managerBalance [X,Y] | 186,433,381 / 167.1596 WMNT | identical | same |
| Dossier `mult=1` gross/net after gas | $0.049588 / $0.042919 (mint+burn gas 689,990 only) | fork: $0.049458 gross / $0.034523 net after full package 1,559,700 gas | prices drifted (WMNT $0.19332→$0.1915); package includes deploy+approvals; direct 4-tx EOA gas would be ~790k → ~$0.0419 net |
| Dossier `f→1` max theft | ~$0.099 | $0.098915 computed / $0.098816 fork | same |
| Sibling total max leak | dossier says ~$1–3 gross fees across vulnerable vaults | priced live fees: target $0.0989 + zkFair $0.0782 + ETH $0.0500 + $0.0243 + Mantle $0.0192/$0.0089/$0.0052/$0.0019 + Scroll $0.0080 + Zeta $0.1026 = **$0.3972 max f→1** | dossier's "~$1–3" is gross fees not leak; current leak max <$0.40 |
| Arbitrum `0x9e62` siblings | 4 vaults, 0 pending fees, 40% split future | live fees `[0,0]` on all 4; impl slot unchanged; code hash fetched | same (no current extraction) |

## 2. Cross-chain funding and repatriation (ETH treasury)

All quotes via LiFi aggregator API on 2026-12-22; raw in `evidence/lifi_quotes_*.json`; Mantle docs excerpt in `evidence/mantle_docs_excerpt.txt`.

| Route | Contract / protocol | Asset | Fee | Time | Min | Failure modes |
|---|---|---|---|---|---|---|
| ETH → Mantle canonical | `L1StandardBridgeProxy 0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012` on Ethereum; `l2TokenBridge()=0x4200...0010` on Mantle; messenger `0x676A...7120` | ETH→MNT/WMNT or bridged ERC20 (USDT) | L1 gas + L2 gas only (~$0.06–0.1 at 0.087 gwei L1 base fee; L2 ~$0.007) | L1 inclusion + L2 block, minutes | any (dust uneconomic) | L1 congestion; bridge proxy admin msig; L2 sequencer downtime; ERC20 mapping mismatch |
| ETH → Mantle fast (Relay) | LiFi Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` on Ethereum; tool relaydepository | ETH→WMNT | 0.03 ETH ($44.6)→0.231198 WMNT; fee $0.1115 LiFi + $0.1170 Relay + $0.0714 L1 gas = **$0.2299**; 0.35 ETH ($520)→2701.27 WMNT via Squid: fee **$1.3272** + gas $0.0664 | 4 s / 105 s quote | no fixed minimum observed at $44.6 | aggregator/bridge counterparty, slippage, route change, relayer downtime |
| Gas token / token acquisition | Bridge to native MNT/WMNT → wrap MNT via WMNT `deposit()`; swap ~24% value to USDT via Merchant Moe V2 MNT/USDT v22 pool (fee 25, ~$1.23M TVL per Aave forum) or LiFi/Relay aggregator (Diamond 0x1231... code 5,176 B) | MNT/WMNT ↔ USDT | pool fee ~0.05–0.25% + price impact negligible at $38–$458; aggregator fee ~$0.1–0.3 | seconds | pool minimum dust | exact Merchant Moe router address not independently verified (UNVERIFIED); fallback CEX (Binance/OKX Mantle network, KYC) |
| Mantle → ETH canonical | `L2StandardBridge 0x4200...0010` → prove/finalize via `OptimismPortalProxy 0xc54cb22944F2bE476E02dECfCD7e3E7d3e15A8Fb` | MNT/WMNT/USDT→ETH | L2 gas + L1 prove/finalize gas (~$0.01 + $0.05–0.2) | **12 h** finalization (docs after 23 Sep 2025 OP Succinct; **7-day fallback** if ZK pipeline fails) + prove/finalize tx | any | delay, portal/proxy admin msig, L1 gas spike, ZK pipeline fallback |
| Mantle → ETH fast | LayerSwap via LiFi quote | USDT→ETH | 0.10 USDT→0.00003912 ETH; fee **$0.0412** + gas $0.0026 | 25 s | ~$0.10 min | LP/relayer liquidity/counterparty, fixed-fee floor makes $0.09 profit uneconomic |
| Fallback | CEX deposit/withdraw (Mantle network) | MNT/USDT | trading/withdrawal fees >$0.5 + KYC | minutes–hours | exchange minimums | regulatory/KYC, counterparty freeze |

- **Net repatriated value:** at `mult=1`, gross $0.049458; if capital is already on Mantle, net after package gas $0.034523, then swapping WMNT→USDT/MNT + returning via LayerSwap (fixed $0.0412 + gas) **consumes more than the profit**; via canonical 12h bridge L1 prove/finalize gas (~$0.05–0.2) also exceeds it. If capital is on Ethereum, funding 0.03 ETH ($44.6) costs **$0.23** and funding 0.35 ETH ($520) costs **$1.33** one-way — **3–30× the entire maximum leak ($0.0989)**. All-in net from an Ethereum treasury is **≈ −$0.25 at $38-scale** and **≈ −$1.4 to −$2+ at $500-scale**, before return bridge. Therefore **no positive repatriated net** exists.
- **Shortest practical calendar:** bridge ETH→Mantle (fast 4s–105s), swap ~$0.1–0.3, execute atomically (1 tx, <1 block), swap WMNT→USDT/MNT (~seconds), return via LayerSwap (~25s) or canonical 12h; no lock >24h even on canonical path (12h; fallback 7d only if ZK outage).

## 3. Private mempool / front-running

- **Mantle has no public mempool by design.** Mantle docs (`evidence/mantle_docs_excerpt.txt`): "in Mantle v2 Tectonic, the tx pool is designed to be private. If you want to submit a transaction, you need to configure op-geth to send the transaction to the sequencer. The sequencer will then process transactions in the transaction pool in the order of their base fee and priority fee."
- **Exact route:** submit via the Mantle RPC (`RPC_URL`, e.g. official `https://rpc.mantle.xyz` or provider) which forwards to the Mantle sequencer's private tx pool. There is **no verified permissionless Flashbots/MEV Blocker/Titan/Merkle builder endpoint on Mantle**; do not route Mantle exploit txs to `rpc.flashbots.net` (Ethereum-only). Use Flashbots Protect (`REDACTED`) or MEV Blocker (`https://rpc.mevblocker.io`) only for the Ethereum-side L1 bridge deposit/approval if funding from L1.
- **Copycat/front-run analysis:** `getCurrentFees()` and the vault state are public; any searcher watching the vault or Mantle blocks can replicate the same `mint`+`burn` and steal the same fees. A copycat needs ~$38 (m=1) and sees the target only after the first tx if private; however sequencer-visible orderflow and block-level monitoring remain risks. The provided executor executes mint+burn **atomically** in one tx (after deploy/approvals), so mid-tx copying is impossible; if a copycat gets its own tx in first, our `MIN_PROFIT` guard reverts. Worst-case exploit loss is gas only (~$0.015 on Mantle); no principal is lost because `execute` is atomic. If approvals/deploy were done publicly, they are harmless (executor pulls only from `msg.sender`).

## 4. Flashloan feasibility

- **Atomic flashloan of required USDT+WMNT (self-funded alternative):** unnecessary at `mult=1` because capital is only **$38.14** and returned same tx. Standard Aave V3 flashloan fee is 5 bps: on $38.14 = **$0.0191**; adding package gas $0.0149 leaves **~$0.0154 net** at m=1, less than self-funded $0.0345. At `mult=12`, flash fee on $457.7 = **$0.2289 > gross $0.0913** → **negative**. Therefore flashloan is strictly worse and not needed. Exact interface: `IPool(address provider).flashLoanSimple(receiver, asset, amount, params, 0)` with `FLASHLOAN_PREMIUM_TOTAL()=5` bps; **Aave V3 Mantle reserve availability/address not independently fork-tested (UNVERIFIED; unnecessary for the verdict)**.
- **Acquisition-only flashloan:** borrow USDT/WMNT to acquire vault capital? The vault needs both tokens directly; a flashloan of ETH/MNT plus swap inside tx adds swap fees/slippage > profit; self-funded $38–$458 is simpler and fits $500.
- **LP/receipt/PT token flashloan:** this vault's shares are not listed on any identified lending market; burning borrowed shares destroys the borrowed asset and cannot be repaid; no ERC-3156 flash-mint of vault shares. **Infeasible / no market found** (UNVERIFIED absence of OTC share borrow; not needed).
- **Collateralized loop:** no lending market for the vault share or leverage path; a loop would only add interest/flash fee; no liquidations/leverage in this non-GHO iZi vault. **Infeasible/unnecessary.**
- **Non-atomic substitute:** EOA can approve→mint→burn in 3–4 separate txs with own $38 capital; same economics minus executor deploy gas (~$0.0067 saved) but exposes fee capture between mint and burn to copycats and requires manual burn; package uses atomic executor for safety. Not a funding substitute beyond own capital.
- **Verdict:** **flashloan unnecessary (capital is dust at m=1); impossible/bad at m=12 economics; no LP/receipt source.**

## 5. Minimum capital and loopability

- **All-in minimum (m=1):** **on-chain capital $38.157125** (principal **$38.142191** returned same tx + package gas **$0.014934**); **all-in from ETH treasury ~$38.47** (adds LiFi/Relay one-way fee+gas $0.2999 + small USDT swap ~$0.007). Direct EOA 4-tx variant gas ~790k ≈ $0.0076, slightly lower.
  - Principal: `10,031,104` USDT units + `146,848,141,073,480,852,269` WMNT wei = **$38.142191** (returned same tx; exists only for tx duration).
  - Gas: 1,559,700 gas × 50.001 gwei = 0.0779814 MNT = **$0.014934** (package; direct EOA ~790k gas ≈ $0.0076).
  - Token acquisition from ETH: bridge 0.03 ETH ($44.6) → WMNT costs **$0.2999** fees+gas (quote) + ~$0.007 swap MNT/USDT; return bridge >$0.04; **all-in from ETH treasury ~$38.47 and net negative**.
  - Lock: **0 h** (same tx; no vesting/cooldown).
  - **Fits $500?** Yes — principal $38.14; optimal budget use `mult=12` principal **$457.706** + gas $0.0149 = **$457.72**, leaving ~$42 buffer (and bridge/swap costs if not already on Mantle). No shortfall.
- **Loopability:** **not loopable on the same vault.** First `mint`+`burn` collects all accrued pool fees (`getCurrentFees`→0) and books the performance fee; second cycle returns zero/negative (`0 X`, `-10.9e9 Y wei` in negative control). New fees accrue only when other users trade; no way to manufacture fees profitably. Stop condition: `getCurrentFees()==0` (or net < minProfit). One-shot per vault; 9 live sibling vaults with fees (plus target = 10 total) can be done independently (total max $0.397 f→1, still <$5).
- **Profit vs size curve:** profit linear in `f = mult/(1+mult)`; capital linear in `mult`. $500 budget ⇒ max mult ~13 (capital $495.85; gross ~$0.09185; net ~$0.0769); m=12 safe. Decay: none over time except competing collectors/upgrades; fees can grow with trading.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** The vault's iZiSwap pool has liquidity `6,325,296,618` and the vault holds $38.14 underlying per 1× totalSupply; $500 round-trip causes negligible pool price impact (vault burns/withdraws its own proportional liquidity; no external swap until converting profit). Binding constraint is **accrued fees**, not liquidity. `getCurrentFees` net = $0.890244; gross = X 733,707 units / Y 1,337,901,934,339,567,292 wei. Leak at `f` = `f * 0.10 * gross`. Absolute cap `f→1` = **$0.098915** gross; fork m=1000 = **$0.098816**. At $500 budget (m=12): **$0.091306 gross / $0.076372 net after gas**. No route to >$0.10 on this target.
- **Old manager balance:** `managerBalanceX/Y` ≈ 186.43 USDT + 167.16 WMNT = **~$218.3** is NOT extractable: all burn/large-mult/manager-collect controls show only the new performance fee leaks; strict `>` equality (V-RMV-VUL-004) is unreachable because vault balance > managerBalance; extreme f→1 leaves manager short of part of the *new* fee but not old principal.
- **Sibling table (live state at pinned blocks; full raw in `evidence/live_siblings_raw.json` / `live_siblings_summary.json`; max leak assumes f→1, before gas):**

| Chain | Vault | Impl family | Live block | Supply | Net accrued fees USD | Max leak f→1 USD | Status/evidence |
|---|---|---|---:|---:|---:|---:|---|
| Mantle | `0x9cb639...623b` (target) | 0xfd1bfd32 | 104,884,369 | 18,779,244,839 | $0.890244 | **$0.098915** | live fork-verified; min capital $38.14 |
| ZetaChain (7000) | `0xd621d9...ceb2` | 0x62fd6208 (live) | 20,755,000 | 2,748,033,283,135,689 | ~$0.9237 (0.592 USDT.BSC + 0.000224 ETH.ETH proxy prices) | ~$0.1026 | live state; $500 budget allows only f=0.179 → ~$0.0184 gross; token prices/liquidity UNVERIFIED (ZRC-20 not indexed by DefiLlama) |
| zkFair | `0xe579d8...0182` | 0xe9c45a24 | 29,988,395 | 466,267,852,936,189 | $0.703718 | $0.078191 | live state, tokens ETH/USDC priced |
| Ethereum | `0xdb3000...ffb5a` | 0xb25071dc | 26,682,347 | 9,048,665,234,088 | $0.449572 | $0.049952 | live state |
| Ethereum | `0x97e476...e3275` | 0xe69c37f7 | 26,682,347 | 53,699,050,646,413,205,389,487 | $0.219067 | $0.024341 | live state |
| Mantle | `0x4e8e63...efea` | 0xfd1bfd32 | 104,884,369 | 135,289,758 | $0.173239 | $0.019249 | live state |
| Mantle | `0xc7c033...35e3` | 0xfd1bfd32 | 104,884,369 | 16,165,399,156,156 | $0.079913 | $0.008879 | live state |
| Scroll | `0xa7a46b...7d2e` | 0x62fd6208 | 37,036,485 | 45,654,456,028 | $0.071754 | $0.007973 | live state |
| Mantle | `0xe441d2...843e` | 0xfd1bfd32 | 104,884,369 | 470,476,292 | $0.046639 | $0.005182 | live state |
| Mantle | `0xfe4eed...420a` | 0xfd1bfd32 | 104,884,369 | 88,455 | $0.017121 | $0.001902 | live state |
| Arbitrum | 4 vaults `0xec8e...`,`0xb050...`,`0x0f57...`,`0x6c33...` | 0x9e62ba49 (40% fee split: 10% perf + 30% other) | 535,513,226 | non-zero | **$0** current fees | $0 now (future 40% gross = 2/3 net leak once fees accrue) | live read; impl slot checked |
| ZetaChain (7000) | `0xa7a46b...` (same address) and `0x475996...` | 0x62fd6208 / 0x0 | 20,755,000 | 0 | $0 | $0 | zero supply |
| Arbitrum/Zeta/zkFair zero-fee & all other pre-fix vaults | see raw lists | — | — | — | 0 | 0 | no fees |
| Total priced live **including target** | | | | | | **~$0.3972** | excluding target ~$0.2983 |

- **Cap on total:** accrual and exit liquidity are tiny; every vault is one-shot until more trading fees accrue; total current leak across all priced chains ~$0.397 < $5; bridge/swap costs per chain exceed each individual leak. Arbitrum's 4 vaults have zero current fees (no immediate extraction); Zeta's priced proxy makes it ~$0.10 cap; even with all siblings, no path to $5.
- **Duplicate/overlap check:** searched `extractables/` and `execution-campaign/reports/` for Skate/Range/`0xfd1bfd`/`0x9cb639`/`VaultLib`; only EX-45 dossier/README mentions it; no other EX covers Range/Skate vaults. No duplicate.
- **Arithmetic:** `grossX=660,337*10000/9000=733,707.8→733,707`, `perfX=73,370`; `grossY=1,337,901,934,339,567,292`, `perfY=133,790,193,433,956,729`; `0.5*perfX=36,685`; `0.5*perfY=66,895,096,716,978,364` (fork floor 66,895,096,716,978,363). Prices: USDT $0.99897, MNT/WMNT $0.1915 (DefiLlama 2026-12-22). Sibling summary uses token-specific oracle prices (WMNT $0.190909 in `prices_2026-12-22.json`), giving ~0.05% differences.

## 7. Timing, locks and maturity

- **No gate, oracle, epoch, keeper, victim, or lock.** Permissionless atomic execution now while `paused=false`, `mintStarted=true`, `inThePosition=true`, `getCurrentFees>0`. Next external event: any manager `pullFeeFromPool`/`collectManager` or competing attacker burn would zero fees; or factory owner upgrade to post-fix implementation; monitor state before broadcast.
- **Maturity:** **0 days** on Mantle; funds returned in same transaction. Lock >24h only if using canonical Mantle→ETH withdrawal (12h finalization per docs, <24h; fallback 7d only if ZK pipeline fails); fast route 25s.
- **Dated calendar (UTC):** T0 2026-12-22 00:24:10Z state pin → preflight/fork verify (done) → if funding from ETH: L1 deposit (~minutes) → acquire USDT/WMNT on Mantle (~seconds) → atomic mint+burn (~one block) → swap profit (~seconds) → LayerSwap return (~25s) or canonical prove/finalize (T0+12h) or fallback 7d. No profitable entry now; calendar is informational.
- **Can gate be manufactured?** No—manufacturing fees via self-trading pays protocol/creator/pool fees larger than the 10%-of-new-fees leak; waiting only risks others collecting/upgrade.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: mint/burn reverts, upgrade/pause, hidden guard | L (paused false, impl stable; factory owner contract) | M (capital returned atomically; gas lost) | preflight codehash/impl slot/paused/fee checks; atomic executor; minProfit floor | owner upgrade/pause can occur before tx; monitor latest block |
| Smart contract: V-RMV-VUL-004 equality / old managerBalance theft | L (balance > managerBalance; controls fail to steal old balance) | H if it existed (~$218.3) | negative controls; strict guard check | move to post-fix / state change could alter; re-verify before tx |
| Market: WMNT/MNT price, USDT depeg, swap slippage | M | L ($38–$458 principal returned same tx; profit $0.09) | use exact proportional capitals; atomic; minimal hold time | price moves between bridge/swap; profit tiny |
| Execution: Mantle gas spike, RPC failure, nonce/order, key compromise | M | L–M (gas ~$0.015; key safety critical) | hardware/private key hygiene; env-only; dry-run; low MINT_MULT; verify chain id | gas 50 gwei can rise; RPC censoring/downtime |
| MEV/front-running: copycat steals fees; sequencer ordering/censorship | H (public state; permissionless) | M (leak $0.09 lost; gas loss ~$0.015) | atomic execute; Mantle private tx pool; minProfit guard; modest priority fee; do not announce | sequencer can reorder/censor; competitors watch fees |
| Bridge: canonical 12h/7d delay, proxy/portal risk, wrapped asset, Relay/Squid/LayerSwap counterparty | M | M (capital $38–$458 at risk while bridged; profit $0.09) | small amounts; canonical fallback; split routes; check quotes | bridge/LP insolvency or asset mapping; 7d fallback |
| Regulatory/legal: USDT/MNT sanctions, KYC on CEX fallback, securities characterization | L–M | L (tiny amounts; no KYC on-chain; CEX fallback has KYC) | use decentralized bridge/on-chain swaps; consult compliance | jurisdiction/OFAC/CEX policy; sanctions screening |
| Counterparty: manager/factory admin keys, upgradeability, owner contract | L (factory owner contract; manager EOA can pause/update fees; upgrade factory-gated) | H if malicious upgrade (can block or fix; not steal?) | execute fast; re-check impl/hash; only use while verified | owner could upgrade before inclusion; manager pause |
| Token behavior: USDT blacklist/fee, WMNT wrap/unwrap | L (standard tokens observed; USDT not blacklisted attacker) | M if blacklisted/upgraded | use clean address; avoid blacklist behavior; small amounts | issuer freeze/regulatory action |

- **Worst-case loss:** on-chain package if execute reverts/front-run = gas only **~$0.0149** (1,559,700 gas) plus optional approvals; if using EOA 4-tx variant ~$0.01 gas; if funding from ETH treasury and aborting after bridging/swapping, loss = bridge/swap round-trip costs ~**$0.25** at $44 scale or **~$1.4–$2+** at $500 scale (capital recoverable except fees/slippage). Principal at risk only during bridge/swap and atomic tx; no lock beyond bridge delay.

## 9. Execution package

- **Files:** `broadcast/README.md`, `run.sh`, `foundry.toml`, `src/SkateFeeLeakExecutor.sol`, `script/SkateExploit.s.sol`, `test/SkateForkControls.t.sol`, `unsigned_tx.json`, `calldata.json`, vendored `lib/forge-std/` (not authored; not listed in verdict).
- **Exact commands:** see §9/README; summary:
  - `cd broadcast; export RPC_URL=https://rpc.mantle.xyz; export SENDER=0xYourAddress; ./run.sh` (dry-run default; no tx; no key needed for simulation).
  - `CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./run.sh` only if deliberately broadcasting (env only; never in file/CLI history).
  - Fork verification: `MANTLE_RPC_URL=$RPC_URL FOUNDRY_FUZZ_RUNS=1000 forge test --match-contract SkateForkControls -vv` (evidence log).
- **Preflight checks:** chain id 5000; proxy codehash `0x4730...`; EIP-1967 slot `0xfd1bFd...`; impl codehash `0x2d79...`; paused false; performanceFee 1000; managingFee 0; net fees >0; sender USDT/WMNT balances ≥ proportional needs; minProfit floors.
- **Expected output:** preflight `chain=5000 impl=0xfd1bfd... paused=false performanceFee=1000 netFeeX=660337`; logs `totalSupply=18779244839`, `needUSDT_units6=10031104`, `needWMNT_wei18=146848141073480852269`, `netFeesUSDT_units6=660337`, `netFeesWMNT_wei18=1204111740905610563`; on success `outUSDT_units6=10067789`, `outWMNT_wei18=146915036170197830632`, `grossProfitUSDT=36685`, `grossProfitWMNT=66895096716978363`.
- **Abort conditions:** any preflight/hash/chain/pause/fee/balance mismatch; `getCurrentFees==0`; execute minProfit revert; bridge quote/slippage failure; do not broadcast if dry-run output differs.
- **Simulation/fork evidence:** `evidence/fork_test_104884369.log` (7 tests incl. 1000-run fuzz + 4 negative controls + manager solvency), `evidence/mantle_live_state_raw_104884369.json`.
- **Private-mempool submission:** Mantle sequencer private tx pool via `RPC_URL`; no public mempool; no Mantle Flashbots endpoint; L1 bridge tx via Flashbots Protect/MEV Blocker if bridging.
- **Rollback/exit:** executor is atomic; if deploy/approval lands only no risk; if execute reverts no shares/principal lost (gas only); optional revoke approvals; if using direct EOA variant and holding shares, call `burn(shares,[0,0])`; if approvals alone no principal risk. If bridge in flight, wait for canonical finalization or use fast bridge; do not attempt double spend.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

- **Decisive numbers:** maximum extractable leak at live state = **$0.098915 gross** (`f→1`, net after gas **$0.083882** theoretical max), **$0.049458 gross / $0.034523 net on Mantle** at `mult=1` (guarded broadcast default), **$0.091306 gross / $0.076372 net** at `mult=12` (~$457.71 capital, the $500-budget optimum = **expected net now within budget $0.076372**). Total across all priced live siblings ≈ **$0.3972** max. Every one is **below the $5 threshold**.
- **Single blocking fact:** *profit < $5 and all-in net is negative after ETH→Mantle funding/return costs.* Funding alone costs $0.23 (0.03 ETH quote) to $1.33 (0.35 ETH quote), more than the entire leak; Mantle→ETH return via LayerSwap costs $0.041 on a $0.10 transfer plus gas; canonical withdrawal's L1 prove/finalize gas also exceeds profit. Even if capital is already on Mantle, $0.0345–$0.0764 net on $38–$458 capital is economically trivial and capital-gated? Actually capital not gated (fits $500) but absolute value/pool fee floor disqualifies.
- **What would change the verdict:** (a) accrued net pool fees grow so that `f→1` leak exceeds ~$5 (net fees > ~$45 at 10% perf; current $0.89, ~50×) AND a low-cost route exists from ETH; (b) a much larger sibling accrues fees with better fee split (Arbitrum `0x9e62` 40% split needs ~$15 net fees to make $5 leak, currently $0; monitor); (c) if user already has capital on Mantle and ignores the $5 rule, the on-chain trade is positive $0.0345 at m=1 / $0.0764 at m=12, but cannot meet brief economics. Not GO now.
- **Residual caveats for parent:** dossier's runtime size 11,182 B is wrong (14,276 B); managerBalance is ~$218.3 but not leaked (do not misreport as extractable); Zeta sibling d621 live impl differs from dossier snapshot mapping (0x62fd vs 0xe9c45) and chain id is 7000 not 169; Zeta token prices use USDT/ETH proxies (UNVERIFIED); LiFi quotes are off-chain quotes, not executed; Aave Mantle flashloan reserve availability and Merchant Moe router address not independently verified (both unnecessary for NO-GO).

## 11. Evidence index

| File | Contents / pinned read |
|---|---|
| `evidence/mantle_block_104884369.json` | Mantle block header 104,884,369 (hash `0xa6d976...`, timestamp 2026-12-22T00:24:10Z) |
| `evidence/mantle_live_state_raw_104884369.json` | Raw JSON-RPC eth_getCode/eth_getStorageAt/eth_call at pinned block: proxy/impl/library code, EIP-1967 slot, all vault state, token balances, factory owner |
| `evidence/mantle_historical_state_104868643.json` | Same raw reads at dossier pin 104,868,643; all state calls identical |
| `evidence/fork_test_104884369.log` | Foundry fork test log: 7 tests pass, exact deployed bytecode, 1000-run fuzz, 4 negative controls (including manager collect and fees-pulled controls) |
| `evidence/live_siblings_raw.json` | Raw live reads (calls, storage slots, code) for all pre-fix vaults on Ethereum, Arbitrum, Mantle, Scroll, zkFair, ZetaChain at pinned blocks |
| `evidence/live_siblings_summary.json` | Decoded sibling table with signals/fees/values/max leak; note Zeta d621 priced with USDT/ETH proxy |
| `evidence/pre_fix_impl_code_hashes.json` | Runtime bytecode sizes/keccak for each pre-fix implementation family (Arbitrum code fetched latest due archive RPC 403) |
| `evidence/calculations.json`, `calculations.md` | All arithmetic, prices, mult curve, gas, sibling totals, bridge costs |
| `evidence/prices_2026-12-22.json` | DefiLlama token prices fetched 2026-12-22 (USDT/MNT/WMNT/ETH/tokens) |
| `evidence/lifi_quotes_mantle.json`, `lifi_quotes_realistic.json` | LiFi/Relay/Squid/LayerSwap quotes for ETH↔Mantle, ETH↔Solana, sizes, fees, times; raw JSON |
| `evidence/mantle_docs_excerpt.txt` | Mantle docs excerpt: L1StandardBridge/L2StandardBridge/Portal addresses, 12h withdrawal (7d fallback), private tx pool quote |
| `evidence/veridise_excerpt.txt` | Veridise V-RMV-VUL-002 / V-RMV-VUL-004 excerpt (cached audit artifact) |
| `broadcast/...` | Guarded executor/script/tests/README/run.sh/unsigned_tx.json/calldata.json |

**UNVERIFIED / blockers:**
- Exact Mantle factory owner type/identity (`0x56D9...` is a 6,754-byte contract; not decoded as timelock).
- Aave V3 Mantle USDT/WMNT flashloan reserve availability/address not fork-tested (flashloan unnecessary; exact 5 bps math shown).
- Merchant Moe V2 exact router address and swap calldata not independently verified; LiFi/Relay/Squid quotes are off-chain aggregator quotes at 2026-12-22, not executed.
- ZetaChain d621 ZRC-20 token market prices/liquidity not indexed by DefiLlama; valued via USDT/ETH proxies; exact Zeta chain id live 7000 vs dossier adapter 169.
- Arbitrum implementation code hash fetched at latest (publicnode eth_getCode at pinned 535,513,226 returned HTTP 403/archive error); state calls at pinned block succeeded.
- Historical state on other chains not re-read at dossier pins (only latest pinned blocks). Dossier's "runtime 11,182 B" and "~$1–3 gross fees" statements are inconsistent with live (14,276 B; ~$0.397 max leak) and are corrected here.
