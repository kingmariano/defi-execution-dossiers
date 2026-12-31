# EX-182 — Cronos Bet — Cronos

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:05:43Z / block `113835014` (hash `0xfbb0d11a7caba824fe45ba1d33791bb386ec290eb25bb885e89a9d96ce6eeda8`, timestamp `1798142743`)
**Dossier:** `extractables/executable_now/EX-182-cronos-bet-legacy-pool-gas-rng.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy Cronos Bet GamePool `0x1C5759...` holds **112.105 CRO** and its only registered game `0xFde47E...` hashes `block.timestamp`, `block.difficulty`, `block.number`, caller-controlled gasleft and player/amount into its outcome, with no `tx.origin`/EOA guard in either the game or legacy pool. A helper/flash-swap contract can revert losing sub-calls, retry gas values, and win repeatedly. At the fresh pin the whole pool was drained in one fork transaction to **0.942973 CRO residual**: gross pool loss **111.162027 CRO ($3.648)**, flash repayment fee **0.003009 CRO**, measured gas **42,771,600** (plus 2 tx bases = 42,813,600) at 378.75 gwei = **16.215651 CRO ($0.532)**, net **94.943367 CRO = $3.116**. Even with **zero gas**, gross is **$3.648 < $5**; the finding is real but **NO-GO**. Paused sibling `0x9Cf9...` (60.448 CRO) is owner-unpause-only and the new pool `0xdF697...` (54.361 CRO) is payout-gated (`minPoolBalance=18,000 CRO`), so neither changes the verdict.

## 1. Dossier re-derivation against live state

- **Chain / contracts:** Cronos mainnet chain id **25**. P1 proxy `0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b` (170-byte ERC-1967 proxy, impl slot `0x99dd52B2110FC799886C4273ffcC4bA8A7380629`); game `0xFde47E023BfB76C2cdE4e732Cab4466743C86b5e`.
- **Fresh live read (pin 113835014):** P1 `getPoolBalance()=112105000000000000000`, `paused()=false`, `gameCounter()=33`, `totalWagered()=20.4 CRO`, `totalPaidOut()=15.795 CRO`, `totalGamesPlayed()=24`, `getRegisteredGames()=[0xFde47E...]`. `getGameConfig()` = `(minBet 0.01 CRO, maxBet 1 CRO, houseEdge 500, enabled 1)`; `winRate()=5000`; `payoutMultiplier()=19500`; `getGameName()="StandardFixed"`, `getGameType()="fixed"`. Live raw responses: `evidence/raw_rpc_cronos_pin_113835014.json`.
- **Deployed code unchanged:** code sizes and SHA-256 identical at fresh pin and dossier pin 113698423 (`same_pin=true` for every listed contract): P1 proxy 170 B, P1 impl 14,405 B, game 8,114 B, P2 proxy 170 B, P2 impl 19,383 B, new pool 24,539 B. Game bytecode `0x...` contains the RNG hash at `0x164c`–`0x1656`: `TIMESTAMP, DIFFICULTY, NUMBER, DUP7, DUP7, DUP7, ADDRESS, GAS, ... KECCAK256`; there are **0** `ORIGIN` opcodes in both game and P1 implementation (`evidence/bytecode_rng_evidence.json`). `playGame(address,uint256,bytes)` selector `0x89ad2757` is present and callable; no `tx.origin` gate.
- **Exact bug path:** `playGame` outcome is a function of block fields + `gasleft()` + player/amount; the pool calls the game synchronously and pays `payout` to `msg.sender` in the same tx. A helper calls P1 with a chosen gas cap inside `try this.tryPlay{value:amount}(g,amount)`; a loss reverts the inner call and unwinds the wager, then the helper scans `g=120000..500000` step 2000. On a win the pool pays `min(1.95*x, 10%*(B+x))`; for `B>=18.5 CRO` a 1 CRO bet pays 1.95 CRO; below that, `x≈B/18.5` keeps the full 1.95x payout until the `minPoolBalance=1 CRO` check binds. Measured thresholds: B=18 CRO/x=1 -> payout capped at 1.90 (pool after 17.10); B=19/x=1 -> full 1.95 (pool after 18.05); B=1/x=0.06 -> capped at 0.106 (pool after 0.954). `evidence/fork_payout_cap_threshold_tests.log`.
- **Fresh fork proof:** `test_gas_matrix` (29 gas values at fixed block/player/amount: 17 wins, 12 losses); `test_gas_dependency` matrix; `test_flashswap_atomic_one_win` (VVS flash swap + one play, repaid 1.003009027081243732 CRO, profit 0.946990972918756268 CRO before gas); `test_p2_paused_blocks` (call reverts); `test_new_pool_no_payout` (10 CRO bet, `payout=0`, pool balance +10 CRO). Full drain in the package dry-run: 155 wins / 407 attempts, pool 112.105 -> 0.942973 CRO (`evidence/fork_package_dryrun.log`).
- **Dossier vs live difference table**

| Item | Dossier claim (pin 113698423) | Fresh live observation (pin 113835014) | Difference / reconciliation |
|---|---|---|---|
| P1 CRO balance | 112.105 CRO | 112.105 CRO | unchanged (`0x613c4f78ad12a8000`) |
| P1 paused / game enabled / winRate / payout | false / 1 / 5000 / 19500 | identical | unchanged |
| Registered games | only 0xFde47E... | `getRegisteredGames().length=1`, game0=0xFde47E... | unchanged |
| Code sizes/hash of P1, impl, game, P2, new pool | as dossier | identical sizes/SHA-256 at both pins | unchanged |
| Max drain amount | "essentially entire 112.105 CRO" / >90 CRO net | full fork drain leaves **0.942973 CRO**; gross pool loss **111.162027 CRO** | dossier omitted residual and did not run below 18.5 CRO; max gross $3.648 at live CRO $0.032817 |
| Profit after gas | not computed; used ≈$3.62 gross at CRO $0.03234 | gross $3.648; gas 16.216 CRO=$0.532; **net 94.943367 CRO=$3.116** | dossier omitted gas and used stale price; still <$5 even at zero gas |
| Payout cap | 1.95x payout; caps at 10% pool balance | confirmed cap `min(1.95x, 10%*(B+x))`; cap binds below 18.5 CRO | dossier formula mostly right but missed cap payout amount at boundary |
| EOA single 250k-gas win | claimed first try | matrix has wins/losses by gas+block+player; helper retry is robust | chain randomness; not material to bug or verdict |
| Paused sibling P2 | 60.448305 CRO, paused | 60.448305 CRO, `paused()=true`; `unpause()` from attacker reverts (`0x118cdaa7...`) | unchanged; owner-only gate |
| New pool | 54.36 CRO, minPoolBalance 18,000, maxPayoutRatio 1000, no payout | `minPoolBalance=18000 CRO`, `maxPayoutRatio=1000`, 10 CRO test payout=0 | unchanged |
| Native/P2 CRO price | CRO ≈$0.03234 | CRO **$0.0328166** (DefiLlama, 2026-12-24T21:34Z) | +1.5%; gross still $3.65 < $5 |

- **Path still reachable / any upgrade or guard?** Yes. P1 is not paused; game enabled; no code change; P2 paused; new pool gate unchanged. P1 owner is EOA `0xB6F1dA...` (owner-only pause/upgrade/withdraw exists; no admin action used).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain:** Ethereum (ETH). Profit asset: native **CRO** on Cronos; gas asset: CRO.
- **ETH -> Cronos:** deBridge DLN does **not** support chain id 25 (API rejects `dstChainId=25`, `evidence/bridge_route_cronos.json`). LiFi `/v1/chains` lists Cronos id 25 (`cro`), but `/v1/quote` returned **HTTP 429 rate limit** during capture; exact fee/time is **UNVERIFIED**. Fallback: official Crypto.com Cronos bridge or Crypto.com App/Exchange (KYC) buy/withdraw native CRO to a Cronos EVM address, or LiFi aggregator once rate limit clears. Because the exploit can be funded by a **16.2 CRO gas float ($0.53)**, any fixed bridge/CEX fee on this small amount is a large fraction of gross; no route can make gross $3.65 exceed $5.
- **Cronos -> ETH:** on-chain exit is liquid: VVS WCRO/USDC pair `0xe61Db569E231B3f5530168Aa2C9D50246525b6d6` has reserves **67,978,087.42 WCRO / 2,227,220.47 USDC**; router quote for 112 CRO gave `3.662626 USDC` (`evidence/siblings_and_role_checks_live.json`), so 111.16 CRO exits to ~$3.64 with negligible slippage. Repatriate USDC/CRO via LiFi/Crypto.com bridge or Crypto.com App/Exchange withdrawal to ETH/USDT; live quote is **UNVERIFIED** (LiFi 429), fallback CEX has KYC/counterparty risk. Even at zero bridge fee net stays $3.12 < $5.
- **Gas-token acquisition:** acquired together with the small funding amount via the same bridge/CEX route; the VVS flash swap supplies the 1 CRO wager, so only gas CRO is needed. Fallbacks: CEX withdrawal of CRO to Cronos address; another bridge aggregator.

## 3. Private mempool / front-running

- **Cronos EVM:** CometBFT/EVM public mempool; no documented Flashbots/MEV-Blocker-style private relay found. There is no safe public-bundle builder; submit the **single atomic transaction** directly to a validator/RPC (`RPC_URL=https://evm.cronos.org` or `https://cronos.drpc.org`). The full drain is **42.8M gas** measured (155 wins/407 attempts), below the live block gas limit **60,000,000**. `gasLimit` and baseFee 375 gwei (`evidence/raw_rpc_cronos_pin_113835014.json`).
- **Copycat analysis:** the game outcome binds `msg.sender`/player and `gasleft()`, and payout goes to the caller; a searcher seeing the helper tx cannot redirect the payout, but can copy the helper and drain the pool in a competing tx. A single-tx full drain leaves little time to front-run; worst case a copycat wins the race and you lose only gas (~$0.53). Use a fresh helper contract per attempt if racing. No private endpoint has been verified; label private ordering route **UNVERIFIED**.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — FEASIBLE, fork-tested.** Provider: **VVS Finance WCRO/VVS pair** `0xbf62c67eA509E86F07c8c69d0286C0636C50270b` (VVS is token0, WCRO token1). Live reserves: **162,934,808,683,566.813 VVS / 257,509,676.0836 WCRO**. Interface: `pair.swap(0, 1e18, borrower, data)` with callback `vvsCall(address,uint256,uint256,bytes)`. Asset WCRO unwraps to native CRO via `withdraw(1e18)`. Fee is 0.30% (UniswapV2-style invariant `1000/997`); required repayment for 1 CRO is **1.003009027081243732 CRO** (fee 0.003009027081243732 CRO = $0.0000987). Fork test `test_flashswap_atomic_one_win` PASS at block 113835014: borrow 1 CRO, scan gas, one 1 CRO play returns 1.95 CRO, repay 1.003009027081243732 CRO, remaining **0.946990972918756268 CRO** before gas. `evidence/fork_vvs_flashswap_test.log`.
2. **Acquisition-only flashloan:** same VVS pair can lend up to its WCRO reserve; acquisition of CRO is trivial (unwrap WCRO) and requires no DEX swap. Borrowing more than 1 CRO does not increase profit because the pool's wager cap is 1 CRO/play and the 1 CRO float is returned/reused inside the single tx.
3. **LP/receipt/PT token flashloan:** not applicable/not needed — no LP receipt or PT token is required; P1 pays native CRO directly, and VVS pair flash swap is sufficient and cheaper.
4. **Flashloan + collateralized loop:** not applicable — no collateral/borrow market is needed or beneficial; flash fee is a pure added cost.
5. **Cross-chain/non-atomic variant:** not needed (atomic, one block). Bridging CRO from ETH would add 1–2 bridge fees and L1 gas on a <$5 gross extraction; worse than a 1 CRO flash loan.
6. **Final determination:** **feasible** (VVS WCRO/VVS pair, WCRO/CRO, 1 CRO, 0.30% fee, repay 1.003009027081243732 CRO, net one win 0.946990972918756268 CRO before gas) **but unnecessary and unable to reach $5**. Own 1 CRO float is $0.0328 and is returned; the flash fee slightly lowers net. Flashloans do not change the underlying max gross 111.162 CRO = $3.648 < $5.

