# EX-191 DIMO — guarded broadcast package (NO-GO, audit/reproduction only)

**Verdict: NO-GO.** The TwapV3 fallback + empty observation ring works, but DCX is non-transferable, has no redemption and no observable market/exit; realizable value is **$0** and executing costs **~$218.83**. Do not broadcast for profit.

## Files
- `BroadcastDimo.s.sol` — `DimoAttackHelper` + `BroadcastDimo` script. Default run is a full local-fork dry-run at block `99624301` (no key used).
- `submit.sh` / `run.sh` — guarded launcher. Dry-run by default; live mode requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env, `RPC_URL` env (chain id 137), and `NO_GO_ACK=YES`.
- `unsigned_txs.json` — chain 137 calldata templates for helper deployment, 2000 POL fund/start, 125 `rotateStep(i)` calls (one per distinct block), 2000 POL buffer, and `finalize(1_000_000e18)`.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted in verdict files).

## Env vars (names only; never store values in files)
`RPC_URL` (Polygon RPC/archive; dry-run and live), `PRIVATE_KEY` (live broadcast only), `CONFIRM_BROADCAST=YES`, `NO_GO_ACK=YES`.

## Exact commands
```bash
# Dry-run only: forks Polygon at pinned block 99624301, needs no private key, broadcasts nothing.
RPC_URL="$POLYGON_RPC" ./run.sh
# Equivalent direct command:
forge script BroadcastDimo.s.sol --tc BroadcastDimo --rpc-url "$RPC_URL" -vv

# Live helper deployment (GUARDED; intentionally NO-GO):
PRIVATE_KEY="$PK" RPC_URL="$POLYGON_RPC" CONFIRM_BROADCAST=YES NO_GO_ACK=YES \
  ./submit.sh --broadcast
```
Expected dry-run output (also saved in `../evidence/broadcast_dryrun.log`):
`observe(1800) reverted; fallback spot USD/DIMO 10427529533350132`; `DCX minted ... 1000000000000000000000000`; `DIMO paid to receiver 382800465032442964065`; `WMATIC dust left in helper 99702216767072051289`; `NO-GO: DCX non-transferable/no exit; dry-run only`.

## Addresses (Polygon, chain id 137, verified at block 99624301)
- WMATIC `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`
- DIMO `0xE261D618a959aFfFd53168Cd07D12E37B26761db`
- DIMO/WMATIC pool `0x41e64a5Bc929fA8E6a9C8d7E3b81A13b21Ff3045`
- TwapV3 `0x9F69397e4DA560A5189d8cEC1f2c0B6354d48c01`
- DimoCredit `0x7186F9aC35d24c9a4cf1E58a797c04DF1b334322`
- Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`

## Live sequence (if auditing the path)
1. Deploy helper, fund 2000 POL (`fundAndStart`) and 125 `rotateStep(i)` calls i=0..124, **exactly one per distinct block**; each must move tick so Uniswap V3 writes one observation. After 125 blocks call `pool.observe([1800,0])`; it must revert `OLD` (100-byte error).
2. Fund `fundBuffer` with ~1900-2000 POL (WMATIC) for the flashloan repayment shortfall; `finalize(1_000_000e18)` borrows 300,000 WMATIC from Balancer (0% fee), pumps DIMO price, mints 1M DCX to owner, reverses the swap, repays 300k WMATIC. Expected net loss ~3,900.30 WMATIC (~$218.48) + gas; leftover ~99.70 WMATIC dust; DIMO paid 382.80.
3. Optional `helper.sweep(owner)` returns leftover WMATIC/DIMO. DCX remains non-transferable and unsellable.

## Abort / preflight conditions
- Chain id must be 137; check codehashes/cardinality/provider/receiver/rate against `../evidence/live_state_raw.json`.
- Abort if `pool.observationCardinality != 125`, `observationCardinalityNext != 125`, if `pool.observe([1800,0])` succeeds before finalize, if any rotation step fails to advance `observationIndex`, or if gas exceeds budget (~$1).
- **Economic abort:** NO-GO — DCX cannot be sold, transferred, approved, or redeemed; executing always loses ~$219.

## Private mempool / ordering
Polygon PoS has a public mempool; no verified Flashbots/MEV-Blocker private relay. Run the rotation through a direct/own node or trusted RPC and submit the final atomic flashloan tx privately if available. Because the final tx is atomic and net-negative, copycat risk is only gas/revert; do not expose a key-bearing URL.

## Rollback / exit
If rotation aborts: stop, `sweep` helper WMATIC/DIMO to owner. If final tx reverts: Balancer flashloan is atomic, only gas lost. If it succeeds: you hold unsellable DCX and ~99.7 WMATIC dust; no DCX exit exists.
