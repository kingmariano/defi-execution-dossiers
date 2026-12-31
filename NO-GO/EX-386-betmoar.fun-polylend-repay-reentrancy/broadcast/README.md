# EX-386 Betmoar.fun PolyLend — guarded package (Polygon, chain id 137)

**Verdict: NO-GO (`no_go`), confidence HIGH.** Pinned block **99,934,018** (hash `0x0e2a90…6606`, ts `2026-12-30T04:56:03Z`). Current extractable USD = **$0** (`expected_profit_now_usd=0`, `max_profit_usd=0`). The `repay()` reentrancy bug is real and live on v2–v5, but all CTF collateral currently held by repay-enabled contracts resolves to **payout 0**; the only positive-value position (10 WCOL of winning 72db, $10) is in **v1 `0xa08c…`**, where linked `InterestLib 0xd914…` has no code/nonce 0 and `repay()` reverts (borrower-only too). Historical $412 (400 f169 on v5 + 12 72db/3011 on v4) is already gone.

## Live addresses (verified code hashes at pin 99,934,018)

| Role | Address | Code hash | Live state |
|---|---|---|---|
| PolyLend v5 | `0x5a7624fBd9Ee6baF806c0C01E90e52025fE9e4Df` | `0x996abe23…e7e9e` (11,698 B) | 0 USDC; loan2 400M f169 obligation, CTF balance 0 |
| PolyLend v4 | `0x7C4F0540706b794da456Dc49fc4E76517E2F1281` | `0x4aa6e70b…fdd6` (11,698 B) | 0 USDC; loan4 holds 1M 9912 (payout 0); 72db/3011 drained |
| PolyLend v3 | `0x4da214E6F0e53d44e6A08D29A67AF0CE0B1f9B7d` | `0xeb13ea1c…01c8` (11,746 B) | 0 USDC; holds 5M b872 (payout 0) |
| PolyLend v2 | `0xe69C6088516cA18094985FC7f15A0162A9ee9e34` | `0xcc093023…ee8b7` (11,708 B) | 0 USDC; holds 5M b872 (payout 0) |
| PolyLend v1 (frozen) | `0xa08c06A875e25fe58DFF61383be728324ce5554D` | `0x3141065f…b175` (11,649 B) | 0 USDC; 10M 72db (payout 1 = $10) frozen; `repay()` reverts |
| Missing library | `0xd9145CCE52D386f254917e481eB44e9943F39138` | code `0x`, nonce 0 | v1 linked InterestLib absent |
| Polymarket CTF | `0x4D97DCd97eC945f40cF65F87097ACe5EA0476045` | `0xbe524e09…eceb` | payouts verified on-chain |
| WCOL (6 dec) | `0x3A3BD7bb9528E159577F7C2e685CC81A765002E2` | `0x99c62168…c474` | holds 127,130,949.79 USDC.e backing; wraps/unwrap 1:1 |
| USDC.e | `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` | `0xa97604bf…dcef` | canonical bridged USDC |

Condition payouts at pin: f169 `[1,0]` (yes=1), 72db `[1,0]` (yes=1), 3011 `[1,0]` (yes=1), 9912 `[0,1]` (yes=0), b872 `[0,1]` (yes=0). Only positive-value held position = v1 10M 72db; all other held positions (`0x5a76` 0, `0x7c4f` 1M 9912=0, `0x4da2`/`0xe69c` 5M b872=0) pay $0.

## Commands (copy-pasteable; env names only; no keys in files)

```bash
cd execution-campaign/reports/EX-386-betmoar.fun-polylend-repay-reentrancy/broadcast
chmod +x run.sh submit.sh

# DRY-RUN (default, no key): fork recheck at pin 99934018 + read-only limited preflight
RPC_URL="https://polygon.gateway.tenderly.co" ./run.sh --dry-run
# expected: forge test 6/6 PASS (v4/v3/v2 live reentrancy drains losing collateral, gain = own capital only;
# v1 repay reverts missing library; state values $0 extractable) then "DRY-RUN complete".

# Broadcast is intentionally blocked in current state (victim_value_raw=0).
# If a NEW positive-value CTF collateral deposit appears in v2-v5, set env (names only):
#   export RPC_URL="<private Polygon RPC>"
#   export PRIVATE_KEY="<your key>"
#   export CONFIRM_BROADCAST="YES"
#   export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_GO"   # only after verifying new collateral
#   export TARGET_POOL="<v2-v5 pool>" POSITION_ID="<id>" CONDITION_ID="<0x...>" COLLATERAL_UNITS="<own split units>"
#   ./run.sh --broadcast
```

`submit.sh` is a guarded submitter for `unsigned_txs.json` templates (dry-run default; refuses placeholder `to` and requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO`, key env). Use `run.sh --broadcast` for the deploy+attack flow.

## Preflight / abort conditions (enforced in run.sh and script)

- Chain id must be 137; all five PolyLend code hashes, CTF and WCOL code hashes must match pin.
- `InterestLib 0xd914…` must still have no code (if code appears, re-evaluate frozen v1 10 WCOL).
- Dry-run runs `PolyLendRecheck` fork test at pin 99,934,018 (6/6 PASS expected).
- Broadcast requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`, `PRIVATE_KEY` env, keyless RPC; refuses `TARGET_POOL` v1; refuses if `ctf_balance * payout_yes / denominator == 0`.
- Script requires positive `victim_value_raw` and codehash match; otherwise aborts before `vm.startBroadcast`.

## Private mempool / ordering

Polygon PoS has a public Bor mempool with no permissionless Flashbots-style private relay. Use a private/authenticated route if ever needed: bloXroute Polygon BDN/Protect (`https://polygon.rpc.blxrbdn.com`, API key via env `PRIVATE_RPC_URL`), or your own Bor node/direct validator RPC; otherwise direct public submission with atomic deploy+attack+redeem (single bundle of txs; no partial loss if atomic reentrancy succeeds). Copycat analysis: attack is non-atomic across txs (deploy then attack/redeem) but requires attacker-owned contract; a searcher seeing the deploy/request can only copy if a new victim collateral exists; current value is $0 and worst-case loss is gas (~$0.02).

## Exit / repatriation

WCOL.unwrap pays USDC.e 1:1; USDC.e can be bridged Polygon→Ethereum via Relay/Circle CCTP/Polygon PoS bridge (live Relay quote 10 USDC.e → 0.00627247 ETH, impact −1.10%, gas 0.0463 POL; fallback 9.820694 USDC). No profit exists now to repatriate.
