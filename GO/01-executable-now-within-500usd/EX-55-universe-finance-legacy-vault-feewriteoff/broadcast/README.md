# EX-55 broadcast package — Universe Finance legacy v1 vaults (Ethereum mainnet)

> **Verdict: GO — `executable_within_budget`.** Both legacy vaults still omit `tokensOwed`
> from `getTotalAmounts()` at block **26,682,521**. 0.33 WETH capital (~$489.59) captures
> hidden fees from vault #1 and vault #2, exits to ETH, and nets **~$352.24 now** after
> swap + gas (gross exit $352.47, gas $0.23). **Never broadcast from a file containing a key
> or share a key in commands; use env variables only.**

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address |
|---|---|
| Legacy vault #1 (USDC/WETH 0.3%) | `0xDba8d7Fd59a1406A5F101680230802B131c56aED` |
| Legacy vault #2 (WBTC/WETH 0.3%) | `0x49bA6F7E2C6eeEB6b8aFeBFa9333d23223592Af8` |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |
| USDC | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` |
| WBTC | `0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599` |
| UniV3 SwapRouter02 (exit) | `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` |
| UniV3 USDC/WETH 0.05% pool | `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` |
| UniV3 WBTC/WETH 0.05% pool | `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0` |
| UniV3 USDC/WETH 0.3% pool (fallback) | `0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8` |
| UniV3 WBTC/WETH 0.3% pool (fallback) | `0xCBCdF9626bC03E24f779434178A73a0B4bad62eD` |

Expected codehashes:
- V1 `0xbd389ef308a2d07f73053750bc2625b812302bd81a80c1584f9d0be0cf0a7856`
- V2 `0x38c4e12ca0d2ea9f2b6cfa4425ae2a66945c683c827b7f389e26be8773ca5407`

Explorer links:
- https://etherscan.io/address/0xDba8d7Fd59a1406A5F101680230802B131c56aED
- https://etherscan.io/address/0x49bA6F7E2C6eeEB6b8aFeBFa9333d23223592Af8
- https://etherscan.io/address/0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45

## Files

- `script/EX55UniverseLegacyDrain.s.sol` — Foundry script reading `RPC_URL` and (broadcast only)
  `PRIVATE_KEY` from env. `DRY_RUN=1` (default) creates a local fork at `BLOCK_NUMBER` (optional)
  and simulates the full sequence + exit with no broadcast/no key. `DRY_RUN=0` uses
  `vm.startBroadcast(pk)` and sends EOA-only vault calls + exit swaps.
- `run.sh` — preflight (chain id 1, codehash, nonzero totals), dry-run default, broadcast gates
  (`CONFIRM_BROADCAST`, `ACKNOWLEDGE_EOA_ONLY`, chain id, WETH/ETH balance), `--slow` sequential
  EOA transactions.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned reference sequence/calldata (13 txs incl. exit) with pinned-state share
  counts; script recomputes dynamically.
- `calldata.txt` — human-readable calldata.
- `foundry.toml` — solc 0.8.24, cancun, vendored `lib/forge-std/` (not listed in verdict files).

## Environment variables (names only)

```
RPC_URL                 # required Ethereum mainnet read RPC (chain id 1)
BROADCAST_RPC_URL       # optional; default REDACTED (private)
PRIVATE_KEY             # broadcast only (never set in dry-run, never commit/paste)
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_EOA_ONLY    # must equal YES_I_UNDERSTAND_EOA_SEQUENCE for --broadcast
BLOCK_NUMBER            # optional dry-run fork pin (e.g. 26682521)
PRINCIPAL_WETH_WEI      # optional default 330000000000000000 (0.33 WETH)
EXIT_TO_ETH             # optional default 1 (swap USDC/WBTC to WETH and unwrap)
ATTACKER_ADDRESS        # optional dry-run address (default 0xBEEF)
```

No key or key-bearing URL is stored in this package. Load secrets locally with
`set -a; . ./.env; set +a` or export the variable names above in your shell.

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) Dry-run (default; no key; no broadcast). Optional BLOCK_NUMBER=26682521 to reproduce pin.
RPC_URL="${RPC_URL}" BLOCK_NUMBER=26682521 ./run.sh --dry-run

# 2) Broadcast (only with your own env vars and explicit double acknowledgement)
export PRIVATE_KEY="${PRIVATE_KEY}"
export RPC_URL="${RPC_URL}"
export BROADCAST_RPC_URL="REDACTED"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_EOA_ONLY="YES_I_UNDERSTAND_EOA_SEQUENCE"
./submit.sh
```

