# EX-349 broadcast package — Fibo BinaryPredictionMarketUSDC Pyth update selection (Base)

> **Verdict: NO-GO (category `no_go`).** The oracle-selection code path exists in the
> live verified implementation (`0xaA00...be39`; source matches BaseScan byte-for-byte;
> historical fork at block `47428450` passes 2/2 tests, flipping round 1 from Down to Up
> with a second same-timestamp Pyth update for +0.485 USDC on a 3 USDC pool). But at
> live block **77061601** the market has **no victim liquidity**: the only market in the
> factory has been dormant since block **47929754** (`2026-06-28T12:14:15Z`, **184.65
> days**), `currentEpoch=6144` and `latestCreatedEpoch=6145` are both
> `Cancelled(NoBets)`, and `settlementEpoch=6146` points to a non-existent round
> (`executeRoundTransition` reverts `NoProgress`). Permissionless
> `executeRoundLockAndAdvance` only creates empty rounds; the attacker cannot manufacture
> an opposing bettor, and self-betting both sides loses the 5% fee. **Do not broadcast.**

## Addresses (Base mainnet, chain ID 8453, pinned block 77061601)

| Role | Address |
|---|---|
| Market proxy (EIP-1967/UUPS) | `0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B` |
| Implementation `BinaryPredictionMarketUSDC` | `0xaA00CD3e6456FB500781a87705Dd67F48B72be39` |
| Factory | `0xD6c2509b8bD73BcDda35D784Ad7a8B65685c3b22` |
| USDC collateral | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Pyth Core proxy | `0x8250f4aF4B972684F7b336503E2D6dFeDeB1487a` |
| Pyth implementation | `0x30dc7d7ce20d5fe2b365cf23901ea327eb28a86f` (v1.4.6) |
| Market owner | `0x15dEA525635460C4fB1246B52E3764f8a58a55eF` |
| Treasury | `0x511006a8D7ee0DDD26D7B33e1175731643257ADd` |

Explorer links:
- Market: https://basescan.org/address/0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B
- Implementation: https://basescan.org/address/0xaA00CD3e6456FB500781a87705Dd67F48B72be39
- Factory: https://basescan.org/address/0xD6c2509b8bD73BcDda35D784Ad7a8B65685c3b22
- Pyth proxy: https://basescan.org/address/0x8250f4aF4B972684F7b336503E2D6dFeDeB1487a

## Files

- `script/EX349Exploit.s.sol` — no-dependency Foundry script. `DRY_RUN=1` (default) with
  `STEP_CODE=0` only reads `getMarketState()` and emits a NO-GO notice. Broadcast action
  steps: `1` permissionless `executeRoundLockAndAdvance(empty)`, `2` `betUp/betDown`,
  `3` `executeRoundTransition(lockBlob, closeBlob)` from `LOCK_BLOB_FILE`/`CLOSE_BLOB_FILE`,
  `4` `claim([epoch])`. Broadcast requires `PRIVATE_KEY`; dry-run forbids a key.
