# EX-46 broadcast package — Token Mill Solana V1 first-staker pending-staking-fee capture

**Verdict: NO-GO (`no_go`).** The path is real and permissionless on the deployed V1 program,
but at the live snapshot the entire opportunity is **0.011018739 SOL ($0.63997 at $58.08/SOL)
net across all 25 positive markets**, top market **1,152,906 lamports ($0.06696)**; even the
gross pending fees across all 127 capturable fresh markets are only 0.071839618 SOL ($4.17),
below the $5 threshold. There is also design ambiguity (EVM sibling explicitly calls first
depositor capturing accrued fees intended), and the state is race-sensitive (first claimer wins).
This guarded package is complete for completeness/re-verification; do not broadcast for profit.

## What it does

Token Mill V1 splits trade fees into protocol/creator/staking shares. The staking share accrues
on the `Market` as `pending_staking_fees` until a `MarketStaking` accumulator exists. On a fresh
market (no `MarketStaking`, or an empty accumulator with `amount_staked=0, total_amount_vested=0,
acc_reward_amount_per_share=0`), the first staker to `deposit` initializes the accumulator and
can immediately `claim_staking_rewards` all previously accrued `pending_staking_fees`.

`token_mill_execute.py` builds and simulates (default) or signs/sends (only with explicit
confirmation + key) one Solana transaction per market that:
1. creates the user's base/WSOL ATAs idempotently (rent recoverable by closing),
2. wraps 1,000,000 lamports into WSOL, buys base with 1 lamport via V1 `Swap`,
3. creates `MarketStaking` if absent (515,000 lamports rent) and `StakePosition` (618,000 rent),
4. deposits all base, calls `claim_staking_rewards`, withdraws base, sells all base back to WSOL.
Includes `ComputeBudget::SetComputeUnitLimit(400,000)` (simulation used 251,168 CU; default
200k would fail on mainnet) and optional priority fee env (`PRIORITY_FEE_MICROLAMPORTS`).

## Files

- `token_mill_lib.py` — read-only RPC/instruction/PDA helpers and full capture simulation.
- `token_mill_execute.py` — chain-native executor: preflight reads/hash checks, **dry-run
  default**, `--broadcast` requires `CONFIRM_BROADCAST=YES` + key env; prints unsigned message
  base64; signs only in broadcast mode; never logs keys.
- `run.sh` — Solana genesis-hash (mainnet-beta) check, dry-run default, confirmation gate.
- No `__pycache__`/build artifacts; no keys or key-bearing RPC URLs in any file.

## Live addresses / PDAs (Solana mainnet-beta)

| Item | Address |
|---|---|
| V1 program (upgradeable) | `JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J` |
| V1 ProgramData | `6zsGWJiR7AB2Fvb3WB2GpY6UVQLy5p4UCo34fprSiuTk` |
| Upgrade authority | `3pWygYMy67eX2goU3CBxRTPYD8mxr9g5EvyoZC1Z74qt` (upgrade slot 324,773,385) |
| V1 ELF | 895,200 bytes, SHA-256 `c83bab75bf6c8665cf549a2bd0f35c18a993e5027590834e4a92a2eb2c0a3b21` |
| V1 Config PDA | `EVEVHBNUQ1gVG3LEMuJJov563CghdPdBB5nXNDHpHEA1` |
| Protocol fee recipient | `CTCLCutCXYxGFdCCEg9o4s8bXC4LAiyvnuYuuMY9ycWD` |
| Top market | `9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM` |
| Top market base mint (Token-2022) | `EqcEv4eVzeXMKAwp1szsCmqZe5kcBqbqE62vi3QMVktM` |
| Quote mint | WSOL `So11111111111111111111111111111111111111112` |
| Top market quote ATA | `Ea2WZFiU4FJwGpkW28nDH5sx591Zda92AMgcQubWAaoD` |
| Top `MarketStaking` PDA | `Ai96KJDYznaGSxw321h5urHVgF36cVgRze2SKmC5CU5i` (absent before attack) |
| Top `StakePosition` PDA seeds | `["stake_position", market, user]` |
| MarketStaking PDA seeds | `["market_staking", market]` |

