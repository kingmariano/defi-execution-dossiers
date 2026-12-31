# EX-218 — Enso shared EnsoShortcuts residual-token sweep (NO-GO dust package)

> **Verdict: NO-GO (`no_go`).** The permissionless `routeSingle` → shared
> `EnsoShortcuts.executeShortcut` Weiroll sweep is live and fork-proven on deployed
> code, but total optimized gross value across all productive chains is only
> **$0.529334** (`$0.527110` net in-chain after gas + 0.30% exit fees, before bridge
> repatriation), far below the **$5** minimum. Residual balances are mutable one-shot
> dust; any caller can sweep them first. **Do not broadcast unless you accept
> sub-$5 dust profit.**

## Live targets at exact pins (fresh verification 2026-12-24)

| Target | Chain ID | Router | Shared executor | Token | Live raw balance | Pin (block hash) |
|---|---:|---|---|---|---:|---|
| `sei_wsei` | 1329 | `0x300b3D30aaBf46b05983284f0297D966E92bbeB2` V2 | `0xE532C864B7eD73B5188B8410AD2Acd4a7ed7BA26` | WSEI `0xE30feDd158A2e3b13e9badaeABaFc5516e95e8C7` | `9915753549928844757` | 250636443 (`0xa00f43b9…5640`) |
| `monad_wmon` | 143 | `0xCfBAa9Cfce952Ca4F4069874fF1Df8c05e37a3c7` V2 | `0x0d14f7c957bd15f5Bec423F9b1B51E122D90Fc76` | WMON `0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A` | `18564609245723592659` | 133678149 (`0x45234055…6f73`) |
| `gnosis_weth` | 100 | `0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf` V2 | `0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003` | WETH `0x6A023CCd1ff6F2045C3309768eAd9E68F978f6e1` | `9913033460713` | 49958819 (`0xd7ca8057…08bf`) |
| `op_weeth` | 10 | `0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf` V2 | `0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003` | weETH `0x5A7fACB970D094B6C7FF1df0eA68D99E6e73CBFF` | `2232785579304` | 161272069 (`0xa749c05a…976b`) |
| `op_wsteth` | 10 | `0x80EbA3855878739F4710233A8a19d89Bdd2ffB8E` V1 | `0x7d585B0e27BBb3D981b7757115EC11F47c476994` | wstETH `0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb` | `22839332049383` | 161272069 |
| `op_op` | 10 | `0x80EbA3855878739F4710233A8a19d89Bdd2ffB8E` V1 | `0x7d585B0e27BBb3D981b7757115EC11F47c476994` | OP `0x4200000000000000000000000000000000000042` | `90926762846400328` | 161272069 |
| `bsc_btcb` (gas-negative, excluded) | 56 | `0xF75584eF6673aD213a685a1B58Cc0330B8eA22Cf` V2 | `0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003` | BTCB `0x7130d2A12B9BCbFAe4f2634d864A1Ee1Ce3Ead9c` | `30773193561` | 141281265 |

Block explorer examples: https://seiscan.io/address/0xE532C864B7eD73B5188B8410AD2Acd4a7ed7BA26 ·
https://optimistic.etherscan.io/address/0x7d585B0e27BBb3D981b7757115EC11F47c476994 ·
https://gnosisscan.io/address/0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003

## Files

- `script/EX218Sweep.s.sol` — Foundry script; selects target config by `TARGET`, reads
  `RPC_URL`/`RECIPIENT`; `DRY_RUN` defaults to `true`; reads `PRIVATE_KEY` from env only
  when `DRY_RUN=0`, wraps calls in `vm.startBroadcast(pk)/stopBroadcast()`.
- `test/EX218LiveState.t.sol` — fresh-pin Sei fork test proving full balance sweep and
  direct non-router `executeShortcut` revert.
