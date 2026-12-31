# EX-235 — Soheil.fi SoheilRouter `_payOut` full-balance sweep (NO-GO dust package)

> **Verdict: NO-GO (`no_go`).** `SoheilRouter` `0x54EbB98508978fdF2464345f21594162617CDFa1`
> pays out its **entire** pre-existing `tokenIn` balance to the caller in every `trade()`.
> At fresh pins it holds 21 ERC-20 dust tokens on Polygon and 11 CLAUDE on Base; all 21 Polygon
> sweeps and the CLAUDE sweep are fork-proven. **But real exit value is tiny:** 17 of 21
> Polygon tokens sell on Uniswap V3 for a combined **1.8906026 WPOL = $0.10236** (SANTA pool
> has 0 active liquidity; 3 tokens have no pair); optimized 9-token subset is **$0.09156 gross
> − $0.05901 gas = +$0.03255 local net**, >150× below the $5 floor. Base CLAUDE has only
> **$0.0000152** realizable WETH (pool lacks accessible WETH; 10.98 CLAUDE is left unsold),
> net negative after ~$0.0055 gas. **Do not broadcast unless you accept sub-$5 dust and bridge
> economics that make ETH-treasury repatriation negative.**

## Target at fresh pins

| Role | Address / value |
|---|---|
| Router (all 27 chains) | `0x54EbB98508978fdF2464345f21594162617CDFa1` · 8,304 B · keccak `0x2797a104e3fca6f3be0038fcc32624293cb2bebf885691081b7567134f47d386` (Polygon & Base verified; 27 chains code=8,304 B freshly) |
| Owner / feeCollector / bps / paused | `0x9F7c0D7947aBc2c8d2c9c5c9bC727A5271d52d56` / `0x5dc9Cdd4C4e8934FBea55Ce4C00F66FD30E35Eb2` / `10` bps / `false` |
| Allowed no-op target (Polygon) | Uniswap SwapRouter02 `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` (`refundETH()` = `0x12210e8a`) |
| Allowed no-op target (Base) | Uniswap SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481` (`refundETH()`) |
| Polygon pin | block `99927685` (`0x5f4c685`), hash `0x41c11655dfea373f4c57e0cabc8a01d27075010d8dde1a77cdf9bc7c37da0d87`, ts `1798597063` = `2026-12-30T02:17:43Z` |
| Base pin | block `77033463` (`0x4976ff7`), hash `0x1ba2b5a4009a06b84ce066f391b7a04641a3c36789f4f3f1b83a1932427a0348`, ts `1798597068` = `2026-12-30T02:17:48Z` |
| Polygon holdings | 21 tokens (VIRTUAL 95,648,014e18, EVAA 110e18, MOONCAT 109,086e18, FELY 54,704e18, NB3 576,547e18, AI-openai 50,025,012e18, GM 1,004e18, AI-cloud 20e18, GENESIS 50,175e18, USDT.o 100e18, other 11) — native 0, exact raw in evidence |
| Base holdings | CLAUDE `0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa` `11.0e18` raw; native 0 |
| Explorer | https://polygonscan.com/address/0x54EbB98508978fdF2464345f21594162617CDFa1 · https://basescan.org/address/0x54EbB98508978fdF2464345f21594162617CDFa1 |

## Files

- `script/EX235Sweep.s.sol` — guarded script. Dry-run deploys a simulation-only caller, plants 1 atomic
  unit of each token via fork cheatcode, and executes the exact `trade()` calls. Broadcast reads
  `PRIVATE_KEY` from env only, sweeps only tokens the sender actually holds (>=1 atomic unit; sender
  must acquire them first), and approves the router itself.
- `test/EX235LiveState.t.sol` — Polygon fresh-pin fork tests (state, sweep all 21, sell all via Uni V3,
  full acquire→sweep→sell cycle with gas, admin negative controls) + Base fresh-pin tests (state,
  CLAUDE sweep + sell to WETH showing only 9,844,817,467 wei WETH realizable).
- `run.sh` — chain-id + codehash + paused/owner/bps preflight; dry-run default; explicit confirmations
  for broadcast. `submit.sh` wraps `run.sh --broadcast`.
- `unsigned_tx.json` — unsigned `trade()` calldata templates for all 21 Polygon tokens + Base CLAUDE
  (recipient placeholder `0x...bEEF`); sender must approve router for ≥1 unit first.
- `foundry.toml`; vendored `lib/forge-std/` (unlisted).

## Environment variables (names only)

```
RPC_URL                 # required Polygon (137) or Base (8453) mainnet RPC
RECIPIENT               # required receiving address of swept tokens/leftovers
PRIVATE_KEY             # broadcast only; read inside Forge script from env; never stored/logged
BROADCAST_RPC_URL       # optional private RPC; defaults to RPC_URL
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND_EX235
ACKNOWLEDGE_NO_GO       # must equal YES_I_ACCEPT_SUB5_DUST_PROFIT
DRY_RUN                 # set by run.sh (1 dry-run default, 0 broadcast)
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run simulation on Polygon (default; no key, no broadcast)
RPC_URL="https://polygon-bor-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Dry-run simulation on Base
RPC_URL="https://base-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Fresh-pin fork proofs (archive RPC needed for historical state)
RPC_URL="<archive-polygon-rpc>" forge test --match-contract EX235PolygonTest --fork-url "$RPC_URL" --fork-block-number 99927685 -vv
RPC_URL="<archive-base-rpc>"   forge test --match-contract EX235BaseTest --fork-url "$RPC_URL" --fork-block-number 77033463 -vv

