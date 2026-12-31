# EX-392 — Zapfi v1 recipient-unbound withdrawal front-run package (NO-GO at current state)

**Safety:** this package NEVER signs or sends by default. It reads `PRIVATE_KEY` only from the
environment, only when `CONFIRM_BROADCAST=1`, and never prints it. No key or key-bearing RPC URL
is stored in this folder.

## What this would do (if a live victim existed)

Zapfi v1 `TornadoStyleShieldedPool` / `TornadoStyleShieldedPoolERC20` on Arbitrum One verify a
Groth16 proof over `[nullifierHash, outCommit1, outCommit2, root]` only; `_recipient` is calldata
and is not bound. Given a pending victim `withdraw` / `withdrawWithChange` calldata, this script
patches `_recipient` to the attacker and calls the same pool, taking `amount - FEE_RATE*amount/10000`
(0.1% fee to `0x7299bf904382d81aab6655db4b26648e2ee851fb`).

**Current live state is not executable:** all six+ Zapfi pools have zero balances; Arbitrum v1 USDT
`0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1` is `isEmergencyMode=true` and its historical
nullifier is spent; Arbitrum v1 ETH `0x12A9C918008686b5dA394D127d57eC188729BA82` is enabled but
`nextIndex=0`, balance 0. Ethereum/Base/Optimism/v2 pools use the patched 5-signal verifier
(`recipientPublic`) and are empty. Do not broadcast against the stale fixture.

## Files

- `FrontRunWithdraw.s.sol` — Foundry script with preflight checks and `CONFIRM_BROADCAST` guard.
- `run.sh` — default dry-run runner (no key required); broadcast only with `CONFIRM_BROADCAST=1`.
- `submit.sh` — explicit guarded submission helper (refuses unless `CONFIRM_BROADCAST=1`).
- `unsigned_tx.json` — historical fixture tx (block 370824331 calldata, recipient patched to
  `0x…dEaD`); NOT valid at current state (pool emergency/empty/nullifier spent).
- `calldata_fixture_patched.txt` — raw patched fixture calldata (audit reproduction only).
- `foundry.toml` — no external libs (no vendored forge-std).

## Addresses (Arbitrum One, chain id 42161)

| Role | Address |
|---|---|
| v1 ETH pool (enabled, empty) | `0x12A9C918008686b5dA394D127d57eC188729BA82` |
| v1 USDT pool (emergency, empty) | `0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1` |
| Arbitrum USDT | `0xfD086bC7CD5C481DCC9C85ebe478A1C0b69FCbb9` |
| v1 ETH verifier (4 signals) | `0x23b197bca11798d0ab51caa87d567c85e4229a37` |
| v1 USDT verifier (4 signals) | `0xb4a0e6341125331c65ebd634c59c2b9479ade16a` |
| Fee recipient / governance | `0x7299bf904382d81aab6655db4b26648e2ee851fb` |

Explorer: `https://arbiscan.io/address/0x12A9C918008686b5dA394D127d57eC188729BA82`

## Commands (copy-paste; env names only)

Dry-run (default; no key needed):
```bash
export RPC_URL="https://arb1.arbitrum.io/rpc"     # or your own Arbitrum RPC
export RECIPIENT="0x000000000000000000000000000000000000dEaD"  # simulation recipient
export VICTIM_CALLDATA="$(cat calldata_fixture_patched.txt)"
export POOL="0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1"       # or v1 ETH pool
export CONFIRM_BROADCAST=0
./run.sh
```
Expected output at current state: `ABORT: pool emergencyMode=true` (USDT pool) or
`ABORT: pool has zero extractable balance (no live victim funds)` (ETH pool). See
`../evidence/preflight_abort.log`.

Broadcast (only if a real, live victim calldata is captured and preflights pass):
```bash
export RPC_URL="https://arb1.arbitrum.io/rpc"       # use private RPC if desired
export PRIVATE_KEY="0x..."                          # env only; never on CLI/files
export VICTIM_CALLDATA="0x..."                      # live victim calldata
export POOL="0x..."                                 # live vulnerable pool
export CONFIRM_BROADCAST=1
./run.sh
# or ./submit.sh with PRIVATE_RPC_URL set for a protected/private endpoint
```

## Preflight / abort conditions

- chain id must be 42161; `POOL` must have code.
- `isEmergencyMode()` must be false; `isWithdrawalsEnabled()` must be true.
- Pool balance (ETH or ERC-20 `token().balanceOf(pool)`) must be `>= amount` and `> 0`.
- Calldata must be exactly 16 ABI words after selector (516 bytes); nullifier word at word 9
  must be unspent. Any failure reverts before any call.

## Private mempool / ordering

Arbitrum One uses a centralized FCFS sequencer and has no canonical permissionless Flashbots-
style builder relay. Options: submit directly to the Arbitrum sequencer endpoint
(`https://arb1.arbitrum.io/rpc`) or a commercial protected RPC (e.g. bloXroute Protect, if your
account supports Arbitrum) via `PRIVATE_RPC_URL`; otherwise copycat searchers watching the
sequencer feed can copy the same proof and substitute their own recipient. This is a competitive
front-run; do not assume exclusivity. On-chain atomicity: the call is a single transaction; if it
reverts nothing is lost except gas.

## Rollback / exit plan

The call is atomic: either the patched withdrawal succeeds (attacker receives the withdrawal minus
0.1% fee, nullifier spent) or it reverts. There is no partial state. If a competing searcher wins,
the victim's original tx reverts “Note already spent” and the attacker loses only gas (~4.3M
Arbitrum gas ≈ 0.000086 ETH ≈ $0.13 at pinned gas price). Do not send the stale historical fixture.

## Evidence

See `../evidence/historical_fork_test.log` (historical 5 USDT replay at block 370824330, 2/2 pass),
`../evidence/live_state_probe.json`, `../evidence/rpc_raw_key_calls.json`,
`../evidence/negative_controls.json`, and `../evidence/preflight_abort.log`.
