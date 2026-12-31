# EX-405 — AltLayer reALT JIT / emission stream — execution package

**Verdict: GO — maturity_gated (recommended 90-day hold + 21-day cooldown = 111 days; net +$21.72 at maturity).**
**NO broadcast is performed by running dry-run.** Only broadcast with explicit `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` from env, and a private mempool RPC. Never store keys or key-bearing URLs in files.

## Files

- `AltLayerJit.s.sol` — self-contained Foundry script (no forge-std dependency):
  - `STAGE=preview` (default): read-only preflight; logs chain id/block/timestamp, pending rewards (accrued+stored), vault totalAssets/totalSupply, voting stakes, cooldown, distribution, ETH-in quote (`ETH_IN_WEI`), projected pending/profit at `WAIT_DAYS`. No key, no tx.
  - `STAGE=enter`: swap `ETH_IN_WEI` (default 0.324 ETH = $499.50 at pin) via Uniswap V2 router path `WETH→USDT→ALT`; approve+stake ALT into StakedALT; `setApprovalForAll(reALT,true)`; deposit stALT into reALT; call permissionless `claim(1)` + `stake()` (initial JIT harvest). Holds reALT shares.
  - `STAGE=harvest`: permissionless `reALT.claim(1)` + `reALT.stake()` (optional; anyone can call).
  - `STAGE=cooldown` (execute at T+90d or at emission end): `claim(1)`+`stake()` then `redeem` all reALT shares → stALT, then `StakedALT.cooldownToUnstake(operator, stALT)`; starts 21-day cooldown.
  - `STAGE=exit` (after 21 days): requires `block.timestamp >= cooldownTimestamp + 1814400`; `unstake` stALT→ALT; approve ALT; swap `ALT→USDT→WETH` to native ETH to attacker.
  - Reads `PRIVATE_KEY`, `ETH_IN_WEI`, `WAIT_DAYS` only from env; `vm.startBroadcast(pk)` only in non-preview stages.
- `run.sh` — guarded runner; dry-run default; `--broadcast` refused unless `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` all set.
- `submit.sh` — broadcast wrapper; requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, and explicit `STAGE=enter|harvest|cooldown|exit`.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version cancun.
- `unsigned_txs.json` — 14 unsigned stage transaction templates (example 0.324 ETH at pin 26740804, placeholder attacker `0x000...A11C`); no signatures; regenerate with `cast`/script before any use.

## Addresses (Ethereum mainnet, chain id 1; pin block 26740804, ts 2026-12-30T04:42:11Z)

| Role | Address |
|---|---|
| ALT token (18dp) | `0x8457CA5040ad67fdebbCC8EdCE889A335Bc0fbFB` |
| StakedALT proxy (ERC-1155 `STALT`) | `0xb6D149C8DdA37aAAa2F8AD0934f2e5682C35890B` |
| StakedALT implementation | `0xEdbAee53B410D2c59F1B73144E8D500e94B496a0` |
| reALT vault proxy (ERC-20 `reALT`) | `0xF96798F49936EfB1a56F99Ceae924b6B8359afFb` |
| reALT implementation | `0x05e72049fc2f5a9212070be3672ee3492845d269` |
| Operator (operatorId) | `0x639067741509cD8705be8FCe130C0B31Daa62837` |
| ALT reward vault Safe | `0xCbccFeB938e95edd9863a02Ece087033D68042a0` |
| Owner Safe (StakedALT + reALT) | `0xAd9A9c2EbEa3401d9A0e588bBc05455dd9F37570` |
| Uniswap V2 Router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| Uniswap V2 WETH/USDT pair | `0x0d4a11d5EEaaC28EC3F61d100daF4d40471f1852` |
| Uniswap V2 ALT/USDT pair (deep) | `0x65680A987f4871a7bB865C86FaE11667e6aA8068` |
| Uniswap V3 ALT/WETH 10000 (thin fallback) | `0x8f413Ad1F9517D82F9Eb3A18b2A1F5EE1a68e5a0` |

Live state at pin: pending **112,138.710902595751817313 ALT** (accrued 41,136.363012848527966156 + stored 71,002.347889747223851157); vault totalAssets 95,777,518.010902314300142997 stALT; totalSupply 67,171,082.141560967141687955 reALT; totalVotingStake 109,961,508.225749217983036236; vault votingStake 95,777,518.010902314300142997; emission 0.7927 ALT/s; endTime 1814342400 = 2027-06-30T08:00:00Z; cooldownSeconds 1,814,400 (21 days); operator/protocol fee bps 0; paused false.

## Exact commands (run from this `broadcast/` directory)

