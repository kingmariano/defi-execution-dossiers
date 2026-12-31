# EX-182 Cronos Bet — legacy GamePool gas-dependent RNG drainer (Cronos, chain id 25)

**Verdict: NO-GO** (live max net after gas ≈ **$3.12**, gross pool loss ≈ $3.65, below $5).
The package is complete and guarded for auditability/reproduction; **do not broadcast for expected profit**.

## Addresses (verified at block 113835014)
- Legacy active GamePool proxy P1: `0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b` (impl `0x99dd52B2110FC799886C4273ffcC4bA8a7380629`), explorer `https://explorer.cronos.com/address/0x1C5759dAc17e8ebac77a43dBBBF1D5BeF476B78b`
- Registered legacy game: `0xFde47E023BfB76C2cdE4e732Cab4466743C86b5e` (`playGame(address,uint256,bytes)` selector `0x89ad2757`; bytecode seed includes `TIMESTAMP,DIFFICULTY,NUMBER,ADDRESS,GAS` and no `ORIGIN` check)
- VVS WCRO/VVS flash-swap pair: `0xbf62c67eA509E86F07c8c69d0286C0636C50270b` (token0 VVS, token1 WCRO), live WCRO reserve 257,509,676 CRO; fee 0.30% (repay 1.003009027081243732 CRO for 1 CRO)
- WCRO: `0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23`
- Paused sibling `0x9Cf9Bb2526e23783002bd5d774987268c2Ddc115` and new pool `0xdF697B906AE26a5dB263517c3d1CAf52d19bD8Ac` are **not** part of the package.

## Files
- `src/CronosBetDrainer.sol` — atomic full-drain contract: takes a 1 CRO VVS flash swap, scans gas 120k–500k step 2k, calls legacy `playGame(address,uint256,bytes)`, reverts losing attempts, drains pool to residual ~0.943 CRO, repays 1.003009027081243732 CRO in WCRO; `sweep()` sends profit to owner.
- `script/CronosBetDrain.s.sol` — guarded broadcast script (`drain()` then `sweep()`).
- `test/DryRun.t.sol` — local fork dry-run at pin 113835014.
- `run.sh` — default **dry-run**; real broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_EX182_CRONOS`, `PRIVATE_KEY` from env, funded EOA.
- `submit.sh` — wrapper requiring confirmation env.
- `unsigned_tx.json` — unsigned deployment bytecode + call intents.
- `foundry.toml`, `lib/forge-std/` (vendored, unlisted).

## Exact commands
```bash
cd execution-campaign/reports/EX-182-cronos-bet-legacy-pool-gas-rng/broadcast
# Dry-run (no key, no broadcast; local fork at pin 113835014):
RPC_URL=https://evm.cronos.org ./run.sh dry-run
# Equivalent:
RPC_URL=https://evm.cronos.org FORK_BLOCK=113835014 forge test --match-path test/DryRun.t.sol -vv
# Broadcast ONLY after reading REPORT.md (NO-GO) and with explicit confirmation:
export RPC_URL=https://evm.cronos.org
export PRIVATE_KEY=<your funded Cronos EOA key>       # env only; never write into files
CONFIRM_BROADCAST=YES_EX182_CRONOS ./submit.sh
# or: CONFIRM_BROADCAST=YES_EX182_CRONOS ./run.sh broadcast --broadcast
```
Private mempool: Cronos has no documented Flashbots-style private relay; submit the single atomic tx directly to a validator RPC (`RPC_URL`). The whole drain is one tx (~42.8M gas, below the 60M block gas limit). No key-bearing URLs are present in this package; never echo secrets.

## Expected output (dry-run / broadcast)
- Dry-run at pin 113835014: `pool_before 112105000000000000000`, `pool_after 942973454379960687`, `pool_loss 111162026545620039313`, `wins 155`, `profit_before_gas 111159017518538795581` CRO after repaying flash fee; sample `gas 42,771,600` (attempts vary by block hash/player).
- Broadcast: deploy `CronosBetDrainer`, `drain()` (borrow 1 CRO, drain to residual, repay 1.003009027081243732 CRO in WCRO), `sweep()` (owner receives ~111.159 CRO before gas). Explorer tx links: `https://explorer.cronos.com/tx/<txhash>`.
- Net after 42.8M gas at 378.75 gwei = ~16.22 CRO gas; net ~94.94 CRO ≈ **$3.12** at CRO $0.03282.

## Preflight / abort conditions
`run.sh` aborts if: chain id != 25; P1 `paused()==true`; P1 balance <= 1 CRO; code sizes changed; game config changed (`minBet 0.01`, `maxBet 1`, `enabled=1` per bytecode); owner has zero CRO for gas; VVS pair reserves missing; any `_attack` loop finds no win; flash repayment fails. All reverts in `drain()` unwind atomically (including VVS swap). If `drain()` succeeds but `sweep()` fails, the owner can call `sweep()` again on the deployed drainer (funds remain in contract).

## Risks / rollback
- Since the entire drain is one atomic transaction, failure leaves no partial state; gas is the only cost (~$0.53).
- P1's EOA owner can pause/upgrade/withdraw first (owner privilege); new pool/old paused pool not usable.
- Even with zero gas, gross pool loss 111.162 CRO = $3.65 < $5 → verdict NO-GO.
- Stop/rollback: do not broadcast; if a partial win is ever executed, the pool simply pays 1.95x and you can stop; no funds are locked.
