# EX-370 — Pools CompoundingClaimRecipient fee-stream claim (Robinhood Chain 4663) — broadcast package

**Verdict: GO / triggerable_conditional.** Current claim net now is **-$41.20** (do NOT send now); the live fee stream on legacyB position **505052** reaches **+$5.50 net after build-in bridge/gas buffer** at projected **2026-12-30T12:07:00Z** (conservative attributed-only preflight; ~11:29Z including measured pending fees). Expected net at first window **$5.50**; max realistic **$39.05** (observed keeper claim surplus; theoretical unopposed 24h ~$242); **min capital ≈$47.2** (0.03 ETH working capital). No signing/broadcast performed by the audit agent.

## What this does
`CompoundingClaimRecipient.claim(tokenId, min0, min1)` is permissionless. It pays all attributed ETH + HOOKR to `msg.sender`, then calls `onClaimed`; the contract only requires the caller add `minLiquidityIncrease = 1e20` liquidity to the same position via the owning `FeeSplitter`. Any caller contract can implement `onClaimed`, send claimed ETH/token to PositionManager, call `FeeSplitter.increaseLiquidity(tokenId, 1e20, max, max, "")`, receive leftover assets back, and keep the surplus above the fixed floor cost (~0.2278 ETH at current state). Since current fees are below floor, wait for time-accruing fees; `check_profit.py` refuses before the threshold. Position **505052** (legacyB recipient `0xF952...`, splitter `0xeFF166...`, HOOKR/ETH pool 0x590dcb...) is the only positive stream after a full 39,457-position scan; the active keeper has claimed 6 times in 7 days and may beat us to it.