# Broadcast — NOT RECOMMENDED (NO-GO dust; requires explicit confirmations)
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX235"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_SUB5_DUST_PROFIT"
RPC_URL="https://polygon-bor-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./submit.sh
```

Expected dry-run output: preflight prints chain id, block, router codehash `0x2797a1…d386`,
owner, `paused=false`, `soheilBps=10`, router native 0, stranded VIRTUAL/CLAUDE raw balance;
then `Script ran successfully.` and `DRY-RUN complete; no transaction broadcast.`

**Live execution prerequisite:** `_takeIn` pulls `amountIn=1` of `tokenIn` from `msg.sender`, so
the sending EOA must hold **≥1 atomic unit of each token it wants to sweep** (and can only sweep
tokens it holds). To acquire 1 atomic unit on Polygon, swap a dust amount of WPOL (exact-output
via Uniswap V3 SwapRouter02; fork test shows 2 wei WPOL input + ~127.5k gas per token) for each
token with a pool; the 3 no-pair tokens and SANTA (0 active liquidity) cannot be acquired or sold
economically. Base CLAUDE requires holding ≥1 wei CLAUDE; its realizable exit is $0.000015.

## Preflight / abort conditions

1. `RPC_URL`/`RECIPIENT` missing, chain id not 137/8453, or router keccak !=
   `0x2797a104e3fca6f3be0038fcc32624293cb2bebf885691081b7567134f47d386` -> abort.
2. `paused == true` -> abort; owner/bps changed from expected -> review or abort.
3. Broadcast: missing `PRIVATE_KEY`, wrong `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO`, or broadcast RPC
   chain mismatch -> abort. Sender holds 0 target tokens -> script reverts `sender holds 0 target tokens`.
4. Do not acquire tokens before confirming the router still holds the stranded balances.

## Private mempool / ordering

- **Polygon PoS** has a public Bor mempool and MEV searchers; there is no Flashbots Protect endpoint.
  Submit via a private RPC/own node or MEV-protected RPC (if available) and keep each `trade()` an
  atomic single call; the sweep is permissionless and a copycat that front-runs with 1 unit of the
  same token steals the stranded balance. Worst-case loss is gas + the 1 atomic unit input (~$0.0015
  gas per trade on Polygon at 275 gwei/POL $0.0541), not a large principal.
- **Base** is an OP Stack L2 with a centralized sequencer and no public pending-tx mempool; no
  documented Flashbots Protect/MEV Blocker endpoint for Base. Submit via a private Base RPC/own node
  forwarding directly to the sequencer (e.g. `https://base.merkle.io`, verify before use).
- Because the exploit is a simple `trade()` with no signature/secret, the first transaction to
  include it takes the balance; use private submission if racing for dust.

## Exit / rollback / repatriation

- Each sweep is atomic: router pays the token to `recipient` or reverts leaving state unchanged.
  After sweeping, swap tokens on Uniswap V3:
  - Polygon: pool token/WPOL at fee 3,000 (FELY fee 10,000), `SwapRouter02 0x68b3…5Fc45`.
    Fork-proven outputs: VIRTUAL 0.350723 WPOL; EVAA 0.175497; MOONCAT 0.173519; FELY 0.172096;
    NB3 0.169755; AI-openai 0.165632; GM 0.163848; AI-cloud 0.160253; GENESIS 0.159926; the other
    8 tokens net-negative after gas. SANTA (pool liquidity 0) and GENESIS-aaa/CES/GAMEN (no pair)
    have $0 realizable value.
  - Base: CLAUDE/WETH fee 10,000 pool `0xa12C331DB3e109B1656e214123b663D8160a6d00` only; 11 CLAUDE
    yields 9,844,817,467 wei WETH (~$0.000015), leaving 10.9835 CLAUDE unsold because pool has
    only 0.005019 WETH and active range exhausts at max tick.
- Bridge/repatriation (ETH treasury): live LI.FI quote ETH→Polygon 0.001 ETH = 28.41095067 POL,
  fees $0.01084 + SEND gas $0.0221, ~17s (LayerSwap); Polygon→Ethereum 0.6 WPOL = 0.000021483 ETH,
  fees $0.1805 + gas $0.0300, ~97s (Squid); Polygon→Ethereum 0.03 USDC = 0.000003555 ETH, fees
  $0.0245 + gas $0.0038, ~4s (Relay). Every route costs more than the $0.0325 local best, so
  ETH-repatriated net is negative. Base: Across ETH→Base 0.001 ETH = 0.0009980312 ETH, fee
  $0.00303, ~2s; Base→ETH 0.001 ETH = 0.0009909959 ETH, fee $0.01387, ~6s, min deposit
  0.0003239517 ETH ($0.499) > Base gross $0.000015. Canonical fallbacks: Polygon PoS
  RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (deposit/withdraw, checkpoint wait
  ~1–3 h) and Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (7-day canonical
  withdrawal). Gas tokens: Polygon requires POL for gas (swap bridged ETH→POL), Base uses ETH.
