# EX-309 GODL Protocol (Solana) broadcast package

## Summary
- Program: `mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4` (upgradeable; ProgramData `EpjVg7EaB3ehPnKqyzBdspPL4CVBEpAAHLmSAf4U9bFT`; verified source commit `25a627e02507ed3e373d3beb9c11d19db28cb0a5`).
- Bug: `DepositV2` accepts `lock_duration=0`, `multiplier=1x`, no minimum hold; deployed commit `25a627e` removed `MIN_STAKE_HOLD`. An unlocked `StakeV2` earns pro-rata share of every Bury/BuryTokens (`stake_rewards_factor`) and BuyGold (`stake_factor`) distribution and can claim/withdraw any time.
- Recommended plan: bridge **300 USDC** to Solana, swap to **~686.24 GODL** (Jupiter live quote 200/300 USDC quotes in `evidence/`), deposit with lock duration 0, hold **90 days**, then:

### Lifespan / expected result (at pin 2026-12-30T01:51:58Z)
- Live all-staker stream measured from 93 Bury + 5 BuyGold txs: **$639.34/day**.
- 1x share with 686.24 GODL vs total_staked 1,390,756.33 GODL = **0.0493%** → ~$0.315/day gross; 90-day net after Jupiter buy/sell spread ($12.18), deBridge in/out, Solana gas/rent ≈ **$12.55** (evidence `calculations.json`).
- Minimum tested 90-day plan: **100 USDC** bridge-in (~$100.61 all-in) → **$6.19 net**; $75 plan nets $4.68 (<$5). Max within $500 budget: 498 USDC/365d → **$141.08 net**.
- Maturity: **2027-03-30T01:51:56Z** (90 days after pin); no principal lock (lock_duration=0), so exit can be done any time at/after maturity.

## Files
- `godl_strategy.py` — read-only preflight/dry-run by default; builds exact `DepositV2` / `ClaimStakeGold`+`WithdrawV2`+`CloseStakeV2` instructions. Broadcast only with explicit env confirmation and env-only key.
- `run.sh` — default dry-run wrapper.
- `submit.sh` — requires `CONFIRM_BROADCAST=YES` and `SOLANA_KEYPAIR_PATH`/`SOLANA_PRIVATE_KEY` env; prints no key material.
- `requirements.txt` — `solders`, `solana`, `base58`.
- `unsigned_tx_intent.json` — instruction tags/account layouts, pinned addresses, expected plan.

## One-time setup
```bash
cd execution-campaign/reports/EX-309-godl-protocol-jit-unlocked-stake/broadcast
python3 -m pip install -r requirements.txt
```

## Dry-run (no key, no signing, no broadcast)
```bash
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"   # or your own/Jito endpoint
./run.sh
# inspect exact deposit instruction without a key:
python3 godl_strategy.py --print-instructions deposit \
  --wallet <YOUR_SOLANA_PUBKEY> --amount-raw 68624148971253
```
Expected: `SOLANA_PREFLIGHT` with slot/block_time, ELF sha256 `8e644342...`, treasury `total_staked_godl≈1390756`, config bury authority `BURYid...`, gold vault stats; then `SOLANA_SHARE_ESTIMATE`/`DRY_RUN_OK`. Script derives and asserts treasury/gold-vault/ATA PDAs on startup.

## Acquisition and exit (manual Jupiter swaps + scripted staking)
1. Bridge ETH treasury -> Solana:
   - On Ethereum: swap ETH -> USDC (Uniswap V3 0.05%; L1 gas ~0.048 gwei at pin) then bridge USDC Ethereum -> Solana via **deBridge DLN** (`https://dln.debridge.finance/v1.0/dln/order/quote`; live quote: 200 USDC -> 199.513091 USDC; 250 -> 249.475917 USDC; 300 ~ 299.36 USDC). Fallback: deBridge native ETH (0.2 ETH $308.08 -> $306.19), Wormhole, Mayan, CEX USDC withdrawal.
   - On Solana: swap ~$2 USDC -> SOL via Jupiter for tx fees/rent (rent for StakeV2 + token ATA is refunded by `CloseStakeV2`; XAUT ATA rent ~0.00204 SOL remains in your account).
   - Swap **300 USDC -> GODL** via Jupiter aggregator (live quote: `300 USDC -> 686.24148971253 GODL`, route BisonFi USDC->SOL + Meteora DAMM v2 SOL->GODL; use ≤0.5% slippage; verify quote in `evidence/`).
