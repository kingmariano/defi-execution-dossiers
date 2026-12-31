# EX-336 broadcast package — Lens Protocol LensNativePaymentHelper native GHO sweep

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> Fresh Lens Chain pin **6621689** (2026-12-30T03:04:05Z, block hash
> `0x377ea411cea90bf9a2aacd847146eecb5f1a44db71a6d1568e32d77e7a5e0dfb`):
> `LensNativePaymentHelper` proxy `0x1cCf0A481e3824E271C4b89a79E00c838D4A465B`
> (implementation `0xf14155b9F77E2302A8a849038B94891F98909C7b`, admin
> `0xaAFa8246dE0ae0e7b81125db325e9B39BED43B49`) holds **0.03 native GHO**
> (`30,000,000,000,000,000` wei). Any caller can call `refundNative(existingPayout)`
> and sweep the entire balance to an existing/accepting Lens Chain account.
> At live GHO **$0.998814** the gross is **$0.029964**; conservative gas
> (194,202 gas × 2.7712 gwei = 0.000538 GHO ≈ $0.000538) leaves **$0.029427**
> on Lens Chain. This is ~170× below the $5 floor; the balance is a one-shot
> residual (constant 0.03 GHO since at least block 6586860, no accrual stream);
> and ETH↔Lens bridging/finalization costs exceed the gross, so treasury net is
> **≤ $0**. Supplied so the path is auditable/reproducible; broadcast is
> double-gated and explicitly discouraged.

## Addresses / chain (Lens Chain mainnet, chain id 232, native gas token GHO)

| Role | Address |
|---|---|
| LensNativePaymentHelper proxy (target) | `0x1cCf0A481e3824E271C4b89a79E00c838D4A465B` |
| Implementation (EIP-1967 slot `0x360894...bbc`) | `0xf14155b9F77E2302A8a849038B94891F98909C7b` |
| Proxy admin (EOA) | `0xaAFa8246dE0ae0e7b81125db325e9B39BED43B49` |
| Native GHO system token | `0x000000000000000000000000000000000000800A` |
| L1 base token / Lens Wrapped GHO (LGHO) | `0x1ff1dC3Cb9eeDbC6Eb2d99C03b30A05cA625fB5a` (Ethereum) |
| L1 Shared Bridge / L1AssetRouter | `0x8829AD80E425C646DAB305381ff105169FeECe56` (Ethereum) |
| L1NativeTokenVault | `0xbeD1EB542f9a5A6419Ff3deb921A372681111f6` (Ethereum) |
| L2 shared bridge (Lens) | `0x0000000000000000000000000000000000010003` |
| Lens L2 legacy shared bridge | `0x8116A750e2091B2ba0D94223e7b20a6A65A279f4` |
| Lens Bridge UI | https://lens.xyz/bridge |

Explorer: https://explorer.lens.xyz/address/0x1cCf0A481e3824E271C4b89a79E00c838D4A465B ·
https://explorer.lens.xyz/address/0xf14155b9F77E2302A8a849038B94891F98909C7b

## Files

- `foundry.toml` — standalone solc 0.8.26 config (no vendored libs).
- `script/Sweep.s.sol` — no-dependency Foundry script with `vm.startBroadcast(PRIVATE_KEY)`;
  reads `PRIVATE_KEY` and `RPC_URL` from env, derives payout = signer EOA, re-checks
  proxy impl slot + helper balance == 0.03 GHO, then calls `refundNative(signer)`.
  **Note:** Lens Chain is a ZKsync zkEVM; plain Foundry/revm cannot correctly execute
  zkEVM bytecode in a local fork. `run.sh --dry-run` therefore uses RPC-native `cast call`
  / `cast estimate` (which the node executes on zkEVM); broadcast runs this script with
  `--skip-simulation --legacy` after the RPC preflight, or use foundry-zksync.
- `run.sh` — guarded runner; default `--dry-run` (RPC-native eth_call simulation, no key);
  `status` read-only; `--broadcast` requires double acknowledgement + `PRIVATE_KEY` + `PRIVATE_RPC_URL`.
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `unsigned_tx.json` — unsigned calldata template (no key, nonce, signature or gas fields).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/dry-run | Lens Chain RPC (chain id 232), read via env only |
| `PRIVATE_KEY` | `--broadcast` only | Signer key (0x hex) from env only; must be unset for `--dry-run` |
| `PRIVATE_RPC_URL` | `--broadcast` only | Own/private Lens Chain RPC/operator endpoint (chain id 232) |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must equal `YES_I_UNDERSTAND` |
| `ACKNOWLEDGE_NO_GO` | `--broadcast` only | Must equal `YES_I_UNDERSTAND_NET_0_03_USD` |

No key, mnemonic, or key-bearing RPC URL is stored in this package.

## Exact commands

```sh
cd execution-campaign/reports/EX-336-lens-protocol-nativehelper-sweep/broadcast
export RPC_URL="<lens-chain-rpc>"          # env name only; chain id 232
./run.sh status                            # read-only preflight, no key
./run.sh --dry-run                         # RPC eth_call simulation, no key, no broadcast

# NOT RECOMMENDED (NO-GO; double-gated):
export PRIVATE_KEY="<signer-key-in-env>"
export PRIVATE_RPC_URL="<own-private-lens-rpc-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NET_0_03_USD"
./run.sh --broadcast
```

## Expected output (live check at block 6621795)

