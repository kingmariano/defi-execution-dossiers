# EX-269 — Naos router native-balance refund sweep — broadcast package

**Verdict: NO-GO · category `no_go` · all-in net now $0.13 (gross $0.154) · min capital $0.50.**
The path is live and permissionless, but the only live value is 0.0001 ETH ($0.154) at Base block 77020876, below the $5 threshold. This package is provided for audit/reproduction. **Do not broadcast expecting profit.** No key is stored here; default mode is dry-run.

## What this does
One Base transaction calls the Naos router `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531` with `value = 1 wei` and `FRESH_CALL` (selector `0xbc79339b`, amountIn=0, minOut=0, public Uniswap V3 WETH→USDC step via SwapRouter02, empty quote signature, deadline 2000000000). At the end the router refunds its entire `address(this).balance` (pre-existing 100,000,000,000,000 wei + msg.value handling minus swap input) to `msg.sender`, leaving router balance 0 and sender net +99,999,999,999,999 wei. `value=0` reverts; `value=1 wei` is the minimum and yields the full seed. With `value=1e12` the same call gives +0.000099 ETH + 0.001532 USDC dust.

## Files
- `script/NaosSweep.s.sol: NaosSweepScript` — Foundry script; requires chain id 8453 and router balance >0; reads `PRIVATE_KEY` from env only if set, else simulates from `SENDER`; calls router with `value=1`.
- `run.sh` — preflight (chain id, runtime keccak `0xb3e86907…fb6a9`, balance >0) + dry-run default.
- `submit.sh` — explicit broadcast wrapper requiring `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` from env.
- `tx_unsigned.json` — unsigned illustrative single call (`to=0xaA1ABC…E531`, `value=0x1`, gas `0x35678`, input 836 bytes). Replace `from`; never paste a key.
- `foundry.toml`, vendored `lib/forge-std/` (unlisted in verdict files).

## Addresses / explorer
- Base router: `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531` — https://basescan.org/address/0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531
- USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`; WETH `0x4200000000000000000000000000000000000006`; SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481`; Quoter `0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a`.

## Exact commands (env names only)
```bash
cd execution-campaign/reports/EX-269-naos-trade-router-refund-sweep/broadcast
export RPC_URL="https://mainnet.base.org"       # or own Base node/sequencer
bash run.sh                                     # DRY-RUN only, no key needed

# Broadcast (NO-GO; only to reproduce; requires own funded Base EOA)
export PRIVATE_KEY="<your key from secure env>"
export CONFIRM_BROADCAST=YES
bash submit.sh
```
Env names: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `SENDER` (dry-run default uses a funded Base address only for simulation; it never signs). Script/run.sh never print keys.

## Preflight / expected output / abort conditions
- Abort if RPC chain id != 8453; router runtime keccak != `0xb3e86907ecc11028535bcd09f3b6e8cfc91421a550b2b36ce4cf70e8f11fb6a9`; router balance == 0.
- Dry-run output: `router_balance_wei=100000000000000`, trace shows `deposit{value:1}`, swap, then `0x…receive{value:100000000000000}`, router balance 0; gasLimit 218,744; estimated amount required 0.000002296812 ETH.
- Broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`; else refuses.
- Expected net: +0.000099999999999999 ETH (~$0.154 gross); after gas and Across roundtrip ~$0.133. Profit alone is below Across minimum (0.000323788 ETH / 0.50 USDC), so combine with a 0.0005 ETH funding float to bridge back, or keep the ETH on Base.

## Private mempool / ordering
Base has a single Coinbase sequencer and no public P2P mempool; Flashbots Protect is mainnet-only. Submit directly to Base sequencer RPC/own node via `submit.sh` (`forge script ... --rpc-url "$RPC_URL" --broadcast -vvvv`). A copycat can copy the calldata and take the 0.0001 ETH first; at risk is only 1 wei + gas (~$0.0035). Submit immediately after preflight.

## Exit / rollback
No approvals; the call transfers native ETH directly to sender. If it reverts (empty router, wrong state), only gas is lost. If it succeeds, profit is already native ETH on Base; hold, spend on Base, or bundle with other funds to bridge via Across (Base→ETH) / official bridge / CEX. Across rejects a 0.0001 ETH withdrawal alone with `AMOUNT_TOO_LOW`.
