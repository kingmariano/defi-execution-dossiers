# EX-270 — Nordstern.Finance — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:53:23Z (canonical state pin 26740262; fork test pin 26740453 at 2026-12-30T03:31:47Z)
**Dossier:** `extractables/executable_now/EX-270-nordstern-revenuecollector-incoming-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`RevenueCollector` (`0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02`) still exposes unauthenticated
selector `0x48d9eb36(token, amount, destination, unwrap)` which sweeps `balanceOf(this) - balances[token]`
to an arbitrary `destination`. The bug is real and still live (code 2,650 B, sha256 `0x90e583db…8ebdc8e4`,
owner unchanged, no pause/proxy), and fresh fork tests at 26740453 sweep STRCx and iDoge successfully.
But economics are dust: a full scan of all 2,706 tokens ever sent to the collector at fresh pin 26740262
finds 34 tokens with `diff > 0`, priced Ethereum marks total **$0.1823** (largest STRCx 0.001298 STRCx,
mark $0.128). STRCx's only liquid venue (Uniswap V2 STRCx/USDC pair with just $0.101 USDC reserve) quotes
1298072091814627 raw → **57,133 raw USDC = $0.057133**. Three tx (sweep+approve+swap) cost 381,944 gas
≈ **$0.0237** at sampled 40,287,658 wei/gas and ETH $1,539.34, leaving **$0.0334 max net** — 150× below
the $5 floor. iDoge 92,095.9 has no V2/V3 pair and no observable liquid exit (scored $0). The historical
$2.30 exploit at block 26659371 was one-off; no recurring incoming stream exists. **NO-GO — `no_go`.**

## 1. Dossier re-derivation against live state

- **Chain/addresses:** Ethereum mainnet chain id 1; collector `0x28BF6006d87De7F44445905Aa4f5CB8C0D8cbA02`;
  owner `0x2Bfd1fc5e25a8F55C2E849492ad7966EA8A0dd9E`; direct deployed contract (no proxy, no pause).
- **Code:** 2,650 bytes; sha256 `90e583dba1e498cbae7ecb533c07034e20ecfd74c15b5fd0f1898e0a8ebdc8e4`
  (matches dossier's code hash); keccak `0x0e77d4afcba709196595088b9bea7a8e1beaba70fad1d10bb2412ffd97db73c2`.
- **Bug path still present:** decompiled code / fork tests show selector `0x48d9eb36` has no caller/owner/role
  check; computes `incoming = token.balanceOf(this) - balances[token]`; if `amount <= incoming` sets
  `balances[token] = actual - amount` and calls `token.transfer(destination, amount)`; if `incoming == 0`
  reverts `"No incoming tokens"`. Owner-only `withdraw` (`0x69328dec`) and `withdrawBatch` (`0xca8a325d`)
  remain gated (`test_owner_withdraw_reverts_for_attacker` PASS).
- **Pinned state (raw calls in `evidence/raw_rpc_reads.json`):** canonical pin **26740262**, hash
  `0x082e327b8652517ad57cddaa5da54ef6fe4ab5f8860ee3feb6016e89ecfd0c27`, timestamp `1798599203`
  = 2026-12-30T02:53:23Z. Fork execution pin **26740453**, hash
  `0xe2a0e580258a1f5c4acdb3bfb6e3d4c78c7ca201cbb0f594f0616a87529b3455`, timestamp `1798601507`
  = 2026-12-30T03:31:47Z (needed because the public RPC serves only the last 128 blocks' state;
  key balances identical at both pins within ±1 raw share rounding).
- **Live full inventory:** 421,026 incoming Transfer logs enumerated for the collector lifetime
  (collection block 25163795 → 26739901); 2,706 unique tokens ever sent; at pin 26740262 only 34 tokens
  have `actual > tracked`; 2,408 tokens have nonzero balances but 2,374 of them have `diff = 0`
  (tracked principal preserved).

### Difference table (dossier vs live)

| Item | Dossier said (pin 26724377) | Live observation (pin 26740262 / fork 26740453) | Difference / significance |
|---|---|---|---|
| Code/size/owner | 2,650 B / sha256 `0x90e5…`; owner `0x2Bfd…` | same 2,650 B, sha256 `0x90e5…`, owner same | unchanged |
| STRCx unaccounted | raw `1258814726430349` = 0.0012588 STRCx, Llama mark **$0.125** | raw `1298072091814627` = 0.0012981 STRCx, Llama mark $0.12816; V2 exit quote only **$0.057133** | +3.1% raw accrual; dossier used oracle mark, ignoring $0.101 USDC pool depth (exit is ~54% below mark) |
| iDoge unaccounted | raw `92095911611314525965860`; dossier note "~$1.27 mark not fully realizable" | exact same raw; no Uniswap V2/Sushi/V3 pair for iDoge/WETH,USDC,USDT; only v4 PoolManager interactions; no observable sell quote | dossier mark not realizable; scored **$0** exit value |
| Priced Ethereum surplus | Total **$0.175157** (13 priced tokens) | Full 34-token diff scan priced mark **$0.182312**; largest liquid STRCx exit $0.0571; others $0.0129 max | live ~$0.182 marks but realizable liquid total ≈$0.106 gross, net ~$0.033 |
| Base sibling | **$0.103324** (13 priced tokens) | Top-8 live mark **$0.247044** (VVV diff grew 14× to 0.003694 VVV = $0.134; REPPO 1.985 = $0.0324); collector `0xAe05…` zero | dossier understated Base marks; still dust; remaining 5 priced tokens UNVERIFIED |
| Live exploit | tx `0x4cde…` block 26659371 swept 18,701.9704932 BASE, net ~$2.30 | Raw tx/receipt confirmed status 1, gasUsed 69,642, effectiveGasPrice 0x10818584; historical only | one-off; not repeatable at current state |
| Recurring stream | "recurring revenue stream structurally exposed" | Only 25 incoming Transfer logs from block 26234617 (Oct 20) to Dec 30; last real-value inflow WETH 0.022524 at block 26643741 (Dec 16) now tracked (diff 0); current `next` none | no observable repeatable unclaimed fee stream |
| Multi-chain siblings | Selector live on 9+ chains, 55 docs chains partial | Code + selector verified live on Ethereum, Base (2 instances), Arbitrum, Optimism, Polygon, BSC, Avalanche, HyperEVM; Robinhood not RPC-verified | confirmed 8 chains; code hashes differ on some variants (metadata), selector present |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none required — the target is **Ethereum mainnet (chain id 1)**, the treasury
  chain itself. Gas is native ETH; no bridge/funding route needed. Minimum operating capital is gas only.
- **Target chain → ETH treasury:** same chain. The only marginally liquid swept asset is STRCx:
  sweep to attacker EOA → Uniswap V2 router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`
  `swapExactTokensForTokens` STRCx→USDC via pair `0x797Ceb66A09f7EF182859A7714d2bb4259e6C5e8`
  (token0 STRCx, token1 USDC; reserves 999,027,815,430,786 STRCx / 101,238 USDC; `getAmountsOut`
  1,298,072,091,814,627 → **57,133 raw USDC**). Keep canonical USDC on Ethereum or optionally swap
  USDC→WETH via V2 (~$0.01 extra gas). No bridge fee, no slippage beyond the quote (exact on fork).
