# EX-227 Piteas residual SwapManager sweep — broadcast package (NO-GO; audit reproduction only)

**Verdict: NO-GO (`no_go`)**. `PiteasRouter.swap` at PulseChain block **28435113** lets any caller
route the active SwapManager's own residual ERC-20 balance (`0x58aB37D0...37baA9`) into PulseX and
receive the output. The residual `PAXG` is **786,107,203,172,191 wei** (0.000786107203172191 PAXG),
quoting **548,508.990426960868724844 WPLS → 2,694,947 raw USDC = $2.6943** at pin; even sweeping all
30 ERC-20 residuals in the fork test yields only **2,706,982 raw USDC = $2.7063 gross**. After gas
and official bridge/repatriation costs, net is **≈ $2.68**, far below the **$5** campaign threshold.
The path is live and permissionless, but not economically viable at the current residual size.

## Addresses (PulseChain, chain id 369)
- PiteasRouter: `0x6BF228eb7F8ad948d37deD07E595EfddfaAF88A6` (7,450 B, codehash `0xb5258c97...f1454b`; slot1 = active SwapManager; owner `0x36900BA7...aa6A4`)
- Active SwapManager: `0x58aB37D02696A481E2e5b5779967F3F4d237baA9` (17,875 B, codehash `0x92a4a63e...a3cfb`; slot2 `router<<8|1` = `...a601`)
- PulseX V2 Router02: `0x165C3410fC91EF562C50559f7d2289fEbed552d9`
- PAXG token: `0x38a3D6C44CFc5FB66cCe59185ef3399f1D750A4c`; WPLS `0xA1077a294dDE1B09bB078844df40758a5D0f9a27`; USDC `0x15D38573d2feeb82e7ad5187aB8c1D52810B1f07`
- PAXG/WPLS pair: `0xa4BF9a78Cc7A018440c5B04142E3FCf2EAF674Bf`; WPLS/USDC pair: `0x8eBe62D5e9D26b637673d91f56900233d6A4910d`
- Explorers: https://scan.pulsechain.com/address/0x6BF228eb7F8ad948d37deD07E595EfddfaAF88A6 and /address/0x58aB37D02696A481E2e5b5779967F3F4d237baA9

## Files
- `script/PiteasResidualSweep.s.sol` — preflight + dry-run simulation by default; wraps 1 wei PLS to
  WPLS, calls `PiteasRouter.swap` with the route step `PulseX.swapExactTokensForTokens(residual PAXG,
  min 1, [PAXG,WPLS], SwapManager, deadline)`, then swaps the WPLS output to USDC on PulseX. Reads
  `PRIVATE_KEY`/`RPC_URL` only from env; never prints keys.
- `foundry.toml` — solc 0.8.28 + via_ir, no dependencies; artifacts in `forge_out/`, `forge_cache/`,
  `forge_broadcast/` (delete after running if desired).
- `run.sh` — chain/codehash/slot/PAXG-balance preflight; dry-run default; broadcast requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX227_NO_GO`, `PRIVATE_KEY`, `RPC_URL`.
- `submit.sh` — explicit broadcast wrapper with the same env gates.
- `tx_unsigned.json` — unsigned illustrative templates with live-encoded calldata (not signed).

## Exact commands (env names only; never paste keys)
```bash
cd execution-campaign/reports/EX-227-piteas-residual-swapmanager-drain/broadcast
export RPC_URL="<your PulseChain RPC URL>"
bash run.sh                                   # DRY-RUN: preflight + fork simulation, sends nothing
# Only to reproduce on-chain (NO-GO; dust):
export PRIVATE_KEY="<your key from a secure env/keystore>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX227_NO_GO
bash submit.sh
```
Env names: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`.

## Expected dry-run output
Preflight lines: chain=369, SwapManager.PAXG_raw=`786107203172191` (may be slightly different if
already swept), gas price; then `DRY_RUN: preflights OK... VERDICT NO-GO.` and
`DONE: residual swept to attacker and exited to USDC.` with trace showing PAXG residual → 0,
WPLS output → PulseX swap → USDC received (at the latest dry-run head the live quote was
2,713,537 raw USDC; at pinned block 28435113 it was 2,694,947 raw USDC). Nothing is broadcast.

## Abort conditions (hard-coded in script and run.sh)
- RPC chain id != 369; `RPC_URL` empty.
- Router codehash != `0xb5258c97...f1454b`; SwapManager codehash != `0x92a4a63e...a3cfb`;
  router storage slot1 != active SwapManager.
- SwapManager PAXG balance == 0 (already swept/withdrawn); quote == 0; USDC exit quote < 2,000,000
  raw (`MIN_USDC_OUT = 2.0 USDC` floor).
- `CONFIRM_BROADCAST` missing/wrong for broadcast; `PRIVATE_KEY` missing for live broadcast;
  live attacker balance < 1,000 PLS for gas (dry-run uses an ephemeral dealt key).
- `run.sh` broadcast branch keeps Foundry's normal on-chain simulation; dry-run uses
  `--skip-simulation` because the ephemeral dry-run signer has no live balance.

## Private mempool / ordering
PulseChain has no documented private mempool, Flashbots/MEV-Blocker relay, or builder bundle API;
transactions are submitted through public/direct RPCs to validators. Mitigation: use a trusted/own
node RPC (`RPC_URL`), submit the sweep as one atomic tx immediately after preflight, and accept that
a copycat who sees the calldata could submit a modified `destAccount=them` call and take the
residual first. There is no principal at risk: our sender only spends 1 wei WPLS + PLS gas
(~$0.0015), and if the residual is already gone our `destMinAmount=1` / USDC floor makes the tx
revert (worst-case loss gas only). Do not submit through a public mempool if you care about the
< $3 residue.

## Rollback / exit plan
- No allowance to PiteasRouter beyond 1 wei WPLS; no allowance to PulseX beyond the exact WPLS
  output. Both are single-use / consumed immediately.
- Each tx is independent: if the sweep reverts (already swept, quote below floor), no state changes
  beyond the 1 wei wrap/approve; if the sweep lands but the USDC exit fails, you hold WPLS and can
  swap at any time via PulseX or keep WPLS. No lock or maturity.
