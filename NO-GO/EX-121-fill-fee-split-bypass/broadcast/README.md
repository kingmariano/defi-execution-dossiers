# EX-121 broadcast package — Fill `pro_cpi` fee-split bypass (Solana)

> **Verdict: NO-GO · Category `no_go` (confidence HIGH).** The deployed Fill program (`E9LY...`) at fresh
> finalized slot **485539171** is byte-identical to the dossier ELF (`e677050909...`): `pro_cpi` only checks
> `caller == launch.creator` and its DLMM allowlist includes `claim_fee` and `swap`; a creator can therefore
> route launch-PDA quote tokens to its own base-token ATA instead of the 50/50 `claim_fees` split (fresh
> control: unpatched creator -> Custom(6000); fresh claim split 1001 -> 500/501). However **all live launch
> quote ATAs hold 0 raw quote tokens** (5 live launches; TINGLE/CA launch accounts closed/missing; all 7 quote
> accounts 0), so there is **no accrued fee pool to capture now**. Creating a new permissionless launch
> (`create_launch` on-chain IDL has only creator+mint signers; WSOL allowlisted) only yields fees from future
> third-party trading volume; modeled 0.1 SOL fees yields at most ~0.05 SOL platform share (~$3.01) and
> self-trading is net negative. `expected_profit_now_usd=0`, `max_profit_usd=0`, min dust launch rent
> ~0.03–0.05 SOL (~$2), below $500; no flashloan helps; not loopable.

## Addresses (Solana mainnet-beta)
| Role | Address |
|---|---|
| Fill program | `E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX` |
| Fill ProgramData | `AKGVtGewKqPMtUrRQtJnJbozN2c5XKPUSd6Ts4zNvcVY` |
| Upgrade/platform authority | `85ceP6DpgCvYaQjKHUtLcxtkxhXo88p3d1613du8W9M5` |
| DLMM Pro program | `dPro1D5wiqnGMH8vMDG23jh35btTHoWdyqXjqkqxe8n` |
| PadConfig | `2a647xB3RRRdmCaSGgs7YMhRJHwxwhd7SELs5u1Gmpfw` |
| QuoteAllowlist (WSOL included) | `4tx3anUTjQf8HaHVCXxWiLScWDAgDxY9KLEVorFkk8tr` |
| ENTRY launch / launch-quote ATA | `GoME5QFh3mndC27XWKpUMg4sQQocH8bknkx6Tg61Up7s` / `3ZsmF4zHJpz6MPHfnUi4Wu1yYDbC26e9ttLPDUnkdeo8` |
| On-chain IDL account | `Hy7t3kvtjocapckaBnKxJju7FfqQVNcoeDYuV7VAAXFm` |

Explorer: https://explorer.solana.com/address/E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX

## Files
- `fill_guard.py` — read-only preflight (epoch/Slot, ProgramData ELF hash, launch creators at offset 40:72, launch quote balances, allowlist hash) + guarded broadcast refusal. Dry-run never reads keys; broadcast reads `SOLANA_SECRET_KEY` or `PAYER_KEYPAIR` from env only (base58 or JSON array), never prints/logs it, and requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`. It aborts if program ELF changed or if attacker-owned accrued quote fees are 0 (current state).
- `run.sh` — default `--dry-run`; `--broadcast` delegates to guarded script with env gates.
- `submit.sh` — wrapper for `run.sh --broadcast` (identical gates).
- `tx_template.json` — unsigned template for the future `pro_cpi(claim_fee)+pro_cpi(swap)` path; **not broadcastable now** (0 accrued fees).
- `README.md` — this file.

## Env vars (names only — no secrets in files)
```
SOLANA_RPC_URL       # read/preflight RPC; for --broadcast must be explicitly set (e.g. your own/direct RPC)
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
SOLANA_SECRET_KEY    # broadcast only (keypair base58 or JSON byte array); never set for dry-run; never paste/commit
PAYER_KEYPAIR        # alternative env name for the same payer keypair
```
Dry-run commands (from `broadcast/`):
```bash
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"
./run.sh --dry-run
```
Expected dry-run output (abridged):
```
{"slot_finalized":4855...,"program":"E9LY...","program_elf_sha256":"e677050909...","program_elf_matches_dossier":true,
 "launches":[{"symbol":"PEEPEE","launch_exists":true,"creator":"FZwzs...","quote_raw_amount":0}, ...],
 "total_live_quote_fees_raw":0,"attacker_owned_accrued_raw":0}
