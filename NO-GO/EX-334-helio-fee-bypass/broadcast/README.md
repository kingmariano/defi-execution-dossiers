# EX-334 Helio Program 1 fee-bypass — broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`)**. The caller-supplied `baseFee=0` bug is real and live at Solana slot
**487659341** (2026-12-30T04:22:39Z): `withdraw(baseFee=0)` logs `fee 0` and pays the full amount,
while `baseFee=35` charges 0.35%. But `withdraw` requires the signer to equal the stored recipient
(`UnauthorizedSigner` 6015 for any other signer). The 4,500 USDC stream `EwHK...` belongs to
recipient `DyhwMPB6pi1br7XAoio5xJS56DPLXG5BfE8G8n3aw6w5` (an ordinary system-owned wallet); an
attacker cannot sign for it. The bug is holder-only fee avoidance on the recipient's own payment,
not permissionless extraction. This package is read-only/dry-run by default and documents the path
for auditability; do not broadcast for profit.

## Addresses (Solana mainnet)
- Helio Program 1 (P1): `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4` (ELF sha256
  `702a610fd556c87e1815ac8c7147e26ecff65581448d18a6a806b952903d3863`, last deploy slot 272937680,
  upgrade authority `4tgC8LDoaFydDjA8WYxgufF5xdJAcgnAgbVyX3HY8JxQ`)
- ProgramData: `Hzfe2FnvTqSDbGDaVco4xETgSsjxD5EeUCn3e7hss8Tk`
- On-chain IDL: `5hVtMoA23K3Fw94Mu9sxb8WE2vR1edEPcK9CSWLnDHNx` (v1.0.1; withdraw arg `baseFee: u64`)
- Proof payment account: `EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3` (4,500 USDC expired stream)
- Payment token account (USDC): `3bZXLCV6myUW6hxWrXuSWmkERnEEnzr8XyheKyxQe9tB`
- Stored recipient: `DyhwMPB6pi1br7XAoio5xJS56DPLXG5BfE8G8n3aw6w5` (system-owned wallet)
- Helio fee wallet: `FudPMePeNqmnjMX19zEKDfGXpbp6HAdW6ZGprB5gYRTZ`
- DAO fee wallet: `JBGUGPmKUEHCpxGGoMowQxoV4c7HyqxEnyrznVPxftqk`
- USDC mint: `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`
- TPU / RPC: use `SOLANA_RPC_URL` env (public fallback `https://solana-rpc.publicnode.com`)

Explorer links (Solscan): https://solscan.io/account/ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4 ,
https://solscan.io/account/EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3

## Files
- `helio_withdraw.py` — chain-native Python/solders builder. Default `--dry-run` runs read-only
  `simulateTransaction(sigVerify=false)` for `withdraw(baseFee=0)`, `withdraw(baseFee=35)` and a
  non-recipient signer negative control. `--broadcast` requires explicit `CONFIRM_BROADCAST` and
  `PRIVATE_KEY` (base58 secret key) env vars, checks signer == stored recipient, and aborts for any
  other key. Never prints keys.
- `run.sh` — preflight + dry-run by default; only calls `--broadcast` when
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX334_NO_GO` and `PRIVATE_KEY` are in env.
- `submit.sh` — refuses unless explicit confirmation + `PRIVATE_KEY` + `SOLANA_RPC_URL` are in env.

## Exact commands (from this directory)
```bash
cd execution-campaign/reports/EX-334-helio-fee-bypass/broadcast
export SOLANA_RPC_URL="https://solana-rpc.publicnode.com"   # or own/private Solana RPC
bash run.sh                                                 # DRY-RUN simulation; signs/sends nothing
# NO-GO: do not arm unless you are the stored recipient and understand this is holder-only:
# export PRIVATE_KEY="<your own base58 secret key from env>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX334_NO_GO bash submit.sh
```
Env names only: `SOLANA_RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST` (optional `PAYMENT_ACCOUNT`,
`BASE_FEE`). Requires Python 3 + `solders` (`pip install solders`).

## Expected dry-run output
- `Preflight OK: P1=... ELF_sha256=702a610f... slot=...`
- `Payment EwHK...: amount_raw=4500000000 withdrawal_raw=0 expired=True`
- `DRY_RUN simulate withdraw(baseFee=0) recipient signer: err=None logs=['Program log: Amount to withdraw 4500000000, fee 0, total: 4500000000']`
- `CONTROL simulate withdraw(baseFee=35) recipient signer: err=None logs=['... fee 15750000 ...']`
- `NEGATIVE_CONTROL non-recipient signer: err={'InstructionError': [0, {'Custom': 6015}]} logs=[... UnauthorizedSigner ...]`

## Abort conditions
- P1 ProgramData missing or ELF sha256 != `702a610f...`; payment account missing/owner != P1;
  payment token balance <= 0; dry-run simulation error; expected `fee 0` log missing.
- Broadcast mode: missing/wrong `CONFIRM_BROADCAST`; missing `PRIVATE_KEY`; signer pubkey != stored
  recipient (always true for an attacker — abort before sending); RPC failures.

## Private mempool / ordering (Solana)
- Solana has no EVM-style private mempool; transactions go to validators via Gulf Stream/TPU.
- Mitigation: submit through your own/private RPC or direct TPU, one atomic transaction (withdraw is
  atomic and pays only the stored recipient token account), avoid public frontend; copycats cannot
  redirect funds because destination accounts are constrained by the program and signer must be the
  stored recipient. For the NO-GO attacker path, there is nothing to front-run.

## Cross-chain funding and repatriation (ETH treasury)
- ETH -> Solana gas (SOL): Relay live quote 0.001 ETH -> **0.025693384 SOL** (~$1.517), loss
  $0.024618 (~1.60%), ~1 s (user EVM origin, Solana recipient; `api.relay.link/quote`). Fallback:
  Wormhole native ETH bridge + Jupiter swap to SOL, or CEX withdrawal (e.g., Coinbase/Binance SOL).
- Solana -> ETH treasury: Relay live quote 0.05 SOL -> **0.001894008303606191 ETH** (~$2.920), loss
  $0.032297 (~1.09%), ~4 s. Fallback: swap USDC/SOL to canonical asset then Wormhole/CEX to ETH.
- For this NO-GO finding no attacker profit needs repatriation; routes are documented for
  completeness. If the actual recipient withdraws their own 4,500 USDC, it arrives in their
  existing USDC token account (no lock) and can be swapped/bridged with normal routes.

## Rollback / exit plan
- Dry-run causes no state changes. In broadcast mode, if the recipient-signed tx fails, no USDC
  moves and only the Solana base fee (~5,000 lamports) is spent. There is no lock or position after
  withdrawal; USDC lands in the stored recipient token account. No residual approval exists.
