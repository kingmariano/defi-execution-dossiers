# EX-425 — Manifesto — Canto

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:52:00Z / Canto block 21975909
**Dossier:** `extractables/conditional/EX-425-manifesto-wcanto-bond.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The WCANTO bond `0xb6FdEd...` still has a stale oracle (`assetPrice()=73,599,700` = $0.735997 vs DEX value $0.00130) and a public `deposit()` that pulls 2× WCANTO and mints a 100% equal fee to the owner, but **Canto mainnet is halted at block 21,975,909 (2026-08-10T14:50:24Z)** — 143 days with no new block. State is readable and the fork PoC executes deterministically: 400 WCANTO -> 7.359976448 MNF -> 15.270885 NOTE gross, but the real AMM cost to buy 400 WCANTO is **1.073251 NOTE** (dossier used a wrong linear 0.517853 NOTE), so the one-pool net is **14.197634 NOTE (~$14.21)**, and the optimized max across all verified WCANTO pools + the atomic JIT staking subpath is **18.344427 NOTE (~$18.36)** if the chain were live. **Expected net now is $0**: no transaction can be mined, LayerZero Canto support ended 2026-07-31, and no bridge can settle. Verdict is **NO-GO** on verified chain liveness; what would flip it is Canto resuming block production with this state preserved and a live bridge/gas route.

## 1. Dossier re-derivation against live state

- Chain Canto mainnet id 7700; fresh `eth_blockNumber` = `0x14f5365` = **21,975,909**, block hash `0x74c6a8fa31659533e1ca1e5e806583cc5ca67709cb15bf2dd8814787d71abf72`, timestamp **1786373424 = 2026-08-10T14:50:24Z**; `eth_getBlockByNumber(21975910)` returns `null` (evidence `canto_block_raw.json`, `negative_controls.txt`). Dossier pinned the same block; chain has not advanced.
- Deployed code hashes at pin (`evidence/canto_snapshot.json`): WCANTO bond size 11,983 bytes codehash `0x76ee2693...`; Staking size 4,244? (staking code size stored; see snapshot); MNF `0xfC65316f...` (9 dp) totalSupply **20,552,951,138,248 raw**; Treasury totalReserves **72,022,719,821,921**, totalDebt 0, excessReserves **51,469,768,683,673** raw MNF.
- Bond live reads: `available()=true`, `bondPrice()=271,740`, `assetPrice()=73,599,700`, `bondPriceInUSD()=19,999,982,478,000,000,000`, `terms()=(5, 271740, 1000, 10000, 1e24, 259200)`, `principle()=0x826551890Dc65655a0Aceca109aB11AbDBd7a07B` (WCANTO), `maxPayout()=205,529,511,382` raw MNF. The vulnerable check/path is present and not paused/upgraded (no proxy; direct CREATE deployment).
- Fork re-derivation at block 21975909 (`evidence/fork_tests.log`): `test_bond_poc_deal_canto` PASS — `deposit(200 ether)` returns **7,359,976,448** raw MNF, pulls all 400 WCANTO (double `transferFrom`), MNF totalSupply delta **+14,719,952,896** raw (equal owner fee); after `warp(+259201)` `redeem` pays 7,359,976,448 raw MNF; sale into NOTE/MNF pair pays **15,270,885,015,257,069,259** raw NOTE. `test_jit_rebase_2` PASS — flash swap 5 MNF from NOTE/MNF pair, stake, 2 rebases, claim/unstake: profit **578,929,487** raw MNF sold for **2,495,765,703,821,262,558** raw NOTE (~$2.498), epoch 14→17 and `epoch.distribute=0` afterward (one-shot backlog).
- Dossier difference table:

| Item | Dossier | Live at pin | Difference |
|---|---|---|---|
| WCANTO address in dossier text | 39-hex-char `0x826551890Dc65655aAceca109aB11AbDbD7a07B` | verified `0x826551890Dc65655a0Aceca109aB11AbDbD7a07B` (`principle()`, symbol WCANTO, 18 dp) | dossier dropped a `0`; PoC code used correct address |
| 400 WCANTO cost | 0.517852868769322080 NOTE linear spot | **1.073251267210254321 NOTE** via live NOTE/WCANTO pair swap (400 is 51.6% of 775.13 reserve) | dossier ignored price impact; net 14.753032 → **14.197634 NOTE** one-pool (fork log) |
| Bond terms/prices/supply/pools/staking | exact values in dossier | all match live at block 21975909 | no change (chain frozen) |
| Chain liveness | "halted; state readable" | still halted 2026-12-31; block 21975910 null; DefiLlama deprecated, TVL $0 | blocker persists 143 days |
| Max extraction | ~27 NOTE spot cap, 14.75 NOTE demonstrated | **18.344427 NOTE** optimized net across all verified WCANTO pools + JIT | pool-aware optimum computed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Canto:** No live route. Historical: app.canto.io LayerZero (CANTO/cNOTE, ~20 min) — LayerZero's 2026-07-24 support update lists Canto offchain/DVN/Stargate support ending **2026-07-31**; Gravity Bridge (WETH/USDC/USDT/wstETH, `bridge.blockscape.network`, minutes); Celer cBridge Canto contract `0xD46F8E428A06789B5884df54E029e738277388D1` / vault `0xD33289644740eF5F488b0270f812F7B18B500935` (WBTC/BNB/BUSD/IBEX). All require Canto consensus and block production; no live quote or settlement is available while halted.
- **Canto → ETH:** Profit asset NOTE. On-chain exit is NOTE → USDC via NOTE/USDC pair `0x74f29Af6525839f18ff6f03280005664D869F547` (1,149.267426704960457958 NOTE / 1,150.361177 USDC = **$1.00095/NOTE**), then Gravity/cBridge USDC to Ethereum historically; fallback LayerZero CANTO/WCANTO. None settle while halted.
- **Gas token:** CANTO. DEX-implied $0.00130/CANTO; DefiLlama $0.00061. Need ~0.0001 CANTO for 4 tx (~$0.00003), but no bridge/CEX deposit route is live. Net repatriated value today: **$0**. See `evidence/bridge_routes.md`.

## 3. Private mempool / front-running

Canto is a Cosmos-SDK EVM chain with a public CometBFT validator mempool; there is **no Flashbots Protect, MEV Blocker, bloXroute/Merkle/Titan builder or chain-native private relay**. Mitigation: execute deposit and redeem as direct atomic calls from a trusted/own Canto RPC node, avoid pre-signing/leaking txs, split no more than necessary. A copycat sees the permissionless `deposit` call only if the tx is gossiped before inclusion and could copy it; however the first deposit does not lock the pool and any copy adds the same MNF mint, so the main theft is the public mint itself rather than a sandwich. Atomicity is inherently broken by the 3-day vest. Moot while chain halted.

## 4. Flashloan feasibility

- **1. Atomic flashloan of required asset (WCANTO): IMPOSSIBLE.** No Aave V3/Balancer V2/Uniswap V3/Morpho/Euler deployment verified on Canto; only UniswapV2-style pairs. NOTE/WCANTO holds 775.134296696749718849 WCANTO, USDC/WCANTO holds 1,120.023247716150757345 WCANTO, Matrix/WCANTO holds 5,886.402578391214060337 WCANTO; flash-swap fee 0.3%. Even if 400 WCANTO were flash-swapped (fee 1.2 WCANTO ≈ 0.00157 NOTE), `deposit()` consumes 2× amount immediately and the MNF payout is locked by `vestingTerm=259,200s`; fork test only redeems after `vm.warp(+259,201)`. Same-tx repayment is impossible.
- **2. Acquisition-only flashloan: IMPOSSIBLE atomically** for the same vesting lock. Non-atomic alternative is self-funded purchase of 400 WCANTO for 1.073251 NOTE (or optimized 1,096 WCANTO for 2.899278 NOTE across pools) and a 3-day wait.
- **3. LP/receipt/PT token flashloan:** sMNF is a rebasing receipt token with no verified lending/flash source; LP tokens do not help. The **NOTE/MNF pair MNF flash swap is feasible and fork-tested** for the secondary JIT path: borrow `5,000,000,000` raw MNF, repay `5,015,045,135` raw MNF (**0.015045135 MNF fee ≈ $0.07193**), profit `578,929,487` raw MNF → **2.495765703821262558 NOTE** ($2.498) in one atomic tx (gas 802,552 in fresh fork).
- **4. Flashloan + collateralized loop: IMPOSSIBLE** — no lending market accepts WCANTO/sMNF/MNF on Canto.
- **5. Cross-chain / non-atomic variant:** bond is non-atomic due 3-day vest; best funding is own NOTE on Canto (0.66–2.90 NOTE, << $500). Cross-chain funding/repatriation unavailable while halted.
- **6. Final determination:** JIT subpath **feasible** (NOTE/MNF pair flash swap, 0.3% fee, $0.07193, net $2.498); WCANTO bond path **impossible atomically** (3-day lock), non-atomic self-funded. `verdict.json`: `flashloan_feasible=true` for the JIT component, provider NOTE/MNF pair, fee $0.07193. Even the flash-tested JIT subpath cannot execute today because Canto is halted, so expected net now is $0.

## 5. Minimum capital and loopability

- All-in minimum (basic 400-WCANTO path): principal **0.66–1.07 NOTE** ($0.66–$1.07) depending on pool split; fork-tested single-pool cost 1.073251 NOTE; gas ~623k–698k gas at 50 gwei = 0.031–0.035 CANTO ≈ $0.00004. Add 3-day lock of the WCANTO principal and vaulted MNF. **Fits $500 easily** (min capital ≈ **$0.67** split / **$1.07** fork-tested; optimized max route needs **2.91 USD** of WCANTO). Cross-chain bridge fixed fees (~$0.50–$2) would still leave net positive if a live route existed, but none does.
- Loopability: **not loopable in practice** (`loopable=false`, `loops=0`). Each deposit mints MNF linearly; repeat deposits stack until the NOTE/MNF pool (27.064185816156962593 NOTE) is exhausted, but each requires another 3-day vest and the first deposit already captures most of the pool. There is no epoch/stream accrual; the JIT rebase backlog is one-shot (epoch 14→17 then distribute=0). Binding constraint: Canto liveness → NOTE/MNF exit depth; stop condition when marginal MNF sale price falls below its 0.0704 NOTE cost or gas.

## 6. Maximum profit and siblings

- Optimized at pinned state across every WCANTO source pool with verified counterpart value (NOTE/ WCANTO, USDC/WCANTO, Matrix/WCANTO, cOHM/WCANTO, WAIT/WCANTO, cMoon/WCANTO), selling all MNF into NOTE/MNF (0.3% fee) and including the 0.578929487 MNF JIT profit: acquire **1,096 WCANTO** for **2.899278 NOTE** (allocation 336 NOTE-pool, 482 USDC-pool, 278 Matrix-pool), mint **20.745 MNF**, sell for **21.243705 NOTE**, **net 18.344427 NOTE ≈ $18.36**. Capped by NOTE/MNF reserve 27.064186 NOTE. The single 400-WCANTO fork path nets **14.197634 NOTE ($14.21)** on 1.073251 NOTE cost.
- Sibling table (`evidence/siblings.json`): WCANTO inactive bond `0x589d...` available=false ($0); active ETH bond `0x5B3E...` $180/MNF vs $4.78 market (loss-making, $0); active USDC bond `0x46D6...` dust payout ($0); NOTE/LP/other ETH/USDC bonds available=false; NotePool `0x8Fc2...` holds 5,722.17 MNF but 0 NOTE and policy-only swapBack/moveFunds; old MNF v1 `0xD038...` has a NOTE pair but no mint/conversion from MNF V2. No cross-chain identical deployment found. What caps total: NOTE/MNF pool 27.06 NOTE.
- Duplicate/overlap: only EX-425 in `pocs/INDEX.csv` mentions Manifesto; no prior EX report targets any Manifesto address; JIT and bond share the same exit pool and are counted once (`evidence/duplicate_overlap_check.md`).

## 7. Timing, locks and maturity

- Execution window: none while chain halted (last block 2026-08-10T14:50:24Z). If Canto resumes: buy WCANTO → approve → `deposit(amount)` at T0; MNF is locked with `vestingTerm=259,200s` (3 days) → earliest redeem T0+3d+1s → sell MNF to NOTE/MNF → swap NOTE/USDC → bridge to ETH.
- Dated calendar (hypothetical resume date R): R: fund CANTO/NOTE on Canto; R: acquire 400–1,096 WCANTO + deposit; **R+3 days**: `redeem(recipient,false)`; R+3d: sell MNF into NOTE/MNF, swap NOTE→USDC; R+3d: bridge to ETH (~minutes–20 min if Gravity/LayerZero were live, currently not).
- Ways to shorten: no early redeem; secondary market for pending bond payout does not exist; splitting deposits does not reduce vest per deposit; smaller slice still waits 3 days. The JIT path is atomic (no lock) but is one-shot $2.50 and also blocked by chain halt.
- Next gate: none permissionless can restart Canto; no victim/keeper needed.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Chain liveness (Canto halted/reorg) | H | H | Do not broadcast while block age >1h; run.sh aborts on stale head | H — verified halted 143 days |
| Smart contract (bond fixed/changed, deposit reverts) | L | H | Fork preflight asserts available/assetPrice/bondPrice/pools at pin; no proxy | M |
| Token behavior (fee-on-transfer, WCANTO wrap) | M | M | Exact pair swap amountIn and balance checks; fork-tested | L |
| Market (NOTE/MNF price impact / no exit) | H | M | Optimize size to pool depth; max 27 NOTE; precompute quote | M |
| Execution (gas, RPC, nonce) | M | M | Trusted RPC, preflight, gas 50 gwei (~$0.00004) | L |
| MEV/front-running/copycat | M | M | Public mempool; single calls; no private relay on Canto | M |
| Bridge/repatriation failure | H | H | No live route; LayerZero ended 2026-07-31; fallback CEX none verified | H |
| Regulatory/legal (Canto/NOTE, sanctions) | L | M | Self-custody, no KYC path; jurisdiction review before bridging | L |
| Counterparty/admin (owner setBondTerms/pause) | M | H | Permissionless call atomically; no owner dependency for deposit; frozen state | M |
| Rebase/JIT backlog change | M | L | JIT only $2.50; included in max but not needed for GO | L |

Worst-case loss: principal WCANTO acquisition (≈$1.07 basic / $2.91 optimized) + gas (~$0.00004) + if bridging is attempted on a live chain, bridge fee (~$0.50–$2) and stuck-funds risk; **current worst-case loss is $0 if you do not broadcast, and any attempted broadcast on the halted chain just fails for gas**. If chain resumes and pool moves, worst-case realized loss is capped at the WCANTO purchase + gas because MNF can be held/sold later.

## 9. Execution package

- `broadcast/script/ManifestoBond.s.sol`: two-stage Foundry script (`STAGE=1` buy WCANTO+approve+deposit; `STAGE=2` redeem+sell MNF for NOTE). Requires env `CONFIRM_BROADCAST=1`, `PRIVATE_KEY` (read from env via `vm.envUint`, never logged), `RPC_URL`, `STAGE`; asserts chain 7700, bond available, oracle/bondPrice unchanged, sufficient NOTE.
- `broadcast/test/ManifestoPreflight.t.sol`: read-only fork preflight at block 21975909 (`RPC_URL` env); asserts frozen state, reproduces bond sale (`14.197634 NOTE` net) and JIT flash profit (`2.495766 NOTE`).
- `broadcast/run.sh` (default dry-run runs forge tests; guarded broadcast checks fresh block <1h old then runs forge script with `--broadcast`), `broadcast/submit.sh` (broadcast-only wrapper; aborts without `CONFIRM_BROADCAST=1`), `broadcast/foundry.toml`, `broadcast/unsigned_tx_deposit.json` and `unsigned_tx_redeem.json` (unsigned calldata templates with placeholder sender `0x...0001`; sign locally), `broadcast/README.md` (addresses, exact commands, expected output, abort conditions, explorer links: `https://explorer.mainnet.dteam.tech/canto/address/0xb6FdEd38434BC74d281210F2D2E0BA8bDD833FDa`).
- Copy-paste dry-run: `RPC_URL=<canto-rpc> ./run.sh`. Broadcast (only if chain live): `RPC_URL=<canto-rpc> PRIVATE_KEY=<env> CONFIRM_BROADCAST=1 STAGE=1 ./run.sh`, wait >=259,200s, then `... STAGE=2 ./run.sh`. Never put keys in files/CLI args.
- Private-mempool command: none exists on Canto; submit via trusted RPC/own node.
- Rollback/exit: Stage 1 is irreversible (WCANTO consumed, MNF vests). If Stage 2 fails, MNF remains in sender wallet and can be sold later; worst-case loss is WCANTO acquisition + gas. If oracle/bond terms change before Stage 1, preflight aborts with no funds spent.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**. Decisive verified blocker: **Canto mainnet is halted at block 21,975,909 (2026-08-10T14:50:24Z)**; `eth_getBlockByNumber(21975910)=null`, confirmed by DTEAM explorer and DefiLlama's deprecated-chain status; LayerZero Canto support ended 2026-07-31 and no live bridge route exists. Therefore no transaction can be mined, no vesting can mature, and no profit can be repatriated: **expected net now = $0** (max theoretical if live = **18.36 USD** from 18.344427 NOTE, min capital ≈$0.67 split / $1.07 fork-tested, 3-day vest maturity). What would change the verdict: Canto resumes producing blocks with this state intact **and** a working ETH↔Canto bridge/gas route returns; then re-run the preflight (assetPrice still 73,599,700, available true, pools intact) and this becomes `maturity_gated` (~$14.21–$18.36 net after 3 days). Residual caveats: dossier WCANTO address typo and linear-cost error; `payoutFor(200e18)` view returns a 1e9-scaled number (7,359,976,448,075,367,049) while actual `deposit` return is 7,359,976,448 raw — fork behavior is authoritative. No broadcast/sign/approve/transfer performed.

