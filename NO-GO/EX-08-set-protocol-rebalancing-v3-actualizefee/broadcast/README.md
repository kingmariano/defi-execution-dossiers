# EX-08 — Set Protocol INTBTC `actualizeFee()` ceil-bump (Ethereum) guarded broadcast package

**Verdict: NO-GO (category `no_go`)** — the bug is real, fork-proven, and atomic, but it is **capital-gated
far beyond the $500 wallet budget**, cUSDC cannot be acquired economically (mint guardian-paused; DEX
inventory only ~22,988 cUSDC ≈ $582), and the `$500` attempt loses ~**$0.333** all-in. The package is
complete and guarded for audit/reproduction; default mode is dry-run only. **Do not broadcast.**

## What this does

Single atomic Ethereum mainnet transaction (`Attack.attack`) against Set Protocol V1 INTBTC:

1. `actualizeFee()` (permissionless, Default state) resets the streaming fee timestamp and computes
   `unitShares = ceil(B * N / S) = 181,763` at pinned block 26682328.
2. Attacker issues baseSet with cUSDC capital; issues rSet `Q = k*N` at `u1`; donates `D = floor(r/N)+1`
   baseSet wei to the rSet Vault backing.
3. Second same-block `actualizeFee()` has zero fee (`feePercent=0`) but `divCeil` bumps `unitShares`
   to `u1+1 = 181,764`.
4. Redeem rSet at `u2`, withdraw/redeem baseSet, withdraw cUSDC; profit = `k - D` baseSet wei converted
   to cUSDC. `Attack` reverts atomically on any mismatch/loss (`k<=D`, no bump, profit below
   `MIN_PROFIT_WEI`, or `endCusdc <= startCusdc`).

**Live economic cap:** with 12.4M cUSDC (~$314,009) the fork yields +66.4716216 cUSDC = **$1.6833 gross**;
gas 2,378,628 @ 89,289,809 wei (0.08929 gwei) = **$0.3158**; net **+$1.3675**. A `$500` attempt loses
1 baseSet unit (2.21572072 cUSDC = $0.0561) plus gas ~$0.2767 = **-$0.3328**. Minimum capital to break
even is **$1,436.04**; minimum to net positive after gas is **$62,627.70**; to net >$5 is **$970,304**
(requires cUSDC holder capital, not acquisition; max observable single holder 30.4M cUSDC yields only
$4.21 gross / $3.89 net). The dossier's $313,924 "capital" was `vm.prank`-sourced from EOA
`0xAa2c…` in the PoC, not attacker-owned capital.

## Addresses (Ethereum mainnet, chain id 1)

| Role | Address |
|---|---|
| INTBTC `RebalancingSetTokenV3` | `0xb32c960c46f28059C2B5F1C3eCC2b9DD77aB0aA0` (codehash `0xd18acd88…2699`) |
| INTBTC baseSet | `0x8eC8CC152af1E680D5ee6D475AA6fcC866191984` |
| V1 Core | `0xf55186CC537E7067EA616F2aaE007b4427a120C8` |
| V1 Vault | `0x5B67871C3a857dE81A1ca0f9F7945e5670D986Dc` |
| TransferProxy | `0x882d80D3a191859d64477eb78Cca46599307ec1C` |
| cUSDC (8 decimals) | `0x39AA39c021dfbaE8faC545936693aC917d5E7563` (mint guardian-paused) |
| Fee calculator | `0x5b9E7b611272E75220DE588c097A9C1BF4c4af82` |
| Fee recipient | `0xF532A30A48bC18b4074C6930F335e5dB107CE555` |
| Compound Comptroller | `0x3d9819210A31b4961b30EF54bE2aeD79B9c9Cd3B` |

Explorer: https://etherscan.io/address/0xb32c960c46f28059C2B5F1C3eCC2b9DD77aB0aA0

## Environment variables (names only — never put values in files)

| Name | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Ethereum mainnet RPC (chain id 1) used for preflight/fork simulation |
| `PRIVATE_KEY` | yes | Broadcaster private key (env only; scripts never echo it) |
| `CUSDC_AMOUNT` | yes | Raw cUSDC units (8 decimals) to deploy; e.g. 1,974,465,191,266 ≈ $500 |
| `MIN_PROFIT_WEI` | no (default `1000000000000`) | Minimum baseSet wei profit required by `Attack` (1 baseSet unit = 1e12 wei ≈ $0.0561) |
| `CONFIRM_BROADCAST` | broadcast only | Must be exactly `YES` with `--broadcast` |
| `PRIVATE_RPC_URL` | broadcast optional | Private submission endpoint; default `REDACTED` (Flashbots Protect). Alternatives: `https://rpc.mevblocker.io`, bloXroute private RPC |

