# EX-266 — Madhouse adapter residual drain (Monad, chain 143)

**Status: NO-GO (dust economics, net ~$0.83 < $5).** This package is a complete, guarded,
reproducible execution path for audit purposes. It is default dry-run/simulation.

## Addresses (Monad mainnet, chain id 143)

| Role | Address |
|---|---|
| Vulnerable adapter proxy | `0x478152a1F8cD3FDd75309CC642376ef9655d50b1` |
| Router proxy | `0x6017684Bea9Cb6e9874fC6DBA4438271eBF9F5DA` |
| WMON (wrapped native MON) | `0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A` |
| USDC (native Circle USDC) | `0x754704Bc059F8C67012fEd69BC8A327a5aafb603` |
| iZiSwap LiquidityManager | `0x19b683A2F45012318d9B2aE1280d68d3eC54D663` |
| iZiSwap Swap | `0x34bc1b87f60e0a30c0e24FD7Abada70436c71406` |

Target state checked at Monad block `135173025` (hash
`0x8b8d38948aeaa257830952c67db9cb543c5eb61782b8d6dede115fe06277cce0`, timestamp
`2026-12-30T01:28:39Z`): adapter holds `21.547543000494351433 WMON` and `0.658284 USDC`.
Expected net after gas is about **+$0.83**, far below the $5 minimum.

## What the script does

`DrainScript` (from `script/Drain.s.sol`, with `src/MadhouseDrainer.sol`):

1. Deploys `MadhouseDrainer` from your key.
2. Calls `drainWMON{value: 5 ether}(sender)` — wraps 5 MON, creates a self-minted mock token > WMON,
   creates an iZiSwap pool, mints a wide LP position, calls the public adapter `swap()` with the
   adapter's entire WMON balance, then removes liquidity and sends the recovered WMON to you.
3. Approves 2 USDC to the drainer, then calls `drainUSDC(2_000_000, sender)` — same flow for USDC
   (only 0.2 USDC is actually deployed into the LP; the rest returns in the same tx).

No admin role, signature, victim action, or approval from any third party is used. The adapter
function has no caller gate and spends its own balance.

## Environment variables (names only; never commit values)

```bash
export RPC_URL="https://monad.drpc.org"     # or another Monad mainnet RPC
export PRIVATE_KEY="..."                    # only in your local shell; never in files/commands
export EXPECTED_CHAIN_ID=143
```

Your account must hold at least **5 MON** (seed + gas; ~$0.045) and **2 USDC** (~$2.00) on Monad.
Both seeds are returned in the same transaction minus the ~1% iZiSwap pool fee; net capital at
risk is the ~$0.014 gas plus ~$0.01 pool fee.

## Commands

### 1) Dry-run / simulation (default; does not send transactions)

```bash
cd execution-campaign/reports/EX-266-madhouse-adapter-residual-drain/broadcast
./run.sh
```

This runs `forge script ... --rpc-url "$RPC_URL"` **without `--broadcast`**. It executes the full
path locally against the live fork and prints traces/expected balances.

### 2) Broadcast (only after reviewing the dry-run)

```bash
CONFIRM_BROADCAST=YES ./submit.sh
```

`submit.sh` refuses to run unless `CONFIRM_BROADCAST=YES` is set explicitly and the RPC chain id is
143. Never expose `PRIVATE_KEY` on the command line.

## Expected output

- Adapter WMON after: `3` wei (dust left by rounding); adapter USDC after: `0`.
- Sender receives `+21.43980528549187967 WMON` (plus the 5 WMON seed returned) and
  `+0.654989 USDC` (plus the 2 USDC seed returned).
- Gas: ~14.9M gas at ~102 gwei = ~1.52 MON = ~$0.0135 at live MON ~$0.00893.

## Preflight / abort conditions

- `block.chainid == 143` (script and shell both check).
- Sender has >= 5 MON and >= 2,000,000 raw USDC (2 USDC).
- Adapter still holds > 0 WMON **and** > 0 USDC (if the owner called rescue or another actor
  drained it, the script reverts before spending gas on pool setup).
- `iZiSwap` `createPool`/`mint` must succeed; iZiSwap had no pause observed at the pin.
- Abort if simulation output shows the adapter balances already zero, or if the chain id/RPC is
  not Monad mainnet.

## Private mempool / ordering

Monad has **no public global mempool and no Flashbots-style private relay**. Per Monad docs,
RPC nodes forward transactions directly to the next 3 block leaders' local mempools; ordering is
priority-fee based at leader discretion. Use a direct/own Monad RPC, a priority fee if needed, and
note that each drain call is atomic (seed + drain + withdrawal in one tx). A copycat could race
you only by submitting its own competing pool drain; worst case for you is losing gas (~$0.014)
and the ~1% pool fee (~$0.01), because the seed is recovered in the same tx if the adapter still
has funds. The deployment and approval transactions hold no funds.

## Unsigned transaction reference

`unsigned_tx.json` contains the deployment bytecode and unsigned calldata templates for
`drainWMON(address)`, `approve(address,uint256)` and `drainUSDC(uint256,address)`. The Foundry
script is the canonical path; the JSON is for inspection/air-gapped signing.

## Rollback / exit plan

- If the drainer deploys but a later call reverts, the deployed contract is inert; call the
  remaining functions manually with `cast send` using the addresses/calldata in `unsigned_tx.json`.
- Seed capital is recovered inside each call; there is no lock or cross-chain step.
- To exit WMON to native MON, call `WMON.withdraw(balance)`. To exit USDC to ETH, bridge via
  Circle CCTP / Across / Relay (LI.FI quoted 0.7 USDC -> 0.000437 ETH, ~$0.026 fees at pin).
- If the owner rescues the adapter balance first, the opportunity disappears; abandon.

## Explorer

- Adapter: https://monadvision.com/address/0x478152a1F8cD3FDd75309CC642376ef9655d50b1
- Router: https://monadvision.com/address/0x6017684Bea9Cb6e9874fC6DBA4438271eBF9F5DA

## Evidence

See `../evidence/` and `../REPORT.md`. Fork proof logs:
`../evidence/fork_poc_fresh.log` and `../evidence/broadcast_pkg_fork_test.log`.
