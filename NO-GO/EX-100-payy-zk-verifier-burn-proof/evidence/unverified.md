# EX-100 UNVERIFIED items / limitations

1. **Off-chain prover/validator service state**: no on-chain log proves why settlement stopped; inference
   is from zero `RollupVerified` logs after block 26,046,439 and zero proxy logs after block 26,058,633
   through fresh pin 26,702,791. Whether Payy's prover service resumes, accepts attacker-supplied forged
   proofs, or is permanently shut down is off-chain/operational and UNVERIFIED.
2. **Fresh invalid proof not rebuilt**: the known-positive is the Sep-24-2026 on-chain exploit
   (`0xf43a...`, `0xda88...`, 1,918,792.198148 USDC direct paid to attacker, 1,918,793.198148 USDC
   gross including 1 USDC burn). Replicating a new valid-to-the-buggy-verifier Noir/Barretenberg proof
   requires the pre-fix prover/circuit toolchain; this was not built. Soundness flaw evidence is the
   historical accepted invalid proof plus unchanged verifier codehash at fresh pin.
3. **Bytecode at historical exploit block not independently re-read**: RPC endpoints available for
   historical eth_getCode were rate-limited/returned empty; dossier states impl/verifier hashes match
   fresh values, both are non-proxy contracts deployed before the exploit (verifier block 25,101,626),
   and fresh pin code hashes match exactly (impl `0x4d0ae128...`, verifier `0xda23a6ab...`,
   proxy `0x8568655f...`).
4. **Conditional gas cost** if a prover path existed is estimated (~$0.5-2 at 0.1045 gwei for a
   1,000-message proof tx), not measured from a live verifyRollup execution.
5. **Legacy Polygon rollups** balances were read live at Polygon block 99,627,451; implementations and
   owners were mapped in addresses/payy.json but their individual verifier soundness/prover liveness
   was not re-tested.
6. **Safe owner intentions** (2/4 Safe `0x230Dfb...`, no timelock) and possible unannounced upgrade or
   verifier removal are off-chain trust assumptions.
