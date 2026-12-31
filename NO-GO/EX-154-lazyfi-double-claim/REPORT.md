# EX-154 — LazyFi — NEAR

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:05:38Z / NEAR height **230532365** (state read at header 230532363 `5CqQ7g6NrKycCtwt6fsBgUVTHvRDJtgAD24RH7C2U3VB`)
**Dossier:** `extractables/conditional/EX-154-lazyfi-double-claim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed LazyFi reward contract `app-rewards.lazyfi-wallet.near` (code hash
`B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr`, 223,028-byte Wasm, unchanged) still has the async
claim-flag bug: `get_rewards` schedules an NEP-141/native payout and marks `claimed[data]` only in the
later `ft_transfer_callback`. Re-running the exact-deployed-Wasm sandbox PoC confirmed one signed
payload pays **10×** (`10,000` raw units) in one batched transaction, while a single claim then replay
is blocked. **However, the exploit is not executable now:** an attacker needs a valid backend-signed
payload whose signed `sender` field is an attacker-controlled account; the backend API
`api.lazyfi.gg` is DNS-dead, the ed25519 signature covers all five fields (every mutation returns
`Sorry, invalid signature`), all 33 historical payload senders are existing accounts (not attacker
controlled), and contract ownership/key cannot be changed without the contract's own full-access key.
Expected net now = **$0**. Conditional ceiling if a valid payload for the attacker were supplied:
liquid NEAR 6.173747 NEAR ≈ **$13.53** gross (plus up to $18.22 gross across all liquid tokens).
**NO-GO — trigger (signed payload) cannot be manufactured or obtained permissionlessly.**

## 1. Dossier re-derivation against live state

- **Chain/account:** NEAR mainnet, `app-rewards.lazyfi-wallet.near`. Fresh `view_account` at state
  header 230532363: amount `15231337463762977400020831` yoctoNEAR (15.231337463762977400020831 NEAR),
  `storage_usage=905759` bytes → storage lock `905759×10^19 = 9.05759 NEAR`, **liquid 6.1737474638
  NEAR**; live `view_code` returns hash `B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr` = SHA-256 base58
  of the 223,028-byte Wasm (`sha256 hex 969ed41a68b476056501dd696d4f18889a6639e5c57afa0418204b81593459d3`),
  matching dossier evidence Wasm. `view_access_key_list`: one `FullAccess` key
  `ed25519:64hCijh1R96RqgxexoBx9iiLpo9Bcfy959tTqazWHSKq`; `get_owner()` = `"app-rewards.lazyfi-wallet.near"`
  (self-owned). Live raw reads: `evidence/live_state.json`, `evidence/raw_view_code.json`.
- **Deployed exports / guards:** `new` view call returns `HostError(ProhibitedInView { predecessor_account_id })`
  (private/self-init check; cannot reinitialize); `add_public_key` / `change_owner` require
  `predecessor == owner` = contract account itself (only existing full-access key can call);
  `ft_transfer_callback` requires predecessor == current account; `receive_near`/`ft_on_transfer`
  only accept deposits. No upgrade path.
- **Bug path in deployed Wasm (re-verified):** `get_rewards({data, signature})` deserialises `data`
  as `"<id>@<amount>@<token>@<sender>@<timestamp>"`; `f_tj` checks signature length 64, base58-decodes
  stored `public_key`, verifies ed25519 over the raw `data` string (`f_fl`), then parses fields and
  checks `sender == predecessor_account_id`; it reads `claimed[data]` via `storage_has_key` (`f_wi`)
  and reverts `"Sorry you have already got your rewards"` if present. It then builds an `ft_transfer`
  (or native `TRANSFER` for `"near"`) promise with `.then` callback `ft_transfer_callback`. The only
  write to `claimed[data]` is in `ft_transfer_callback` after promise success. Multiple `FunctionCall`
  actions in one NEAR transaction all execute on the old state before callbacks resolve.
- **Fresh sandbox re-run (exact live Wasm):** `evidence/poc_rerun.log` — single claim id=1 amount=1000
  pays 1000 and replay panics `"Sorry you have already got your rewards"`; batch of 10 `get_rewards`
  actions with the same unclaimed signed payload pays `10,000` raw units from 1,000,000,000 mock
  balance and replay after callbacks is blocked. PoC is a model only for the backend key (mainnet
  already has its backend key installed; attacker cannot add one on mainnet).
- **Live signature/field-binding checks (`evidence/live_state.json`):** valid historical mainnet
  payload `2785@749000000000000000000@gear.enleap.near@fluffyflamingo.near@1719132445` passes signature
  verification and stops at `HostError(ProhibitedInView { method_name: "predecessor_account_id" })`
  in view. Mutating id, amount, sender, timestamp, or appending a byte each returns
  `HostError(GuestPanic { panic_msg: "Sorry, invalid signature" })`. Therefore attacker cannot alter
  a historical payload to their own sender/account.
- **Trigger check:** `api.lazyfi.gg` and `app.lazyfi.gg` are DNS-dead on 2026-12-24
  (`evidence/api_dns_check.txt`). All 33 unique historical sender accounts appearing in the dossier's
  100 get_rewards receipts and sample payloads exist on-chain (33/33 present, none deleted;
  `evidence/live_state.json`). No valid unclaimed signed payload for an attacker-controlled account
  exists. We cannot forge ed25519, change sender, or use another account's payload (`predecessor`
  must equal sender).
- **Live balances:** 19 NEP-141 tokens at dossier pin match fresh `ft_balance_of` calls exactly:
  USDT.e `3827687` (3.827687), USDC.e `456537` (0.456537), WBTC `829` (0.00000829 ≈ $0.402),
  GEAR `1e18` (1.0), NEKO `8294117647070300000000000` (8.294), plus spam/unpriced tokens
  (BLACKDRAGON, LONK, PURGE, JUMP, etc.); all raw values in `evidence/live_state.json`. Native liquid
  NEAR is the dominant liquid asset.

### Difference table (dossier vs live)

| Dossier claim | Live observation (2026-12-24) | Reconciliation |
|---|---|---|
| Code hash `B8xd...` / 223,028-byte Wasm at block 230,370,422 | Same hash/size at header 230,532,363 (`view_code` sha verification true) | Unchanged; one deployment, no upgrade |
| Account 15.231337463762977400020831 NEAR; storage 905,759 → ~6.1737 liquid NEAR | Exact same amount/storage; liquid `6173747463762977400020831` yocto = 6.1737474638 NEAR | No state change |
| 19 FT balances at 2026-12-23 | All 19 live `ft_balance_of` results match dossier raw balances exactly | No drain/change |
| Replaying a successfully claimed historical payload returns `"Sorry you have already got your rewards"` | In `call_function` view, the same payload returns `HostError(ProhibitedInView { predecessor_account_id })` because predecessor read occurs before the claimed check in view context | Not a contradiction for real calls/sandbox; view cannot exercise predecessor-dependent claimed check; sandbox replay is blocked |
| Conditional on one valid unclaimed payload for attacker account; API dead in 2026 | API DNS dead confirmed; 33/33 historical senders exist; all field mutations invalid signature; owner=self, one FullAccess key | **Blocker confirmed:** no permissionless trigger |
| Model PoC adds own backend key in sandbox | Mainnet key already installed; attacker cannot call add_public_key (owner=self) and no private key | Sandbox only proves bug mechanics, not mainnet trigger |
| Vestige/other prices not in dossier | NEAR $2.191475865 (Llama 2026-12-24), BTC $48,463.19 | Used for conditional ceiling only |

## 2. Cross-chain funding and repatriation (ETH treasury; theoretical — NO-GO)

- **ETH → NEAR:** Primary route CEX (Kraken/Coinbase sell ETH→NEAR, withdraw NEAR to attacker account,
  1–5 min; NEAR withdrawal/network fee small, UNVERIFIED exact); fallback Wormhole Wrapped Token
  Transfers Ethereum→NEAR (Ethereum token bridge `0x3ee18B2214AFF97000D974cf647E7C347E8fa585`, NEAR
  core/token bridge Wormhole contracts; 15–30 min guardians; source gas + NEAR fee) or Ref Finance
  swap. Gas token is NEAR itself; 0.05–0.1 NEAR (~$0.11–$0.22) covers the batch tx.
- **NEAR → ETH:** CEX deposit NEAR, sell NEAR/ETH, withdraw ETH (fixed ETH withdrawal fee ~$0.3–1,
  UNVERIFIED exact); or Ref Finance swap NEAR to a Wormhole-supported wrapped asset (e.g. wrapped
  NEAR/wrapped ETH/USDC route) and Wormhole WTT NEAR→Ethereum (under a minute to 15–30 min depending
  chain; source fee + destination ETH gas). **No route is executable because the on-chain trigger is
  missing**; theoretical net on any hypothetical drain would be ~$17–18 after ~$1 costs.
- **Minimum:** only dust gas if trigger existed; no principal. **Fallback captured above.**

## 3. Private mempool / front-running

NEAR has **no public mempool and no private relay / Flashbots equivalent**; transactions are sent to
RPC nodes and forwarded to block producers. The exploit is a single atomic transaction with N identical
`get_rewards` FunctionCall actions. Copycats cannot reuse the payload: the ed25519 signature covers
the `sender` field and `get_rewards` requires `predecessor_account_id == sender_id`, so only the holder
of the sender account key can submit it. A copycat seeing the signed tx bytes cannot re-sign for their
own account; duplicate nonce/replay is rejected by NEAR. Worst-case loss if a tx fails is gas dust
(~0.001–0.01 NEAR). No private RPC existence; mitigation = direct RPC submission + single atomic tx.

## 4. Flashloan feasibility (all hypotheses tested)

1. **Atomic flashloan of required asset:** Not needed — exploit pays the caller from the contract; no
   principal or token purchase is required. Only gas ~0.01 NEAR ($0.02) is needed; no flashloan lender
   is required or used (NEAR has no Aave/Balancer/EVM-style flashloan in this path). Even if a NEAR
   flashloan existed, fee > 0 would only reduce dust profit; capital is dust so unnecessary (exact
   numbers: gas ≈ 0.00143 NEAR per historical get_rewards tx from `tx_one` receipt; batch dust
   ~0.005–0.02 NEAR).
2. **Acquisition-only flashloan:** Not applicable — no token/position must be acquired; payout is
   pushed by the contract.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT token exists or is needed.
4. **Flashloan + collateralized loop:** Not applicable — no collateral or loop.
5. **Cross-chain / non-atomic variant:** Not needed; the bug is a single-transaction atomic batch on
   NEAR. The only missing input is an off-chain signed payload; a cross-chain flashloan cannot obtain
   or forge it.
6. **Final determination:** **unnecessary (gas dust); trigger impossible** — `flashloan_feasible=false`,
   provider `"none"`, fee USD 0. Not a capital-gated finding.

## 5. Minimum capital and loopability

- **All-in minimum (conditional on payload):** 0.1 NEAR account storage/existence (~$0.22) already
  required for any NEAR account + ~0.01–0.05 NEAR gas (~$0.02–$0.11) + optional 0.00125 NEAR FT
  storage deposit if claiming a token (dust); practical min capital if starting from ETH via CEX/bridge
  ~$1–2 (below $500). **Current executable minimum is undefined/infinite** because no payload exists;
  expected net now $0.
- **Loopability:** A single valid payload can be replayed N times inside one transaction before the
  callback writes `claimed[data]`; batch max is bounded by protocol gas_limit 1,000 TGas
  (`evidence/near_protocol_config.json`: `gas_limit=1000000000000000`, protocol v89) and action count;
  at 60 TGas/action ≈ 16 actions; lower gas/action can fit more (gas used per get_rewards in historical
  receipts ≈ 10–15 TGas, so ~60–90 actions theoretically; max prepaid gas 1,000 TGas). After callbacks
  resolve the payload is marked claimed and cannot be looped again. No multi-block maturity. Events
  repeated in same tx only.
- **Maturity:** 0 days; no lock.

## 6. Maximum profit and siblings

- **Current max extractable now = $0** (trigger unavailable). **Conditional ceiling:** native liquid
  NEAR `6.1737474638 × $2.191475865 = $13.5296` gross (single payload with token `"near"` and amount
  ≤ contract balance; e.g. 0.1 NEAR × 62 actions within gas limit; less gas ~$0.1–$0.3 and CEX/bridge
  exit ≤$1 → ~$12.2–$13.4 net). All liquid tokens gross: liquid NEAR $13.53 + USDT.e $3.8277 +
  USDC.e $0.4565 + WBTC $0.4018 + unpriced/spam (GEAR 1, NEKO 8.29, etc; not valued) = **~$18.22
  gross** if multiple valid payloads were supplied. No observable DEX exit needed for accounting here
  because NO-GO; USDT.e/USDC.e/WBTC on NEAR have deep Ref Finance/bridge liquidity.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| LazyFi rewards contract | NEAR | `app-rewards.lazyfi-wallet.near` (code hash B8xdABd7dZeszDfHbetRAptUXo1ch38FJEmGz7Mp7BJr) | 6.1737 liquid NEAR + $4.69 liquid stables/WBTC (gross ~$18.2) | $0 now; ~$13.5 conditional native NEAR | Live; bug present; no attacker payload | `evidence/live_state.json`, `evidence/poc_rerun.log` |
| Parent / other accounts | NEAR | `lazyfi-wallet.near`, `lazyfi.near`, `ludero.near` | EOAs/no code | $0 | Not vulnerable | dossier address scan; fresh code check |
| Other chains / same code | — | 0 deployments | — | $0 | No other chains in DefiLlama adapter/frontend; single code hash | `addresses/lazyfi.json`, pocs/INDEX.csv |
| Prior EX overlap | — | pocs/INDEX.csv only EX-154; no EX-01…83 report mentions LazyFi | — | — | No duplicate | `pocs/INDEX.csv`, reports grep |

- **Cap on total:** contract balances above; largest single payload limits native NEAR to
  6.173747 NEAR; no siblings discovered. **Arithmetic:** 15.2313374637629774 − 9.05759 =
  6.1737474638 NEAR; ×$2.191475865 = $13.5296; +3.827687 USDT.e +0.456537 USDC.e +0.00000829×$48,463.19
  WBTC ($0.4018) = $18.2156 gross.

## 7. Timing, locks and maturity

- No gate/epoch/oracle: claim can be executed any time by an account holding a valid signed payload and
  matching `sender == predecessor`. Next gate: none controllable by attacker.
- Locks > 24 h: none. Maturity 0. The only timing/race detail: all N actions in one tx must execute
  before `ft_transfer_callback` writes `claimed[data]`; batch in one atomic transaction, no wait.
- Dated calendar: **N/A** — at T0 blocked on off-chain signed payload; if that artifact is supplied,
  T0 preflight → T1 single tx batch → T2 payout/liquid exit → T3 CEX/bridge to ETH (same day).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Trigger unavailable: no signed payload for attacker; API DNS-dead | H | H | Do not proceed; requires off-chain historical artifact for your own account (none exists in public state); only valid flip condition | Complete blocker; expected profit $0 |
| Signature/field binding: cannot forge/alter payload; sender bound | L (for bypass) | H | Confirmed live: all mutations return invalid signature; predecessor must equal sender; 33/33 historical senders exist | None on public path |
| Contract admin/upgrade: owner/key can change state | L | H | owner=self, one FullAccess key held by protocol; add_public_key/change_owner predecessor==owner; no admin method exported | Protocol owner could fix/upgrade via own key; irrelevant to attacker |
| Smart-contract logic: callback marks claimed late | Confirmed | H (if payload) | Batch N actions in one tx before callbacks; gas within 1000 TGas | If payload already claimed, tx fails with claimed error; state cannot be inspected via view without predecessor |
| Execution: RPC/nonce/failed batch; wrong predecessor | L | L | Preflight view signature check; single tx atomic; gas ≤1000 TGas; stop if invalid signature | Gas dust ≤0.02 NEAR (~$0.04) |
| MEV/copycat | L | L | No public mempool; sender-bound signed data and nonce; direct RPC | Copycat cannot redirect; same-sender duplicate nonce rejected |
| Bridge/exit: NEAR→ETH route delay/fee | M (if executed) | L | CEX fallback (Kraken/Coinbase NEAR/ETH) or Wormhole NEAR→Ethereum; tiny size | Only conditional profit at risk; not reached |
| Regulatory/legal: unauthorized claim/exploit | M | M | Read-only analysis; user decides; no broadcast performed | Legal risk remains |
| Counterparty: protocol key/API dead | H | H | Already confirmed API dead; contract backend key private | Trigger impossible |
| Token behavior: FT token storage opt-in, spam assets | M | L | Only target liquid native NEAR in single-payload case; FT opt-in costs dust; ignore spam tokens | Unpriced spam value $0 |

**Worst-case loss:** $0 at current state if not attempted; if attempted with an invalid/nonexistent
payload, gas only ~0.001–0.02 NEAR (<$0.05) plus ~$1 if bridging seed to NEAR unnecessarily — do not
send funds expecting profit.

## 9. Execution package

- `broadcast/lazyfi_double_claim.js` (Node 18+, `near-api-js` dependency in `package.json`; not
  vendored): default `--dry-run` checks live code hash, validates payload schema/64-byte signature,
  requires `sender == NEAR_ACCOUNT_ID`, runs view `get_rewards` to reject invalid signatures, prints
  BLOCKED when no payload; never signs/sends in dry-run. `--broadcast` requires **all** of
  `--broadcast`, `CONFIRM_BROADCAST=YES`, `NEAR_PRIVATE_KEY`, `NEAR_ACCOUNT_ID`, `LAZYFI_DATA`,
  `LAZYFI_SIGNATURE`; reads key from env only, never prints/writes keys; builds ONE tx with
  `BATCH_ACTIONS` (default 10) FunctionCall actions (`60 TGas` each; checks ≤1000 TGas).
- `broadcast/run.sh` wrapper; `broadcast/README.md` exact commands/env names/addresses/explorer links/
  abort conditions/private mempool note/rollback/exits.
- Verified dry-run now: `NODE_PATH=<near-api-js> node lazyfi_double_claim.js --dry-run` →
  `preflight live block=230533981 code_hash=B8xd... (matches)` / `BLOCKED: no LAZYFI_DATA / LAZYFI_SIGNATURE supplied.`
- Preflight expected/abort: code hash mismatch, bad signature length, invalid signature, sender
  mismatch, already claimed, gas > 1000 TGas, missing env/confirmation → abort. No broadcast performed.
- Rollback: single tx is atomic; if succeeds payload is burnt/claimed; do not send a test with the same
  payload; if fails nothing changes except gas. Exit plan: native NEAR/FTs → CEX or Ref+Wormhole to ETH.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blocker: **no valid backend-signed reward payload exists for an
attacker-controlled account.** `api.lazyfi.gg` is DNS-dead; ed25519 binds id/amount/token/sender/
timestamp (all mutations invalid); 33/33 historical senders are existing third-party accounts; owner is
the contract itself with one protocol-held FullAccess key, so attacker cannot install a key or forge a
payload. The bug is real and reproduced on the exact deployed Wasm (10× payout in sandbox), and if a
valid payload for the attacker's own account were supplied the conditional upside would be substantial
(native liquid NEAR ~$13.5 gross / up to ~$18.2 all liquid; net ~$12–17), which **would flip the
verdict to GO** after a fresh preflight and gas funding. Expected net now = **$0**. Confidence HIGH.
Parent caveat: do not package as executable; label conditional trigger unobtainable. Only authored
files listed in `verdict.json`.

## 11. Evidence index

- `evidence/live_state.json` — fresh NEAR status/block header, view_account (amount/storage),
  view_access_key_list, view_code metadata hash/size (full code in `raw_view_code.json`), call_function
  get_owner/new/get_rewards valid+mutation results, all 19 FT balances, 33/33 historical sender
  existence, market prices.
- `evidence/raw_view_code.json` — raw `view_code` response with full 223,028-byte live Wasm base64.
- `evidence/poc_rerun.log` — fresh rerun of exact-deployed-Wasm double-claim sandbox PoC (10× payout,
  replay blocked).
- `evidence/calculations.json` — liquid NEAR, storage lock, FT units, max conditional values, code hash.
- `evidence/near_protocol_config.json` — protocol v89 gas_limit 1,000,000,000,000,000.
- `evidence/api_dns_check.txt` — live DNS failure for api.lazyfi.gg/app.lazyfi.gg.
- `evidence/compute_economics.py` — calculation script.
- `UNVERIFIED`: historical claimed-set membership for payloads beyond sampled ones cannot be read via
  `call_function` view (predecessor prohibited); irrelevant because sender binding blocks attacker use.
  Exact NEAR→ETH CEX/bridge fees not live-quoted (no execution path).
