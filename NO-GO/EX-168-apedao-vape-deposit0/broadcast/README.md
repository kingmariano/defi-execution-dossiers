# EX-168 ApeDAO (vAPE MasterChef MC3) — guarded broadcast package (Fantom Opera, chain id 250)

**Verdict: NO-GO (`no_go`).** The zero-amount `deposit(pid,0)` repeat-claim bug is real and live:
any **existing** staker with positive pending can call `massUpdatePools()` (permissionless, mints
the remaining scheduled rewards) then repeat `deposit(1,0)` 38 times to drain the MasterChef's
entire vAPE balance (**7,216,198,748,802,681,992,337,180,714 wei vAPE**), swap to WFTM
(**6,854,936,062,981,264,982 wei**) and USDC (**3,900,211 raw = 3.900211 USDC**) at pinned block
**124503818**. Net after measured Fantom gas is **$3.89793** — below the $5 threshold — and the path
requires controlling one of the 20 unique existing staker EOAs (42 active positions / 34 with
pending >0 at the pin; all 20 stakers are EOAs with zero contract code). A fresh wallet cannot
manufacture the gate: post-emission deposits accrue 0 pending (fork-verified negative control).
Live ETH↔Fantom cross-chain route was not verified: Across/deBridge/Relay do not support chain 250,
LiFi returned HTTP 429, and Binance FTM markets are `BREAK`. The package is complete for auditability
but is guarded NO-GO.

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.**
Dry-run is default and requires no key (it uses `vm.prank` from the configured staker address).
Live broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` and
`PRIVATE_KEY` from env deriving to the existing staker address.

## Addresses (Fantom Opera chain id 250; verified at block 124503818)

| Role | Address / value |
|---|---|
| Live MasterChef MC3 (27 pools, owner deployer EOA) | `0xe3AddfE4194062bD2C8011a3E51322887236871d` |
| MC3 runtime codehash (5,402 B) | `0xe852b1f2cebe48a7acd59e16bd718f7b8e45a818d2f0c3686f780bbd9b8966c5` |
| vAPE live token (ApeDAO Token, owner=MC3) | `0x6A2d140f66FBf1B910ec45c4cF17F9f21b195a77` |
| Spooky vAPE/WFTM pair (token0 WFTM, token1 vAPE) | `0xf3C758DE02870E7e1bf6A7FF1cCaC7fCb0AdAf33` |
| Spooky WFTM/USDC pair (token0 USDC 6dp, token1 WFTM 18dp) | `0x2b4C76D0dc16BE1C31D4C1DC53bF9B45987Fc75c` |
| Legacy MC2 (same bug, old vAPE no DEX pair) | `0x0E8f5Ff48C01F57b5e2b34266F094f93B4B9Ca88` / old vAPE `0x1FD05Be28f167f07B1b988Ba0307EA7Ee5733111` |
| Legacy MC1 (zero-supply old token) | `0x477A58915730AD197Ac49B5848AA4EB9CEbff229` / `0x31dF9e112a27bB98ab5C5af9f486Cc8Ad26E1191` |
| Default existing staker used in dry-run (pid 1, 100 WFTM stake, pending 192,163,223,711,206,071,700,000,000 wei) | `0x149C4d3976a8901Af1c61F95409E109dCcDE5E27` (EOA, 1.028075 FTM gas) |
| Deployer / owner of MC1/MC2/MC3 | `0x1b176c9eb1fd92c86d6181f08653d62140e025db` (EOA) |

Explorer links:
- MC3: https://ftmscan.com/address/0xe3AddfE4194062bD2C8011a3E51322887236871d
- vAPE: https://ftmscan.com/address/0x6A2d140f66FBf1B910ec45c4cF17F9f21b195a77
- Pairs: https://ftmscan.com/address/0xf3C758DE02870E7e1bf6A7FF1cCaC7fCb0AdAf33 and https://ftmscan.com/address/0x2b4C76D0dc16BE1C31D4C1DC53bF9B45987Fc75c
- Tx template: `https://ftmscan.com/tx/<txhash>`

## Files

| File | Purpose |
|---|---|
| `script/Exploit.s.sol` | Guarded Foundry script: preflight MC3 codehash/staker position/pending; dry-run simulates from staker via `vm.prank`; broadcast signs with `PRIVATE_KEY` from env and requires signer == `STAKER_ADDRESS`. |
| `run.sh` | Guarded launcher; default dry-run; broadcast requires explicit confirm + NO-GO override + key. |
| `submit.sh` | Alias wrapper for `run.sh`. |
| `unsigned_txs.json` | Unsigned calldata templates for massUpdatePools, 38x deposit(1,0), vAPE transfer, two pair swaps; placeholder/dummy addresses only. |
| `foundry.toml` | Foundry config. |
| `lib/forge-std/` | Vendored script library (not listed in `verdict.json.files`). |

## Exact commands

