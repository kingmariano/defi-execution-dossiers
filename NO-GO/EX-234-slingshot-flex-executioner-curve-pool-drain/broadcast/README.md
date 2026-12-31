# EX-234 — Slingshot SlingshotFlex Curve-module executioner sweep (NO-GO dust package)

> **Verdict: NO-GO (`no_go`).** At Arbitrum block `537905263` the SlingshotFlex Executioner
> `0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0` holds **91,328 raw fUSDC (0.091328 fUSDC)**,
> natively drainable in one permissionless call through the registered Curve module.
> **But the only real exit is ~$0.0234** (Uniswap V3 fUSDC/USDC 0.05% pool → 23,399 raw USDC)
> and gas is **~$0.0387** → **net −$0.0153**; Fluid `erc20Out` redemption reverts
> `NotEnoughAvailableUserBalance`. Gross exit ceiling is still ~213× below the $5 floor.
> **Do not broadcast unless you explicitly accept a guaranteed loss.**

## Target at fresh pin

| Role | Address / value |
|---|---|
| Chain | Arbitrum One, chain id `42161` |
| Core (SlingshotFlex) | `0xAA135b6EB5943B6EB9a6C0d2b4d9184454159670` — 7,326 B, keccak `0x05c5599649521bfe7511106c67d257af604005cd21cc491c3ad5a353fc2eff28` |
| Executioner (holds funds) | `0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0` — 4,107 B, keccak `0x72e40ac860f3450cff92f516daf596b11b28eb855a0e99313bfde29361a3102a` |
| Registered Curve module | `0x8571eb9b18201dFA3e48fFc5c37B61b52f63A975` — 2,089 B, keccak `0xe6196cf0bdccb3a5fbe28f8decd352fc2ede57133c3cf638d6391eaab523fcbc`; `registry.isModule == true` |
| ModuleRegistry | `0x493248DBe86CF948EE3842E976e53Ca89caAb158` (`slingshot() == core`) |
| ApprovalHandler | `0x846f737CC05f2fB104c03DcA71E1228351001c42` |
| Drained token | Fluid USDC (`fUSDC`) `0x4CFA50B7Ce747e2D61724fcAc57f24B748FF2b2A` (6 dp, BeaconProxy) |
| Pinned block | `537905263` (`0x200fc86f`), hash `0x1c1b926761f7d6e707cf470a95c60a80559170853824e046d7f6981cda0b68be`, ts `1798593284` = `2026-12-30T01:14:44Z` (Arbitrum `block.number` L1 ref `26739772`) |
| Live Executioner balance | **91,328 raw fUSDC** (`0x164c0`) · 0 ETH/WETH/USDC/USDC.e/DAI |
| Other stored dust (not worth a separate tx) | old Executioner `0x6385…C6FD`: 851 raw fUSDC + 1,555 raw USDC.e (~$0.0023) |
| Explorer | https://arbiscan.io/address/0xAA135b6EB5943B6EB9a6C0d2b4d9184454159670 |

## Files

- `script/EX234Drain.s.sol` — guarded Foundry script; dry-run simulates deploy+attack on a fork with no key; broadcast reads `PRIVATE_KEY` only from env and wraps calls in `vm.startBroadcast(pk)`.
- `test/EX234LiveState.t.sol` — fresh-pin fork proof: 8 PASS tests (state, exploit drain, exit via Uni V3 fee 100/500/3000, Fluid negative control, partial-redeem probes, unregistered-module negative control).
- `run.sh` — chain-id + 3 codehash checks + live balance preflight; dry-run default; broadcast requires explicit env confirmations.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `unsigned_tx.json` — unsigned 2-tx templates (CREATE exploit bytecode, then `attack()` with 1 wei); no key.
- `foundry.toml` — local build config; `lib/forge-std/` is vendored and unlisted.

## Environment variables (names only)