## Contracts / pool (Robinhood Chain chain id 4663; gas token native ETH)
- legacyB FeeSplitter `0xeFF166AAf189323c58dc27eD1206EB2C37FaACDf` (owns position 505052)
- legacyB CompoundingClaimRecipient `0xF9526dd3361fe0ba6b7a99533ed471d3e808e99a` (`minLiquidityIncrease=1e20`)
- PositionManager `0x58daec3116aae6D93017bAAea7749052E8a04fA7`; PoolManager `0x8366a39cc670b4001a1121b8f6a443a643e40951`; StateView `0xF3334192D15450CdD385c8B70e03f9A6bD9E673b`
- HOOKR `0x18E674231A58c239Dc7DaeDcffE15Ec3A24cff5c`; WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`
- v4 pool id `0x590dcb6a87828bf688b48089a62239b693378f1fb64d2286e6a399ed8c005fdf` (currency0=ETH, currency1=HOOKR, fee 2500, tickSpacing 25, hooks=0, tickLower=-160100, tickUpper=198050)
- Across ETH mainnet SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; Robinhood SpokePool `0xD29C85F15DF544bA632C9E25829fd29d767d7978`
- Explorer: https://robinhoodchain.blockscout.com/address/0xF9526dd3361fe0ba6b7a99533ed471d3e808e99a , https://robinhoodchain.blockscout.com/token/0x18E674231A58c239Dc7DaeDcffE15Ec3A24cff5c

## Environment variables (names only; never commit values)
```bash
export RPC_URL="https://rpc.mainnet.chain.robinhood.com/"  # or trusted private RPC; no key-bearing URLs in files
# set PRIVATE_KEY in env (never write value in files) - dedicated hot wallet only
# optional:
export CAPITAL_WEI=30000000000000000        # default 0.03 ETH working capital
export MIN_PROFIT_WEI=3500000000000000      # default 0.0035 ETH (~$5.5) on-chain guard
export MIN_PROFIT_USD=5.5                   # preflight check_profit.py threshold
export ETH_USD=1568.76617215
export BRIDGE_BUFFER_USD=0.85               # conservative bridge+RH gas buffer
export CONFIRM_BROADCAST=YES                # only broadcast
export BCAST=YES                            # only broadcast
```

## 1) Preflight and dry-run (default; no tx sent)
```bash
cd execution-campaign/reports/EX-370-pools-compounding-surplus/broadcast
python3 check_profit.py --rpc-url "$RPC_URL" --min-profit-usd 5.5 --eth-usd 1568.76617215 --bridge-buffer 0.85
./run.sh --dry-run
```
`check_profit.py` reads live block/position/amounts/slot0, computes exact 1e20 liquidity cost and claim value at pool spot, prints JSON and exits 1 if net after $0.85 bridge/gas buffer < `MIN_PROFIT_USD` (5.5). It is conservative (ignores pending uncollected pool fees ~0.0048 ETH at pin). `run.sh --dry-run` runs check_profit then `forge script` without `--broadcast`; it uses `--gas-limit 3000000` (dry-run simulation uses ~1.73M total gas). Expected output: check_profit PASS (`net_usd_after_bridge_buffer >= 5.5`) and `SIMULATION COMPLETE` with two transactions (deploy PoolsAttacker + attack). Currently (pin 2026-12-30T07:32Z) it correctly ABORTS because net is negative; this is expected until maturity. For a mechanic-only simulation now (accepts loss in simulation; no broadcast):
```bash
SKIP_PREFLIGHT=YES MIN_PROFIT_WEI=0 CAPITAL_WEI=50000000000000000 ./run.sh --dry-run
```
At fork timestamp 1798615990 (`evidence/fork_test_positive_and_negative.log`) the same attack ran with real state: received 0.0738675 ETH + 94,246.10 HOOKR, added 1e20 liquidity, sold leftover HOOKR → 0.0112867 ETH; realized -0.0262610 ETH before gas (negative now), proving atomics/exit/guard.

### Preflight / abort conditions
- wrong chain id (must be 4663)
- `PositionManager.ownerOf(505052) != legacyB splitter` or `minLiquidityIncrease != 1e20` or `amounts(505052)==0` (keeper already claimed; restart monitoring)
- `check_profit.py` net after buffer < `MIN_PROFIT_USD` (5.5)
- on-chain `MIN_PROFIT_WEI` realized profit guard fails → atomic revert (gas-only loss; capital not lost)
- owner ETH < `CAPITAL_WEI + 0.001 ETH`; insufficient gas; sequencer/RPC failure; competitor tx ordered first
- Bridge quote unavailable / Across paused (use fresh quote; fallback canonical bridge)

## 2) Broadcast (only after check_profit PASS and dry-run review; double confirmation)
```bash
export CONFIRM_BROADCAST=YES
export BCAST=YES
export RPC_URL="https://rpc.mainnet.chain.robinhood.com/"  # prefer own/trusted private RPC
# PRIVATE_KEY in env only
./submit.sh
```
ASCII/file/command: **Robinhood Chain has no public pending-tx mempool and no verified Flashbots/MEV Blocker relay.** Submit directly to the centralized sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or your own/trusted private RPC (`RPC_URL`); use sufficient priority fee (priority gas auction, 100 ms blocks, no revert protection). Do not use a public mempool relay; no bundle endpoint is documented. The atomic tx is claim+callback+swap; on-chain profit guard reverts if realized profit < `MIN_PROFIT_WEI`. Re-run `check_profit.py` immediately before send and confirm `amounts(505052)` still nonzero.

## Rollback / exit plan
- If preflight fails or keeper already claimed 505052 (`amounts` reset): do not send; monitor the next fee accrual cycle; loss zero.
- If our tx is ordered after keeper's claim: claim reverts atomically; only gas (~$0.05) lost; capital returns.
- If our tx succeeds but `MIN_PROFIT_WEI` check fails: whole tx reverts atomically (no position liquidity change, no capital lost; gas only).
- If tx succeeds, all ETH (capital + profit) is sent back to owner EOA in same tx; no funds remain in attacker contract. Bridge ETH Robinhood→Ethereum via Across native ETH ~6 s; if Across fails, use canonical Outbox 7-day challenge (ETH remains in EOA). Approvals: attacker contract is temporary; no persistent approvals from EOA required. Do not reuse a stale signed tx after block/time changes.

## Files
- `script/PoolsClaim.s.sol` — guarded Forge script + `PoolsAttacker` (collectFees→claim→increaseLiquidity 1e20→v4 HOOKR→ETH swap→profit guard→sweep to owner); reads `PRIVATE_KEY`, `CAPITAL_WEI`, `MIN_PROFIT_WEI` from env.
- `check_profit.py` — live read-only net preflight; no keys; conservative attributed-only (ignores pending fees).
- `run.sh` — default dry-run; runs preflight unless `SKIP_PREFLIGHT=YES`; broadcast requires `CONFIRM_BROADCAST=YES` and `BCAST=YES`.
- `submit.sh` — explicit double-guarded broadcast entrypoint.
- `tx_plan.json` — sequence, gate, abort conditions, bridge.
- `unsigned_tx.json` — unsigned tx skeleton (no keys/signatures).
- `foundry.toml` — solc 0.8.26, evm_version cancun, via_ir; vendored `lib/forge-std` unlisted.
