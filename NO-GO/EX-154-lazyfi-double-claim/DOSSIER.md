# LazyFi — async claim-flag update lets one signed reward payload be paid repeatedly (NEAR)

## Summary

`app-rewards.lazyfi-wallet.near` (NEAR mainnet, code hash
`B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`, 223,028-byte Wasm) is LazyFi's reward-claim
contract. `get_rewards` accepts a backend-signed payload
`"<id>@<amount>@<token_account_id>@<sender_account_id>@<timestamp>"` plus a 64-byte ed25519
signature, verifies the signature against the public key stored in contract state, checks
`predecessor_account_id == sender_id`, and then schedules an asynchronous
`ft_transfer` (or native NEAR transfer) with a callback to `ft_transfer_callback`.

The **claimed** set (`LookupMap` keyed by the Borsh-serialised `data` string) is checked at
the start of `get_rewards` (`storage_has_key` in `f_wi`), but **it is only written inside
`ft_transfer_callback` after the token transfer promise resolves successfully** (`f_uj` ->
`f_vi`). `get_rewards` itself never reserves/marks the payload before making the
cross-contract call. Because NEAR cross-contract calls are asynchronous, a single transaction
with N `FunctionCall` actions to `get_rewards` (same `data` + `signature`) executes N times
before any callback can insert the claimed key. Every action passes the `has_key == false`
check and schedules its own payout, so one valid signed reward is paid N times.

This was reproduced against the **exact deployed Wasm** in a local NEAR sandbox: a batch of
10 `get_rewards` actions with one signed payload (`1000` raw token units) paid the attacker
`10,000` raw units out of the contract in a single transaction. A single-claim control marks
the payload and blocks an ordinary replay with `"Sorry you have already got your rewards"`.

## Protocol / chain / addresses

- Protocol: LazyFi (rebranded Ludero; DefiLlama `lazyfi`, Gaming, NEAR)
- Chain: NEAR mainnet
- Contract: `app-rewards.lazyfi-wallet.near` (sole protocol contract; parent
  `lazyfi-wallet.near` is an EOA and created only this subaccount)
- Code hash: `B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr` = base58(sha256(Wasm))
- Account owner (state): `app-rewards.lazyfi-wallet.near` (self-owned); one FullAccess key
  `ed25519:64hCijh1R96RqgxexoBx9iiLpo9Bcfy959tTqazWHSKq`; no upgrade/admin method exported
- Created: account block 84,917,966 tx `6pCPpxNGMttevmLbGdAEb9FYZEDr4DD3FVAMxmTXzu8x`
  (signer `lazyfi-wallet.near`); Wasm deployed block 84,918,002 tx
  `3dZxZRVB7vKMoamqh4ZAcpa7CyQ5SLKazPDTNPfZZCR7` (only deployment)
- Pinned state block: 230,371,132 (view_account/FT balances); code read at block 230,370,422
  (`view_code`, same hash; exported functions: `new`, `receive_near`, `ft_on_transfer`,
  `add_public_key`, `change_owner`, `get_owner`, `get_rewards`, `ft_transfer_callback`)
- Current account balance: `15,231,337,463,762,977,400,020,831` yoctoNEAR (15.2313 NEAR), of
  which 905,759 bytes storage locks `9,057,590,000,000,000,000,000,000` yoctoNEAR
  (9.05759 NEAR); **available liquid NEAR ≈ 6.1737 NEAR**
- ERC/NEP-141 balances at 2026-12-23 (NearBlocks v3): 19 tokens, including
  USDC.e `456,537` (0.456537), USDT.e `3,827,687` (3.827687), WBTC `829` (8.29e-6),
  GEAR `1e18`, NEKO `8,294,117.6470703`, JUMP `271.1966`, BLACKDRAGON
  `1.2e9` (24 dec), plus meme/spam tokens. DefiLlama TVL was $33.92 on 2026-12-21.
- Original DefiLlama adapter (commit `ea6172ba89`, deleted in `ca9a0728`):
  `sumTokens({owners:['app-rewards.lazyfi-wallet.near'], tokens:[USDC.e]})`
- Archived frontend (`app.lazyfi.gg/static/js/main.b0b1a9d3.js`) confirms the exact call:
  `REACT_APP_SC_ADDRESS_NEAR="app-rewards.lazyfi-wallet.near"`, backend
  `https://api.lazyfi.gg/api/v1` returns `{message, signature}`; frontend sends
  `get_rewards({data: message, signature: signature.split(",").map(Number)})`.

## Bug

