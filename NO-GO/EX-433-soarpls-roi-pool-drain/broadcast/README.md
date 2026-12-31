# EX-433 — SoarPLS ROI pool drain — execution package (NO-GO)

**Verdict: NO-GO / no_go.** Hard ceiling on extractable value is the contract's own
**35,195.57851171875 PLS ≈ $0.1678** (live DefiLlama WPLS $4.7677e-6); the optimal drain
grosses **31,707.597 PLS ≈ $0.1512**, net after conservative gas ≈ **$0.116**. It is ~43× below
the $5 floor and requires 201 days with owner-rug risk. **Do not execute.** This package keeps
the path auditable and reproducible; no broadcast is performed by `--dry-run`.

## Files
- `SoarPlsDrain.s.sol` — self-contained Foundry script (no forge-std dependency, no key literals).
  - `STAGE=preview` (default): read-only preflight; logs chain block, contract balance, optimal
    deposit `X* = balance/2.898`, projected gross/fees, live params/plans (no key read).
  - `STAGE=seed`: broadcast `invest(address(0),0)` (zero-value deposit; account A referrer seed).
  - `STAGE=invest`: broadcast `invest(REFERRER,2)` payable `INVEST_WEI` (default `X*`).
  - `STAGE=withdraw`: broadcast `withdraw()` (one call per run; repeat every ≥5 days; recommended
    every 7 days because `CUTOFF_STEP=604800`; final at day 201, after `finish=200d` and 5-day cooldown).
  - Non-preview stages require env `CONFIRM_BROADCAST=YES` inside the script as well as `PRIVATE_KEY`.
- `run.sh` — guarded runner; `--dry-run` default; `--broadcast` requires `CONFIRM_BROADCAST=YES`,
  `PRIVATE_KEY`, `STAGE`, `RPC_URL`.
- `submit.sh` — explicit broadcast wrapper with the same guards.
- `unsigned_txs.json` — unsigned calldata/value templates for seed/invest/withdraw (chain id 369).
- `foundry.toml` — solc 0.8.20, optimizer 200.

## Addresses (PulseChain, chain id 369, pin block 28,443,022, 2026-12-31T00:12:35Z)
| Role | Address |
|---|---|
| Target SoarPLS (unverified, 9,726 bytes, codehash `0xb378d31d...6707`) | `0xb29201EBB420b28Bb43052Ad58C23F43d6899F51` |
| Owner (slot16, `getAll()` rug key, nonce 8) | `0x1Ea19EEF3d343BdD41295Fa51cEde4afDEA91769` |
| Fee receiver (slot17) | `0x9Db7e2BFe12AB0aa5F967dc32c5e8896e7Dc7739` |
| Dead byte-identical clone (0 balance) | `0x9A5bdEc6230796Ef6757A68e8753A2a28fCd1E0e` |
| WPLS (18dp) | `0xA1077a294dDE1B09bB078844df40758a5D0f9a27` |
| PulseX V2 USDC/WPLS pair (deep exit) | `0x6753560538ECa67617A9Ce605178F788bE7E524E` |
| PulseChain bridge token mediator (home) | `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef` |
| PulseChain bridge PLS mediator (home) | `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996` |

## Exact commands (Run from this `broadcast/` directory)
```bash
export RPC_URL=<PulseChain HTTP RPC>   # value only in your shell; never store key-bearing URLs

# 1) Default read-only preflight (no key, no broadcast):
./run.sh --dry-run

# 2) NOT RECOMMENDED (NO-GO) — only after accepting 201-day lock and $0.12 net:
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY_A} STAGE=seed ./submit.sh
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY_B} REFERRER=<A_address> STAGE=invest ./submit.sh
# and every 7 days (28 cycles), then final at day 201 (B key):
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY_B} STAGE=withdraw ./submit.sh
```

Env var names only: `RPC_URL`, `PRIVATE_RPC_URL` (optional), `PRIVATE_KEY`, `STAGE`,
`CONFIRM_BROADCAST`, `INVEST_WEI`, `REFERRER`.

## Expected dry-run output (see `../evidence/broadcast_dryrun.log`, block 28,443,122)
```
contract_balance_wei: 35195578511718750000000
optimal_deposit_X_wei: 12144782095141045548654
projected_gross_profit_wei: 31707597093994241718425
projected_fees_wei: 3400538986639492753623
PROJECT_FEE: 1000 / INVEST_FEE: 1800 / REFERRAL_PERCENT: 200 / SUSTAINABILITY_TAX: 1000
CUTOFF_STEP: 604800 / WITHDRAW_COOLDOWN: 432000
plan2_days: 200 / plan2_bps_per_day: 200 / plan2_active: 1
```

## Preflight / abort conditions
- Abort if `contract_balance_wei` changed materially from `35195578511718750000000` (owner may have
  called `getAll()`), if `codehash != 0xb378d31d2748363354acaf9c6bd66486e89a2080d22c99749ddf35a14fb06707`,
  or if any plan param/tax changes.
- Abort if `INVEST_WEI` exceeds the current optimal `balance*10000/28980` (larger deposits lose 28% fee
  per PLS and reduce profit).
- Abort if owner nonce changes from 8 before/while running (owner rug risk via `getAll()`).

## Private mempool / ordering
PulseChain has no Flashbots Protect/MEV Blocker/private relay. Submit via a trusted PulseChain RPC or
your own node; the action is not profitably copyable (max $0.15, 201-day lock) and owner can rug at any
time. Mitigation: single atomic transactions, tight slippage none, low value, abort on owner nonce change.

## Rollback / exit plan
There is no rollback: deposits are locked until `WITHDRAW_COOLDOWN=5d` and accrue only through plan
finish at 200 days. If the owner calls `getAll()` or changes params, the deposit and expected profit
are lost (worst-case loss = entire 12,144.78 PLS deposit + gas ≈ $0.09, plus any bridge/funding cost).
Explorer: `https://scan.pulsechain.com/address/0xb29201EBB420b28Bb43052Ad58C23F43d6899F51`.
