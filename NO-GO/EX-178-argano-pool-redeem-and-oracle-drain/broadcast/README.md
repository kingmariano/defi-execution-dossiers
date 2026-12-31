# EX-178 — Argano missing-decimals redeem + PairOracle TWAP — Polygon broadcast package

**Status: NO-GO (category `no_go`).** Net realizable value is **$0.96** at pinned state — far below the $5
GO threshold. Default mode is **DRY-RUN**; this package exists so the path is auditable/reproducible and
can be re-checked if pool collateral ever grows. The author did not sign or broadcast anything.

## Contracts / chain

- Chain: Polygon PoS, chain id **137**
- Bug A pool (8,595 B, keccak `0x5d5bab09…ec529`): `0xc477EB0071f9BB9cf17b6364d5d2b9EE4540e8F5` (USDT, 344,749 raw = 0.344749 USDT at pin)
- Bug B USDT pool: `0x941256B916aDD1e0939C955c5c621768F83E5ed0` (334,671 raw USDT)
- Bug B WBTC pool: `0x9341755A2DC178c1278B5cB701e8436187c1A881` (1,037 sats WBTC)
- Treasuries: U `0x9ad9960C788a5345ac37bE638a5593b8e00f8982`, B `0xABF0480DF2E9876C373CD6d6C963E95447BF750C`
- Pairs: U `0x29D2415887cc58b0FFACbD3b08f591DD294883eB`, B `0x35195cDEf9008BaD0090886C4aFde778D1C6532e`
- Tokens: USDT `0xc2132D05D31c914a87C6611C10748AEb04B58e8F`, WBTC `0x1BFD67037B42Cf73acF2047067bd4F2C47D9BfD6`
- Explorer: https://polygonscan.com/address/0xc477EB0071f9BB9cf17b6364d5d2b9EE4540e8F5

## Files

- `run.sh` — guarded runner: default `status`/`simulate` is read-only; `stage N --broadcast` requires
  `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`.
- `submit.sh` — thin wrapper around `run.sh`.
- `foundry.toml` — standalone Foundry config (uses vendored `lib/forge-std`, not listed in verdict).
- `script/Execute.s.sol` — dry-run fork simulation of all three exploits; live broadcast stages 1..10
  via `vm.startBroadcast(pk)` with `PRIVATE_KEY` read from env. Dynamic amounts are recomputed from live
  state each stage.
- `unsigned_txs.json` — reference unsigned calldata at pin 99,629,000 (no key/signature).
- `lib/forge-std/` — vendored dependency (not authored, unlisted).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/simulate/dry-run | Polygon archive RPC (chain id 137). Use env only. |
| `PRIVATE_KEY` | stage dry-run/broadcast | Signer private key; never echoed. |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private route RPC (bloXroute Polygon etc.), chain id 137. |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must be `YES`. |

## Exact commands

```sh
cd execution-campaign/reports/EX-178-argano-pool-redeem-and-oracle-drain/broadcast
export RPC_URL=<POLYGON_ARCHIVE_RPC>
./run.sh status                # read-only preflight
./run.sh simulate              # default DRY-RUN full fork proof (no key)
export PRIVATE_KEY=<0x_KEY>    # env only; never write to files
./run.sh stage 1               # DRY-RUN stage 1 simulation
# REAL broadcast (only after funding signer with >= 0.0002 ETH-equivalent POL + dust USDT/WBTC):
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=<PRIVATE_POLYGON_RPC>
./run.sh stage 1 --broadcast   # approve+mint+redeem Bug A; then stage 2 collect
```

### Stage calendar (all times are live-chain gated)

1. **Stage 1** — Bug A `approve`, `updateOracles`, `mint(1 raw USDT)`, `redeem(516 wei AGOUSD at pin)`.
2. **Stage 2** (next block; `collect_redemption_delay=1`) — `collectRedemption()` → +343,352 raw USDT.
3. **Stage 3** — Bug B USDT: approve, baseline `updateOracles`, seed mint `cSeed≈1003 raw`, transfer seed
   AGOUSD to pair U, `sync()`.
4. **Wait >= 601 s**; **Stage 4** — `updateOracles` (low D≈998,409), main mint `cMain≈1009 raw`,
   transfer 999 raw USDT to pair U, `sync()`.
