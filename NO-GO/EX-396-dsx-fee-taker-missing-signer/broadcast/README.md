# EX-396 DSX — guarded broadcast package (NO-GO)

This package is provided for auditability/reproduction only. The live program allows a
permissionless `setFeeAddress`/`setFee` state takeover (missing signer check), but at fresh
slot 487674818 the program owns only the data PDA's rent (1,559,040 lamports ≈ $0.093),
owns no token accounts, the old fee wallet `3TJTfpUCHSfTX1yqk7pcCg2UrkLT9KkeuyVEm2u6p5JA`
is closed, and the fee flow is dormant. `charge()` requires the user account to sign;
no attacker-only transaction can pull victim lamports. Expected net now **$0**.

## Addresses (Solana mainnet-beta)
- Program: `c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx`
- ProgramData: `GxThCQgaJvnRhrm47wazqy9Svw37UowKKWnM5KN6LWDK` (ELF sha256 `f8e38dafb834f623726087fec62ffd9f5fe325cc99ea061a753c50fbf9fd802b`, upgrade authority `EA6dbkbb9VdNYWkEUPga7Vg2hGtoS7VPHQyNisn15yyL`)
- Data PDA: `2cdywn9izhfv5osqdWmggQadMSFN1AeExoeb1UBmURFD` (owner = program; 96 bytes; fee=100, feeAddress=`3TJTfpUCHSfTX1yqk7pcCg2UrkLT9KkeuyVEm2u6p5JA`)
- Hardcoded admin account: `EA6dbkbb9VdNYWkEUPga7Vg2hGtoS7VPHQyNisn15yyL`
- Explore: https://solscan.io/account/c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx

## Commands (dry-run default)
```bash
cd broadcast
./run.sh
# optional RPC override (env name only): SOLANA_RPC_URL=... ./run.sh
```
Expected output: `PREFLIGHT {...}` JSON with live slot, ELF hash match, data PDA fee/feeAddress,
old fee wallet absent (`oldFeeWallet3TJTExists:false`), then `NO-BROADCAST REASON...` and `DRY-RUN`.
No private key is read in dry-run.

## Guarded broadcast (not recommended — NO-GO)
`submit.sh` refuses unless:
```bash
export CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_STATE_TAKEOVER_NO_PROFIT
export SOLANA_PRIVATE_KEY='...'   # 64-byte base58 secret key, env only; never commit/share
# export SOLANA_RPC_URL='...'
./submit.sh
```
The script simulates first and aborts on any simulation error. It never prints the key.
**Do not broadcast this for profit: expected net is $0 and the state takeover can be copied/reverted.**

## Preflight / abort conditions
- Program account missing/not executable, or ProgramData ELF sha256 != `f8e38daf...802b` -> abort 2.
- Data PDA owner != program -> abort 2.
- Missing `CONFIRM_BROADCAST` / `SOLANA_PRIVATE_KEY` on broadcast -> refuse exit 3.
- Simulation error -> abort 4, no send.

## Private-mempool / ordering route
Solana has no EVM-style public mempool; transactions are forwarded to the current/next leader
via TPU/QUIC. Private/low-leak route: submit as a **Jito bundle** (`sendBundle` via a Jito
block-engine endpoint) or direct low-latency RPC/TPU with priority fee. A copycat can observe
and replicate the unsigned setter accounts because the instruction is permissionless;
there is no value to steal at the live pin, and the single-key upgrade authority can reset
`feeAddress` at any time.

## Rollback / exit
No rollback from the attacker side: `setFeeAddress` requires only the hardcoded admin pubkey
as a non-signer, so anyone (including the real admin/upgrade authority) can set it back;
the upgrade authority can upgrade the program to add `is_signer`. Worst-case cost of
sending both setter txs is ~10,000 lamports (<$0.001), no principal at risk.
