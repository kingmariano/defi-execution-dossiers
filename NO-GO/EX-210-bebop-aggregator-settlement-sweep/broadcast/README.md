# EX-210 — Bebop Aggregator (BebopSettlement + JamSettlement) — Base broadcast package

**Verdict: NO-GO · category `no_go` · Base mainnet (chainId 8453) · fresh pin block 74760000**
This is a complete guarded audit-reproduction package. Economics are decisively below the $5 GO floor (live realizable-exit upper bound ~$0.0662; all-in from ETH treasury ~-$0.0226). Do not execute for profit.

## Addresses (Base chainId 8453, pin 74760000, hash 0x5a170295d82d73da37dc850d3723e64b1c031d1682838fb7c60e714a372999a0)
| Role | Address |
|---|---|
| BebopSettlement (vulnerable `swapSingleFromContract`) | `0xbbbbbBB520d69a9775E85b458C58c648259FAD5F` |
| JamSettlement (vulnerable `settle`) | `0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6` |
| BebopRouter (not swept) | `0xBeb0009ACa35087ce7cCF11637E24dd1Aad3bf2A` |
| WETH | `0x4200000000000000000000000000000000000006` |
| Muse (Aerodrome pool drained at pin; exit $0) | `0x755FdB093C29D3a7e769E7E23bb379E8ABc759d4` |
| NATO | `0x0BF43486bA5b80c0Ff742d5e31576ABc63D8C0e8` |
| SANTA | `0xBE5f0E1de25b5031f6a8Ba2b3eD94A1079954CA3` |
| Explorer | `https://basescan.org/address/0xbbbbbBB520d69a9775E85b458C58c648259FAD5F` and `.../0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6` |

## Files
- `script/Exploit.s.sol` — Foundry script. Builds a permissionless JamSettlement `settle` order (taker=receiver=attacker, empty sell arrays, buyTokens = every candidate token with nonzero balance, min buy=0) and one self-signed `swapSingleFromContract` order per nonzero BebopSettlement token (`maker=taker=attacker`, `maker_amount=0`, fresh nonce). `DRY_RUN=true` (default) uses a deterministic simulation key + `vm.prank`/`vm.deal` and never broadcasts; `DRY_RUN=false` reads `PRIVATE_KEY` from env (never printed), requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-210`, and uses `vm.startBroadcast`.
- `run.sh` — chain-id/preflight checks, dry-run default, explicit broadcast gate. Preflight requires JamSettlement MUSE > 0 and BebopSettlement MUSE > 0 at pin/latest.
- `submit.sh` — disabled-by-default raw-tx publisher for an externally signed `SIGNED_TX` after `CONFIRM_SUBMIT=YES_SUBMIT_EX-210`; never signs or stores keys.
- `unsigned_tx.json` — unsigned template transaction to JamSettlement `settle` (MUSE+NATO; replace placeholder receiver `0x...bEEF` with your EOA, or use the script which fills all 26 tokens dynamically). No signature/keys.
- `foundry.toml` — solc 0.8.27, vendored `lib/forge-std/` (unlisted vendored library; do not list in verdict.files).

## Env vars (names only; never store values in files)
- `RPC_URL` — Base mainnet RPC (dry-run default `https://mainnet.base.org`; use your own/private Base RPC for broadcast).
- `PIN_BLOCK` — optional dry-run fork pin (default `74760000`).
- `PRIVATE_KEY` — broadcast only, read from env by Foundry; never echo or commit.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX-210` for `--broadcast`.
- `SIGNED_TX`, `CONFIRM_SUBMIT` — optional `submit.sh` raw-tx publish flow (`YES_SUBMIT_EX-210`).

## Commands (copy-pasteable)
Dry-run (default; simulation only, no key, no tx):
```bash
cd execution-campaign/reports/EX-210-bebop-aggregator-settlement-sweep/broadcast
export RPC_URL="https://mainnet.base.org"
./run.sh --dry-run
```
Expected output:
- `chain=8453 pin=74760000 jam_MUSE=447960000000000000000 bebop_MUSE=208700000000000000000`
- `jam_tokens_swept 26`
- `bebop_tokens_swept 18`
- `=== EX-210 DRY RUN COMPLETE: no transaction signed or broadcast ===`

Guarded broadcast (NO-GO; audit reproduction only):
```bash
cd execution-campaign/reports/EX-210-bebop-aggregator-settlement-sweep/broadcast
export RPC_URL="<your Base mainnet RPC>"
export PRIVATE_KEY="<loaded from secret manager into env; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-210
./run.sh --broadcast
```
After inclusion verify on Basescan: JamSettlement MUSE/NATO/other balances → 0; BebopSettlement MUSE/NATO/SANTA balances → 0; attacker EOA receives those tokens. (WETH balance at both settlements is already 0 at pin; Bebop WETH sweep yields 0.)

## Preflight / abort conditions
- Wrong chain id ≠ 8453; Jam or Bebop MUSE balance 0 (already swept/wrong state); script requires at least one nonzero Jam token and one nonzero Bebop token; any revert (e.g. non-standard token / front-run); missing `CONFIRM_BROADCAST` or `PRIVATE_KEY` on broadcast; missing `RPC_URL` on broadcast. Worst-case loss on abort/revert = Base gas only (tiny).

## Private mempool / ordering
Base has no public P2P mempool (sequencer ordering); no canonical Flashbots Protect/MEV-Blocker relay. Submit via Base sequencer endpoint `https://mainnet-sequencer.base.org` (submission only) or a trusted/private Base RPC (`https://base.merkle.io`), using `submit.sh` with an externally signed raw tx or a private RPC in `run.sh --broadcast`. The Jam call needs no signature and is copyable; a public submission can be front-run and sweep the dust first. Bebop calls are sender-bound via signature so copycats cannot replay from another sender; they can still consume balances first.

## Cross-chain funding / repatriation and rollback
- ETH L1 → Base: Relay intents live quote 0.0001 ETH → 0.00008668 ETH Base (loss ~$0.0204, ~1 min); fallback official Base L1StandardBridge `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` depositETH (~$0.01-0.03 L1 gas, 1-3 min).
- Base → ETH: Relay intents live quote 0.00015 ETH → 0.00013091 ETH (loss ~$0.0292, ~1-4 min); fallback official L2StandardBridge `0x4200000000000000000000000000000000000010` + OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` prove/finalize after 7-day challenge (uneconomic for dust); CEX fixed fee > profit.
- Gas token is native ETH on Base. Rollback: each sweep call is atomic; a failed call loses only gas; no helper contract or lock; swept tokens are plain ERC-20 at attacker EOA (sell on DEX or leave dust). Full numbers in `../REPORT.md` and `../evidence/calculations.json`.
