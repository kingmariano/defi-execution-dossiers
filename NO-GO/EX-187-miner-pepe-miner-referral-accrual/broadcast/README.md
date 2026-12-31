# EX-187 broadcast package — Miner PEPE (BSC 56)

**VERDICT NO-GO** (`no_go`): expected 7-day net ~$0.40, best 30-day net ~$0.62, hard cap = miner pool
`0.001902993553181139 BNB` (~$0.87) — all below $5 and 7-day lock >24h. This package is provided for
auditability/reproducibility only. **Do not broadcast on mainnet.**

## Files

- `run.sh` — guarded launcher: default `--dry-run` runs the fork test at pin 141282937 and read-only plan;
  `--broadcast` requires `PRIVATE_KEY`, `PHASE`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`, and `REF_ADDRESS`/`REF_PRIVATE_KEY` as needed.
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `script/EX187Phases.s.sol` — Foundry `vm.startBroadcast()` per-phase script (`PHASE=plan|buy|refSell|sell`);
  reads `PRIVATE_KEY`, `REF_PRIVATE_KEY`, `RPC_URL`, `REF_ADDRESS`, `DEPOSIT_WEI` from env only.
- `test/EX187Fork.t.sol` — fork test at block 141282937 (pin state, 7d dossier path, 30d scan, immediate
  referral loss, reward proxy revert).
- `unsigned_tx.json` — unsigned calldata/value templates (buyPepes with ref, sellPepes).
- `foundry.toml`, `lib/forge-std/` (vendored, not listed in verdict.files).

## Dry-run (no key, no tx)

```bash
cd execution-campaign/reports/EX-187-miner-pepe-miner-referral-accrual/broadcast
export RPC_URL=https://bsc-dataseed.binance.org
./run.sh --dry-run
```

Expected: 6 fork tests PASS; pool balance 1,902,993,553,181,139 wei; 7d profit +929,467,160,388,638 wei;
immediate referral-only net -794,534,868,673,107 wei; 30d best profit 1,520,183,104,881,411 wei; reward
proxy claim reverts. Preflight aborts on chain id !=56, codehash mismatch, or empty pool.

## Broadcast (NOT RECOMMENDED, NO-GO)

```bash
export RPC_URL=... PRIVATE_KEY=... REF_ADDRESS=0x... PHASE=buy
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187 ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO
./run.sh --broadcast
# later: PHASE=refSell with REF_PRIVATE_KEY env; then PHASE=sell from A every >=86400s
```

Env vars are names only; keys come from env and are never printed or stored in files.

## Addresses / explorer

- PepeMiner: `0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F` — https://bscscan.com/address/0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F
- MPEPE staking miner: `0x26e6B07013748a1C9C12ff17A51A95e40456689C`
- CAKE miner: `0x18951EEe359A98fFC22b7F22641Db6E7f8571A5A`
- MPEPE token: `0x6d306C2C9CD931160763D99376a68C14D33DC954`
- InGamePepeReward proxy: `0x0E7F2229F4741a2Df3EC47c341D3605e2a984F7d`

## Funding / exit / ordering

- ETH treasury → BSC via Stargate/Axelar/cBridge or CEX (fixed fee ~$0.5-$2 > expected profit); swap to
  BNB on Pancake V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E` or withdraw BNB from CEX.
- BSC → ETH via reverse swap/bridge/CEX; fixed costs exceed profit.
- BSC has public mempool/no free Flashbots relay; use private RPC (bloXroute BSC/NodeReal) or own node if
  ever broadcasting; economically irrelevant here (<$1 profit). No atomic flashloan possible (86,400s
  accrual); capital is dust. Abort if pool balance falls (hard cap $0.87) or codehash changes.
- No rollback: deposits cannot be withdrawn early; only `sellPepes()` over time. See root `REPORT.md` and
  `evidence/UNVERIFIED.md` for full analysis.
