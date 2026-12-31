# EX-426 — MidasDAO — Avalanche

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:22:27Z / Avalanche block 104491238
**Dossier:** `extractables/executable_now/EX-426-midasdao-clone-staking-reward-mint.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The unguarded Distributor DC `0xe463...` is still a T2 reward manager with stale `nextEpochTime=1,642,075,200` (Jan 2022), and E3 `0xe752...` still has `epoch.distribute=14,769.082148790 CROWN` queued and stale epoch endTime, so the clone mechanics are real. **But the observed exploit already executed on mainnet at block 104,382,153 (tx `0xd602...`), draining the CROWN/MIM pair to 6.635 MIM.** At fresh block **104,491,238** (2026-12-31T00:22:27Z) total observable CROWN exit liquidity is only **$0.0991** (6.635 MIM + 0.002046 WAVAX). A fresh fork attack with 0.0001 WAVAX seed leaves the pre-existing 1-wei sCROWN dust holder as the top rebase beneficiary and earns only **$0.00059 pre-gas with 2 rebases**, versus **$0.223 gas** (negative); 5 and 20 rebases are likewise negative. **Expected net now = $0, max net = $0.** Verdict **NO-GO** (historical positive profit, no current economic path; max realizable below gas and far below $5).

## 1. Dossier re-derivation against live state

- Chain Avalanche C-Chain id 43114; fresh pinned block **104,491,238**, hash `0x931918bedc85d6d845d827a40346da9c2fe43d26abb8f9ef087d15031a730743`, timestamp **1,798,676,547 / 2026-12-31T00:22:27Z** (`evidence/pin_block_raw.json`). Dossier pinned 104,478,875 and exploit block 104,382,153.
- Live state (`evidence/avax_snapshot.json`): CROWN totalSupply `2,476,282,773,613,952` raw (9 dp); sellFeePercentage `300000` (30%), buyFee `0`, swapEnabled `false`; E2 `0xeef736...` totalSupply `2,013,350,098,187,258,871`, index `402,670,019,637`, circulatingSupply **1 raw wei**, E3 balance `2,013,350,098,187,258,870`; E3 `0xe752...` CROWN balance `14,769,082,148,791`, `epoch=(5, 14,769,082,148,790, 28800, 1,642,075,200)`, `warmupPeriod=0`, `Time=CROWN`, `Memories=E2`, `distributor=DC`; DC `nextEpochTime=1,642,075,200`, `epochLength=28,800`, `info(0)=(rate 6000, recipient E3)`, `policy=owner 0x3e3f2264...`; T2 `totalReserves=1,008,767,813,418,067,123`, `totalDebt=0`, `excessReserves=1,006,291,530,644,453,171` raw CROWN, T2 holds `1,008,781,461.242823407` CROWN V1 and 0 WAVAX/MIM/USDC; rewardManagers `[0x309c..., 0xe4f5..., 0xfbe2..., 0xe463 (DC)]`. All match the dossier's post-exploit state.
- Bug code still present/callable: `DC.distribute()` is external permissionless, advances stale `nextEpochTime` by 28,800s and calls `T2.mintRewards(E3, CROWN.totalSupply()*rate/1e6)`; `T2.mintRewards` is restricted to rewardManagers but mints against stale `excessReserves` from CROWN V1 accounting; E3 `stake()` calls permissionless `rebase()` and transfers `_amount` sCROWN out of its own E2 balance; `unstake` pays CROWN. No upgrade/proxy/pause found (all direct deployments; code hashes in `avax_snapshot.json`).
- Feasibility test at fresh pin (`evidence/fork_tests.log`): `test_read_state` PASS (all values match dossier). `test_attack_2/5/20` use the real sequence (WAVAX->MIM->CROWN, `E3.stake`, `rebase` N times, `claim`, `unstake`, sell CROWN->MIM->WAVAX) with 0.0001 WAVAX seed:
  - 2 rebases: pre-gas net **+105,027,993,175,031 wei WAVAX ($0.00059)**; test gas 1,981,760 → 0.0396352 AVAX ($0.22287) → **–$0.22228**.
  - 5 rebases: pre-gas **0.000307189456722760 WAVAX ($0.00173)**; gas 2,840,169 ($0.31940) → **–$0.31768**.
  - 20 rebases: pre-gas **0.001292101612112893 WAVAX ($0.00727)**; gas 7,132,331 ($0.80210) → **–$0.79483**.
- Dossier difference table:

| Item | Dossier | Live at fresh pin | Difference |
|---|---|---|---|
| CROWN totalSupply / E2 state / E3 CROWN / T2 excess | exact values | all exact match | unchanged |
| DC nextEpochTime / E3 epoch | 1,642,075,200 / 5, 14,769.08, endTime 1,642,075,200 | exact match | unchanged |
| CROWN/MIM pair | 6.635415356927275205 MIM / 39,593.953772795 CROWN | exact match | already drained |
| CROWN/WAVAX pair | ~0.002046 WAVAX | 4,502.931458405 CROWN / 0.0020459864531981 WAVAX | match ~$0.0115 |
| Historical exploit | tx `0xd602...` block 104,382,153 net +0.107682383 AVAX (~$0.592 at $5.4994/AVAX) | receipt status 0x1, 47 logs, gasUsed 1,636,221; at live AVAX $5.62295 historical net ≈$0.6055 | matches history; not repeatable |
| Current executability | "executable_now" ~$0.59 net; "residual claims remain" | **not executable profitably now**: exit liquidity $0.0991; fresh 2-rebase pre-gas $0.00059 vs gas $0.223; residual 14,769 CROWN goes to existing 1-wei dust holder | dossier's headline is historical; current net $0 |
| MIM price | ~$0.015 | live WAVAX/MIM-derived **$0.0131954/MIM** | ~12% lower; lowers exit value |
| AVAX price | $5.4994 | live TJ WAVAX/USDC **$5.62295** | +2.2% |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche:** canonical **Avalanche Bridge (Core)** `app.core.app` / bridge.avax.network (ETH -> native AVAX, USDC/USDT; ~minutes to 10-20 min; protocol fee ~0.1% + gas, practical minimum ~$1-5) or **Stargate v2 / LayerZero** Ethereum -> Avalanche AVAX/USDC (~seconds-minutes, ~0.06-0.1% + gas). Fallback CEX AVAX withdrawal (KYC/minimum). Relay/Li.Fi live quote endpoints were unavailable (Relay returned UNAUTHORIZED_QUOTE without API key; Li.Fi rate-limited), so live quote is **UNVERIFIED**; route contracts are verified from public docs, Relay Ethereum deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`.
- **Avalanche → ETH:** profit path would be CROWN -> MIM (CROWN/MIM pair) -> WAVAX (WAVAX/MIM pair 426.129 MIM/WAVAX) -> USDC (WAVAX/USDC pair, $5.62295/AVAX) -> Avalanche Bridge/Stargate USDC -> ETH. Any bridge fixed fee (~$0.10-$2) exceeds gross exit $0.099; net repatriated value today is **$0**. Gas token AVAX can be acquired directly via Avalanche Bridge or Stargate; for this path only ~$0.22 is needed and the expected profit is negative before any bridge.
- See `evidence/bridge_routes.md`.

