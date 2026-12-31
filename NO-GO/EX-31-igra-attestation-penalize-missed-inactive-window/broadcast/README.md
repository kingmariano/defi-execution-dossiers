# EX-31 — Broadcast package (Igra Attestation `penalizeMissed`)

**Status: NO-GO at pinned block 24820595 (2026-12-22).** There is no eligible victim now.
This package is complete so it can be used the moment a future attester lifecycle transition
creates an eligible window. It is read-only until the user explicitly sets the confirmation gate.

## Network constants
- Chain: Igra Mainnet, chain ID `38833` (`0x97b1`)
- RPC: `${RPC_URL}` (public endpoint: `https://rpc.igralabs.com:8545`)
- Gas token: native iKAS (18 decimals), gas price at pin `1,000,000,000,000` wei (`1000 gwei` / `0xE8D4A51000`)
- Attestation Diamond (EIP-2535 proxy): `0xc24Df70E408739aeF6bF594fd41db4632dF49188`
- Active Challenger facet: `0x3aF8676BAC6b37382848c7b0e9443e67B625C65D`
- IGRA ERC20: `0x093d77d397F8acCbaee0820345E9E700B1233cD1`
- Explorer: https://explorer.igralabs.com/address/0xc24Df70E408739aeF6bF594fd41db4632dF49188
- Function: `penalizeMissed(address attester, uint32 l2BlockNumber, uint64 nextWindowDaaScore, uint32 daaScoreDelta)` selector `0xd93606ef`

## Env vars (names only — never commit values)
| Var | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Igra RPC endpoint |
| `PRIVATE_KEY` | dry-run / broadcast | Sender key (never printed) |
| `ATTESTER` | yes | Currently-Active victim attester address |
| `L2_BLOCK_NUMBER` | yes | Selected missed L2 window start block (must be 257..512 blocks old at execution) |
| `NEXT_WINDOW_DAA_SCORE` | yes | `nextWindowDaaScore` for that window |
| `DAA_SCORE_DELTA` | yes | `daaScoreDelta` for that window |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES_BROADCAST_38833_IGRA` |
| `SENDER` | optional preflight | Address used only for the `cast call` preflight (`eth_call`); defaults to a dummy address |

## Exact commands (copy-paste; no key values embedded)

```bash
cd execution-campaign/reports/EX-31-igra-attestation-penalize-missed-inactive-window/broadcast

# 1. Read-only preflight (no key needed; uses RPC_URL only)
RPC_URL="https://rpc.igralabs.com:8545" \
ATTESTER="0x..." L2_BLOCK_NUMBER="..." NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." \
./submit.sh --preflight

# 2. Dry-run simulation (default; NO --broadcast, nothing is sent)
RPC_URL="https://rpc.igralabs.com:8545" PRIVATE_KEY="0x..." \
ATTESTER="0x..." L2_BLOCK_NUMBER="..." NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." \
./submit.sh

# 3. Broadcast ONLY after dry-run succeeds and you accept the risk
RPC_URL="https://rpc.igralabs.com:8545" PRIVATE_KEY="0x..." \
ATTESTER="0x..." L2_BLOCK_NUMBER="..." NEXT_WINDOW_DAA_SCORE="..." DAA_SCORE_DELTA="..." \
CONFIRM_BROADCAST="YES_BROADCAST_38833_IGRA" \
./submit.sh --broadcast

# Alternative: run.sh is a thin wrapper with identical arguments
./run.sh --preflight
```

## What `submit.sh` checks (aborts on any failure)
1. `RPC_URL` present; `cast chain-id` equals `38833`.
2. Addresses valid; `ATTESTER` status == `1` (Active) at current block.
3. Effective stake > 0 and expected missed reward `floor(floor(staked/11520)/2) > 0`.
4. Diamond holds enough IGRA to pay the reward.
5. Preflight `cast call` from `SENDER` of the exact calldata succeeds (this catches wrong window age, non-selected attester, already attested, penalty cooldown, oracle mismatch).
6. Dry-run `forge script` without `--broadcast` succeeds; broadcast additionally requires `CONFIRM_BROADCAST=YES_BROADCAST_38833_IGRA`.
7. Never prints `PRIVATE_KEY` or `RPC_URL`; no key is written to disk.

## Expected output
- Current state (pinned block 24820595): **aborts** in preflight. There is no eligible victim.
  Reason examples returned at pin: old historical window `0xdedf0736` (`PenaltyWindowExpired`), PendingExit
  attester `0x4a717dae` (`AttesterNotActive`). `cancelExitRequest()` from an unregistered caller reverts
  `NoExitPending`; `activate()` reverts `ActivationDelayNotPassed`.
- Future eligible state: preflight prints the attester status, stake and expected reward; dry-run logs a
  successful simulated call; broadcast prints the transaction hash and returns after inclusion.

## Abort conditions
- Chain ID not `38833`.
- Attester not Active, no eligible selected missed window in the 256..512 block range, or penalty cooldown active.
- Expected reward is dust/zero; Diamond IGRA balance insufficient; `cast call` reverts.
- Any sign the Challenger facet code hash changed (`0x1f8ec26839e7663ad450e06580465b3936e1f1a58847eb87d37503c15ac81c97` at pin) or facets were cut.

## Files
- `script/PenalizeMissed.s.sol` — Foundry script with `vm.startBroadcast()` reading `PRIVATE_KEY` / `RPC_URL`.
- `unsigned_tx.json` — unsigned tx JSON using the on-chain historical example calldata (block 23686758).
- `calldata_example.hex` — raw calldata of that historical on-chain exploit tx.
- `foundry.toml`, `submit.sh`, `run.sh`.

## Private mempool / ordering
Igra has no persistent public mempool, no builder auction and no Flashbots-style private RPC
(per Igra docs “MEV on Igra”; ordering flows through Kaspa L1). Submit through your own/trusted RPC.
The incumbent challenger `0x97efb8a5af10900d0705a41d5bdfd91b4d60901b` executed the last real
transition exploit on-chain at block 23686758 and is still active, so the race is likely lost if the
victim transition is public. Monitor activation/cancel events continuously.

## Cross-chain gas / exit notes
- Native gas iKAS is bridged from Kaspa L1 KAS via the entry transaction minimum (10 KAS per KAT
  Bridge UI; 100 KAS per Igra protocol skill docs — verify live before funding). Entry address:
  `kaspa:ppvnxxzm0rr37zpnwux2f2ntvfpr4uqdpm7zsvsztg3en92r7gs0wkmr72q9n`, tx-id prefix `97b1`.
- Reward is IGRA. Swap IGRA -> WiKAS on Zealous Swap pool `0xe3ec97320ab56f7d4401ba3a5e99ae1a118c25b8`,
  then WiKAS -> USDC on pool `0x7826f5421c324590b1c21d22231c48ad059cbe45`, then Hyperlane USDC route
  `0xA5b8BF902b2844dA17d4506cc827F7F1681735E7` (Igra) -> `0xC3f8B34587EB403FC30a161d6A35cB724A3b273E`
  (Ethereum): 0.1% token fee + 4.524560555519574 iKAS native gas quote (~$0.095 at pin), ~2-5 min.
- Do **not** use `KasExitBridge` (`0x4bb88C213d3eD9dc4bae694f1bc1bF745903b2d0`) for a single reward:
  live `getConfig()` min exit is 10,000 KAS (~$209), max 250,000 KAS, fee 0, throttled 25 exits /
  1,000,000 KAS per 86,400 blocks, manual multi-sig release 48-72h.

## Command / script safety
Never run `--broadcast` without your own review. This repo never signs or broadcasts anything.