Explorer: `https://solscan.io/account/9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM`
(program: `https://solscan.io/account/JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J`).

## Environment variables (names only; never commit values)

- `SOLANA_RPC_URL` — Solana mainnet-beta RPC endpoint (no key-bearing URLs in files).
- `SOLANA_KEYPAIR_PATH` — path to Solana CLI keypair JSON (only for broadcast or dry-run with
  your real address).
- `SOLANA_PRIVATE_KEY` — base58 secret key alternative (only if you accept env exposure; prefer
  keypair file / hardware signer; never log or commit).
- `SOLANA_USER_PUBKEY` — read-only pubkey for dry-run when no key is exported.
- `CONFIRM_BROADCAST` — must be exactly `YES` for broadcast.
- `MARKET` — optional market pubkey override (default top market).
- `WRAP_LAMPORTS` — optional WSOL wrap amount (default `1000000`; recovered in-cycle).
- `MIN_NET_LAMPORTS` — optional abort floor (default `1000`; top net 1,152,906).
- `PRIORITY_FEE_MICROLAMPORTS` — optional compute unit price (default `0`; set e.g. `10000`
  for competitive inclusion; adds ~2,510 lamports at 251k CU).
- `COMPUTE_UNIT_LIMIT` — optional compute budget (default `400000`).

## Exact commands

```bash
cd broadcast
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"   # or your RPC
export SOLANA_USER_PUBKEY="2xWN8DxHoeNBzT7XCNnPtdvNFSpARkkqbwsCgmRchiBG" # read-only demo/your address
# Dry-run default (read-only simulateTransaction; no tx sent, no key needed):
./run.sh
# Or directly:
python3 token_mill_execute.py --dry-run --market 9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM
```

Deliberate broadcast (only if you accept economics/race; never echo keys):

```bash
cd broadcast
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"
export SOLANA_KEYPAIR_PATH="$HOME/.config/solana/id.json"
export PRIORITY_FEE_MICROLAMPORTS=10000
CONFIRM_BROADCAST=YES ./run.sh
# For another of the 25 positive markets (see REPORT.md table):
MARKET="<MARKET_PUBKEY>" CONFIRM_BROADCAST=YES ./run.sh
```

## Expected output (live snapshot, dry-run verified)

Preflight: `slot=484406018`, `epoch=1121`, program ELF hash ok (`c83bab...`),
`pending_staking_fees_lamports=2290908`, `market_quote_balance_lamports=2290910`,
`staking_account_exists=false`, rents live `{staking_72:515000, position_112:618000,
ata_165:754475}`, `required_temporary_lamports=3646950` (for demo user with both ATAs missing).
Simulation: `simulation_err=null`, `base_out_raw=26967994`, `user_wsol_after_lamports=3290906`,
`pending_staking_fees_after_lamports=0`, `gross=2290906`, `locked_rent=1133000`,
`tx_base_fee=5000`, `priority_fee=0`, `net=1152906 lamports` (=0.001152906 SOL ≈ **$0.06696**),
`units_consumed=251168`, `message_bytes=892`, `tx_wire_bytes_estimate=957` (fits 1232).

At `PRIORITY_FEE_MICROLAMPORTS=10000` priority fee = ceil(400000*10000/1e6)=4,000 lamports
(net after priority fee 1,148,906; still tiny). All 25 positive markets net total 11,018,739
lamports ≈ $0.64.

## Abort conditions

- Wrong cluster (genesis hash != mainnet-beta `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`).
- ProgramData ELF hash mismatch (program upgraded) or market account owner != V1 program.
- Quote mint != WSOL; base mint owner not Token/Token-2022.
- `pending_staking_fees == 0` (already claimed/front-run or no fees).
- `MarketStaking` exists with non-fresh state (`amount_staked`/`total_vested`/`acc` nonzero):
  new depositor cannot capture (verified negative control).
- Insufficient SOL for temporary capital/rents; simulation error; net < `MIN_NET_LAMPORTS`.
- Signed simulation error; `sendTransaction` error/expired blockhash; transaction exceeds size.
- Any signer/balance mismatch; never proceed if `--dry-run` output differs from expected state.

