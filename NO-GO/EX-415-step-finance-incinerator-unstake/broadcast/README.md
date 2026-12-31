# EX-415 — Step Finance staking `unstake` permissionless incinerator burn — Solana

**Guarded broadcast package (NO-GO economics; read `../REPORT.md` first).**
Default mode is a read-only mainnet `simulateTransaction` dry-run. Broadcast requires
`--broadcast` AND `CONFIRM_BROADCAST=YES` AND a Solana key in env
(`SOLANA_KEYPAIR_PATH` or `SOLANA_PRIVATE_KEY`). Keys are never printed or stored.

## Target / accounts

- Cluster: Solana mainnet-beta (genesis `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`)
- Staking program: `Stk5NCWomVN3itaFjLu382u9ibb5jMSHEsh6CuhaGjB`
  (ProgramData `CGAkmhCDXyzfAmfG7Jy3Hs6WgnH4ZXfJUM1UPS26LMBn`, ELF 763,792 B,
  sha256 `a081524f08025b46c69ebd26e09f6917ae779e3012b3e8316a8b0d606691dd84`,
  upgrade authority `29ZTqmxmo7FaFjeJKcGdRSZSkB87sHxFr17pKo8DcsiG`, deploy slot 230,276,693)
- STEP mint: `StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT` (9 decimals, mint authority null)
- xSTEP mint: `xStpgUCss9piqeFUk2iLVcvJEGhAdJxJQuwLkXP555G` (9 decimals, mint authority = vault)
- Vault / payout source PDA: `ANYxxG365hutGYaTdtUQG8u2hC4dFX9mFHKuzy9ABQJi`
  (STEP token account owned by itself; live 44,858,027.233438673 STEP at slot 487,693,183)
- Vulnerable sink: `5ZUfV4HWzCBHWDqNBCaqcsEFwZoY1k1quniAXpLY7hZj` — xSTEP token account owned by
  the Solana incinerator `1nc1nerator11111111111111111111111111111111`, live 7,273.527487618 xSTEP.
- xSTEP supply live: 27,902,161.535422722; exchange rate 1.607690041378691 STEP/xSTEP.
- Expected payout: `floor(7273527487618 * 44858027233438673 / 27902161535422722) =
  11,693,577,707,537` base units = **11,693.577707537 STEP**.

Exploit: legacy SPL Token `process_burn` skips owner/delegate validation when the source
token account is owned by the system program or the incinerator. `unstake` does not check
that `x_token_from` is owned by `x_token_from_authority`, so an attacker signs as
`x_token_from_authority` for the incinerator-owned xSTEP account, burns its balance, and
receives pro-rata STEP from the vault. Single transaction.

## Files

- `execute.py` — read-only dry-run simulator + guarded broadcaster (solders).
  Preflights genesis, staking program account, ProgramData tag/slot/authority/ELF sha256,
  mints, vault, incinerator account owner/mint/amount, exactly-one-incinerator-account and
  zero system accounts, nested vault ATA absence, and expected payout. Builds optional ATA
  create + `unstake(nonce=253, amount=current incinerator balance)`.
- `run.sh` — default `--dry-run`; `--broadcast` guarded by CONFIRM_BROADCAST=YES + key env.
- `submit.sh` — guarded broadcast wrapper.
- `unsigned_tx.json` — instruction/account/data reference (discriminator `5a5f6b2acd7c32e1`,
  data hex `5a5f6b2acd7c32e1fd82ac05809d060000`).

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-415-step-finance-incinerator-unstake/broadcast

# 1) Read-only dry-run simulation (no key needed; generates ephemeral attacker pubkey)
export SOLANA_RPC_URL=https://api.mainnet-beta.solana.com   # or own/direct RPC
./run.sh --dry-run
# Optional save JSON:
# ./run.sh --dry-run --out ../evidence/simulation_fresh.json

# 2) Broadcast ONLY after an explicit decision (this package is NO-GO economically):
#    export SOLANA_KEYPAIR_PATH=/path/to/keypair.json  (or SOLANA_PRIVATE_KEY from env)
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or: ./submit.sh

# 3) Exit STEP (after successful broadcast; manual, read quote first)
# Jupiter quote endpoint (read-only):
# https://lite-api.jup.ag/swap/v1/quote?inputMint=StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT
#   &outputMint=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v&amount=11693577707537&slippageBps=100
```

## Env vars (names only)

- `SOLANA_RPC_URL` — Solana RPC endpoint (default public `https://api.mainnet-beta.solana.com`).
- `SOLANA_USER_PUBKEY` — optional read-only attacker pubkey for dry-run (default ephemeral).
- `SOLANA_KEYPAIR_PATH` — Solana CLI keypair JSON path (broadcast only).
- `SOLANA_PRIVATE_KEY` — base58 secret key alternative (broadcast only).
- `CONFIRM_BROADCAST=YES` — required for `--broadcast` / `submit.sh`.

## Preflight / abort conditions (enforced by script)

- Wrong genesis hash -> abort.
- Staking ProgramData address mismatch, wrong upgrade authority, ELF size/hash mismatch -> abort.
- Vault mint/owner mismatch, incinerator account mint/owner mismatch -> abort.
- Incinerator xSTEP balance 0, vault 0, or supply 0 -> abort ("already claimed?").
- `getTokenAccountsByOwner(incinerator, xSTEP)` count != 1 or system-program-owned xSTEP count != 0 -> abort.
- Simulation error, or attacker ATA post balance != expected payout -> dry-run exits 1.

## Expected dry-run output (slot ~487,693,256 at 2026-12-30)

```
"ok": true
"err": null
"fee_lamports": 10000
"units_consumed": 56541
pre:  incinerator xSTEP 7273527487618; vault STEP 44858027233438673
post: incinerator xSTEP 0; vault STEP 44846333655731136; attacker ATA STEP 11693577707537
```

The script also prints `attacker_step_credited == expected_payout == 11693577707537`.

## Private mempool / ordering / copycat

Solana has **no private mempool**; transactions go to TPU/gossip toward the scheduled
leader. Mitigation: one atomic transaction (ATA create if needed + unstake), direct/own
staked RPC/TPU (`SOLANA_RPC_URL`), optional ComputeBudget priority fee (not included by
default), optionally a Jito bundle (not required, avoid routing through public RPC).
Any observer can permissionlessly burn the incinerator account first; this is a race.
Worst-case loss if the tx fails/reverts is the base fee 5,000 lamports (~$0.0003) (plus
optional priority); no principal is at risk because the tx is atomic and ATA rent is only
committed if the whole tx succeeds.

## Rollback / exit plan

- The transaction is atomic: if ATA creation, burn, or vault transfer fails, all state
  changes revert and only the base fee is lost.
- If a copycat burns `5ZUfV4...` first, preflight aborts (`inc_amount == 0`); do not retry.
- After success, attacker STEP ATA holds 11,693.577707537 STEP (legacy SPL token account).
- Exit quote at slot 487,693,483: Jupiter route STEP -> USDC via Raydium pool
  `4Sx1NLrQiK4b9FdLKe2DhQ9FHvRzJhzKN3LoD6BrEPnf` returns **1.050177 USDC**
  (price impact 0.0049%; pool TVL ~$21,381). Close the STEP ATA afterwards to recover
  0.00203928 SOL rent (cost ~5,000 lamports).
- This is NO-GO: net is only ~$1.049 (gross exit $1.050177 minus ~$0.001205 tx fees).
  Repatriating SOL->ETH costs more than the whole profit. Do not broadcast unless the
  economics change above $5 net.
