# EX-304 — CatsApes MasterChef stale-timestamp interest — Kava broadcast package

**Status: NO-GO (category `no_go`).** The accounting exploit is real and fork-proven, but the
only tokens it can drain are **Multichain-bridged** Kava assets (`MultiUSDC`, `MultiDAI`,
`MultiUSDT`) that have been depegged since the July 2023 Multichain collapse. At the fresh pin
(block 24,178,219) the USDC pool holds 95.183183 MultiUSDC whose realizable market value is
~$1.77 gross (max ~$1.41 after the forced flash fee + optimal DAI/USDC pool exit arbitrage,
before any bridge cost), far below the $5 GO threshold. This package is complete so the path
is auditable/reproducible and can be re-checked if the token ever regains a $1 exit (e.g., a
funded redemption / new market). The author did not sign or broadcast anything.

## Contracts / chain

- Chain: Kava EVM, chain id **2222**
- MasterChef: `0x85602B00C9bd973B1Afb66EC140A62480CF812d3` (runtime 9,141 bytes, keccak `0xc9657bd58af8fba5c3419c7f3d663968e67ddfcb68041a781b0281651c94a802`, unchanged at pin 24,178,219 / 24,178,471)
- Pool 2 lpToken / MultiUSDC: `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f` (owner = Multichain router `0x639A647fbe20b6c8ac19E48E2de44ea792c62c5C`; depegged)
- MultiDAI: `0x765277EebeCA2e31912C9946eAe1021199B39C61`; MultiUSDT: `0xB44a9B6905aF7c801311e8F4E76932ee959c663C`; WKAVA: `0xc86c7C0eFbd6A49B35E8714C5f59D99De09A225b`
- Equilibre USDC/axlUSDC flash-swap pair: `0x7a08708E06A118F2B22C9000A990155bdEdC31d1` (holds 16,422.809270 MultiUSDC at pin; `token1 = MultiUSDC`, `swap(uint,uint,address,bytes)` selector `0x022c0d9f`)
- Explorer: https://explorer.kava.io/address/0x85602B00C9bd973B1Afb66EC140A62480CF812d3

## Files

