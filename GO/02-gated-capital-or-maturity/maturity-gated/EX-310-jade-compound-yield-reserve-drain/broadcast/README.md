# EX-310 Jade `compound_yield` daily fee stream — guarded broadcast package

**Status:** GO `maturity_gated` (stream accrues one 25,000-lamport fee per funded stake per >86,400 s;
first $5 net after 250 daily cycles / 249.0 days, maturity **2027-09-05T02:24:00Z** at pin).
**Do not broadcast from this workspace.** Read-only dry-run is the default. The user must run the
package locally with their own key.

## What this executes

- Program: `Bk5DGR9UcaBoYDNm5SZPCLGxoa6JhDayxivoAa36cgiJ` (ELF SHA-256
  `8cef193d2f703cb9985c0e748f25f3a85bdd9db3c9df9edc99fcebd1f536848a`)
- ProgramData: `HmXf81DMmmog1nr6XXRts66awQs8XwtqPEBC6WrTbega`
- Instruction: `CompoundYield` discriminator `0x16` (no args), accounts
  `[signer (mut,sig), JADE mint Cvx1KNrtu...fJfh, stake (mut), stake JADE ATA (mut), treasury PDA F4Uwd...8e3 (mut),
  treasury JADE ATA 72w2j...8on (mut), System Program, SPL Token Program]`.
- The instruction pays the fixed `COMPOUND_FEE_PER_TRANSACTION = 25,000` lamports from
  `stake.compound_fee_reserve` even when pending yield is zero (`Compounding 0 JADE`).
- **Critical live guard:** `compound_yield.rs:22` enforces `stake.last_claim_at + 86,400 < clock.unix_timestamp`
  (ELF `r4 += 0x15180`; upstream ORE-Stake `ONE_DAY` guard). Therefore each funded stake can be called
  at most once per >24 hours. This package is a daily cron/loop runner, not a one-transaction drain.

## Files

- `compound_yield_drain.py` — chain-native Solana transaction builder. Default **dry-run**: discovers all
  funded stake accounts via `getProgramAccounts(dataSize=152)`, filters `reserve >= 25000` and
  `last_claim_at + 86400 < block_time`, batches at most 11 instructions per legacy transaction
  (verified max: 11 = 1202 bytes; 12 = 1278 bytes > 1232), and runs `simulateTransaction`. It signs/sends
  only with `--broadcast`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, and a key read from env.
- `run.sh` — safe wrapper (`run.sh` = dry-run; `run.sh --broadcast` requires explicit confirmation).
- `cycle_plan.json` — pinned cycle arithmetic and limits.

## Environment variables (names only; never commit values)

| Variable | Use |
|---|---|
| `SOLANA_RPC_URL` | Solana mainnet RPC endpoint (public default `https://api.mainnet-beta.solana.com`; use your own/Jito/stake-weighted RPC for broadcast) |
| `PAYER_PUBKEY` | Fee-payer public key for dry-run simulation (no key needed) |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND` for `--broadcast` |
| `SOLANA_KEYPAIR_JSON` **or** `SOLANA_KEYPAIR_PATH` | Broadcast-only: JSON 64-byte secret-key array or path to local keypair JSON. Never print or commit. |

No private key is read, printed, logged or written in dry-run.

## Exact commands

Dry-run (safe, read-only simulation; no signature created):

```bash
cd execution-campaign/reports/EX-310-jade-compound-yield-reserve-drain/broadcast
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"
export PAYER_PUBKEY="<your-wallet-pubkey>"
bash run.sh
```

Expected output (from `evidence/broadcast_dryrun.log`, slot 487630668):

```text
mode=dry-run ... slot=487630668 block_time=1798598356
program_elf_sha256=8cef193d2f703cb9985c0e748f25f3a85bdd9db3c9df9edc99fcebd1f536848a stake_accounts_total=35 eligible_now=35
cycle_plan stakes=35 batches=4 max_per_tx=11 gross_lamports=875000 tx_fees_lamports=20000 net_lamports=855000
batch 0: stakes=11 bytes=1202 cu=138595 err=null sim_ok=true
batch 1: stakes=11 bytes=1202 cu=137095 err=null sim_ok=true
batch 2: stakes=11 bytes=1202 cu=147595 err=null sim_ok=true
batch 3: stakes=2 bytes=518 cu=24640 err=null sim_ok=true
expected_net_lamports=855000 net_sol=0.000855000 next_cycle_eligible_after_epoch=1798684757 (...)
DRY-RUN ONLY: no signature created, nothing broadcast.
```

Broadcast (only after you have reviewed the dry-run; use a private/own RPC and an env-provided key):

```bash
cd execution-campaign/reports/EX-310-jade-compound-yield-reserve-drain/broadcast
export SOLANA_RPC_URL="<your private or own Solana RPC>"
export SOLANA_KEYPAIR_PATH="/secure/local/path/keypair.json"   # never inside the repo
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
bash run.sh --broadcast
```

## Addresses and explorer links

- Program: `https://explorer.solana.com/address/Bk5DGR9UcaBoYDNm5SZPCLGxoa6JhDayxivoAa36cgiJ`
- Victim/top funded stake: `https://explorer.solana.com/address/6WjQujRh93UJMXfNp3wSAQZMwiBXSQjaodUNFmbh1Btp`
- Treasury: `https://explorer.solana.com/address/F4Uwd5sQT8go5r6iiejrVc2iurYSc2dA4RKvX3cLB8e3`
- Transaction: `https://explorer.solana.com/tx/<signature>` (printed by the script only if you broadcast).

