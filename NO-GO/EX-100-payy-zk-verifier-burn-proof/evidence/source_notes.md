# EX-100 source / selector notes (verified Etherscan V2 source, solc 0.8.20, optimizer 200)

- Implementation `0x7d8837b547F4FEa0053571CB149e845FC58e9B2D` (`RollupV1`, 12,734 B, codehash
  `0x4d0ae128df2dcaae123f8802479fc3c4fcd4563b4caedb1ac14759f165323b73`).
- Proxy `0x367C1eAF14AA06b78ce76bd0243297de79d85270` (EIP-1967, 806 B, codehash
  `0x8568655fd9a85715edcfd5cc750e5c80aab3c5e1215677003f56f2d85cc4b8da`); implementation slot
  `0x360894...bbc` -> 0x7d88...; admin slot `0xb53127...103` -> 0xfe455bacaf1968f1ae6a322b8ffbe56840e2f590;
  admin owner = Safe `0x230Dfb03F078B0d5E705F4624fCC915f3126B40f` (2-of-4 Safe, no timelock).
- `verifyRollup(uint256 height, bytes32 verificationKeyHash, bytes aggrProof, bytes32[] publicInputs,
  bytes32 otherHashFromBlockHash, Signature[] signatures)` selector `0xb8cdbd27` has modifier
  `onlyProver` -> `require(provers[msg.sender] == 1, "You are not a prover")`. It calls
  `verifyRootHash(oldRoot)`, no-op `verifyCommitHash(commitHash)` ("Placeholder for asserting the
  commit hash is stored on Celestia"), `verifyValidatorSignatures(newRoot,height,otherHash,signatures)`
  (quorum = validators.length*2/3+1 = 1 for single validator `0x41582701CB3117680687Df80bD5a2ca971bDA964`),
  then loops `verifyMessages` and calls `zkVerifiers[key].verifier.verify(aggrProof, publicInputs)`,
  updates `rootHash`/`blockHeight`, emits `RollupVerified`.
- `verifyBurn` (inside `verifyAllMessages`) reads `kind==3`, `note_kind`, `value`, `hash`,
  `burn_addr=bytes32ToAddress(messages[i+4])`, resolves token = `tokens[note_kind]` (USDC) and calls
  `executeBurn` -> `token.call(transfer(burn_addr, value))`, emits `Burned`.
- Prover-only state-changing entry is `verifyRollup`; admin (`onlyOwner`): `addProver`,
  `removeProver`, `addZkVerifier`, `removeZkVerifier`, `setRoot`, `setValidators`,
  `addBurnSubstitutor`, `removeBurnSubstitutor`, `addToken`; `substituteBurn` is
  `onlyBurnSubstitutor`; `mint` pulls USDC from caller; `mintWithAuthorization` needs victim EIP-712
  authorization + `receiveWithAuthorization`; `initialize` protected by OZ `initializer` and
  constructor `_disableInitializers()`.
- Live state fresh pin 26,702,791: version 2, blockHeight 33,216,759, root
  `0x0a02e932ec73cc74a38dc6437e1bc19c81cf7e88906f6553e0a8f4a500797a02`, owner Safe, `zkVerifierKeys(0)`
  = `0x0701c58c...`, `getZkVerifier(key)` = (`0x14DACD...`, 1000), USDC balanceOf(proxy) = 710,762,302
  (710.762302 USDC).
- Gate probe from unprivileged `0x...bEEF`: `verifyRollup` with empty proof/publicInputs/signatures
  reverts `You are not a prover` (raw JSON in `gate_revert_proof.json`; `cast call` output in
  `gate_cast_revert.log`); forge dry-run reproduces (`gate_probe_dryrun.log`).
