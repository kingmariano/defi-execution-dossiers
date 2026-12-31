# EX-21 broadcast package — Panoptic V2 (Ethereum mainnet, chain id 1)

**Verdict:** NO-GO — category `no_go`. This package is **complete but intentionally non-executable** on live state:
the guarded preflight aborts before any transaction can be signed or broadcast.

**Pinned state:** Ethereum block `26682350` (2026-12-22T00:28:23Z). Pool `isSafeMode() == 3`
(guardian lock), implementation unchanged, and a fresh sender owns zero positions.

## Why this package aborts

- `PanopticPoolV2.dispatch` reverts `StaleOracle()` (selector `0x88cce429`) for any fresh position while
  `safeMode > 2`; a third party passing another holder's tokenId also enters the fresh branch
  (`s_positionBalance[msg.sender][tokenId] == 0`) and reverts.
- Positions are per-account internal balances (`s_positionBalance[owner][tokenId]`), not transferable
  tokens. Short-leg settlement credits only when `msg.sender == owner`; `dispatchFrom` on another
  account does not credit short legs and reverted `AccountInsolvent(0,4)` in the fork test.
- `RiskEngineV2.unlockPool` is `onlyGuardian`; there is no permissionless trigger and no scheduled
  unlock date. The historical attacker contract `0x5714...` has `0` legs live.
- Fork test of the live C084 5-leg settlement under lock succeeded without revert but **debited**
  2.693203 USDC + 0.000553309 WETH of premium; the dossier PoC proved non-revert, not profit.

## Files

- `src/PanopticGuard.s.sol` — preflight guard script. Reads `RPC_URL` and optional `PRIVATE_KEY` from env;
  checks `chainid == 1`, pool `isSafeMode()`, beacon implementation, and `numberOfLegs(sender)`.
  On live state it reverts with `NO-GO: pool guardian-locked...` before `vm.startBroadcast()`.
- `unsigned_tx.json` / `calldata.txt` — reference unsigned `dispatch(...)` calldata for C084's 5 legs;
  **expected to revert `StaleOracle()` (`0x88cce429`); provided for completeness only. Do not broadcast.**
- `run.sh` — chain-id=1 check, dry-run default, confirmation env gate for any attempted broadcast.

## Addresses (Ethereum mainnet)

| Role | Address |
|---|---|
| PanopticPool beacon proxy (USDC/WETH) | `0x00000000000011a63e9aDe4C4983F3Da97D2ca9D` |
| PanopticPoolV2 implementation | `0x000000000000fb2D57fc55f94a69cFfD01d13268` |
| Beacon | `0x000000000000B0EDEAEEEB30dD448DD4afdB9BAB` |
| RiskEngine proxy / impl | `0x000000000000ffE5eFdB5AE76b9200263C58b4C0` / `0x000000000000f69c150aFEa8Cc4f8fC4462AdBB4` |
| CollateralTracker USDC (CT0) | `0xc8aA087fD264E23c007a121d0d56ecBd1D284E05` |
| CollateralTracker WETH (CT1) | `0x2970437595F3DC16983c2c5818aF6A9B59565B2d` |
| Uniswap V3 USDC/WETH 0.05% pool | `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` |

## Environment variables

| Name | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | Ethereum read RPC (public default `https://ethereum-rpc.publicnode.com`) |
| `PRIVATE_RPC_URL` | recommended if broadcasting ever attempted | Private Ethereum RPC: `REDACTED`, `https://rpc.mevblocker.io/fullprivacy`, or `https://eth-protect.rpc.blxrbdn.com` |
| `PRIVATE_KEY` | broadcast branch only | Read by script via `vm.envOr("PRIVATE_KEY", 0)`; guard aborts before use |
| `CONFIRM_BROADCAST` | broadcast branch only | Must equal `I_UNDERSTAND_EX-21_NO_GO` |
| `SENDER` | optional dry-run | Simulation sender; defaults to `0x...dEaD` |

No keys or key-bearing RPC URLs are present in this package.

## Commands

### Dry-run (default; aborts at preflight, expected NO-GO)

```bash
cd execution-campaign/reports/EX-21-panoptic-v2-fee-accounting-underflow/broadcast
RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh dry-run
```

Equivalent raw command:

```bash
RPC_URL=https://ethereum-rpc.publicnode.com forge script src/PanopticGuard.s.sol:PanopticGuardScript \
  --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000dEaD -vv
```

Expected output:
- `PreflightObserved(chainId: 1, ..., safeMode: 3, implementation: 0x000000000000fb2D57fc55f94a69cFfD01d13268, senderLegs: 0)`
- `Revert: NO-GO: pool guardian-locked (safeMode>2); fresh mints revert StaleOracle`
- `run.sh` prints `Preflight aborted (expected NO-GO)... No transaction broadcast` and exits non-zero.
- Evidence: `../evidence/broadcast_dry_run_panoptic.log` and `../evidence/fork_live_panoptic.log`.

### Broadcast branch (guarded; still aborts, no tx sent)

```bash
export RPC_URL=https://ethereum-rpc.publicnode.com
export PRIVATE_RPC_URL=REDACTED
# PRIVATE_KEY loaded only from your own secret store; never write it into a file.
export CONFIRM_BROADCAST=I_UNDERSTAND_EX-21_NO_GO
./run.sh --broadcast
```

Even with the gate, the script's preflight reverts before `startBroadcast()`; `run.sh` reports
`ABORTED as expected (NO-GO): no transaction was broadcast.` There is no valid live exploit tx to submit.

## Private mempool / MEV route

Ethereum private routes verified live (chain id 1): **Flashbots Protect RPC** `REDACTED`,
**MEV Blocker** `https://rpc.mevblocker.io/fullprivacy`, **bloXroute ETH Protect** `https://eth-protect.rpc.blxrbdn.com`.
If a future state ever made a tx valid, submit with `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`
or `cast send --rpc-url "$PRIVATE_RPC_URL"`; do not use a public mempool. At current state no transaction
is valid, and private routing cannot bypass the guardian lock.

## Explorer links

- Pool proxy: `https://etherscan.io/address/0x00000000000011a63e9aDe4C4983F3Da97D2ca9D`
- Implementation: `https://etherscan.io/address/0x000000000000fb2D57fc55f94a69cFfD01d13268#code`
- RiskEngine: `https://etherscan.io/address/0x000000000000f69c150aFEa8Cc4f8fC4462AdBB4#code`
- Historical exploit tx: `https://etherscan.io/tx/0x374992939e993607f34e942c1ff30ac543eeb797d0524e73b6825ada5e2bc45d`

## Funding / repatriation (Ethereum treasury)

Target chain is Ethereum mainnet (the treasury chain): **no bridge required**. Gas token is native ETH
held on mainnet. If a valid extraction ever existed, profit asset USDC/WETH would be swapped to ETH via
Uniswap V3 USDC/WETH 0.05% pool `0x88e6...5640` (or CoW Swap/1inch; fallback CEX deposit), fee 0.05% +
gas, time <1 min; no bridge. Current expected net = **$0.00** because no unprivileged path exists.

## Rollback / exit plan

No live transaction is possible; the guard aborts before `startBroadcast()`, so there is nothing to
roll back and no funds at risk beyond an optional reverted dry-run/attempt (~$0.01-0.02 gas if someone
forces a reverted call). Do not send `unsigned_tx.json`; it reverts `StaleOracle`.
