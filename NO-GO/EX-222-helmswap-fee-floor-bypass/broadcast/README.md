# EX-222 HelmSwap fee-floor bypass — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. The v1.6 router at `0xB8da0dc565232632281738Bc0237409673D91487` on Base accepts
`feeBps = 3` while the published fee is 25 bps, but this is a discount on the caller's **own** swap, not
extractable profit. A 100,000 USDC round-trip via the live Uniswap V3 USDC/WETH 0.05% pool returns
**99,840.531638 USDC (absolute net −$159.47)** with `feeBps=3`; honest 25 bps returns 99,402.778927
USDC. Do not broadcast this package as an income strategy. It is complete so the path is auditable.

## Addresses (Base, chain id 8453)
- Router v1.6: `0xB8da0dc565232632281738Bc0237409673D91487` (18,736 B, codehash `0x2bdd14f6...379b90`)
- Executor v1.6: `0x703Df05dB31a7d4027Eb55bC609e2B72603d5acf` (2,932 B)
- Treasury: `0xF0932924BFefb6405823D27fc1E53AF0986Ef237`
- Legacy routers (same bug, lower floors): v1.5 `0x97954a045F878fDBe6e7e2E5e5E0c25C034A608A` (floor 1),
  v1.4 `0xAFD12fF368E0C8FD5b395E55582AC2b5Fb10F606` (floor 0), v1.3
  `0x2384EFffE80523aAe945d996257810282D4E25eB` (no floor)
- Demo target: Uniswap V3 SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481`,
  USDC/WETH 0.05% pool `0xd0b53D9277642d899DF5C87A3966A349A798F224`
- Tokens: USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` (6 dp), WETH/ETH
  `0x4200000000000000000000000000000000000006`
- Explorer: https://basescan.org/address/0xB8da0dc565232632281738Bc0237409673D91487

## Files
- `script/HelmFeeBypassDemo.s.sol` — preflight reads; dry-run by default; performs a 0.001 ETH
  native→USDC demo swap with `feeBps=3` only when both `CONFIRM_BROADCAST` and `PRIVATE_KEY` are set.
- `foundry.toml` — solc 0.8.24, no dependencies.
- `run.sh` — chain/code-size/minFeeBps/treasury preflight, dry-run/default, explicit broadcast path.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO`, `PRIVATE_KEY`, and
  `RPC_URL` are all provided by env.
- `tx_unsigned.json` — unsigned illustrative template (not signed, not broadcast).

## Exact commands
```bash
cd execution-campaign/reports/EX-222-helmswap-fee-floor-bypass/broadcast
export RPC_URL="https://mainnet.base.org"     # or private RPC; no key embedded in files
bash run.sh                                   # DRY-RUN preflight + simulation by default; sends nothing
# Only if you deliberately want to reproduce the loss-making demo tx:
export PRIVATE_KEY="<from your own env>"      # never commit; never echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `RECIPIENT`, `DEMO_AMOUNT_WEI`.

## Expected output (dry-run)
`Preflight OK: chain=8453 router=0xB8da...1487 size=18736 minFeeBps=3 treasury=0xF093...Ef237`
then `DRY_RUN: preflight OK ... VERDICT NO-GO`; no transactions sent. `forge script` simulation emits
no broadcast. If a broadcast demo is armed, expected net is negative (see REPORT.md; $0.001 ETH loses
0.03% protocol fee + 0.05% pool fee + price impact; it is not profit).

## Abort conditions
- chain id != 8453; router code size != 18,736 B; `minFeeBps != 3`; `MAX_FEE_BPS != 100`; treasury !=
  `0xF0932924BFefb6405823D27fc1E53AF0986Ef237`; `amountIn*3/10000 == 0`; `CONFIRM_BROADCAST` missing;
  `PRIVATE_KEY` missing for broadcast; any RPC/decode failure.

## Private mempool / ordering
- Base is an OP Stack L2 with a centralized sequencer; no public pending-tx mempool. Exact private
  route documented by bloXroute: **Base Protect** `https://base-rpc.blxrbdn.com` (set as `RPC_URL`).
  Alternative: `base.merkle.io` (keyless Blink/Merkle endpoint) or a paid MEV-protected Base RPC.
  Submission is the same signed tx: `cast send --rpc-url https://base-rpc.blxrbdn.com ...` or
  `RPC_URL=https://base-rpc.blxrbdn.com bash submit.sh`.
- Copycat risk: a searcher seeing the swap can sandwich the DEX leg; output/recipient are fixed, and
  there is no profit to steal from the router itself. Because the trade is loss-making, do not send.

## Rollback / exit plan
- The demo swap is a single atomic tx; if it reverts no state changes. If a demo tx lands, the sender
  receives USDC output and has already paid the 3 bps fee + DEX fee/slippage; exit is simply holding
  or swapping the USDC (no locked position). Revoke any residual USDC allowance to the router if a
  manual approved flow was used (the native demo needs no allowance).
