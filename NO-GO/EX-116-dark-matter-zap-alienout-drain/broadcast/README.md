# EX-116 — Dark Matter Zap `alienOut` drain — Fantom Opera (chain id 250)

## What this package does

Single atomic deployment transaction of `ZapDrainer`. Its constructor:
1. deploys two fake LP contracts and one malicious router,
2. calls `Zap.alienOut(fakeLP, 0, maliciousRouter, tx.origin/msg.sender)` twice (once with token0 = DMD, once with token0 = WETH),
3. drains native FTM from Zap via the fake router's `removeLiquidityETH` return value + `TransferHelper.safeTransferETH`, and drains DMD/WETH via the max allowance granted by `alienOut` + `router.pull`,
4. sends all drained assets directly to the deployer EOA (the transaction sender).

No role, signature, stake, oracle, or victim action is required.

## Pinned live state (checked 2026-12-24T19:52:12Z at Fantom block 124503754, hash `0x000574da000009d63ea9fbbf4a51a3b5820407e9a1c9d07dfbc661dc2bc4d32b`)

- Zap: `0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3` (owner `0x1173581baCC46453A2E83550C03FA8B996644b1C`; codehash `0x718e9230588d04e2b489db8d66a7bab979c1e445dd637f319bd9755a93832d44`; 18,125 bytes)
- Native FTM in Zap: `1,997,357,594,596,050,927` wei
- DMD (`0x90E892FED501ae00596448aECF998C88816e5C0F`) in Zap: `2,107,452,540,187,603,953,749` wei
- WETH (`0x74b23882a30290451A17c44f4F05243b6b58C76d`) in Zap: `32,869,737,984,977` wei
- Gas price at pin: `1.025000616 gwei`; dry-run deployment estimate: `1,282,828` gas (`~0.001315 FTM`)
- Realizable exit at live SpookySwap quotes: ~`2.598526 FTM` equivalent = `~$0.0478` (base FTM `$0.01841`), far below `$5`.

## Files

- `src/ZapDrainer.s.sol` — `ZapDrainer` (atomic drain in constructor) + `DarkMatterZapDrainScript` (`forge script` entrypoint, reads `PRIVATE_KEY` from env only).
- `test/ZapDrainerFork.t.sol` — fork test verifying all three balances are drained at the pinned block.
- `unsigned_tx.json` — unsigned raw deployment transaction fields (`from`/nonce placeholders, exact creation `data`, value `0`, gasLimit from dry-run).
- `run.sh` — preflight + dry-run simulation (no `--broadcast`).
- `submit.sh` — requires `CONFIRM_BROADCAST=YES`, re-runs preflight and simulation, then broadcasts only the single atomic deployment tx.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version `paris` (no PUSH0 requirement on Fantom).

## Required env vars (names only — never commit values)

- `RPC_URL` — Fantom Opera chain 250 RPC (no API key in files/URLs; use env names only).
- `PRIVATE_KEY` — funded Fantom deployer key, read from env by `run.sh`/`submit.sh` and `DarkMatterZapDrainScript`.
- `CONFIRM_BROADCAST` — must be exactly `YES` for `submit.sh`.
- Optional `FORK_BLOCK` — block number for reproducible dry-run; use `124503754` for the pinned state.

## Exact commands

```bash
cd execution-campaign/reports/EX-116-dark-matter-zap-alienout-drain/broadcast
export RPC_URL="<your Fantom Opera chain-250 RPC>"   # never put key-bearing URL in files
export PRIVATE_KEY="<your funded low-balance Fantom key>"
export FORK_BLOCK=124503754
./run.sh --dry-run                 # preflight checks + forge simulation only, no broadcast
# review output: "Script ran successfully", 1 CREATE tx, ~1.28M gas, value 0
CONFIRM_BROADCAST=YES ./submit.sh  # broadcasts ONE atomic deployment tx (irreversible)
```

Equivalent manual simulation:

```bash
forge script src/ZapDrainer.s.sol:DarkMatterZapDrainScript \
  --fork-url "$RPC_URL" --fork-block-number 124503754 --slow -vvvv
```

## Preflight / abort conditions (enforced by `run.sh` and `submit.sh`)

Abort on any of:
- `cast chain-id` != `250`;
- Zap codehash != `0x718e9230588d04e2b489db8d66a7bab979c1e445dd637f319bd9755a93832d44`;
- Zap owner != `0x1173581baCC46453A2E83550C03FA8B996644b1C`;
- Zap native < `1.5 FTM` or Zap DMD < `2,000 DMD` or Zap WETH < `0.000032 WETH` (already drained/changed);
- sender FTM balance < `0.01 FTM` for gas;
- simulation reverts.

## Expected output

1. `ZapDrainer` deployed in one transaction (~1.28M gas).
2. Deployer EOA receives `1.997357594596050927 FTM`, `2107.452540187603953749 DMD`, `0.000032869737984977 WETH`.
3. Post-drain exit (separate optional swaps; live quotes in `../evidence/exit_liquidity.json`):
   - approve SpookySwap router `0xF491e7B69E4244ad4002BC14e878a34207E38c29` for DMD, swap `DMD -> USDC -> WFTM` (best quote `0.59035 FTM`) or `DMD -> WFTM` (`0.58890 FTM`);
   - approve WETH, swap `WETH -> WFTM` (`0.01082 FTM` — WETH on Fantom is deeply depegged in the only Spooky pool);
   - expected total ~`2.5985 WFTM` = `~$0.0478` at FTM `$0.01841`. On-chain exit is real but economically dust.

## Explorer links

- Zap: https://ftmscan.com/address/0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3
- DMD: https://ftmscan.com/token/0x90E892FED501ae00596448aECF998C88816e5C0F
- WETH (AnyETH): https://ftmscan.com/token/0x74b23882a30290451A17c44f4F05243b6b58C76d
- SpookySwap router: https://ftmscan.com/address/0xF491e7B69E4244ad4002BC14e878a34207E38c29

## Private mempool / ordering

No verified Flashbots-style private relay or sequencer private endpoint exists for Fantom Opera in this session's evidence. Fantom is EVM with public RPC gossip; use your own node/direct RPC, submit the single atomic deployment tx promptly, and do not submit through a public block explorer relay. Because the entire drain executes in the constructor of one transaction, a copycat cannot insert a step between calls; however, if it sees the pending tx in a public mempool it could copy the deployment with higher gas and drain Zap first. The profit (~$0.048) is below MEV economics, and the worst case is failed tx gas loss (~0.0013 FTM). If a bloXroute BDN/private endpoint is available for Fantom in your account tier, set `RPC_URL` to it; this is not verified for Fantom here.

## Rollback / exit plan

- The drain is a single atomic CREATE: if any fake-router/alienOut step reverts, the whole deployment reverts and no Zap state changes; only gas is spent (~0.0013 FTM).
- If the tx lands, assets are in your EOA; there is no protocol-side lock or clawback. Execute the DMD/WETH exit swaps at your discretion; if a swap quote deteriorates, hold or retry — no principal is at risk from the exploit contract.
- Because Zap custody is fully drained in the successful tx, there is no second attempt on the same balance; any future balance sent to Zap would require a new simulation.
