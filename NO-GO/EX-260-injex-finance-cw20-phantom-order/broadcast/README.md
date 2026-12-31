# EX-260 Injex Finance — guarded broadcast package (NO-GO)

**Do not broadcast for profit.** At fresh Injective pin block **198202797**
(`2026-12-30T01:14:42Z`, block hash `PeQgex8mDQ66oMryEZRdQXboIOP7D3Q2nnXO8+Egclo=`)
the limit contract `inj1t6wtlwelwjzej9srwc80u6e7f8mj3j7m0wgqx0` (code id 1082, code hash
`433250C91CAD02896B987F0177D4AED282EC570CE15F44E771B7F461F8A2A82B`) holds **0 DOJO**
and no other open CW20 escrow; the single CW20 token ever used was DOJO and its live
`balanceOf(limit)` is **0**. The phantom-order code path is still present in the deployed
wasm (fresh cosmwasm-vm replay PASS), but the setup fee alone is 0.01 INJ (≈ $0.0495), so
current expected net is **$0 / negative** until a new CW20 escrow is deposited.

## Files

- `execute.py` — read-only preflight and guarded Cosmos SDK broadcaster (uses `cosmpy`
  already installed in the workspace; reads `PRIVATE_KEY`/`MNEMONIC` only from env in
  broadcast mode, never prints keys).
- `run.sh` — default `--dry-run`; `--broadcast` requires explicit confirmations and keys.
- `submit.sh` — wrapper calling `run.sh --broadcast`.
- `unsigned_msgs.json` — three-message CosmWasm sequence template (`pay_fee` → phantom
  `receive` `CreateOrder` → `cancel_order` for next id 454). Current target balance is 0,
  so it is a template only and aborts before broadcast.

## Exact commands

Dry-run (read-only preflight; no key):

```bash
cd execution-campaign/reports/EX-260-injex-finance-cw20-phantom-order/broadcast
INJECTIVE_LCD="${INJECTIVE_LCD}" ./run.sh --dry-run
```

Broadcast (only if a live CW20 escrow is independently verified; requires env flags):

```bash
cd execution-campaign/reports/EX-260-injex-finance-cw20-phantom-order/broadcast
INJECTIVE_LCD="${INJECTIVE_LCD}" \
TARGET_CW20=inj1zdj9kqnknztl2xclm5ssv25yre09f8908d4923 \
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX260 \
ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_ESCROW \
PRIVATE_KEY="${PRIVATE_KEY}" \
./submit.sh
```

(Or set `MNEMONIC` instead of `PRIVATE_KEY`; never store/commit keys.)

## Addresses / preflight checks

- Chain: `injective-1` (Cosmos SDK / CosmWasm). Limit contract:
  `inj1t6wtlwelwjzej9srwc80u6e7f8mj3j7m0wgqx0`, code id 1082, data hash
  `433250C91CAD02896B987F0177D4AED282EC570CE15F44E771B7F461F8A2A82B`.
- Target CW20: DOJO `inj1zdj9kqnknztl2xclm5ssv25yre09f8908d4923` (18 decimals).
- Limit bank balance at pin: `4171000000000000005` inj raw = 4.171 INJ (4.071 INJ open
  native-order escrow + 0.1 INJ fee surplus); plus bank escrows for open native orders
  exactly matching open-order liabilities. These bank/IBC balances are NOT reachable by
  the CW20 `cancel_order` Wasm execute path, and the deployed contract has no public
  withdraw/return function.
- Preflight verifies chain id, code hash, DOJO balanceOf(limit), bank balances, state
  order count and computes next order id (`454` at pin).

## Expected output / abort conditions

- Dry-run currently prints `NO LIVE CW20 ESCROW (target balance 0)`, `NO-GO`, `DRY-RUN
  complete` and exits 0 without loading any key. Recorded in `evidence/broadcast_dryrun.log`.
- Broadcast aborts (exit 2) if DOJO balance at limit is 0, chain id/code hash mismatches,
  confirmations missing, or key absent. Never sends a transaction when zero escrow.
- Explorer links: `https://explorer.injective.network/contract/inj1t6wtlwelwjzej9srwc80u6e7f8mj3j7m0wgqx0`
  and `https://explorer.injective.network/transaction/<txhash>` after any future broadcast.

## Private mempool / ordering

Injective is a Cosmos SDK chain with a public mempool (CometBFT); no EVM private-builder
endpoint (Flashbots etc.) applies. Mitigation: submit through your own node/RPC, preflight
and simulate the three-message sequence, keep the fee at the network minimum, and act
atomically in one tx. Copycat risk: any observer of a future phantom CW20 drain can copy
the exact `receive`/`cancel_order` with their own `sender` if they see the tx; to avoid
front-running use a direct validator/own-node path and do not publicize calldata. Current
state has zero escrow so there is nothing to copy.

## Rollback / exit plan

The three messages are in one tx; if any fails the entire tx reverts atomically and only
gas is spent. After `cancel_order` transfers DOJO to the attacker, exit DOJO on Helix/Dojo
Swap to INJ; if no liquid exit exists, realizable value is $0. Repatriate INJ to ETH via
Injective Peggy (`0xF955C57f9EA9Dc8781965FEaE0b6A2acE2BAD6f3`, ~$10 withdrawal fee) or CEX.
For current state no exit is warranted: expected profit is $0 and the fee is a loss.
