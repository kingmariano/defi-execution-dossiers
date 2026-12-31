# EX-166 PumpXY v1 wedge — broadcast package (NO-GO / conditional trap only)

**Chain:** Zircuit mainnet, chain ID **48900**, native gas ETH.  
**Fresh pinned block:** **39102854** (`0x1e5a9eafe7654ec64d653c769e4e1948cb024d7aa08261928014cb7d34941a06`,
2026-12-24T19:52:03Z).  
**Target coin:** `0xdFe9Ce0Ce67ABE5e3bA158591345F49AbCCE53b2` (v1 PumpXY memecoin, runtime 8,381 bytes).  
**Factory / formula / listing:** `0x2FB9FbFF266CED68FCfEEC850e3ce9c58BB68Ec3`,
`0x9223016B9688681c383BF65784A4a9c95fF544Bb`, `0xD2e47c02B8AaB3A80B056d548FD3914e7Da261C3`.  
**Treasury (3% fee sink):** `0x7337f7DcB89F26ce0a169F1Fd84608E458309C4A`.

> **NO-GO.** At the fresh pin the live wedge is exactly zero on all three value-bearing v1 coins
> (`balance == (20/55)*inv(totalSupply)`), zero logs/trades occurred since dossier pin 39064903, and
> no third-party victim buy exists. The wedge only appears after someone else's buy; self-funded
> setup+buy+sell loses 5.91%. Treat this package as an audit reproduction, not a live money path.

## Files

- `script/PumpXYWedge.s.sol` — `simulate()` (default, no key, fork simulation with a modeled victim
  buy) and guarded `run()` (`CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` + `ACTION=arm|exit`).
- `test/PumpXYWedge.t.sol` — fork tests at block 39102854: live zero-wedge assertion, self-funded
  negative-control, 0.1 ETH victim reproduction, 15-point victim-size sweep (max at 9.2 ETH victim).
- `unsigned_tx.json` — arm/exit calldata templates (no signatures, no keys).
- `run.sh`, `submit.sh` — guarded wrappers; default refuses broadcast without explicit env confirmation.
- `foundry.toml`, `lib/forge-std/` — vendored standard test lib (not listed in verdict files).

## Commands

```bash
cd execution-campaign/reports/EX-166-pumpxy-curve-wedge/broadcast
# 1. Dry-run fork simulation (default, no key, no broadcast)
RPC_URL="https://mainnet.zircuit.com" ./run.sh --dry-run

# 2. Fork test suite (fresh pin 39102854)
RPC_URL="https://mainnet.zircuit.com" forge test -vv --fork-url "$RPC_URL"

# 3. Guarded real broadcast (NO-GO; only for explicit audit reproduction)
export CONFIRM_BROADCAST=YES
export ACTION=arm          # or exit
export PRIVATE_KEY=...     # from your env only; never write into files
export RPC_URL="https://mainnet.zircuit.com"
./run.sh --broadcast
# or: CONFIRM_BROADCAST=YES ACTION=arm ./submit.sh
unset PRIVATE_KEY
```

Without `CONFIRM_BROADCAST=YES`, `run()` reverts with
`Refusing: set CONFIRM_BROADCAST=YES and run with --broadcast` (evidence in
`../evidence/broadcast_guard_refusal.log`). `simulate()` never reads `PRIVATE_KEY`.

## Expected output at fresh pin

- `simulate()`: `coin_balance_wei 33933290744`, `totalSupply 99526000000000000000000`,
  `setup_paid_wei 1000000000000`, `attacker_tokens_after_setup 352347000000000000000000`,
  modeled victim 0.1 ETH -> `attacker_gross_receipts_wei 80377243581130657`,
  `attacker_net_profit_conditional_wei 80376243581130657` (conditioned on a victim that does not
  exist at pin). Evidence: `../evidence/broadcast_dryrun_simulate.log`.
- Real live state: wedge 0; no third-party buy since block 39064903 (`../evidence/zircuit_activity_since_pin.json`).

## Abort / preflight conditions

- Abort if `COIN.code.length != 8381`, `cap() != 9 ether`, or `totalSupply`/balance changed from the
  pinned zero-wedge state without a corresponding victim tx you can verify.
- Abort if `balance < (20/55)*inv(totalSupply)` (state inconsistent) or if `calculateSaleReturn(1) == 0`
  when attempting `ACTION=exit` (no wedge to capture; sell loses 3% fee).
- Abort if you are not deliberately running the audit reproduction: this is a NO-GO finding.
- Preflight checks: actor ETH >= `0.000001 ETH` + gas for arm; for exit actor must hold the setup
  tokens and a wedge must exist (`balance > invReserve`).

## Private mempool / ordering route

Zircuit is an OP Stack rollup run by a centralized Conduit sequencer (2 s blocks, ~0.5 tx/s at pin);
there is **no Flashbots Protect / MEV Blocker / bloXroute private relay for Zircuit**. Transactions
go to the sequencer through `RPC_URL` (`https://mainnet.zircuit.com` or
`https://rpc-zircuit-mainnet.t.conduit.xyz`). Ordering is sequencer-controlled; a normal user cannot
reliably insert a backrun behind a third-party buy. Mitigation: none reliable; do not treat this as
an executable sandwich. Copycat risk: any watcher with an armed setup position on the same coin can
sell 1 wei token wei first and take the wedge; earlier setup position wins.

## Rollback / exit plan

- If `ACTION=arm` lands, you hold the token position. There is no admin/withdraw; exit by calling
  `sell(balance,0)` (or `sell(1,0)` then `sell(rest,0)` if a wedge exists). With no wedge, selling
  returns the curve reserve minus 3% fee (self-funded loss ~5.91% of deposits).
- If a transaction fails/reverts, no allowance or custody is left in any helper contract: the script
  calls the coin directly from the EOA.
- This package never signs or broadcasts by itself; all execution requires the user's own key and
  explicit env confirmation.
