# EX-168 — ApeDAO (vAPE MasterChef MC3) zero-amount `deposit` repeat-claim — Fantom Opera

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:08:04Z / pinned block **124503818** (hash `0x000574da00000ad6c957772921a4d7377491c3209c73fdac441af7fb420dfc1f`)
**Dossier:** `extractables/conditional/EX-168-apedao-vape-deposit0.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live** at fresh pin 124503818: MC3 `0xe3Ad…fA33` pays pending vAPE on `deposit(1,0)` but only writes `user.rewardDebt` inside `if (_amount > 0)`, so an existing staker can repeat `deposit(1,0)` (38 calls, verified on fork) after permissionless `massUpdatePools()` and drain the entire MC3 vAPE balance **7,216,198,748,802,681,992,337,180,714 wei**. Selling through the vAPE/WFTM and WFTM/USDC Spooky pairs yields **6,854,936,062,981,264,982 wei WFTM → 3,900,211 raw USDC ($3.900211)** at pin.
- **Decisive blocker 1 — existing-staker key gate:** the caller must be an existing staker with positive pending rewards. Live state has 42 active positions across **20 unique stakers, all EOAs (zero code)**; 34 positions (16 unique addresses) have pending >0. A fresh wallet cannot create pending post-emission: `deposit` calls `updatePool` then sets `user.rewardDebt` to the updated accumulator; fork negative control with a funded 1 WFTM fresh stake returned pending 0 and gained 0 vAPE. There is no transferable receipt/staker token and no permissionless way to manufacture the gate.
- **Decisive blocker 2 — profit < $5:** gross realized exit is **$3.900211**; Fantom gas 3,899,449 × 1.025013 gwei = 0.00399699 FTM = **$0.00228**; **net $3.89793**. Family-wide maximum including legacy MC2/MC1 is $3.89793 (MC2 old vAPE has no DEX pair; MC1 supply 0).
- **Decisive blocker 3 — cross-chain/repatriation not verified / no active route found:** Across rejects chain 250, deBridge excludes 250, Relay chains list excludes 250, LiFi returns HTTP 429, Binance FTMUSDT/FTMUSDC/FTMETH status is `BREAK`. Gas is available on the default existing staker (1.028075 FTM), but repatriating USDC from Fantom to the ETH treasury is blocked or uneconomic.
- **Flashloan:** unnecessary — zero principal; only ~0.003997 FTM gas ($0.00228); no lender/fee required; and no flashloan can acquire the existing-staker private-key gate. Complete guarded package included.

## 1. Dossier re-derivation against live state

- **Addresses / code at fresh pin 124503818** (`evidence/live_state_raw.json`, raw calls in `evidence/rpc_calls_raw.json`):
  - MC3 `0xe3AddfE4194062bD2C8011a3E51322887236871d`: runtime 5,402 B, keccak `0xe852b1f2cebe48a7acd59e16bd718f7b8e45a818d2f0c3686f780bbd9b8966c5` (matches dossier).
  - vAPE `0x6A2d140f66FBf1B910ec45c4cF17F9f21b195a77`: runtime 3,018 B, keccak `0x69032d4f79ff113fefc39c52424e364deab68e691862e6cdfc0a16aa5a92e3a8`; totalSupply `60,382,274,806.291050903119999607`; owner MC3.
  - Spooky vAPE/WFTM pair `0xf3C7…Af33`: token0 WFTM, token1 vAPE; reserves `[32779607239542412065, 27209057131188154292419011189, 1645036510]` (stale timestamp 2022 but swap executes on fork). Spooky WFTM/USDC pair `0x2b4C…Fc75c`: token0 USDC, token1 WFTM; reserves at fresh pin `[1022244887118, 1791280772373202506769886, 1798142039]`.
  - MC2 legacy `0x0E8f…Ca88` holds 649,298,877.192874800389348872 old vAPE; old vAPE `0x1FD0…3111` Spooky/Sushi/Spirit `getPair(WFTM)=0`. MC1 `0x477a…f229` old vAPE supply 0.
- **Exact bug path:** `deposit(pid,amount)` calls `updatePool(pid)`; if `user.amount > 0` computes `pending = user.amount * accvAPEPerShare / 1e12 - rewardDebt` and `safevAPETransfer(msg.sender,pending)`; `rewardDebt` is updated **only** inside `if (_amount > 0)`. `withdraw(pid,0)` has the same missing debt update. `safevAPETransfer` caps payment at MC3's vAPE balance.
- **Live state:** MC3 vAPE balance before massUpdate `1,032,254,011,015,325,670,498,086,575 wei`; after permissionless `massUpdatePools()` on fork `7,216,198,748,802,681,992,337,180,714 wei`; attacker `0x149C4d3976a8901Af1c61F95409E109dCcDE5E27` pid1 `userInfo.amount=100000000000000000000` (100 WFTM), `rewardDebt=803553310997625026500000000`, `pendingRewards=192163223711206071700000000`. 38 deposit(1,0) calls drain MC3 to 0; user.amount and rewardDebt remain unchanged (asserted in fork test). `evidence/stakers_and_routes_raw.json` and `stakers_ftm_balances_and_providers.json` show 42 active rows, 34 pending>0 rows, 20 unique users (all `eth_getCode=0x`, EOA), 16 unique pending addresses.
- **Fork re-execution at fresh pin (`evidence/fork_fresh_pin_all.log`):** all 3 tests PASS:
  - `test_fresh_pin_existing_staker_drains`: 38 calls, vAPE gained 7,216,198,748,802,681,992,337,180,714; WFTM out 6,854,936,062,981,264,982; USDC out **3,900,211 raw**; gas_used_exploit 3,899,449.
  - `test_fresh_wallet_zero_pending_negative_control`: fresh address pending before 0; after funding 1 WFTM + deposit(1,1 WFTM) pending after stake 0; gained vAPE 0.
  - `test_old_mc2_still_drains_worthless_old_vape`: old MC2 pending 993,980,590,155,837,763,349,400,000; gained same; old vAPE has no DEX pair.
- **Dossier differences table:**

| Item | Dossier (pin 124497084) | Live observation (fresh pin 124503818) | Difference / assessment |
|---|---:|---:|---|
| Pin block/time | 124497084 / 2026-12-23T22:17:47Z | 124503818 / 2026-12-24T20:08:04Z | +6,734 blocks; no MC3 Deposit/Withdraw/EmergencyWithdraw logs after old pin; balances unchanged |
| MC3 / vAPE codehash | `0xe852…66c5` / `0x6903…e3a8` | exact same | unchanged |
| MC3 vAPE before massUpdate | 1,032,254,011,015,325,670,498,086,575 | exact same | unchanged |
| Attacker pending / rewardDebt | 192,163,223,711,206,071,700,000,000 / 803,553,310,997,625,026,500,000,000 | exact same | unchanged |
| vAPE/WFTM reserves | 32.779607239542412065 WFTM / 27.209B vAPE | exact same | stale 2022 pair still holds reserves and swaps |
| WFTM/USDC reserves | 1,022,805.418619 USDC / 1,790,269.093143 WFTM | 1,022,244.887118 USDC / 1,791,280.772373 WFTM | USDC exit price $0.570678/WFTM |
| USDC output | 3,904,555 raw | **3,900,211 raw** | −4,344 raw (−$0.004344) due reserve change |
| Stakers | 42 active, 34 pending>0 | 42 active rows, 34 pending>0 rows, 20 unique users (16 unique pending), all EOAs | added decisive EOA/key gate quantification |
| Gas | 3,826,779 @1.025001 gwei | 3,899,449 internal @ live 1.025013 gwei = 0.00399699 FTM ($0.00228) | slightly higher gas, still dust |
| Net | ~$3.90 | **$3.89793** | below $5; NO-GO |

- **Path reachable?** Yes for an existing staker; no pause/admin guard on MC3 (code has owner only for add/set; no pause/sweep). Owner `0x1b176…` cannot rescue MC3 vAPE directly; only existing stakers can claim pending via deposit/withdraw. `massUpdatePools` is permissionless and final emission mint still pending (`lastRewardTime` 2022 < endTime 1643104800); live fork proved full drain.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Gas token (FTM):** default existing staker `0x149C…` holds **1.028075094455894536 FTM** (live balance at pin), far above required **0.00399699 FTM** — no funding needed if using that staker. Other existing stakers also have FTM (e.g., 0x1434… has 4000 FTM); fresh EOA has none.
- **ETH → Fantom:** live routes tested (`evidence/bridge_routes_fantom.json`): Across API returns 400 unsupported token/chain for 250 in both directions; deBridge `/supported-chains` excludes 250; Relay `/chains` (59 chains) excludes 250; LiFi quote returned HTTP 429 rate-limit; Binance `FTMUSDT`/`FTMUSDC`/`FTMETH` symbols exist but status **`BREAK`** (delisted/halted). No active aggregator/CEX route verified; Fantom-native bridge / own-validator funding is **UNVERIFIED**.
- **Fantom → ETH:** same constraints; USDC exit on Fantom can only be sent via a verified bridge/CEX route. Binance FTM markets are `BREAK`; Across/deBridge/Relay unsupported; LiFi rate-limited. Repatriation is **UNVERIFIED / no verified live route**; even if a route exists, fixed bridge/withdrawal cost/minimum likely exceeds the $3.90 gross. Realizable value to ETH treasury cannot be counted as more than the Fantom USDC mark, and economics are below $5.
- **Net repatriated value:** gross 3.900211 USDC − Fantom gas $0.002281 = **$3.89793** on Fantom before any bridge; after any bridge fixed fee (<$3.90) and unknown route, below $5. No funding/bridge premium is recoverable.

## 3. Private mempool / front-running

- **Fantom Opera is EVM but has no private mempool/MEV relay found.** No Flashbots Protect/MEV Blocker/bloXroute private route is confirmed for chain 250; txs gossip to validators and are visible before inclusion.
- **Mitigation:** submit directly to a trusted validator/own Fantom node RPC (e.g., own geth/opera endpoint) and avoid public RPC; keep launch low-profile; execute from existing staker immediately. `FANTOM_RPC_URL` env only; run.sh defaults dry-run; broadcast requires explicit confirmation and env `PRIVATE_KEY`.
- **Copycat/front-run analysis:** 38 sequential `deposit(1,0)` calls from an EOA cannot be batched atomically in a single EOA transaction without a smart-account (all active stakers are EOAs, code size 0). After the first call, any other existing staker (19 other unique EOAs; 34 active positions) can call deposit(0) and take remaining vAPE; public gossip increases race risk. Worst-case loss is gas for partial sequence (~0.004 FTM ≈ $0.0023), not principal. This ordering risk is one more reason NO-GO.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Result / proof |
|---|---|---|
| 1. Atomic flashloan of required asset | No capital asset is required: `deposit(1,0)` moves no LP; only native FTM gas (3.899M gas × 1.025013 gwei = 0.003997 FTM ≈ $0.00228). Fantom lenders checked at pin: UniV3 factory code size 0 on Fantom; common shared-address Aave V3 Pool proxy 2,400 B and Balancer Vault 1,456 B code exist; Spooky factory/pair present. | **Unnecessary** (not infeasible): principal $0, flash fee $0. Gas is dust; capital not the blocker. |
| 2. Acquisition-only flashloan | Flashloan WFTM/USDC/Spooky LP to acquire a staker position or rewards: `userInfo` is internal accounting; fresh deposit calls `updatePool` then sets `rewardDebt = amount*acc/1e12`, so pending = 0 (fork negative control: pending after fresh 1 WFTM stake =0, vAPE gain 0). | **Impossible** to acquire the existing-staker pending-reward gate via flashloan/purchase; no tokenized staker position exists. |
| 3. LP / receipt / PT token flashloan | LP tokens staked in MC3 (e.g., 891,538 LP in pool 0) are not transferable reward positions; flashborrowing LP and depositing now still triggers updatePool and zero pending; no receipt/PT token representing user pending. | **Not applicable**; flashloaned LP does not create historical pending. |
| 4. Flashloan + collateralized loop | No lending/collateral path to the staker key; no protocol loop; profit one-shot only. | **Impossible**; gate is off-chain key possession, not leverage. |
| 5. Cross-chain / non-atomic variant | Best non-atomic route is already controlling one of the 20 staker EOAs; no acquisition path. Gas available on default staker; bridge to Fantom unverified/no active route. | **Blocked** by key gate and repatriation route; non-atomic does not help. |

**Final determination:** **unnecessary** (zero principal; gas only ~$0.00228) and **impossible** for the gate via flashloan; `flashloan_feasible=false`, `flashloan_fee_usd=0`, provider `none - flashloan unnecessary`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **$0**; Fantom gas 0.00399699 FTM = **$0.00228** if the existing staker has FTM (default 0x149C has 1.028 FTM; all active stakers are EOAs with existing balances/positions). If a fresh address were used, gas funding route is unverified/unsupported and bridge fixed cost > profit. Fits $500 budget trivially, but budget is not the deciding gate.
- **Loopability:** **no** (`loopable=false`, `loops=0`); one-shot drains all MC3 vAPE balance (7.216B) in 38 calls; after MC3 balance 0, no further rewards; `massUpdatePools` final allocation cannot be repeated because `lastRewardTime` is set to current timestamp (> endTime), future multiplier 0. Legacy MC2 drains 993.98M old vAPE but old vAPE has no DEX pair → $0 realized. Binding constraints: existing-staker key gate + total profit <$5 + no active cross-chain exit.
- **Stop condition / decay:** after full drain the vault reward balance is 0; no loop; max extractable family-wide = $3.89793.

## 6. Maximum profit and siblings

- **Gross/negotiated max:** MC3 vAPE drained 7,216,198,748,802,681,992,337,180,714 wei → exact AMM out 6,854,936,062,981,264,982 wei WFTM → 3,900,211 raw USDC = **$3.900211**. Net after gas **$3.89793**.
- **Max net:** **$3.89793** (below $5 threshold). No loop/sibling raises it above $5.
- **Sibling table (`evidence/calculations.json`, `stakers_and_routes_raw.json`, live reads):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| MC3 live farm (27 pools) | Fantom | `0xe3AddfE4194062bD2C8011a3E51322887236871d` | 7.216B vAPE after massUpdate; vAPE/WFTM pair 32.78 WFTM / 27.209B vAPE; WFTM/USDC pair 1.022M USDC / 1.791M WFTM | **$3.89793 net** (one-shot) | live bug; requires one of 20 staker EOA keys; net <$5 |
| MC2 legacy | Fantom | `0x0E8f5Ff48C01F57b5e2b34266F094f93B4B9Ca88` | 649.298877 old vAPE; Spooky/Sushi/Spirit `getPair(WFTM)=0` | $0 realized (old vAPE no DEX pair) | bug live (drains 993.98M old vAPE pending) but no exit; evidence fork test |
| MC1 legacy | Fantom | `0x477A58915730AD197Ac49B5848AA4EB9CEbff229` | 9 WFTM stake; old vAPE1 totalSupply 0 | $0 | no reward token supply/value |
| Other Spooky/Sushi/Spirit vAPE pairs | Fantom | factory `getPair` calls | only Spooky vAPE/WFTM `0xf3C7…` exists | same liquidity | no extra venue found |
| Cross-chain siblings | — | — | deployer lineage 6 creations + 1 pair by EOA 0x1b176…; no factory/other chains | $0 | complete lineage scan in dossier/eve; no other family |

- **Duplicate/overlap check:** `pocs/INDEX.csv` maps EX-168 only to this ApeDAO dossier; no prior EX-01…EX-83 report matches ApeDAO/vAPE; no overlap with other campaign reports.

## 7. Timing, locks and maturity

- **Gate:** existing staker position with pending rewards (EOA private key). Emissions ended **1643104800** (2022-01-25); no future emissions/deposits can create pending (verified negative control).
- **Trigger:** `massUpdatePools()` is permissionless now and mints remaining 7.216B vAPE into MC3; then 38 calls immediate. No oracle/epoch/keeper wait; no lock; `maturity_days=0`, `maturity_date=""`.
- **Execution calendar:** T0 (requires owning a staker key): call `massUpdatePools` → 38 `deposit(1,0)` calls → transfer vAPE + two pair swaps → USDC to beneficiary. All possible in minutes on Fantom; no lock. However gate can never be manufactured for a fresh key and cross-chain exit unverified.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual risk |
|---|---|---|---|---|
| Smart contract: MC3 drained/state changed, pair reserves emptied, token behavior/transfer issues | M | H | Preflight MC3 codehash, staker position/pending, MC3 vAPE balance, pair reserves/token order; execute immediately; abort on mismatch | Stale 2022 vAPE/WFTM pair could be emptied/changed by another actor; only ~$3.90 |
| Market/exit: vAPE/WFTM pair is stale (blockTimestampLast 1645036510) and thin (32.78 WFTM); USDC output 3.90 | H | M | Live reserve checks and exact AMM math; atomic swap sequence; tiny size | Slippage/reserve change reduced output $0.004 vs dossier; exit remains <$5 |
| Execution: key-control gate requires existing staker EOA (20 unique EOAs, 34 active positions; no contract/transferable position) | H | H | Only execute if user already controls one of these keys; no way to manufacture; preflight checks pending>0 | For any fresh wallet path is impossible; decisive NO-GO |
| MEV/front-run/order: public Fantom gossip; 38 sequential txs from EOA cannot batch; other stakers can drain after first call | H | H | Direct validator/own RPC, private launch, immediate sequence, low profile | Copycat/other staker can take rewards; residual front-run risk high; loss gas only |
| Bridge: no verified live ETH↔Fantom route (Across unsupported, deBridge excludes 250, Relay excludes 250, LiFi 429, Binance FTM BREAK) | H | M | If route required, verify independently or use own validator; otherwise cannot repatriate; gas already on staker | USDC stranded on Fantom; cannot count as ETH treasury value; fixed fee would exceed profit |
| Regulatory/legal: exploiting live farm; sanctions/KYC; disclosure | L | M | Authorized security research; permitted jurisdiction; coordinate disclosure | Low value but legal/ethical residual |
| Counterparty/admin: MC3 owner EOA `0x1b176…` could not sweep but could it alter? owner only add/set; no pause/sweep; deployer inactive | L | L | Live read owner/poolLength/rewardsToken; no admin path needed | If owner changed pool? owner could add pool but cannot remove reward balance; MC3 vAPE only leaves via staker claims |
| Token behavior: vAPE standard ERC20; MC3 safevAPETransfer caps at balance; pair token order WFTM/vAPE and USDC/WFTM | L | L | Fork tests assert token order, balances, output; exact reserves | None material |

**Worst-case loss:** gas only: full sequence 3,899,449 gas = 0.003997 FTM ≈ **$0.00228**; if partial failure after some calls, remaining gas ~same micro-cost; if using bridge funding to a fresh address, fixed bridge loss/minimum ~$0.5–1 (unverified route) is unrecoverable; no principal/locked capital. Even successful max profit is ~$3.90 (<$5).

## 9. Execution package

- **Files (`broadcast/`):** `script/Exploit.s.sol`, `run.sh`, `submit.sh`, `unsigned_txs.json`, `foundry.toml`, `README.md` (+ vendored `lib/forge-std/`, unlisted). Evidence includes `evidence/ApeDaoFresh.t.sol`.
- **Exact commands:** dry-run (no key, pinned block):
  ```bash
  export RPC_URL=https://fantom.drpc.org
  ./run.sh --dry-run 124503818
  # outputs: VAPE_DRAINED 7216198748802681992337180714; WFTM_OUT 6854936062981264982;
  # USDC_OUT 3900211; DRYRUN_DEPOSIT_CALLS 38; DRYRUN_MC3_VAPE_REMAINING 0; DRYRUN_USDC_OUT 3900211
  ```
  Broadcast (NO-GO package; only if intentionally controlling a staker key):
  ```bash
  export CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES
  export PRIVATE_KEY=...   # env only; must derive to STAKER_ADDRESS
  export STAKER_ADDRESS=0x149C4d3976a8901Af1c61F95409E109dCcDE5E27
  export BENEFICIARY=<your Fantom USDC address>
  ./run.sh --broadcast
  ```
- **Preflight checks/abort conditions:** chain id 250; MC3 codehash `0xe852…`; STAKER EOA zero code; `userInfo(1,staker).amount>0`, `pendingRewards>0`, MC3 vAPE balance>0; pair token orders/reserves; broadcast only if PRIVATE_KEY derives to STAKER_ADDRESS and both confirm gates set. Aborts on fresh wallet/zero pending/drained MC3/wrong chain; script itself reverts if no vAPE gained.
- **Expected dry-run output:** in `evidence/broadcast_dryrun.log` (above exact values). Broadcast guard abort tested in `evidence/broadcast_guard_abort.log` (aborts without CONFIRM_BROADCAST).
- **Simulation/fork evidence:** `evidence/fork_fresh_pin_all.log` (all 3 tests PASS at block 124503818; includes fresh-wallet negative control and old MC2).
- **Private-mempool submission:** no private relay on Fantom; use direct trusted validator/own node RPC; no public-mempool submission recommendation; no way to atomically batch EOA calls — sequence 38 separate txs from staker; abort if any copycat/other staker drains first.
- **Rollback/exit plan:** if `massUpdatePools` lands and you cannot claim (no staker key), MC3 holds 7.216B vAPE available to any staker; you cannot reclaim gas; no principal at risk. If partial deposits fail, remaining vAPE stays in MC3 claimable by any staker; no rollback. If success, beneficiary receives 3.90 USDC on Fantom; exit/repatriate only via verified route (unverified). Do not broadcast this NO-GO package without explicit key control and acceptance of <$5 net.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive verified blockers: (1) caller must control one of 20 existing staker EOAs (42 active positions, 34 pending>0; no contracts; fresh deposit accrues 0 pending — fork negative control); (2) maximum realized net $3.89793 < $5 GO threshold even if gate were satisfied; (3) no verified live ETH↔Fantom bridge/CEX route (Across/deBridge/Relay exclude 250; Binance FTM markets BREAK; LiFi 429), so repatriation to ETH treasury is unverified/uneconomic; (4) 38 sequential EOA txs on a public-gossip chain let other stakers front-run/drain.
- **What would flip to GO:** user proves control of one of the 20 active staker EOAs **and** a live verified Fantom→ETH route exists whose fee/minimum keeps net ≥$5 — impossible on current numbers because gross max is only ~$3.90; absent an external subsidy or much larger new pair liquidity, this stays NO-GO. Alternatively a future protocol change/event creating transferable stakes or direct higher-liquidity exit would need re-derivation, but current state cannot exceed $3.90.
- **Residual caveats:** vAPE/WFTM pair is stale from 2022 and thin; USDC exit is 3.90; gas price and pair reserves may drift; all exact numbers at pin 124503818.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw state at dossier pin 124497084 and fresh pin 124503818: code hashes, MC3/vAPE/pair reserves, attacker pending/userInfo, pools.
- `evidence/rpc_calls_raw.json` — all raw JSON-RPC calls/responses.
- `evidence/stakers_and_routes_raw.json`, `evidence/stakers_ftm_balances_and_providers.json` — 42 active rows / 34 pending / 20 unique EOA stakers, FTM balances, provider code checks.
- `evidence/bridge_routes_fantom.json` — Across/deBridge/Relay/LiFi/Binance live route attempts.
- `evidence/fork_fresh_pin_all.log` — PASS logs for exploit, fresh-wallet negative control, and legacy MC2; `evidence/ApeDaoFresh.t.sol` harness.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_guard_abort.log` — dry-run PASS and broadcast guard abort.
- `evidence/calculations.json` — exact arithmetic, gas/net, sibling table, dossier differences.
- **UNVERIFIED:** live ETH↔Fantom bridge/CEX route (Across/deBridge/Relay unsupported; LiFi HTTP 429; Binance FTM symbols `BREAK`); liveness/interface of Fantom shared-address Aave/Balancer code (not needed since zero principal); exact broadcast gas of 38-tx EOA sequence (fork internal 3,899,449 gas; on-chain tx overhead/gas price may add dust). None can rescue the <$5 economics or the existing-staker key gate.
