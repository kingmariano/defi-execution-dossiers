# EX-214 — Conveyor `ConveyorMulticall.executeMulticall` dust sweep (Polygon / Optimism)

**Verdict: NO-GO (`no_go`)**. The unauthenticated sweep is real and live, but only **$0.00961**
(Polygon USDC.e + wstETH) and **$0.00177** (Optimism liquid tokens) of dust sits in the multicall;
all-in economics after exit swaps and bridge/repatriation are **negative** and the path is
one-shot/not loopable. This package is a guarded, reproducible audit reproduction; **do not
broadcast for profit**.

## Files

| File | Purpose |
|---|---|
| `run.sh` | Preflight + default **dry-run** (`forge script`, no `--broadcast`). Explicit env confirmation required to broadcast. |
| `submit.sh` | Guarded `--broadcast` wrapper (requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214`). |
| `script/Sweep.s.sol` | Foundry script reading `PRIVATE_KEY`/`RPC_URL` from env; verifies router `CONVEYOR_MULTICALL()` and sweeps live balances to the sender. |
| `foundry.toml` | Solc 0.8.28, vendored `lib/forge-std` (not listed in `verdict.json.files`). |
| `unsigned_txs.json` | Unsigned tx templates (recipient placeholder `0x...dEaD`; regenerate with `run.sh`). |

## Env vars (names only; never commit/echo values)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Polygon (chain 137) or Optimism (chain 10) RPC. **No key-bearing URLs in files.** |
| `PRIVATE_KEY` | yes | Sender key read only from env; never logged/stored. |
| `PRIVATE_RPC_URL` | broadcast only | Optional private/protected RPC; defaults to `RPC_URL`. |
| `CONFIRM_BROADCAST` | broadcast only | Must be exactly `YES_I_UNDERSTAND_EX214` with `--broadcast`. |

## Addresses (same on Polygon 137, Optimism 10, Ethereum, Arbitrum, BSC, Base)

| Role | Address |
|---|---|
| Active `ConveyorRouterV1` | `0xd5eC61bCa0Af24Ad06BE431585A0920142C98890` |
| Active vulnerable `ConveyorMulticall` | `0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293` |
| Docs multicall (zero balances, not target) | `0xD1F3836fc649aDe12389E8075B5e3a9dD1E15ba8` |
| Prior router (stuck POL owner-only) | `0xd1ee47bf77faf93e7201d989a2e52ca6b36ce913` |

Polygon tokens swept by default (optimal 2-token path): USDC.e `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`,
wstETH `0x03b54A6e9a984069379fae1a4fC4dBAE93B3bCCD`. Optimism default 6 tokens: DAI, LINK, SNX, USDC.e,
wstETH, miMATIC (see `script/Sweep.s.sol`).

Explorers: https://polygonscan.com/address/0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293 ·
https://optimistic.etherscan.io/address/0x2c11a5A75048d0d1E1598aeC4B67A11F1e851293

## Exact commands

```bash
cd execution-campaign/reports/EX-214-conveyor-multicall-sweep/broadcast
export RPC_URL="https://polygon-bor-rpc.publicnode.com"   # or any chain-137 RPC
export PRIVATE_KEY="<your key>"                            # env only; never put on CLI/files
./run.sh                                                   # DRY-RUN simulation (default)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214 ./run.sh --broadcast   # guarded broadcast (expected loss)
```

Optimism (same script, chain 10 RPC): `RPC_URL="https://mainnet.optimism.io" ./run.sh`.

## Preflight / expected output at pinned state

Pinned blocks verified: Polygon **99624344** (`0x93ef82a0…`), Optimism **161271636** (`0x4579a9f3…`).
`run.sh` checks chain id 137/10, router+multicall code, `CONVEYOR_MULTICALL() == 0x2c11…`, and
nonzero token balances. Expected preflight:
- Polygon: `multicall_USDC.e_raw=6928`, `multicall_wstETH_raw=1390991766261`, dry-run output
  `attacker` = your address, `calls 2`, estimated gas ~139,699 (dry-run simulation; measured in-call
  gas 114,128). It sweeps **6,928 USDC.e + 1,390,991,766,261 wstETH** to the sender.
- Optimism: 6 nonzero balances (DAI 1,525,039,920,090,714; LINK 25,590,084,479,178;
  SNX 269,827,938,193,472; USDC.e 11; wstETH 1,360,200,714; miMATIC 872,378,193,608,072) and
  measured in-call sweep gas 315,990.

Expected **all-in result**: negative. Polygon exit via QuickSwap (USDC.e + wstETH → WPOL) yields
0.171120 WPOL ($0.009658); sweep + two exit swaps gas ≈ $0.006951, leaving ≈ +$0.00270 on Polygon
before repatriation. Optimism liquid gross ≈ $0.001770 minus $0.000527 gas = +$0.00124. Minimum
repatriation costs are **$0.024–$0.030** (Across USDC min 1 USDC: $0.02722 / $0.02425; WETH min
0.001 ETH: $0.02979 / $0.03031) and Relay POL→ETH requires >0.6475 POL (~$0.0365), so proceeds
cannot be bridged back economically. Realizable value to ETH = **$0**.

## Abort conditions

`run.sh` aborts on: wrong chain id, missing code, `CONVEYOR_MULTICALL()` mismatch, no nonzero
token balances, or (broadcast) missing exact `CONFIRM_BROADCAST` string. The Foundry script also
reverts on chain id not 137/10, missing code, or mismatch. Do **not** broadcast if any preflight
fails or if you expect profit (there is none).

## Private mempool / ordering route

There is **no Flashbots Protect / MEV Blocker support on Polygon or Optimism** (Ethereum mainnet
only). Both chains expose public mempools to validators/sequencers; a copycat who sees this tx can
replace the recipient with their own address and pay higher gas (the sweep has no authentication).
Mitigation: submit through a private/protected RPC endpoint (e.g. provider-protected tx endpoint or
own/direct node; `PRIVATE_RPC_URL` env) and keep the tx atomic/single-shot. Providers' Polygon/OP
private-tx availability is **UNVERIFIED** here; fallback is direct submission knowing dusty value
limits competition. Command: `PRIVATE_RPC_URL="<private RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX214 ./submit.sh --broadcast`.

## Rollback / exit plan

Sweep is one atomic call; if it reverts, no state changes (gas only). If it lands, tokens are in
your EOA; exit via QuickSwap USDC.e/wstETH→WPOL exists (fork-tested). Repatriation is uneconomic
($0.03+ bridge fees vs <$0.01 value); simply hold/ignore or swap and keep WPOL on Polygon. No
approvals/roles are granted; no lock.
