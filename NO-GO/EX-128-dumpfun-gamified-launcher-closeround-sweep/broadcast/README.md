# EX-128 — Dumpfun Gamified Launcher (Solana) — broadcast package

**Verdict: NO-GO** (category `no_go`). This package is a guarded reproduction/execution
harness for the live path and intentionally aborts at the current live gate.

## Live state (pinned slot 485,521,110; recheck 485,536,033)

- Program `Minefw2Nic7LBvSw9rN59e8wycUzrKMBF2PZzFHKsqd`, ProgramData
  `DDoEbax4kefd6y4foiVotqBdaeRHkvVeY6ywjrAXwwft`, ELF sha256
  `460efb8c49290e8d3a27d73e49f230efbc1ddaad90ca5e28c91ae52db3f59cc0` (matches dossier).
- LC `7P8vw2EyLpdL7d4sCUHfLBfeH9yScQgpaBhTRSVUpE9e`, board
  `Cpd16YtfYxj3HuzSRTztqtikhmwsj3KVtQVFJUZewKy2` (2,713,160,880 lamports; motherlode
  2,672,774,000), round 15 `HHuprFaakDxkzAaEFxfGoyTiPX3oDmYvWDvg2Ss3usPN` (3,698,240 lamports).
- VRF result `g5WKqYCwu9i8h4ZMAesSo8SV3XT2MKpCfwFfScG3rAY` is **unfulfilled** (byte 80 = 0).
- Pending request `6JPpGDQJAVXBirMrKZmy4AYzsuHjTYJF8ABJCSGrExkr` (created 2026-12-17)
  status byte = 0 (Pending). Last successful `FulfillRandomWords` was slot **429,767,479**
  (2026-06-30T00:00:40Z), ~177.8 days before the pin; last VRF program activity was only an
  IDL buffer create/close at slot 484,618,598.

## Files

- `crank.py` — Solana native client (solders + JSON-RPC). Default `--dry-run` is read-only
  preflight. It only signs/simulates/sends when the live VRF gate is open; broadcast requires
  `CONFIRM_BROADCAST=YES` and `SOLANA_PRIVATE_KEY` from env.
- `run.sh` — default dry-run; `--broadcast` refuses unless confirmation + key env are set.
- `submit.sh` — explicit broadcast wrapper (requires env confirmation/key/RPC).
- Requires Python 3 with `solders` (`pip install solders`); no private key is stored in files.

## Commands (copy-paste; use env variables, never paste keys into files)

```bash
# 1) read-only preflight (current expected result: NO-GO gate, no tx signed/sent)
export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"
./run.sh

# 2) optional local simulation after the gate is open (requires SOLANA_PRIVATE_KEY in env)
export SOLANA_PRIVATE_KEY="<base58-secret-key-or-json-array>"
./run.sh --simulate

# 3) broadcast only after reading this README and only if live preflight says gate open:
export CONFIRM_BROADCAST=YES
./submit.sh
```

`SOLANA_RPC_URL` may be a private/staked endpoint (no key-bearing URL is stored here).

## Step semantics and abort conditions

1. **Gate check**: abort with exit 2 on broadcast (exit 0 in dry-run) when
   `VrfResult.fulfilled != 1`, when `next_round` already exists, or board round id != 15.
   Do **not** attempt to send anything while the VRF oracle is dormant.
2. **Step pick** (only after fulfilled=1 and winner_picked=0): creates/sends the
   `pick_winner` instruction (`disc 227,62,25,73,132,106,68,96`) with accounts
   `[authority signer, LC, board, round15 writable, vrf_result writable]`.
3. **Wait**: `reset` has a **3,600s** cooldown. Re-run after >=1 hour.
4. **Step reset+close** (only after winner_picked=1 and cooldown elapsed): sends `reset`
   (`disc 23,81,251,84,138,183,240,214`) followed by `close_round(15)`
   (`disc 149,14,81,88,230,226,234,37` + u64le 15) in the **same transaction**, matching
   historical mainnet tx `66k2NAxa7j6s5gqhubAbGX6beNN697aNAqu17pH93aL7KvJnXeKDJLC9A6F5LpMXUDUwpiH3roVPHhCUNuRDEdCy`.
   Historical tx confirms reset+close can be atomic; use private submission to avoid copycats.

## Expected output at current live state

```
mode=dry-run ...
slot=... vrf_result_fulfilled=0 winner_picked=0 ...
NO-GO: VrfResult is unfulfilled (pending VRF request status 0); project oracle authority key required.
Abort condition hit; no transaction signed or sent.
```

No signature is produced and no transaction is submitted by default. A broadcast attempt
with `CONFIRM_BROADCAST=YES` still exits 2 at the gate without signing/sending.

## Private mempool / ordering route

Solana has **no public EVM-style mempool**; transactions are forwarded to the current
leader/TPU and can be observed by RPC providers/validators. For execution, submit the
`reset`+`close_round` pair as one atomic transaction via a **Jito bundle** (Jito Block
Engine, `https://mainnet.block-engine.jito.wtf/api/v1/bundles`, tip account required) or a
private/staked RPC/direct TPU connection; do not use a public RPC for the final
`reset+close` transaction. The `pick_winner` transaction can be bundled similarly. A copycat
can copy the permissionless `reset+close` instructions after `pick_winner`; the 1-hour
cooldown means the favorable `winner_picked` state is public, so private ordering and tip are
mandatory if the gate ever opens.

## Explorer / rollback

- Program: `https://solscan.io/account/Minefw2Nic7LBvSw9rN59e8wycUzrKMBF2PZzFHKsqd`
- Board: `https://solscan.io/account/Cpd16YtfYxj3HuzSRTztqtikhmwsj3KVtQVFJUZewKy2`
- Round 15: `https://solscan.io/account/HHuprFaakDxkzAaEFxfGoyTiPX3oDmYvWDvg2Ss3usPN`

Rollback: the path is multi-step and non-atomic with respect to the oracle; if `pick_winner`
succeeds but `reset+close` fails or is copied, the only loss is the ~0.000005 SOL fee
(plus the ~0.0018796 SOL reset rent if reset lands without close). There is no borrowed
principal and no position to unwind. If reset lands without close, immediately submit
`close_round(15)` privately (old round holds the rolled-over motherlode only until closed).

## Abort conditions (do not broadcast)

- VRF result unfulfilled / pending request status 0 / oracle still dormant.
- `next_round` exists (already reset) or board round id != 15.
- Cooldown < 3,600s after `winner_picked_at`.
- Simulation error (e.g. `ResetCooldownNotElapsed`, `RoundNotCompleted`, `ConstraintSeeds`).
- Any unexpected program/account/code-hash change vs pinned ELF hash above.
