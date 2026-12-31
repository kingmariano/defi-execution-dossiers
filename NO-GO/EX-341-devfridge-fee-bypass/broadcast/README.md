# EX-341 broadcast package — DevFridge claim buyback fee bypass (Solana) — NO-GO

**Verdict: NO-GO (`no_go`, confidence HIGH).** The deployed DevFridge program does accept a
caller-supplied Jupiter v6 route with only a `min_pasta_out >= 1 PASTA` floor, and the
exact-ELF LiteSVM test reproduces 100% recovery of the 2% fee on the attacker's **own**
lock. But that is not external extraction: the attacker is the depositor and gets back at
most their own principal (98% remainder + 2% fee routed to the attacker's own LP), while
burning >=1 PASTA and paying pool/transaction setup. PASTA is **not tradable** on Jupiter
(`TOKEN_NOT_TRADABLE`) and has **0 DexScreener pairs**, so the burned PASTA cannot be
acquired/valued and there is no exit market. Existing non-PASTA locks belong to other
depositors and cannot be claimed by an outsider (signer + depositor binding; exact-ELF
negative control passes). Expected net USD is **$0** (attempt costs negative).

## What this package does

- `devfridge_guard.py` — chain-native Solana preflight and guarded transaction builder.
  Default `--dry-run` reads live slot/epoch, verifies the ProgramData ELF hash, queries
  Jupiter/DexScreener for PASTA tradability, and prints `verdict=NO-GO` + blockers.
  With `--depositor/--mint/--lock-id` it derives the lock/vault/burn/fee/pasta ATAs, builds
  the `claim` instruction, and runs read-only `simulateTransaction` (no signature checked,
  no funds moved). Broadcast is double-guarded and requires key material only from env.
- `run.sh` — dry-run default; `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES` **and**
  `ALLOW_UNPROFITABLE_BROADCAST=YES` (NO-GO reproduction only).

## Live addresses (Solana mainnet-beta, pinned slot 487,665,072; epoch 1128)

| Item | Address |
|---|---|
| DevFridge program (BPFLoaderUpgradeable) | `9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6` |
| ProgramData | `EaQ6fQFEabtVYMYvbnToKVpUxaZHbQvaTDyewLKALPzo` |
| Upgrade authority (single key) | `7rXYtcws1sHW5Hhgx79AeMQYGfTtREzyvWq63FVpSyUY` (upgrade slot 465,269,564) |
| PASTA mint (Token-2022, 6 dec) | `39kMeX4HVRW9qbbiHSPbRQ9xeXUF18GrNP6gL61Ppump` |
| Burn PDA | `6PQhfXQNnqrau7EKjFxrH6xwX3uv97RMsx62LmKBmT9m` |
| Burn PASTA ATA | `B695YZAxGf49UQv7SBtmFa6u6QKG3EA7kA7zNFhqu9cF` (balance 0) |
| Jupiter v6 | `JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4` |
| Token-2022 / ATA / System | `TokenzQdBNbLqP5VEhdkAS6EPFLC1PHnBqCXEpPxuEb` / `ATokenGPvbdGVxr1b2hvZbsiqW5xWH25efTNsLJA8knL` / `11111111111111111111111111111111` |

Explorer: `https://solscan.io/account/9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6` ·
PASTA: `https://solscan.io/token/39kMeX4HVRW9qbbiHSPbRQ9xeXUF18GrNP6gL61Ppump`.

Live state at pin: ProgramData ELF `381,504` bytes; raw SHA-256
`a07cf0c3da70c0df9d36cc0ea63057f38f8abf59d9adc83ed6c82ada80fdd36e`; trimmed SHA-256
`c061dcad27c23f341c4c784d37c2e41f7533e0f2edf1d8ddbed7f1994b0e4e5a` (matches dossier and
harness `fridge_deployed.elf` byte-for-byte). 122 locks across 23 Token-2022 mints, 122
vaults, 0 amount mismatches, 22 active / 100 expired; PASTA locked total 139,794,053.719146
PASTA; PASTA supply 961,904,773.066651, mint/freeze authority revoked; burn PASTA ATA 0;
boost vault `AXomB2bpJ7F3EFVPQwrwBV4yVE7bazshZaVa64KhGCfE` = 6,890,880 lamports.
PASTA markets: DexScreener returns 0 pairs; Jupiter both directions returns HTTP 400
`{"error":"The token ... is not tradable","errorCode":"TOKEN_NOT_TRADABLE"}`.
SOL price at check: $59.04 (Jupiter 1 SOL -> 59.042348 USDC).

## Environment variables (names only; never write values into files)

- `SOLANA_RPC_URL` — Solana mainnet-beta RPC (defaults to public `api.mainnet-beta.solana.com`).
- `SOLANA_KEYPAIR_PATH` — path to Solana CLI keypair JSON (broadcast only; prefer hardware/keypair file).
- `SOLANA_PRIVATE_KEY` — base58 secret alternative (env only; never echo/log).
- `SOLANA_USER_PUBKEY` — read-only fee-payer pubkey for `--dry-run` simulation when no key is present.
- `CONFIRM_BROADCAST` — must be `YES` for `--broadcast`/`submit.sh`.
- `ALLOW_UNPROFITABLE_BROADCAST` — additional NO-GO guard; must be `YES` for this package.

## Exact commands

```bash
cd broadcast
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"

# 1) Default dry-run preflight (read-only; no key needed)
./run.sh
# or: python3 devfridge_guard.py --dry-run

# 2) Read-only simulate a real on-chain expired PASTA lock claim (honest path, burns 2% fee)
SOLANA_USER_PUBKEY=DmkJWVRmwNJqjrJRxyPsfcCdVDGCswr1EZpBYmtPwPJn \
  python3 devfridge_guard.py --dry-run \
  --depositor DmkJWVRmwNJqjrJRxyPsfcCdVDGCswr1EZpBYmtPwPJn \
  --mint 39kMeX4HVRW9qbbiHSPbRQ9xeXUF18GrNP6gL61Ppump --lock-id 2

# 3) Broadcast (NO-GO; audit reproduction only; requires env key + BOTH confirmations)
export SOLANA_KEYPAIR_PATH="$HOME/.config/solana/id.json"
CONFIRM_BROADCAST=YES ALLOW_UNPROFITABLE_BROADCAST=YES ./submit.sh --depositor <YOUR_PUBKEY> --mint <MINT> --lock-id <ID>
```

`run.sh` defaults to `--dry-run`. Broadcasting requires `--broadcast` plus both env guards
and key from env; the script prints the signature/explorer URL only if actually sent. Never
put keys in commands or files.

## Expected output (dry-run at slot 487,676,672)

```json
{
  "mode": "dry-run",
  "preflight": {
    "program_hash": {"ok": true, "elf_len": 381504,
      "elf_sha256_trimmed": "c061dcad27c23f341c4c784d37c2e41f7533e0f2edf1d8ddbed7f1994b0e4e5a"},
    "pasta_tradability": {"tradable": false, "dexscreener_pairs": 0,
      "pasta_to_sol": {"status": 400, "body": "...TOKEN_NOT_TRADABLE..."}}
  },
  "verdict": "NO-GO",
  "blockers": ["No external value transfer ...", "PASTA is not tradable ...", "Victim locks cannot be claimed ..."]
}
```

Honest PASTA-lock simulation: `err: null`, `unitsConsumed: 38825`, logs show
`Instruction: Claim` -> `TransferChecked` -> `Burn` -> `CloseAccount` success (burns the 2%
fee from the depositor's own vault). Non-PASTA fee bypass requires an attacker-created
PASTA-paired DEX pool and cannot be built or seeded because PASTA is not tradable.

## Preflight checks and abort conditions

- Cluster genesis hash must equal mainnet-beta `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`
  (script uses `SOLANA_RPC_URL`; verify before broadcast).
- ProgramData ELF SHA-256 (trimmed) must equal `c061dcad...4b0e4e5a`; abort if changed
  (upgrade authority `7rXYtc...` can upgrade).
- Lock must exist, owner == DevFridge program, `lock.depositor == --depositor`, and
  `unlock_at <= clock`; otherwise abort (early claim reverts).
- `PASTA` mint must be `39kMeX...`; non-PASTA fee>0 requires a complete Jupiter route;
  PASTA request must be `>=1_000_000` atoms. Abort if simulation `err != null`.
- Abort before broadcast by default: the finding is NO-GO (zero external profit; PASTA not
  tradable; 1 PASTA burn unpriced/unacquirible; pool setup rent/fee/AMM trading fee make
  net negative). Do not broadcast without `ALLOW_UNPROFITABLE_BROADCAST=YES`.

## Private mempool / ordering (non-EVM)

Solana has no Ethereum-style private mempool; transactions go through TPU/gossip to the
scheduled leader. Mitigation: (1) keep the path atomic in one transaction; (2) submit to
your own/staked RPC or direct TPU/Jito bundle if desired (do not hardcode an unverified
endpoint/tip account); (3) priority fee env/ComputeBudget; (4) do not split lock and claim
if racing; (5) for this NO-GO path there is no copycat value to steal because the actor
only recovers their own principal. Worst-case loss if a forced broadcast fails/reverts is
the transaction fee only (~5,000 lamports = $0.0003) plus any rent if the lock was created
(rent recoverable on claim; pool setup rent/PASTA sunk if attempted).
