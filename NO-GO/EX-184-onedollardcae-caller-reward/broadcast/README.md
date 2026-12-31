# EX-184 OneDollarDCAE — guarded broadcast package (NO-GO)

**Verdict:** NO-GO (`no_go`) — no funded batch exists at pin/live: `totalUsers=2`, both batch-1 users
have `balance=0`, contract USDC=0 and `executeInvestment(1)` reverts `No funds to invest`. The
caller-reward bug is real and live if a third-party depositor lands in batch 1 (conditional group
profit ~$81.0 on a 1000 USDC victim after exits/gas), but the trigger is a victim deposit that
cannot be manufactured permissionlessly. Self-funded 1027 USDC round-trip returns only
1,021.36 USDC after exit swap (loss $5.64 + gas + flashloan fee) even with max DCAE burn recovery.
This package is complete and guarded so the caller path can be executed safely only if a funded
batch exists; otherwise it aborts in preflight.

## Addresses (Arbitrum One, chainId 42161)
- Main `OneDollarDCAE`: `0xA87619dEFaa9b63F5D78eA69a4fBAdEa7341347e` (15,320 B, codehash
  `0x4d04897c9db31714c4dd372e1cb3caa18ba9e4a379777dab4107ccc422cca35f`)
- Oracle: `0xf0A358c3Eb979F7EFBb2Fd5F69899eaDaeC97d80` (2,339 B, `0xc742...dbf2`)
- DCAE token: `0x0c083720131a22F576815EE6a691c7Ed94E86Ab3` (4,289 B, `0x2e9b...4936`; no DEX pools)
- USDC: `0xaf88d065e77c8cC2239327C5EDb3A432268e5831`; WETH: `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`
- Explorer: https://arbiscan.io/address/0xA87619dEFaa9b63F5D78eA69a4fBAdEa7341347e

## Files
- `foundry.toml` — standalone solc 0.8.28 config (no external libs).
- `script/Ex184Execute.s.sol` — preflight checks chain id/codehashes, scans `getUsersInfo(1)` for a
  valid funded investor; default `DRY_RUN=1` emits `Plan` and returns without broadcast. With
  `DRY_RUN=0` + `PRIVATE_KEY` env and a funded batch: `executeInvestment(1)`, `withdrawWETH()`,
  then `approve(DCAE, main)` + `burnForFee()` (optional immediate recovery of contract cut).
- `submit.sh` — chain-id/codehash preflight, dry-run default, public-RPC guard,
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184` broadcast gate.
- `run.sh` — wrapper around `submit.sh`.
- `unsigned_txs.json` — unsigned calldata templates (no keys/signatures).

## Exact commands
```bash
cd execution-campaign/reports/EX-184-onedollardcae-caller-reward/broadcast
export RPC_URL="https://arbitrum-one.public.blastapi.io"   # use private/trusted RPC to broadcast
bash submit.sh                                              # DRY RUN: reports NO-GO no funded batch
# if/when a third-party funded victim exists in batch 1:
export PRIVATE_KEY="<your key from env>"                    # never commit or echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184 bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `ALLOW_PUBLIC_RPC`, `DRY_RUN`.

## Expected output / abort conditions
- Dry-run expected `Plan(totalUsers=2, batchUsers=2, validInvestors=0, contractUsdc=0,
  note="NO-GO: no funded investor in batch 1; victim deposit required")`.
- Broadcast aborts unless at least one batch-1 user has `balance > 0` and `balance >= investAmount`.
- Abort conditions: chain id != 42161; any codehash mismatch; no funded investor; public RPC without
  `ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND`.
- If broadcast with a funded batch: zero-capital caller gets WETH + DCAE; `withdrawWETH` pays credit;
  `burnForFee` burns caller DCAE and pays WETH from contract's own wETH accounting (burnTime=0 gives
  112% multiplier immediately). The script does not swap WETH; exit via Uniswap V3 WETH/USDC 0.05%
  pool `0xC6962004f452bE9203591991D15f6b388e09E8D0` (live 3.11M USDC) after receipt.

## Private mempool / ordering
- Arbitrum One Nitro has a centralized sequencer and no public pending-tx mempool; no verified
  Flashbots Protect/MEV Blocker endpoint on chain 42161. Submit via the sequencer/trusted private RPC
  or own node. The `executeInvestment` transaction is atomic and permissionless; if a victim deposit
  and 27 filler deposits are ordered in the same block, a copycat can also call `executeInvestment`
  first (only first call gets caller reward and advances `nextInvestmentTime`), so order privately.
- Do not send via a shared public RPC; if a copycat front-runs, the victim's funds are still swapped
  to WETH and the caller reward goes to them; attacker loses only gas.

## Rollback / exit plan
- If `executeInvestment(1)` reverts, no attacker principal is at risk (only gas) and no state changes
  except any prior filler deposits remain in batch 1 (recoverable only when a batch executes).
- If `executeInvestment` succeeds but `withdrawWETH`/`burnForFee` fails, the WETH/DCAE credit stays in
  `userInfo[sender]` and can be withdrawn/burned later; revoke the max DCAE allowance after use.
