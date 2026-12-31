# EX-351 — UXLINK (UXGroupShares) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:15:26Z / Arbitrum block 537942391
**Dossier:** `extractables/executable_now/EX-351-uxlink-ugshares-zero-sell.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`UXGroupShares.sellShares(subject, 0)` at `0x171Aeb…5B4a` is still live and permissionless at
fresh Arbitrum block **537942391** (codehash unchanged; `paused` N/A; no admin needed): a
zero-share caller receives 80% of `min(100e18, sharesCapitals[subject])` per call while supply
does not change. Complete Trade-log enumeration (16,657 logs, 2,891 unique subjects) finds
**1,469 active subjects** holding **1,963,420 UXUY**, drainable to the caller for **1,570,736
UXUY** in **20,941 calls**. **Realizable USD = $0:** UXUY has no observable DEX/CEX exit
(GeckoTerminal `price_usd=null`, `total_reserve_in_usd=0`, `top_pools=[]`; DexScreener
`pairs=null`; all major Arbitrum/Ethereum V2/V3 factories return zero pairs; one Uniswap V3
UXUY/WETH pool has `liquidity()==0`), and `UXUY.isUsingWhitelist()==true` blocks transfers to
unwhitelisted addresses (fresh fork negative control reverts). Draining all subjects also costs
**~2.9285e9 gas ≈ $90.25** (top subject 1,201 calls ≈ **$5.18**). **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** Arbitrum One chain id 42161, fresh pin **537942391**
  (`0xacd8adb9d579419f3c8234cbe4fe00e47b6e98cc8d25287e194bb4afb5295b3f`,
  timestamp 1798604126 = 2026-12-30T04:15:26Z, `l1BlockNumber=26740669`); dossier pin 537464729.
- **Deployed code (`evidence/raw_rpc_reads_arb.json`):**
  - `UXGroupShares` `0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a`: 19,247 B,
    keccak `0x06fb7ff4982185c500aad7d952183546fe99866e9c01b0f3eb70efd03d6e615c`
    (identical at dossier pin 537464729); verified source via Etherscan V2
    (`UXGroupShares`, solc 0.8.19, non-proxy; `evidence/etherscan_source_meta.json`).
  - `UXUY` `0xE2035f04040A135c4dA2f96AcA742143c57c79F9`: 18,042 B,
    keccak `0x5eaf8bd1d1eabd8d343bd3c04902ae3b21c857d7e78f835231a6e2886eb122d2`
    (identical at dossier pin); verified source `UXUYTokenV2` non-proxy.
- **Bug path:** `sellShares(sharesSubject, amount)` has `require(supply > amount)` and
  `require(sharesBalance[subject][msg.sender] >= amount)` but **no `amount > 0` check**.
  `getSellPrice(subject,0)` computes `getPrice(supply,0)` = `100e18` (because
  `getBaseNumber(holders,supply,0)=0` is clamped to 1), capped at `sharesCapitals[subject]`.
  A zero-share account satisfies `balance >= 0`, burns 0 shares, and receives
  `price - 5% protocol - 15% subject = 80%`. Raw live calls confirm `protocolFeePercent=5`,
  `subjectFeePercent=15`, `settlementToken=UXUY`, `protocolFeeDestination=0xec6c…12C5`,
  top subject `0xe94D1A17…AF84`: supply 8,580, capital 120,001e18,
  `getSellPrice(subject,0)=100e18`, `getSellPriceAfterFee=80e18`.
  `UXUY` at pin: `paused()=false`, `isUsingWhitelist()=1`, `_whitelist(UXGroupShares)=1`,
  `_whitelist(feeDest)=1`, `balanceOf(UXGroupShares)=1,963,750e18`, totalSupply
  `1,549,030,409.2511578e18` (GeckoTerminal's 1,548,313,560.25 is slightly stale/lower).
- **Fresh fork proof (`evidence/fork_test_arb_537942391.log`, 2/2 PASS):** zero-share caller
  gets exactly 80e18 UXUY, fee destination +5e18, subject +15e18, supply unchanged, capital
  −100e18; top subject full drain = 1,201 calls, attacker gain **96,000.8e18 UXUY**;
  transfer to non-whitelisted `0xBEEF` reverts (negative control).
- **Full subject scan (`evidence/ugshares_all_subjects_pinned.json`):** complete Trade logs from
  deployment block 160,208,974 to pin (`evidence/trade_logs_subjects.json`): **16,657 logs**,
  **2,891 unique subjects**, **1,469 active** (supply>0 & capital>0), **total capital
  1,963,420 UXUY**, exact attacker 80% **1,570,736 UXUY**, **20,941 calls** to drain all;
  contract UXUY balance 1,963,750 UXUY covers it. Top subjects: `0xe94D…` 120,001; `0xecba…`
  97,301; `0x9d18…` 90,600; `0xd3ca…` 68,801; `0x9837…` 68,200 UXUY.

### Dossier difference table

| Dossier claim | Live observation at fresh pin | Difference |
|---|---|---|
| 741 unique subjects from fetched logs; 503 active; total capital 753,055 UXUY; attacker 602,444 UXUY | Complete logs: 16,657 Trade logs, 2,891 unique subjects, **1,469 active**, **1,963,420 UXUY**, attacker **1,570,736 UXUY** | Dossier scanned a partial log set; live exposure is **2.61× larger** (still $0 realizable) |
| Top subject `0xe94d…`: supply 8,580, capital 120,001, gain 96,000.8 UXUY | Confirmed exact; 1,201 calls | Matches |
| "Gas negligible; first call 268,361 gas, ~139,900/call amortized" | Fork measured 153,102 gas single call, **167,955,984 gas for 1,201-call top loop** ≈ **$5.18**; full 20,941 calls ≈ 2.9285e9 gas ≈ **$90.25** at 20,000,000 wei, ETH $1,540.80 | Dossier understated the real per-call loop gas cost; still unmonetizable because exit=$0 |
| UXUY no DEX liquidity, no CoinGecko listing, price null | Confirmed: GeckoTerminal `price_usd=null`, `total_reserve_in_usd=0.0`, `top_pools=[]`; DexScreener `pairs=null`; UniswapV2/SushiV2/CamelotV2 `getPair=0` (Arb), UniswapV3/SushiV3 `getPool=0` except `0xa610…` `liquidity()==0`; Ethereum V2/V3 also zero | Matches; extends negative exit check to Ethereum |
| UXUY whitelist active; arbitrary subject 15% may revert if recipient blacklisted | `isUsingWhitelist()=1` confirmed; fresh attacker can receive from whitelisted UXGroupShares but **cannot transfer to non-whitelisted** (`fork_test` negative control) | Dossier did not emphasize whitelist blocks all DEX exits; live proof confirms |
| `protocolFeeDestination` Safe sole owner `0x2EF4…` (optional bonus) | Confirmed Safe threshold 1, sole owner `0x2EF43c1D…7B87`; feeDest UXUY balance 301,337,257.25 UXUY | Matches, but attacker does not control this Safe; 5% fee stream not counted |
| Adjacent `UXPaymaster` lead not claimed | Not re-audited; outside assigned finding | No change |
| No EX number assigned in dossier | Assigned EX-351 | Metadata only |

## 2. Cross-chain funding and repatriation (ETH treasury)

LiFi live quotes (`evidence/bridge_quotes_lifi.json`, captured 2026-12-30):

- **ETH → Arbitrum:** 0.01 ETH ($15.4157) → **0.009975 ETH** ($15.3799) via canonical
  Arbitrum Bridge, estimated 591 s (~10 min), cost ≈ $0.036 (0.23%). Minimum quote 0.0001 ETH
  ($0.1542) → 0.00009975 ETH ($0.1538), same 0.25% bridge cost, ~10 min. Fallback: Across,
  Stargate, CEX withdrawal to Arbitrum.
- **Arbitrum → ETH:** 0.01 ETH ($15.4184) → **0.0099595 ETH** ($15.3533) via Across, 6 s
  (~0.4%). Minimum quote 0.0001 ETH ($0.1542) → 0.00008379 ETH ($0.1292) via Relay, 4 s
  (fixed fee ~16% on tiny amount). Fallback: canonical 7-day withdrawal or CEX.
- **Gas token:** Arbitrum native ETH is the same asset; no separate swap. If ETH treasury is
  on Ethereum, bridge minimum 0.0001 ETH ($0.1542) supplies 0.00009975 ETH, enough for
  ~20 single calls at $0.0047 each.
- **Profit asset (UXUY):** **no route exists.** No DEX pair/pool on Arbitrum/Ethereum, no
  bridge listing, no CEX market; whitelist blocks transferring UXUY to any unwhitelisted pool
  or bridge contract. Net repatriated value of 1,570,736 UXUY = **$0**. Remaining ETH gas
  dust can return via Across if desired, but is below fixed fees in practice.

## 3. Private mempool / front-running

Arbitrum One has **no public mempool**: transactions are submitted directly to the sequencer
and ordered FCFS; there is no public Flashbots Protect bundle relay for this path. `submit.sh`
submits to `RPC_URL` (use your own node/private RPC if desired). Mitigation: call is atomic and
self-contained; if batching, a helper contract can loop many `sellShares(subject,0)` calls in
one tx. A copycat that sees the call can replicate it on the same subject, but only for
non-transferable/no-exit UXUY and at ~$0.0047–$5 gas cost; no rational copycat and worst-case
loss is gas. There is no victim approval/tx to front-run.

## 4. Flashloan feasibility

Every hypothesis tested (`evidence/calculations.json`):

1. **Atomic flashloan of required asset:** Required attacker principal is **0 shares and 0
   UXUY**; the only cost is gas ETH (~0.00000306 ETH = $0.00472/call at pin). Flashloan is
   **unnecessary**; no loan can change the whitelist/no-exit constraint. (There is also no
   Aave/Balancer/Morpho UXUY market to flashloan.)
2. **Acquisition-only flashloan:** Not applicable — caller needs no share/token acquisition;
   `amount=0` requires zero shares and zero UXUY capital.
3. **LP / receipt / PT token flashloan:** Not applicable — no UXUY LP/receipt/PT token exists;
   all V2/V3 factories return zero pairs/pools (one zero-liquidity V3 pool). Even a borrowed
   UXUY balance would be trapped by whitelist/no exit.
4. **Flashloan + collateralized loop:** Not applicable — no UXUY lending/collateral market and
   no need for principal.
5. **Cross-chain / non-atomic variant:** Attack is atomic on Arbitrum (single call or batch
   loop); no cross-chain step helps. Cross-chain/OTC exit for UXUY is impossible on-chain
   (no bridge/DEX; whitelist blocks transfer).
6. **Final determination:** **unnecessary** (zero attacker principal; gas-only ~$0.0047/call);
   flashloan cannot create exit liquidity or whitelist. `flashloan_feasible=false`,
   `flashloan_provider="not applicable — zero-principal exploit; gas-only ~$0.0047/call"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Principal:** 0.
