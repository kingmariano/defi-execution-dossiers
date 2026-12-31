# EX-257 — Toros Options OpenIncentive vault rebate (Base, chain id 8453)

**Verdict: NO-GO (category `no_go`).** Bug is live and code is unchanged, but the
rebate is paid only when a permissioned Toros **executor** fills an open intent
(`executeRfq`/`executeBook` are `onlyExecutor` and require an order-signer
attestation). No fill is forceable permissionlessly, zero fills have occurred since
2026-12-24, and the fresh-state Chamber `execTransaction` path currently reverts
`no oracle mark` except in a ≤90s window after each 4-hourly Toros surface push.
Expected net now: **$0**. Theoretical maximum if the fill gate were solved and
capital were unconstrained: ~$19,791 of the 20,195.106 USDC budget (4+ days at
100k/day cap), or ~$24.49 net on a $500 cycle before option spread.

> This package is guarded: default mode is a read-only fork simulation and performs
> no signing/broadcast. **Do not broadcast** the open-intent path while the fill gate
> and mark-freshness gate are unsatisfied.

## Files

- `src/TorosRebateFarm.s.sol` — Foundry script: preflight + guarded create pool / deposit / approve / submitIntent. Dry-run simulates on a fork using prank/whale funding only in the dry-run branch; broadcast branch requires real USDC and env confirmation.
- `run.sh` — fork dry-run at pinned block (`PIN_BLOCK`, default 77032820).
- `submit.sh` — guarded wrapper requiring `EXPLICIT_BROADCAST=YES`, `CONFIRM_EX_257=YES`, `PRIVATE_KEY`; script reads key from env and calls `vm.startBroadcast(pk)` (no key on CLI).
- `unsigned_txs.json` — unsigned calldata templates for the 5 setup/submit steps (placeholder `from`/pool; no keys).
- `foundry.toml`, `lib/forge-std/` — build config and vendored forge-std (unlisted in verdict files).

## Exact commands

```bash
cd broadcast
chmod +x run.sh submit.sh
export BASE_RPC_URL="https://base-rpc.publicnode.com"   # or your RPC URL env; never store key-bearing URL in files
export PIN_BLOCK=77032820                                 # fresh pin (timestamp 1798596939)
./run.sh
```

At the fresh pin the script is expected to abort before any state change with:

```
ABORT: oracle mark stale > assetMaxPriceAge; Chamber guard reverts no oracle mark; wait for next 4-hourly surface push (~03:55 UTC) window
```

To verify the script's full `createFund → deposit → approve → submitIntent`
simulation path, run against the historical dossier pin where the mark was fresh:

```bash
PIN_BLOCK=76126672 ./run.sh
```

Expected output (historical fresh-mark fork only):

```
EX-257 mode: DRY-RUN
block timestamp: 1798415710
oracle updatedAt: 1798415700
assetMaxPriceAge(MARKET): 90
DRY-RUN pool: 0x2E640bBc82F39761543d822C4403d75236641528
DRY-RUN simulated open intent submitted (see IntentOpened event)
NOTE: fill requires permissioned executor ... not permissionless. No tx was broadcast.
```

Broadcast is guarded (and not recommended while NO-GO):

```bash
export PRIVATE_KEY="0x..."          # never echo/save; read from env only
export EXPLICIT_BROADCAST=YES
export CONFIRM_EX_257=YES
./submit.sh
```

Expected explorer link for Base tx: `https://basescan.org/tx/<HASH>`; pool address
`https://basescan.org/address/<POOL>`.

## Addresses (Base mainnet, pinned block 77032820 / ts 1798596939)

| Role | Address / value |
|---|---|
| Toros `TokenizedOptionsMarket` proxy | `0xcC3f04C5AF8dFa03a829C5648d05AC3713A7c9b8` (impl `0x54B0a557…7aF2c`) |
| `OpenIncentive` | `0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F` — USDC 20,195.105999; `vaultBps=500`; `dailyCap6=25,000e6`; `currentDay=20810`; `spentToday6=1.969151e6` |
| Chamber `PoolFactory` proxy | `0x49Afe3abCf66CF09Fab86cb1139D8811C8afe56F` — not paused; exit cooldown 86,400s |
| Toros price oracle proxy | `0x8fFa842026874259b47603fcB2394Dccb530A25C` |
| Asset handler / max price age | `0x559082da2Be5b23bF4339Fd610Cd4404Fe5f8013`; `assetMaxPriceAge(MARKET)=90s` |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Permissioned executor | `0xadf50D7486cE33d7352e5af283B06807cf4cAAA3` (not us) |
| Order signer | `0xe41e89BAD9bdae863393C79d9e3a0020d15177c1` (not us) |
| Owner Safe (3/5) | `0x4A83129Ce9C8865EF3f91Fc87130dA25b64F9100` — can withdraw budget / set rates |
| Keeper | `0xe65f8ebc32841F688f61565714e5831EF9AD2AaF` — can lower rates |
| Live ETH call instrument | optionAsset `0x4BB4C3CDc7562f08e9910A0C7D8bB7e108861eB4`, subId `39614082287924319838578023168` (`expiry 1806048000` = 2027-03-26T08:00Z, strike 2400e18); dossier prose `…180` is a typo |

## Preflight / abort conditions

