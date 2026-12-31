# EX-22 broadcast package — Goose Finance (BSC, chain id 56)

**Verdict:** GO — `executable_within_budget` (guarded package; dry-run is default).
**Pinned state:** BSC block `140736220` (2026-12-22T00:23:33Z). Expected net at pinned state:
**$7.99** (~0.01851 BNB exit before gas/bridge; ~0.00539 ETH repatriated after all costs).

## What this package does

`src/GooseAttack.s.sol:GooseAttackScript` runs preflight checks against live BSC state, then:
1. deploys `GooseAttack` from the sender EOA;
2. calls `GooseAttack.attack(6319664561920243505149706, 16600000000000000)` which:
   - flash-borrows `6,319,664.561924 EGG` from Pancake V1 WBNB/EGG pair (`0.2%` fee),
   - deposits `0.000001 EGG` into VaultChef pid 60 (triggers MasterChef harvest into strategy idle),
   - deposits the remaining `6,319,664.561923 EGG` (shares priced before `_farm()` folds idle rewards),
   - withdraws all once at the inflated `wantLockedTotal`,
   - repays `ceil(A*1000/998) = 6,332,329.220380 EGG` to the pair,
   - swaps the remaining `8,649.760056 EGG` profit to BNB via Pancake V1 router and sends BNB to the owner.

No keys or key-bearing URLs are stored in this package. Script reads `PRIVATE_KEY` and `RPC_URL` from env;
`run.sh` requires `RPC_URL` (or defaults to public BSC RPC for dry-run), checks chain id 56, defaults to dry-run,
and requires both a confirmation env gate and `PRIVATE_KEY` before `--broadcast`.

## Addresses (BSC)

| Role | Address |
|---|---|
| EGG | `0xF952Fc3ca7325Cc27D15885d37117676d25BfdA6` |
| VaultChef (pid 60) | `0x3F648151f5D591718327aA27d2EE25edF1b435D8` |
| StrategyGooseEgg (pool 60) | `0x09806632AAbc99ae43a8644f336F38f9F559B26B` |
| MasterChef V1 (pid 25 WEGG) | `0xe70E9185F5ea7Ba3C5d63705784D8563017f2E57` |
| Pancake V1 WBNB/EGG pair (flash source, 0.2%) | `0xd1B59D11316E87C3a0A069E80F590BA35cD8D8D3` |
| Pancake V1 BUSD/EGG pair (exit alternative) | `0x19e7cbECDD23A16DfA5573dF54d98F7CaAE03019` |
| Pancake V1 router | `0x05fF2B0DB69458A0750badebc4f9e13aDd608C7F` |
| WBNB | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` |

## Environment variables

| Name | Required | Purpose |
|---|---|---|
| `RPC_URL` | dry-run / read | BSC read RPC; default `https://bsc-rpc.publicnode.com` in `run.sh` |
| `PRIVATE_RPC_URL` | recommended for broadcast | Private BSC submission RPC (see below); if unset, `RPC_URL` is used and a warning is printed |
| `PRIVATE_KEY` | broadcast only | Sender private key; read by the Solidity script via `vm.envOr("PRIVATE_KEY", 0)`, never stored in files |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `I_UNDERSTAND_EX-22_BSC` |
| `SENDER` | optional dry-run | Address used for dry-run simulation (`forge --sender`); defaults to `0x...dEaD` |

## Commands

### 1) Dry-run / simulation (default; never broadcasts)

```bash
cd execution-campaign/reports/EX-22-goose-finance-share-accounting/broadcast
RPC_URL=https://bsc-rpc.publicnode.com ./run.sh dry-run
```

Equivalent raw command:

```bash
RPC_URL=https://bsc-rpc.publicnode.com forge script src/GooseAttack.s.sol:GooseAttackScript \
  --rpc-url "$RPC_URL" --sender 0x000000000000000000000000000000000000dEaD -vv
```

Expected output at pinned-state-like live state:
- `chain id 56`, `SIMULATION COMPLETE`, `Estimated total gas used for script: ~2,187,600`, `Estimated amount required: ~0.000109 BNB`, and `Return bnbOut: uint256 ~0.0185-0.0190 BNB`.
- If state drifted, `bnbOut` scales with `pendingEgg`; script preflight aborts before broadcast if `pendingEgg < 60,000 EGG` or if pool/strategy changed.
- Evidence logs: `../evidence/broadcast_dry_run_goose.log` and `../evidence/fork_live_goose.log`.

### 2) Private-mempool broadcast (only after all gates)

Use a private BSC route (chain id 56 verified live 2026-12-22):
- bloXroute BSC Protect RPC: `https://bsc.rpc.blxrbdn.com`
- PancakeSwap MEV Guard (48Club): `https://bscrpc.pancakeswap.finance`
- 48Club privacy RPC: `https://rpc.48.club` / `https://privacy.bsc-rpc.com`

```bash
export RPC_URL=https://bsc-rpc.publicnode.com          # read/preflight
export PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com      # private submission
# Load PRIVATE_KEY from your own secret manager into the environment; do not put it in files or shell history.
export CONFIRM_BROADCAST=I_UNDERSTAND_EX-22_BSC
./run.sh --broadcast
```

