# EX-359 Clanker (Base) — legacy v4 LP locker H-13 guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`). Do not broadcast.** The vulnerable old locker
`0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496` is still live and unpatched (`collectRewardsWithoutUnlock`
has no caller check), and the PositionManager shared-delta preload works, but at Base block **77,059,838**
the pinned BUNKER position `1146603` has **0 pending fee** (it was 4,045,841.541967855326390380 BUNKER at
dossier pin 76,336,074 and was collected by the next swap's hook). All 325 actively traded tokens in the
last ~560k blocks had total pending fees of only ~$0.42 at spot; the top single pending amount is
0.0000247993 WETH (~$0.038) on token `0x51FF...`; a full 3,114-token view scan of the last ~31 days plus
60 sampled older tokens (all zero) found no token/aggregate above $5. Base gas ~$0.007+ for a 751k-gas
attack already exceeds the top token's gross value; no time-accruing position/lock exists (fees are
auto-collected by the hook at the next swap). See `../REPORT.md` and `../evidence/`.

## Files

- `Exploit.s.sol` — guarded Foundry script; deploys `H13Attacker`, preloads shared PositionManager TAKE delta, calls `collectRewardsWithoutUnlock(TARGET_TOKEN)`, sweeps WETH/token to owner.
- `submit.sh` / `run.sh` — dry-run default; chain-id 8453 guard; broadcast requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` env and warns NO-GO.
- `unsigned_txs.json` — unsigned call/creation template.
- `foundry.toml` — Foundry config (solc 0.8.26, via_ir).

## Pinned state (Base mainnet, chain id 8453)

- **Block:** 77,059,838 (`0x497d6fe`), hash `0x9cd5f67afd6b15a1d477c38d2da7d54fbde7e64b1d723baadac6b18928f72ee1`, timestamp `1798602343` (2026-12-30T03:45:43Z).
- Old locker `0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496`: runtime 24,529 B, code hash `0x49a98b5202a1977a74052a1128c3e01793619d5fe0271bb3bf37276066499e60` (unchanged vs dossier). Owner `0xEea96d959963EaB488A3d4B7d5d347785cf1Eab8`, factory `0xE85A...` (deprecated=true), feeLocker `0xF3622742b1E446D92e45E22923Ef11C2fcD55D68`, positionManager `0x7C5f...`, poolManager `0x4985...`, universalRouter `0x6fF5...`, permit2 `0x0000...22D4`.
- Patched v1.1 locker `0xffA37784D619F228D8B379d287a4D7282e500762`: 24,150 B, hash `0xf442a533bfc818c7808fa68c16be1dbe2800ba4c003f2c6e42cf455ce46b2ab5`; rejects direct calls and has delta guard.
- BUNKER token `0xCe16Ef461d88256D2D80DFD31F0D9E7a9fD59213`, position `1146603`, numPositions 1, owner old locker, liquidity `997519511065749950282714`; pool key `(WETH, BUNKER, 8388608, 200, 0xb429d62f8f3bFFb98CdB9569533eA23bF0Ba28CC)`, poolId `0x22d0...54b3`.
- Fresh pending BUNKER fee = **0** (`feeGrowthInside` equals last for token0 and token1; fee0=0, fee1=0). At dossier pin 76,336,074 exact `fee1 = 4,045,841.541967855326390380 BUNKER` (formula `liquidity*(fgInside-fgLast)>>128` recreates it to the wei).
- Top pending at fresh pin: token `0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07`, fee0 WETH = `24,799,305,727,285 wei` (0.0000247993 WETH = $0.03826 at ETH $1542.8549). Fork attack preloading 99% got `24,551,312,670,012 wei` WETH = **$0.03788** gross, gas 751,390 (~$0.0070 L2 at 0.006000585 gwei, plus L1 data fee).

## Environment variables (names only)

| Env | Purpose |
|---|---|
| `RPC_URL` | Base mainnet RPC (chain id 8453) |
| `TARGET_TOKEN` | old-locker token to collect (default example top pending: `0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07`) |
| `PRELOAD_WETH` / `PRELOAD_TOKEN` | preload TAKE amounts (wei); must be <= pending fee; use ~99% to leave dust for `_handleFees` |
| `PRIVATE_KEY` | key env only (never in CLI/files); dry-run uses public anvil dummy if unset |
| `PRIVATE_RPC_URL` | optional private Base submission RPC (e.g. own node / builder / Merkle) |
| `CONFIRM_BROADCAST` | must be exactly `YES` for `submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-359-clanker-lp-locker-fee-theft/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="https://base-rpc.publicnode.com"
export TARGET_TOKEN="0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07"
export PRELOAD_WETH=24551312670012
export PRELOAD_TOKEN=0