## 5. Minimum capital and loopability

- **All-in minimum capital:** Flashloan package requires only CRO for gas: 42,813,600 gas × 378.75 gwei = **16.215651 CRO = $0.532** (plus tiny deploy/sweep gas included). With own 1 CRO wager float instead of flash loan: +1 CRO returned => ~17.22 CRO = $0.565. Both trivially fit **$500** (no funding constraint).
- **Loopability:** yes, but **diminishing/bounded** and unprofitable after gas at current price: 1 CRO bet pays +0.95 CRO net when B>=18.5 CRO; at B<18.5 CRO the max positive wager is `x≈B/18.5` (payout 1.95x) until B<0.95 CRO, then one final wager just over `1-B` with capped payout leaves residual **~0.943 CRO**. In fork: 155 wins / 407 attempts extracted 111.162 CRO gross; gas 16.215651 CRO; net 94.943367 CRO = **$3.116**. Loop stop condition: `B<=0.95 CRO` or further win net <= gas (gas per scan ≈0.1–0.3 CRO, so late small wagers are gas-negative). Profit per 1 CRO win gross 0.95 CRO ($0.0312), minus gas average ~0.105 CRO ($0.0034) ≈ **0.845 CRO ($0.0277) net**; 155 loops end at pool residual. Total net $3.12.

