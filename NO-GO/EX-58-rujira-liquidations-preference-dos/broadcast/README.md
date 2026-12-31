# EX-58 broadcast package — Rujira Liquidations preference DoS (THORChain `thorchain-1`, CosmWasm)

> **Verdict: NO-GO (`no_go`).** The bug is real on the exact deployed wasm (`code_id 211`,
> SHA-256 `aeeee4ce...d14`) and fresh `cargo test` reproduces it (`ZeroDebtTokens`/`NotFound`
> synchronously revert every `Liquidate`), but it is an **owner-only liquidation-freeze DoS**.
> It does **not** produce positive-net value for an unprivileged attacker: the borrower must own
> the account, arm the preference while `adjusted_ltv < 0.9`, and collateral exceeds debt at the
> liquidation threshold; abandoning the account loses collateral, and no third party can arm or
> seize another's account. Live pinned state has **0/505 accounts with preferences** and **3/505
> liquidatable** (all prefs empty, not attacker-owned; dossier's 23 fell to 3 by fresh pin). This
> package is complete and guarded so the path can be simulated/prepared; do not broadcast unless
> you knowingly accept economic loss / griefing risk.

## Constants / addresses (THORChain mainnet `thorchain-1`)

| Role | Address / value |
|---|---|
| `rujira-ghost-credit` (code_id 211, v1.0.5) | `thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt` |
| Wasm SHA-256 (expected) | `aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14` |
| Contract admin / code uploader | `thor1hmfsqvr4cyh02z6le3wej0v4y7l605zlxjw022` |
| `rujira-account` code_id | `69` (SHA-256 `88f40039...d1d328`) |
| `rujira-ghost-vault` code_id | `216` (`e1d03e99...81ff`), 30 vaults |
| Chain id | `thorchain-1` (Cosmos SDK; native gas `rune`, 8dp); pinned height `29200458` (2026-12-22T01:16:41Z) |
| Admin config | `liquidation_threshold=1`, `adjustment_threshold=0.9`, `liquidation_max_slip=0.3`, `fee_liquidation=0.01`, `fee_liquidator=0.005`, `fee_address=thor1jduxx...d575c0y` |
| Defaults | `THOR_RPC_URL=https://gateway.liquify.com/chain/thorchain_rpc`, `THOR_API_URL=https://gateway.liquify.com/chain/thorchain_api` |
| Explorer | https://www.mintscan.io/thor/address/thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt |

## Files

- `ex58_preference.py` — self-contained Python 3 stdlib guarded THORChain tx helper:
  preflight reads via Tendermint ABCI + REST; chain-id, code_id 211 hash, contract info, config,
  account ownership, empty preferences, LTV < 0.9, denom check; builds exact CosmWasm
  `MsgExecuteContract` JSON; pure-Python BIP39/BIP32 (m/44'/931'/0'/0/0), secp256k1 ECDSA
  (RFC6979), protobuf SignMode DIRECT tx signing; broadcast only with explicit gate + env key.
  No key/mnemonic is stored or printed. `--dry-run`/`plan`/`preflight`/`simulate` are read-only.
- `run.sh` — wrapper: defaults to `--dry-run`; supports `preflight|plan|--dry-run|simulate`;
  `--broadcast|broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND` + key env.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` (same gates).
- `messages.json` — exact CosmWasm execute JSON and alternative zero-balance Repay note.
- No `node_modules`/`__pycache__`; Python stdlib only.

## Environment variables (names only)

```
THOR_RPC_URL            # optional Tendermint ABCI RPC (default gateway.liquify.com/chain/thorchain_rpc)
THOR_API_URL            # optional Cosmos REST/ABCI gateway (default gateway.liquify.com/chain/thorchain_api)
THOR_ADDRESS            # sender/owner THOR address for read-only preflight (derived from key if key set)
THOR_ACCOUNT_ADDR       # ghost-credit account owned by sender; if omitted script queries owner accounts
THOR_REPAY_DENOM        # default "not-a-vault-denom" (BORROW NotFound); or registered denom with zero balance
THOR_GAS_LIMIT          # default 400000
THOR_FEE_RUNE           # default 0 (observed THORChain wasm execute tx with 0 fee/gas 100k in block 29200458)
THOR_MNEMONIC           # broadcast only (24-word Cosmos mnemonic); never stored/printed
THOR_MNEMONIC_PASSPHRASE# optional; default empty
THOR_DERIVATION_PATH    # optional; default m/44'/931'/0'/0/0 (THORChain coin type 931)
THOR_PRIVATE_KEY        # alternative broadcast-only 32-byte hex key (env only)
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND for broadcast
```

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Read-only preflight (no key needed; picks an owned account or set THOR_ACCOUNT_ADDR)
export THOR_ADDRESS="<your-thor-address>"
export THOR_ACCOUNT_ADDR="<your-ghost-credit-account-address>"
./run.sh preflight

# 2. Plan / dry-run (default; read-only; prints exact Execute JSON; no signing)
./run.sh --dry-run

# 3. Simulate mode (read-only; public gateway does not implement /simulate; prints preflight plan)
./run.sh simulate

# 4. Broadcast (guarded; ONLY if knowingly accepting NO-GO loss/griefing risk)
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export THOR_MNEMONIC="<mnemonic-from-env>"
./run.sh --broadcast
```

Expected preflight/plan output (pinned/live height; safe account example in
`../evidence/broadcast_preflight_safe_account.log`):
```
=== EX-58 Rujira ghost-credit preference arming (THORChain) ===
{
 "chain_id": "thorchain-1",
 "height": 29200596,
 "block_time": "2026-12-22T01:30:24...",
 "ghost_credit": "thor1ekkt...duyt",
 "code_id": 211,
 "code_hash": "aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14",
 "sender": "...", "account": "...", "account_owner": "...",
 "ltv": "0.000000007..."
 ...
}
Execute JSON message:
{"account":{"addr":"<your-account>","msgs":[{"set_preference_msgs":[{"repay":"not-a-vault-denom"}]}]}}
PLAN ONLY: no signing, no broadcast.
```
For an already-liquidatable account, preflight aborts:
`ABORT: account adjusted_ltv=1.577... >= adjustment_threshold 0.9; Account tx would fail CheckAccount (cannot arm while unsafe)`.
(see `../evidence/preflight_abort_liquidatable_account.log`).

Tx signing/protobuf was validated read-only: `/cosmos/tx/v1beta1/decode` accepted our
MsgExecuteContract tx (`../evidence/tx_decode_validation.json`); our SignDoc bytes verified a real
MsgExecuteContract transaction signature at block 29200458 (sender `thor1hxrf8...spx5`, True).

## Preflight checks and abort conditions (enforced in ex58_preference.py)

1. ABCI latest height; block header `chain_id == thorchain-1`.
2. Code ID 211 wasm SHA-256 equals `aeeee4ce...d14`; ghost-credit ContractInfo code_id 211;
   config `code_id=69`, `adjustment_threshold=0.9`, `liquidation_threshold=1`.
3. Account exists, `owner == sender`; `liquidation_preferences.messages` empty and order map empty;
   `adjusted_ltv < 0.9` (else `Account` → `CheckAccount` would revert; does not arm unsafe accounts).
4. Repay denom: if unregistered -> `BORROW.load` NotFound path; if registered -> account bank balance
   of that denom must be 0 (ZeroDebtTokens path). Otherwise abort.
5. Broadcast: `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, key env set, key-derived address matches
   `THOR_ADDRESS`/owner, on-chain auth account exists, chain id matches; no broadcast/sign in dry-run.

## Private mempool / front-running (non-EVM)

- **No private mempool exists on THORChain.** Cosmos SDK transactions gossip through validator
  mempools; there is no Flashbots-style private relay/bundle. `THOR_RPC_URL`/`THOR_API_URL` are
  node/LCD submission routes only.
- Mitigation: sign offline and submit directly to your own/trusted node; the critical action
  `SetPreferenceMsgs` is owner-only and changes only your own account's preference, so a copycat
  cannot replay or steal it; do not expose the tx or mnemonic. Keep tx timing private; fee/gas
  preflight; use a low-risk account. Non-atomic wait for liquidation threshold is the dominant gate
  and is not a race.
- Copycat analysis: another actor cannot arm your account (owner-only) and cannot change your
  preferences; they could only watch for your account to become liquidatable, but with the preference
  set their liquidation reverts anyway. No profitable MEV to steal.

## Cross-chain funding / exit (ETH treasury)

See `../evidence/funding_exit_routes.md` and `../evidence/routes_prices_fees.json`.
- ETH -> THORChain: THORChain native swap ETH (Ethereum inbound router
  `0xD37BbE...d7146` / vault `0xefe6...c205`, memo `=:THOR.RUNE:<thor1address>`) -> native RUNE;
  network `native_tx_fee_rune=native_outbound_fee_rune=0.02 RUNE`, ETH pool Available, halted=false;
  time ~20–40 min; exact liquidity fee/min not quoted (UNVERIFIED). Fallback: CEX ETH->RUNE
  withdrawal on THORChain network (KYC/fee unverified). RUNE is both the gas token and result.
- THORChain -> ETH: native RUNE MsgDeposit/swap memo `=:ETH.ETH:<eth_address>` or CEX RUNE->ETH;
  fee 0.02 RUNE + ETH outbound fee/gas (`gas_rate=15 gwei`, outbound_tx_size=100000) + pool fee;
  exact ETH outbound fee UNVERIFIED. **No positive proceeds exist** to repatriate (NO-GO).
- Minimum capital from ETH: ~$1 collateral + ~0.08–0.1 RUNE gas (~$0.04–0.05) ≈ **$1.04–1.05** if
  creating/funding a dust account; if already owning an account, arming costs gas only (~0.02 RUNE
  ≈ $0.009). Fits $500 budget, but expected net is negative/zero; worst-case loss = gas + collateral.

## Rollback / failure plan

- If `SetPreferenceMsgs` broadcast fails/reverts, state is unchanged (atomic tx); only gas/fee lost.
- The preference persists until the account owner clears/replaces it via `SetPreferenceMsgs`
  (owner-only): send `{"account":{"addr":"<acct>","msgs":[{"set_preference_msgs":[]}]}}` (empty list)
  via a wallet/script variant. Because `Account` ends with `CheckAccount < 0.9`, if the account is
  already unsafe the owner must also repay/add collateral in the same or prior action to clear it.
  This is a NO-GO griefing path; do not leave an unreviewed preference on an account you may later
  need to liquidate/close.
- If the account becomes liquidatable after arming, liquidation reverts until owner clears preference;
  owner can still `Account` actions only while safe (`<0.9`); if unsafe, owner must repay/clear via
  owner message? `Account` requires safe at end, so clear preference alone does not change LTV but
  `CheckAccount` would revert if LTV >=0.9? Actually clearing preference via Account still runs
  CheckAccount requiring <0.9, so if account is already unsafe and preference blocks liquidation,
  owner may need to use `Account` with Repay to restore safety while clearing preference; check
  code path. Note this as recovery caveat / avoid arming.
- Worst case loss: account collateral minus borrowed funds retained (on $1 dust example ~$0.37)
  + gas; no protocol funds or third-party principal directly accessible.
