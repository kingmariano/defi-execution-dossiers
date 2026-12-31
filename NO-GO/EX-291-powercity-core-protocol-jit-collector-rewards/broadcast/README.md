# EX-291 — POWERCITY Core Protocol JIT collector rewards — guarded broadcast package (NO-GO)

**Verdict at 2026-12-30 / PulseChain block 28435298: NO-GO.** The bug is live and
fork-verified at historical block 28074945 (+$36.83 net at current prices) and at the
fresh pin, but current pending claimable fees are **$17.31** while the flash-swap
break-even is **$298.16**; attacking now at 90% borrow pays **$11.60** fee for
**$0.64** rewards (**−$10.96 net**). Net ≥ $5 requires pending ≈ **$439.57**. Full
state/economics: `../REPORT.md`, `../evidence/calculations.json`.

## Files

| File | Purpose |
|---|---|
| `PulseJitExploit.s.sol` | Standalone Foundry script; `vm.startBroadcast(PRIVATE_KEY)`, deploys `PulseJitAttacker`, `setGuard`, `attack(BORROW_WATT)`. Reverts entire tx if claimed rewards are below `MIN_*` guards. |
| `foundry.toml` | solc 0.8.18, optimizer 200. |
| `run.sh` | Preflight (chain 369, code hashes, live state, LQTYStaking pending reads, optimal-borrow math, profit gate) → dry-run default → broadcast only with `CONFIRM_BROADCAST=YES` and nonzero reward guards. |
| `addresses.json` | Chain/contract/token/pair/bridge addresses. |
| `unsigned_txs.json` | Unsigned calldata templates (placeholder deployed address). |

## Environment variables (names only; never commit)

- `RPC_URL` — PulseChain (369) RPC endpoint, e.g. `https://rpc.pulsechain.com` (public; no key in files).
- `PRIVATE_KEY` — funded attacker EOA key; read via `vm.envUint("PRIVATE_KEY")`/`cast wallet address`; never written.
- `MIN_PROFIT_USD` — preflight net-profit abort threshold (default `5`; live net ≤ 0 so default aborts). Set `-100` + forced `BORROW_WATT` + `MIN_REWARD_SCALE=0` only to inspect a simulation.
- `BORROW_WATT` — optional forced flash-swap borrow (wei WATT) for simulation inspection; otherwise `run.sh` computes the optimal size with exact `wattToAmp` integer math.
- `MIN_REWARD_SCALE` — fraction of expected claimed rewards used for on-chain anti-copycat guards (default `0.9`).
- `MIN_WPLS`, `MIN_PLSX`, `MIN_LOAN`, `MIN_USDL`, `MIN_PXDC`, `MIN_HEXDC`, `MIN_HEX`, `MIN_EARN`, `MIN_FLEX` — script reads via `envOr`; `run.sh` sets the four active ones. If a copycat collects first, `claimAllRewards` yields ~0 and the guard reverts the whole flash swap (only gas lost).
- Optional price overrides: `PLSX_PRICE_USD`, `PXDC_PRICE_USD`, `HEX_PRICE_USD`, `HEXDC_PRICE_USD`, `WATT_PRICE_USD`.
- `CONFIRM_BROADCAST` — must equal `YES` to add `--broadcast`.

## Exact commands

```bash
cd execution-campaign/reports/EX-291-powercity-core-protocol-jit-collector-rewards/broadcast
export RPC_URL=https://rpc.pulsechain.com
export PRIVATE_KEY=<funded-attacker-eoa-key>   # never commit

# Default: preflight + dry-run; live state aborts at the $5 gate (pending $17.31 vs break-even $298.16).
./run.sh

# Inspect a simulation despite NO-GO (90% borrow example, no reward guard):
MIN_PROFIT_USD=-100 BORROW_WATT=227259075374623034205638176 MIN_REWARD_SCALE=0 ./run.sh

# Guarded broadcast only if pending fees grow above ~$440 (or WATT fee falls dramatically):
# run ./run.sh first with MIN_PROFIT_USD=5; it computes optimal BORROW_WATT + min guards.
CONFIRM_BROADCAST=YES ./run.sh
```

## Addresses (PulseChain, chain ID 369, pinned block 28435298)

