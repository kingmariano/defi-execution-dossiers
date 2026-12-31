# EX-346 — ErgoPad fake stake/unstake emission drain — guarded broadcast package (Ergo mainnet, non-EVM)

**Verdict context: NO-GO (`no_go`)** — the immutable ErgoScript bug is live and validated on the exact deployed ErgoTrees at height **1,949,265** (2026-12-30T04:29:36Z): forged `INPUTS(1)`/`INPUTS(2)` rewrites `totalStaked` to 1000; emit+compound pays **18,086,070 base ERGOPAD** to an attacker stake box; immediate unstake (25% penalty) yields **13,565,303 base (135,653.03 ERGOPAD)**, or **18,087,070 base (180,870.70 ERGOPAD)** after 56 days. **But max net at 8-week maturity is only $0.841** (immediate $0.633) at live ERG $0.152451; exit liquidity caps at 5.541 ERG; **Rosen Bridge min fee $10 > gross** and practical min ~64.16 ERG; one-shot, protocol dead. Do NOT broadcast for profit; package is provided for audit/reproducibility.

## Addresses / live state (pin 1,949,265, block `21e69821...95b37c`)
- Stake P2S address `3eiC8ca...` — 428-byte ErgoTree, blake2b256 `25b7486b1a78647ad7d50a287e5e958b4e452a4bc86938c94218d706bc377ff0` (embedded in live stakeState).
- `stakeState` box `fd1a5bcebdae25b307e372b820b216fab517bf5989fe4ff06663e672c40201cc`: 1,000,000 nanoERG; stakeStateNFT 1, stakeToken 999,998,226; R4 `[24514691332,1095,1774,1740595860900,86400000]`.
- `stakePool` box `6ee441934310eb07d9123619bfda18607f6a4b75aeba010a965cb94a9136adab`: 1,000,000; stakePoolNFT 1, **ERGOPAD 18,084,994**; R4 `[29300000]`.
- `emission` box `fe57dcbb79faff6d83e2093c5dabc0b555ae6a460a9cfdf27cec8f8efce57993`: 1,000,000; emissionNFT 1, **ERGOPAD 1,076**; R4 `[26204054477,1094,0,29300000]`.
- Tokens: ERGOPAD `d71693c49a84fbbecd4908c94813b46514b18b67a99952dc1e6e4791556de413` (2 decimals); stakeStateNFT `05cde134...f3125`; stakePoolNFT `0d01f2f0...b212`; emissionNFT `0549ea33...ed59`; stakeTokenID `1028de73...82ee`.
- Exit pools: deep `075dd21b122795343cef8f9e55735a0422a86150683a3d560724effe8e6fcbf1` (272.729188165 ERG / 8,695,398.97 ERGOPAD); shallow `9f9d786ac5cc7cf6048d096a9ce7dad40b18af2a2e6a69eb4c14eec7246524e8` (0.155905 ERG / 5,003.19 ERGOPAD).

## Files
| File | Purpose |
|---|---|
| `run.sh` | Guarded wrapper. Default `--dry-run` runs read-only preflight (no key, no tx). `--simulate` validates the 5-step exact-tree PoC offline. `--sign-dry-run` builds/signs/validates 7 live txs without sending (needs env key). `--broadcast` requires `CONFIRM_BROADCAST=YES_EX346` + `ALLOW_NOGO_EX346=YES` + env key/node. |
| `submit.sh` | Explicit broadcast entrypoint requiring the two env confirmations. |
| `preflight_live.py` | Stdlib-only live preflight: verifies heights/box ids/tokens/registers/script hash, scans ERGOPAD/ERG pools, fetches ERG price, prints net and NO-GO. |
| `tx_plan.json` | Complete 7-step tx/register/token/fee plan, prerequisites, abort conditions, economics. |
| `ergo_poc/` | Rust ergo-lib 0.28 workspace: `src/main.rs` (PoC validator, 5 txs), `src/bin/signer.rs` (chain-native EIP-3 key builder/signer/broadcaster, 7 txs incl helper-token mints, miner fee boxes, validation, optional sequential post + output wait), `Cargo.toml`, `Cargo.lock`. |
| `poc-data/` | Pinned live fixture: stakeState/stakePool/emission/headers/info/stakeTree.hex (used by offline simulation & selftest; signer reads stakeTree fixture after preflight). |
| `../evidence/` | Raw live state, PoC log, signer selftest & live-abort logs, calculations, bridge routes, siblings, dossier reconciliation, negative controls, UNVERIFIED. |

