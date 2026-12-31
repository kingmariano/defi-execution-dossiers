# EX-311 JustBet WINREscrow — guarded replay package (NO-GO)

**Status: NO-GO (`no_go`).** The `emergencyWithdraw` bug is live and fork-proven at the fresh pin, but
the permissionless trigger is missing: the leaf is bound to `msg.sender` and its Merkle sibling proof
is only in the off-chain JustBet/WINR snapshot backend. No public proof download/UI/API, no on-chain
proof data, and **zero** `EmergencyWithdrawal` events exist all-time. Do **not** deposit or broadcast.

## What this package does

- `script/EmergencyWithdraw.s.sol` — Foundry script for `WINREscrow.emergencyWithdraw(uint256,uint256,bytes32[])`
  at `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` (Arbitrum One, chain id **42161**, implementation
  `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`, code keccak
  `0x119e01b57db4a5359797e096d50dac25dd8a1826a32d522d022bc88e9bc2d366`).
- `run.sh` — dry-run/simulation by default (`forge script ...` without `--broadcast`). `--broadcast`
  requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and `PRIVATE_KEY` env (read inside the script, never on
  the command line). `BROADCAST_MODE=YES` is set only by `run.sh --broadcast`.
- `submit.sh` — convenience wrapper; defaults to dry-run.
- `unsigned_tx_template.json` — **placeholder** unsigned tx JSON (proof `[]`; will revert InvalidProof
  on a real root). Build real calldata only with your own proof.
- `foundry.toml` — solc 0.8.28, via_ir; build artifacts redirected to /tmp so the repo stays clean.

## Environment variables (names only; never commit values)

| Variable | Use |
|---|---|
| `RPC_URL` or `ARBITRUM_RPC_URL` | Arbitrum One RPC (default public `https://arb1.arbitrum.io/rpc`; use your own/private RPC for broadcast) |
| `ATTACKER` | The address whose own leaf `(ATTACKER, AMOUNT_WEI, EPOCH)` appears in the snapshot |
| `AMOUNT_WEI` | Raw WINR amount (18 decimals) committed for that epoch |
| `EPOCH` | Historical nonzero epoch `<= currentEpoch` |
| `PROOF_HEX` | Concatenated 32-byte Merkle sibling nodes (hex). **Absent/unavailable => script aborts** |
| `PRIVATE_KEY` | Broadcast-only key (hex), read by the Solidity script from env; never passed on CLI |
| `CONFIRM_BROADCAST` | Must be `YES_I_UNDERSTAND` for `--broadcast` |

No private key is printed or written; the default dry-run uses only public reads and a local
`vm.prank(ATTACKER)` simulation with no signing.

## Exact commands

Dry-run / preflight (safe, read-only; expected to abort with `NO_PROOF_SUPPLIED` unless you actually
hold a proof):

```bash
cd execution-campaign/reports/EX-311-justbet-emergencywithdraw-replay/broadcast
export RPC_URL="https://arb1.arbitrum.io/rpc"
export ATTACKER="<address whose leaf/proof you have>"
export AMOUNT_WEI="1000000000000000000"
export EPOCH="63136"
# export PROOF_HEX="<64 hex chars per sibling, concatenated>"   # only if you actually have a proof
bash run.sh
```

Expected output with no proof (saved `evidence/broadcast_dryrun.log`, live at currentEpoch 63150):
`Preflight(... currentEpoch: 63150, requestedEpoch: 63136, root: 0x64235f…, paused: false,
escrowWinrBalance: 33,110,573.521665967898021884, proofBytes: 0)` then
`ABORT: NO_PROOF_SUPPLIED - off-chain own-leaf Merkle proof unavailable; NO-GO blocker`.

Theoretical dry-run with a real proof (only if the operator ever supplies one):

```bash
export PROOF_HEX="<concatenated 32-byte siblings>"
bash run.sh
```

Broadcast is intentionally gated; **do not use for this NO-GO**:

