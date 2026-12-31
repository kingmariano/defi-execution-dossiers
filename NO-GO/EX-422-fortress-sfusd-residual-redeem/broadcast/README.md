# EX-422 Fortress sFUSD residual redeemer — guarded execution package (Avalanche C-Chain, chainId 43114)

**Verdict: NO-GO (`no_go`).** This package is complete and reproducible for audit, but **do not execute**: max gross extraction is **$0.10117** (101,194 raw USDC.e), below $5; on-Avalanche net after fresh gas/swap is **$0.03074** at 615,831 gas × 20.00000015 gwei × AVAX $5.718; cross-chain funding fixed cost is **~$0.20+** and exit/repatriation of $0.101 is uneconomic (net to ETH treasury $0). Claim is **30-day delayed** (earliest 2027-01-30T00:20:30Z if burned at pin).

Everything is dry-run by default. No key is required for preflight/fork-sim. Broadcasting requires `CONFIRM_BROADCAST=YES_BROADCAST_EX422` **and** `PRIVATE_KEY` from env **and** `--broadcast`.

## Live targets (pin 104491104, 2026-12-31T00:20:30Z, hash `0xe0290e44...`)

| Role | Address | Live state at pin |
|---|---|---|
| sFUSD (rebasing staked FUSD) | `0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D` | runtime 8,046 B keccak `0xf8d25c25025b1bef96087102b7f326cec73fe66c61202638034d92052ed097b6`; owner `0x57E0...`; claimDelay 2,592,000 s; redemptionFee 10 bps; totalSupply 14,464,424.410895323121317623e18; USDC.e balance **101,194 raw** ($0.10117) |
| FUSD (18 dp) | `0xc6636e205460bE6073b65094422910161d767ef2` | totalSupply 129,430.745159631199889292; cheap on TraderJoe |
| USDC.e (6 dp) | `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664` | residual backing 101,194 raw inside sFUSD |
| TraderJoe Router v1 | `0x60aE616a2155Ee3d9A68541Ba4544862310933d4` | path WAVAX `0xB31f...` -> MIM `0x1309...` -> FUSD; min swap to get 101295295295295296 FUSD = **1,040,093,555,581 wei AVAX** |
| MIM/FUSD pair | `0xc24cda5Fcde3e76f7195B7519a8E36f061c123a3` | reserves 2.610088891613253947 MIM / 600.224791746412261893 FUSD |
| FORT/FUSD pair | `0x4829f7595597eb88fd06e53a882bb6de7c546033` | reserves 198.078357395380926007 FORT / 103,815.494815 FUSD |

Explorer: `https://snowtrace.io/address/0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D` · `https://snowtrace.io/address/0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664`

## Commands (copy-pasteable; env names only)

```bash
cd execution-campaign/reports/EX-422-fortress-sfusd-residual-redeem/broadcast
chmod +x run.sh submit.sh

# 1) Read-only preflight (default dry-run; no key, no tx)
RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./run.sh --stage burn
RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./run.sh --stage claim   # will abort if no burn record/too early

# 2) Local fork simulation at pin 104491104 (burn + warp 30d + claim, 615,831 gas)
RPC_URL="https://api.avax.network/ext/bc/C/rpc" ./run.sh --fork-sim

# 3) Broadcast (NO-GO — do not run; explicit gates, key from env only)
export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
export PRIVATE_KEY="<your 0x key>"
export CONFIRM_BROADCAST="YES_BROADCAST_EX422"
EX422_STAGE=burn  EX422_AVAX_IN=1040093555581 ./run.sh --broadcast   # T0
# wait >= 2,592,000 s; earliest 2027-01-30T00:20:30Z if T0 = pin
EX422_STAGE=claim ./run.sh --broadcast                               # T0+30d
unset PRIVATE_KEY CONFIRM_BROADCAST
```

Env vars: `RPC_URL` (keyless; default `https://api.avax.network/ext/bc/C/rpc`), `EX422_STAGE=burn|claim`, `EX422_AVAX_IN` (default 1040093555581 wei), `SENDER` (optional dry-run), `PRIVATE_KEY` (broadcast only), `CONFIRM_BROADCAST`. Key-bearing RPC URLs refused by `run.sh`.

## Expected output / abort conditions

- Preflight: chain=43114, sFUSD_USDCe_raw=101194, claimDelay=2592000, fee=10, owner=0x57E0...; test quote >=101295295295295296 FUSD; preflight logs no tx signed.
- Fork sim PASS: swap 1,040,093,555,581 wei AVAX -> 101,295,295,295,353,337 FUSD; burn 101,295,295,295,295,296 -> claim 101,194 raw USDC.e; after warp 2,592,002 s claim succeeds, sFUSD USDC.e 101,194 -> 0; pre-delay claim reverts; attacker `withdraw` reverts; gas total **615,831** (5 txs incl intrinsic).
- Aborts if: chain ≠ 43114; sFUSD codehash ≠ `0xf8d25c...`; claimDelay ≠ 2,592,000; redemptionFee ≠ 10; owner ≠ `0x57E0...`; sFUSD USDC.e balance ≠ 101,194 at burn (or <101,194 at claim); router quote < min burn FUSD; sender already has claim timestamp during burn; claim before timestamp+2,592,000; no recorded burn/claim; sender AVAX insufficient (`burn` needs `EX422_AVAX_IN` + 0.012 AVAX gas buffer; `claim` needs 0.002 AVAX).
- Claim maturity: if burned at pin timestamp 1798676430 (2026-12-31T00:20:30Z), earliest claim = **2027-01-30T00:20:30Z** (30 days). Cannot be shortened; background `claimTimestamps[msg.sender]` is non-transferable.

## Private mempool / ordering

Avalanche C-Chain has a public validator mempool; no verified permissionless Flashbots-style private relay was identified. Use an own node/direct trusted RPC (or provider private endpoint via env only). The burn tx is visible and copyable; a copycat can buy cheap FUSD and burn to race the 101,194 USDC.e residual, and the sFUSD owner `0x57E0...` can call `withdraw(USDC.e, amount)` during the 30 days. Worst-case loss on `burn` = 4 tx gas (~528,373 gas = 0.010567 AVAX ≈ $0.0604) + swap 0.00000104 AVAX ($0.000006) ≈ **$0.0604**; if claim later fails, +87,458 gas ≈ $0.010 → total ≈ **$0.0704**. No principal beyond dust.

## Rollback / exit plan

If a copycat/owner drains sFUSD USDC.e during the 30-day delay, `claim` reverts (`sFUSD balance < 101,194` preflight aborts); the burned FUSD/sFUSD is lost (cost ~$0.000006 + gas ~$0.0604) and there is no recovery path. Do not send additional funds. Any leftover FUSD (58,041 raw ≈ 5.8e-14 FUSD) is unsellable dust. If burn succeeds and claim succeeds, 101,194 raw USDC.e arrives; exit on TraderJoe to AVAX only if desired (net on Avalanche ~$0.0307), but cross-chain repatriation to ETH is uneconomic (see evidence/bridge_routes.md).
