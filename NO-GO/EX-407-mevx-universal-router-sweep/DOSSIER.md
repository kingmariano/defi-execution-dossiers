# MEVX — Base UniversalRouter forks expose unauthenticated SWEEP and drain residual user ETH

- **Protocol:** MEVX (MevX / Telegram trading bot and multi-chain terminal; DefiLlama id 4945, category Telegram Bot, `services-tools`, queue/audit rank 2951)
- **Chains / addresses (Base mainnet, chain id 8453):**
  - `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4` — MEVX UniversalRouter fork, balance **1,166,900,000,000,000 wei = 0.0011669 ETH**, code size 24,386 B, codehash `0x3385bd3c4c58b35a115afe05c046f4397735246e23375a457861d0608707d8ba`, deployer `0x2803e636498568182594f2909c8d6cce8820be15` nonce 689, owner() = `0x2803e636498568182594f2909c8d6cce8820be15`
  - `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf` — MEVX UniversalRouter fork, balance **99,100,000,000,000 wei = 0.0000991 ETH**, code size 23,633 B, codehash `0x9df61749e8a28b61b3f595c087b077db45aca076c8fc9b0e555883ca929d9295`, deployer nonce 625, owner() = `0x2803e636498568182594f2909c8d6cce8820be15`
  - Same class (secondary dust): `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC` (legacy V3-style router; public `refundETH()` sweeps 837,709,898,065 wei), `0xc4eFB1f5bAB8E20779DD09E725fbD35eb838A740` (Base proxy; impl `0x6618c4a186a214c7aaf3d2627cfca305a09e86d0`; public `refundETH()` sweeps 300,000,000,000 wei).
- **Pinned state:** Base block **76,861,495** (2026-12-29); ETH price **$1,543.385** (DefiLlama coins API, timestamp 1798562864); Base `eth_gasPrice` at probe = 6,000,000 wei (0.006 gwei).
- **Severity:** MEDIUM-HIGH (permissionless direct value loss of residual protocol/user ETH; no capital, no privilege, no oracle/timing gate; amount currently ~$1.95 gross).

## Bug

The two MEVX routers are forks of Uniswap's Universal Router with a custom MEVX owner/payout layer. Their `execute(bytes,bytes[])` entrypoint is guarded by a reentrancy lock (`isNotLocked` / `ContractLocked()`), but the overloaded MEVX entrypoint

- selector `0xe57eb2b7` = `execute(bytes,bytes[],uint128,address)` (feeRate/feeRecipient route),
- selector `0xf61f6fc8` = `execute(bytes,bytes[],uint256,uint128,address)` (same with deadline),
- selector `0xb02a37d7` = executor with tips array,

remains publicly callable and reaches the same Universal-Router command dispatcher **without restricting the `SWEEP` command (`0x04`)** to the owner or to a zero pre-existing balance. `SWEEP` is designed to send the router's own ETH/token balance to an arbitrary recipient (`amountMin` only lower-bounds the balance). Any unprivileged caller can therefore sweep all ETH held by the router.

Decompilation (heimdall 0.9.2) and bytecode tracing confirm the `e57eb2b7` path dispatches Universal-Router commands (`0x00..0x20` range), with `SWEEP` reaching the payment helper and `CALL recipient` with `address(this).balance`. The direct `execute(bytes,bytes[])` call from an attacker reverts `ContractLocked()` (custom error `0x6f5ffb7e`), showing the lock is not a defence for the overloaded entrypoint. Other newer MEVX router variants deliberately stub `refundETH()`/`sweepToken()` to no-ops (verified on `0x9784D79023A1C66f6959d1d147BfDA234577BFA1`, which holds 0.002504 ETH and is *not* sweepable) while these older UniversalRouter forks left the public command path live.

## Attack path (permissionless, 2 transactions)

1. Encode a Universal Router SWEEP command:
   - `commands = 0x04`
   - `inputs[0] = abi.encode(address token=0 (native ETH), address recipient=attacker, uint256 amountMin=0)`
2. Call `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4.e57eb2b7(commands, inputs, uint128(0), address(0))` from any unprivileged address.
   - Verified trace: `CALL attacker.receive{value: 1166900000000000}()` → attacker receives entire router balance.
3. Repeat on `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf` (receives 99,100,000,000,000 wei).
4. Optional same-class dust: call `refundETH()` on `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC` (837,709,898,065 wei) and `0xc4eFB1f5bAB8E20779DD09E725fbD35eb838A740` (300,000,000,000 wei).