- **Gas:** Arbitrum gas price 20,000,000 wei (0.02 gwei), ETH $1,540.80 (Chainlink ETH/USD
  8-dec feed at 1798604832 = $1,540.80). Single call measured 153,102 gas ⇒
  **0.00000306204 ETH = $0.004718**; L1 data fee upper bound (16 gas/byte uncompressed at
  Ethereum base fee 65,438,352 wei) ≈ $0.00016 for a ~100 B call (NodeInterface zero-byte test
  returns 370 L1 gas ≈ negligible; <$0.05 for a 48 KB batch) — immaterial vs L2 gas.
- **All-in from ETH treasury:** LiFi minimum 0.0001 ETH = **$0.1542** (→0.00009975 ETH);
  bridge cost ~$0.0004; if Arbitrum ETH already held, minimum is $0.00472. Fits $500.
- **Loopable:** Yes, repeatable until subject capital reaches 0. Binding constraint: no exit
  (realizable $0) + gas. Max calls across all active subjects **20,941** (1,469 subjects,
  100 UXUY price per call; attacker 80 UXUY/call; final dust call per subject pays 80% of
  remainder). Top subject `0xe94d…`: 1,201 calls → 96,000.8 UXUY; gas 167,955,984 ≈ **$5.1757**.
  Full drain: 2,928,531,441 gas ≈ **$90.2456**.
