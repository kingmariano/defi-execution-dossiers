# PredictEX — unapproved executor can collect expired-order rebate from a trader's USDC allowance

- **Protocol:** PredictEX (queue rank 401; wave 9, agent 1)
- **Chain:** Base (chain id 8453)
- **Category / track:** Prediction Market / prediction-launchpad
- **Verdict:** EXTRACTABLE / MEDIUM confidence (code path proven against deployed contracts; exploit requires a trader to have a live, signed order that expires while the market/oracle is open; zero open orders at pinned/current state)

## Addresses (verified on Base)

| Role | Address | Notes |
|---|---|---|
| PerpetualManagerProxy (core) | `0x38c4E93bac87b2fb96931dAB876Bb683D388f1A8` | verified selector→module proxy; holds pool USDC |
| PerpetualLimitTradeManager (active module) | `0x0e8c524c9039359fbf5e8533615ab0270a3804ad` | verified source; contains expiry / rebate ordering |
| LimitOrderBook (perpetual 100000) | `0xCc4373760c536d15F2cd4d8873298Da20EDEb2fC` | verified `LimitOrderBook` implementation `0xee7948a1d633616Bce2ce2a9Aa5014200b7c9a64` |
| LimitOrderBookFactory | `0x022B24680fEc37C8BD5a58eE7F1832b2C5653A59` | verified; owner `0x4A481B0486c00E013122E8bBf05F8c0220e26e85` |
| USDC (margin token) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | Base USDC |
| Pool share token | `0x53f35cE90EB5d9FAA4F4766bF00b9d64c7E10A19` | dUSDC |

Pinned testing block: **70410122** (oracle fresh for SP00/USDC, perps 100000..100019 NORMAL; `orderCount()==0` on active books at this block). Current tip state: `orderCount()==0` and oracle stale/market closed.

## Bug

`PerpetualLimitTradeManager.tradeViaOrderBook(Order _order, address _executor)` checks order expiry before checking the approved-executor whitelist:

```solidity
// PerpetualLimitTradeManager.sol (active module 0x0e8c...)
if (_order.iDeadline <= block.timestamp) {
    _rebateExecutor(_order);
    return false;
}
require(
    LimitOrderBookFactory(orderBookFactory).approvedExecutor(_executor),
    "executor not approved"
);
```

`LimitOrderBook._executeOrder` sets `order.executorAddr = _executorAddr` from the caller-supplied argument of `executeOrders(bytes32[] _digests, address _executorAddr, ...)` and calls `perpManager.tradeViaOrderBook(order, msg.sender)`. For an expired order the early branch calls `_rebateExecutor(order)`, which pulls `perpetual.fReferralRebateCC` (0.1 USDC = `100000` dec6 for perp 100000) from `_order.traderAddr` via `safeTransferFrom` to the manager and sends it to `_order.executorAddr` via `_transferFromVaultToUser`. Because the expiry branch returns before the `approvedExecutor` check, an **unapproved** caller can name any address (e.g. itself) as `_executorAddr` and receive the trader's 0.1 USDC rebate. The trader's normal USDC approval to the manager (needed for order trading) supplies the allowance. The order is then wiped/canceled by `LimitOrderBook` (via `_executeCancelOrder`/`_wipeOrder`).

## Exploit path

1. A trader posts a self-signed order via `LimitOrderBook.postOrders` (or has an order posted by an allowed broker), e.g. a close-only/market order with a deadline in the near future, and has USDC approved to the PerpetualManagerProxy (standard prerequisite for trading).
2. The order passes its `iDeadline` while the oracle is fresh/market open (execution requires `timeLimit <= getOracleUpdateTime(perpId)`; oracle freshness is `MAX_ORACLE_AGE_SEC=3` at trade time, and trade-delay is enforced for non-expired orders only).
3. Any unprivileged account calls `LimitOrderBook.executeOrders([digest], attackerAddress, [], [])`.
4. `tradeViaOrderBook` sees `iDeadline <= block.timestamp`, calls `_rebateExecutor`: `0.1 USDC` (perp 100000 `fReferralRebateCC = 1844674407370955272` ABDK = 0.1 token units) moves from the trader to the manager and then to `attackerAddress`; the order is removed.
5. Attacker is not in `LimitOrderBookFactory.approvedExecutor` (PoC logs `attacker_approved: 0`).

