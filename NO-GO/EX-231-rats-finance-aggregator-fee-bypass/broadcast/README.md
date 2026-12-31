# EX-231 — RATS Finance Aggregator feeCall bypass — BSC (chain id 56)

**Verdict: NO-GO (`no_go`).** This package is a guarded, reproducible template for the fee-bypass path.
The bug is live, but it is **own-swap fee avoidance only**: no absolute positive cycle, no victim/protocol
custody, and at the $500 budget the counterfactual fee saving is $4.00 (<$5); a closed round-trip loses
~0.645% to DEX fee/impact ($29.45 on 10 WBNB; $2.58 on $500). See `../REPORT.md` and `../evidence/`.

## Addresses (BSC, pinned block 142286200)

| Role | Address |
|---|---|
| RatsRouter (verified on BscScan, solc 0.8.28, codehash `0x0cc7c7b2538cf2c0592dc97541a43c871745268750eb4693b12a0795d4490e6d`) | `0x5aFF6048F8ab4b8418456664d1c89df785C2A247` |
| RatsReferral proxy (correct live address; **dossier markdown has a typo** `...D2B7bA...`) | `0x625e3a7dAf4A5f6cc63D2b37A603265DBfCB64EC` |
| RatsReferral implementation | `0xfba4a6841d88fa5bf41e44730a3fc717d89c6795` |
| OKX DexRouter (isSwapTarget = true) | `0x5994814f2C4040b863A0125A45DE152a8c2A4DEc` |
| OKX TokenApprove (isSwapSpender = true) | `0x2c34A2Fb1d0b4f55de51E1d0bDEfaDDce6b7cDD6` |
| WBNB | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` |
| USDT (BSC, 18 dec) | `0x55d398326f99059fF775485246999027B3197955` |
| PancakeSwap V2 WBNB/USDT pair | `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE` |

Explorer: `https://bscscan.com/address/0x5aFF6048F8ab4b8418456664d1c89df785C2A247`

## What the path does

`RatsRouter.swap(quote, swapCall, feeCall, proposedInviter)` accepts caller-supplied `feeCall`.
For token→token swaps it only checks `feeCall.target` is an allowlisted swap target and
`feeCall.spender` is an allowlisted spender. Supplying an allowlisted target with a no-spend call
(e.g. `OKX DexRouter.owner()` selector `0x8da5cb5b`) makes `result.feeBnb = 0`, so the 0.8%
`feeAmountIn` is refunded to the caller by `_refundLeftoverTokens` and no protocol fee is booked.
This does not move any protocol or third-party funds to the caller.

## Env vars (names only; never store secrets in files)

- `RPC_URL` (required) — BSC mainnet RPC URL.
- `PRIVATE_KEY` (required **only** for broadcast; read from env by the Foundry script).
- `CONFIRM_BROADCAST` — exact string `YES_I_UNDERSTAND_EX231` required to broadcast.
- `PRIVATE_RPC_URL` (optional) — private/direct BSC RPC for submission (e.g. `https://bsc.merkle.io`
  or `https://rpc.48.club`, both verified to return chain id 56; or your own BSC node).
- Optional quote overrides: `AMOUNT_IN` (wei, default 10e18), `SWAP_AMOUNT`, `FEE_AMOUNT`,
  `MIN_AMOUNT_OUT` (default 0), `DEADLINE` (unix timestamp), `SWAP_CALL_DATA` (hex bytes),
  `FEE_CALL_DATA` (hex bytes; default `0x8da5cb5b`).

## Commands

Default is **DRY RUN** (preflight `eth_call` reads only; no key, no signature, no tx):

```bash
cd execution-campaign/reports/EX-231-rats-finance-aggregator-fee-bypass/broadcast
export RPC_URL="<BSC RPC URL>"          # do not commit key-bearing URLs
bash ./run.sh                            # preflight reads; prints "DRY RUN"
```

Broadcast (only on your own machine, with explicit confirmation; do not do this for this NO-GO):