- **Failure modes/fallback:** STRCx transfer is share-based/rebasing (canonical xStock); fork shows
  1 raw rounding loss to sender and collector residual +1 raw; if pair is already drained or quote
  changes, abort. Fallback for other tokens: Aave redeem for aEthWETH/aEthUSDC, Uniswap V2/Sushi pairs
  for QNT/KISHU/eETH/A7A5; each has value <$0.013 and exit gas ~$0.025–$0.038, so net-negative.
- **Net repatriated value:** STRCx sweep+approve+swap 381,944 gas × 40,287,658 wei/gas =
  0.0000153876 ETH × $1,539.34 = **$0.02369**; gross $0.057133 → **net $0.03345 USDC on Ethereum**;
  if forced to WETH ~$0.0215. No bridge/discount issue since same chain.

## 3. Private mempool / front-running

- **Ethereum mainnet private route:** **Flashbots Protect** `REDACTED` (no auth,
  private until inclusion) or **MEV Blocker** `https://rpc.mevblocker.io`; bloXroute/Merkle/Titan via
  paid account if desired. Exact submission:
  `PRIVATE_RPC_URL=REDACTED PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270 TOKEN=<token> ./submit.sh --send`
  (script sets `--rpc-url "$PRIVATE_RPC_URL" --broadcast`). Never submit to a public mempool.
