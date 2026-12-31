# EX-173 PizzaX native BNB miner accrual + self-referral drain — BSC (chainId 56) broadcast package

**Verdict: NO-GO · category `no_go` · pinned block `141276375` (hash `0x90458546...a29c2e8`).**
**DO NOT broadcast for profit.** The bug is live and fork-reproduced: `buyPies(ref)` credits `ovenryMiners = piesUsed/86400`; `getPieSinceLastOven` accrues up to 86,400 s of pie per call, and `ovenPies` credits 20% to a distinct `ref` address, yielding a daily withdrawal stream from the native BNB pool. But the pool holds only **0.010496756579646115 BNB ($4.80 at $457.75/BNB)**; optimized 120-day cycle (30% deposit, ref sink) returns **9,504,419,990,296,272 wei = 0.009504420 BNB gross (~$4.35)**, gas ~$0.26 and round-trip bridge/funding ~$0.10 => **max net ≈ $3.99 < $5**; even the absolute gross-to-pool ceiling $4.80 is below $5 after any gas. Adding USDT/Token miners does not help (USDT pool $0.29 gross vs extra daily gas >$0.3; PizzaX pool $0.0013). No flashloan can cover the multi-day accrual.

## Files
- `src/PizzaXRunner.sol` — `PizzaXRunner` (owner-only `start()` deposits BNB and buys via separate `ReferralSink`, immediately realizes 20% referral bonus; `sell()` calls `sellPies()` and forwards BNB to owner) + `ReferralSink`.
- `script/EX173.s.sol` — preflight (chain 56, live keccak codehashes, owner address, pool non-empty); default `DRY_RUN=true` simulates 120-day optimal-net cycle on a fork with no key; guarded broadcast branches `start` (deploy runner + deposit 30% of live balance) and `sell` (daily `sellPies`, requires `EX173_RUNNER`).
- `run.sh` — default `--dry-run`; `--broadcast-start` / `--broadcast-sell` require `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_BROADCAST_EX-173`, `EX173_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO`, chain id 56, and `EX173_RUNNER` for sell.
- `submit.sh` — guarded wrapper: `./submit.sh start` / `./submit.sh sell`.
- `unsigned_tx.json` — unsigned deploy / start / daily-sell templates (no key/nonce/signature).
- `foundry.toml`, `lib/forge-std/` (vendored, unlisted).

## Addresses (BSC)
| Role | Address / live value at pin |
|---|---|
| Native BNB miner (vulnerable) | `0x0c869D0de4F0f3119b96221C0Ef4849cb1f1E583` — balance `10,496,756,579,646,115 wei` |
| PizzaX-token miner (same code, token balance) | `0x1A504B8b13AC0e80f235D850FC1484EaA7633B51` — 2,846.34 PizzaX ($0.0013) |
| USDT miner (same code) | `0xaE13bba370E2A8D2Fa651C60a4B628CA71615ef0` — 0.289904879 USDT |
| PizzaX token | `0x488739D593DC2BC13Fd738CBaa35498bad5F8556` |
| Miner owner / recAdd | `0x699230c665aEbeF64B8bB4E9218b16cB4a5FFF0a` |
| Pancake V2 PizzaX/WBNB pair | `0x7cb4161cA48617d438Af3c8E130E4D0D8Ec80823` (0.0217 WBNB side) |
| Explorer | `https://bscscan.com/address/0x0c869D0de4F0f3119b96221C0Ef4849cb1f1E583` |

## Env vars (names only; never store values)
- `FORK_RPC_URL` (dry-run fork RPC; default `https://bsc-rpc.publicnode.com`), `PIN_BLOCK` (default `141276375`)
- `EX173_BPS` (default `3000` = 30% of live pool deposit), `EX173_DAYS` (default `120`)
- `RPC_URL` (broadcast BSC private RPC, e.g. `https://bsc.rpc.blxrbdn.com`)
- `PRIVATE_KEY` (broadcast only, read inside Forge from env), `CONFIRM_BROADCAST=YES_BROADCAST_EX-173`, `EX173_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO`
- `EX173_RUNNER` (deployed `PizzaXRunner` address printed by `--broadcast-start`; required for `--broadcast-sell`)

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-173-pizzax-native-miner-referral-drain/broadcast
./run.sh --dry-run
# optional: EX173_BPS=5000 EX173_DAYS=60 ./run.sh --dry-run
```
Expected dry-run output (verified at pin 141276375, `evidence/broadcast_dryrun.log`):
- `EX173_DRY_RUN deposit_wei 3149026973893834` (0.003149026973893834 BNB)
- `EX173_DRY_RUN profit_wei 9504419990296272` (0.009504419990296272 BNB gross)
- `EX173_DRY_RUN pool_after_wei 506522059591126`
- `EX173_DRY_RUN complete: no transaction signed or broadcast`

Broadcast — **NO-GO; expected net <$5, verification only:**
```bash
cd execution-campaign/reports/EX-173-pizzax-native-miner-referral-drain/broadcast
export RPC_URL="https://bsc.rpc.blxrbdn.com"   # bloXroute BSC Protect / private RPC
export PRIVATE_KEY="<loaded from secret env; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-173
export EX173_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO
./run.sh --broadcast-start
# record EX173_RUNNER printed; wait 24h; repeat daily:
export EX173_RUNNER="0x<printed runner>"
./run.sh --broadcast-sell
```
Explorer: `https://bscscan.com/address/0x0c869D0de4F0f3119b96221C0Ef4849cb1f1E583`.

## Preflight / abort conditions
- Chain id must be 56; native miner keccak codehash `0xa3c9018f2c6ec4c285120cd777e48c4b98de4ffce58656d200c5be25a322d528`; PizzaX token keccak `0x5392488d...f18992`; `owner()` must be `0x699230...`; pool balance >0.
- `start`: sender balance ≥ A + 0.0002 BNB gas buffer; bps 1..10000; revert if pool emptied/changed.
- `sell`: `EX173_RUNNER` must have code; caller must be runner owner; call only once per ≥86,400 s window (calling earlier yields less, never more than 1 day per call).
- Broadcast gates/env missing/wrong -> abort.

## Private mempool / ordering
BSC has a public mempool; use **bloXroute BSC Protect** `https://bsc.rpc.blxrbdn.com` (alternatives: 48 Club Privacy `https://rpc.48.club`, PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`, BlockRazor). Deposit `start` is not front-runnable for existing funds except pool price; daily `sellPies` moves pooled BNB and is visible if public; a copycat can deposit and sell its own accounting but cannot withdraw yours; private submission + lower profile minimizes copycat/ordering risk. No private endpoint is guaranteed; worst case gas loss plus lock.

## Rollback / exit
- `start` deploy/deposit revert -> only gas loss. If deposit succeeds, runner holds accounting; referral bonus already sent to owner. Daily `sell` withdrawal is one atomic tx; if before accrual it pays less (never revert unless no pies); wait 24h.
- There is no early principal exit: deposited BNB goes into the pool and only accrues over days; stop condition: if pool balance drops below profit floor or owner changes, stop calling `sell` and write off remaining position (worst-case locked capital = deposit 0.003149 BNB ≈ $1.44 + gas).