DRY_RUN_OK_NO_BROADCAST: live accrued quote fees all launches = 0 ; verdict NO-GO while 0; no transaction sent.
```
Broadcast command (will abort at current state; never signs/broadcasts):
```bash
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export SOLANA_SECRET_KEY="<your-key-from-env>"   # needed only for eligibility check; never printed
./run.sh --broadcast
# -> ABORT: NO-GO - 0 accrued quote fees on attacker-owned launches; nothing to claim/swap. No transaction signed or broadcast.
```

## Preflight checks / abort conditions
1. `SOLANA_RPC_URL` present and reachable; `getMultipleAccounts` finalized returns accounts.
2. Fill program ProgramData ELF sha256 must equal `e677050909481b1d40982eddfa0ed993372988ba3d981f4cc8d216527fe7b0c5`; abort if changed/upgraded/fixed.
3. Launch creator bytes [40:72] must equal attacker pubkey, and launch quote token ATA raw amount must be >0 before any broadcast is allowed; currently 0 for all launches -> abort.
4. Dry-run rejects any secret env `SOLANA_SECRET_KEY`/`PAYER_KEYPAIR`; broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and explicit `SOLANA_RPC_URL`.
5. No signing/broadcast code is executed when eligibility is zero; keys are never printed.

## Private mempool / ordering (non-EVM)
Solana has **no general private mempool / Flashbots-style relay**; transactions propagate via TPU/gossip to the scheduled leader. Mitigation if this path ever becomes live (future accrued fees on an attacker-owned launch): build **one atomic transaction** containing `pro_cpi(claim_fee)` then `pro_cpi(swap)` (so fees cannot be sniped between steps); submit directly to your own/direct RPC or TPU; optional Jito bundle with tip (verify current endpoint/tip accounts before use); set a priority fee; monitor leader schedule; never split claim and swap. Current copycat surface: existing launches' launch quote balances are 0 and only each launch's creator can pass `pro_cpi` caller gate, so no third party can steal future fees from your launch; race applies only to general launch/trading volume, not to a live prize.

## Cross-chain funding / exit (reference only; not needed)
- ETH -> Solana reference route from prior EX-46 live LiFi capture (2026-12-22): LiFi diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` / Relay/NearIntents: 0.002 ETH ($2.972) -> 0.050573563 SOL, fee ~$0.0309 + L1 gas $0.0135, ~1 s; fallback Wormhole Portal, deBridge, CEX (KYC). **Fresh LiFi quote at capture 2026-12-24 returned HTTP 429 rate limit (UNVERIFIED fresh).**
- Solana -> ETH reference: LiFi GasZip `0.06 SOL -> 0.002298337388 ETH`, ~9 s, fee $0.0087 + gas $0.0031; uses native SOL as gas; fallback Wormhole/deBridge/CEX. Any roundtrip costs >$0 and live exit value is $0, reinforcing NO-GO.
- No SOL gas acquisition needed now because no tx broadcast; launch creation dust rent ~0.03–0.05 SOL estimate from observed launch-linked accounts.

## Rollback / exit plan
Not applicable while NO-GO: no transaction is broadcast and no funds are moved by this package. If a future creator-owned launch accrues fees and the guarded script is extended/approved: simulate against a fresh snapshot at the current slot, verify creator/launch quote balance, execute claim_fee+swap in one atomic tx, verify base-token ATA output, route/sell base token to SOL, and bridge SOL->ETH via GasZip or fallback. If the tx fails/reverts, loss is only Solana tx fee/priority fee (~5,000–50,000 lamports).