## 11. Evidence index

- `evidence/canto_snapshot.json` — fresh block/state/codehash snapshot at block 21975909 (RPC raw reads for MNF, Treasury, bond, pairs, staking, sMNF).
- `evidence/canto_block_raw.json` — full latest block header + `block_plus_1 = null` + latest block number.
- `evidence/fork_tests.log` — fresh forge fork log (`test_read_state`, `test_bond_poc_deal_canto`, `test_bond_from_market_pair`, `test_jit_rebase_2` all PASS).
- `evidence/broadcast_dryrun.log` — guarded broadcast package dry-run output at pinned block.
- `evidence/wcanto_pair_scan.json` — full 466-pair Canto DEX factory scan, WCANTO liquidity and counterpart verification.
- `evidence/economics_calc.json` — exact prices, costs, corrected dossier arithmetic, optimized max.
- `evidence/flashloan_hypotheses.json` — all flashloan hypotheses with exact fee/repayment math.
- `evidence/bridge_routes.md` — ETH↔Canto routes, halt evidence, LayerZero/DefiLlama status.
- `evidence/dossier_reconciliation.md` — dossier-vs-live difference table.
- `evidence/siblings.json` — all Manifesto bonds/pools/staking siblings checked.
- `evidence/negative_controls.txt` — liveness null-block checks and negative controls.
- `evidence/duplicate_overlap_check.md` — 435-dossier/prior-report overlap check.
- UNVERIFIED: live bridge quote and bridge fee for ETH→Canto ETH↔Canto cannot be obtained because the chain is halted and LayerZero support ended; exact resume date unknown (blocker itself is verified).
