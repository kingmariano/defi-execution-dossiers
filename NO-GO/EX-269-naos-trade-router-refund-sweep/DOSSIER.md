# Naos Trade — router native-balance refund sweep (permissionless sweep of ETH held by Naos routers)

**Target:** `naos-trade` (Naos Trade, DEX Aggregator, aggregators track)
**Verdict:** EXTRACTABLE (no EX number assigned; parent assigns from EX-01)
**Confidence:** HIGH
**Chain:** Base (live value); same logic in Ethereum latest router (latent, zero balance) and other new-generation routers
**Pinned state:** Base block `76070328` (hash `0x03883757a54ac184815f1dcb7eccce4315af633702611ddc19e3b9e85920cb12`, timestamp 1798404441); Ethereum block `26724100` (hash `0x74adf1f3c48cbce89ca06fba4da0ca8d2893b72771b0c6a449000b55d29bf1c3`)

## Affected addresses

| Chain | Contract | Role | Code size / hash at pin | Balance held at pin |
|---|---|---|---:|---:|
| Base | `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531` | active Naos router (payable entry `0xbc79339b`) | 24,272 bytes / `0xb3e86907ecc11028535bcd09f3b6e8cfc91421a550b2b36ce4cf70e8f11fb6a9` | **0.0001 ETH (100,000,000,000,000 wei)** |
| Ethereum | `0xA5619f0bBb5277BAbbFdEdC6B1Ee2Cd002FcB5A2` | latest Naos router (`swapExact` `0x6495aad3`) | 21,259 bytes / `0xbf76fe9e1e888b1961ef149ee986c59d879692994b6f5a90a599ed47b78982c1` | 0 ETH at pin (latent bug; 0.25 ETH seeded test refunded in full) |

Other new-generation router versions (e.g. Base `0xaa1abc...` family and Robinhood `0xb01ca24b...` holding 1e13 wei dust with selector `0x39ecce49`) share the same refund pattern; old-generation routers (`0x0f27c5c1`, e.g. Base `0x21e99b...` 0.050 ETH, `0x1d733e...` 0.027 ETH, Avalanche `0xa3a500...` 1.110 AVAX) were tested and refund only explicitly accounted `msg.value` leftovers, **not** their pre-existing native balance. Only the 0.0001 ETH on Base `0xaa1abc...` is counted in the finding below.

## Bug

Router swap entrypoints compute the native refund to `msg.sender` from the contract's entire `address(this).balance` at the end of a trade instead of from the caller's unspent `msg.value` delta. Any native ETH held by the router (accidental transfers, forced sends, dust left by earlier operations) is therefore paid to whoever calls a valid swap; no ownership, signature, or caller binding is required.

Base `0xaa1abc...` entry `0xbc79339b(uint256,uint256,Step[],Config)`:
- accepts `amountIn=0` to spend `msg.value`; `minUsdOut=0`; a public Uniswap V3 WETH/USDC Step (`WETH -> USDC` via SwapRouter02 `0x2626664c...`, fee 3000, tick 60, hook 0);
- the trailing `Config.bytes` quote signature field is **not validated**: empty signature, zero signature, stale signature, and changed future deadline all succeed (`test_aaRouter_variants`);
- any caller can send a tiny swap (`msg.value = 1e12 wei = 0.000001 ETH`) with `deadline = 2000000000`, and at the end the router sends its whole `address(this).balance` to `msg.sender`.

Ethereum latest router `0xa561...` `swapExact` (`0x6495aad3`) has the same native refund: with a 0.25 ETH seeded balance at block 26724100, replaying the real 0.1 ETH native swap (tx `0x1df708e2...`) caused the router to send the full pre-existing 0.25 ETH to the caller (trace in CI/local run); the router currently holds 0 ETH on all 19 chains, so only the Base instance is live-value extractable.

## Path / state change

Trigger (Base, pinned block 76070328):
1. Attacker calls `0xaA1ABC...` with `value = 1,000,000,000,000 wei` and fresh calldata `FRESH_CALL` (`0xbc79339b`, empty quote signature, deadline 2,000,000,000).
2. Router sends 1% fee/ fee shares from `msg.value`, wraps 0.99e12 wei into WETH, swaps via Uniswap V3 WETH/USDC pool to USDC sent to attacker; it then pays `address(this).balance` (the pre-existing 1e14 wei) to `msg.sender`.
3. Attacker keeps the USDC output and the full 1e14 wei balance.

Before/after:
- Base router native balance: `100,000,000,000,000` → `0` wei (`-1e14`)
- Attacker ETH balance delta: `+99,000,000,000,000` wei (net: sent 1e12, received 1e14)
- Attacker USDC delta: `+1,593` micro-USDC (from the swap; worth ~$0.001593)
- Net economic gain ≈ 0.0001 ETH ($0.159 at the pool-implied ETH price ~$1,593 from the USDC output; $0.159 ETH value) minus negligible Base gas.

## Economics / gate

- Capital required: 1e12 wei (0.000001 ETH) for one call; no flash loan, no timing/oracle gate, no signature/allowlist.
- Gain: 1e14 wei seed + swap output value ≈ 0.0001 ETH = **~$0.159** at $1,593/ETH.
- Cost: Base gas for ~246k gas; at Base L2 gas price this is well under $0.01 (test harness reports 245,938 gas). Net positive after gas by >$0.15. If a caller uses a larger msg.value, the same 1e14 wei is still refunded in addition to swap output, but the 1e12 wei input minimizes slippage/fees and maximizes margin.
- Attacker value is strictly funded by the router's pre-existing balance; the swap itself is an ordinary public Uniswap V3 trade and returns market output. Trigger is permissionless and single-transaction.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_31/work/naos-trade/fuzz/test/PoC_Base_RefundDrain.t.sol`
- CI run: `52174399777` (`ci/ci_heavy.sh --wave 31 --slug naos-trade --job poc --timeout 20`), artifact:
  `research/campaigns/remaining-defi-categories/waves/wave_31/work/naos-trade/ci-artifacts/run-52174399777/`
- Result: `[PASS] testPoC_BaseRouterRefundDrain()` (Base fork at `76070328`, gas 245,938); asserts router balance 1e14 → 0, attacker ETH delta +99e12 wei, attacker USDC delta +1,593.
- Additional local evidence for Base signature variants and Ethereum latest-router seeded refund: `work/naos-trade/fuzz/test/BaseProbe.t.sol` and `work/naos-trade/fuzz/test/NaosTrade.t.sol`; Ethereum trace in `/tmp`/work logs (seeded 0.25 ETH refunded to caller in `test_latest_router_real_swap_replay_no_seed_drain`).

Run locally from `work/naos-trade/fuzz`:
```
BASE_FORK_RPC=https://base-rpc.publicnode.com forge test --match-path test/PoC_Base_RefundDrain.t.sol -vv
```

## Risks / scope notes

- The drain is of a router's stranded native balance, not user approvals directly. It does not spend user ERC20 allowances.
- The vulnerable code also exists in the latest Ethereum router implementation; any ETH sent to it (accidental transfer or forced send) is immediately sweepable by the next caller. Currently zero balance at pinned blocks across all 19 EVM chains except the Base instance noted.
- Fix: compute refund from the caller's accounted unspent input (`msg.value - amountSpent` / tracked balance delta), not `address(this).balance`; restrict `emergencyWithdraw`/`withdraw` to owner only (already owner-gated).
- Old router generation tests (`test_oldBaseRouters_noRefund`) confirm 0.08 ETH on Base / 1.11 AVAX on Avalanche old routers were not drained by swaps; not counted in this dossier.