## Preflight + dry-run (default; no transactions)

```bash
cd broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"   # or archive env name
# export PRIVATE_KEY=...   # env only; never on command line or in files
export CUSDC_AMOUNT=1974465191266   # example $500; preflight will warn/abort if sender lacks cUSDC
CUSDC_AMOUNT=1974465191266 ./run.sh
```

Preflight reads at pinned block 26682328 / latest: `entryFee=0`, `rebalanceState=0`, `unitShares=193658`
(until first actualize), `totalSupply=121039980428806178590`, `B=234402735008971360`, cUSDC `mintPaused=true`,
sender cUSDC balance. If sender has no cUSDC the script aborts (expected for the $500 wallet).

Expected live fork numbers only if you actually hold cUSDC (e.g. the 12.4M test holder, not your wallet):
`uBeforeFirst=193658 → uAfterFirst=181763 → uAfterSecond=181764`, `D=140806448643`,
`profitCusdcRaw=6647162160` for 12.4M cUSDC; `$500` amount reverts (`k<=D`) by design.

## Broadcast (guarded; NO-GO — not recommended)

Requires `--broadcast` AND `CONFIRM_BROADCAST=YES`; chain id must be 1.

```bash
cd broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"
export PRIVATE_KEY=...                         # env only
export CUSDC_AMOUNT=...                        # raw cUSDC (8 decimals)
export PRIVATE_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
CONFIRM_BROADCAST=YES ./run.sh --broadcast
# equivalent: CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

Forge broadcasts: (1) deploy `Attack`, (2) `cUSDC.approve(Attack, CUSDC_AMOUNT)`, (3) atomic
`Attack.attack(CUSDC_AMOUNT, MIN_PROFIT_WEI)`. The deploy/approve are harmless; the **attack tx is atomic**
and must be sent privately. The script signs via `vm.startBroadcast(PRIVATE_KEY)` inside the script; no keys
are passed on the command line or stored in files.

## Private mempool / front-running (mandatory on Ethereum mainnet)

Do **not** submit the attack to a public mempool. On Ethereum mainnet a searcher who sees the donation /
second `actualizeFee` sequence in the pending tx can front-run `actualizeFee()` or copy the bundle and take
the residual/ceil bump. Use:
- **Flashbots Protect**: `PRIVATE_RPC_URL=REDACTED` (default in `run.sh`/`submit.sh`)
- **MEV Blocker**: `PRIVATE_RPC_URL=https://rpc.mevblocker.io`
- **bloXroute / Merkle / Titan** private RPC/bundle endpoints (user-supplied).
`Attack.attack` is one atomic transaction, so once included the sequence cannot be partially sandwiched;
privacy prevents copy/front-run of the first `actualizeFee`/state change.

## Abort conditions (script enforces)

- `RPC_URL` chain id ≠ 1.
- `entryFee() != 0`, `rebalanceState() != 0`, `B == 0`, `CUSDC_AMOUNT == 0`.
- Sender cUSDC balance < `CUSDC_AMOUNT`.
- `Attack.attack`: `k <= D` (loss at $500 scale), `sharesAfterSecond != sharesBeforeSecond + 1`,
  `sharesAfterSecond != sharesAfterFirst + 1`, `totalBase < qtyBase + minProfitWei`,
  `endCusdc <= startCusdc`, or `redeemQty < qtyBase` — all revert atomically, leaving capital untouched
  except gas.
- Missing `CONFIRM_BROADCAST=YES` or `--broadcast`.

## Reproduce the live fork proof (no keys, no broadcast)

```bash
cd broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"   # archive block 26682328 env may need BLOCKPI_RPC_URL
forge test --match-path test/ForkProof.t.sol -vv
```

This forks Ethereum block 26682328 and runs 3 tests: `test_exploit_large` (12.4M cUSDC holder capital
test-only, PASS), `test_control_noDonation_noProfit` (same contracts without donation/second actualize,
start=end=1,240,000,000,000,000, PASS), and `test_500usd_attempt_reverts` (reverts as loss, PASS).
It does not touch mainnet.

## Files

- `run.sh` — guarded Foundry-script runner (preflight, default dry-run, chain-id check, confirmation gate,
  private RPC broadcast).
- `submit.sh` — guarded wrapper using Flashbots Protect/MEV Blocker for broadcast (same gates).
- `script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(pk)`; deploy Attack, approve, attack.
- `src/Attack.sol` — atomic exploit contract with profit/bump guards and cUSDC/baseSet return to sender.
- `test/ForkProof.t.sol` — standalone fork proof + no-donation control + $500 loss/revert control.
- `unsigned_txs.json` — unsigned calldata templates for actualizeFee/approve/attack (no keys).
- `foundry.toml` — solc 0.8.24 config; no vendored libs required.