- Staker: `0xa42BadB71271e9A460ED93C501308ECaab770c37` (13,354 B; keccak `0x57a83872fffb3835bed1b8b2d67e0c2985cc0439405b0f78be59f5f5ae61aa28`; `ampSupply=82708481524678782947865`, `ampShares=70666572525147356192040`, `wattReserve=3420346458059065788190593652`, `stakeCount=2858` unchanged vs dossier pin).
- WATT: `0xDfdc2836FD2E63Bba9f0eE07901aD465Bff4DE71`; WPLS/WATT flash pair: `0x956f097E055Fa16Aad35c339E17ACcbF42782DE6` (reserves WPLS 899,277,213.9700351 / WATT 252,510,083.7495812; 0.29% fee).
- CollectorHelper: `0xc66E6c80273de9596651CD953c0221FbaFA190Aa` (permissionless `collect()` loops 5 collectors).
- Pending reward source: LQTYStaking PLSX/PXDC `0xd92DF13b6cd9eA8fc116b1865D2d72Be41d74B1a` for collector1 `0xf7f49CfC7c7935bd4aaA22706213C7AAB52aC98C`; LQTYStaking HEX/HEXDC `0xCeC2c718ceFdb3A515D3CC22e430b46933922CE4` for distributor `0x6845ad29fd28c0783d1167e48f17762f91e1e489` (via collector2 `0xc4D601506911539965184A6503bA641ae7A6b2D0`).
- Pending at pin: PLSX 2,551,795.937 ($8.19), PXDC 2.58175 ($2.83), HEX 3,042.36 ($3.50), HEXDC 2.59609 ($2.79), total **$17.31**.
- Exit pools: PLSX/WPLS `0x1b45b9148791d3a104184Cd5DFE5CE57193a3ee9`; PXDC/PLSX `0xabb36512813194b12A82A319783dBB455652440A`; HEXDC/HEX `0x9756F095DfA27D4c2EAE0937a7b8a6603D99Affb`; HEX/WPLS `0x19BB45a7270177e303DEe6eAA6F5Ad700812bA98`; DAI/WPLS `0xE56043671df55dE5CDf8459710433C10324DE0aE`.

## Expected output (at pinned state)

Preflight prints `PENDING_USD=17.312473`, `NET_USD=0.000000`, `BORROW_WATT=0`, then
**aborts** at the $5 gate. Forced 90% simulation (fork log `../evidence/fork_tests.log`,
fresh pin 28435298) shows attacker receives:

- PLSX 94,028.048758297321254437; PXDC 0.095131763618932106; HEXDC 0.09565075; HEX 112.10422896 (~$0.64 total)
- flash fee paid 660,968.126152248319322386 WATT = $11.58–$11.62 → net **−$10.96**
- fork at historical block 28074945 reproduces dossier: rewards PLSX 14,442,692.14, PXDC 2.40706, HEXDC 0.39969729, HEX 1043.43358 (~$50.63), fee 786,368.9044 WATT (~$13.80), net **+$36.83**.

## Abort conditions (in `run.sh` / script / attacker)

- chain-id != 369; codehash mismatch (Staker/Pair/Helper); `NET_USD < MIN_PROFIT_USD`; optimizer borrow 0; borrow 0 or ≥ pair WATT reserve; all reward min guards zero on broadcast; sender zero PLS; tx revert from `MIN_REWARD` (copycat collected first), pair `ONLY_PAIR`/`AMOUNTS`, Staker nonReentrant, or insufficient fee WATT at repayment.
- Fee WATT working capital is required on the sender EOA: the flash swap principal is returned by `withdraw`, but the 0.29% fee (e.g. 660,968 WATT ≈ $11.6 at 90% borrow; ~734,336 WATT ≈ $12.9 at max borrow) must be supplied. The script transfers `feeWatt` from the sender EOA into the freshly deployed `PulseJitAttacker` before `attack()`, so the sender must hold at least that WATT balance; `run.sh` checks this before broadcast. Buy WATT on PulseX (or acquire via the ETH→PulseChain DAI route then swap) before running a real simulation/broadcast. The full fork proof in `../evidence/fork_tests.log` injected the fee from Staker via `vm.prank`; the broadcast path transfers it from the funded EOA instead.

## Private-mempool route

**PulseChain has no Flashbots Protect / MEV Blocker / bloXroute Protect / documented sequencer private mempool.** Mitigation: submit the two ordered txs (deploy + attack) through a direct RPC/own node/validator with tight timing, no public announcement; the exploit is one atomic attack tx after deployment, and `MIN_REWARD` guards revert the entire flash swap if a copycat/bot collects first, bounding loss to gas (~$0.007). Copycat risk is real once pending > $298: a searcher seeing `collect()` in a public mempool or front-running the accrual can collect first.

## Rollback / exit plan

If the attack tx reverts, only gas is lost (~$0.007; flash swap reverted). If deployment succeeds but attack fails, the attacker contract holds no funds except any pre-funded fee WATT; sweep WATT back with a normal transfer (only if you sent fee WATT). If the attack lands, the attacker EOA receives PLSX/PXDC/HEXDC/HEX; swap to WPLS → DAI on the deep pools listed and bridge DAI via the PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef` → Ethereum mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D` (0.30% outbound, min 0.018 DAI, ~12–16 min + Ethereum claim tx). At current $0.64 reward and $11.6 fee loss there is no positive exit.