```
RPC_URL                 # required Arbitrum One read RPC (chain id 42161)
RECIPIENT               # required receiving address (also beneficiary in exploit constructor)
PRIVATE_KEY             # broadcast only; read inside Forge script from env; never stored/logged
BROADCAST_RPC_URL       # optional private Arbitrum RPC; defaults to RPC_URL
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND_EX234
ACKNOWLEDGE_NO_GO       # must equal YES_I_ACCEPT_SUB5_NEGATIVE_NET
DRY_RUN                 # set by run.sh (1 dry-run default, 0 broadcast)
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run simulation (default; no key, no broadcast)
RPC_URL="https://arb1.arbitrum.io/rpc" RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Fresh-pin fork proof (use an archive Arbitrum RPC in RPC_URL)
RPC_URL="<archive-arb-rpc>" forge test --fork-url "$RPC_URL" --fork-block-number 537905263 -vv

# Broadcast — NOT RECOMMENDED (NO-GO, guaranteed ~-$0.015 net; requires explicit confirmations)
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX234"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_SUB5_NEGATIVE_NET"
RPC_URL="https://arb1.arbitrum.io/rpc" RECIPIENT="0xYourAddress" ./submit.sh
```

Expected dry-run output: preflight prints `chain=42161 ... exec_fUSDC_raw=91328`, then
`Script ran successfully.` and `DRY-RUN complete; no transaction broadcast.` Fork test logs
`exec FUSDC before: 91328`, `exec FUSDC after: 0`, `attacker FUSDC: 91328`,
`deploy gas: 623265`, `attack gas: 313186`, `usdc out: 23399` at fee 500.

## Preflight / abort conditions

1. `RPC_URL`/`RECIPIENT` missing, chain id != 42161, or any of the 3 codehashes mismatches -> abort.
2. Live Executioner fUSDC balance == 0 -> abort (already swept).
3. Broadcast: missing `PRIVATE_KEY`, missing/wrong `CONFIRM_BROADCAST` or `ACKNOWLEDGE_NO_GO`, or broadcast RPC chain mismatch -> abort.
4. Flashloan not used; no approvals to third parties beyond the exploit's own internal allowance.

## Exit / rollback

- The exploit tx atomically drains the Executioner's full fUSDC balance to `RECIPIENT` or reverts
  leaving state unchanged (loss = gas only, ~$0.031).
- **Do NOT call Fluid `erc20Out`**: fork-proven revert `NotEnoughAvailableUserBalance`
  (Fluid LP aUSDC balance 182 raw = 0.000182 USDC). Sell fUSDC on Uniswap V3 fee-500 pool
  `0x6D6E11ee57b784AB0B0E5738AD142016d0aC083a` (`fUSDC` = token0); exact-output 91,328 raw fUSDC
  yields **23,399 raw USDC ($0.023399)** at pin. Fee-100 pool yields 1,758 raw; fee-3000 yields 13 raw.
- Repatriation to Ethereum: Across Arbitrum→Ethereum quote is live for 0.001 ETH with a
  `minDeposit 0.000323951692323640 ETH` (~$0.497) and 6 s fill; the ~0.0000152 ETH equivalent of
  0.023 USDC is **below the bridge minimum** and fixed bridge/CEX costs exceed the entire gross.
  Canonical Arbitrum withdrawal takes the 7-day challenge period + L1 claim gas. Keep any dust on
  Arbitrum; bridging new ETH from L1 costs ~$0.50 minimum + L1 gas.

## Private mempool / ordering

Arbitrum One uses a centralized FCFS sequencer with **no public pending-transaction mempool**;
there is no documented Flashbots Protect / MEV Blocker endpoint for Arbitrum. Submit via a
private/own Arbitrum RPC or directly to the sequencer (e.g. `https://arb1.arbitrum.io/rpc` or a
private provider endpoint) rather than a shared public RPC if you must execute. The attack is one
atomic tx; a copycat can only react after observing submission/state and can sweep the same dust
first. Worst-case loss is gas only (~$0.031); no token principal is supplied.

## Finality / explorer

- Arbiscan receipt: `https://arbiscan.io/tx/<txhash>`; verify Executioner fUSDC balance returns to 0
  and `RECIPIENT` gains 91,328 raw fUSDC. If not, do not resubmit.