5. **Wait >= 601 s**; **Stage 5** — `updateOracles` (high D≈998,410,574), `redeem` computed amount.
6. **Stage 6** (next block) — `collectRedemption()` → +332,671 raw USDT; pool U2 left ~1,001 raw.
7. **Stage 7** — Bug B WBTC: approve, baseline `updateOracles`, seed mint 29 sats, transfer seed AGOBTC
   to pair B, `sync()`.
8. **Wait >= 601 s**; **Stage 8** — `updateOracles` low, main mint ~210 sats, transfer 9 sats WBTC to
   pair B, `sync()`.
9. **Wait >= 601 s**; **Stage 9** — `updateOracles` high, `redeem`; **Stage 10** next block —
   `collectRedemption()` → +1,026 sats WBTC; pool B left 2 sats.

## Expected output

- `simulate`: `BugA USDT profit raw 343352`, `BugB USDT profit raw 332671`,
  `BugB WBTC profit sats 1026`, `DRY-RUN OK: fork PIN 99629000`.
- Gross extraction at pin: 676,023 raw USDT profits + 1,026 sats WBTC = **$1.178** at $0.9993 USDT /
  $49,002.82 WBTC. All-in net after 8.25M gas @280 gwei (2.31 POL = $0.1317), Relay funding 0.0002 ETH
  → 4.941 POL (cost $0.3216 incl. gas), QuickSwap consolidation, and LiFi USDT→ETH exit ($0.031 fees) is
  **~$0.958** (see `evidence/calculations.json`). **NO-GO: net < $5 by ~$4.04.**

## Preflight / abort conditions

- Chain id != 137, or `RPC_URL`/`PRIVATE_RPC_URL` unreachable.
- Any pool `migrated()==true`, `mint_paused()`/`redeem_paused()==true`, or pool collateral <= dust
  (U1 <= 1000 raw USDT, U2 <= 1000 raw, B <= 1 sat).
- `PRIVATE_KEY` unset, or `--broadcast` without `CONFIRM_BROADCAST=YES` / `PRIVATE_RPC_URL`.
- Forge simulation reverts or reported profit < guard threshold (Bug A < 343,000 raw; Bug B USDT <
  332,000 raw; WBTC < 1,000 sats).
- Oracle moved by a third party so computed `dRedeem > attacker AGOUSD balance` or expected profit < gas.

## Private mempool / ordering

Polygon PoS has no canonical Flashbots Protect/MEV Blocker relay. Use a private submission route:
**bloXroute Protect Polygon** `https://polygon.rpc.blxrbdn.com` (or another private validator RPC via
`PRIVATE_RPC_URL`). Submission command:
`PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh stage <N> --broadcast`.
Copycat risk: the two 601 s oracle windows are observable; a copycat could call `updateOracles` or
front-run the redeem/collect. Mitigation: same-block `updateOracles` + redeem/stage tx sent privately,
monitor `dollarPrice()` and pair reserves before each stage; total value at risk is ~$0.24 working
capital / $0.32 bridge ticket, so worst-case loss is bounded to gas + bridge fees (~$0.05–$0.35).

## Cross-chain funding / exit (ETH treasury)

- **ETH → Polygon**: Relay live quote 0.0002 ETH → 4.940989866625717386 POL (fees ~$0.031 + $0.009 L1
  gas, ~1–4 s, min $0.31); fallback LiFi/LayerSwap 0.0002 ETH → 5.3679 POL, Across SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, Stargate, or CEX POL withdrawal. Gas token is POL.
- **Token acquisition**: swap ~2.21 POL on Polygon QuickSwap/Uniswap V3 to obtain 3,012 raw USDT +
  248 sats WBTC (live quotes in evidence).
- **Polygon → ETH**: consolidate profits via QuickSwap (WBTC 1,274 sats → 612,666 raw USDT; leftover POL
  → USDT), then LiFi/Relay USDT→ETH (live LiFi quote 1,323,500 raw USDT → 0.000824198 ETH, ~$0.031
  fees + $0.009 source gas, ~4 s); fallback relay WBTC/USDT separately, Across, or CEX. Fixed bridge
  fees (~$0.06 round trip) are ~6% of gross and part of why net is only $0.96.
- **Rollback/exit**: if only one leg lands, USDT/WBTC remain in the signer wallet and can be bridged via
  LiFi/Relay independently; if a Bug B leg fails mid-sequence, the tiny seed AGOUSD/AGOBTC and USDT/WBTC
  dust remain in wallet/pair (~$0.13); no funds are locked in a contract except the ~$0.003 seed.