2. Deposit unlocked (broadcast only after dry-run):
```bash
export SOLANA_RPC_URL="<your-rpc>"
export SOLANA_KEYPAIR_PATH="/secure/path/id.json"   # never commit or paste key
export CONFIRM_BROADCAST=YES
export GODL_DEPOSIT_RAW=68624148971253               # actual GODL raw balance, 1 GODL=1e11 raw
export STAKE_ID=1
./submit.sh deposit
# verify stake account created and lock_duration=0 via RPC/preflight
```
3. Hold 90 days. Distributions accrue automatically to the unlocked `StakeV2` account; no daily claim needed (claim at exit). Monitoring: watch treasury `stake_rewards_factor` and gold vault `stake_factor` (preflight prints state).
4. Exit at/after 2027-03-30T01:51:56Z (single transaction):
```bash
export SOLANA_RPC_URL="<your-rpc>"
export SOLANA_KEYPAIR_PATH="/secure/path/id.json"
export CONFIRM_BROADCAST=YES
./submit.sh exit
```
`exit` sends `ClaimStakeGold(id)` + `WithdrawV2(id, full balance)` + `CloseStakeV2(id)` in order: claims XAUT0 gold rewards, returns full principal GODL, claims pending GODL yield, closes stake and returns rent.
5. Sell XAUT0 + GODL -> USDC via Jupiter (XAUT0 live exit: 0.001 -> $3.5376; GODL->USDC quote in evidence), then bridge USDC Solana -> Ethereum native ETH via deBridge DLN (live quote 250 USDC -> 0.1607848437 ETH; ~0.9% all-in). Fallback CEX USDC withdrawal/Wormhole/Mayan/hold USDC.

## Preflight / abort conditions
- ELF sha256 must equal `8e6443424189c528b4dd544e682fa724ce83d75e8a30d6a00d9861d0d167eba5`; if program upgraded/hash changed, abort.
- Config `bury_authority` remains `BURYidVvq6XSnn8xomnZjctA4ubdp9REE6t13S5J4Qyp`; if changed, re-evaluate stream.
- Deposit: stake PDA for chosen id must be empty; sender GODL ATA balance >= deposit amount.
- Exit: stake account must exist and belong to wallet; lock duration 0 so withdraw allowed any time.
- Stream monitor: if Bury/BuyGold events stop, or GODL price falls enough to erase reward margin, exit principal early (lock_duration=0 permits immediate withdrawal/claim; entry spread ~$12 on $300 is sunk).

## Private mempool / ordering
Solana has no EVM-style public mempool. Operator distributions are signed by the bury authority; attacker transactions are ordinary Solana transactions. No front-running race exists for pro-rata staking rewards (any unlocked stake gets the same factor increment in the same slot); a copycat entering before a distribution only dilutes your share marginally (W≈1.39M GODL). Use your own RPC, optionally Jito bundle endpoint `https://mainnet.block-engine.jito.wtf/api/v1/bundles` for deposit/exit, and set a priority fee. Exit bundle is one atomic transaction, preventing partial exit/withdraw failure.

## Rollback / exit plan
- If deposit tx fails, retry with fresh blockhash; no funds moved if failed.
- If you decide to stop early (before rewards cover spread), `./submit.sh exit` still withdraws full principal (lock=0), returns rent, and claims any accrued rewards.
- If XAUT ATA creation fails during exit, `ClaimStakeGold` can be retried after creating ATA; principal withdrawal/close can be run separately via `--print-instructions`/individual phases (`claim`, `withdraw`, `close`).
- Worst-case loss: full $300 principal if program upgrade/exploit; normal market unwind loss with zero rewards ≈ $15.5 after DEX spread and bridges; stream-stop scenario tracked in REPORT §8.

## Explorer links
- Program: `https://explorer.solana.com/address/mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4`
- Mint: `https://explorer.solana.com/address/GodL6KZ9uuUoQwELggtVzQkKmU1LfqmDokPibPeDKkhF`
- Transaction: `https://explorer.solana.com/tx/<SIGNATURE>` (printed by submit/script).
