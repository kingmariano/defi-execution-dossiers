# EX-384 — Basenames — Base — NO-GO conditional broadcast package

**Verdict:** NO-GO · **Category:** no_go · **Confidence:** HIGH (eligibility gate and exit verified)
**Pin:** Base block 77120635 (`0x88f325a3f5f5a250bf997a097de3e84118e1c2b353d7aaf13ed611761d283825`, 2026-12-30T07:08:22Z)

This package is provided for auditability/reproduction only. Never broadcast it from this workspace.

## What is live

- `BaseRegistrar` **0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a** (note: dossier text had a typo missing `A4`; this is the correct deployed address) still has `controllers(0xd3e6...) = true`.
- `EARegistrarController` **0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA** still uses old `ExponentialPremiumPriceOracle` **0x46114792Cc08Baf79006f25Ec9eE23AC64e119ca** with `startPremium=0`, `endValue=0`.
- Its only active discount is key `0xf5f55dcafd77c74cf5ff621cd6531daacd008302c7462bf9e7cda1cf2df6ed42`, discount `0.001 ETH`, validator `CBIdDiscountValidator` **0x6E89d99643DB1223697C77A9F8B2Cb07E898e743**, current root `0x6e991f8bf610d9b4bf3f711184fb8fd32c459b2fdbf4a4b7082ff1c9d1771685`.
- Live available name example **`cliche`** (expiry `1790832835`, `isAvailable=true`, 5,667 s after grace ends at pin): active URC oracle quote = **95.556378720998221588 ETH**; EA discounted price = **0 wei**.
- **Blocker:** EA only exposes `discountedRegister`; `CBIdDiscountValidator.isValidDiscountRegistration(claimer, validationData)` verifies `MerkleProofLib.verify(proof, root, keccak256(abi.encodePacked(claimer)))`. The historical proof in the dossier validates **false** at the current root; no attacker-controlled leaf/proof exists; proof is an off-chain eligibility credential (cb.id prior to 2024-08-09 / Coinbase verification snapshot, one use per address).
- **Exit:** The reward is a Basenames ERC-721 name, not ETH. OpenSea snapshot: floor 0.00001 ETH (~$0.016), 24h volume $0.02, 3.46M supply, 1,262 listed; no observable bid for `cliche`; realizable value is ~$0 (at best a few cents), so the ~95.56 ETH "avoided premium" is not cash.

## Files

- `script/DiscountedRegister.s.sol` — full preflight + `EA.discountedRegister` call. It reverts unless `MERKLE_PROOF` is valid for `ATTACKER_ADDRESS` at the live root; intentionally fails today.
- `run.sh` — default `dry-run` is build + read-only preflight; `simulate` and `--broadcast` require proof.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES`, `PRIVATE_KEY`, `MERKLE_PROOF` are all set.
- `unsigned_tx.json` — example unsigned tx skeleton (empty proof; will revert).
- `../evidence/` — raw Base reads, fork tests, eligibility/market calculations.

## Commands (read-only by default)

```bash
export BASE_RPC_URL=...                 # Base mainnet RPC
export ATTACKER_ADDRESS=0x...           # only needed for simulate/broadcast
# Dry run (no key, no signing, no broadcast)
bash run.sh dry-run

# Simulate ONLY if you independently hold a valid current-root proof:
NAME=cliche MERKLE_PROOF=0x... bash run.sh simulate

# Broadcast is intentionally blocked by NO-GO + explicit env gates:
# CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES PRIVATE_KEY=... MERKLE_PROOF=0x... \
#   PRIVATE_RPC_URL=https://base.merkle.io bash submit.sh
```

## Preflight / abort conditions

- Abort if `controllers(EA) != true`, `EA.prices() != 0x461147...`, discount inactive/validator changed, `isAvailable(name) != true`, `price != 0`, or `isValidDiscountRegistration(attacker, proof) != true`.
- Abort if you do not personally hold a valid proof for the exact `ATTACKER_ADDRESS` leaf: do not attempt to reuse another address's proof; `msg.sender` is the leaf and `discountedRegistrants[msg.sender]` is set after one use.
- Use a private Base RPC (`https://base.merkle.io` or bloXroute Base Protect) via `PRIVATE_RPC_URL`; never submit to a public mempool. `run.sh`/`submit.sh` read keys only from env and never print them.

## Rollback / exit

- If the transaction lands, you own the name NFT; there is no on-chain redemption to ETH. Transfer/sell requires a buyer (namesonbase.com 5% fee, OpenSea); floor is ~0.00001 ETH and no bid for `cliche` is observable. If the tx reverts (expected without proof), only Base gas is lost (~250k gas * 0.006 gwei ≈ $0.0000024).

## Explorer links

- BaseRegistrar: `https://basescan.org/address/0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a`
- EARegistrarController: `https://basescan.org/address/0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA`
- CBIdDiscountValidator: `https://basescan.org/address/0x6E89d99643DB1223697C77A9F8B2Cb07E898e743`
