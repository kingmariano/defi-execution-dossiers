# EX-264 — LI.FI LiFiDiamond residual-balance sweep — Nibiru (chainId 6900)

**NO-GO / no_go.** This package is complete so the path is auditable and reproducible, but the
verified all-in net at the pinned state is **~$0.054** (below the $5 GO floor). Do not broadcast
expecting profit. Broadcasting is never required and is guarded behind an explicit env flag.

## Files

| File | Purpose |
|---|---|
| `src/SweepNibiru.s.sol` | Standalone Foundry script with `vm.startBroadcast(pk)` (key read from env), `swapTokensMultipleV3ERC20ToNative` sweep of the Nibiru Diamond. |
| `src/SweepERC20.s.sol` | Optional generic ERC20 dust sweep (`swapTokensMultipleV3ERC20ToERC20`, `requiresDeposit=false`) for the other chains/dust. |
| `tx_nibiru.json` | Unsigned raw transaction template (calldata to Nibiru Diamond; receiver placeholder is `0x1111…` — regenerate). |
| `encode_tx.py` | Regenerates calldata for a chosen receiver: `python3 encode_tx.py <YOUR_EOA>`. |
| `run.sh` | Dry-run by default (`forge script ...` without `--broadcast`). Requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` for broadcast. |
| `submit.sh` | Refuses unless `CONFIRM_BROADCAST=YES`; never prints keys; calls `run.sh`. |
| `foundry.toml` | No vendored libs; artifacts/cache redirected to `/tmp`. |

## Addresses and live state (Nibiru, chainId 6900)

- LiFiDiamond: `0x926c22Dc753E543Cf9CaB75CeEB46ecf865d006a` (code size 5,176 B; owner
  `0x923727995deeacedad4f4701e47cfc9641b8c93f`; native balance at pin **100,000,003,000,000,000,000 wei = 100.000003 NIBI**).
- FeeForwarder whitelisted target: `0xC8023EBcD005A572F0Ac3abB4bE7B86Ae5eF209F` (code size 4,390 B),
  selector `0x0e8ae67f` present in `getAllContractSelectorPairs()` at pin.
- Pinned fresh state: Nibiru block **53863438** (hash `0xde1ba9b7a1f9…`, ts `2026-12-30T02:14:04Z`)
  in `../evidence/live_state.json`; fork test at block **53871244** (`../evidence/nibiru_fork_test.log`);
  raw RPC request/response at block **53876467** in `../evidence/nibiru_raw_rpc.json`.
- Dossier pin was `53593626`; state is unchanged: the same 100.000003 NIBI remains in the Diamond.

## Exact commands (copy-pasteable; env names only)

Dry-run / simulation (default; no private key needed — script uses a dummy key for simulation):

```bash
cd execution-campaign/reports/EX-264-li.fi-dex-aggregator-diamond-balance-sweep/broadcast
export RPC_URL="https://evm-rpc.nibiru.fi"   # public endpoint; use your own RPC if desired
./run.sh
```

Expected simulation output: `fork_block` 53871244 (or current latest), `diamond_balance_before`
`100000003000000000000`, `diamond_balance_after` 0, `attacker_gain_wei` `100000003000000000000`;
gas ~73,066–77,188 at zero Nibiru base fee. The dry-run log is in
`../evidence/broadcast_dryrun_sim.log` and `../evidence/nibiru_fork_test.log`.

Guarded broadcast (only if you have separately decided to do it; NO-GO economically):

```bash
export RPC_URL="https://evm-rpc.nibiru.fi"
export PRIVATE_KEY="<your key>"           # read from env; never put it in a file
export CONFIRM_BROADCAST=YES
./submit.sh
```

`submit.sh` aborts unless `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`/`RPC_URL` are set. The script
prints no key material. Optional ERC20 dust path (same guards):

```bash
CHAIN=erc20 RPC_URL="<chain rpc>" TARGET_TAG="<tag>" \
TARGET_DIAMOND="<diamond>" TARGET_TOKEN="<token>" TARGET_FEE_FORWARDER="<feeForwarder>" ./run.sh
```

## Preflight / abort conditions

The script aborts if: chain id ≠ 6900, Diamond code size ≠ 5,176 B, FeeForwarder code size ≠ 4,390 B,
Diamond native balance == 0, or the post-call Diamond balance did not decrease. Before broadcasting,
re-read: (1) Diamond balance == 100000003000000000000 wei, (2) FeeForwarder + selector `0x0e8ae67f`
still whitelisted, (3) diamond owner unchanged or no pause mechanism added. If any differs, abort.

## Explorer links

- Diamond: `https://routescan.io/address/0x926c22Dc753E543Cf9CaB75CeEB46ecf865d006a`
- Funding tx (initial 100 NIBI): `0xf5d9e617580b020a3e4ab8825756f538ba62eaeabe9b1038714c517f82490ceb`
- Explorer tx view: `https://routescan.io/tx/<txhash>`

## Private mempool / ordering

Nibiru has **no public Flashbots/MEV Blocker/builder private mempool endpoint**. The call is a
single atomic transaction to the Diamond and requires no capital/approval; a front-runner could only
copy the same sweep and receive the same ~$0.05 dust. If your RPC provider offers private/priority
submission, use it; otherwise submit through your Nibiru RPC. No special private submission command
exists for Nibiru.

## Rollback / exit plan

There is no rollback: the sweep moves the Diamond's balance to the receiver in one call. If the tx
reverts, the Diamond balance is unchanged (only gas is lost; gas price is zero at the pinned state).
If it succeeds, the receiver holds NIBI; no verified economical exit exists for $0.035 NIBI — do not
bridge or swap below the minimum fee. This is why the verdict is NO-GO.
