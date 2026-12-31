# EX-154 — LazyFi reward double-claim — NEAR mainnet guarded package (NO-GO)

**Verdict: NO-GO (no_go).** The deployed contract bug is real and re-confirmed on the exact live
Wasm (`B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`), but there is **no valid unclaimed
backend-signed reward payload for an attacker-controlled account**, so the exploit cannot be
triggered permissionlessly. Expected net now = **$0**.

This folder exists so the path is auditable/reproducible if the missing trigger (a valid signed
payload whose `sender` field is the attacker's own NEAR account) is ever obtained. Do not expect
this package to produce profit without it. **No keys or secrets are shipped.**

## What the guarded script does

- Default `--dry-run`: reads live contract code hash at `app-rewards.lazyfi-wallet.near` (asserts
  `B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`), requires env `LAZYFI_DATA` + `LAZYFI_SIGNATURE`,
  checks payload schema (`<id>@<amount>@<token>@<sender>@<timestamp>`, 64-byte signature),
  requires `sender == NEAR_ACCOUNT_ID`, runs a `get_rewards` view call to reject invalid signatures
  (valid signature stops at `HostError(ProhibitedInView { predecessor_account_id })`), and prints
  the exact batch plan. It never signs or sends in dry-run.
- `--broadcast` requires **all** of: `--broadcast`, `CONFIRM_BROADCAST=YES`, `LAZYFI_DATA`,
  `LAZYFI_SIGNATURE`, `NEAR_ACCOUNT_ID`, `NEAR_PRIVATE_KEY` (env only; never printed). It sends
  ONE NEAR transaction with `BATCH_ACTIONS` (default 10) identical `get_rewards` FunctionCall
  actions (60 TGas each; ≤1000 TGas protocol gas limit) so all actions execute before any async
  `ft_transfer_callback` writes `claimed[data]`. Max actions at 60 TGas = 16; lower per-action gas
  can fit more (bounded by 1000 TGas).

## Files

- `lazyfi_double_claim.js` — Node 18+ guarded broadcaster (uses `near-api-js` only).
- `run.sh` — wrapper; default `node lazyfi_double_claim.js --dry-run "$@"`.
- `package.json` — `near-api-js` dependency (not vendored; run `npm install` locally).

## Exact commands

```bash
cd broadcast
npm install                       # installs near-api-js; no keys involved
npm run dry-run                   # prints BLOCKED with no payload env
# If you hold a valid payload for YOUR account:
NEAR_ACCOUNT_ID="<your-account.near>" \
LAZYFI_DATA="<id>@<amount_raw>@<token_account_or_near>@<your-account.near>@<timestamp>" \
LAZYFI_SIGNATURE="<64 comma-separated bytes>" \
node lazyfi_double_claim.js --dry-run

# Broadcast ONLY with explicit confirmation and env key (never paste into files):
CONFIRM_BROADCAST=YES NEAR_ACCOUNT_ID="<your-account.near>" \
LAZYFI_DATA="<...>" LAZYFI_SIGNATURE="<...>" NEAR_PRIVATE_KEY="ed25519:<...>" \
node lazyfi_double_claim.js --broadcast
```

Expected dry-run without payload:
```
preflight live block=<height> code_hash=B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr (matches)
BLOCKED: no LAZYFI_DATA / LAZYFI_SIGNATURE supplied.
```

## Contract / explorer links

- Contract: `app-rewards.lazyfi-wallet.near` (NEAR mainnet; code hash
  `B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`, 223,028-byte Wasm).
- Explorer: `https://nearblocks.io/address/app-rewards.lazyfi-wallet.near`
- RPC read example: `https://rpc.mainnet.fastnear.com` (no API key).

## Preflight / abort conditions

1. Missing `LAZYFI_DATA`/`LAZYFI_SIGNATURE` (the live blocker) → prints BLOCKED, exits 0 in dry-run;
   broadcast refuses.
2. Live code hash mismatch → abort.
3. Signature not 64 bytes, invalid ed25519 signature, sender field ≠ `NEAR_ACCOUNT_ID`, already
   claimed error, or view call returns a different failure → abort.
4. Batch gas > 1,000,000,000,000,000 gas (1000 TGas) → abort.
5. `--broadcast` without `CONFIRM_BROADCAST=YES`, `NEAR_PRIVATE_KEY`, or with both dry/broadcast → abort.

## Private mempool / ordering

NEAR has **no public mempool and no private relay / Flashbots equivalent**. Transactions are sent to
RPC nodes and forwarded to block producers; there is no general front-running market. The exploit is
one atomic transaction with N actions. A copycat cannot reuse the payload because the signed `data`
binds `sender` = your account and `get_rewards` requires `predecessor_account_id == sender_id`;
only the holder of your account key can submit it. If a copycat copied your signed transaction bytes,
it would be the same signed transaction (same payer/nonce); NEAR rejects duplicate/replayed nonce.
Worst case loss if a signed tx fails: gas only (~0.001-0.01 NEAR per tx, dust).

## Cross-chain funding / repatriation (ETH treasury; theoretical because NO-GO)

- ETH → NEAR: CEX route (Kraken/Coinbase sell ETH→NEAR, withdraw NEAR to attacker account; minutes;
  NEAR withdrawal/network fee small) or Wormhole WTT Ethereum→NEAR (Ethereum token bridge
  `0x3ee18B2214AFF97000D974cf647E7C347E8fa585`, 15–30 min guardians, source gas + NEAR fee).
- Gas token: NEAR is the native gas token; 0.05–0.1 NEAR (~$0.11–0.22) is ample for the batch tx.
- NEAR → ETH: CEX (deposit NEAR, sell NEAR/ETH, withdraw ETH; fixed ETH withdrawal fee) or Ref
  Finance swap NEAR→wrapped asset then Wormhole WTT NEAR→Ethereum (Wormhole supports NEAR; wrapped
  USDC/USDT/ETH routes; 15–30 min/under a minute depending asset). Exit costs on the theoretical
  ~$18 gross would be ~$1–2 via CEX; still profitable if trigger existed.

## Rollback / exit plan

Single transaction; either all N actions execute and you receive N×amount, or the tx fails/reverts
(no partial claim). If callbacks run, `claimed[data]` is set and the payload is burnt — do not send a
test action first with the same payload. Because no valid payload exists for an attacker account, the
only safe action today is **do not attempt** (and do not send funds to any address expecting profit).

## Evidence pointers

`../REPORT.md`, `../verdict.json`, `../evidence/live_state.json`,
`../evidence/poc_rerun.log`, `../evidence/calculations.json`,
`../evidence/api_dns_check.txt`, `../evidence/near_protocol_config.json`.
