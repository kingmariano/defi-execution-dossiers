# EX-248 Aevo Options (legacy Ribbon/Aevo Gamma) — Ethereum — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`).** The legacy Gamma oracle/whitelist/OtokenFactory path is still live at
fresh Ethereum block **26,740,814** (`2026-12-30T04:44:11Z`, hash `0xca600133...f9215`), but the
maximum extractable value is only **0.847765 USDC gross** (~$0.645 net after live gas), below the
$5 threshold, and the stored USDC is already contested by another actor's live setup at blocks
26740087-26740094 (rETH pricer `0xefbb...`, oToken `0x462C...`, expiry 1798617600).
The larger nominal residuals (`WBTC 0.00232316`, `wstETH 0.0073518`, `SAMB 2000+300`) total only
**~$297 nominal** (not $5,548; dossier 100x SAMB error) and are **gated** by bot-only ManualPricers.

**Do not broadcast as a profit play.** The helper includes a hard on-chain guard
`require(storedUSDC >= 5_000_000)` ($5), so `SETUP` aborts at current state.

## Addresses (Ethereum mainnet, chain id 1)
- Controller proxy `0x4bec71A4Ac41eE9761440F6921DD17bA1C1213B1` (not paused; owner Safe `0x43a43D...`)
- MarginPool `0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE` (stored USDC 847,765 units; actual 847,865)
- Oracle `0xb5711dAeC960c9487d95bA327c570a7cCE4982c0`
- Whitelist `0x9eb12e23d85760a478Ab7F51AbF1d62A80410b7b`
- OtokenFactory `0x4114b7C04bBbA682130cae2bA26FC5d2473B4Ddc`
- MarginCalculator `0x206a8CEa50aeAbC116564d1B8277499BBBd7Cb46`
- USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`
- Gated residual pricers: WBTC `0xFC988789fC586B8f1d5E03825a9F3614309FB0B7`, wstETH
  `0x00E81211cE0Fa2A46A2838d6B4861b5Bdb5cc87F` (bot EOA `0x482b8c...`), SAMB
  `0xa1b7E5D06ad511a84c014cD503101f50186559Bb` / `0x32bCcc996b090604CAEC52E231DA3aF8E55DcecD`
  (bot Safe `0x7fE588...`).
- Competitor oToken `0x462C21260a1e68A333fc10164C35c8B6Dd381E4b` (rETH underlying, expiry 1798617600)
- Explorer: https://etherscan.io/address/0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE

## Files
- `src/AevoUsdcDrain.sol` — helper: `setup()` deploys mock asset + malicious pricer, registers pricer,
  whitelists product, creates USDC-collateral oToken, deposits 1 micro-USDC and mints 1e8 oTokens;
  `setExpiryPrice()` after expiry; `redeem()` next block; `rescue()` after expiry. Guard:
  `storedUSDC >= 5,000,000` units. NO-GO guard prevents setup at current state.
- `script/AevoDrainScript.s.sol` — modes `PREFLIGHT` (default, read-only, no key), `SETUP`,
  `SET_EXPIRY`, `REDEEM`. Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX248_NO_GO`
  and `PRIVATE_KEY` from env; keys never printed.
- `run.sh` — preflight cast reads; dry-run default; broadcast only with explicit confirm.
- `submit.sh` — refuses unless confirm, `PRIVATE_KEY`, `RPC_URL` are set.
- `tx_unsigned.json` — unsigned planning template (not signed/broadcast).
- `foundry.toml` — solc 0.8.20, via_ir, no vendored libs.

## Exact commands
```bash
cd execution-campaign/reports/EX-248-aevo-options-ribbon-gamma-oracle/broadcast
export RPC_URL="https://mainnet.gateway.tenderly.co"   # env name only; use private RPC for any real send
bash run.sh                                  # dry-run preflight; no key read, no tx
# Only if on-chain state changes materially (stored USDC >= 5 USDC AND dossier thesis otherwise valid):
# export PRIVATE_KEY="<from your own env>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX248_NO_GO EX248_MODE=SETUP bash submit.sh
# After next 08:00 UTC expiry:  EX248_MODE=SET_EXPIRY EX248_HELPER=<helper> ...
# Next block:                   EX248_MODE=REDEEM     EX248_HELPER=<helper> ...
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX248_MODE`, `EX248_HELPER`.

## Expected dry-run output
Preflight prints chain=1, storedUSDC=847765 (may grow), actualUSDC=847865, fullyPaused=false,
WBTCpricer=`0xFC98...`, then the script warns `EX-248 NO-GO: stored USDC 0.847765 < $5; SETUP guard
reverts at current state`. No transaction, no key read.

## Abort conditions
- chain id != 1; Controller fully or partially paused; stored USDC < 5,000,000 units (helper guard);
  wrong `CONFIRM_BROADCAST`; missing `PRIVATE_KEY` for broadcast; RPC/decode failure; price/pricer
  state changed (WBTC/wstETH/SAMB pricer must remain ManualPricer bot-only for NO-GO gating).
- Fork proof of path/reverts: `../evidence/fork_aevo_fresh_26740814.log` (3 tests PASS, including
  `setWBTCtoChainlink/Uniswap/Manual` reverts, ManualPricer bot-only revert, WBTC collateral
  settlement blocked, and full USDC drain with net +847,765 units gas 2,235,932).

## Private mempool / ordering
Ethereum mainnet: submit via **Flashbots Protect RPC** `REDACTED` or **MEV Blocker**
`https://rpc.mevblocker.io` (or bloXroute/Merkle/Titan) with `forge script ... --broadcast --rpc-url
"$PRIVATE_RPC"` or `cast send --rpc-url "$PRIVATE_RPC" --private-key "$PRIVATE_KEY" ...`. Never
submit the permissionless drain to the public mempool: competitor `0xFA4e...` already holds the
competing oToken `0x462C...` for expiry 1798617600 and can copy/front-run.

## Rollback / exit plan
- `SETUP` is atomic; if it reverts, helper deployment may exist with no state and loss is gas +
  1 micro-USDC only if the pull succeeded before revert (it reverts whole tx, so no USDC moved).
- If `SETUP` and `SET_EXPIRY` succeed, `REDEEM` sends USDC payout directly to owner; no swap needed
  (USDC is already a canonical Ethereum treasury asset). If redeem reverts, oTokens remain in helper
  and `REDEEM` can be retried; after expiry +1, owner can `rescue` stray tokens except locked 1
  micro-USDC until expiry+1. Worst-case loss = gas (~$0.20) + 1 micro-USDC.