## 6. Maximum profit and siblings

- **Optimized max at live state:** full pool drain with the last profitable wager -> gross 111.162027 CRO, profit before gas 111.159018 CRO, gas 16.215651 CRO, **max net 94.943367 CRO = $3.116**. Absolute upper bound with zero gas: **$3.648** (gross pool loss × CRO $0.0328166) — independent of retry gas/attempt count. Break-even CRO price for $5 gross = **$0.04498**; for $5 net = **$0.05269** (current $0.03282).
- **Sibling table**

| Target | Chain | Address | Balance / TVL | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| Legacy GamePool P1 (active) | Cronos | `0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b` | 112.105 CRO ($3.648) | gross 111.162 CRO; **net $3.116** | active, paused=false; fork-drained; `fork_package_dryrun.log` |
| Legacy GamePool P2 | Cronos | `0x9Cf9Bb2526e23783002bd5d774987268c2Ddc115` | 60.448305 CRO ($1.967) | 0 without owner unpause; owner-only | `paused()=true`; attacker `unpause()` reverts `0x118cdaa7`; `siblings_and_role_checks_live.json` |
| Current GamePool | Cronos | `0xdF697B906AE26a5dB263517c3d1CAf52d19bD8Ac` | 54.360529 CRO ($1.769) | 0 | `minPoolBalance=18,000 CRO`, `maxPayoutRatio=1000`; 10 CRO fork bet -> payout=0 |
| P2 games (3) | Cronos | `0x92d3...`, `0xba40...`, `0x8e79...` | 0 CRO custody | 0 | factory/lineage scan; P2 paused |
| Current games (4) | Cronos | `0xc3E8...`, `0xCd9b...`, `0x908d...`, `0x5070...` | 0 CRO custody | 0 | GamePool gameList read; only current pool holds CRO |
| Other deployer CREATEs | Cronos | 16 code contracts from deployer `0xB6F1...` nonce 0–152 | only P1/P2/new pool hold CRO | 0 | independent CREATE nonce scan (`siblings_deployer_create_scan.json`) |