- `OpenIncentive.vaultFactory == ChamberFactory`, `vaultBps > 0`, budget > 0.
- Chamber factory not paused, exit cooldown == 86,400s.
- Instrument allowed and unexpired; `bsBand` non-empty.
- **Oracle mark age ≤ `assetMaxPriceAge(MARKET)=90s`.** Fails at fresh pin 77032820
  (mark updatedAt 1798588500, age 8439s); ETH surface updates every ~14,400s
  (last 2026-12-29T23:55:10Z, next projected 2026-12-30T03:55:10Z). Even when the
  mark is fresh, the Chamber `TxGuard` only allows a ≤90s window and the intent
  itself has `intentTtl=60s`.
- Deposit budget covers the intent `limit` (default 500 USDC deposit, 1 ETH-call
  contract, limit = hi/2 = 259.823986 USDC at pin).
- Broadcast also requires actual USDC balance and env confirmations.
- External fill step cannot be performed by this script: only the permissioned
  executor can call `executeRfq`/`executeBook`; the script only submits the user
  intent and warns.

## Why NO-GO (verified blockers)

1. `executeRfq` / `executeBook` are `onlyExecutor` (executor `0xadf50D…`); their
   price must be attested by order signer `0xe41e89…`; `OpenIncentive.onOpen` reverts
   unless `msg.sender == market`. None can be forged or manufactured by an
   unprivileged caller.
2. All 445 intents were read on-chain: 363 Executed, 82 Refunded, 0 pending.
   Intent IDs **402–444 (43 intents) are all Refunded(3)**; last executed ID is
   **401** on 2026-12-24T15:42:15Z. `OpenIncentive.currentDay=20810` (2026-12-23)
   and `spentToday6=1,969,151` unchanged through 2026-12-30.
3. At fresh pin 77032820, `Chamber PoolLogic.execTransaction(MARKET, submitIntent)`
   reverts `no oracle mark` because mark age 8,439s > 90s (fresh fork test).
   Surface pushes occur only every 14,400s (7 ETH pushes observed), limiting the
   on-chain execution window to 90s per 4h.
4. Even if an open fill occurred, the $500-premium rebate is only ~$24.99 gross
   ($24.49 net before option spread) and the option position needs a second
   permissioned fill to exit or holding to expiry (nearest BTC expiry
   2027-01-01T08:00Z; ETH expiry 2027-03-26T08:00Z) plus 86,400s Chamber cooldown.
   The 20,195.106 USDC budget is 3-of-5 Safe withdrawable and keeper/signer-lowerable.

## Private mempool / ordering

Base is an OP-Stack L2 with a centralized sequencer (no public mempool in the
Ethereum sense). Transactions still pass through RPC providers/sequencer; use a
direct Base RPC or private relay route if available (e.g., Flashbots Protect /
bloXroute Base endpoint) and keep the setup atomic. A copycat sees the same public
bug but cannot fill without the executor; the only stealable value is the
incentive rebate on a filled open, which is already blocked. Never submit to a
public Ethereum mempool without a private route.

## Cross-chain funding and exit (Base ↔ Ethereum treasury)

- ETH → Base: canonical OP Stack Standard Bridge deposit (Ethereum L1→L2, ~10–20 min,
  gas only) or Circle CCTP V2 USDC Ethereum domain 0 → Base domain 6
  (Ethereum `TokenMessengerV2` `0x28B5a0e9C621a5BAAdA536219b3a228C8168cf5d`; Base
  `MessageTransmitterV2` `0x81D40F21F12A8f0e3252Bccb954D722d4c464B64`), or Across /
  Stargate fast bridge; gas-token acquisition: bridge/swap USDC→ETH on Base
  (Uniswap V3 / Aerodrome) or CEX withdrawal.
- Base → Ethereum: CCTP USDC Base domain 6 → Ethereum domain 0 (~15–30 min, gas
  only at ~0.07–0.1 gwei Ethereum) or canonical bridge (~7-day challenge for
  withdrawal; use CCTP/Across instead); fallback bridge aggregator/CEX.
- Costs are tiny (~$0.10–$0.50 round-trip gas/bridge) relative to the blocked
  economics; the blocker is the permissioned fill, not funding. For a $500 cycle,
  peak capital ~$500.10 (premium + Base gas + bridge float).

## Rollback / exit plan

- The script's setup txs are independent: if `createFund` succeeds but deposit/
  approve/submit fails, the private pool can be abandoned (no loss except gas) or
  withdrawn after the 86,400s cooldown. `submitIntent` escrow is refundable
  permissionlessly after `deadline` (60s) via `refundIntent(id)` (and
  `refundFeeBps=0`, `refundFeeFixed=0`), so a failed/unfilled intent returns the
  USDC after 60s.
- If a hypothetical open fill lands, the option token and 5% rebate accrue to the
  pool; exiting the option requires another permissioned close fill or settlement
  at expiry, then Chamber withdraw after cooldown. Do not broadcast until the fill
  gate has a real solution.

## Evidence

See `../evidence/` (`base_state_raw.json`, `all_intents.json`, `oracle_surface_history.json`,
`fresh_fork_tests.log`, `dossier_poc_fresh_block.log`, `base_lender_liquidity.json`,
`calculations.json`).