- **Cumulative curve / decay (`calculations.json.loop_curve`):**

| Calls | Attacker UXUY | Gas (USD) | Break-even UXUY price | Price for $5 net |
|---:|---:|---:|---:|---:|
| 1 | 80 | $0.004718 | $0.00005897 | $0.06256 |
| 10 | 800 | $0.04179 | $0.00005224 | $0.00630 |
| 100 | 8,000 | $0.4143 | $0.00005179 | $0.000676 |
| 625 | 50,000 | $2.589 | $0.00005179 | $0.0001518 |
| 1,201 (top subject full) | 96,000.8 | $5.1757 | $0.00005391 | $0.0001060 |
| 5,000 | 400,000 | $20.71 | $0.00005179 | $0.0000643 |
| 10,000 | 800,000 | $41.43 | $0.00005179 | $0.0000580 |
| 20,941 (all subjects) | 1,570,736 | $90.25 | $0.00005745 | $0.00006064 |

  No decay/epoch mechanic: cost is linear gas, token gain is linear 80 UXUY per call. Stop
  condition: subject capital zero or gas cost > realizable value. There is **no observed UXUY
  price**; at the dossier's hypothetical $0.0001/UXUY, full drain would gross ~$157.07 vs
  $90.25 gas (~$67 net before L1/bridge) and top-subject drain ~$9.60 vs $5.18 gas — but zero
  exit means **realizable $0**. No permissionless repeatable stream produces ≥$5 USD because
  the output token cannot be sold or transferred out.