Coupled state pair: **`claimed[data]` (LookupMap)** ↔ **outbound payout promise / token
balance**. Invariant: a signed payload may cause at most one payout. The mutation path
`get_rewards` reads `claimed[data]` (reverts with `"Sorry you have already got your
rewards"` if present) but does not write it; only the later asynchronous callback
`ft_transfer_callback` writes `claimed[data] = ()` after the transfer resolves
(`f_uj` calls `f_vi` only when the promise status is success). There is no in-flight /
nonce reservation, and NEAR transactions can contain multiple `FunctionCall` actions to the
same receiver. All N actions in one transaction (or multiple in-flight transactions before
callbacks) execute while `claimed[data]` is still absent.

### Code path (decompiled from deployed Wasm)

1. `get_rewards({data, signature})` wrapper deserialises input, rejects attached deposit,
   calls `f_tj(state, data, signature)`.
2. `f_tj` line 8 converts `signature` Vec<u8> to `[u8;64]` (error `"Signature should be a
   valid array of 64 bytes [13, 254, 123, ...]"`), line 11 base58-decodes
   `state.public_key` (`a + 52`), lines 25-51 perform ed25519 verification over the raw
   `data` string (`f_fl`; failure -> `"Sorry, invalid signature"`). Mutation tests confirmed
   every field of `data` is signed (changing id/amount/token/sender/timestamp/append all
   yield invalid signature).
3. `f_tj` line 56 splits `data` on `"@"`; field 3 must equal `predecessor_account_id`
   (line 62-71; failure -> `"Sorry only you can claim your rewards"`).
4. Line 72 `if (f_wi(a, b)) goto B_d;` - `f_wi` Borsh-serialises the whole `data` string and
   calls `f_si` -> `f_at` -> `env_storage_has_key` (read-only membership check). If present
   -> `"Sorry you have already got your rewards"`.
5. Lines 73-78 parse field 4 timestamp (u64), field 1 amount (u128), field 2 token
   AccountId; check token is valid / `"near"` (error `"The token address is incorrect"`).
6. Lines 82-161 build and schedule the payout: token branch calls `ft_transfer` on the
   token contract with `receiver_id = predecessor_account_id` then `.then` calls
   `ft_transfer_callback` on `current_account_id`; `"near"` branch attaches a native
   `TRANSFER` action plus the same callback.
   The only storage write in the entire flow is in `ft_transfer_callback`:
   `f_uj` line 8639 calls `f_vi(state, data)` -> `f_pi` -> `env_storage_write` **only after**
   the transfer promise succeeds. Nothing writes the key before the promise.
7. Because a NEAR transaction may carry multiple `FunctionCall` actions to the same
   receiver, `alice.batch(rewards).functionCall('get_rewards', args).functionCall('get_rewards',
   args)...transact()` executes every action in order in one block before any callback
   receipt returns. Each sees `storage_has_key(data) == false` and emits a `claim_reward`
   event and a payout promise.

### Signature-schema checks performed during audit (mainnet read-only)

- Valid historical mainnet payload from tx `Er1kBMT5tf3nt8PqFec3YFYDaxsqgrwU7eQtJeVyq4Dt`
  (`data = "2785@749000000000000000000@gear.enleap.near@fluffyflamingo.near@1719132445"`)
  passed the ed25519 check in `call_function` view (stopped at
  `ProhibitedInView { predecessor_account_id }`), proving the signature is over the whole
  `data` string.
- Mutating id, amount, token, sender, timestamp, appending bytes, or truncating each returned
  `"Sorry, invalid signature"`.
- Replaying the same historical payload after a successful claim returns
  `"Sorry you have already got your rewards"` (claimed key works after callback).

## Before / after state (PoC, exact deployed Wasm)

Setup: local `near-workspaces` sandbox (`/tmp/opencode/near`, near-sandbox 2.15.0), deploy the
exact 223,028-byte Wasm at `rewards.test.near`, self-call `new()`, add a locally generated
ed25519 backend public key via `add_public_key`, deploy a mock NEP-141 token, mint
`1,000,000,000` raw units to `rewards`. Model change: mainnet already has a backend key
installed before ownership was renounced; the PoC generates its own backend key so it can
sign a payload. Token, amount, signature verification, sender check, map check, promise
construction, callback, and claimed-map insertion are all the deployed Wasm logic.

Control (single claim, id=1 amount=1000):

| | alice (attacker) | rewards contract |
|---|---:|---:|
| before | 0 | 1,000,000,000 |
| after `get_rewards` once | 1,000 | 999,999,000 |
| replay same payload | reverts `"Sorry you have already got your rewards"` | 999,999,000 |