```bash
export RPC_URL=<mainnet RPC URL>                  # value only in your shell; never store URL/keys in files

# 1) Default read-only preview (no key; expected output below):
./run.sh --dry-run
# optional: preview projected profit at a different wait:
ETH_IN_WEI=40000000000000000 WAIT_DAYS=180 ./run.sh --dry-run

# 2) Recommended stage sequence (only after accepting 111-day maturity + ALT price risk):
# T0 enter (0.324 ETH; use 40000000000000000 for the minimum 0.04 ETH 180d plan):
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED ETH_IN_WEI=324000000000000000 STAGE=enter ./submit.sh

# Optional harvest any time (permissionless; not required if holding shares):
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=harvest ./submit.sh

# T0+90d: harvest all pending, redeem reALT→stALT, start 21-day cooldown:
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=cooldown ./submit.sh

# T0+111d (after cooldownTimestamp + 1814400): unstake + sell ALT→ETH:
CONFIRM_BROADCAST=YES PRIVATE_KEY=${PRIVATE_KEY} PRIVATE_RPC_URL=REDACTED STAGE=exit ./submit.sh
```

Environment variable names: `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`, `STAGE`, `ETH_IN_WEI`, `WAIT_DAYS` (preview only).

## Preflight checks, expected output, abort conditions

`./run.sh --dry-run` expected output (see `../evidence/broadcast_dryrun.log` at fork block 26740804):

```
chainid: 1
block: 26740804
timestamp: 1798605731
pending_ALT: 112138710902595751817313
vault_totalAssets_stALT: 95777518010902314300142997
vault_totalSupply_reALT: 67171082141560967141687955
vault_votingStake: 95777518010902314300142997
totalVotingStake: 109961508225749217983036236
cooldownSeconds: 1814400
emissionPerSecond: 792700000000000000
distributionEndTime: 1814342400
distributionUpdateTimestamp: 1798590335
distributionIndex: 460441538317319292
eth_in_wei: 324000000000000000
alt_out_for_eth_in: 130020112392820922651042
wait_days: 90
projected_pending_at_T_ALT: 5481071912289788236402254
projected_jit_profit_stALT: 7430589920397045116883
ethUsd_from_v2: 1541
```

Abort if: chain id ≠ 1; `paused()==true`; operator `isOperator(OP)!=true` or `isFrozenOperator(OP)==true`; operator/protocol fee bps ≠ 0; `cooldownSeconds != 1814400`; codehash/size of StakedALT proxy/impl, reALT proxy/impl, ALT differs from `../evidence/fresh_state_raw.json`/`reconciliation.json`; `distributionEndTime` changed or `block.timestamp >= endTime`; reward vault ALT balance insufficient for remaining emission; quote ALT out or pair reserves unexpectedly moved; `STAGE=exit` before `cooldownTimestamp + 1814400`; `ETH_IN_WEI` implies >$500 budget; `CONFIRM_BROADCAST` not `YES`; `PRIVATE_RPC_URL` missing/not private.

Expected results at pin: recommended 90d hold with 0.324 ETH → +0.0142270711 ETH gross = **+$21.93**, gas $0.2158 (2,000,000 gas at 0.07 gwei) → **+$21.72 net**; immediate one-shot with 0.324 ETH → 152.024 ALT ($0.572) but full cycle **−$5.36 gross / −$5.57 net**; 182d max → **+$49.42 net**; minimum 0.04 ETH 180d → **+$5.94 net**; all fork-proven in `../evidence/fork_fresh_log.txt`.

## Explorer links

- Pin block: `https://etherscan.io/block/26740804`
- StakedALT: `https://etherscan.io/address/0xb6D149C8DdA37aAAa2F8AD0934f2e5682C35890B`
- reALT: `https://etherscan.io/address/0xF96798F49936EfB1a56F99Ceae924b6B8359afFb`
- ALT: `https://etherscan.io/address/0x8457CA5040ad67fdebbCC8EdCE889A335Bc0fbFB`
- ALT/USDT pair: `https://etherscan.io/address/0x65680A987f4871a7bB865C86FaE11667e6aA8068`

## Private mempool route

Ethereum mainnet: **Flashbots Protect** `REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io` as `PRIVATE_RPC_URL`; `submit.sh` passes it to `forge script --broadcast`. Use private RPC especially for `enter` and `exit` swaps (thin ALT/USDT pool, $500 ≈1.4% of ALT reserve). Copycat deposits only slightly dilute share; third-party harvests do not hurt the hold strategy (fork tested at 30d/60d).

## Rollback / exit plan

- `STAGE=enter` is a single transaction; if it reverts, only gas is lost. If it succeeds, attacker holds reALT shares (and any unharvested stALT in vault). They can call `STAGE=cooldown` at any time (≥1 share) then `STAGE=exit` after 21 days; no protocol admin needed.
- If `STAGE=cooldown` fails before `redeem`, shares/stALT remain; retry. If `redeem` succeeds but `cooldownToUnstake` reverts, the whole tx reverts atomically (shares kept); retry after fixing gas/state.
- If `STAGE=exit` fails at `unstake` because cooldown not mature, retry after `cooldownTimestamp + 1814400`; if swap fails after `unstake`, ALT is in the attacker's wallet and can be swapped later via the same router/V3/CEX fallback.
- Never send a stale unsigned template; always re-run `preview` before each stage.
