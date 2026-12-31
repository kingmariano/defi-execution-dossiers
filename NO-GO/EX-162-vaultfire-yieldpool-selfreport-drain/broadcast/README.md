# EX-162 Vaultfire `AIAccountabilityBondsV2` — guarded broadcast package

**Verdict: NO-GO** (category `no_go`) — live bug is fork-proven, but all-in net from an ETH treasury is ~$0.13 (local best case ~$0.22), below the $5 GO floor, and the path is non-atomic (7-day timelock).

Never sign/broadcast from this workspace. You broadcast yourself from your own machine with your own key.

## Targets / live state pinned

- Primary Polygon: `AIAccountabilityBondsV2` = `0xdB54B8925664816187646174bdBb6Ac658A55a5F`, `yieldPool=10 POL`, `minimumYieldPoolBalance=10 POL`, `nextBondId=6`, `paused=false`, `yieldPoolEnforced=true`, block **99624650** (hash `0x37faed7c454916f62bddbea520a6e7e7ff93ff98119d1f16d341f42899f62f7f`). Expected stage-1 stake `S=3333333333333333333 wei`; appreciation `9999999999999999999`; stage-2 `aiShare=4999999999999999999` to bond creator and `humanShare=5000000000000000000` to `0xA054f831B562e729F8D268291EBde1B2EDcFb84F`.
- Optional Arbitrum variant: `0xef3A944f4d7bb376699C83A29d7Cb42C90D9B6F0`, block **536382850** (hash `0xce845df81541a705b13efcc744f36be8762b78f882812558c41b9549cc72b94c`), `yieldPool=4285622698880810`, `minimum=5000000000000000`; `Stage1` automatically tops up `D=714377301119190` then uses `S=1666666666666666`; expected net `118956032214143 wei` after 7 days.
- Base (`0x6750D28865434344e04e1D0a6044394b726C3dfE`, `yieldPool=2 wei`) and Avalanche (`0x376831fB2457E34559891c32bEb61c442053C066`, gross 0.000833 AVAX but gas > gross) are excluded: `Stage1` aborts if `aiShare - stake - topup <= 0`.
- Explorer: https://polygonscan.com/address/0xdB54B8925664816187646174bdBb6Ac658A55a5F ; https://arbiscan.io/address/0xef3A944f4d7bb376699C83A29d7Cb42C90D9B6F0

## Files

- `script/Stage1CreateAndRequest.s.sol` — preflight, optional `fundYieldPool` top-up when `yieldPool < minimum`, `createBond`, `submitMetrics(10000 x6)`, `requestDistribution`.
- `script/Stage2Distribute.s.sol` — preflight timelock/ownership, then `distributeBond(BOND_ID)` after 7 days.
- `unsigned_txs.json` — unsigned calldata templates for Polygon and Arbitrum (placeholders/bondIds at pin).
- `run.sh` — dry-run by default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` — explicit broadcast wrapper that still requires env confirmation.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted vendored dependency).

## Environment variables (names only)

- `RPC_URL` — required for dry-run and broadcast (Polygon/Arbitrum archive or private RPC; never commit a key-bearing URL).
- `PRIVATE_KEY` — only for broadcast; must be the bond creator (`aiCompany`). Script reads it only from env, never prints it.
- `CONFIRM_BROADCAST=YES` — required for any `--broadcast`/`submit.sh`.
- `BONDS_ADDRESS` — optional; defaults to Polygon `0xdB54B8925664816187646174bdBb6Ac658A55a5F`. Set to `0xef3A944f4d7bb376699C83A29d7Cb42C90D9B6F0` for Arbitrum.
- `BOND_ID` — required for stage2; read the emitted `BOND_ID_TO_USE_AFTER_7_DAYS` from stage1 (expected 6 on Polygon, 5 on Arbitrum at the pinned state).
- Optional: `FORK_BLOCK` to pin simulation; `SIM_WARP_TO_TIMELOCK=YES` for dry-run stage2 only when no `PRIVATE_KEY` is set.

## Commands

```bash
cd broadcast
export RPC_URL=https://your-rpc.example        # or a key-holding endpoint already in env
# Dry-run stage 1 (no key needed; simulated sender is 0x000...A11cE; no broadcast)
FORK_BLOCK=99624650 ./run.sh stage1