- **Copycat analysis:** a searcher seeing a public sweep of STRCx could race the same `0x48d9eb36`
  call and take the ~$0.057 gross, causing our tx to revert (incoming becomes 0). Because the sweep
  is a single atomic call, no bundle is required; Flashbots Protect hides it before inclusion. Worst
  case loss is gas (~$0.008 for sweep), not principal. No approval/allowance/secret is exposed.

## 4. Flashloan feasibility

All five hypotheses tested with live lender reads (`evidence/flashloan_checks.json`):

1. **Atomic flashloan of required asset — unnecessary (capital is dust; required principal = $0).**
   The call sweeps tokens already sitting in the collector; there is no principal to borrow. Gas is
   native ETH and cannot be flashloaned. Live lenders exist but add fee for zero benefit: Aave V3 Pool
   `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` `FLASHLOAN_PREMIUM_TOTAL = 5 bps`; aUSDC contract holds
   **393,765.300101737 USDC** available; Balancer V2 Vault `0xBA12…F2C8` holds **243,534.775370 USDC**
   and **1,215.078624 WETH** at 0 fee; Uniswap V3 USDC/WETH pool `0x88e6…5640` has **8,963,992.840814
   USDC / 31,424.491640 WETH** and liquidity `1,355,320,222,783,110,287`. Even a 0-fee Balancer loan
   cannot pay native gas and adds receiver/gas overhead. Verdict: **unnecessary**.
2. **Acquisition-only flashloan — not applicable.** No token acquisition is needed; sweep requires
   zero working capital. STRCx exit only needs gas.
3. **LP/receipt/PT token flashloan — not applicable.** No LP, receipt, or PT token is required or
   helpful; the target is the collector's existing surplus balance.
4. **Flashloan + collateralized loop — not applicable.** No collateral, debt, oracle, or loop exists;
   principal is zero and profit does not scale with size (fixed surplus).
5. **Cross-chain / non-atomic variant — not applicable.** Already on Ethereum treasury chain; no
   bridge. Fixed inventory cannot be increased by borrowing.