## 3. Private mempool / front-running

Avalanche C-Chain has no canonical Flashbots Protect/MEV Blocker/Titan builder relay; txs are gossiped to validators and included by Snowman consensus. **Mitigation:** execute the whole sequence in one atomic contract-creation tx (as `broadcast/src/MidasAttack.sol` and as the observed exploit did), submit directly to a trusted/direct Avalanche RPC (`https://api.avax.network/ext/bc/C/rpc` or own node). bloXroute BDN private-tx relay is a third-party option if subscribed (availability on C-Chain UNVERIFIED). A copycat could copy constructor calldata only if it sees the pending tx; because the exploit is permissionless, state-based and currently negative-value, there is no profitable stealing value. No public-mempool sandwich risk of consequence at $0 exit value.

## 4. Flashloan feasibility

- **1. Atomic flashloan of required asset (CROWN):** `flashloan_feasible=false` because unnecessary for principal and uneconomic overall, not because no lender math. Verified on-chain: Aave V3 Avalanche Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` exists (code size 2,400); `getReserveData(WAVAX)` has aToken `0x6d80113e533a2c0fe82eabd35f1875dcea89ea97`; `getReserveData(CROWN)` has **aToken=0/zero config → CROWN not listed** (`evidence/aave_check.json`). Trader Joe CROWN/MIM pair `0x089a...` holds **39,593.953772795 CROWN** and CROWN/WAVAX pair holds 4,502.931458405 CROWN; UniswapV2 flash-swap fee 0.3%. Exact fee: borrowing 1 CROWN costs 0.003 CROWN (~$6.63e-9); but the actual needed stake is dust — 0.0001 WAVAX ($0.00056) bought 251.147436164 CROWN in fork; 0.000001 CROWN (~$2.2e-9) is enough to create non-dust sCROWN share. Repayment can be in CROWN after unstake, but E3.stake triggers rebase first and only returns CROWN after extra rebase(s); gas 1.98M+ exceeds $0.099 exit. Determination: **unnecessary (capital dust)** and cannot create positive net.
- **2. Acquisition-only flashloan:** seed needed 0.0001 WAVAX = $0.00056; 0.3% pair fee $1.7e-6 or Aave 0.05% on WAVAX ~$2.8e-7. Exit total $0.0991 vs minimum gas $0.184 (observed exploit gas 1,636,221 × 20 gwei × $5.62295) or $0.223 (fork 2-rebase test). Even free principal cannot repay/earn: **impossible economically**.
- **3. LP/receipt/PT token flashloan:** E2 sCROWN is a rebasing receipt token; no verified flash/lending source (E3 holds 2.013350098187258870e18 raw of totalSupply, not borrowable). CROWN/MIM LP totalSupply 3,447,738,993,714,330 raw, no LP lender. **Not applicable/unavailable.**
- **4. Flashloan + collateralized loop:** Aave V3 has no CROWN reserve; no verified lending market accepts CROWN or sCROWN. **Impossible (no lender/market).**
- **5. Cross-chain / non-atomic variant:** single-chain Avalanche; splitting adds gas and front-run risk; bridge fixed fees exceed $0.099 exit. **Not helpful/non-atomic only.**
- **6. Final determination:** **unnecessary for principal (capital dust) and economically impossible** at current state (exit $0.0991 < min gas $0.184); `flashloan_feasible=false`, provider string "unnecessary — capital dust; no CROWN Aave reserve; pair flash swap exists 0.3% but fee/gas cannot overcome exit", fee $0.

## 5. Minimum capital and loopability

- All-in minimum to attempt: seed **0.0001 WAVAX = $0.00056** (fork bought 251.147436164 CROWN) + gas ~0.0396352 AVAX ($0.22287 at 2 rebases, 20 gwei) = **~$0.224**; observed minimal historical exploit gas $0.184. Fits $500 trivially, but **no profitable path exists** because exit liquidity $0.0991 < gas.
- Loopability: **not loopable profitably** (`loopable=false`, `loops=0`). Each `rebase()` increases CROWN totalSupply by 0.6% (rate 6000 / 1e6), compounds until T2 excessReserves cap ~1.006B CROWN, but every unit must be sold into the same two pools whose combined value is $0.0991; marginal realized value falls while gas rises ~100k-gas per rebase. Stop condition: zero marginal USD exceeds gas; at 2 rebases already negative. Binding constraint: exit liquidity + gas, not mint cap.

## 6. Maximum profit and siblings

- Max realizable net now = **$0** (theoretical gross pool value **$0.0991** = 6.635415356927275205 MIM × $0.0131954 = $0.087557 + 0.0020459864531981 WAVAX × $5.62295 = $0.011504; to extract it you must sell CROWN subject to 30% fee and pay gas ≥$0.184). Optimizing rebase count cannot beat this cap: 2/5/20-rebase fork tests realize pre-gas $0.00059/$0.00173/$0.00727, all below gas; even a hypothetical zero-gas drain caps at $0.0991 << $5. Dossier's historical $0.592 was at block 104,382,153 before pool drain; current pool value fell ~90%.
- Sibling table (`evidence/siblings.json`): E1/S2B/DB clone (E1 `0xbc06...` holds 25,774.270448520 CROWN, S2B circulating 13,790.659214860 sCROWN, DB rate 5000, nextEpochTime 1,642,017,600) is a live same-class path but shares the same $0.0991 exit and requires out-staking existing sCROWN → $0 net; main staking/Distributor `0x9619...`/`0x309c...` also same CROWN exit; AutoLiquify `0x6bf1...` holds 369,121.824154887 CROWN + 1 wei MIM (unauthenticated `refreshApprove` only 1 wei allowances) → $0; migration vault/traders holding CROWN have no verified public drain/exchange → excluded; T2 holds 0 WAVAX/MIM/USDC. Cross-chain: MidasDAO verified only on Avalanche (62 deployments from `0x3e3f2264...`). Duplicate check: only EX-426 mentions MidasDAO in `pocs/INDEX.csv`; no prior EX report overlap.

## 7. Timing, locks and maturity

- Gate: no gate remains to "wait" for: the profitable event (pool with ~60 MIM + 55,948 CROWN extraction) already happened at block 104,382,153 on 2026-12-29. Current state is post-exploit; residual 14,769.08 CROWN is already committed to the existing 1-wei sCROWN dust holder on the next rebase (`E3.stake` triggers rebase first; E2 index jumps 402,670,019,637 → 5,947,066,598,880,810,416,081,371 in fork), so a new attacker cannot capture it without first owning circulating sCROWN before the rebase. New attacker can capture newly minted DC rewards only after staking, but exit value < gas.
- Locks: none for the atomic attack (single tx; `unstake` no penalty observed in fork), maturity 0 days. No permissionless way to manufacture a larger exit; CROWN mint is unbounded against reserves but exit liquidity is the binding cap. Calendar: T0 buy/stake/rebase/unstake/sell in one tx; liquidity already gone → no GO date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Market/exit liquidity: only $0.0991 total, 30% sell fee, price impact | H | H | Size optimized; capped at pool value; do not execute | H — decisive |
| Economics: gas $0.184-$0.223 > gross exit $0.0991 | H | H | Fork tests quantify negative net; no broadcast | H — decisive |
| Smart contract/unexpected state (E3 rebase already distributed residual) | H | M | Fresh fork reproduced exact state; preflight asserts E2 circulating=1, epoch values | L |
| State mutation/competition (someone else calls rebase/distribute before you) | H | L | Any state change only reduces already-negative opportunity; no victim dependency | L |
| MEV/front-running/copycat on public Avalanche mempool | L | L | Single atomic deployment tx; trusted RPC; no positive value to steal | L |
| Execution (gas spike, RPC failure, nonce) | M | M | Direct RPC, gas <$0.50; single tx reverts cleanly | L |
| Bridge/repatriation (Avalanche Bridge/Stargate) | M | H | Not needed; profit $0; fixed fee > exit; live quote UNVERIFIED | H for any attempted bridge |
| Token behavior (fee-on-transfer 30%, swapEnabled=false) | H | M | Exact sell math in fork; fee already included | M |
| Admin/counterparty (owner setFee/pause, T2 manager) | L | M | Permissionless path, but owner could change; irrelevant while negative | L |
| Regulatory/legal | L | L | Self-custody, no KYC | L |

Worst-case loss: **0** if you do not broadcast; if you do broadcast, 0.0001 AVAX seed ($0.00056) + gas 0.0396 AVAX ($0.223) ≈ **$0.224** lost, with no meaningful upside. Locked exposure: none beyond the single tx.

## 9. Execution package

- `broadcast/src/MidasAttack.sol`: single-tx contract constructor (wrap seed WAVAX -> MIM -> CROWN; E3 stake; N rebases; claim; unstake; sell CROWN->MIM->WAVAX; unwrap and send AVAX to deployer).
- `broadcast/script/MidasAttack.s.sol`: Foundry script deploying `MidasAttack` with env `CONFIRM_BROADCAST=1`, `PRIVATE_KEY` (`vm.envUint`, never printed), `N_REBASE` default 2, `SEED_WEI` default 1e14; aborts on chain !=43114, wrong decimals, E2.circulatingSupply !=1, excessReserves <=1e18, epoch not overdue, epoch length !=28800, DC nextEpochTime > now, N_REBASE outside 1..20.
- `broadcast/test/MidasPreflight.t.sol`: read-only fork preflight at block 104491238 using env `RPC_URL`; asserts all pinned state, reproduces 2-rebase sequence (pre-gas net +$0.00059, demonstrating negative after gas).
- `broadcast/run.sh` (dry-run default runs fork preflight; broadcast requires `CONFIRM_BROADCAST=1` + `PRIVATE_KEY` + fresh block <300s), `broadcast/submit.sh` (broadcast-only, aborts unless confirmed), `broadcast/unsigned_tx.json` (unsigned contract creation calldata with creation bytecode + nRebase=2, value 0.0001 AVAX, placeholder sender), `broadcast/README.md`, `broadcast/foundry.toml` (via_ir=true).
- Commands: dry-run `RPC_URL=https://api.avax.network/ext/bc/C/rpc ./run.sh`; broadcast (NOT recommended) `RPC_URL=... PRIVATE_KEY=<env> CONFIRM_BROADCAST=1 N_REBASE=2 ./run.sh`. Private-mempool: none canonical; direct RPC + single atomic creation tx; bloXroute option UNVERIFIED.
- Explorer: `https://snowtrace.io/address/0xe752ed6e6e7aab8df272804c6edc242056dfb5e1`; exploit tx `https://snowtrace.io/tx/0xd602574dfc8dec841fa68f97b341d38a1a0ed7f90abd265083422878bd865c8f`. Rollback: single revert-safe tx; if it lands, proceeds returned; no residual position; worst loss $0.224.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**. Decisive verified blockers: (1) total observable CROWN exit liquidity is **$0.0991** while minimum real attack gas is **$0.184** (historical tx 1,636,221 gas at 20 gwei) to **$0.223** (fork 2-rebase test 1,981,760 gas); all fork attacks at 2/5/20 rebases are net negative after gas; (2) the positive dossier result was the already-executed block 104,382,153 exploit (`0xd602...`), whose sale drained CROWN/MIM to 6.635 MIM; (3) residual 14,769.08 CROWN goes to the pre-existing 1-wei sCROWN dust holder on next rebase, not a fresh attacker; (4) T2 holds no WAVAX/MIM/USDC to drain and minting unlimited CROWN does not create exit value. Max realizable now **$0** (gross pool cap $0.0991), expected net now **$0**, min capital to attempt ~$0.224. What would change the verdict: a new deep CROWN market/exit created for CROWN (none exists; all factory pairs scanned) or a separate drain of T2 reserve assets (T2 only holds CROWN V1; no unprivileged manage path). Residual caveat: dossier classified historical exploit as `executable_now`; historical arithmetic itself verified.

