# EX-232 — Rubic stranded diamond sweep — guarded broadcast package

**This package never signs or broadcasts by default. Dry-run is the default mode. No private key or key-bearing RPC URL is stored in any file.**

## Files
- `unsigned_txs.json` — 19 unsigned transactions across the 10 value-bearing chains (18 ERC-20 sweeps + Pulse native 1100 PLS). Each entry has chain, chain_id, to (diamond), value=0, data (exact calldata), token/amount, block pin.
- `foundry.toml`, `script/SweepRubic.s.sol` — Foundry script that reads `TARGET`, `CALLDATA`, `EXPECTED_CHAIN_ID`, `PRIVATE_KEY`, `CONFIRM_BROADCAST` from env and calls the diamond via `vm.startBroadcast(pk)`. It refuses unless `CONFIRM_BROADCAST=YES` and chain id matches.
- `run.sh` — default `--dry-run` performs read-only `eth_call` (`cast call --from 0x…bEEF`); `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`.
- `submit.sh` — extra guard wrapper for `--broadcast`.

## Addresses (verified fresh 2026-12-30; all codehash 0x7afba65d50d1e86a7cb1d11a317d23bc9a6f720f014ca8b3accf2e0a222d9695, owner 0x00009cc27c811a3E0FdD2Fd737afCc721B67eE8e)
| Chain | Chain ID | Diamond | Tokens (amount raw) | Explorer |
|---|---:|---|---|---|
| Hemi | 43111 | 0xDEDC96a5FA4C3C4A329816E167b620C38A3BB228 | USDC.e 929425; USDT 48001 | https://explorer.hemi.xyz |
| Metis | 1088 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | WETH 167894837870416; m.USDT 28445 | https://andromeda-explorer.metis.io |
| Scroll | 534352 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | sETHFI 128280653835318870; WBTC 14; USDT 98 | https://scrollscan.com |
| Manta | 169 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | USDC 212067 | https://pacific-explorer.manta.network |
| Taiko | 167000 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | USDC.e 65362; USDT 110280 | https://taikoscan.io |
| Linea | 59144 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | WBTC 73 | https://lineascan.build |
| Berachain | 80094 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | WETH 25167276323150 | https://berascan.com |
| Flare | 14 | 0xAf14797CcF963B1e3d028a9d51853acE16aedBA1 | WETH/USDC.e/USDT via GenericSwapFacet | https://flare-explorer.flare.network |
| PulseChain | 369 | 0x6AA981bFF95eDfea36Bdae98C26B274FfcafE8d3 | native 1100 PLS; DAI 524309664862199824 | https://scan.pulsechain.com |
| Polygon zkEVM | 1101 | 0x6AA981bFF95eDfea36Bdae98C26B274FfcafE8d3 | ATF 2573063530977260451; stMATIC 1252400652370781237 | https://zkevm.polygonscan.com |

Zero-fee public integrator (on-chain record, all chains): `0x51c276f1392E87D4De6203BdD80c83f5F62724d4` — verified `integratorToFeeInfo` word0=1, words1–4=0.

## Exact commands (copy-pasteable)
```bash
# Pick one unsigned tx (example: Hemi USDC.e)
EX=execution-campaign/reports/EX-232-rubic-stranded-diamond-sweep
TX=$(jq -c '.transactions[] | select(.chain=="hemi" and .token_symbol=="USDC.e")' "$EX/broadcast/unsigned_txs.json")
export RPC_URL="https://rpc.hemi.network/rpc"          # or a private/sequencer endpoint env value
export EXPECTED_CHAIN_ID=$(echo "$TX" | jq -r .chain_id)
export TARGET=$(echo "$TX" | jq -r .to)
export CALLDATA=$(echo "$TX" | jq -r .data)

# Read-only preflight (no key, no signature, no broadcast)
"$EX/broadcast/run.sh" --dry-run
# Expected output: eth_call returns 0x (success) and prints "DRY-RUN OK: no transaction signed or broadcast"
```

For all entries, repeat with the selected `chain`/`token_symbol`; before sending, read the diamond's token balance and confirm it equals `amount_raw` in the JSON. If balance != amount_raw, abort (the call requires `balanceOf(diamond) >= minAmount` and sweeps the diamond's existing balance; if someone else sweeps first the calldata reverts or sweeps less).

### Guarded broadcast (only if you have decided to broadcast from your own wallet)
```bash
set -a; . ./.env; set +a        # PRIVATE_KEY lives only in env/.env (gitignored); never paste it on CLI
export RPC_URL="..."            # private/sequencer RPC env value; do not embed keys in files
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY              # must already be exported in env
"$EX/broadcast/submit.sh"       # or: "$EX/broadcast/run.sh" --broadcast
```
`run.sh --broadcast` runs `forge script script/SweepRubic.s.sol:SweepRubic --rpc-url "$RPC_URL" --broadcast -vvvv`; the script reads `PRIVATE_KEY` from env via `vm.envUint`, checks `CONFIRM_BROADCAST=YES`, checks chain id and target code.

## Preflight / abort conditions
1. `cast chain-id --rpc-url "$RPC_URL"` must equal `EXPECTED_CHAIN_ID` in the JSON.
2. `cast code` at the diamond must be 5176 B / codehash `0x7afba65d…9695`; `owner()` = `0x00009cc2…eE8e`; `integratorToFeeInfo(0x51c2…)` = [true,0,0,0,0]. Abort on mismatch (upgrade/fix).
3. `balanceOf(diamond)` for the chosen token must equal `amount_raw` in JSON (or >= amount; call would sweep whatever balance exists). Abort if 0 or changed.
4. `run.sh --dry-run` `cast call` must return success (0x; for swapTokensGeneric 0x). Revert → abort.
5. Decline broadcast if gas price estimate × gas > expected gross value of that chain (Linea is already net-negative: skip it).

## Private-mempool / ordering route
No Flashbots Protect/MEV Blocker relay exists on these 10 chains. Submit through the chain sequencer/direct RPC (set `RPC_URL` to the chain's sequencer/private endpoint env value). Taiko is a based rollup (Ethereum proposers); public RPC exposes pending tx to proposers—use lowest-value chains only with private endpoint if available. The transaction is atomic per token and permissionless: any copycat seeing the calldata can replay the same call and take the same pot first. Bound copycat loss = the chain's current pot ($0.006–$0.977; total $2.18). No allowance/approval is exposed. If a private endpoint is unavailable, submit only if you accept losing that pot to a faster replicator.

## Rollback / exit plan
- Each sweep is a single atomic call; if it reverts on-chain, no state changes and only gas is spent. If it lands, the diamond balance for that token becomes 0 and tokens are at the broadcaster address; there is no second step to fail.
- Flare/Pulse generic-swap entries swap inside the same tx to native/WPLS; fork/eth_call preflight confirms router path. After landing, exit tokens to ETH/USDC on the chain DEX and bridge back (or CEX); see REPORT.md §2. Do not bridge dust below minimum — for this dossier the ETH-treasury net is ≈$0, so execution is not economically justified.