- **Final determination:** **unnecessary** (capital is dust: minimum gas ~$0.024; under $500 by
  >20,000×); mathematically no flashloan improves the $0.033 net. `flashloan_feasible=false`,
  `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** principal $0 + gas 381,944 gas × 40,287,658 wei = 0.0000153876 ETH =
  **$0.02369** (sweep + approve + swap; if only sweep, ~128,888 gas ≈ $0.008). Fits $500 with
  ~21,000× headroom. No bridge, no flashloan fee, no token acquisition, no lock.
- **Loopability: NOT loopable (loops = 0).** Binding constraint: fixed current `diff` balances; after
  one sweep of a token, `balances[token]` equals remaining principal and `incoming = 0` (second sweep
  reverts `"No incoming tokens"`, negative control PASS). No scheduled/recurring inflow: only 25
  incoming logs since Oct 20, last real WETH inflow Dec 16 now tracked (diff 0); 411,001 of 421,026
  lifetime logs are May–Sep spam dust. Any future airdrop/fee is sporadic; observed rate is ~$0/day,
  so there is no cumulative path to $5 and no maturity date. Decay: 100% after one sweep; stop
  condition: `incoming < gas cost` (currently true for all tokens except marginally STRCx).

## 6. Maximum profit and siblings

- **Optimized size/current-state cap:** STRCx `diff = 1,298,072,091,814,627` raw is the single
  marginally profitable sweep. Uniswap V2 quote = 57,133 raw USDC; fork verified exact output 57,133
  and swap gas 183,528 internal. Gas all-in 381,944 (sweep 128,888 + approve 46,000 + swap 207,056)
  × 40,287,658 wei = $0.02369 → **max net $0.03345**. Sweeping any additional token is net-negative
  (value ≤$0.01293 vs ~$0.025–$0.038 sweep+exit gas); iDoge no liquid exit. Even counting all priced
  marks across Ethereum ($0.1823) + Base top-8 ($0.2470) = $0.4294 marks, max marked value is <$0.50;
  iDoge dossier mark $1.27 would bring theoretical marks to ~$1.70 (still <$5 and unsellable).
- **Sibling table (`evidence/siblings_scan.json`):**

| Target | Chain | Address | Live balance/marks | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| RevenueCollector (target) | Ethereum | `0x28BF…bA02` | diff 34 tokens, marks $0.1823; STRCx exit $0.057133 | **$0.033 max net** | Live, fork-proven; **NO-GO** |
| RevenueCollector | Base | `0x9a97…53a1` (4,663 B) | top-8 marks $0.2470 (VVV grew; REPPO/WTIAU etc.) | <$0.25 marks; not executed | selector live; code sha256 `0x1ffe…` |
| RevenueCollector | Base | `0xAe05…51AA` (2,650 B) | all tested top tokens diff 0 | $0 | selector live; code sha256 `0x5221…` |
| RevenueCollector | Arbitrum | `0xAe05…51AA` (4,663 B) | not individually valued | UNVERIFIED | selector live; sha256 `0x1ffe…` |
| RevenueCollector | Optimism | `0x28BF…bA02` (2,650 B) | not individually valued | UNVERIFIED | selector live; sha256 `0xe36a…` (metadata diff) |
| RevenueCollector | Polygon | `0x28BF…bA02` (2,650 B) | not individually valued | UNVERIFIED | selector live; sha256 `0x90e5…` |
| RevenueCollector | BSC | `0x28BF…bA02` (2,650 B) | not individually valued | UNVERIFIED | selector live; sha256 `0x8f8a…` |
| RevenueCollector | Avalanche | `0x28BF…bA02` (2,650 B) | not individually valued | UNVERIFIED | selector live; sha256 `0x90e5…` |
| RevenueCollector | HyperEVM | `0x9a97…53a1` (2,650 B) | not individually valued | UNVERIFIED | selector live; sha256 `0x90e5…` |
| Robinhood | listed in dossier | `0x48a0…e13f` | RPC unavailable | UNVERIFIED | dossier-only |
| Duplicate/overlap | all 416 INDEX + EX-01..269 | — | Only EX-270 matches collector/selector; "nordstern" appears as aggregator name in 18 other reports' bridge quotes with no overlap to this contract | none | `evidence/siblings_scan.json` |

- What caps total: real exit depth (STRCx/USDC pool holds only $0.101 USDC), tiny token balances,
  gas, and iDoge illiquidity. No hidden large principal is sweepable (tracked balances match actual
  for USDC/WETH/USDT/stETH/LDO/etc).

## 7. Timing, locks and maturity

- **Gate:** none — single direct call; no owner signature, no oracle, no epoch, no lock. Any EOA can
  call selector `0x48d9eb36` immediately.
- **Best execution window:** none; state has been static/dust for days. No >24h lock; no maturity
  (maturity_days=0, maturity_date="").
- **Dated calendar (UTC):** T0 2026-12-30T02:53:23Z state pin → verify STRCx diff and V2 quote →
  sweep tx (~2 s) → approve (~2 s) → swap STRCx→USDC (~2 s) → optionally gift-wrap to WETH (~2 s);
  total <1 min. No gate/wait. Stop if incoming=0 or quote < gas.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: selector guard added/owner withdrawal/contract selfdestruct | L | M | Preflight code size 2650 + sha256/keccak + owner check; fork test at pin; abort on mismatch | Owner could withdraw STRCx before sweep; gas-only loss (~$0.008) |
| Market: STRCx share/rebasing rounding, thin $0.101 USDC pool, price/quote change | H | L | Fork quote check `getAmountsOut`; accept 1 raw share rounding; small size; abort if quote <$0.04 | Exit proceeds ~$0.057 max; slippage on entire pool already reflected; value dust |
| Execution: gas spike, RPC failure, nonce/approve/swap failure | M | L | Sampled gas guard; use private RPC; separate approve then swap; abort on revert | Max loss gas ~$0.024 (all 3 tx) |
| MEV/front-run: copycat sweeps STRCx/iDoge before us | M | M | Flashbots Protect / MEV Blocker private submission; single-call atomic sweep; preflight `incoming>0` | If copied, sweep reverts; gas loss ~$0.008; no principal at risk |
| Bridge/repatriation: none (same Ethereum chain); USDC depeg or USDC→WETH conversion cost | L | L | Keep canonical USDC on Ethereum treasury; optional WETH conversion only at size; ETH price risk minor | ~$0.01 conversion cost if WETH required |
| Regulatory/legal: exploit/MEV classification, sanctions screening on STRCx token (Chainalysis oracle observed in trace) | L | L | Self-custody small value; token checks `isSanctioned`; avoid sanctioned addresses; lawful jurisdiction | Token could blacklist destination; tx reverts, gas loss only |
| Counterparty/admin: owner `0x2Bfd…` is EIP-7702 delegated; could sweep fees or pause? no pause function | L | M | Check owner/code at execution; atomic sweep before admin; tracked principal not at risk | Admin can update balances via withdraw; potential race, gas loss |
| Token behavior: ERC-4626-style shares (STRCx) rounding; spam tokens with transfer blocks/hooks | M | L | Fork-tested STRCx; don't touch unvetted spam tokens; restrict script to configured token; allow ±1 raw rounding | 1 raw share rounding; no principal loss |
| Worst-case loss (gas only; no principal, no bridge exposure) | M | L | Cap gas ~0.025; private route; abort on state change; no flashloan/debt | Max realized loss ≈ **$0.024** (3 failed txs) |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/Ex270Sweep.s.sol`, `broadcast/test/Ex270Fork.t.sol`, `broadcast/unsigned_txs.json`.
  No vendored libs needed (minimal Vm interface).