## Preflight and abort conditions (script enforces)

1. ProgramData account readable and ELF SHA-256 equals `8cef193d...536848a`; otherwise **ABORT** (upgrade/fix).
2. No eligible funded stake (`reserve >= 25,000` and `last_claim_at + 86,400 < block_time`): **ABORT**.
3. Any transaction exceeds 1232 bytes (batch constrained to 11): **ABORT**.
4. `simulateTransaction` returns any `err` or no `Compounding` log: **ABORT**.
5. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND` or without a key env: **ABORT**.
6. If tx lands partially, remaining batches are independent; rerun the dry-run and continue; no rollback is
   possible or needed (no principal is transferred; only reserve lamports are moved to your fee payer).

## Private mempool / ordering / copycat route

Solana has **no EVM-style private mempool or Flashbots Protect**. Transactions go to the current leader
via TPU/gossip. Mitigations:

- Submit through your own/stake-weighted RPC or a direct TPU path; optionally wrap each batch in a **Jito
  bundle** (`https://mainnet.block-engine.jito.wtf/api/v1/bundles`, `sendBundle` JSON-RPC with a tip
  account) so all instructions in a batch are atomic; set a ComputeBudget priority fee only if needed.
- Any searcher can copy the public `0x16` instruction and call the same funded stake first; they only
  steal that day's 25,000-lamport fee for the copied stake, not your principal. Batch 11 stakes per tx
  and execute promptly at/after the 86,401-second eligibility boundary.
- Exact Jito tip/priority-fee quote is not live-tested here (no broadcast); fund a small SOL buffer
  (0.0001-0.001 SOL) for priority fees if the network is congested.

## Maturity / operating schedule

- Pin: slot **487625274**, block time **1798597191** = **2026-12-30T02:19:51Z**.
- All 35 funded stakes last claimed at **1798274626** (`2026-12-26T08:43:46Z`); all are eligible now.
- One cycle per >86,400 s. Run daily (e.g. cron at `T0 + n*86401s`): a cycle returns ~855,000 lamports
  net on day 1, declining as small stakes deplete (see `evidence/economics_calculations.json`).
- Cumulative net after ETH->SOL funding and SOL->ETH repatriation first reaches **$5.01 at cycle 250,
  t = 2027-09-05T02:24:00Z** (249.0029 days after pin). Full reserve exhausts at cycle 44,214 (~121 years)
  for net ~$60.48; there is no shortcut because the 86,400 s guard is on-chain.
- Abort/stop if ELF hash changes, program authority upgrades, reserves are withdrawn by stake authorities
  (`toggle_compound(0)` is authority-only), or the stream's net falls below your gas/bridge cost. No
  funds are locked beyond the SOL fee balance; the only exposure is the tiny bridge/fee float (~$0.80).