Equivalent raw command (script reads `PRIVATE_KEY` via `vm.startBroadcast(pk)`; do not pass `--private-key` in a file):

```bash
RPC_URL="$RPC_URL" forge script src/GooseAttack.s.sol:GooseAttackScript \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
```

Alternative builder relay (no `PRIVATE_RPC_URL`): sign the two transactions locally (`cast mktx`/wallet) and POST the signed raw tx (without `0x` prefix) as `transaction` to `https://puissant-builder.48.club/` method `eth_sendPrivateTransaction`, or use bloXroute Cloud `bsc_private_tx` with your account authorization header. The `run.sh --broadcast` path calls `--rpc-url "$PRIVATE_RPC_URL"` with the private Protect RPC.

**Public-mempool warning:** do not broadcast to a public BSC RPC. A searcher/copycat can either copy the same 3-call attack with higher priority fee, or front-run with a dust `deposit`/`withdraw` that harvests pending EGG into idle and spoils the ordering, costing them only gas.

## Preflight checks / abort conditions

The script reverts **before** `startBroadcast()` if any check fails:
- `RPC_URL` env missing; `block.chainid != 56`;
- VaultChef `poolInfo(60).want != EGG` or `.strat != StrategyGooseEgg`;
- `StrategyGooseEgg.paused() == true` or `owner() != VaultChef`;
- `MasterChef.pendingEgg(25, strategy) < 60,000e18`;
- pair1 EGG reserve `<= 6,319,664.561924 EGG`;
- output `bnbOut < 0.0166 BNB` (router `amountOutMin` also enforces this floor and reverts the attack tx if exit falls below).
`run.sh` additionally aborts on wrong chain id, missing `CONFIRM_BROADCAST`/`PRIVATE_KEY` in broadcast mode; it prints a warning if `PRIVATE_RPC_URL` is unset.

## Expected broadcast result

Two transactions:
1. contract creation of `GooseAttack` (~0.9M gas);
2. `attack(6319664561920243505149706, 16600000000000000)` (~1.05-1.2M gas), emitting `AttackResult(borrowedEgg, repaidEgg, profitEgg, bnbOut, owner)`.

Explorer:
- VaultChef: `https://bscscan.com/address/0x3F648151f5D591718327aA27d2EE25edF1b435D8`
- Strategy: `https://bscscan.com/address/0x09806632AAbc99ae43a8644f336F38f9F559B26B`
- Pair: `https://bscscan.com/address/0xd1B59D11316E87C3a0A069E80F590BA35cD8D8D3`
- Transactions: `https://bscscan.com/tx/<hash>`

## Funding and repatriation (ETH treasury)

- **ETH → BSC gas funding:** bridge `~0.0005 ETH` from Ethereum to BNB on BSC using LI.FI route (live 2026-12-22 ~00:40 UTC): **LayerSwap**, ~22 s, quote `0.0005 ETH -> 0.00166077 BNB`, fixed fee $0.0019 + LayerSwap fee $0.0074 + Ethereum source gas ~$0.0212. Minimum amount supported by quote: 0.0005 ETH. Fallbacks: Relay/deBridge/Stargate via LI.FI, or CEX (Binance) BNB withdrawal (KYC, ~0.0005-0.001 BNB fee, minutes-hours). Gas token acquired in the same bridge.
- **BSC → ETH repatriation:** the attack swaps profit EGG -> WBNB -> native BNB to owner in the same tx. Return `~0.02007 BNB` (profit + recovered funding minus BSC gas) via LI.FI route **Relay**, ~5 s, quote `0.02007 BNB -> ~0.0058878 ETH`, fixed fee ~$0.0221 + relayer gas ~$0.0069 + service fee 0.46% (~$0.0385) + BSC source gas ~$0.0029. Fallback: LayerSwap BNB->ETH (~24 s) or CEX deposit. Net after bridge round-trip, gas and swap: **~$7.99** at pinned state ($8.16 spot exit before costs). Minimum capital from Ethereum treasury: ~0.0005 ETH + ~$0.021 source gas = **$0.765** (consumptive gas/fees ~$0.08; principal returned).
- No wrapped-asset lock: profit auto-swapped to native BNB before bridge; if bridge fails, BNB remains in owner's BSC wallet and can be bridged later or swapped on another route.

## Rollback / exit plan

- If deployment succeeds but `attack` reverts (state drift, minOut, pair reserve, etc.): the deployed `GooseAttack` holds no EGG/BNB beyond any transient state (all operations are atomic inside `attack`; no funds are left in the contract from a reverted call). Loss is BSC gas only (~0.00011 BNB, ~$0.05); the EOA keeps its bridged BNB. Do not reuse the same preflight assumptions; re-run dry-run.
- If `attack` succeeds: owner receives BNB in the same tx. No approvals from owner EOA are needed; EGG approvals are made only by the attack contract and consumed in the same tx. No funds locked.
- If bridge back fails: hold BNB/BUSD on BSC; retry Relay/LayerSwap or use CEX/BUSD route. Worst-case total funds at risk is the small funded wallet (~$0.77 including gas), not the flash principal.
