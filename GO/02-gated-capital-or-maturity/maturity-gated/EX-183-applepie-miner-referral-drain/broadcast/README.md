# EX-183 ApplePie — 100%/day miner accrual + two-address self-referral (BSC, chain id 56)

**Verdict: GO · maturity_gated (90-day plan)**. Expected net at 90-day maturity ≈ **$6.47** (fork-verified end-to-end net after BSC gas, DEX swaps, deBridge round-trip and estimated L1 gas), min capital ≈ **$7.76** (well under $500). Max optimized net ≈ **$7.45** at 210-day horizon.

## Addresses (verified fresh pin BSC block 141277633; fork tests block 141283753+)
| Pool | Miner | Token |
|---|---|---|
| BUSD_OLD | `0x80BA0231ef8264467B38A7858672eF17664e43aE` | BUSD `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` |
| CAKE_CURRENT | `0x4356c2d63e9376024e7E953e18cfC7125e643eE5` | CAKE `0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82` |
| CAKE_OLD | `0xE14Cfe7B3A155Ea27ED24A3301B1A061499C24c9` | CAKE |
| NATIVE_OLD (8%/day) | `0xCB84B415bD61839d4AF48F2926aa05D4039429c2` | native BNB |
Router `0x10ED43C718714eb63d5aA57B78B54704E256024E`; USDT `0x55d398326f99059fF775485246999027B3197955`; WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`.
Explorer: `https://bscscan.com/address/<address>`; tx `https://bscscan.com/tx/<txhash>`.

## What the package does
1. **Deposit (T0):** bridge 0.005 ETH -> BSC BNB via deBridge DLN (0.016558846053832204 BNB). Swap 0.0017 BNB->BUSD and 0.0018 BNB->CAKE via Pancake V2 router directly to `ApplePieVault`; deposit 36% of BUSD_OLD and 36% of each CAKE pool, and 55% of NATIVE_OLD as native BNB, all with `ref = RefVault` (second controlled address).
2. **Ref claim immediately:** `RefVault.claim` calls `sellPies()` once per miner; receives the 20% referral (12.5% old native) and forwards to owner.
3. **Daily claims (days 1..90):** `ApplePieVault.claimAll` calls `sellPies()` on BUSD_OLD, CAKE_CURRENT, CAKE_OLD once/day; NATIVE_OLD claimed every 12 days and day 90 (8%/day accumulation, PIES_TO=1,080,000s). Daily accrual is capped at PIES_TO seconds, so waiting >1 day for the 100%/day pools wastes accrual.
4. **Exit (day 90):** final claim, swap all BUSD/CAKE -> USDT via Pancake V2 (0.25%), wrap remaining BNB (keep `GAS_RESERVE_WEI` 0.001 BNB) -> WBNB -> USDT. Bridge all USDT -> Ethereum USDC via deBridge DLN: live quote `15.067059133306072 USDT -> 14.974412 USDC`, ETA ~12 min. Optional swap USDC->ETH on Ethereum Uniswap V3 0.05%.

## Files
- `src/ApplePieVault.sol` — `RefVault` and `ApplePieVault` (owner-only deposit/claim/sweep; forwards proceeds to owner).
- `script/ApplePieExecute.s.sol` — functions `runDeposit()`, `runClaim()`, `runExit()`.
- `test/DryRun.t.sol` — full 90-day vault flow on a local fork (no key, no broadcast).
- `run.sh` — default **dry-run**; broadcast requires `CONFIRM_BROADCAST=YES_EX183_BSC`, `PRIVATE_KEY` from env.
- `submit.sh` — guarded wrapper (`./submit.sh deposit`, `./submit.sh claim`, `./submit.sh exit`).
- `unsigned_tx.json` — compiled deployment bytecode and unsigned call intents.
- `foundry.toml`, `lib/forge-std/` (vendored, unlisted).