Do NOT set `PRIVATE_KEY` when running `--dry-run` (script rejects it). Remove `out/` and `cache/`
after any local compilation.

Expected dry-run output at pin 26,682,521 (measured):
```
principal_weth_wei 330000000000000000
v1_shares_withdrawn 156469869099887860
v2_shares_withdrawn 321655867609358183
gross_usdc_profit_6dec 189348316
gross_wbtc_profit_8dec 141819
dry_run_net_eth_profit_wei 237575458401230171
dry_run_net_usd_1e18 352466580457442538237
```
After gas (1,934,745 gas at pinned base fee 80,372,436 wei = $0.2307): net **$352.24**.

## Preflight checks / abort conditions

1. `RPC_URL` missing or chain id != 1.
2. V1/V2 runtime codehash mismatch vs expected values; `out`/`cache` removed not required but
   clean workspace recommended.
3. Either vault `getTotalAmounts()` returns a zero component (position already touched/drained
   or state changed) — abort; run.sh checks all four totals nonzero.
4. `--broadcast`: missing `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, missing
   `ACKNOWLEDGE_EOA_ONLY=YES_I_UNDERSTAND_EOA_SEQUENCE`, missing `PRIVATE_KEY`,
   `BROADCAST_RPC_URL` chain id != 1, attacker WETH < `PRINCIPAL + 1e6 wei`, or attacker ETH
   < `0.0005 ETH`.
5. Dry-run not profitable or `PRIVATE_KEY` set during dry-run — script reverts.
6. Script requires `PRINCIPAL_WETH_WEI` in [1e6, 0.334e18]; owner/state mismatch aborts before
   `vm.startBroadcast`.

## Private-mempool route / MEV

- **Primary private RPC:** Flashbots Protect `REDACTED` (default
  `BROADCAST_RPC_URL`), or MEV Blocker `https://rpc.mevblocker.io`.
- **Same-block requirement:** because vault deposits are EOA-only (`tx.origin == msg.sender`), the
  sequence is 2 approvals + 6 vault calls. If tx 1 (trigger) or tx 3 (inflated deposit) is mined
  alone in a public block, a copycat EOA can finish the sequence and take the fees. Use Flashbots
  relay `https://relay.flashbots.net` `eth_sendBundle` with all 8 exploit txs (or 13 incl. exit)
  from the same EOA/nonces in one block; if the bundle is not included, re-sign for the next
  block. `run.sh` submits via Protect/MEV Blocker by default; do not use a public RPC.
- **Copycat analysis:** trivial to copy once visible; high risk in public mempool, low with
  private bundle. Exit swaps happen after the vault drains and are not copycat-sensitive
  (can also be bundled or done later).

## Cross-chain funding / repatriation / gas token

- **ETH → target chain:** none — Ethereum mainnet is the treasury chain. Gas token is ETH.
- **Capital:** wrap 0.33 ETH to WETH via `WETH.deposit()` (or use existing WETH). No bridge.
- **Target → ETH:** USDC/WBTC → WETH via Uniswap V3 `SwapRouter02`
  `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` fee 500 pools, then `WETH.withdraw`; fork exit
  measured 0.237575458401 ETH gross = $352.4666; gas 413,335. No bridge fee/minimum/time.
- Full detail: `../evidence/funding_exit_routes.md`.

## Rollback / failure plan

- If any tx reverts, only gas is spent (approvals ~46k each; bundle gas ~$0.25 max).
- If the trigger deposit lands but the deposit/withdraw does not, retry the remaining calls from
  the same EOA (trigger is harmless; hidden fees stay crystallized and visible only to whoever
  deposits next — use a private bundle).
- If the big deposit lands but `withdraw` fails, attacker holds vault shares; call
  `withdraw(shares)` from the same EOA again (principal is redeemable).
- If exit swap fails, hold USDC/WBTC/WETH and retry 0.05% or 0.3% pools or 1inch/CoW.
- Worst-case principal at risk if withdraw permanently fails: 0.33 WETH ≈ $489.59 + gas $0.23.
