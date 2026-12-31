# EX-297 — Verified Credits MasterChef (Kava) — guarded broadcast package

**Verdict: GO (maturity_gated, MEDIUM confidence). Expected net at maturity ≈ $10.47 USD.**
**Never run `--broadcast` until you have read `../REPORT.md` and completed the T0 seed phase exactly 31 days before T31 harvest.**

## What this does

`ExploitManager` at `broadcast/src/ExploitManager.sol` uses the zero-amount warm-up bug in
`MasterChef 0x0a3b0C346cEE826aa0eBEf78c1eBcB9BE07aD2eb` (Kava chain id **2222**):

1. **T0 (`PHASE=seed`)**: deploy `91` EIP-1167 clones (`SeedUser`), each calling
   `MasterChef.deposit(2, 0)`. This sets `nextHarvestUntil = T0 + 2,678,400 s (31 days)` and
   `lastInterestPaidTimestamp = T0` while `user.amount == 0`. No tokens are locked.
2. **Wait >= 31 days** (earliest `readyAt = T0 + 2,678,400 s`).
3. **T31 (`PHASE=harvest`)**: pull `50.000000 USDT` from the owner, swap
   `USDT -> WKAVA -> multiUSDC`, recycle that same `D ≈ 1,608.39 multiUSDC` through all 91
   seeded users (`deposit(2,D)` then `withdraw(2,D)` in the same tx), draining
   `948.670923` of the `948.670924` multiUSDC held by the MasterChef (1 raw unit left), then
   sell all multiUSDC back to WKAVA, reserve 115 WKAVA for the Stargate native KAVA fee,
   swap remaining WKAVA to native USDt, and bridge the USDt to Ethereum (eid 30101) paying
   the Stargate fee from the KAVA reserve. Leftover KAVA is refunded to the owner.

`seed(91)` measured **15,631,549 gas** and `harvestAndBridge(50e6,...)` measured **14,319,690 gas**
on a Kava fork (both < Kava block gas limit 20,000,000). The fork run drained the MasterChef to
1 raw micro-unit and bridged **60.829100 USDT** (≈ 50 principal + 10.83 gross profit before
outbound pool fee/inbound costs).

## Addresses (Kava EVM, chain id 2222)

| Contract | Address |
|---|---|
| MasterChef (target) | `0x0a3b0C346cEE826aa0eBEf78c1eBcB9BE07aD2eb` |
| multiUSDC (AnyswapV6ERC20, 6 dec) | `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f` |
| WKAVA (18 dec) | `0xc86c7C0eFbd6A49B35E8714C5f59D99De09A225b` |
| native USDt (6 dec) | `0x919C1c267BC06a7039e03fcc2eF738525769109c` |
| Kinetix V3 USDt/WKAVA 0.05% | `0x91098391cD135A95f775752F8cBf59286729a948` |
| Equilibre USDt/WKAVA pair | `0xBe87F2e81aa16238445651fAbf62Ae097498C200` |
| WKAVA/multiUSDC Surfswap 0.5% | `0x6bBEbe57397D530fb95C69bd58Ac0932d9bD39eB` |
| WKAVA/multiUSDC Equilibre 0.4% | `0x5C27a0D0e6d045b5113D728081268642060f7499` |
| WKAVA/multiUSDC Elk 0.3% | `0x3E22f5b51f9b8a62084eA2D407EA9Ca1E45d0F7f` |
| Stargate V2 Kava USDT pool | `0x41A5b0470D96656Fb3e8f68A218b39AdBca3420b` |
| Stargate V2 Ethereum USDT pool | `0x933597a323Eb81cAe705C5bC29985172fd5A3973` |

Explorer links: `https://kavascan.com/address/0x0a3b0C346cEE826aa0eBEf78c1eBcB9BE07aD2eb`
and `https://kavascan.com/address/<your manager address>`.

## Env vars (names only; never commit values)

- `RPC_URL` — Kava EVM RPC endpoint (e.g. your own node or a public Kava EVM RPC)
- `PRIVATE_KEY` — owner/caller private key (never printed; used via `vm.envUint` inside `Run.s.sol`)
- `PHASE` — `deploy`, `seed`, or `harvest`
- `MANAGER` — deployed `ExploitManager` address (required for `seed` and `harvest`)
- `SEED_COUNT` — optional, default `91`
- `USDT_AMOUNT` — optional harvest pull amount, default `50000000` (50 USDT, 6 dec)
- `ETH_RECIPIENT` — Ethereum address receiving bridged USDT (required for `harvest`)
- `DST_EID` — optional LayerZero endpoint id, default `30101` (Ethereum)
- `CONFIRM_BROADCAST=YES` — required only for an actual broadcast
- `ACKNOWLEDGE_NO_GO` not used here

## Commands (copy-paste; keys stay in the environment)

### 1) Dry-run (default; sends nothing)

```bash
cd broadcast
export RPC_URL="https://<kava-rpc-host>"      # keep out of files
export PRIVATE_KEY="<owner-key>"              # never echo
export PHASE=deploy
./run.sh                                      # forge script without --broadcast

# after reviewing the deploy simulation, broadcast only with explicit confirmation:
export CONFIRM_BROADCAST=YES
./run.sh --broadcast                           # or ./submit.sh --broadcast
# save the printed ExploitManager address as MANAGER
```

