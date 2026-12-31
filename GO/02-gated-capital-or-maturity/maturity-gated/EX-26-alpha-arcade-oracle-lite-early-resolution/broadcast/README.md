# EX-26 — Alpha Arcade Oracle-Lite early resolution — guarded broadcast package (Algorand mainnet)

**Verdict:** GO · `maturity_gated` (24 h dispute window) · expected net now **$505.91** on primary target after gas (gross orderbook profit $506.203125), max live-liquidity-capped across 37 positive live markets **$9,167.96** net of est. gas (needs >$500 capital to capture all; $3,769.33 net with a $500-constrained 10-market portfolio). Full derivation in `../REPORT.md`.

This package is **safe by default**: without `--broadcast` it only reads chain state and runs Algorand `simulateTransaction` with `allow-empty-signatures`; it never signs or submits. No keys, mnemonics, or secret-bearing RPC URLs are stored here — env var names only. The user broadcasts locally with their own key.

## Files

- `exploit.py` — chain-native Algorand client (algosdk). Phases: `preflight`, `prepare` (asset opt-ins if needed → split_shares → per-bid taker escrow + matcher match → `propose(outcome)`), `finalize` (`finalize_undisputed` → `claim` → `claim_bond`), `merge` (rollback: `merge_shares` split tokens back to USDC).
- `run.sh` — guarded wrapper: default dry-run, `--broadcast` requires `CONFIRM_BROADCAST=YES` and `ALGORAND_MNEMONIC`; invokes `exploit.py`.

## Environment variables (names only)

| Variable | Required for | Purpose |
|---|---|---|
| `SENDER_ADDRESS` | dry-run/preflight | Your Algorand address (public); for simulation only |
| `ALGORAND_MNEMONIC` | `--broadcast` only | 25-word mnemonic for `SENDER_ADDRESS`; never commit/print |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must be exactly `YES` |
| `ALGOD_URL` | optional | Algod endpoint (default public `https://mainnet-api.algonode.cloud`; use your own node/relay for low latency) |
| `INDEXER_URL` | optional | Indexer endpoint (default `https://mainnet-idx.algonode.cloud`) |
| `MIN_PROFIT_USD` | optional | Abort threshold (default 5 USDC; via `--min-profit-usd`) |

Dependencies: Python 3, `pip install algosdk` (tested with workspace algosdk 2.x). No private mempool exists on Algorand; use your own algod node or a low-latency direct relay (see below).

## Target constants (live at pinned round, 2026-12-22)

| Role | Value |
|---|---|
| Market app / address | `3705323992` / `I3CTHWFOI7K66QVSL6ADFWOWTPBU6V7ZK5Q5BEIROUXWOZQAAH2TXM7VOA` |
| Oracle-Lite app / address | `3705322818` / `3BHSC6OETUKZAL3LGKLIWAPXHLRX7AUMX4K2CUQQYKHQCVWE4V2F4GBCX4` |
| Matcher app (SDK default) | `3078581851` |
| Oracle reward vault (`ext_u1`) | `3683917541` (50 ALPHA optional reward; ALPHA ASA `2726252423`) |
| Collateral | Algorand native USDC ASA `31566704` (6 dp) |
| YES / NO ASAs | `3705324109` / `3705324110` |
| Market fee address | `XUIBTKHE7ISNMCLJWXUOOK6X3OCP3GVV3Z4J33PHMYX6XXK3XWN3KDMMNI` |
| Market `resolution_time` | `1798779540` (2027-01-01 04:59:00 UTC; early by ~10.18 days at pin) |
| Oracle `dispute_window` / `base_bond` | `86400` s / `25,000,000` micro USDC |
| Live NO bids to sell into (current) | `3819862305` (321.704895 @ 0.9724), `3820077344` (100 @ 0.97165), `3817454411` (100 @ 0.972) |