## Before/after state (PoC at block 70410122)

| Account | Before | After | Delta |
|---|---:|---:|---:|
| Attacker (`0x...c0DE`) USDC | 0 | 100000 dec6 | **+0.1 USDC** |
| Trader (`0x...bEEF`) USDC | 146204947 | 146104947 | **-0.1 USDC** |
| Order book `orderCount()` | 1 | 0 | order canceled/wiped |
| `approvedExecutor(attacker)` | false | false | role never granted |

Log from the deployed-code fork test (`logs/pred_control_expiry.log`):

```
expired_call_ok: 1
attacker_approved: 0
caller_approved: 0
attacker_usdc_delta: 100000
trader_usdc_delta: -100000
order_count_after: 0
```

Transaction gas on Base at the pinned block (~0.006 gwei base fee; executeOrders-oriented path ~150k–300k gas) is on the order of 0.001–0.002 USD, leaving a positive net of roughly **0.098–0.099 USD** per expired order (assuming ETH ~$2.8k); no flash loan or capital is required.

## Economics / gate

- Gross extraction: fixed `fReferralRebateCC` = 0.1 USDC per expired order (perpetual-specific; max 1 active order per trader per order book due to `MAX_ORDERS_PER_TRADER=1`).
- Cost: L2 gas only; attacker needs no capital beyond gas.
- Gate/trigger: **a victim trader must have a live order that expires while the oracle is fresh/market open and have USDC allowance to the proxy**. At the pinned and current snapshots all active order books have `orderCount()==0`, so this is not currently triggerable on live state; it becomes triggerable as soon as any trader posts an order and lets it expire. The attacker cannot create a victim order alone (posting for a non-sender requires the trader ECDSA signature).
- Why still extractable: once a victim order exists, the value is taken from the victim's approved USDC without any role, the attacker's balance increases on-chain, and the exploit is deterministic against deployed code. The unauthorized part is the bypass of the `approvedExecutor` gate plus attacker-chosen executor address for the rebate.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_9/work/predictex/fuzz/`
- Deployed-code fork fuzz: 1200/1200 runs in `PredFuzzTest.testFuzz_noFreeValue` passed (LP and trade round-trips never positive), 19/19 matrix tests passed, 2/2 controls passed (see `logs/pred_fuzz.log`).
- Test: `test/Expiry.t.sol::PredExpiryTest.test_expired_order_unauthorized_executor_rebate`
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_9/work/predictex/fuzz
  forge test --fork-url https://mainnet.base.org --match-contract PredExpiryTest -vv
  ```
- Harness sets up a deterministic whitelisted broker via `vm.prank(factoryOwner); addBroker(broker)` and signs the broker digest with `vm.sign(BROKER_PK, ...)` (owner role simulation only to post a valid broker order; no executor/attacker role is simulated: `caller_approved=0` and `attacker_approved=0`). The trader's USDC approval, expiry check, rebate transfer and cancellation are real.

## Risks / notes

- Impact is capped at the fixed 0.1 USDC rebate per expired order, not trader principal or pool funds; repeated exploitation requires repeated victim expired orders (one per trader per book).
- The same rebate is intended for approved executors cleaning failed/expired orders; the bug is the missing executor gate and caller-chosen `executorAddr` for the expiry path.
- The detailed negative findings for other paths (oracle/admin/AMM/LP accounting) remain in the matrix (`work/predictex/matrix.md`); they do not remove this EXTRACTABLE path.