## 6. Maximum profit and siblings

**Live-liquidity-capped max = $0 USD** (realizable value $0; no bids/pool/bridge). Nominal
token drain: **1,570,736 UXUY** across 1,469 subjects (capital 1,963,420 UXUY; contract balance
1,963,750 UXUY). Top rows (`ugshares_all_subjects_pinned.json`):

| Subject | Supply | Capital (UXUY) | Caller 80% (nominal) | Status |
|---|---:|---:|---:|---|
| `0xe94D…AF84` | 8,580 | 120,001 | 96,000.8 | drainable; 1,201 calls, gas $5.18 |
| `0xecba…f40c` | 159 | 97,301 | 77,840.8 | drainable |
| `0x9d18…53df` | 146 | 90,600 | 72,480.0 | drainable |
| `0xd3ca…53ac` | 121 | 68,801 | 55,040.8 | drainable |
| `0x9837…4daf` | 499,989 | 68,200 | 54,560.0 | drainable |
| `0xfdd8…c45e` | 107 | 62,800 | 50,240.0 | drainable |
| `0x3c00…fdfd32` | 3 | 60,201 | 48,160.8 | drainable |
| All 1,469 active | — | **1,963,420** | **1,570,736** | 20,941 calls, gas $90.25 |

**Siblings / duplicates:**

| Target | Chain | Address / code | Liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| `UXGroupShares` (this) | Arbitrum | `0x171Aeb…5B4a`, 19,247 B `0x06fb…615c` | UXUY capital 1,963,420; DEX $0 | $0 realizable; 1,570,736 UXUY nominal | live bug, no exit | raw reads, all-subject scan |
| Same address | 11 chains checked (ETH, OP, Polygon, Base, BSC, Linea, Mantle, Celo, Scroll, Avax) | no code at `0x171Aeb…` | 0 | $0 | no sibling deployment | live `eth_getCode` check |
| `UXGroupShares` creation | Arbitrum deployer2 `0x167fd617…` | only 1 deployment in 26 created contracts (block 160,208,974) | n/a | $0 | no factory sibling | `deployer2_created.json` |
| UXUY tokens on other chains (Ethereum `0x7d1f…`) | Ethereum | no V2/V3 WETH pairs/pools | 0 | $0 | no cross-chain exit | `dex_liquidity_checks.json` |
| Overlap with existing reports/dossiers | all 416 `pocs/INDEX.csv` + EX-01..EX-349 reports | only EX-351 mentions UXGroupShares/UXUY | n/a | n/a | **no duplicate** | grep done; no other-EX report |

Cap: zero exit liquidity / whitelist, 1,963,420 UXUY capital pool, 20,941-call gas $90.25.
Arithmetic: 80% × 1,963,420 = 1,570,736 (exact integer matches per-row 80/5/15 conservation).

## 7. Timing, locks and maturity

- **Gate:** none — any EOA with zero shares can call `sellShares(subject, 0)` permissionlessly
  at any block while subject `supply > 0` and `capital > 0`. No oracle/epoch/keeper/victim.
