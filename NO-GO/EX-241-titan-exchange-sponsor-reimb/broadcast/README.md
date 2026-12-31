# EX-241 Titan Exchange `SponsorTipPayment` over-credit — guarded broadcast package (Solana mainnet-beta)

**Verdict: NO-GO (`no_go`).** The bug is live and re-verified on the exact deployed ELF at fresh finalized slot **487,608,878** (block time `1798593640` = 2026-12-30T01:20:40Z): sponsor vault `HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn` holds **8,462,107,847 lamports (8.462107847 SOL, ~$502.65)**, and `SponsorTipPayment` reimburses 1,005,000 lamports per call against a 1,000,000-lamport paired tip, netting **+5,000 lamports per pair beyond the single 5,000-lamport transaction fee**. Live mainnet simulation proves 25 pairs yields **+120,000 lamports** on a typical quota-25 tracker and 32 pairs yields **+155,000 lamports** on the single quota-128 tracker. But the typical max is **$0.0071**, live absolute max is **$0.0368** (quota-128 tracker belongs to Titan deployer `dpycD9R…`), and even an unlimited quota draining the entire vault at 0.5% leakage nets only **~$2.42** after per-tx fees — all far below the **$5** GO threshold. Fresh wallets have no `SponsorshipTracker` (live simulation: funded `46Nb3…` fails `UninitializedAccount`; creation/recharge requires sponsor authority `46Nb3c42…` signature). Cross-chain fixed fees (~$0.138 ETH→Solana) also exceed the max profit by ~3.75x. Package complete for audit/reproduction; do not broadcast for profit.

## Live addresses (Solana mainnet-beta)

| Role | Address / value |
|---|---|
| Sponsor program | `sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q` |
| ProgramData | `F4MwDEvy1zHnedFeDDDfQ6wcrAWf5WqYGTeM9iQzdHWB` (upgrade authority `H92mY1R6CYDPpHjisrE3C7xqfgp7751f2R13aRoT4SbB`, Squads v4 vault; last deploy slot 363,856,808) |
| Deployed ELF | 56,616 bytes, SHA-256 `c64da9a3edf8ce073e33cb707a6fcab3e436a92dc3b550c55998c2a21f6871a5` (matches dossier and fresh fetch) |
| Sponsor vault PDA | `HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn` — `8,462,107,847` lamports, data `00fe`, owner sponsor program |
| Sponsor authority | `46Nb3c42CC6C6zdRYw2hSsbsbBBz51qSPPM1mqqwzwwj` (required signer to initialize/modify trackers) |
| Allow-listed tip used | `TJzUUoKA3ngRDkgf6g42r2tv4uUNnf2S2mngawi61fi` (absent on-chain pre-tx; 1,000,000-lamport transfer creates it; self/non-allowlisted tips revert Custom 1) |
| Trackers | 12,052 live `SponsorshipTracker` PDAs (seeds `["sponsorship_tracker", user]`), quota `u16` at offset 32; 9,966@25, 712@10, 202@0, max 128 (only 2 trackers >25: quota 128 = deployer `dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL`; quota 50 other) |
| Controls | `ComputeBudget111111111111111111111111111111`, `Sysvar1nstructions1111111111111111111111111`, `11111111111111111111111111111111` |

Explorer: `https://solscan.io/account/sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q` · vault `https://solscan.io/account/HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn` · ProgramData `https://solscan.io/account/F4MwDEvy1zHnedFeDDDfQ6wcrAWf5WqYGTeM9iQzdHWB`

## Files

- `titan_sponsor_execute.py` — chain-native Solana Python executor (solders): preflight genesis/ELF hash/upgrade authority/vault/tracker/quota checks; builds `N` `(SponsorTipPayment[data=3] + SystemProgram.transfer(user→allowlisted tip, 1,000,000 lamports))` pairs; splits quota into batches of max 32 pairs (64-instruction/tx limit; 31 + compute budget if priority fee > 0); dry-run default runs read-only `simulateTransaction` with `sigVerify=false`; `--broadcast` signs with env keypair, pre-simulates each signed tx, sends sequentially, and confirms each.
- `run.sh` — guarded launcher: Solana mainnet genesis-hash check, dry-run default, broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `SOLANA_KEYPAIR_PATH`/`SOLANA_PRIVATE_KEY`.
- `unsigned_txs.json` — instruction/account layout and transaction-size/batching templates (no keys/signatures).

Remove any temporary `__pycache__/` after running if needed (not present by default when invoked as a script; validator requires none in package).

## Environment variables (names only; never write values in files)

- `SOLANA_RPC_URL` — Solana mainnet-beta RPC endpoint (genesis must be `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`).
- `SOLANA_USER_PUBKEY` — read-only onboarded wallet pubkey for dry-run simulation (e.g. `2EcAJDVXutKmRN8HJrU3rkNkvucVLsCwARLeSqwKNGgi`, quota 25; or `dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL`, quota 128 deployer).
- `SOLANA_KEYPAIR_PATH` — path to Solana CLI keypair JSON (broadcast only; or for dry-run your own wallet).
- `SOLANA_PRIVATE_KEY` — base58 64-byte secret alternative for broadcast only (prefer keypair file/hardware; never log/commit).
- `CONFIRM_BROADCAST` — must be exactly `YES` for live broadcast.
- `PRIORITY_FEE_MICROLAMPORTS` — optional default 0; >0 adds ComputeBudget limit+price instructions and reduces max pairs/tx to 31.
- `SOL_USD_PRICE` — optional USD display price (default 59.4).