## Exact commands (copy-pasteable; NEVER put keys/mnemonics in files)
```bash
cd execution-campaign/reports/EX-346-ergopad-fake-stake-unstake/broadcast

# 1) Live read-only preflight (default dry-run; no key, no tx)
./run.sh --dry-run
# 2) Offline exact-ErgoTree PoC validation (no key, no tx; uses pinned fixture)
./run.sh --simulate
# 3) Optional live signed dry-run (needs env only; builds/signs/validates 7 txs, sends nothing)
export ATTACKER_MNEMONIC="<local Ergo mnemonic (EIP-3 m/44'/429'/0'/0/0)>"
export ERGO_NODE_URL="http://127.0.0.1:9053"          # your Ergo node; ERGO_NODE_API_KEY optional
# export ERGO_API_URL="https://api.ergoplatform.com/api/v1"
./run.sh --sign-dry-run
# 4) Broadcast (NOT RECOMMENDED: NO-GO; max net $0.84 < $5, bridge min $10)
# export CONFIRM_BROADCAST=YES_EX346 ALLOW_NOGO_EX346=YES
# ./submit.sh --broadcast
```
Expected preflight output (`../evidence/preflight_live.log`):
```
Ergo mainnet height=... stakeState=fd1a5bce... total=[24514691332,1095,1774,1740595860900,86400000] stakeToken=999998226
stakePool=6ee44193... ERGOPAD_base=18084994 emission=fe57dcbb... ERGOPAD_base=1076 total=18086070 (180860.70 ERGOPAD)
pool=075dd21b... ERG=272.729188 ERGOPAD_base=869539897 ...
ERG/USD=~0.1546  exit gross immediate=4.176751 ERG ($0.64 net) 8-week gross=5.540717 ERG ($0.85 net)
NO-GO: max net at 8-week maturity $0.85 (< $5 threshold); immediate net $0.64; Rosen min bridge fee $10 > gross; one-shot drain...
```
Expected `--simulate` tail (`../evidence/poc_run.log`): `STEP 0_stake ... STEP 4_unstake_withdraw: VALID ... EXPLOIT COMPLETE: attacker withdrawn=13565303 units (135653.03 ERGOPAD) penalty_burned=4521767 units; global state total=11212854`.

## Preflight / abort conditions
- Live boxes must have the exact pinned box ids/tokens/registers above; `stakeState` ergoTree must contain hash `25b7486b...77ff0`; live stake tree from node/address must hash to same (checked by preflight/plan).
- Signer aborts unless: node/info & 10 headers fetched; stakeState box id is `fd1a5bce...`; attacker P2PK address has one box with ≥1001 base ERGOPAD; enough no-token P2PK ERG boxes for 7 fees/min values; every signed tx passes `TransactionContext::validate` against live state context.
- Signer prerequisites: attacker EIP-3 address needs ≥1001 base ERGOPAD (10.01 ERGOPAD) in one P2PK box (leftover ≥1 used for fake-unstake key check) and ~0.025 ERG in P2PK boxes for fees/change. Abort if missing.
- No exploits of user principal: 1,774 user stake boxes require per-user key box tokens (unique token IDs in user wallets) and are not touched.

## Private mempool / ordering
**None exists on Ergo.** No Flashbots/MEV-Blocker/builder/private relay; transactions gossip over public P2P node mempools. Mitigation: run your own Ergo node/peer, submit each tx directly to connected peers immediately, monitor mempool/UTXO; a competing searcher/bot could copy the 5-step sequence and steal the tiny emission, but profit is <$1 so economic incentive is minimal. No private inclusion guarantee; wait 56 days for zero-penalty adds state-change risk (someone else can call emit/compound/stake/unstake; signer requires re-fetch/re-verify and recompute).

## Explorer links
- stakeState box: https://ergexplorer.com/boxes/fd1a5bcebdae25b307e372b820b216fab517bf5989fe4ff06663e672c40201cc
- stakePool box: https://ergexplorer.com/boxes/6ee441934310eb07d9123619bfda18607f6a4b75aeba010a965cb94a9136adab
- emission box: https://ergexplorer.com/boxes/fe57dcbb79faff6d83e2093c5dabc0b555ae6a460a9cfdf27cec8f8efce57993
- Deep pool: https://ergexplorer.com/boxes/075dd21b122795343cef8f9e55735a0422a86150683a3d560724effe8e6fcbf1
- API: https://api.ergoplatform.com/api/v1

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Ergo:** Rosen Bridge (Ergo<->Ethereum support per docs.ergoplatform.com/eco/rosen; app.rosen.tech) fee **greater of $10 or 0.5% + network fees**, practical min transfer ~64.16 ERG (~$9.78), ~2h. Exact live quote UNVERIFIED. Fallback CEX ERG withdrawal (KYC, minimum/fee > profit, UNVERIFIED live). All-in min capital from ETH treasury ≈ **$10.01**; on-chain-only dust if already holding ERG ≈ **$0.0039**.
- **Ergo → ETH:** sell ERGOPAD in deep pool → 4.177 ERG immediate / 5.541 ERG after 8 weeks; Rosen ERG→ETH min $10 fee > gross and practical minimum > 5.54 ERG; CEX route fees/minimums also exceed gross. **Cannot economically repatriate; realizable value after exit/bridge = $0 (net before bridge $0.633/$0.841).**
- **Gas token:** ERG native; 0.025 ERG needed on Ergo.

## Rollback / exit plan
- Preflight/simulation/selftest touch no funds/keys. If a live signed dry-run is aborted, nothing is sent.
- If tx M1/M2 lands but later step fails: attacker retains helper-token boxes/change (dust ~0.001–0.002 ERG), no protocol state change yet; abandon or rebuild from current live boxes. If S1 lands (state total rewritten to 1000) but emit/compound fails: state is corrupted (state total=1000) and remaining pool/emission ERGOPAD still sits in protocol boxes; the first person to run emit+compound can claim ~18,086,070 base, so this is a public race — do not partially execute. If S4 lands, attacker receives 13,565,303 base ERGOPAD (~$0.64).
- Worst-case loss: 7 tx fees + locked helper box dust ≈ **0.025 ERG ($0.0038)** on Ergo; if bridged from ETH via Rosen, **$10+ fee** is spent/locked and unrecoverable (dominates any upside). No user principal or approvals involved.