```bash
export RPC_URL=https://fantom.drpc.org      # or your Fantom RPC; no key in files
export STAKER_ADDRESS=0x149C4d3976a8901Af1c61F95409E109dCcDE5E27   # must be an existing staker
export BENEFICIARY=<your USDC recipient on Fantom>
# Dry-run at pinned block 124503818 (no key needed; uses vm.prank from staker):
./run.sh --dry-run 124503818

# Live broadcast (NOT recommended; NO-GO package):
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
export PRIVATE_KEY=...   # read from env only; must derive to STAKER_ADDRESS
./run.sh --broadcast
```

Expected dry-run output (see `evidence/broadcast_dryrun.log`):
```
VAPE_DRAINED 7216198748802681992337180714
WFTM_OUT 6854936062981264982
USDC_OUT 3900211
DRYRUN_DEPOSIT_CALLS 38
DRYRUN_MC3_VAPE_REMAINING 0
DRYRUN_USDC_OUT 3900211
```

## Preflight checks and abort conditions

`run.sh` and `Exploit.s.sol` abort unless:
- RPC chain id == 250; MC3 runtime codehash == `0xe852…66c5`.
- `STAKER_ADDRESS` has zero contract code (EOA), `userInfo(1, staker).amount > 0`,
  `pendingRewards(1, staker) > 0`, and MC3 vAPE balance > 0.
- Broadcast only: derived key address == `STAKER_ADDRESS`; confirm env gates present.
- If the staker is fresh or pending is zero, or MC3 already drained, or pair reserves are empty /
  token order changed, abort. (The script also requires pair token orders as pinned.)

## Attack sequence (must come from an existing staker EOA)

1. `MC3.massUpdatePools()` mints the remaining scheduled vAPE into MC3 (from 1.032B to
   7.216B vAPE at pin).
2. Repeat `MC3.deposit(1, 0)` 38 times from the same existing staker; `deposit` pays
   `pending = user.amount * accvAPEPerShare / 1e12 - rewardDebt` and never updates `rewardDebt`
   when `_amount == 0`, so each call pays the same pending until MC3's vAPE balance is 0.
3. Transfer drained vAPE to Spooky vAPE/WFTM pair (`0xf3C7…`), `swap` WFTM out to the WFTM/USDC
   pair (`0x2b4c…`), then `swap` USDC out to the beneficiary.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Fantom:** No live aggregator route verified. Tested live: Across `suggested-fees` returns
  400 unsupported chain (both directions); deBridge supported-chains excludes 250; Relay chains list
  has 59 chains and excludes 250; LiFi quote returned HTTP 429 rate-limit; Binance `FTMUSDT`,
  `FTMUSDC`, `FTMETH` symbols exist but status is `BREAK` (delisted/halted). Fantom-native bridge /
  own-validator route is **UNVERIFIED**; cannot quote fee/minimum/fill time. If the user already
  controls a staker EOA, that EOA already holds FTM for gas (default `0x149C…` holds **1.028075 FTM**,
  more than the **0.00399699 FTM** gas requirement; no funding needed for gas). Otherwise funding a
  fresh address is blocked/uneconomic without a verified route.
- **Fantom → ETH repatriation:** USDC realized is on Fantom. No verified live bridge route to
  Ethereum was found (same provider failures). If a route existed, fixed bridge cost/minimum likely
  exceeds the ~$3.90 gross; without a verified route, realized value cannot be repatriated to the
  ETH treasury economically. Treat bridge/repatriation as **UNVERIFIED/no-go**.
- **Net after all costs:** gross 3.900211 USDC − Fantom gas 0.00399699 FTM × $0.570678/FTM
  ($0.002281) = **$3.89793 net on Fantom before any bridge**; bridge costs would reduce below $3.90.

## Private mempool / ordering

Fantom Opera is EVM but **no private mempool/MEV relay was found** (no Flashbots Protect / MEV
Blocker / bloXroute route confirmed for chain 250). Transactions propagate via validator gossip and
are publicly visible before inclusion. Mitigation: submit directly to a trusted validator/own RPC
node, keep sequence low-profile, use the staker EOA immediately. The 38 deposit calls are separate
transactions from an EOA and cannot be atomically batched; any one of the other 19 staker EOAs can
drain the same vAPE reward balance first (or copycat after the first deposit). Because the
massUpdatePools is permissionless, front-running/racing risk is HIGH; worst-case loss is gas only
(~$0.0023 for partial sequence).

## Rollback / exit plan

- If `massUpdatePools` succeeds but you do not control a staker key: MC3 now holds 7.216B vAPE
  claimable by any existing staker; you cannot claim it and gas is spent; no principal at risk.
- If a partial deposit sequence is interrupted: remaining vAPE remains in MC3 and any staker can
  continue draining; no rollback exists; stop and do not spend bridge funds.
- If the exploit succeeds: USDC is sent to `BENEFICIARY`; no funds are locked in the script. Exit
  via the USDC pair is already executed atomically per swap in the script.
- This is a NO-GO package: do not broadcast unless you intentionally control an existing staker key
  and accept the <$5 net and cross-chain repatriation/ordering risks.