Explorer: `https://allo.info/application/3705323992`, `https://allo.info/application/3705322818`, `https://allo.info/application/3078581851`, `https://allo.info/asset/31566704`. Bridge/funding routes: see report §2 (primary: Kraken USDC-on-Algorand withdrawal 0.1 USDC, min 1 USDC, near-instant after 10 confirmations; ALGO withdrawal 0.1 ALGO, min 1 ALGO; see https://kraken.com and https://yieldo.me/fees/usdc/algo).

## Exact commands

```bash
cd execution-campaign/reports/EX-26-alpha-arcade-oracle-lite-early-resolution/broadcast

# 1) Read-only preflight + live orderbook + expected profit (no build, no key)
SENDER_ADDRESS=<your-algorand-address> ./run.sh preflight

# 2) Full dry-run: builds every Opt-In/Split/Match/Approve group in memory and
#    calls algod simulateTransaction with allow-empty-signatures. No signing/submission.
SENDER_ADDRESS=<your-algorand-address> ./run.sh prepare --dry-run

# Optional: dump unsigned msgpack base64 transactions for independent review
SENDER_ADDRESS=<your-algorand-address> ./run.sh prepare --dry-run --dump-unsigned /tmp/ex26-unsigned.json

# 3) Broadcast prepare (ONLY after reviewing dry-run; key from env, never stored)
export ALGORAND_MNEMONIC='<your 25-word mnemonic>'
CONFIRM_BROADCAST=YES ./run.sh prepare --broadcast
unset ALGORAND_MNEMONIC

# 4) Wait >= 86400 s (dispute_window) from proposal timestamp; verify oracle status=1
#    and now >= deadline. Then dry-run and broadcast finalize:
SENDER_ADDRESS=<your-algorand-address> ./run.sh finalize --dry-run
export ALGORAND_MNEMONIC='<your 25-word mnemonic>'
CONFIRM_BROADCAST=YES ./run.sh finalize --broadcast
unset ALGORAND_MNEMONIC

# Rollback: if a split succeeds but the bid disappears before matching,
# burn equal YES+NO via merge_shares and recover the USDC (minus fee):
SENDER_ADDRESS=<your-algorand-address> ./run.sh merge --dry-run --merge-qty 100000000
```

`exploit.py` may also be called directly with `--market`, `--oracle`, `--matcher`, `--outcome 0|1`, `--market-addr`, `--oracle-addr`, `--algod-url`, `--indexer-url`, `--workdir`.

## Expected output (dry-run at pinned state)

`preflight` prints:
- `EXPECTED: total_qty=521.704895 bands; split_cost=521.704895 USDC; gross_sale=507.190839 USDC; fee=0.987714 USDC; net_before_gas=506.203125 USDC`
- `MIN_WORKING_USDC (largest-first, bond after)=321.704895 USDC; bond=25.000000 USDC`
- sender balances + missing opt-ins; `PREFLIGHT OK`.

`prepare --dry-run` prints one `SIM OK` line for split and match of each live bid and for `propose`; at the captured pinned run: split groups fee 4,000 microALGO, match groups fee 35,000 microALGO + 963,500 microALGO create-escrow payment, propose group fee 2,000 microALGO; proposal simulation delta shows `status=1, proposed_outcome=1, deadline≈now+86400, p_amount=25000000`. No transaction is signed.

Cost/net arithmetic: selling NO into the three live bids yields **506.203125 USDC** net of maker-side market fee (exact integer formula from deployed escrow TEAL, verified by live simulation: 1.000000 NO @0.972400 credited 0.970522 USDC). Execution gas/escrow payments ≈ 3.02–3.06 ALGO ≈ **$0.29–$0.30** (ALGO $0.0969), so expected net ≈ **$505.91**. Bond 25 USDC is returned via `claim_bond`. Optional 50 ALPHA from reward vault is not counted in the base number.

## Abort conditions (script hard-stops)

- Chain-id/genesis mismatch (mainnet `wGHE2Pwdvd7S12BL5FaOP20EGYesN73ktiC1qzkkit8=`) for broadcast; non-mainnet address/key rejected.
- Market `is_resolved != 0`, `is_activated != 1`, or oracle `status != 0` at prepare (already proposed/resolved/disputed); `earliest_propose_ts > now`; `resolution_time <= now`.
- No live funded open buy orders for the losing outcome; escrow USDC balance below required gross+fee; expected profit < `MIN_PROFIT_USD` (default $5).
- Sender missing USDC/ALGO or (broadcast) insufficient working USDC/ALGO; opt-ins may be missing in dry-run and are added/simulated first in prepare broadcast.
- Any `simulateTransaction` failure; missing `CONFIRM_BROADCAST=YES` or `ALGORAND_MNEMONIC` for broadcast; key-derived address != `--sender-address`.
- Finalize: oracle `status != 1` (if `status=2` **disputed — do not finalize**, arbiter must resolve and bond may be forfeited), deadline not reached, or market already resolved. Never call `finalize_undisputed` after a dispute.

## Private-mempool / ordering route

Algorand has **no public mempool in the Ethereum sense and no Flashbots/MEV-Blocker/builder private RPC**. Transactions gossip directly to relays/proposers and default ordering is first-come-first-served (FCFS) by arrival, bounded by 20 eligible proposers per round. Mitigation: run your own algod node or submit directly to a low-latency trusted relay (AlgoNode/Nodely/own); keep each split+match group atomic and compact; submit proposal immediately after acquiring the cheap side; monitor the oracle app status race (another proposer wins if `status` becomes 1). Copycat risk is mainly (a) another account proposing the same market first or (b) makers cancelling bids — Algorand's lack of private relay means an observer who sees the signed tx in gossip could react, but atomic groups cannot be partially copied and the resting bids are filled atomically. Full analysis in `../REPORT.md` §3.

## Wallet / key safety

- Never echo or commit `ALGORAND_MNEMONIC`; export it only for the one broadcast command and `unset` afterwards.
- Dry-run needs no mnemonic; use `SENDER_ADDRESS` only.
- The script never prints secrets; it reads env only in memory. No RPC URLs with API keys are embedded; override `ALGOD_URL`/`INDEXER_URL` via env if desired.