## Exact commands
```bash
cd execution-campaign/reports/EX-183-applepie-miner-referral-drain/broadcast
# Dry-run (local fork, no key, no broadcast; simulates full 90 days):
RPC_URL=https://bsc-dataseed.binance.org ./run.sh dry-run
# Broadcast (explicit env confirmation; keys read from env only):
export RPC_URL=https://bsc-dataseed.binance.org      # or BSC_PRIVATE_RPC_URL
export PRIVATE_KEY=<your funded BSC EOA key>          # never store in files
CONFIRM_BROADCAST=YES_EX183_BSC ./submit.sh deposit
# save REF_VAULT / ATTACK_VAULT from output (run.sh also stores them in /tmp/opencode_ex183_state.env)
# Daily claim via private/validator RPC:
export ATTACK_VAULT=<from deposit output>
INCLUDE_NATIVE=0 CONFIRM_BROADCAST=YES_EX183_BSC ./submit.sh claim
# On days 12,24,36,48,60,72,84,90 use INCLUDE_NATIVE=1:
INCLUDE_NATIVE=1 CONFIRM_BROADCAST=YES_EX183_BSC ./submit.sh claim
# Day 90 (after final claim) exit swaps:
CONFIRM_BROADCAST=YES_EX183_BSC ./submit.sh exit
```
Private mempool: BSC public mempool is front-runnable. Set `RPC_URL` or `BSC_PRIVATE_RPC_URL` to bloXroute BSC Protect (protected RPC), 48Club validator-direct RPC, or NodeReal private tx endpoint (all supplied via env; no key-bearing URLs in files). Example: `forge script ... --rpc-url "$BSC_PRIVATE_RPC_URL" --broadcast --slow`. Copycats cannot steal the in-flight wager/referral (same-tx deposit loses 77.65% before fee), but can race the same pool over 90 days; private submission and daily monitoring reduce this. Worst-case loss if pool drained immediately after deposit by another claimer: net outlay ~$7.76 minus ~$0.19 referral and any residual pool share (bounded by total deposit + gas).

## Expected output (dry-run / broadcast)
- Dry-run fork (log `evidence/fork_90d_broadcast_vault_dryrun.log`): deposits BUSD `706397427790542913`, CAKE_CURRENT `379418389262527090`, CAKE_OLD `129129594798328976`, NATIVE_OLD `9483177571760087` wei; 90-day claim loop; final USDT delta `15067059133306073936` (15.067059 USDT); gas components: deposit+ref `1,781,563`, 90d loop `26,221,031`, exit `552,096` (plus deploy/tx bases estimated → 32.07M gas).
- Bridge in: 0.005 ETH -> 0.016558846053832204 BNB, ETA ~3 min, deBridge quote in `evidence/bridge_quotes_bsc.json`.
- Bridge out: 15.067059133306073936 USDT -> 14.974412 USDC, ETA ~12 min, same evidence file.
- Net: final USDC $14.971 − initial 0.005 ETH $7.729 − BSC gas $0.736 − L1 gas $0.034 = **+$6.47**; gross extraction $7.52 (90d); max optimized $7.45 at 210d.

## Preflight / abort conditions
`run.sh` aborts if chain id != 56; any target pool balance is zero (already drained); required code sizes/addresses missing; vault address missing for claim/exit; `CONFIRM_BROADCAST`/`PRIVATE_KEY` absent in broadcast mode; owner has no BNB for gas; router or deBridge liquidity unavailable. Script `runDeposit` requires `owner.balance >= BNB_FOR_BUSD + BNB_FOR_CAKE + A_native`; swaps use `amountOutMin` equal to the computed deposit; vault deposit checks balance >= amount; claims revert if same-block (zero accrual).
Rollback: deposits are not admin-withdrawable by ApplePie owners (no sweep; only `setAcceptingToken`/seedMarket owner-only); if a claim transaction fails, funds remain in miner accounting and can be claimed next day; if a later stage is aborted, call `exit` early (swaps accumulated balances) and bridge back. Vaults are owner-only; owner can `sweepToken`. Never leave keys in files.