## Before / after state (pinned Base block 76,861,495)

| Contract | Before (wei) | After one call (wei) | Attacker delta |
|---|---:|---:|---:|
| `0x0A0E330A…a8f4` | 1,166,900,000,000,000 | 0 | +1,166,900,000,000,000 |
| `0x005E39c8…8ccf` | 99,100,000,000,000 | 0 | +99,100,000,000,000 |
| `0x867d133E…56bC` | 837,709,898,065 | 0 | +837,709,898,065 |
| `0xc4eFB1f5…A740` | 300,000,000,000 | 0 | +300,000,000,000 |
| MevX 0x9784 control | 2,504,085,300,902,155 | unchanged | 0 (stub) |

Total extractable: `1,267,137,709,898,065 wei = 0.001267137709898065 ETH`.

## Economics

- Gross USD at $1,543.385/ETH: `0.001267137709898065 × 1543.385 = $1.95568`.
- L2 gas measured in traces: 51,060 gas × 2 sweeps + 28,563 + 33,482 = 164,165 gas. At 6,000,000 wei/gas → `984,990,000,000 wei = 0.00000098499 ETH = $0.00152`.
- Base L1 data fee for ~200-byte calldata is on the order of sub-cent here; even conservatively reserving $0.05 keeps net ≈ **$1.90**.
- **Net: ≈ $1.9542 (positive), zero capital, no flash loan, no slippage, no bridging, no lockup.** Call is one transaction per router (can be bundled via multicall/same block).

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_60/work/mevx/fuzz/test/MevxSweep.t.sol` (Foundry, fork of Base mainnet at block `76861495`).
- Result: **6/6 tests PASS** (log `.../work/mevx/evidence/poc-foundry.log`):
  - `test_sweep_MEVX_Router1_drains_all_ETH` → attacker balance +1,166,900,000,000,000, router balance 0.
  - `test_sweep_MEVX_Router2_drains_all_ETH` → attacker balance +99,100,000,000,000, router balance 0.
  - `testFuzz_sweep_minOut_below_balance_always_drains` → 256 runs, any `minOut ≤ balance` still drains full balance.
  - `test_legacy_refundETH_router_sweeps_all_ETH` → 0x867d drains 837,709,898,065.
  - `test_stub_refundETH_control_no_gain` → 0x9784 no-op, no gain.
  - `test_knownPositive_same_harness_drains_vulnerable_router` → injected vulnerable router drained with identical payload.
- Trace evidence: `work/mevx/evidence/sweep_0a0e33.trace.txt`, `sweep_005e39.trace.txt`, `refundETH_867d.trace.txt`, `refundETH_c4ef.trace.txt`, `noop_refund_9784.trace.txt`.
- Raw calldata prefix: selector `e57eb2b7` + ABI `(bytes commands=0x04, bytes[] inputs=[abi.encode(address(0), recipient, 0)], uint128 0, address 0)`.

## Risks / limitations / notes

- The findings cover only the live Base deployments; no mainnet transactions were broadcast (read-only simulation/local fork).
- These contracts are unverified on BaseScan; source was reconstructed via heimdall decompilation and local selector resolution (`e57eb2b7 = execute(bytes,bytes[],uint128,address)`, `f61f6fc8 = execute(bytes,bytes[],uint256,uint128,address)`).
- Residual balance may grow when users leave ETH refunds on this legacy router family; current snapshot is $1.95 gross. Newer MEVX routers (`0x9784…`) stubbed `refundETH`, indicating MEVX partially mitigated but did not remove/disable/zero-balance the older UniversalRouter forks or restrict the SWEEP command.
- Off-chain MEVX Telegram bot/sub-wallet key custody, backend/API and frontend/CDN supply chain are outside this contract finding and remain unverified (not claimed safe).

## Suggested fix

- Restrict `SWEEP`/`TRANSFER` of pre-existing balances in the `execute` dispatcher (or require `msg.sender == owner` for `SWEEP`/`TRANSFER` when the balance is not produced within the same call), and/or remove/guard the `e57eb2b7`/`f61f6fc8`/`b02a37d7` wrappers; owner-withdraw residual ETH from `0x0A0E33…`, `0x005E39…`, `0x867d…`, `0xc4eF…` and pause/replace the old UniversalRouter deployments. Also guard/replace public `refundETH()` on legacy routers with an owner-or-refund-only-via-msg.value path.