- **Can manufacture?** Already live; no trigger needed.
- **Lock / maturity:** **none** (`maturity_days=0`); no lock, no vesting. The only wait is
  funding gas: ETH→Arbitrum canonical bridge ~591 s (~10 min) at 0.25% (or Across ~6 s on the
  way back). No >24 h lock, no maturity date.
- **Dated calendar:** T0 2026-12-30T04:15:26Z state verified → fund Arbitrum ETH (if needed,
  ~10 min via Arbitrum Bridge quote) → same day call `sellShares(subject,0)` loop (atomic;
  top subject 1,201 calls, gas $5.18; all 20,941 calls, gas $90.25) → receive UXUY in sender
  wallet → **exit impossible**: UXUY not transferable to unwhitelisted pool/address, no DEX
  pair/bridge → no repatriation; stop. Dated exit date: none; verdict NO-GO at T0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `UXGroupShares` non-proxy but admin can change fee destination/percent/settlement via `onlyAdmin` | L | M | verify codehash, fees=5/15, settlement=UXUY in preflight; no admin dependence | L |
| Smart contract: UXUY superOperators pause or blacklist attacker / whitelist changes | M | H | token `paused()==false` check; but whitelist can be changed only by privileged operators; no mitigation for NO-GO path | M |
| Smart contract: subject contract 15% transfer reverts if blacklisted | M | M | test subject split in fork/eth_call; top subjects succeed; skip reverting subjects | L |
| Market: no UXUY exit / price is zero | H | H | verified no V2/V3 pools, GeckoTerminal/DexScreener null; do not transact | H (accepted NO-GO) |
| Execution: gas spike / RPC 429 / tx ordering | M | M | gas price cap, own RPC/private RPC, fork simulate; cost linear | L |
| MEV/front-run: copycat replicates `sellShares(subject,0)` | L | L | atomic/batch; no exit value to steal; copycat pays gas | L |
| Bridge: ETH→Arb 10-min delay / return bridge failure | L | L | use Across/Relay for fast return; only gas at stake; CEX fallback | L |
| Regulatory/legal: UXUY whitelist/token characterization, sanctions | L | M | permissionless contract call, no KYC in contract; legal review before any real action; abandon | L |
| Counterparty/admin: fee destination Safe `0xec6c…` owner `0x2EF4…` (not assumed attacker) | M | L | not counted in profit; only 80% caller share modeled | L |
| Token behavior: whitelist blocks transfer to unwhitelisted DEX/bridge | H | H | verified in fork negative control; no way around as unprivileged caller | H (decisive) |

**Worst-case loss:** direct path costs only gas: single call **~$0.0047**, top-subject full
drain **~$5.18**, full 20,941-call drain **~$90.25** plus bridge minimum ~$0.15–$0.40 round
trip; principal 0. If a user did full drain they would spend ~$90.25 and hold 1,570,736 UXUY
with **$0 realizable value** — worst-case loss ≈ **$90.65** (plus gas variance). No collateral
or locked principal.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, abort
  conditions, private-mempool note, rollback/exit, explorer links.
- `broadcast/foundry.toml`, `broadcast/script/EX351SellShares.s.sol` — standalone Foundry
  script; dry-run default; checks chain id 42161, code sizes/codehashes, pause, whitelist,
  fees/settlement, subject supply/capital, zero sender shares; calls `sellShares(subject,0)`
  only if armed.
