# EX-05 — XION unordered-transaction replay broadcast package

**Verdict: NO-GO (category `no_go`).** This package is complete and guarded for
completeness, but the live exploit is **not triggerable by an unprivileged actor**:
it needs a block whose exact nanosecond `block.time` equals a signed unordered tx's
`timeout_timestamp` *after* that tx already executed, and there is no permissionless
way to manufacture that equality. Do not broadcast anything from this package as an
economic action. No keys or key-bearing RPC URLs are stored in this folder.

## Files

| File | Purpose |
|---|---|
| `run.sh` | Preflight (`chain-id xion-mainnet-1`, live build `v34.0.0-sec` / `v0.55.2-rc1-xion.1`, `current_plan=null`), confirmation gate (`CONFIRM_BROADCAST=YES`), dry-run default. |
| `replay_unordered_tx.py` | Parses a base64 `TxRaw`, checks `unordered=true` and timeout, checks live node, dry-run default; submits only with `--broadcast` + `CONFIRM_BROADCAST=YES`. Uses no private key. |
| `sign_unordered_tx.py` | Chain-native pure-Python secp256k1 `SIGN_MODE_DIRECT` unordered bank `MsgSend` signer; reads `XION_PRIVATE_KEY` from env only; dry-run default; same broadcast gate. |

## Env vars (names only; never commit values)

- `XION_RPC_URL` — CometBFT RPC (default public `https://rpc.xion-mainnet-1.burnt.com`)
- `XION_REST_URL` — Cosmos REST (default public `https://api.xion-mainnet-1.burnt.com`)
- `TX_FILE` or `TX_B64` — base64 signed `TxRaw` for replay mode (public chain data; no key)
- `XION_PRIVATE_KEY` — optional, only for `sign` mode; 64 hex chars, no `0x`
- `XION_FEE_UXION` (default `10000`), `XION_GAS_LIMIT` (default `300000`) — sign mode
- `CONFIRM_BROADCAST=YES` — required together with `--broadcast` to send anything

## Exact commands

```bash
# 1. Replay preflight / dry-run (default; no broadcast)
export XION_RPC_URL=https://rpc.xion-mainnet-1.burnt.com
export XION_REST_URL=https://api.xion-mainnet-1.burnt.com
export TX_FILE=/path/to/captured_signed_unordered_tx.b64
./run.sh replay

# 2. Sign a new unordered MsgSend (dry-run only; prints tx_bytes_b64)
export XION_PRIVATE_KEY=...          # shell secret, never in a file
./run.sh sign --to xion1nhte6sfx637l9c9j42j4fk09u7mxy92kfaufgdgpkmkg55um8gyqerpc6j \
  --amount 100 --timeout-sec 1797901292 --timeout-nanos 123456789

# 3. Broadcast replay (ONLY on a deliberate, separately approved action; requires both)
CONFIRM_BROADCAST=YES TX_FILE=/path/to/tx.b64 ./run.sh replay --broadcast
```

## Live addresses / pin

- Chain: `xion-mainnet-1`, bech32 prefix `xion`, native denom `uxion` (6 decimals)
- Pinned height `27291157` at `2026-12-22T00:23:17.317930714Z`
  (`CB515DB5...` block id; see `../evidence/raw/block_pinned_27291157_rpc.json`)
- Live binary at check: app `v34.0.0-sec`, cosmos-sdk `v0.55.2-rc1-xion.1`,
  `current_plan: {"plan":null}`
- Probe recipient (MetaAccount instance): `xion1nhte6sfx637l9c9j42j4fk09u7mxy92kfaufgdgpkmkg55um8gyqerpc6j`
- Explorer: `https://www.mintscan.io/xion/transactions/<txhash>`

## Expected dry-run output

- `preflight: chain=xion-mainnet-1 app=v34.0.0-sec sdk=v0.55.2-rc1-xion.1 upgrade_plan=null`
- `tx_raw_bytes=363 signatures=1 unordered=True` (for the sample sign output)
- `timeout_timestamp=...`, `latest_height=... latest_block_time=...Z`
- `DRY-RUN COMPLETE: no transaction broadcast. This package cannot manufacture the exact block-time equality.`

## Abort conditions (enforced by `run.sh` / scripts)

1. Chain id not `xion-mainnet-1`.
2. App version not `v34.0.0-sec` **or** cosmos-sdk version not `v0.55.2-rc1-xion.1`
   **or** a non-null upgrade plan (i.e., v35/fix `v0.55.2-xion.2` deployed).
3. Node catching up.
4. Tx body not `unordered=true` or missing `timeout_timestamp`.
5. `timeout_timestamp` already in the past or equal to the latest committed block time.
6. `--broadcast` without `CONFIRM_BROADCAST=YES`.
7. Any missing `TX_FILE`/`TX_B64` (replay) or missing `XION_PRIVATE_KEY` (sign).

## Private-mempool / ordering route

**None exists.** XION is a Cosmos SDK/CometBFT chain; transactions gossip through the
public P2P mempool / validator RPC. There is no Flashbots/bloXroute/MEV-protect style
private RPC or builder endpoint. Mitigation: run your own sentry/full node and submit
directly to the validator connection, use tight timing, and do not submit to a public
RPC. Even then this does not solve the exact-nanosecond gate. Copycat risk: the replay
tx bytes are public (mempool/prior block); any observer can resubmit identical bytes,
and the signer (victim) pays the fee, so there is no proprietary edge.

## ETH treasury routes (illustrative only; no profit exists to repatriate)

- **ETH -> XION (gas/asset, if ever needed):** Ethereum USDC -> Noble CCTP -> IBC
  `usd-coin` to `xion-mainnet-1` -> swap to `uxion` on XION DEX; or Ethereum
  USDC/WETH -> Axelar -> IBC `axlUSDC`/`axlWETH` -> XION DEX. Fees typically
  ~$1–$5 + destination gas, ~2–15 min, practical minimum ~$10–$20. Failure modes:
  CCTP domain pause, IBC channel/timeout, Axelar gateway/relayer delay, thin XION DEX
  slippage. Fallbacks: centralized exchange withdrawal of XION on XION network (if
  supported); or Osmosis XION -> IBC to XION. Gas token is `uxion`; acquire via the
  same route or CEX. Live bridge quote is **UNVERIFIED** (quote API rate-limited).
- **XION -> ETH:** `uxion` -> XION DEX -> IBC `usd-coin`/`axlUSDC` -> Noble/Axelar ->
  Ethereum USDC, then swap to ETH; or CEX withdrawal. Same fee/time/minimum/risks in
  reverse. Net after bridges: $0 profit to repatriate, and any dust is below bridge
  minimum/fees.