- **What caps total:** gross pool balance and 10% payout cap/residual; at live CRO price even 100% of P1 is $3.65 < $5. Cross-chain price/volume of CRO is deep ($3.65M-$4.45M VVS pair) but cannot fix the gross shortfall.
- **Sibling/duplicate check:** `grep -rilE "cronos.?bet|0x1c5759da|0xfde47e02|0xdf697b90"` across `extractables/`, `execution-campaign/reports/`, `PACKAGE/`, `pocs/INDEX.csv` found only EX-182 itself (plus an unrelated Avalove dossier mention in a keyword search? no other Cronos Bet); no duplicate/overlap. Other Cronos reports (EX-54,126,148,160) are different protocols and different pools.

## 7. Timing, locks and maturity

- **Gate:** none; permissionless atomic call in the next Cronos block. No epoch/oracle/victim/keeper/role needed. Expected time 0 days; maturity_days=0.
- **Best window:** any block; gas baseFee 375 gwei (priority ~3.75 => 378.75 gwei); no known scheduled upgrade/pause event. P1 owner EOA could pause/upgrade at any time (risk).
- **Calendar:** T0 = now (2026-12-24T20:05Z) → approve/fund EOA with gas CRO → call `CronosBetDrainer.drain()` (one tx ~42.8M gas) → `sweep()` (one tx) → sell CRO to USDC on VVS → bridge/CEX to ETH. All within ~minutes if bridge/CEX available.
- **Can gate be manufactured?** No gate; already open now.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: P1 paused/upgraded/owner withdraws before tx; game guard/change | L | H | Preflight code size/hash, paused, game config; atomic single tx; owner is EOA | H if owner acts first (NO-GO anyway) |
| Market: CRO price falls; DEX/bridge quote moves | M | L | Current max $3.12 < $5; tiny size; immediate exit via deep VVS WCRO/USDC pair | Price move cannot create $5 at <$0.0527 CRO needed; price collapse reduces net |
| Execution: gas spike/attempt count variation; RPC failure; nonce stuck | M | M | Gas measured 42.8M @378.75gwei=$0.53; keep 2x CRO gas buffer; simulate dry-run first; single RPC fallback (evm.cronos.org/cronos.drpc.org) | If gas >~1100 gwei net negative; gas is 15% of gross at current |
| MEV/front-run: copycat drains pool or sandwiches exit | M | H | Single atomic 42.8M-gas tx; direct validator RPC; no private relay verified | Copycat race could capture pool; worst case lose gas (~$0.53) |
| Bridge: LiFi/Crypto.com route unavailable, delay, wrapped-asset, CEX counterparty | M | M | Live VVS exit verified; CEX fallback (Crypto.com) with KYC; amount only ~$3.12 | Bridge fee/quote UNVERIFIED; any fee only worsens NO-GO |
| Regulatory/legal: gambling/Ponzi participation, CEX KYC/sanctions | M | H | Self-custody contract call; no KYC on Cronos; legal review before any CEX path | Jurisdiction dependent; NO-GO avoids action |
| Counterparty/admin: P1 owner EOA `0xB6F1...` can pause/upgrade/withdraw; new pool owner controls gates | M | H | Owner role checked live; no admin path used; atomic | Owner can stop or drain first |
| Token behavior: native CRO no transfer restrictions; WCRO standard; VVS pair fee-on-transfer none | L | L | Verified WCRO code/selectors; fork-tested unwrap and repay | Minimal; native chain asset |

