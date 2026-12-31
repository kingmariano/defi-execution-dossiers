# EX-30 — PredictEX unapproved executor expired-order rebate — Base (8453)

**Verdict context: NO-GO (`no_go`)** — the missing `approvedExecutor` gate on the expiry branch
is real and fork-proven at historical block **70410122** (unapproved caller receives `0.1 USDC`
from a trader's allowance), but live state at pinned block **73543256** has **0 active orders**
across all **60** order books and **all 60 markets are closed** (oracle age min 6,572 s > 3 s
`MAX_ORACLE_AGE_SEC`; perp 100000 oracle age 626,662 s). Expected profit now is **$0**. A victim
trader must sign/post an order and let it expire while a fresh oracle reopens the market; the
attacker cannot manufacture either the victim's signature or the oracle refresh. See `../REPORT.md`.

## Addresses (Base 8453)

| Role | Address | Explorer |
|---|---|---|
| PerpetualManagerProxy (core) | `0x38c4E93bac87b2fb96931dAB876Bb683D388f1A8` | https://basescan.org/address/0x38c4E93bac87b2fb96931dAB876Bb683D388f1A8 |
| PerpetualLimitTradeManager (active module; bug) | `0x0e8c524c9039359fbf5e8533615ab0270a3804ad` | https://basescan.org/address/0x0e8c524c9039359fbf5e8533615ab0270a3804ad |
| LimitOrderBookFactory | `0x022B24680fEc37C8BD5a58eE7F1832b2C5653A59` | https://basescan.org/address/0x022B24680fEc37C8BD5a58eE7F1832b2C5653A59 |
| LimitOrderBook implementation | `0xee7948a1d633616Bce2ce2a9Aa5014200b7c9a64` | https://basescan.org/address/0xee7948a1d633616Bce2ce2a9Aa5014200b7c9a64 |
| LimitOrderBook perp 100000 | `0xCc4373760c536d15F2cd4d8873298Da20EDEb2fC` | https://basescan.org/address/0xCc4373760c536d15F2cd4d8873298Da20EDEb2fC |
| USDC (margin) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | https://basescan.org/address/0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913 |
| Pool share token dUSDC | `0x53f35cE90EB5d9FAA4F4766bF00b9d64c7E10A19` | https://basescan.org/address/0x53f35cE90EB5d9FAA4F4766bF00b9d64c7E10A19 |

## Files

- `script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`;
  preflight-only mode; requires orderCount>0, market open, oracle fresh (`<=3s`), digest OPEN,
  order found in `pollRange`, and `iDeadline <= block.timestamp` (expired) before calling
  `LimitOrderBook.executeOrders([digest], executor, [], [])`; aborts otherwise; broadcast requires
  `CONFIRM_BROADCAST=YES_BROADCAST_EX30`.
- `test/PredictexFork.t.sol` — historical positive control at block 70410122 (unapproved caller
  gets 100000 dec6 USDC rebate) + live-pin negative controls at 73543256 (orderCount=0, oracle
  age 626,662 s, market closed, `tradeViaOrderBook` stale call reverts before rebate).
- `run.sh` — chain-id check, order/oracle/market preflight, dry-run default, confirmation env gate.
- `submit.sh` — broadcast-only wrapper requiring `--broadcast` and `CONFIRM_BROADCAST=YES_BROADCAST_EX30`.
- `calldata/executeOrders_template.txt` — exact selector/ABI template (zero digest placeholder).
- `unsigned_tx.json` — unsigned executeOrders template; not broadcastable while zero orders/closed.
- `foundry.toml` + vendored `lib/forge-std/` (vendored library is not part of `verdict.json` files list).

## Environment variables (names only)

Required preflight: `RPC_URL` (Base mainnet, chain id 8453). Optional: `EX30_PERP_ID` (default
`100000`), `EX30_ORDER_DIGEST` (bytes32 of a live OPEN victim order; required after orderCount>0
and oracle fresh), `EX30_EXECUTOR_ADDRESS` (default sender), `FORK_URL` (for `forge test`),
`EX30_DRY_RUN=1` (set by run.sh dry-run), `EX30_PREFLIGHT_ONLY=1` (set by run.sh when no key).
Broadcast-only: `PRIVATE_KEY` (local env only), `CONFIRM_BROADCAST=YES_BROADCAST_EX30`. Never
write keys or key-bearing RPC URLs into files.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) DEFAULT READ-ONLY PREFLIGHT / DRY-RUN (no key needed). Expected on live state:
export RPC_URL="https://mainnet.base.org"
./run.sh --dry-run
# -> PREFLIGHT chain=8453 block=... perp=100000 orderBook=0xCc43... orderCount=0 oracleUpdateTime=1797272364 ... marketClosed=true brokerCount=1
# -> ABORT: NO-GO: orderCount=0 on order book 100000; no victim order exists to expire. Expected net now = $0.
# exit code 1

# 2) FORK SIMULATION (no broadcast, no key; archive-capable RPC for block 70410122)
export FORK_URL="$RPC_URL"
forge test --match-path test/PredictexFork.t.sol -vv

# 3) HYPOTHETICAL DRY-RUN AFTER A REAL VICTIM ORDER EXISTS + ORACLE FRESH (still no broadcast)
export EX30_ORDER_DIGEST="0x<live-open-order-digest>"
export PRIVATE_KEY="0x..."   # local shell only
./run.sh --dry-run