# dry-run only (default; no signing, no broadcast)
./submit.sh --dry-run

# broadcast ONLY after reviewing full evidence and with explicit env confirmation:
export PRIVATE_RPC_URL="<your private Base route / own sequencer-forwarding RPC>"
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="${PRIVATE_KEY:?key in env only}"
./submit.sh --broadcast
```

## Preflight / abort conditions

- `cast chain-id` must equal 8453.
- Old locker code hash / runtime must remain as listed; script requires code exists and `TARGET_TOKEN` set.
- Compute pending fee for `TARGET_TOKEN` with the StateView formula in `../evidence/bunker_live_state.json`; abort if pending value <= gas cost + bridge cost. At pin all pending values fail this test (top gross $0.038 vs gas ~$0.007+ and bridge ~$0.05+ minimum).
- `PRELOAD_WETH`/`PRELOAD_TOKEN` must be <= pending; leave ~1% dust (or at least enough for `_handleFees`); if `collectRewardsWithoutUnlock` reverts the whole tx reverts atomically.
- Broadcast requires `CONFIRM_BROADCAST=YES` and key only in env; never submit to public mempool.

## Cross-chain funding/repatriation (ETH treasury)

- **ETH -> Base:** live Relay quote (2026-12-30, 0.01 ETH): output `0.009980110549801193 ETH`, fee `0.000019889450198807 ETH` (0.199%), ~1 s, 1 step. Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` depositETH (~2-5 min, L1 gas). Base gas token is ETH; no gas-token swap needed.
- **Base -> ETH (proceeds WETH):** live Relay quote for 0.01 WETH: output `0.009949559666006549 ETH`, fee `0.000050440333993451 ETH` (0.504%), ~5 s, 2 steps (unwrap/swap + bridge). Fallback: Uniswap v3/v4 WETH->ETH unwrap + canonical L2StandardBridge `0x4200000000000000000000000000000000000010` withdraw (7-day challenge) or CEX. For $0.038 gross, bridge fee alone (~$0.0002 on $0.038 proportional; fixed minimum ~$0.50?) makes repatriation uneconomic; keep WETH on Base if ever.
- MACRO: for the exploit's token proceeds, sell only if value > gas+bridge; at pin no token qualifies.

## Private mempool / ordering (Base)

- Base is an OP Stack L2 with no public pending-tx mempool; the sequencer orders directly. Submit through an own node / direct sequencer RPC or private builder/relay (e.g. `https://base.merkle.io` or your private endpoint via `PRIVATE_RPC_URL`), with priority fee; do not use a shared public RPC for value-bearing exploit txs.
- Copycat: `collectRewardsWithoutUnlock` is permissionless and state-dependent on pending position fees; any observer/competitor can race to call it with their own preload (or the pool hook's next swap auto-collects honestly). The top pending amount is ~$0.038; a rational searcher will not spend more gas than the fee, so stealing is not economically contested, but any pushy bot could front-run. Atomic single-tx attack bounds loss to gas (~$0.007+).

## Rollback / exit plan

- The attack is a single atomic tx (unlock -> preload TAKE -> collect -> sweep); if it reverts nothing changes and only gas is lost.
- If it succeeds, attacker receives preloaded WETH/token to owner in same script. No borrowing/repayment and no residual state. Seed tokens in old locker are not attacker funds (they are the locker position's fee tokens); attacker only takes preloaded amount, netting against PositionManager delta. No approvals except inherent PositionManager/PoolManager flow.

## Explorer links

- Old locker: `https://basescan.org/address/0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496`
- Token top pending: `https://basescan.org/token/0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07`
- BUNKER: `https://basescan.org/token/0xCe16Ef461d88256D2D80DFD31F0D9E7a9fD59213`
- FeeLocker: `https://basescan.org/address/0xF3622742b1E446D92e45E22923Ef11C2fcD55D68`