```
EX-336 preflight (NO-GO): chain=232 block=6621795 helper=0x1cCf0A481e3824E271C4b89a79E00c838D4A465B
  codehash=0xe2ac9a36a68378a8554c4f33cb15a04358a2a5c8fdfff0538059521137e6406d impl=0xf14155b9f77e2302a8a849038b94891f98909c7b balance=30000000000000000 wei (0.03 GHO)
DRY-RUN RPC-native simulation only (no key, no broadcast; Lens is zkEVM so plain forge/revm cannot execute its bytecode):
  eth_call refundNative(0x1111...) from 0xBEEF => 0x
  eth_call refundNative(0xBEEF) (fresh/non-existing recipient) => reverts (expected FailedToTransferNative 0x5a4ddf18)
  eth_estimateGas(from existing EOA 0xf129...) => 194202 gas
  gas price => 2771200583 wei
  expected payout => 0.03 GHO (~$0.029964); upper-bound gas fee => 0.000538 GHO (~$0.000538); net => ~$0.02943 < $5
```

## Preflight checks and abort conditions

1. `RPC_URL` unset or chain id ≠ 232.
2. Helper proxy codehash ≠ `0xe2ac9a36a68378a8554c4f33cb15a04358a2a5c8fdfff0538059521137e6406d`
   (proxy upgraded/changed).
3. EIP-1967 implementation slot ≠ `0xf14155b9F77E2302A8a849038B94891F98909C7b`.
4. Helper balance ≠ `30000000000000000` wei (0.03 GHO) — state changed; re-derive economics.
5. `PRIVATE_KEY` set during `--dry-run`.
6. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND`,
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD`, `PRIVATE_KEY`, or `PRIVATE_RPC_URL`;
   or private RPC chain id ≠ 232.
7. Payout must be an existing/accepting account on Lens Chain. Fresh uninitialized
   addresses revert `FailedToTransferNative` (`0x5a4ddf18`); verified good recipients:
   `0x1111…1111`, `0x1234…7890`, contract `0xf456…194b`; `0x000…bEEF` reverts.
8. Forge simulation/send failure (RPC rejection, gas price spike, nonce/key issue).

## Economics / cross-chain (ETH treasury)

- Gross: 0.03 GHO × $0.998814 = **$0.029964**.
- Gas upper bound: 194,202 × 2,771,200,583 wei = 538,172,695,619,766 wei =
  0.000538 GHO ≈ **$0.000538** → net on Lens **~$0.029427**. Historical refund tx
  gasUsed was 81,329 (fee ~0.000225 GHO, net ~$0.029739); either way ~$0.0294–$0.0297.
- **ETH → Lens:** acquire GHO on Ethereum (DEX/Curve, e.g. GHO/USDC), wrap to LGHO
  `0x1ff1dC3Cb9eeDbC6Eb2d99C03b30A05cA625fB5a`, deposit via ZKsync Shared Bridge
  L1AssetRouter `0x8829AD80E425C646DAB305381ff105169FeECe56` / L1NativeTokenVault
  `0xbeD1EB542f9a5A6419Ff3deb921A372681111f6` to receive native GHO on Lens; fallback
  official Lens Bridge UI (`lens.xyz/bridge`) or Across/Gas.zip route. Multiple L1/L2
  txs + GHO acquisition slippage/price impact exceed the $0.0299 gross; fresh bridge
  quote UNVERIFIED (Across `/chains` API read on 2026-12-30 did not list chain 232).
- **Lens → ETH:** withdraw native GHO via L2 shared bridge `0x…10003` (legacy
  `0x8116A750e2091B2ba0D94223e7b20a6A65A279f4`) → L1AssetRouter `0x8829AD80…` →
  LGHO `0x1ff1…fB5a` → unwrap/swap to ETH. Requires L2 tx + L1 finalization tx and
  hours of ZK batch/proof finality (fast bridge fee extra). Costs exceed $0.03 gross;
  net repatriated to ETH treasury **≤ $0**.
- **Gas-token acquisition:** GHO is the native Lens gas token; must be bridged as above.
  Even a tiny amount needs an L1 deposit tx plus GHO DEX acquisition; fixed cost dominates.
- **Funding/lockup:** on-chain minimum is gas only (~0.000538 GHO ≈ $0.000538). No
  principal, no approval, no lock. From an ETH treasury, practical all-in min >$1–$2,
  which is >170× the gross.

## Private mempool / ordering

Lens Chain is a ZK Stack L2; no public Flashbots Protect/MEV Blocker relay is known for
Lens. Submit via your own/operator RPC (`PRIVATE_RPC_URL`) or direct sequencer endpoint.
Command:

```sh
CONFIRM_BROADCAST=YES_I_UNDERSTAND \
ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD \
PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="$PRIVATE_RPC_URL" \
./run.sh --broadcast
```

Never put keys/URLs in files. The target call is permissionless and the 0.03 GHO balance is
public, so a copycat watching the mempool can replicate `refundNative(payout)` and take the
dust first. It is a single atomic transaction; worst case is lost gas ~$0.00054.

## Rollback / exit plan

Single transaction; no partial state, no approvals, no lock. If the tx reverts, gas spent
is at most ~0.00054 GHO and helper state is unchanged. If it lands, the payout EOA (signer)
receives 0.03 GHO; there is nothing to roll back. Do not bridge 0.03 GHO to Ethereum (cost
exceeds value). Optional exit is hold/spend GHO on Lens as gas.
