# EX-185 PFWA Sherwood retired arena — guarded broadcast package (NO-GO)

**Verdict:** NO-GO (`no_go`) — live capture is real, but max all-in net is ~$2.97 after 3 rolling
rounds, PFWA sell-back, gas and Across funding/repatriation; gross infinite-loop prize ceiling is
0.002601274312729560 ETH (~$4.01 at $1541.10/ETH), below the $5 campaign threshold. The package is
complete and guarded so the path can be reproduced safely, not because it should be broadcast.

## Addresses (Robinhood Chain, chainId 4663)
- Retired `SherwoodArena`: `0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1` (code 21,788 B, runtime hash
  `0x17d4fe7feccc8418460316267d8dccb6646460e4f4d7af2cbd847854a41d586a`; Sourcify exact match)
- Retired `HookrRouterAdapter`: `0x195554e3ec0678bF34e37b0E9aBdc5C0b5d89D52`
- `$PFWA`: `0xa934bA4F59070149d37A93F8A002Af79BAE35563` (18 decimals)
- HookrRouter: `0xC2Bc9a3fe6c4Ce8C2F7EB4655b0869b01D8c93C9`; Hookr root hook: `0x89c9FB50d1f03192230FFB1c279BB6E7d3Fe6aCc`
- Explorer: https://robinhoodchain.blockscout.com/address/0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1

## Files
- `foundry.toml` — standalone solc 0.8.26 config (no external libs).
- `script/Ex185Capture.s.sol` — guarded two-stage script; default `DRY_RUN=1` preflights and returns
  without broadcast. `DRY_RUN=0` requires `PRIVATE_KEY` env; `STAGE=1` runs `settle(0,100)` then
  `play{value:0.001 ether}(0,0,0)`; `STAGE=2` with `ROUND=<round>` runs `settle(round,100)`,
  `claim(round)`, approves PFWA to HookrRouter and sells the whole PFWA bag to ETH.
- `submit.sh` — chain-id/codehash/pot preflight, dry-run default, public-RPC guard and
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185` broadcast gate.
- `run.sh` — wrapper around `submit.sh`.
- `unsigned_txs.json` — unsigned calldata templates (no keys/signatures).

## Exact commands
```bash
cd execution-campaign/reports/EX-185-pfwa-sherwood-retired-arena-pot0/broadcast
export RPC_URL="https://robinhood-rpc.publicnode.com"   # use a private/trusted RPC to broadcast
# STAGE 1: do this near the end of the current round so settle(0)+play land in the same round
STAGE=1 bash submit.sh                                   # DRY RUN (no key needed)
# if you accept the NO-GO economics:
export PRIVATE_KEY="<your key from env>"                 # never commit; never echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185 STAGE=1 bash submit.sh
# STAGE 2: only after roundEnd(round)+900s
STAGE=2 ROUND=<round_played_in_stage_1> bash submit.sh   # DRY RUN
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185 STAGE=2 ROUND=<round_played> bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `STAGE`, `ROUND`, `CONFIRM_BROADCAST`,
`ALLOW_PUBLIC_RPC`, `DRY_RUN`. Never put `PRIVATE_KEY` values or keyed URLs in files.

## Expected output / abort conditions
- Stage 1 dry-run emits `Plan` with pot0=4,244,046,945,969,413 wei at pin and live pot; broadcast
  would pay ~1,690,828,303,274,214 wei prize after settle, plus ~27,569 PFWA bought with 0.001 ETH.
- Stage 2 dry-run emits `Plan` for round; broadcast settles/claims then sells ~27,569 PFWA for
  ~878,028,390,552,369 wei (HookrRouter quote at pin) and pays ~0.00169 ETH prize.
- Abort conditions: chain id != 4663; Arena codehash mismatch; pot(0)==0 or round 0 already settled;
  round 0 has players/pending flips; Stage 2 before `roundEnd(ROUND)+900`; Stage 2 after 7-day claim
  deadline; wrong ROUND; public RPC without `ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND`.

## Private mempool / ordering
- Robinhood Chain is an Arbitrum Nitro Orbit L2 with a centralized sequencer; no public pending-tx
  mempool or verified Flashbots/MEV-Blocker private relay. Submit via the official/trusted sequencer
  RPC or your own node; FIFO ordering. Use an atomic/back-to-back `settle(0)+play` near the round
  end to minimise the copycat window; never broadcast through a shared public RPC.

## Rollback / exit plan
- If Stage 1 `settle(0)` lands but `play` fails, the 83% rollover is now in that round's pot; it
  can still be rolled/captured in a later round (pot is not lost), but another player could capture
  it. If `play` lands and `claim` fails, the prize remains claimable for 7 days while you keep the
  PFWA bag (`heldToClaim` check); do not sell/transfer PFWA before `claim`. If the PFWA sell should
  fail, keep PFWA and sell later through the same Hookr pool; the stake is ~0.001 ETH (~$1.54).