Exploit (batch of 10 `FunctionCall` actions with the SAME id=2 payload, gas 60 TGas each):

| | alice (attacker) | rewards contract |
|---|---:|---:|
| before batch | 1,000 | 999,999,000 |
| after batch of 10 | **11,000** (+10,000) | **999,989,000** (-10,000) |
| replay after callbacks | reverts `"Sorry you have already got your rewards"` | 999,989,000 |

All 10 receipts log
`EVENT_JSON:{"standard":"lazify","version":"1.0.0","event":"claim_reward","data":{"token_id":"ft.test.near","amount":"1000","msg":"2@1000@ft.test.near@alice.test.near@1","sender":"alice.test.near"}}`.
A second local test (`test_claim2.js`) repeated the same pattern with 10 actions and drained
10×1000 raw units from a 100M balance, and separately confirmed the `"near"` token branch
pays `2 × 1 NEAR` for a batch of 2 actions using the same signed `near` payload.

## Economics

- Attacker net positive: each action pays `amount` signed in the payload from the contract's
  own NEAR/FT balance to the attacker (sender_id must be attacker's account). Gas cost on
  NEAR is tiny (~0.001-0.01 NEAR per action); a batch can include up to the transaction
  prepaid-gas limit (1,000 TGas; 10 actions at 60 TGas fit, and lower gas per action allows
  more) and each action multiplies the signed amount.
- Maximum extractable per payload = `min(contract token balance, N_actions × signed amount)`,
  bounded by the contract's holdings: ~6.17 liquid NEAR and the 19 FT balances above. For
  example, a signed payload for a token whose balance covers `X` can be replayed `floor(Y/X)`
  times in one transaction until the contract balance `Y` is exhausted. Using separate
  transactions requires the callback not yet committed; a single transaction needs no timing
  race because all actions execute before the callback.
- Trigger/gate (exact): the attacker must hold **one valid unclaimed backend-signed payload
  for an account they control** (`data` + ed25519 `signature`). In normal operation the LazyFi
  backend API (`https://api.lazyfi.gg/api/v1`, dead/DNS 2026) signed such payloads for users
  claiming campaign rewards; historical on-chain transactions expose the payload format and
  signatures, and failed/never-claimed transactions (e.g. `get_rewards` failures where the
  payload was valid but execution reverted before callback) can remain unclaimed for the
  account owner. The attacker cannot forge a new signature, change sender/amount/token in an
  existing signature, or use another user's payload (predecessor check); the exploit is the
  unbounded reuse of one valid payload and is immediately exploitable by any reward-eligible
  account once it has that payload. Because the frontend/API are dead in 2026 and the
  contract owner/backend key are not public, realising it on mainnet now requires an
  unclaimed valid payload for an attacker-controlled account (conditional on that
  off-chain/historical artifact).

## Risks / mitigations

- Ed25519 signature check and field binding are sound; no signature forgery or cross-field
  tampering was found.
- `ft_transfer_callback` enforces `predecessor == current_account_id`; cannot be called
  directly by an attacker.
- `add_public_key` / `change_owner` require `predecessor == owner`, and owner is the contract
  account itself; only the existing full-access key holder can change state.
- `ft_on_transfer`/`receive_near` only accept/log deposits; no withdrawal path.
- The fixed implementation must mark the claimed key **before** scheduling the transfer
  (or use an in-flight/commitment state) and roll it back only on a failed transfer.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/poc
NODE_PATH=/tmp/opencode/near/node_modules node poc_double_claim.js
# expected tail:
#   OK   batch 10 x get_rewards with same id=2 payload (60 TGas each)
#   alice delta = 10000n rewards delta = 10000n
#   EXPLOIT CONFIRMED: one signed payload paid 10 times = 10000 raw units
#   OK   replay same payload after batch callbacks -> Sorry you have already got your rewards
```

Artifacts:

- `research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/poc/poc_double_claim.js`
- `research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/poc/test_claim2.js`
- `research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/poc_double_claim.log`
- `research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/app-rewards.wasm`
  (sha256 base58 `B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`, matches mainnet `view_code`)
- `research/campaigns/remaining-defi-categories/waves/wave_23/work/lazyfi/evidence/app-rewards.dcmp`
  / `f_tj.dcmp` (decompiled deployed Wasm) and `fts_app.json` (19 NEP-141 balances at pin)
- `research/campaigns/remaining-defi-categories/addresses/lazyfi.json`
