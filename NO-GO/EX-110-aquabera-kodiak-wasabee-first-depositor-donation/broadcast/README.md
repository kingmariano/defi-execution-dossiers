# EX-110 — AquaBera Kodiak/Wasabee first-depositor donation — Berachain

**Live verdict: NO-GO (`no_go`).** This package is a guarded reference for auditing/reproducing the
deployed-code bug. It never broadcasts by default.

## What the bug is

The deployed Kodiak (`0x8cCd02E769e6A668a447Bd15e134C31bEccd8182`) and Wasabee
(`0x7d125D0766C968353454b7A67bB2D61a97E5665d`) ICHI-style vault templates accept a zero-share
deposit and use `MIN_SHARES = 1000` for the first deposit. On a freshly created empty vault:

1. attacker deposits 1 wei token1 → 1,000 shares;
2. attacker donates `D = 1001×V`;
3. a **separate victim** deposits `V` → gets 0 shares (tx succeeds);
4. attacker withdraws 1,000 shares → gets `D + V + 1`; profit = `V`.

The victim deposit is external orderflow that cannot be manufactured by the attacker. All 24 live
Kodiak and 8 live Wasabee vaults at fresh pin **30563708** have nonzero `totalSupply()`. The only
zero-supply vault is Honeypot `0x6fD17545d7787FDF7E8Ce6911D2D206a46d764A4` (different AccessControl
template, leftover 0.014282916176078467 WBERA in uncollected fees not withdrawable by deposit/withdraw;
fork-proven). Therefore there is no live armed target and no victim.

## Commands (from this `broadcast/` directory)

No secrets are stored here. Export `RPC_URL` and (only for broadcast) `PRIVATE_KEY` locally.

```bash
export RPC_URL=https://berachain-rpc.publicnode.com   # or your Berachain RPC
# 1) Default dry-run preflight (expected ABORT at live state; no tx signed/sent)
./run.sh --dry-run
# 2) Fresh-pin fork tests (uses recent state; set FORK_BLOCK to latest-10 if pin is pruned)
FORK_BLOCK=30563708 ./run.sh --fork-sim
# 3) Dry-run script simulation against an empty vault (only if one exists)
EX110_VAULT=0x<zero-supply-kodiak-or-wasabee> EX110_STAGE=seed ./run.sh --dry-run
# 4) Broadcast ONLY with explicit env gate and a real empty target + expected victim orderflow
export CONFIRM_BROADCAST=YES_BROADCAST_EX110
export PRIVATE_KEY=0x...   # read from env only; never write it to a file
EX110_VAULT=0x<zero-supply-vault> EX110_SIDE1=true EX110_DEPOSIT=1 \
  EX110_DONATION=1001000000000000000000000000000 EX110_STAGE=seed ./run.sh --broadcast
# After an external victim deposit has landed (monitor vault Deposit events):
EX110_VAULT=0x<same-vault> EX110_STAGE=sweep ./run.sh --broadcast
```

Other env vars: `EX110_SIDE1` (`true` = allowToken1 side, default; `false` = allowToken0),
`EX110_DEPOSIT` (raw; default 1), `EX110_DONATION` (raw; required, e.g. `1001*V`), `EX110_PREFLIGHT_ONLY=1`
(read-only simulation), `FORK_BLOCK`, `FORK_URL` (tests). `./submit.sh --stage seed` requires
`CONFIRM_BROADCAST=YES_BROADCAST_EX110`.

Files: `run.sh`, `submit.sh`, `foundry.toml`, `script/Ex110AquaBera.s.sol`,
`test/Ex110Fork.t.sol`, `unsigned_tx.json` (unsigned template; no tx signed), vendored
`lib/forge-std/` (unlisted).

## Addresses / explorer links (Berachain chain id 80094)

- Kodiak factory: `0x8cCd02E769e6A668a447Bd15e134C31bEccd8182` — https://berascan.com/address/0x8cCd02E769e6A668a447Bd15e134C31bEccd8182
- Wasabee factory: `0x7d125D0766C968353454b7A67bB2D61a97E5665d` — https://berascan.com/address/0x7d125D0766C968353454b7A67bB2D61a97E5665d
- Honeypot (empty, non-extractable) vault: `0x6fD17545d7787FDF7E8Ce6911D2D206a46d764A4`
- WBERA `0x6969696969696969696969696969696969696969`; HENLO `0xb2F776e9c1C926C4b2e54182Fac058dA9Af0B6A5`
- BEX Vault (Balancer V2 fork) `0x4Be03f781C497A489E3cB0287833452cA9B9E80B`; Bend Morpho `0x24147243f9c08d835C218Cda1e135f8dFD0517D0`

## Expected output

- `./run.sh --dry-run` at live state prints the scanned Kodiak/Wasabee counts (24/8), `empty = 0`
  and exits 1 with `ABORT: no empty Kodiak/Wasabee vault exists ... live verdict is NO-GO`.
- `./run.sh --fork-sim` runs 7 passing tests: Kodiak/Wasabee donation at fresh pin (victim shares 0,
  attacker PnL = V), no-victim roundtrip returns only donation (no profit), Honeypot fees not
  capturable, low-supply Kodiak cannot capture existing assets, Bend Morpho 100 WBERA flash loan
  repays 0 fee / 1,000 WBERA reverts, BEX flash fee = 1e18 (100%).

## Abort conditions (script + wrapper)

- chain id ≠ 80094; missing `RPC_URL`; no zero-supply Kodiak/Wasabee vault (live now);
- `totalSupply() != 0`; selected token side not allowed; deposit/donation 0; sender balance <
  deposit+donation; zero first shares; no shares to sweep; missing `CONFIRM_BROADCAST` or `PRIVATE_KEY`.

## Private mempool / ordering

No production private relay/mempool could be verified for Berachain: Flashbots Protect is Ethereum
only; bloXroute Protect documented chains are Ethereum(1)/BSC(56); Berachain mempool lives in geth
(public, FCFS per Berachain MEV notes; `mev-geth` archived). Mitigation if ever used: submit from your
own validator/private geth peering or a private-relay service you verify, and keep seed/donation and
sweep as tight as possible. Public mempool exposure lets a copycat front-run a fresh seed or a victim
see the inflated share price and abort. `README` does not recommend public submission.

## Rollback / exit if a seed lands without a victim

If the attacker is still the sole shareholder, `EX110_STAGE=sweep` withdraws the 1,000 shares and
returns `donation + 1 wei` (fork-tested net 0 before gas), recovering principal except gas. If other
deposits arrived, withdrawing captures pro-rata value; never leave a donation unwithdrawn while other
depositors exist.

## Explorer/verification

Fork evidence: `../evidence/fork_fresh_pin.log`. Live state: `../evidence/live_state.json`. Full
analysis and rejection reasons: `../REPORT.md`.