- **Env names only:** `RPC_URL` (Ethereum read RPC), `FORK_RPC_URL` (archive RPC for dry-run fork),
  `PRIVATE_KEY` (broadcast only), `PRIVATE_RPC_URL` (Flashbots Protect / MEV Blocker), `CONFIRM_BROADCAST`,
  `TOKEN` (optional, default STRCx).
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-270-nordstern-revenuecollector-incoming-sweep/broadcast
  RPC_URL=https://ethereum-rpc.publicnode.com FORK_RPC_URL="$FORK_RPC_URL" ./run.sh   # dry-run
  RPC_URL=https://ethereum-rpc.publicnode.com PRIVATE_RPC_URL=REDACTED \
    PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX270 TOKEN=0x1aad217b8f78dba5e6693460e8470f8b1a3977f3 \
    ./submit.sh --send   # NO-GO; do not broadcast
  ```
- **Preflight checks:** chain 1; code size 2650; owner matches; incoming >0; broadcast sentinel and
  private RPC required. Script rechecks code size, `actual > tracked`, recomputes `incoming` on-chain,
  preserves tracked mapping. Abort if any mismatch.
- **Expected output:** fork tests 5 PASS (`test_pinned_state_and_code`, `test_unprivileged_sweep_STRCx`,
  `test_unprivileged_sweep_and_sell_STRCx_to_USDC`, `test_unprivileged_sweep_iDoge_and_zero_incoming_reverts`,
  `test_owner_withdraw_reverts_for_attacker`); STRCx sold 57,133 raw USDC; logs in
  `evidence/fork_tests.log` / `evidence/dryrun.log`.
- **Private-mempool submission:** uses `PRIVATE_RPC_URL` (default recommended `REDACTED`);
  see §3 command. Never public mempool.
- **Rollback/exit plan:** if sweep reverts, gas only; if it lands, tokens at EOA and tracked principal
  intact; sell STRCx via V2 router; other tokens optionally redeem/swap if user accepts negative net;
  no bridge/principal to recover.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. Full live inventory (2,706 tokens) at pin 26740262 finds Ethereum priced marks **$0.1823**,
     Base top-8 marks $0.2470 (combined $0.4294 marks), and iDoge unsellable (no V2/V3 pair; realizable
     $0). Even all combined marks are far below $5.
  2. Only STRCx is marginally liquid; V2 `getAmountsOut` = **57,133 raw USDC ($0.057133)** vs all-in
     gas 381,944 × 40,287,658 wei = **$0.02369**, leaving **$0.0334 max net** (or ~$0.0215 to WETH),
     ~150× below the $5 floor. Every other token is net-negative after gas.
  3. Dossier's current-price math used oracle marks and missed STRCx pool depth ($0.101 USDC) and
     all-in gas; its historical $2.30 exploit at block 26659371 was one-off. No recurring stream
     observed (last real inflow WETH 0.0225 on Dec 16 now tracked with diff 0; only 25 incoming logs
     since Oct 20). Not `maturity_gated`; not loopable.
- **What would change the verdict:** collector receiving ≥~2.2 USDC-equivalent of liquid unaccounted
  balance at once (e.g., STRCx/aToken fee inflow) such that sweep+swap net ≥$5 (need gross ~$5.05 at
  current gas), or a deeper STRCx/other exit pool / token value jump ~150×, or a batch helper that
  makes many tokens sweepable with less gas (not enough value currently). A recurring fee stream
  accumulating ≥$5 would require observable inflows with a dated maturity.
- **Residual caveats:** iDoge v4 exit unquoted; non-Ethereum/Base sibling exhaustive token inventory
  not done (code/selectors verified; Base marks $0.247). None can approach $5 without >10× unseen
  value. No broadcast/signature/fund movement performed.

## 11. Evidence index

- `evidence/block_pin.json` — canonical pin 26740262 header + fork pin 26740453.
- `evidence/raw_rpc_reads.json` — collector code hashes/owner/key token `balanceOf` & `balances` reads.
- `evidence/balances_unaccounted.json` — 2,706-token scan, 34 diff tokens, marks; key recheck.
- `evidence/token_prices.json` — DefiLlama prices (Eth tokens + Base + ETH), gas sample.
- `evidence/exit_liquidity.json` — Uniswap V2/V3/Sushi pairs, quotes, reserves, fork swap/sweep gas;
  iDoge no-pair proof; Aave aToken redeem routes.
- `evidence/flashloan_checks.json` — Aave V3/Balancer/Uniswap V3 live balances and premium; five
  hypotheses and final "unnecessary" determination.
- `evidence/historical_inflows.json` — 421,026 lifetime logs window counts, recent 25 logs, last real inflow.
- `evidence/live_exploit_tx.json` — raw historical tx + receipt for block 26659371.
- `evidence/siblings_scan.json` — 8-chain code/selector verification, Base balances/marks, duplicate check.
- `evidence/calculations.json`, `evidence/calculations.md` — exact arithmetic.
- `evidence/dryrun.log`, `evidence/fork_tests.log` — guarded dry-run preflight + 4-test run (`dryrun.log`) and final 5-test fork run at pin 26740453 (`fork_tests.log`).
- `evidence/negative_controls.txt` — owner-withdraw revert, zero-incoming revert, share rounding.
- `evidence/unverified.json` — iDoge v4 quote, sibling exhaustive inventory, Base remaining 5 tokens,
  exact calldata gas.