- `broadcast/run.sh` — dry-run simulation only (no `--broadcast`).
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO` and
  `PRIVATE_KEY` from env; verifies chain id 42161; direct sequencer RPC submission.
- `broadcast/unsigned_tx.json` — unsigned one-call calldata template.

Commands (env names only):

```bash
cd execution-campaign/reports/EX-351-uxlink-ugshares-zero-sell/broadcast
export RPC_URL="<Arbitrum One RPC>"
./run.sh                         # dry-run/simulation (default)
# only for NO-GO reproduction:
export PRIVATE_KEY="<sender key in env only>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO
./submit.sh
```

Preflight aborts on wrong chain, codehash/size change, pause, whitelist/fee/settlement change,
zero/little subject capital, sender share balance, or LOOPS outside 1..10. Dry-run output is
saved in `evidence/broadcast_dryrun_arb.log`; fork evidence is
`evidence/fork_test_arb_537942391.log`. Private-mempool submission: Arbitrum One has no public
mempool; `submit.sh` uses `RPC_URL` (direct sequencer/own node). Rollback/exit: no helper,
approval, or locked principal; revert costs gas only; success leaves UXUY stuck in sender
wallet with no transfer/exit route; do not loop further.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:

1. **Zero observable exit:** UXUY has no DEX pool on Arbitrum/Ethereum (all major V2/V3
   factories return 0; one V3 pool has `liquidity()==0`), GeckoTerminal `price_usd=null` /
   `total_reserve_in_usd=0` / `top_pools=[]`, DexScreener `pairs=null`. Per campaign rule,
   realizable value = **$0**.
2. **Whitelist blocks transfers:** `UXUY.isUsingWhitelist()==1`; only superOperators can add
   addresses; a fresh zero-share caller receives UXUY from whitelisted `UXGroupShares` but a
   transfer to unwhitelisted `0xBEEF` reverts (fork negative control), so UXUY cannot be sent
   to any pool/bridge/buyer.
3. **Gas economics:** nominal 1,570,736 UXUY drain requires 20,941 calls ≈ 2.9285e9 gas ≈
   **$90.25** L2 cost (top subject 1,201 calls ≈ **$5.18**); break-even UXUY price ≈
   **$0.00005745** has no market.
4. **Dossier corrected:** exposure is **2.61× larger** than dossier's partial log scan
   (1,963,420 vs 753,055 UXUY capital; 1,469 vs 503 active subjects), but gas was not
   negligible as described; realizable USD remains $0.

**What would flip to GO:** a real UXUY buyer/pool that is (a) whitelisted or whitelist
disabled by superOperator, and (b) offers >~$0.0000575/UXUY (break-even for full drain after
gas; >~$0.000054 for top subject) with exit depth >$5 net after bridge; or a binding OTC/CEX
buyer. None observed on-chain. Confidence HIGH because code/state, complete log scan, fresh
fork proof, whitelist block, and all observable DEX/API exit checks are mutually consistent;
only private off-chain OTC demand is inherently unobservable.

## 11. Evidence index

- `evidence/raw_rpc_reads_arb.json` — Arbitrum pin header/code hashes at fresh + dossier pin,
  raw `eth_call` results (fees, settlement, supply/capital, whitelist, balances, Safe owners,
  gas price).
- `evidence/ugshares_all_subjects_pinned.json` — complete active-subject scan (1,469 rows) at
  pin 537942391, exact total capital 1,963,420 UXUY, attacker 1,570,736 UXUY, 20,941 calls.
- `evidence/trade_logs_subjects.json` — Trade-log fetch summary: 16,657 logs in block ranges,
  2,891 unique subject addresses (Etherscan V2 sourced, fetched 2026-12-30).
- `evidence/dex_liquidity_checks.json` — raw factory calls (Arbitrum V2/V3 + Ethereum V2/V3)
  and GeckoTerminal/DexScreener responses showing no exit.
- `evidence/calculations.json` — all arithmetic: gas, L1 upper bound, loop curve, break-even
  prices, flashloan hypotheses, bridge/min capital, dossier reconciliation.
- `evidence/fork_test_arb_537942391.log` — fresh Foundry fork tests 2/2 PASS (single call,
  full top-subject 1,201-call drain, whitelist-transfer negative control).
- `evidence/broadcast_dryrun_arb.log` — dry-run preflight output (no broadcast).
- `evidence/bridge_quotes_lifi.json` — live LiFi ETH↔Arbitrum quotes incl. minimum 0.0001 ETH.
- `evidence/arbitrum_l1_fee_estimates.json` — NodeInterface `gasEstimateL1Component` raw
  responses (L1 fee immaterial).
- `evidence/etherscan_source_meta.json` — verified-source metadata (UXGroupShares, UXUYTokenV2).
- **UNVERIFIED:** private off-chain OTC buyer or unknown whitelisted forwarding contract for
  UXUY cannot be enumerated from on-chain state; no observable on-chain exit exists and
  realizable value is $0. No other material unverified dependency.
