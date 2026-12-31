# EX-141 Silo Protocol (Algorand) — guarded broadcast package

**Default mode is DRY-RUN**: read-only preflight from live algod + read-only transaction simulation with empty signatures. Nothing is signed or sent unless you pass `--broadcast` **and** set `CONFIRM_BROADCAST=YES`.

## What this does
For each live victim/vault claim pair in `claims_plan.json` (42 pairs, 14 vaults, 27 victims at pinned round 68191115, all re-verified live before execution), `claims.py`:
1. Verifies the 4 used app approval-program SHA256 hashes are unchanged and every vault LogicSig program in `vault_lsigs.json` hashes to its vault address.
2. Recomputes each claim payout from live vault local state (`collateral`, `exercised`, `strike_figure`, `strike_magnitude`, `decimals`, `asset_id`) and live victim local state (the raw 32-byte vault key).
3. Checks per-vault ALGO/USDC/DEFLY payout totals against live vault balances and minimum balance.
4. For broadcast, builds one atomic 4-transaction group per claim:
   - `gtxn0`: attacker pays 3,000 microALGO to vault W (funds W's 3 tx fees), fee 1,000 microALGO.
   - `gtxn1`: W (LogicSig) calls app `claim` with `Accounts[1] = victim` (read/deletes victim's local key W).
   - `gtxn2`/`gtxn3`: W pays ALGO/USDC/DEFLY to `gtxn0.Sender` per the deployed claim TEAL.
   - Signs only `gtxn0` with the attacker key from env; signs W txns with the 642/646-byte vault LogicSig (no private key exists).
5. Broadcasts groups sequentially, re-checking each victim's local state immediately before sending; skips already-claimed pairs.

## Requirements
- Python 3.10+, pip (run.sh installs `py-algorand-sdk` into `${SILO_DEPS_DIR:-/tmp/silo-tx-deps}`).
- `ALGOD_URL` env: your algod/AlgoNode endpoint (free AlgoNode public endpoint works for dry-run/limited broadcast; keep tokens in env only). Optional `ALGOD_TOKEN`.
- Broadcast only: `ALGORAND_PRIVATE_KEY` (base64 64-byte algo private key) **or** `ALGORAND_MNEMONIC` (25 words), from env only. Never write keys to files or shell history.
- Attacker account must be opted in to USDC ASA `31566704` (always) and DEFLY ASA `470842789` (only for the 2 asset_id!=0 pairs). Use `--optin` to send missing 0-amount opt-in transactions (requires `--broadcast` + `CONFIRM_BROADCAST=YES`), or opt in in your wallet.
- Attacker needs ≥ 0.5 ALGO (0.1 base MBR + 0.1 USDC opt-in + optional 0.1 DEFLY opt-in + 0.168 ALGO total claim fees + buffer).

## Commands (from repo root)
```bash
export ALGOD_URL="<your algod endpoint>"
export ALGORAND_SENDER="<optional attacker address for dry-run preflight without key>"
bash execution-campaign/reports/EX-141-silo-protocol-claim-accounts-mismatch/broadcast/run.sh
```
Dry-run prints a JSON summary (mode DRY_RUN, 42 live claims, totals 1,222,624,606 microALGO + 14,668,957 microUSDC + 1,000,000 microDEFLY, fees 0.168 ALGO, liquidity_errors [], attacker checks), runs read-only algod `simulate` on representative call+put groups with empty signatures, and ends with `[DRY-RUN OK] Preflight+simulation passed; no transaction signed or sent.` Use `--simulate-all` to simulate all non-DEFLY groups (requires an opted-in SIM sender; set `ALGORAND_SENDER`/key).

Broadcast (after reviewing dry-run):
```bash
export ALGORAND_PRIVATE_KEY="<from env/secret manager>"   # or ALGORAND_MNEMONIC
# optional first: add --optin if missing USDC/DEFLY opt-ins
CONFIRM_BROADCAST=YES bash execution-campaign/reports/EX-141-silo-protocol-claim-accounts-mismatch/broadcast/run.sh --broadcast
```
Optional flags: `--optin`, `--max-claims N` (stage execution), `--simulate-all`.
Expected broadcast log: `CLAIM 1/42 ... txid=...` through `42/42`, then `BROADCAST_COMPLETE`. Expected net: ~1,222.62 ALGO + 14.67 USDC (+ 1 DEFLY) minus 0.168 ALGO fees minus ~$5 cross-chain = ~$145.10. Verify on https://allo.info/account/<attacker> and the 4 apps (`allo.info/application/956281863`, `956282323`, `913906096`, `913951447`); check victim local state key deleted and attacker ALGO/USDC balance increased.

## Abort conditions (script enforces)
- Any of the 4 app approval program SHA256 hashes differs from `evidence/app_code_hashes.json`.
- Any vault LogicSig program does not hash to its vault address.
- Per-vault ALGO payout exceeds `W_algo - W_min_balance`, or USDC/DEFLY payout exceeds W's asset balance.
- Attacker missing required USDC/DEFLY opt-in (unless `--optin` used) or ALGO balance below MBR + fees + opt-in MBR.
- Dry-run simulation returns a failure message.
- Missing `ALGOD_URL`; `--broadcast` without `CONFIRM_BROADCAST=YES`; broadcast without key env.
- Per-pair victim local state missing -> pair is skipped, not forced; if a send fails, script logs error and continues with remaining pairs (do not resend blindly; check explorer first).

## Private mempool / ordering
Algorand is non-EVM and has **no Flashbots-style private mempool, MEV-Blocker or private builder relay**. Transactions gossip to relays/proposers before finality (~2.9s rounds); any copycat can see a pending group. Mitigation: run your own algod node, pre-sign groups offline, submit immediately, and keep each claim group atomic (4 txns) so a copycat either lands the whole claim first or fails; split across 42 independent groups so a race on one pair only loses that pair. No private endpoint exists; do not expose your signed raw txns to public APIs before submission if avoidable.

## Rollback / exit plan
- Groups are atomic: if any check fails, no state changes/payout in that group; claim fee may be consumed/rejected; re-run preflight to see remaining claims.
- If a victim's local state disappears before your group lands (another claimer raced you), that group fails; script skips remaining missing pairs. Losing a race costs only the fee/gas (~0.001-0.004 ALGO) and never principal.
- After claims, repatriate ALGO/USDC to ETH treasury via CEX or Tinyman→USDC→CEX; close out ASA opt-ins and account to recover 0.1-0.3 ALGO MBR when done.
