# EX-219 — GlueX GluexExecutor v0.5 permissionless residual-token drain (NO-GO dust package)

> **Verdict: NO-GO (`no_go`).** `GluexExecutor.executeRoute(Interaction[],IERC20)` at
> `0x6A5eFa07ba90C4E218185ad54E099C070B11e386` on Base is a public arbitrary-call loop
> with no caller/route whitelist and is fork-proven to drain all 12 live residual token
> balances in one call. Gross value is **$0.204416**; excluding `YOBTC` (no observable
> DEX pair, realizable $0) gives **$0.192160**; after gas **$0.004676** and 0.30% exit
> fees the in-chain net is **$0.186908**, far below the **$5** minimum. **Do not
> broadcast unless you accept sub-$5 dust profit.**

## Target at fresh pin

| Role | Address / value |
|---|---|
| Chain | Base mainnet, chain id `8453` |
| Executor (verified exact source match, solc 0.8.26) | `0x6A5eFa07ba90C4E218185ad54E099C070B11e386` |
| Pinned block | `74767176` (`0x3b284c87d05d51773ba669a02c22afb19aae038e8912dbca7b53db1c96a3d67c`, ts `1798143810`) |
| Runtime | 3,441 bytes; sha256 `b982b3bf…b03191`; keccak `0xa4c027ed…59ed37d` |
| Swept tokens (12) | USDT, sUSDS, cbBTC, USDC, crvUSD, SPX, YOBTC, LBTC, USDbC, SQD, VIRTUAL, DAI (addresses in `calldata.txt`/evidence) |
| `outputToken` | WETH `0x4200000000000000000000000000000000000006` (zero balance before/after avoids underflow; no post-loop transfer) |
| Explorer | https://basescan.org/address/0x6A5eFa07ba90C4E218185ad54E099C070B11e386 |

## Files

- `script/EX219Drain.s.sol` — Foundry script; reads `RPC_URL`/`RECIPIENT`; `DRY_RUN`
  defaults to `true`; only reads `PRIVATE_KEY` from env for `DRY_RUN=0` and wraps call in
  `vm.startBroadcast(pk)/stopBroadcast()`.
- `test/EX219LiveState.t.sol` — fresh-pin Base fork test proving all 12 balances drain
  to the caller and negative control (outputToken=same drained token reverts underflow).
- `run.sh` — chain-id + executor keccak check, live balance preflight, dry-run default,
  broadcast requires `PRIVATE_KEY` + confirmations and checks `BROADCAST_RPC_URL`.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `unsigned_tx.json` / `calldata.txt` — unsigned Base transaction (12 interactions,
  gas 504,065, outputToken=WETH) and calldata.
- `foundry.toml` — local build config (no vendored libraries).

## Environment variables (names only)

```
RPC_URL                 # required Base read RPC (chain id 8453)
RECIPIENT               # required receiving address
PRIVATE_KEY             # broadcast only; never stored/logged/committed
BROADCAST_RPC_URL       # optional private Base RPC; defaults to RPC_URL
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND_EX219
ACKNOWLEDGE_NO_GO       # must equal YES_I_ACCEPT_SUB5_DUST_PROFIT
DRY_RUN                 # set by run.sh; script default 1
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run (default; no key, no broadcast)
RPC_URL="https://base-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Fresh-pin fork test
forge test --match-path test/EX219LiveState.t.sol \
  --fork-url "https://base-rpc.publicnode.com" --fork-block-number 74767176 -vv

# Broadcast (NOT RECOMMENDED: NO-GO; requires explicit confirmations and key in env)
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX219"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_SUB5_DUST_PROFIT"
RPC_URL="https://base-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./submit.sh
```

Expected dry-run output: preflight prints chain `8453`, latest block, executor keccak,
live USDT raw balance `38985`; Foundry reports `Script ran successfully.` then
`DRY-RUN complete; no transaction broadcast.`

## Preflight checks / abort conditions

1. `RPC_URL`/`RECIPIENT` missing, chain id != 8453, or executor keccak !=
   `0xa4c027edc4d117ab6e2393a34aba03755ea1dd32fed52816e0de65a8459ed37d` -> abort.
2. All residual balances zero / script builds 0 interactions -> abort (already swept).
3. Broadcast: missing `PRIVATE_KEY`, wrong confirmation env vars, or broadcast RPC chain
   mismatch -> abort.
4. `outputToken` must be a token with zero executor balance (WETH here); using a token
   that the loop drains causes `balanceAfter - balanceBefore` underflow revert (tested).

## Private mempool / ordering

Base is an OP Stack L2 with a centralized sequencer and **no public pending-transaction
mempool**; there is no documented Flashbots Protect / MEV Blocker endpoint for Base.
Use a private Base RPC or own node that forwards directly to the sequencer (e.g.
`https://base.merkle.io`; verify before use) instead of a shared public RPC. The drain is
one atomic transaction; copycat risk is limited to a searcher observing the tx or
sequencer ordering, and worst-case loss is gas only (~$0.0047). No token principal or
approval is at risk.

## Rollback / exit plan

No principal supplied; tx either atomically drains all listed residual balances to
`RECIPIENT` or reverts leaving state unchanged (loss = gas only). Verify all executor
balances become 0; do not resubmit if balances are 0. Realization: swap each token on
Base DEXes (USDT/USDC pool `0xD56da2B74bA826f19015E6B7Dd9Dae1903E85DA1`, USDC/WETH pool
`0x6c561B446416E1A00E8E93E221854d6eA4171372`, cbBTC/WETH `0x7AeA2E8A3843516afa07293a10Ac8E49906dabD1`,
etc.) to USDC/WETH; YOBTC has **0 Dexscreener pairs** so realizable value is $0.
Repatriate USDC via CCTP/Across/Relay (~$0.10 L1 mint gas if self-claim) or hold on
Base; fixed bridge/gas costs exceed or consume most of the $0.19 value.