- `run.sh` — chain-id 8453, proxy/impl codehash checks, live state/round/USDC balance
  preflight, dry-run default, `--broadcast` double-gated
  (`CONFIRM_BROADCAST=YES_I_UNDERSTAND` +
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_VICTIM_POOL` + `STEP_CODE=1..4`), and a hard abort
  for `STEP_CODE=3` if the target round has no two-sided pool.
- `submit.sh` — delegates to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned example calldata for advance, betUp, historical round-1 transition
  (real signed Pyth blobs from block 47428450), and claim.
- `foundry.toml` — solc 0.8.24, cancun, via_ir, fs read permission for blob files.

## Environment variables (names only)

```
RPC_URL              # required Base mainnet read RPC (chain id 8453)
STEP_CODE            # 0 preflight (dry-run); 1 advance; 2 bet; 3 transition; 4 claim
EPOCH                # required for steps 2/3/4
SIDE                 # 1=Up, 2=Down for step 2
BET_AMOUNT           # optional, default 1000000 (1 USDC, live minBet)
ADVANCE_TIMES        # optional, default 1 (max 8) for step 1
LOCK_BLOB_FILE       # hex path for step 3 (contains 0x-prefixed Pyth update)
CLOSE_BLOB_FILE      # hex path for step 3
PYTH_FEE_WEI         # optional, default 0 (getUpdateFee is 0 on Base Pyth v1.4.6 at pin)
PRIVATE_KEY          # broadcast only; never set for dry-run, never commit/paste
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO    # must equal YES_I_UNDERSTAND_NO_VICTIM_POOL for --broadcast
BROADCAST_RPC_URL    # optional, defaults to RPC_URL
```

No key or key-bearing URL is stored in this package.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no broadcast; no PRIVATE_KEY)
export RPC_URL="<base-mainnet-rpc>"
./run.sh --dry-run

# 2. Broadcast — NOT RECOMMENDED / NO-GO. Requires explicit double acknowledgement:
export PRIVATE_KEY="<dedicated-attacker-key-from-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_VICTIM_POOL"
# Step 1 (advance) and step 2 (bet) are only useful if a live two-sided victim pool appears.
# Step 3 will abort at preflight when round totalUp==0 or totalDown==0 (current state).
STEP_CODE=1 EPOCH=6146 ./run.sh --broadcast
```

## Expected dry-run output (live pinned state)

```
EX-349 preflight
  chain_id=8453 block=77061601 market=0x2ddF...
  proxy_hash=0xd3336001... impl_hash=0xce9c0c35...
  state: currentEpoch=6144 settlementEpoch=6146 latestCreatedEpoch=6145
  round 6144: status=4 totalUp=0 totalDown=0 totalPool=0
  round 6145: status=4 totalUp=0 totalDown=0 totalPool=0
  settlementEpoch round status=0; market USDC=13983172 treasuryAccrued=4573828
  NO-GO: market dormant since block 47929754 (2026-06-28T12:14:15Z, 184.65 days); no live victim pool;
         attacker self-betting both sides loses 5% fee; cannot manufacture a counterparty.
  mode=DRY_RUN (no broadcast). Running read-only forge script...
  StateSnapshot(6144, 6146, 6145)
DRY-RUN complete. No transaction broadcast. No extractable profit exists at current state.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 8453.
2. Proxy runtime codehash mismatch (`0xd3336001...a50d`) or implementation codehash mismatch
   (`0xce9c0c35...80ef`, 18,478 bytes).
3. `STEP_CODE=3` transition on a round with `totalUp == 0` or `totalDown == 0` (current
   state: all recent rounds are empty) → hard abort; no victim pool.
4. `STEP_CODE=2` bet on a round whose status ≠ `Open` (rounds 6144/6145 are `Cancelled`).
5. `--broadcast` without `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, or
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_VICTIM_POOL`.
6. `LOCK_BLOB_FILE`/`CLOSE_BLOB_FILE` missing for step 3, or `PYTH_FEE_WEI` below
   `getUpdateFee` (0 at pin; contract also requires enough ETH for fee).
7. State change: any new open round with two-sided bets (would mean a real victim pool
   reappeared; re-derive economics before acting).

## Private mempool / MEV / copycat analysis (Base)

- Base is an OP Stack L2 with a centralized sequencer and **no public mempool**; Flashbots
  Protect / MEV Blocker are Ethereum-mainnet services with no documented Base endpoint.
  Submit directly to the Base sequencer (`https://mainnet.base.org`) or a private
  provider/own node; do not use a public third-party relay. The sequencer orders
  transactions and RPC operators see submissions, so timing/private orderflow matters.
- Copycat: once a round has a two-sided pool, a searcher seeing the bet or settlement can
  pick their own same-timestamp Pyth update. The bet must land before `lockAt` (public
  cutoff 10s before `lockAt`), and settlement is a separate tx at/after `closeAt` (20s
  after `lockAt`). Mitigation: private submission, single atomic `executeRoundTransition`
  with the chosen close update, monitor `lockPrice`/mempool visibility, small size.
- Worst-case loss: 1 USDC min bet + Base gas/L1 data fee (~$0.03) + bridge/funding fee
  (~$0.08 from Ethereum) per attempt = ~$1.11; the 13.983172 USDC market balance is not
  attacker-extractable (4.573828 USDC `treasuryAccrued` is `onlyOwner`; remainder belongs
  to original bettors' claims/refunds).

## Rollback / exit plan

Positions are internal `BetInfo` entries (no transferable receipt). If a bet is placed on
a round that remains one-sided, `executeRoundTransition` cancels it (`OneSidedRound`) and
`claim` refunds the original stake; if both sides exist and the round settles against the
attacker, the stake is lost to the winning side (worst case full 1 USDC + gas). There is no
admin escape for a non-owner and no token approval to revoke. Do not broadcast on the
current dormant market.