# Broadcast stage 1 (your own funded key; private RPC strongly recommended)
CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL \
  BONDS_ADDRESS=0xdB54B8925664816187646174bdBb6Ac658A55a5F ./run.sh stage1 --broadcast

# Wait >= 7 days (604800 s) after requestDistribution mined; then stage 2:
CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL BOND_ID=6 \
  ./run.sh stage2 --broadcast
```

`submit.sh` is equivalent: `CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL BOND_ID=6 ./submit.sh stage2`.

## Expected output / abort conditions

- Stage 1 logs `expectedNetNative` (`1666666666666666666` on Polygon), `bondId` 6 (Polygon) or 5 (Arbitrum), then sends up to three txs (plus top-up on Arbitrum).
- Abort if: `paused=true`; `yieldPoolEnforced=false`; `yieldPool=0`; top-up+stake yields non-positive `aiShare - stake - topup` (this blocks Base); sender balance `< stake + topup`; `BOND_ID` wrong; `distributionPending=false`; `aiCompany != signer`; 7-day timelock not expired; any RPC chain-id/state mismatch.
- After stage 1, there is **no cancel/refund function** for the bond; the stake `S` is permanently stranded in the contract. If stage 2 fails for any reason, retry only after timelock; worst-case loss is `S` (+ top-up on Arbitrum) and gas.

## Private mempool / ordering

- Polygon PoS has no public, permissionless Flashbots/MEV Blocker relay. Set `RPC_URL` to a private/validator-direct endpoint (for example a bloXroute Polygon private RPC or your own/protected node) and keep stage 1 private. Do **not** submit stage 1 to a public mempool: any searcher can copy `createBond + submitMetrics + requestDistribution` with the same max stake and consume `yieldPool` (pending-distribution check is first-come; the copycat's bond is separate and can front-run your `requestDistribution`). If you cannot obtain a private route, do not execute.
- Arbitrum One: sequencer RPC is first-come ordered with no public MEV mempool; use the sequencer/direct or private RPC via `RPC_URL`; same copycat warning for stage 1.
- Ethereum mainnet (if depositing ETH for the bridge): use Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` as `RPC_URL` for the L1 leg.

## Cross-chain funding / repatriation (all-in economics)

- ETH → Polygon: Relay quote (2026-12-24): 0.00017 ETH → 4.080647 POL, min 3.887224 POL, ~1–4 s, deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` (ETH side); spread cost ~$0.032. Fallback: Across WETH route (not native POL) + Uniswap V3 WETH/WPOL 0.05% pool `0x86f1d8390222a3691c28938ec7404a1661e618e0`, or official Polygon bridge (slow/withdraw delay).
- Polygon → ETH: Relay 5.8 POL → 0.000193178 ETH, min 0.000184137 ETH, ~4 s, deposit contract `0x0729e2a4716d9f7dd17858d5d504426d228697f7`; spread ~$0.029. Fallback: swap POL→WETH on Uniswap V3 pool `0x86f1...` then Across WETH→ETH (Across quotes WETH/Polygon route); official PoS bridge withdrawal is 7-day class.
- ETH → Arbitrum / Arbitrum → ETH: Across SpokePool deposit `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (ETH) / Arbitrum SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`, ~2–6 s; quoted 0.00245 ETH → 0.002445307 ETH and 0.00254 ETH → 0.002525331 ETH (in/out spreads ~$0.007 / ~$0.023 at snapshot).
- All-in repaid to Ethereum ETH after both positive targets: **~$0.126** (quotes/prices in `evidence/calculations.json`). Local-only net (already holding gas on chain, no bridge) **~$0.215**. Both far below $5.

## Rollback / exit plan

- If stage 1 lands and you change your mind before stage 2: there is no cancellation; the bond becomes inactive after distribution and stake is never returned. Best recovery is completing stage 2 to receive the ~50% `aiCompanyShare`.
- If a bridge deposit fails before exploit: Relay/Across refunds to depositor per their intent/order policy; funds remain on origin chain. If gas price spikes before stage 2, simply wait; timelock remains expired (no deadline). If a copycat consumes `yieldPool` first, `requestDistribution`/`distributeBond` reverts and the stake is lost (worst case ~$0.19 Polygon or ~$3.7 Arbitrum including top-up).
- Do not reuse the same bond; do not send to any address other than the pinned contract.
