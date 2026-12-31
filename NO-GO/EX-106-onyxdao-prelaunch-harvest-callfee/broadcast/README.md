# EX-106 broadcast package — OnyxDAO prelaunch OnyxVault2 harvest -> ApeSwap sale (Arbitrum One, chain id 42161)

**Verdict: NO-GO** (`no_go`) — dust profit < $5, realizable value to ETH treasury $0 after bridge minimums. This package is the complete auditable/reproducible execution path; do **not** broadcast unless you intentionally want to test a no-go dust transaction.

## Addresses (Arbitrum One, chain id 42161)

| Role | Address | Code hash / size (pin 536389525) |
|---|---|---|
| ONYX2 token | `0x8605B705159646d86c003e8Ebb171ef91b9b0B9B` | `0x2fab921f…198988`, 6,550 B |
| MasterChef2 (pool 0) | `0xD5630D19A5c44C6A40EcC8f0F5896cCa78bf0318` | `0x57b7ea7d…1971a6d`, 8,688 B |
| OnyxVault2 (harvest target) | `0xAdF5863c964e78cebe93c201179923Bc957317dd` | `0x5cdbdcf1…149aa37`, 8,148 B |
| ApeSwap ONYX2/WETH pair | `0x4d3fa63b65A3d2C38Ac1606718E55F7819ea0E2A` | `0xd5556525…95b15bf`, 11,254 B |
| WETH | `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` | — |

Explorer links (ArbitrumScan): `https://arbiscan.io/address/0xAdF5863c964e78cebe93c201179923Bc957317dd`, `https://arbiscan.io/address/0x8605B705159646d86c003e8Ebb171ef91b9b0B9B`, `https://arbiscan.io/address/0x4d3fa63b65A3d2C38Ac1606718E55F7819ea0E2A`.

## How it works (3 EOA txs; no helper contract, no approvals)

1. `OnyxVault2.harvest()` (permissionless only while caller is a plain EOA: `notContract` requires `msg.sender == tx.origin` and empty code; a 7702-delegated EOA fails). `MasterChef2.updatePool(0)` mints the remaining cap 1,746,860.982683982684 ONYX2; the vault receives its pending and pays `callFee=25` bps (0.25%) of `available()` = **4,258.227912267569307960 ONYX2** to caller.
2. `ONYX2.transfer(pair, callFee)`.
3. `pair.swap(amount0Out=WETH_out, 0, attacker, "")`; `pair.token0()==WETH`, `token1()==ONYX2`; constant-product 0.3% fee gives **16,788,986,057,969 wei WETH** at fresh pin reserves (29,494,634,217,111 WETH / 3,212,894,144,503,521,505,958 ONYX2).

Fresh pinned state: block **536389525** (`0x7a50faec…15408ad`, ts `2026-12-24T20:35:00Z`), ONYX2 totalSupply 8,253,139.017316017 ONYX2, cap 10,000,000, `onyxPerSecond=1e18`, pool0 lastRewardTime 1679161395, vault paused false, callFee 25, performanceFee 200.

## Env vars (never write keys or key-bearing URLs into files)

- `RPC_URL` — Arbitrum One RPC (public `https://arb1.arbitrum.io/rpc` works for dry-run).
- `PRIVATE_KEY` — signer key, read from env only. Signer must be a plain EOA with no EIP-7702 code.
- `PRIVATE_RPC_URL` — only for `--broadcast` (e.g. `https://arb1.sequencer.arbitrum.io/rpc` or bloXroute Protect/private builder endpoint).
- `CONFIRM_BROADCAST=YES` — explicit confirmation required only for live broadcast.
- `DRY_RUN=1` — set by `run.sh` for simulation; never used with `--broadcast`.

## Commands

```bash
cd broadcast
# 1) Preflight + local fork simulation (no broadcast; default):
DRY_RUN=1 CONFIRM_BROADCAST= RPC_URL=https://arb1.arbitrum.io/rpc \
  PRIVATE_KEY="${PRIVATE_KEY}" ./run.sh --dry-run
# or directly:
DRY_RUN=1 CONFIRM_BROADCAST= RPC_URL=https://arb1.arbitrum.io/rpc \
  PRIVATE_KEY="${PRIVATE_KEY}" forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
# 2) Guarded live broadcast (ONLY with explicit confirmation + private/sequencer RPC):
CONFIRM_BROADCAST=YES RPC_URL=... PRIVATE_RPC_URL=https://arb1.sequencer.arbitrum.io/rpc \
  PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh
# (submit.sh calls ./run.sh --broadcast; requires CONFIRM_BROADCAST=YES in env)
```