- **Worst-case loss:** gas only ≈ **16.22 CRO = $0.53** for the flashloan package (all reverts unwind the VVS swap; nothing locked). With own capital worst case ~1 CRO float tied only if tx succeeds; on failure revert returns it. No long lock.

## 9. Execution package

- **Files:** `broadcast/src/CronosBetDrainer.sol` (atomic VVS flash-swap drainer, gas scan, payout cap-aware loop, repay, sweep); `broadcast/script/CronosBetDrain.s.sol` (preflight + deploy + drain + sweep); `broadcast/test/DryRun.t.sol` (fork simulation at pin 113835014); `broadcast/run.sh` (default dry-run); `broadcast/submit.sh` (guarded broadcast wrapper); `broadcast/unsigned_tx.json` (unsigned deployment bytecode + call intents); `broadcast/README.md`; `foundry.toml`; vendored `lib/forge-std/`.
- **Dry-run command:** `cd broadcast && RPC_URL=https://evm.cronos.org ./run.sh dry-run` (or `FORK_BLOCK` env; default fork block 113835014). It prints pool before/after, wins/attempts, profit before gas, measured gas and net after 378.75 gwei gas, then sweeps on the **local fork only**. No key/no broadcast.
- **Broadcast commands (only after accepting NO-GO is not an economics GO):** `export RPC_URL=https://evm.cronos.org; export PRIVATE_KEY=<env-only>; CONFIRM_BROADCAST=YES_EX182_CRONOS ./submit.sh`. Script preflights chain id 25, code sizes, game config, pool balance >100 CRO, owner gas; sends deploy + `drain()` + `sweep()`. Keys are read from env; no key/secret in files.
- **Expected output:** deploy drainer; `drain()` consumes ~42.77M gas and leaves pool 0.942973454379960687 CRO, drainer profit 111.159017518538795581 CRO (after repay); `sweep()` transfers to owner; net after gas 94.943367 CRO (~$3.12). Explorer: `https://explorer.cronos.com/address/0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b`, tx links `https://explorer.cronos.com/tx/<hash>`.
- **Abort conditions:** chain id mismatch, pool paused, pool balance <=1 CRO, game config/bytes changed, VVS pair reserve insufficient, no winning gas in scan, repayment insufficient; all revert atomically. `sweep()` can be retried by owner if it fails after a successful drain.
- **Private-mempool route:** no verified Cronos private relay; use direct validator RPC and single atomic tx (see §3). **Rollback/exit plan:** if `drain()` reverts, no state change; do not retry blindly; if `drain()` lands and `sweep()` fails, call `sweep()` again; exit CRO via VVS WCRO/USDC then bridge/CEX to ETH (route in §2).

