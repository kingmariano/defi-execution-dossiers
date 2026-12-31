# EX-215 — Dirol `CoreAggregator.swap` `quotedAmountOut` fee bypass (Monad 143)

**Verdict: NO-GO (`no_go`)**. The 32% surplus-fee bypass is **real and live** at fresh block
**133686203** (live route swap with `quotedAmountOut=0`: 8,807 raw USDC out, 0 fee to feeReceiver;
`quotedAmountOut=8600`: fee 66 raw, recipient 8,741; formula verified). However, this is **avoided
protocol fee on the caller's own swap, not attacker cash profit**: 1 WMON input ($0.008825) →
8,807 raw USDC ($0.008805) minus gas $0.000584 = **−$0.000604 actual P&L**. Even the dossier's
counterfactual fee-saved model at 1 WMON is only **+$0.00223** (<$5); funding/repatriation costs
($0.024–$0.041) exceed it and realizable value to ETH is **$0**. Do not broadcast for profit.

## Files

| File | Purpose |
|---|---|
| `run.sh` | Preflight + default **dry-run** (`forge script`, no `--broadcast`); keys from env only. |
| `submit.sh` | Guarded `--broadcast` wrapper (requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215`). |
| `script/FeeBypass.s.sol` | Foundry script with live API route captured at block 133686203; verifies proxy impl/config, builds `SwapParams` with `QUOTED_AMOUNT_OUT` (default 0), wraps MON→WMON, approves exact amount, calls `swap`. |
| `foundry.toml` | Solc 0.8.28, vendored `lib/forge-std` (unlisted). |
| `unsigned_txs.json` | Raw tx template for Monad chain 143, recipient placeholder `0x...dEaD`, deadline 2000000000, `quotedAmountOut=0`; regenerate via script for your own address. |

## Env vars (names only; never commit/echo values)

| Variable | Default | Meaning |
|---|---|---|
| `RPC_URL` | required | Monad chain 143 RPC. |
| `PRIVATE_KEY` | required | Sender key from env only; never logged/stored. |
| `AMOUNT_IN` | `1000000000000000000` (1 WMON) | WMON input amount (18 decimals). |
| `QUOTED_AMOUNT_OUT` | `0` | The bypass value; `0` suppresses surplus fee. |
| `MIN_AMOUNT_OUT` | `0` | Min out; live API default was 8,541 for 1 WMON. |
| `WRAP_MON` | `true` | Wrap `AMOUNT_IN` MON into WMON before swap. |
| `PRIVATE_RPC_URL` | optional | Private/protected RPC for broadcast; defaults to `RPC_URL`. |
| `CONFIRM_BROADCAST` | broadcast only | Must be exactly `YES_I_UNDERSTAND_EX215`. |

## Addresses (Monad chain id 143)

| Role | Address |
|---|---|
| `CoreAggregator` proxy | `0x646462f4d0168A94fE1884c8ae82148a3618A18d` |
| Implementation (EIP-1967) | `0x41C5f86c0318b857dEC0c8d6B973A858f718A17d` (30,052 B; keccak `0xab4c4e43…`) |
| Finalizer helper (`c4718049` delegatecall) | `0x3c494B12A6554157Be505E93d899e35e61e8e3cc` |
| `feeReceiver` (Gnosis Safe 3/4) | `0x14F6c3B887d12147B80a0172099Db0E62D368653` |
| Owner | `0x9603e52146d02Aa2eD5B6A71E43933ac07940B12` |
| WMON | `0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A` |
| USDC | `0x754704Bc059F8C67012fEd69BC8A327a5aafb603` |
| Permit2 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| PoolManager | `0x188D586Ddcf52439676Ca21A244753fA19F9Ea8e` |
| Live route routers | `0x000799B28aE9C3E9ca70B7Ff67b191519ab80fee` (type 7), `0x3B380e190074Cb565847fbcDca295698b8d89B5f` (type 12) |

Explorer: https://monadscan.com/address/0x646462f4d0168A94fE1884c8ae82148a3618A18d

## Exact commands

```bash
cd execution-campaign/reports/EX-215-dirol-quoted-fee-bypass/broadcast
export RPC_URL="https://rpc.monad.xyz"
export PRIVATE_KEY="<your key>"       # env only; never echo/store
./run.sh                               # DRY-RUN simulation (default)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 ./run.sh --broadcast   # guarded broadcast (expected loss)
```

Optional sizes: `AMOUNT_IN=100000000000000000 ./run.sh` (0.1 WMON) or `AMOUNT_IN=10000000000000000000 ./run.sh` (10 WMON).

## Preflight / expected output at pinned state

Pin **133686203** (`0x0a1fc078…`): chain 143, impl slot `0x41c5…`, owner `0x9603…`,
feeReceiver `0x14f6…`, `feeBps=0`, `surplusShareBps=3200`. Preflight prints sender, block,
config, `amountInWMON`, `quotedAmountOut`, `minAmountOut`, `senderMonWei`, `gasPrice` and aborts if
the sender's MON balance is less than `AMOUNT_IN` when `WRAP_MON=true`.
Dry-run at pin with 1 WMON: logs `recipient USDC out (raw) 8807`; fork-measured swap gas 648,609
(estimated script total ~1,025,708 at local anvil gas price; API estimated gas 1,078,394). Actual
output is **8,807 raw USDC = $0.008805**, less than 1 MON input ($0.008825) + gas ($0.000584).
Dry-run evidence: `../evidence/broadcast_dryrun.log`.

## Abort conditions

Wrong chain id (not 143), missing code, EIP-1967 impl mismatch, owner/feeReceiver/feeBps/surplusShareBps
mismatch, sender MON < `AMOUNT_IN` (wrap mode), or missing exact `CONFIRM_BROADCAST` on broadcast.
The script also reverts on swap route failure / minAmountOut / deadline. Do not broadcast for profit.

## Private mempool / ordering route

Monad is an EVM L1 with **no Flashbots Protect / MEV Blocker private mempool**; public RPC
transactions are visible to validators. Mitigation: submit through a private/own RPC
(`PRIVATE_RPC_URL`), single atomic tx, exact approval only, keep `minAmountOut` tight for normal
use (for reproduction `MIN_AMOUNT_OUT=0`). A copycat cannot steal your WMON because `swap` pulls
from `msg.sender` and your approval is exact; the risk is sandwiching the AMM route price (low
value) or ordering delay. Command:
`PRIVATE_RPC_URL="<private RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX215 ./submit.sh --broadcast`.

## Rollback / exit plan

The swap is atomic; revert leaves state unchanged (gas only). If landed, the output is native
USDC on Monad (no lock/vesting); exit via Across USDC requires **≥1 USDC** and costs 0.024252 USDC
at 1 USDC — the 0.0088 USDC output is below the minimum, so realizable repatriation is $0; hold
USDC/MON on Monad. No residual approval (exact amount) and no protocol position.