## 11. Evidence index

- `evidence/avax_snapshot.json` — fresh raw RPC state at block 104491238 (all token/rebase/treasury/DC/E1/DB/pairs/code hashes).
- `evidence/pairs_snapshot.json` — live DEX pair reserves/tokens (CROWN/MIM, CROWN/WAVAX, WAVAX/MIM, WAVAX/USDC, MIM/USDC, Pangolin checks).
- `evidence/pin_block_raw.json` — Avalanche block 104491238 header raw.
- `evidence/exploit_tx_receipt_fresh.json` — re-fetched historical exploit tx/receipt (status 0x1, 47 logs, gas 1,636,221).
- `evidence/fork_tests.log` — fresh forge fork log (state + 2/5/20-rebase attacks all PASS with exact outputs).
- `evidence/broadcast_dryrun.log` — guarded broadcast package preflight run output.
- `evidence/aave_check.json` — Aave V3 Avalanche reserve data check (WAVAX listed aToken; CROWN unlisted).
- `evidence/economics_calc.json` — exact USD prices, exit liquidity, gas/net arithmetic, historical vs current.
- `evidence/flashloan_hypotheses.json` — all 5 flashloan hypotheses with exact fee/repayment math.
- `evidence/bridge_routes.md` — ETH↔Avalanche routes and UNVERIFIED quote status.
- `evidence/dossier_reconciliation.md` — dossier-vs-live table including current-executability error.
- `evidence/siblings.json` — E1/S2B/DB, main, AutoLiquify, vault and cross-chain siblings.
- `evidence/negative_controls.txt` — residual dust capture and other negative controls.
- `evidence/duplicate_overlap_check.md` — overlap check against INDEX/reports.
- UNVERIFIED: live Relay/Li.Fi bridge quote (Relay requires API key, Li.Fi rate-limited); bloXroute private relay availability on C-Chain. Neither affects verdict: profit is $0 before bridge.