## Rollback / recovery

- The capture path is one atomic transaction: if any instruction fails, none of the state changes
  land (no half-created staking/deposit). Only the transaction fee (5,000 lamports + optional
  priority fee) is spent.
- If the transaction lands but another staker got there first (claim becomes 0), the simulation
  would have reverted on preflight; if it lands after a race with gross ~0, rents 1,133,000 +
  fee are lost (~0.00114 SOL ≈ $0.066); no principal is lost beyond that; recover ATA rents by
  closing ATAs if desired.
- `MarketStaking` and `StakePosition` rent (1,133,000 lamports per no-staking market) are
  non-reversible in V1 (no close instruction); do not recreate on a market already claimed.

## Private mempool / front-running (non-EVM)

- Solana has **no general private mempool**; transactions propagate via TPU/quorum gossip and
  are ordered/executed by the scheduled leader. Do not rely on secrecy of the raw transaction.
- Mitigations: single atomic transaction (no mid-tx interleaving), use a direct/own RPC or
  stake-weighted TPU path where available, optionally submit via a **Jito bundle** (private
  bundle relay; requires Jito tip; verify current Jito mainnet block-engine endpoint/tip
  accounts before use — not hardcoded here), set an appropriate priority fee
  (`PRIORITY_FEE_MICROLAMPORTS`), monitor leader schedule to land in the next slot, and avoid
  announcing the market/plan. Split transactions are NOT recommended for this path because the
  deposit->claim window is stealable by any first staker; keep everything in one tx.
- Copycat analysis: any observer/indexer of the 604 V1 Market accounts can see
  `pending_staking_fees` and compete with the same deposit+claim. The winner is whichever
  transaction lands first; the loser wastes the 1,133,000 lamport rents + fee. Race risk is high
  and state is mutable every block; this is a monitoring/race opportunity, not a guaranteed pot.

## Cross-chain funding/repatriation (ETH treasury) — summary

- ETH → Solana: LiFi/Relay quote (2026-12-22): 0.002 ETH (~$2.972) -> 0.050573563 SOL
  (~$2.937); fees $0.0309 (LiFi fixed $0.0074? + Relay service $0.0234 + gas fee $0.0001) +
  L1 gas $0.0135, execution ~1 s; aggregator target `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE`
  on Ethereum. Minimum viable smaller quote: 0.0012 ETH ($1.783) -> 0.030289434 SOL with
  $0.0267 fees + $0.0167 gas (covers 0.02993 SOL all-25 minimum only with almost no buffer;
  use 0.002 ETH). Fallbacks: Wormhole Portal (wSOL), deBridge, or CEX withdrawal (Binance/
  Coinbase/Kraken -> Solana; KYC/counterparty risk); no canonical Solana/Ethereum bridge exists.
- Solana → ETH: LiFi/GasZip quote 0.06 SOL -> 0.002298337388 ETH (~$3.415) with fee $0.0087 +
  gas $0.0031, ~9 s; 0.012 SOL -> 0.000459578 ETH fee $0.0017 + gas $0.0024; 0.04 SOL ->
  0.001536111 ETH fee $0.0058 + gas $0.0024. Smaller 0.00071 SOL returned no route (404), so
  accumulate >= ~0.01 SOL for return. Fallbacks: Wormhole Portal wSOL->ETH, deBridge, CEX.
- Gas token acquisition: the same ETH -> SOL bridge delivers native SOL for rent + tx fees
  (0.0506 SOL from 0.002 ETH covers all 25 markets' 0.02993 SOL temporary capital with buffer).
  There is no need to swap tokens for gas; WSOL is wrapped inside the tx and recovered.
- Net repatriated: 0.002 ETH ($2.972) -> 0.05057 SOL -> after 25 markets 0.06159 SOL -> 0.06 SOL
  bridged back = 0.002298 ETH ($3.415) + ~0.00159 SOL dust (~$0.092); net ≈ **$0.53-0.58**
  after all bridge/price costs, compared to $0.64 gross loop net. Still < $5; no path to scale
  without new fee accrual.