# 4) HYPOTHETICAL PRIVATE-SEQUENCER BROADCAST (live state is NO-GO and refused by preflight)
export CONFIRM_BROADCAST="YES_BROADCAST_EX30"
export EX30_EXECUTOR_ADDRESS="0x<attacker-rebate-recipient>"
./run.sh --broadcast
```

## Expected output

- `./run.sh --dry-run` on live pinned state exits 1 with `PREFLIGHT ... orderCount=0
  oracleUpdateTime=1797272364 ... marketClosed=true brokerCount=1`, `oracleAgeSec=626662`, and
  `ABORT: NO-GO: orderCount=0 ... no victim order exists to expire. Expected net now = $0`.
- Fork test passes: historical positive control logs `expired_call_ok true`,
  `attacker_usdc_delta 100000`, `trader_usdc_delta -100000`, `orderCount 0`; live negative control
  logs `orderCount 0`, `oracleAgeSec 626662`, `marketClosed true`, `brokerCount 1`,
  `zeroBrokerAllowed false`, `approvedExecutor_attacker false`, and stale `tradeViaOrderBook`
  reverts (`market is closed`) with 0 attacker/trader USDC delta.
- Conditional path (only with a real expired victim order + fresh oracle): `EX30` logs order
  trader/deadline, `caller_approved_executor` (expected false), then `executeOrders` transfers
  100000 dec6 USDC (0.1 USDC) rebate from trader allowance to `EXECUTOR_ADDRESS` and wipes the order.

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` != `8453`.
- `orderCount == 0` on the order book (live: 0 on all 60 books).
- `isPerpMarketClosed == true` or oracle age > `MAX_ORACLE_AGE_SEC=3` (live: all 60 closed; perp
  100000 oracle age 626,662 s).
- `EX30_ORDER_DIGEST` missing, zero, or `getOrderStatus != OPEN (2)`; digest not found in
  `pollRange`; `iDeadline > block.timestamp` (order not actually expired — expiry branch not used).
- Broadcast mode requires `--broadcast`, `CONFIRM_BROADCAST=YES_BROADCAST_EX30`, and `PRIVATE_KEY`;
  `submit.sh` re-checks the same gate.

## Private mempool / MEV route (Base)

Base has **no public peer-to-peer mempool**; Base nodes do not gossip pending transactions and
forward them to the single sequencer (Base docs: https://docs.base.org/specifications/transactions/transaction-ordering).
There is no Flashbots Protect on Base (Ethereum mainnet only). Submit through a trusted Base
sequencer RPC (`RPC_URL` = your own node / dedicated private endpoint; avoid public orderflow
sellers). The sequencer sees transactions in plaintext and orders them by its rules; a searcher
seeing your rebate tx could copy it with a higher priority fee / replace executor address (the
caller chooses `executorAddr`; whoever lands first gets the 0.1 USDC and wipes the order). Because
the value is only 0.1 USDC, copycat competition is likely if the order is public; use trusted
private RPC and submit promptly once an expired order is observed. See `../evidence/mempool_notes.md`.

## Cross-chain funding / repatriation (ETH treasury) and exit

- **ETH → Base:** Across V3 Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` →
  Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; bridge WETH (wrap ETH) and unwrap
  on Base (Base gas token is ETH). Live quotes: 0.001 WETH fee `0.0000020678 WETH` ≈ `$0.0031`,
  ~2 s; 0.01 WETH fee `$0.0057`, ~2 s; min practical 0.0005 WETH (~$0.74; fee ~$0.0029).
  Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` /
  OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` depositETH (~1–2 min, L1 gas only,
  no protocol minimum). For USDC: Across Ethereum→Base 1 USDC fee `0.002753 USDC` (~1 s);
  10 USDC fee `0.004553 USDC`. No extra token acquisition: attacker needs only Base ETH for gas.
- **Base → ETH:** victim rebate is USDC on Base. Across Base→Ethereum SpokePool quote: 1 USDC fee
  `0.013439 USDC` (1.3439%, ~7 s); 100 USDC fee `0.033239 USDC` (0.0332%, ~7 s); **0.1 USDC is
  below Across minimum** (`"Sent amount is too low relative to fees"`), so one expired order's
  0.1 USDC cannot be bridged economically via Across; accumulate ≥10–11 orders (≥1 USDC) or
  retain/spend on Base. Fallback: canonical Base L2StandardBridge
  `0x4200000000000000000000000000000000000010` withdrawal (7-day challenge period + L1 finalize
  gas >$0.01); CEX deposit last resort.
- **Net repatriated:** per expired order gross `0.1 USDC`; measured executeOrders gas `375,216`
  at live Base gas price `0.006 gwei` = `0.0000022513 ETH` ≈ `$0.00334`, plus L1 data fee
  estimated `<$0.002` → net **≈ $0.0967 per order** before bridge; single 0.1 USDC not bridgeable
  via Across. Live net now = $0 (no orders).

## Rollback / exit if a tx lands but the next fails

1. **executeOrders reverts (stale oracle / not expired / not approved path / order missing):**
   no state change, no rebate, only gas on failed tx (private RPC may drop revert). Re-run preflight.
2. **executeOrders lands but order was close-only with no position / failed:** contract wipes order
   and returns false; `_rebateExecutor` still runs on expiry branch only if triggered; if order
   expired, attacker receives 0.1 USDC regardless of trade; no further action.
3. **Tx landed but executor received rebate to wrong address:** irreversible; `_executorAddr` is
   caller-supplied; always pass your own address and verify `EX30_EXECUTOR_ADDRESS`.
4. **No victim order exists (live state):** nothing to sign/broadcast; preflight aborts; worst-case
   loss $0 (or gas if user bypasses preflight and sends a reverting tx).
5. **Bridge failure after rebate:** keep USDC on Base and retry Across/canonical/CEX; worst-case
   loss = gas + 0.1 USDC opportunity only.