Optional raw call-only alternative (after eth_call simulation confirms state): `unsigned_txs.json` contains unsigned tx templates (no signature/key). Passes 2–3 are state-dependent; use `run.sh` to recompute live values.

## Expected output (fresh pin 536389525, ETH $1538.18)

- `ONYX2 harvest callFee (wei) 4258227912267569307960`
- `WETH out (wei) 16788986057969` (= 0.000016788986057969 WETH = $0.025824)
- 3-tx gas measured on fork: 439,668 gas × 20,010,000 wei = 8,797,756,680,000 wei = $0.013526
- L1 poster fee order $0.000019 (observed 12,388,428,618 wei at prior pin) → **net on Arbitrum ≈ $0.012279**
- Second `harvest()` pays **0** (cap reached, emission rate zeroed); one-shot only.
- Funding from Ethereum (Relay 0.0005 ETH → 0.00048617 ETH) costs $0.0376 → all-in from ETH treasury **negative −$0.025**; exit to Ethereum below Relay min 0.00002 ETH (quote output at min = $0.00076, 97.5% fee) → **realizable to ETH treasury $0**.

## Preflight / abort conditions (enforced by `run.sh`)

- RPC chain id must be 42161; signer env present.
- `VAULT2.paused()` must be `false` (abort if paused).
- `ONYX2.totalSupply() < cap()` (abort if already at cap / already harvested).
- Pair WETH balance > 0 and pair reserves non-zero (abort if drained).
- Script simulation checks harvested callFee > 0 and computed WETH out > 0, else reverts.
- Re-run preflight immediately before broadcast; if any state changed, script aborts.

## Private mempool / ordering

- Arbitrum One has a centralized FIFO sequencer and no public mempool gated by priority fee; submit via direct sequencer `https://arb1.sequencer.arbitrum.io/rpc` or a private builder (bloXroute Protect / Merkle) for `--broadcast` (`PRIVATE_RPC_URL`). Public RPC is for dry-run/preflight only.
- Copycat risk: the path is permissionless and one-shot; a searcher watching the sequencer feed can copy `harvest()` in the same/next block and steal the 4,258 ONYX2 call fee. Value at risk ≈ $0.0258 max; worst-case loss = gas spent. Use private RPC + single-EOA plain account; do not submit via public mempool.

## Cross-chain funding and exit

- **ETH → Arbitrum (gas funding):** Relay quote (live, 2026-12-24) 0.0005 ETH → 0.000486171585 ETH, depository `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum, L1 gas 32,433, relayer fee 0.000013828 ETH, total cost ≈ $0.0376; 0.00002 ETH quote also accepted but costs 67.7% ($0.0209) → min accepted 0.00002 ETH. Fallback: canonical Arbitrum rollup bridge L1 Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (withdrawal has ~7-day challenge; deposit minutes).
- **Arbitrum → ETH (repatriation):** Relay 0.00002 ETH quote outputs only 0.000000495 ETH (97.52% fee $0.029982); dust 0.00001679 ETH is below the 0.00002 accepted minimum (Relay returns HTTP 400 at 0.00001 and 0.000005). Canonical 7-day withdrawal gas > value. **Result: realizable value to ETH treasury $0**; holding WETH/USDC on Arbitrum is the only option and still < $0.03.

## Rollback / failure handling

- No contracts or approvals are created; if `harvest()` succeeds but the pair transfer/swap fails, the ONYX2 call fee remains in your Arbitrum EOA (4,258.2279 ONYX2, sellable only for ~$0.0257 WETH at pinned reserves).
- If someone else harvests first, `totalSupply == cap`; preflight aborts and no tx is sent. No funds lost except gas already spent (~$0.0135). Remove/ignore the package; nothing to withdraw.
- Never reuse or print keys; if a key is exposed, move funds immediately.

## Files

- `run.sh` — guarded dry-run/broadcast launcher with preflight checks.
- `submit.sh` — broadcast wrapper requiring `CONFIRM_BROADCAST=YES`.
- `script/Execute.s.sol` — Foundry script with `vm.startBroadcast()`, read env only; dry-run uses local prank simulation for `notContract`.
- `unsigned_txs.json` — unsigned transaction templates (no key/signature).
- `foundry.toml`, vendored `lib/forge-std/` (not listed in verdict.files).