## Exact commands

```bash
cd execution-campaign/reports/EX-241-titan-exchange-sponsor-reimb/broadcast
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"   # or your own mainnet RPC
# Dry-run default (read-only simulation; no key needed):
export SOLANA_USER_PUBKEY="2EcAJDVXutKmRN8HJrU3rkNkvucVLsCwARLeSqwKNGgi"
./run.sh
# Or for max quota128 deployer tracker (read-only):
SOLANA_USER_PUBKEY="dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL" ./run.sh

# Deliberate broadcast (NO-GO; only if you own an onboarded wallet and accept $0.007-$0.037):
export CONFIRM_BROADCAST=YES
export SOLANA_KEYPAIR_PATH="$HOME/.config/solana/id.json"
./run.sh --broadcast
```

## Expected output (verified dry-run, `evidence/broadcast_dryrun.log` exit 0)

- Preflight: `slot=487629625`, `elf_sha256=c64da9a3…`, `elf_len=56616`, `upgrade_authority=H92m…`, `vault_lamports=8462107847`, `tracker=17Ywv5GbjZdWkWe46CFcSzNU6H999xBUSq4X13Rj4e4`, `tracker_quota=25`.
- Typical quota 25: `batches=[25]`, `num_txs=1`, simulation `err=null`, `tx_bytes=951`, `unitsConsumed=107700`, post lamports `[user 2750379457 (+120000), tracker 1141440, vault 8436982847 (-25125000), tip 25000000]`, `expected_net_lamports=120000`, `expected_net_sol=0.00012`, `expected_net_usd=0.007128`.
- Max quota 128 deployer (`evidence/broadcast_dryrun_quota128.log`): `batches=[32,32,32,32]`, `num_txs=4`, first sim `err=null`, `tx_bytes=1126`, `unitsConsumed=137856`, `expected_net_lamports=620000`, `expected_net_usd=0.036828`.

## Abort conditions

- RPC genesis != mainnet-beta; ProgramData missing; ELF hash/len changed; upgrade authority changed; vault owner/data/lamports changed.
- Wallet has no `SponsorshipTracker` (fresh wallet -> `UninitializedAccount`), tracker owner/length wrong, quota <=1 (net<=0), or quota changed between batch checks.
- Transaction size/instruction limits exceeded (max 32 pairs without compute budget = 64 instructions; 31 with compute budget instructions; 32 with extra compute budget ix fails sanitize); simulation error (e.g. custom 1 non-allowlisted/self tip, InvalidAccountData after quota 0); insufficient wallet balance for rent-exempt floor (~890,880 lamports; no 25M tip float needed).
- Missing env confirmation/key in broadcast; RPC rate limit; any signed simulation failure.

## Private mempool / ordering

Solana has **no private mempool** in the Ethereum sense. Transactions go to TPU/validator forwarding; mitigations are Jito bundles / Jito block-engine private submission (tip via Jito accounts) or a direct staked TPU/own validator connection. Here the exploit is single-owner-bound: `SponsorshipTracker` PDA is derived from the signer pubkey and quota decrement requires that signer, so a copycat cannot steal this wallet's quota; a rival could only spend their own tracker quota and reduce the shared sponsor vault (which is huge vs. the 0.5% leak and has no impact on this tx's fixed reimbursement). Atomic per-tx batching plus sequential confirmation; worst-case loss is the 5,000-lamport base fee per attempted tx (~$0.0003), not the 25M tip (not required).

## Cross-chain funding / exit

- **ETH → Solana:** live LI.FI quote 0.01 ETH (~$15.4) -> 0.256665 SOL via `relaydepository`, ~1 s, total fees **$0.138** (LIFI fixed $0.0385 + relayer gas $0.0549 + relayer service $0.0446). Fallbacks: Wormhole Portal, deBridge DLN, CEX (KYC/minimum). The route delivers SOL for gas; 0.01 ETH already overfunds the ~0.000891 SOL rent floor, but fixed $0.138 > max profit $0.0368.
- **Solana → ETH:** live LI.FI reverse quote was rate-limited (HTTP 429); routes are LI.FI/Relay/Jumper, Wormhole, deBridge DLN, or CEX SOL deposit -> sell -> ETH withdraw. Fixed fees same order (~$0.14+) dwarf the $0.00062 SOL (~$0.037) profit; net to ETH treasury negative/zero.
- **Conclusion:** cross-chain funding/repatriation is uneconomic; on-chain profit is only $0.0071 typical / $0.0368 max.

## Rollback / exit plan

If a batch lands, the signer has net +5,000 lamports per pair beyond the first in that tx; quota decreases permanently (no recharge). If simulation/send fails, only the 5,000-lamport fee may be lost; no principal, authorization, or lock. Do not retry after quota 0 (`InvalidAccountData`). Retain SOL or sell via CEX only if some larger amount is involved (not here).