### 2) T0 seed (run at 2026-12-30T04:00:00Z or your chosen T0)

```bash
export MANAGER="0x<deployed-manager>"
export PHASE=seed
export SEED_COUNT=91
./run.sh                                      # dry-run first
export CONFIRM_BROADCAST=YES
./run.sh --broadcast                          # tx gas ~15.63M, cost ~0.0157 KAVA
```

Record the block timestamp from the `Seeded`/`readyAt()` result. Earliest harvest:
`readyAt = seed_timestamp + 2678400 s` (for T0 = 2026-12-30T04:00:00Z → **2027-01-30T04:00:00Z**).

### 3) T31 harvest + exit + bridge (only at block.timestamp >= readyAt)

Before sending: fund the owner address with **50.000000 USDT on Kava** routed via Stargate
V2 Ethereum pool `0x933597a323Eb81cAe705C5bC29985172fd5A3973` → Kava pool
`0x41A5b0470D96656Fb3e8f68A218b39AdBca3420b` (eid 30177; pool fee 0.06%, native fee ~0.000164 ETH),
and keep ~1 KAVA for gas (Kava gas price 1 gwei; seed + harvest gas ≈ 0.033 KAVA).

```bash
export MANAGER="0x<deployed-manager>"
export PHASE=harvest
export USDT_AMOUNT=50000000                   # 50.000000 USDT
export ETH_RECIPIENT="0x<ethereum-treasury-address>"
export DST_EID=30101
./run.sh                                      # dry-run first (reverts "wait 31d" if early)
export CONFIRM_BROADCAST=YES
./run.sh --broadcast                          # gas ~14.32M; bridges all USDT to Ethereum
```

Expected dry-run/result numbers at current state:
- `lastD = 1608387550` units (`1608.387550 multiUSDC`)
- `lastMBal = 2557058473` units = `D + 948.670923` reward (MasterChef left with 1 raw unit)
- `lastBridgeAmount = 60829100` units = **60.829100 USDT** sent into Stargate
- `lastStargateFee ≈ 111.8–112.9 KAVA` (dynamic; 115 KAVA reserve used; leftover ~2–3 KAVA is refunded as native KAVA to the owner and is NOT counted in the USD net)
- Ethereum recipient receives ≈ **60.792602 USDT** (0.06% pool fee)
- Expected all-in net: **≈ $10.47** (gross on Kava +$10.8291; inbound bridge/native/ETH gas ≈ $0.325; outbound pool fee $0.0365).

## Preflight / abort conditions (checked before broadcast; add extra off-chain checks)

- `PHASE=harvest` requires `block.timestamp >= readyAt` (on-chain `require(readyAt != 0 && block.timestamp >= readyAt)`).
- `MasterChef` must still have ≈ 948.670924 multiUSDC in pool 2 (`balanceOf(0x0a3b...)`); if another
  depositor/owner drained it, **abort** — `harvestAndBridge` will likely revert or return less; do not broadcast if
  preview `lastBridgeAmount < 50000000` (principal at risk).
- MasterChef owner `0x2458...` must not have changed `interestRate`/`harvestInterval`; verify
  `poolInfo(2)` still has `harvestInterval=2678400, interestRate=8, depositFeeBP=0` and `tokenPerBlock=0`.
- Confirm `readyAt` (from `manager.readyAt()`), `manager` codehash/address, and current Stargate quote fee < 115 KAVA.
- Kinetix V3 pool `liquidity() > 0` and pool reserves as expected; WKAVA/multiUSDC pools non-empty.
- If Stargate route is paused/changed or quoted fee > 115 KAVA, abort and use the fallback (Axelar/Squid or exit to WKAVA/native USDt and bridge via another route).
- Do not broadcast if `usdc_balance` of MasterChef (pool 2) is 0 or < amount needed for expected net > $5.

## Private mempool / ordering / rollback

- Kava EVM has **no identified private mempool/MEV relay** (Cosmos/Tendermint public mempool). Mitigation:
  single atomic `harvestAndBridge` tx for all 91 seeds, access-controlled `SeedUser` contracts (only owner
  manager can call), direct/own Kava RPC, submit at first block with `timestamp >= readyAt`.
- T0 `seed` txs are visible on-chain; a copycat could also seed at T0 but cannot use your seeded users.
  Competition at T31 is first-come for the shared MasterChef balance. Re-check pool 2 balance immediately
  before T31 and keep a pre-signed private submission path.
- Rollback/exit: if the harvest tx reverts, state is atomic (no loss besides Kava gas). If it succeeds,
  USDT is bridged; if the Stargate destination delivery is delayed/fails, recover via LayerZero scan /
  Stargate support or exit remaining WKAVA/USDT on Kava directly (manager refunds leftover KAVA).
- Worst-case loss: ~$0.30–$3.5 inbound bridge + gas + D roundtrip if aborting; do not leave more than the
  50 USDT capital + ~$1 gas on Kava during the 31-day wait.