```bash
export RPC_URL="<private/own Arbitrum RPC>"
export ATTACKER="<your address>" AMOUNT_WEI="<raw>" EPOCH="<epoch>" PROOF_HEX="<hex proof>"
export PRIVATE_KEY="<hex key from env only>" CONFIRM_BROADCAST="YES_I_UNDERSTAND"
bash run.sh --broadcast        # or: bash submit.sh --broadcast
```

## Addresses and explorer links

- WINREscrow proxy: `https://arbiscan.io/address/0xD75a51364440dAF83B78B9888D2b8F28eaC0D280`
- Implementation: `https://arbiscan.io/address/0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`
- WINR token: `https://arbiscan.io/address/0xD77B108d4f6cefaa0Cae9506A934e825BEccA46E`
- WINRBankroll: `https://arbiscan.io/address/0x5eD22F7693fea5A0B45dB31771aa94E941b6df8a`
- Transaction: `https://arbiscan.io/tx/<hash>`

## Preflight / abort conditions (script enforces)

1. `block.chainid == 42161`; `run.sh` also checks `cast chain-id == 42161`; else **ABORT**.
2. `AMOUNT_WEI > 0`; `EPOCH <= currentEpoch`; `merkleRoots[EPOCH] != 0`;
   `emergencyWithdrawn[ATTACKER][EPOCH] == false`; `WINR.balanceOf(escrow) >= AMOUNT_WEI`; else **ABORT**.
3. `PROOF_HEX` missing or not a multiple of 32 bytes: **ABORT (`NO_PROOF_SUPPLIED`)** — this is the
   actual NO-GO blocker for EX-311. Do not deposit funds expecting this script to succeed.
4. `PROOF_HEX` present but wrong for `(ATTACKER, AMOUNT_WEI, EPOCH)` against the stored root:
   `MerkleProof.verify` reverts `InvalidProof` — **ABORT**.
5. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `PRIVATE_KEY`, or with wrong chain:
   **ABORT**.

## Private mempool / ordering / copycat route

Arbitrum One is a centralized-sequencer L2: there is **no public pending-transaction mempool** and no
verified canonical Flashbots Protect/MEV Blocker Arbitrum relay (a test of
`REDACTED/arbitrum` returned an Ethereum-height block, not Arbitrum — do not rely on
it). Submit directly to the sequencer RPC (`https://arb1.arbitrum.io/rpc`), your own/private
Arbitrum RPC, or an account-configured bloXroute/Merkle endpoint if subscribed (UNVERIFIED), and
optionally use Timeboost express lane / priority fee. The Merkle proof is bound to `msg.sender` in the
leaf (`keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))))`), so a copycat cannot
reuse your proof from another address; the blocker is obtaining a proof at all, not MEV theft.

## Rollback / exit plan

- There is no on-chain rollback and `emergencyWithdraw` does not respect `paused`.
- If you already deposited B WINR without a proof, the only non-emergency recovery is the platform's
  normal off-chain withdrawal (`settle` pays recipients when the settler processes it) — do not rely on
  it during an outage. Worst-case loss = deposited B + gas + bridge (~could be the full $500 budget if
  you ignore this NO-GO).
- If a legitimate emergency proof ever becomes available from the operator, validate it against the
  on-chain `merkleRoots[epoch]` with `run.sh` dry-run first; then execute.

## Timing

Pin **block 537910031** (`0x0e31acb3…c6b0`, timestamp **1798594683** = `2026-12-30T01:38:03Z`).
At pin `currentEpoch=63136`; 45 of 46 sampled roots 63091–63136 are nonzero; 59 `Settled` logs in the last
60,000 blocks (~4.25 min/epoch). A k=2 replay would need two roots containing the attacker's leaf over
~8–10 minutes. Root posting is `onlySettler` (off-chain EOA `0x308a…0bFA`) — it cannot be manufactured
permissionlessly, and the backend proof is still missing. No broadcast/sign/transfer was performed by
this audit.