```bash
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX231
export RPC_URL="<BSC RPC URL>"
export PRIVATE_KEY="<your key in env>"   # never paste into a file/command history
export PRIVATE_RPC_URL="https://bsc.merkle.io"   # optional private/direct route
bash ./submit.sh
# or force private route:
PRIVATE_RPC_URL="https://bsc.merkle.io" bash ./run.sh
```

For a real swap calldata, fetch a fresh Rats/OKX quote and set `SWAP_CALL_DATA` to the quoted
`swapCall.data`, `FEE_CALL_DATA` to the allowlisted no-op selector (or to the honest fee-call data),
and set `MIN_AMOUNT_OUT` to the quoted minimum. `tx_unsigned.json` is an unsigned calldata template
(default 10 WBNB quote, no-op swap/fee calls) for inspection/offline signing workflows; it is not
signed and contains no key.

## Preflight / abort conditions

The script aborts before any broadcast if any of these fails:
- `RPC_URL` missing/empty.
- `RatsRouter.status() != 0` (Live), `feeBps() != 80`, or `owner() == address(0)`.
- `isSwapTarget(OKX_ROUTER) != true` or `isSwapSpender(OKX_SPENDER) != true`.
- `isBlockedToken(WBNB)` or `isBlockedToken(USDT)` true.
- `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX231` (default dry-run path returns before key read).
- Broadcast mode missing `PRIVATE_KEY`.

Expected dry-run output (fresh pin 142286200):
```
EX231 preflight OK. router: 0x5aFF6048F8ab4b8418456664d1c89df785C2A247
status(Live=0): 0
feeBps: 80
referral(...): 0x625e3a7dAf4A5f6cc63D2B37A603265DBfCB64EC
swapCount: 2861 (at pin)
totalFeesBnb: 5935980305642689017
quote.feeAmountIn: 80000000000000000
EX231 DRY RUN: no transaction built/signed/broadcast.
```

## Private mempool / ordering route

BSC is an EVM chain with a public mempool and validator/MEV builders. Verified live alternative
endpoints from this environment: **Merkle BSC RPC `https://bsc.merkle.io`** (returns `eth_chainId`
0x38) and **48Club validator RPC `https://rpc.48.club`** (returns 0x38). Set `PRIVATE_RPC_URL` to
submit there. bloXroute BSC Protect endpoints were unreachable without an account in our probe
(`evidence/bridge_quotes.json`/report §3); do not assume them. If using a public RPC, a copycat/sandwich
can front-run your own swap slippage (worst case loss is your own gas + slippage, not protocol funds);
use tight `MIN_AMOUNT_OUT`, split, or private/direct RPC. Because this path transfers no third-party
value, there is nothing for a copycat to steal beyond your own trade.

## Simulation / fork evidence

`../evidence/fork_swap_receipt.json` and `../evidence/fork_proof.log`: local anvil fork at BSC block
142286200; attacker wrapped 10 BNB to WBNB, called `swap` with `feeAmountIn=0.08e18` and no-op
`feeCall`/`swapCall`; tx status 1, gasUsed 156,587, attacker WBNB fully refunded (10 WBNB), router
WBNB/fees unchanged, `swapCount` +1. Dossier historical fork test at block 141871768 is in
`../evidence/dossier_poc_local_fee_bypass.log` (honest vs bypass identical output, 0.08 WBNB refunded).

## Rollback / exit plan

This path moves no protocol or third-party funds; rollback is trivial: do not broadcast. If you
broadcast a real swap and it lands, your tokenIn is swapped to tokenOut by the allowlisted DEX route;
to exit, swap tokenOut back to WBNB/USDT on PancakeSwap V2 and bridge USDT to Ethereum via Across
(BSC SpokePool `0x4e8E101924eDE233C13e2D8622DC8aED2872d505` -> Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; quote in
`../evidence/bridge_quotes.json`). If the tx reverts, no state changes (nonReentrant, atomic); only
gas is lost. Never retry with a stale deadline (default deadline 1h from simulation; quote deadlines
expire) and never use a public RPC without accepting sandwich risk.