## 10. Verdict and reasoning

**NO-GO.** The bug is live, permissionless, atomic and flashloan-fundable, and the fork proves full extraction of the legacy pool. But the maximum extractable gross is **111.162 CRO = $3.648** at the live CRO price and max net after flash fee and gas is **$3.116**; even a **zero-gas, zero-bridge-fee** execution cannot reach the $5 floor (gross $3.65, required CRO price $0.04498 for gross $5 / $0.05269 for net $5 vs live $0.03282). Paused sibling P2 is owner-only and the new pool's 18,000 CRO min-pool balance blocks payout. What would change the verdict: CRO price >= **$0.0527** (net $5) with unchanged pool/state/gas, owner unpausing P2 *and* CRO >= ~$0.040 on the combined pools (still owner-gated), or another live GamePool with materially more CRO and same unguarded RNG. Residual caveat: bridge quotes for Cronos are UNVERIFIED (LiFi 429; deBridge unsupported), which can only reduce the already sub-$5 result.

## 11. Evidence index

- `evidence/raw_rpc_cronos_pin_113835014.json` — raw RPC reads at fresh pin (block header/hash/timestamp, balances, code, EIP-1967 slots, pool/game calls, storage slots 0–15, chain id, gas price).
- `evidence/bytecode_rng_evidence.json` — code hashes/sizes, opcode counts (`GAS`, `TIMESTAMP`, `DIFFICULTY`, `NUMBER`, `ORIGIN`), exact RNG sequence at `0x164c`–`0x1656`, selectors, game config.
- `evidence/fork_fresh_state_tests.log` — fresh fork state snapshot, gas matrix (17/29 wins), one-win retry, new-pool no-payout, P2 paused.
- `evidence/fork_retry_and_cap_tests.log` — 10 timestamp samples (attempts/gas), low-balance cap behavior.
- `evidence/fork_payout_cap_threshold_tests.log` — payout cap thresholds at B=1/18/19/0.95/0.96/0.98 CRO.
- `evidence/fork_vvs_flashswap_test.log` — VVS WCRO/VVS atomic flash swap with 1 CRO borrow, exact repayment 1.003009027081243732 CRO, profit 0.946990972918756268 CRO before gas.
- `evidence/fork_full_drain_earlier_helper.log` — earlier separate helper full drain at same pin: 155 wins/187 attempts, 28,473,324 gas (retry-count variation; net $3.27 at older price).
- `evidence/fork_package_dryrun.log` — package `run.sh dry-run`: 155 wins/407 attempts, pool after 0.942973454379960687 CRO, gas 42,771,600, gas cost 16.215651 CRO, net 94.943366518538795581 CRO before price conversion.
- `evidence/calculations_cronos.json` — arithmetic, prices, upper bounds, thresholds, flash-loan fee, min capital.
- `evidence/siblings_and_role_checks_live.json` — live VVS WCRO/USDC reserves/quote, P2 unpause revert, old/new game balances.
- `evidence/siblings_deployer_create_scan.json` — independent CREATE nonce scan of deployer `0xB6F1...` (16 code contracts, only P1/P2/new pool hold CRO).
- `evidence/bridge_route_cronos.json` — deBridge unsupported error, LiFi chain support and 429 rate-limit note, VVS exit reserves/quote, CEX fallback; **UNVERIFIED:** live Cronos bridge fee/time/contract (blocker: LiFi API HTTP 429; deBridge chain 25 unsupported; no private Cronos relay found).
- `evidence/prices_live.json` — DefiLlama prices used (CRO $0.0328166, BNB, ETH, BUSD, CAKE, USDT, USDC) captured 2026-12-24T21:34:15Z.