- `run.sh` — guarded runner: default `status`/`simulate` is read-only; `stage 1..3` dry-runs; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL`.
- `submit.sh` — wrapper around `run.sh`.
- `foundry.toml` — standalone Foundry config (no vendored forge-std).
- `src/CatsApesAttacker.sol` — seed + atomic Equilibre flash-swap harvester (`seed()`, `harvest()`, fallback callback).
- `script/Execute.s.sol` — dry-run fork simulation at `FORK_BLOCK` (default pin 24,178,219) and guarded broadcast stages 1 (deploy), 2 (approve+seed), 3 (harvest).
- `unsigned_txs.json` — reference unsigned calldata at pin 24,178,219 (no key/signature).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/simulate/dry-run | Kava archive or node RPC (chain id 2222) |
| `PRIVATE_KEY` | stage dry-run/broadcast | Signer private key; never echoed or stored |
| `ATTACKER` | stages 2/3 | Deployed `CatsApesAttacker` address from stage 1 |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private/direct-validator RPC (chain id 2222) |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must be `YES` |
| `FORK_BLOCK` | simulate only | Optional fork block override (default 24,178,219; use a recent block if RPC prunes old state) |

## Exact commands

```sh
cd execution-campaign/reports/EX-304-catsapes-interest-insolvency/broadcast
export RPC_URL=<KAVA_RPC_ENV_VALUE>
./run.sh status                # read-only preflight
./run.sh simulate              # DRY-RUN fork proof at FORK_BLOCK (no key)
export PRIVATE_KEY=<0x_KEY>    # env only; never write to files
./run.sh stage 1               # DRY-RUN deployment
./run.sh stage 1 --broadcast   # REAL deploy (requires CONFIRM_BROADCAST=YES + PRIVATE_RPC_URL)
export ATTACKER=<DEPLOYED_ATTACKER_ADDRESS>
./run.sh stage 2               # seed deposit(2,1) -- can be broadcast now; then WAIT 31 DAYS
# after block.timestamp >= seedTime + 2678400:
./run.sh stage 3               # atomic flash-swap harvest + withdraw + repay (send privately)
```

### Timing calendar (this execution attempt)

1. **T0 (seed):** `stage 2` calls `approve(MultiUSDC, attacker, 1)` + `attacker.seed()` → `deposit(2,1)`.
   State checked at block **24,178,219** (timestamp `1798597600` = `2026-12-30T02:26:40Z`). If seeded
   at that time, `nextHarvestUntil = 1798597600 + 2678400 = 1801276000` = **`2027-01-30T02:26:40Z`**.
2. **T0 + 31 days (harvest):** `stage 3` atomically flash-borrows `A = 14,621,072,657` units
   (14,621.072657 MultiUSDC), deposits A, calls `deposit(2,0)` in the same block (pays
   `pending = floor(651*(A+1)/100000) = 95,183,183` units), withdraws `A+1`, repays
   `A + 43,863,218` units to the pair, and sweeps remaining ~51.319965 MultiUSDC to owner.

## Expected output

- `simulate` at pin/fork: `masterchef_usdc_before: 95183183`, `attacker_payout_usdc_units: 51319966`,
  `masterchef_usdc_after: 0`, `Script ran successfully`.
- `stage 3` on chain: MasterChef MultiUSDC balance → 0; owner receives ~51.32 MultiUSDC
  (~$0.95 gross at live ~$0.01855/unit; full drain is 95.18 units ≈ $1.77 gross; flash path net
  ≈ $0.95–$1.41 including the optional DAI/USDC pool exit arb; **NO-GO: < $5**).

## Preflight / abort conditions

- `RPC_URL` chain id != 2222, unreachable, or MasterChef runtime hash != `0xc965...a802`.
- MasterChef MultiUSDC balance == 0, or Equilibre pair MultiUSDC balance <= 14,621,072,657.
- `PRIVATE_KEY` unset, `ATTACKER` unset for stages 2/3, `SEED_TIME + 2,678,400 > block.timestamp` (harvest guard in contract).
- `--broadcast` without `CONFIRM_BROADCAST=YES` or `PRIVATE_RPC_URL`; private RPC chain id mismatch.
- Simulation payout below 51,000,000 units or MasterChef balance not drained.
- **Do not broadcast for profit**: realizable value remains far below the $5 threshold while MultiUSDC has no $1 exit.

## Private mempool / ordering

Kava EVM has no canonical Flashbots/MEV-Blocker relay. Submit via a private/direct validator RPC
or own node (`PRIVATE_RPC_URL`, chain id 2222), not a public mempool. The 31-day seed is observable
on-chain, so a copycat could also seed a 1-unit position and race the harvest at maturity; the
harvest tx is atomic (flash borrow → deposit A → harvest → withdraw → repay in one tx), so a
copycat must front-run the whole harvest tx. Mitigation: use a fresh low-profile address, keep the
tx private, and monitor the pair/MasterChef state; worst-case loss is gas + 1 micro-USDC seed
(dust). Value at risk is tiny (<$1).

## Rollback / exit plan

- Stage 1 deploy can be abandoned (contract holds no funds).
- Stage 2 seed locks only 1 micro-MultiUSDC (dust) for 31 days; there is no need to recover it if
  the plan is abandoned. If seeded and abandoned, `harvest()` can be called by owner any time after
  maturity (the pending stays valid; interest is paid when called).
- If stage 3 reverts, the flash swap reverts atomically, so the pair and MasterChef state are
  unchanged; the seed remains in MasterChef and `harvest()` can be retried later (set
  `harvested` only inside the tx; revert undoes it). No funds are left in the attacker contract
  after a successful harvest (swept to owner).

## Explorer links

- MasterChef: https://explorer.kava.io/address/0x85602B00C9bd973B1Afb66EC140A62480CF812d3
- MultiUSDC: https://explorer.kava.io/address/0xfA9343C3897324496A05fC75abeD6bAC29f8A40f
- Equilibre pair: https://explorer.kava.io/address/0x7a08708E06A118F2B22C9000A990155bdEdC31d1