- `run.sh` — chain-id check, live balance check, dry-run default, broadcast requires
  `PRIVATE_KEY` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX218` +
  `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT` + `BROADCAST_RPC_URL` chain check.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `unsigned_tx.json` / `calldata.txt` — unsigned Sei primary transaction and calldata.
- `foundry.toml` — local build config (no vendored libraries).

## Environment variables (names only; no secrets stored here)

```
RPC_URL                 # required target-chain read RPC
RECIPIENT               # required receiving address
TARGET                  # sei_wsei|monad_wmon|gnosis_weth|op_weeth|op_wsteth|op_op|bsc_btcb (default sei_wsei)
PRIVATE_KEY             # broadcast only; read from env by forge script; never commit/log
BROADCAST_RPC_URL       # optional private RPC for broadcast; defaults to RPC_URL
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND_EX218
ACKNOWLEDGE_NO_GO       # must equal YES_I_ACCEPT_SUB5_DUST_PROFIT
DRY_RUN                 # set by run.sh; script default 1
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run (default; no key, no broadcast)
RPC_URL="https://evm-rpc.sei-apis.com" \
RECIPIENT="0xYourAddress" TARGET="sei_wsei" ./run.sh --dry-run

# Fork test at fresh Sei pin
forge test --match-path test/EX218LiveState.t.sol \
  --fork-url "https://evm-rpc.sei-apis.com" --fork-block-number 250636443 -vv

# Other target dry-runs
RPC_URL="https://rpc.monad.xyz" RECIPIENT="0xYourAddress" TARGET="monad_wmon" ./run.sh --dry-run
RPC_URL="https://mainnet.optimism.io" RECIPIENT="0xYourAddress" TARGET="op_wsteth" ./run.sh --dry-run

# Broadcast (NOT RECOMMENDED: NO-GO; requires explicit confirmations and key in env)
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX218"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_SUB5_DUST_PROFIT"
RPC_URL="https://evm-rpc.sei-apis.com" RECIPIENT="0xYourAddress" TARGET="sei_wsei" ./submit.sh
```

Expected dry-run output: preflight prints chain id, latest block, pinned block, target
addresses and live balance; Foundry reports `Script ran successfully.` then `DRY-RUN
complete; no transaction broadcast.`

## Preflight checks / abort conditions

1. `RPC_URL` or `RECIPIENT` missing, or unknown `TARGET` -> abort.
2. Chain id != target chain id -> abort.
3. `balanceOf(shortcuts) == 0` (already swept by another caller) -> abort.
4. Broadcast: missing `PRIVATE_KEY`, wrong `CONFIRM_BROADCAST` or `ACKNOWLEDGE_NO_GO`,
   or `BROADCAST_RPC_URL` chain id mismatch -> abort.
5. Any revert in script/fork test -> no fallback retry; transaction only loses gas.

## Private mempool / ordering

- **Sei/Monad:** no documented Flashbots Protect/MEV Blocker endpoint; Sei has ~400 ms
  blocks / single-block finality, Monad routes RPC directly to validators. Use a direct
  own-node/private RPC (not a shared public RPC), prebuild/simulate locally, submit a
  single atomic tx; do not publicize calldata. Copycat can only race if it sees the tx
  before inclusion; the residual is public on-chain, so prompt/private submission matters.
- **Optimism / Base (OP Stack):** centralized sequencer has no public pending-tx mempool;
  submit through a private RPC or own node forwarding directly to the sequencer (e.g. a
  private endpoint; verify before use); no documented Flashbots Protect endpoint. Single
  atomic call; MEV risk limited to sequencer ordering/race after observation.
- **Gnosis:** use own node/private RPC or MEV Blocker if supported; no Flashbots Protect
  for Gnosis; single atomic call. **BSC:** private tx via validator/BlockRazor/own node
  (path is gas-negative and excluded).
- Copycat analysis: all state is public; a searcher who sees the pending tx can submit
  the same call with their own recipient and win the residual. Worst-case loss is gas
  only (~$0.0006 optimized); no principal at risk.

## Rollback / exit plan

No token principal is supplied; the call either atomically sweeps the full residual
balance to `RECIPIENT` or reverts leaving state unchanged (loss = gas only). After a
successful sweep, `balanceOf(shortcuts)` for that token is 0 and the tx cannot be
replayed. To realize value: unwrap/swap the token on the target chain (e.g. WSEI→native
USDC on DragonSwap pool `0xcca2352200a63eb0Aaba2D40BA69b1d321174f285`, $4.16M
liquidity), then bridge/repatriate; however bridge/DEX fixed costs and L1 mint gas can
exceed the dust value. If the first tx fails, re-run preflight only while balance > 0;
do not blindly retry with higher gas.
