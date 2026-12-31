# EX-268 — NanoPort Aggregator drainer — broadcast package

**Verdict: GO · category `executable_within_budget` · expected net now $104.83 · min capital $1.01.**
All work here is read-only/dry-run by default. **Never run broadcast unless you intend to sign and submit with your own key.** No key is stored in this package.

## What this does
One contract-creation transaction per chain atomically:
1. Deploys `NanoPortWorker` (runtime code exists immediately, so it can receive the NanoPort swap callback).
2. Calls unauthenticated `execute(bytes)` (`0x09c5eabe`) on each live NanoPort helper on that chain using the worker as attacker-chosen pool.
3. The helper callback transfers its own residual USDC/WETH to the worker; the constructor forwards all recovered tokens to `msg.sender`.

The worker is also the fake pool (`token0()`, `token1()`, `swap(address,bool,int256,uint160,bytes)`) and echoes callback data; all calls and transfers are in the same transaction.

## Live targets and expected result at pinned state
Pins: Base block **77020876** (hash `0xb88de157…142bb`), Arbitrum block **537918451** (hash `0x828eb579…1d603`).

- Base (8453): targets `0xe46cD81f44f83f599C5B1959F14EF37301bA9EF6` (828 B), `0xb9049427AA8AD8A82f91E6639cCA8EE4b8B55884` (806 B), `0xf3CECfB9dcFf84EED2f13A634AAC1a506626cA56` (806 B); USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`, WETH `0x4200000000000000000000000000000000000006`.
  Expected recovered: **54.089185 USDC + 0.004728973567248727 WETH** (~$61.38).
- Arbitrum (42161): targets `0xe46cD81f44f83f599C5B1959F14EF37301bA9EF6`, `0xb9049427AA8AD8A82f91E6639cCA8EE4b8B55884`; USDC `0xaf88d065e77c8cC2239327C5EDb3A432268e5831`, WETH `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`.
  Expected recovered: **39.942622 USDC + 0.002443458292142389 WETH** (~$43.71).
- Explorers: https://basescan.org/address/0xe46cD81f44f83f599C5B1959F14EF37301bA9EF6 , https://basescan.org/address/0xb9049427AA8AD8A82f91E6639cCA8EE4b8B55884 , https://arbiscan.io/address/0xe46cD81f44f83f599C5B1959F14EF37301bA9EF6

## Files
- `src/NanoPortDrainer.sol` — outer one-tx constructor + worker/fake-pool implementation.
- `script/Drain.s.sol: DrainScript` — Foundry script; chain id selects Base (3 targets) or Arbitrum (2 targets); reads `PRIVATE_KEY` from env only if set, otherwise simulates from `SENDER`; `vm.startBroadcast()`/`stopBroadcast()`.
- `run.sh` — preflight (chain id, runtime keccak codehash, live USDC/WETH balances, abort if all zero) + dry-run default.
- `submit.sh` — explicit broadcast wrapper requiring `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` from env.
- `tx_unsigned_base.json`, `tx_unsigned_arb.json` — unsigned illustrative creation-tx templates (4,476 / 4,444 byte input; gas `0x14c29f` / `0x17e6f8`). Replace `from` with your address; never paste a key into files.
- `foundry.toml`, vendored `lib/forge-std/` (unlisted in verdict files).

## Exact commands (env var names only)
```bash
cd execution-campaign/reports/EX-268-nanoport-aggregator-unauthenticated-executor/broadcast
export RPC_URL="https://mainnet.base.org"          # or your own Base/Arbitrum node
bash run.sh                                        # DRY-RUN, no key needed

# Broadcast ONLY after reviewing dry-run; use a fresh key/account with gas only
export PRIVATE_KEY="<your key from secure env>"    # never pass on CLI / never leave in shell history
export CONFIRM_BROADCAST=YES
bash submit.sh                                     # Base

export RPC_URL="https://arb1.arbitrum.io/rpc"
bash run.sh                                        # dry-run Arbitrum
bash submit.sh                                     # Arbitrum
```
Env names: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `SENDER` for dry-run (default `0x0000000000000000000000000000000000000711`). The script never prints keys. If `PRIVATE_KEY` is unset, `run.sh`/`Drain.s.sol` only simulate.

## Preflight / abort conditions
- RPC chain id must be 8453 or 42161; `run.sh` aborts otherwise.
- Runtime keccak must equal pinned hashes (`0xa83439fb…424cd3`, `0x6ec58240…66eac`, `0x4e05f794…51a204`); `run.sh` aborts on mismatch.
- Total live USDC+WETH must be nonzero; `run.sh` aborts if all targets are zero.
- Broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`; otherwise refuses.
- Gross value >$100 vs maximum gas cost ~$0.12; no minimum-out needed for drain itself (tokens are directly transferred).

## Private mempool / ordering
Base and Arbitrum are centralized-sequencer L2s with **no public P2P mempool**; Flashbots Protect is Ethereum-mainnet only. Submit directly to the Base/Arbitrum sequencer via a trusted/own RPC (`RPC_URL`), command: `forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" --broadcast --slow -vvvv` (wrapped by `submit.sh`). Do not leak calldata to a public mempool or shared public RPC. The tx is atomic; a copycat who sees it can drain first, in which case your tx reverts (or yields 0) and loses only gas (~$0.02 Base / ~$0.06 Arb max).

## Expected output and exit/repatriation
- Dry-run output: `chain_id=8453`, codehash checks, `live_residual_usdc_raw=54089185 live_residual_weth_raw=4728973567248727`, trace shows `NanoPortDrainer` deployed, helper balances zero, `NanoPortWorker` transferring tokens to sender; gas limit ~1,360,543 Base / ~1,566,320 Arb.
- After broadcast, sender EOA holds USDC + WETH. To exit to ETH treasury:
  1. Swap USDC→WETH on target-chain Uniswap V3 0.05% pool (Base `0xd0b53D9277642d899DF5C87A3966A349A798F224`; Arb `0xc6962004f452bE9203591991D15f6b388e09E8D0`) with a minimum-out/spot check; or bridge USDC directly via Across.
  2. Call WETH `withdraw(amount)` to receive native ETH.
  3. Bridge ETH to Ethereum mainnet via Across SpokePool (Base/Arb → ETH, fee 0.069–0.077%, 6–7 s fill); fallback Relay/official bridge/CEX.
- Rollback: no token approvals are issued. If the constructor reverts, no state changed beyond gas. If it succeeds, tokens are in your EOA and exit steps are independent and retryable; no lock or maturity. If one chain is front-run, the other chain's transaction is independent.
