# Payy — unpatched ZK verifier soundness bug still guards 710.76 USDC in the paused rollup bridge

- **Slug:** `payy` (queue rank 916, wave 19 agent 8)
- **Protocol / category / track:** Payy — `Privacy` / `privacy-ai` (ZK rollup USDC bridge)
- **Chains:** Ethereum mainnet (current production rollup); legacy deployments on Ethereum and Polygon are dormant (see below)
- **Verdict:** **EXTRACTABLE — confidence HIGH, conditional on resumption of batch settlement (prover/validator service)**. Not executable at this block while the network is paused; the root-cause contract code, enabled verifier, and bridge funds are all still live and unpatched.
- **Pinned block:** Ethereum **26,693,702** (2026-12-23; timestamp 1798036355)
- **EX ID:** not assigned by agent (parent assigns from EX-01)
- **Historical known-positive:** **Sep 24 2026 exploit, 1,918,793.198148 USDC gross drained** (`0xAa4985dBDaBfACa344237D40F7E06C4a0BB57E70` received 1,918,792.198148 USDC across two `verifyRollup` transactions)

## Addresses (Ethereum mainnet, chain id 1)

| Role | Address | Evidence at pinned block |
|---|---|---|
| Rollup proxy (current) | `0x367C1eAF14AA06b78ce76bd0243297de79d85270` | EIP-1967 proxy, 806 B runtime, hash `0x8568655f…`; owner Safe `0x230Dfb03…`; admin `0xfe455bac…` |
| Implementation `RollupV1` | `0x7d8837b547f4fea0053571cb149e845fc58e9b2d` | 12,734 B, hash `0x4d0ae128…`; verified source `contracts/rollup3/RollupV1.sol`, solc 0.8.20; same code hash as old impl `0x89b1d6cf…` |
| USDC | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` | Bridge balance **710.762302 USDC** (`710,762,302` units) |
| Enabled ZK verifier key | `0x0701c58cb73e870b8da74294bb1a820e346546e4d3cdca393aa84d3716d3787c` | `zkVerifierKeys[0]`; `getZkVerifier` returns `0x14DACD…`, messages_length **1000** |
| ZK verifier (HonkVerifier) | `0x14DACD534ddc676601B27f41Eb541a7951524a2F` | 23,661 B, hash `0xda23a6ab…`; deployed block 25,101,626; still mapped/enabled at pin |
| Removed old verifier | `0xb553c325959c8615d9018f00906aec3799b94200` | Added block 25,101,230; replaced under the same key at 25,101,717; key `0x122d2ac7…` verifier removed at 25,101,297 (old verifier `0x69b820ac…` on the test bridge) |
| Owner (2/4 Safe) | `0x230Dfb03F078B0d5E705F4624fCC915f3126B40f` | threshold 2, 4 owners; owns proxy-admin `0xfe455bac…` |
| Proxy admin | `0xfe455bacaf1968f1ae6a322b8ffbe56840e2f590` | 981 B; `owner()` = Safe above; only owner can add/remove prover/verifier, set root/validators/upgrade |
| Prover (from `initialize` calldata) | `0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38` | `provers[msg.sender]==1` gate on `verifyRollup`; no ProverAdded/Removed events since creation |
| Initial validator set | `0x41582701CB3117680687Df80bD5a2ca971bDA964` | array length 1 at `validFrom=0`; `minValidators = 1*2/3+1 = 1` ECDSA signature over `Payy` domain |

State at pin: `version()=2`, `blockHeight()=33,216,759`, `currentRootHash()=0x0a02e932ec73cc74a38dc6437e1bc19c81cf7e88906f6553e0a8f4a500797a02`. Upgraded only once (deployment block 24,475,975); no VerifierAdded/Removed or Upgraded event after the exploit.

## Root cause

`RollupV1.verifyRollup()` accepts an aggregated Noir proof, checks the old root, validator signatures, and then calls:

`zkVerifiers[verificationKeyHash].verifier.verify(aggrProof, publicInputs)`

Messages of `kind == 3` are passed to `verifyBurn()` which calls `executeBurn(token, burn_addr, value, false)` and transfers USDC **from the bridge** to the caller-supplied `burn_addr` (low 20 bytes of `publicInputs[i+4]`). `verifyCommitHash()` is an empty placeholder (`// Placeholder for asserting the commit hash is stored on Celestia`), so the only soundness barrier for a burn message is the verifier proof.

The deployed verifier (`0x14DACD…`, key `0x0701c58c…`, 1000 messages) is the older Noir/Barretenberg verifier. Per the Sep-24-2026 incident postmortems (Certora, Unchained, Payy X postmortem), a prover/verifier soundness flaw (small-subgroup / forged IPA check in the deployed Barretenberg verifier; fixed upstream in May 2026) lets a crafted invalid burn proof pass. Payy's postmortem says the keys were **not** compromised. The vulnerable verifier and `RollupV1` implementation were never replaced after the exploit.

`verifyRollup` is protected by `onlyProver`, and burn payment occurs only inside it. `mint`, `mintWithAuthorization`, `substituteBurn` and the admin functions cannot call the verifier or move bridge USDC to an attacker:
- `mint` pulls USDC from the caller;
- `mintWithAuthorization` requires the victim's EIP-712 signature plus USDC `receiveWithAuthorization`;
- `substituteBurn` is `onlyBurnSubstitutor` and transfers the substitutor's own USDC, paying the original burn recipient;
- `verifyRollup` is the sole USDC payout routine and is `onlyProver` (prover mapping is private; `addProver` onlyOwner Safe).

## Historical exploit (known-positive proof, public on-chain)

Prover EOA `0x5343…` submitted two `verifyRollup` transactions on Ethereum:

| Tx | ETH block | Rollup height | New root | USDC sent to `0xAa4985…` |
|---|---:|---:|---|---:|
| `0xf43abdac5422087f645d77923eb1c825178bff3eb86d17d40fa18d89701e1814` | 26,044,909 | 33,198,253 | `0x27bfc613…` | 1,828,589.378132 |
| `0xda88fb9273c703a4d2647c744362f58b6db4e104d7a203a75d4b67e3d54858c8` | 26,046,439 | 33,216,759 | `0x0a02e932…` | 90,202.820016 |

Direct attacker receipts total **1,918,792.198148 USDC**; including the 1.000000 USDC burn to `0x7c7e3fd8…`, reported gross loss is **1,918,793.198148 USDC**. Both transactions were normal `eth_call`/`verifyRollup` calls from the authorized prover (no key compromise) carrying forged burn messages whose proof was accepted by the deployed verifier. The attacker contract/address `0xAa4985dBDaBfACa344237D40F7E06C4a0BB57E70` is the recipient used in the burn messages. Last `RollupVerified` events are exactly these two blocks; no `RollupVerified` event exists after block 26,046,439.

## Current state and why the verdict is conditional (not currently executable)

- At pin (block 26,693,702), the bridge still holds **710.762302 USDC**, and `blockHeight` / `currentRootHash` are unchanged from the second exploit transaction (height 33,216,759; root `0x0a02e932…`). The verifier `0x14DACD…` remains enabled under `zkVerifierKeys[0]`.
- After the two exploit blocks, the proxy emitted only 16 `Burned` and 2 `MintAdded` logs in blocks 26,046,479–26,046,715 (cleanup / immediate fallout) and **zero logs from block 26,500,000 through 26,693,702**. No prover transactions, upgrades, verifier changes, or settlements have occurred since.
- The only on-chain path to move the remaining USDC is `verifyRollup`, which requires `provers[msg.sender]==1` (only `0x5343…` was set at initialization; no Add/Remove events) and a valid validator signature (single validator `0x415827…`). The owner Safe (2/4, no timelock) is the only account that can add a prover/verifier or upgrade.
- **Blocker now:** Payy's batch settlement/prover service is offline/paused; there is no permissionless entry point into `verifyRollup`. The Sep-24 path was executed by the prover on the attacker's behalf: an attacker submits the forged burn proof to the normal prover service, which then calls `verifyRollup`. That service accepted the forged proof because the verifier is unsound. The same condition reoccurs when the prover/validator resumes settlement (or if any prover is induced to include an attacker-supplied proof), as long as the old verifier remains enabled.
- Note that raw replay of the historical tx calldata is blocked by `oldRoot == rootHash` and `height > blockHeight`; a **new** forged batch/proof proves the same verifier soundness flaw at a height above 33,216,759. The feasibility of producing such a proof is established by the Sep-24 exploit and the unchanged verifier.

### Path once settlement resumes (conditional)

1. Attacker constructs a burn batch (`kind=3`, `note_kind=USDC` note kind, chosen `value`, `burn_addr=attacker`) and an invalid aggregated proof accepted by the deployed `0x14DACD…` verifier for `oldRoot = 0x0a02…` and `height > 33,216,759`.
2. Attacker submits the batch/proof to the Payy prover/withdrawal service (the same unprivileged submission flow used in the Sep-24 exploit; no owner/prover key needed).
3. Prover calls `verifyRollup(height, 0x0701c58c…, aggrProof, publicInputs, otherHash, signatures)` with the required validator signature(s).
4. `verifyBurn` calls `executeBurn(USDC, attacker, burn_hash, value, false)` (via `USDC.transfer`) from the bridge's USDC balance; `verifyRollup` sets the new root; `RollupVerified` is emitted.
5. Attacker repeats a final burn for the remaining bridge USDC balance (**710.762302 USDC** at pin) minus dust/gas; net positive after small Ethereum gas.

**Before/after state (conditional):** bridge USDC 710,762,302 units → 0; attacker USDC +710.762302; `blockHeight` advances, root updates to attacker-supplied root; no USDC is returned to users. Gas on Ethereum is ~$5–$20 per tx; no flash loan or capital lockup is required.

**Economics:** up to **~$710.76** remaining at risk in the production Ethereum bridge (plus legacy 1.083428 USDC in the dormant Ethereum test bridge and 608.299222 USDC across 14 dormant Polygon old-rollup proxies). Historical realized loss was $1.919M, 3+ orders of magnitude above gas. Risk is not economic; it is purely the operational pause and the privileged prover/validator gate.

## PoC / reproduction

- Historical PoC transactions are public and need no rebuild:
  - `ethereum` block 26,044,909: `0xf43abdac5422087f645d77923eb1c825178bff3eb86d17d40fa18d89701e1814` (prover `0x5343…` → proxy; Burned logs to `0xAa4985…`; `RollupVerified(33198253, 0x27bfc613…)`).
  - `ethereum` block 26,046,439: `0xda88fb9273c703a4d2647c744362f58b6db4e104d7a203a75d4b67e3d54858c8` (Burned log 90,202.820016 USDC to `0xAa4985…`; `RollupVerified(33216759, 0x0a02e932…)`).
  - Verify with `eth_getLogs` on `0x367C…` (topic `RollupVerified` `0x401f7964…`, `Burned` `0x25bab1ec…`) and USDC `Transfer` logs (`0xddf252ad…`) for the two blocks.
- Current-state reproduction (read-only): `getZkVerifier(0x0701c58c…)` → (`0x14DACD…`, 1000); `zkVerifierKeys(0)` → key; `blockHeight()` → 33,216,759; `currentRootHash()` → `0x0a02…`; USDC `balanceOf(0x367C…)` → 710,762,302; `getValidatorSets(0)` → `[0x415827…]`, validFrom 0.
- A full fresh forged-proof PoC would require rebuilding the pre-fix Barretenberg/Noir prover and circuit to reproduce the accepted invalid IPA proof; the known-positive historical transactions are the executed reproduction (and are bytecode/implementation-identical at pin: implementation hash `0x4d0ae128…`, verifier hash `0xda23a6ab…`, both unchanged since before the exploit).

## Residual / secondary deployments

- **Old Ethereum test rollup** `0x883ff65e5ac46fc2c25a4e4ea901bf7e7f6c1705` (impl `0x89b1d6cf…`, same `RollupV1` code hash `0x4d0ae128…`), owner/deployer EOA `0x6B96…`, verifier `0x69b820ac…` key `0x122d2ac7…`, blockHeight 5,987,990, **1.083428 USDC** at pin. Its owner is the deployer EOA; verifier is an older 23,661-byte contract. It is dormant; not counted in the primary conditional path.
- **Polygon legacy rollups:** 35 `TransparentUpgradeableProxy` rollups created by deployer `0x6B96…` (details in `addresses/payy.json` lineage). 14 hold a total of **608.299222 USDC** (native Polygon USDC `0x3c499c54…`) — balances unchanged at Polygon block 99,553,671 from the earlier scan; owners are deployer EOA `0x6B96…` and 1/1 Safes controlled by it, with older implementations (versions 1/5/6) and older verifiers (e.g., `0x69b820ac…` on the earliest). No recent settlement activity; not included in the primary bug path.
- **Polygon deployer lineage:** deployer `0x6B96F1A8D65eDe8AD688716078B3DD79f9BD7323` created 309 contracts on Polygon (269 with runtime code; 35 are rollup proxies), with 150 distinct runtime-code clusters including the Rollup implementation families and verifier families. Ethereum deployer created 10 contracts between blocks 24,434,203 and 24,475,977 (see `addresses/payy.json` and `waves/wave_19/work/payy/evidence/polygon_creation_clusters.json`). New verifier `0x14DACD…` was deployed by a separate deployer `0x0e55252d…` at block 25,101,626 (also created helper `0xa3006aa8…` at 25,101,625).
- No other chains are claimed by DefiLlama or found in the repo/docs. `mint` deposits can still be made permissionlessly, but no RollupVerified/burn payouts are possible without the prover.

## Risks / caveats

- **Conditionality:** while the prover/validator are offline and `verifyRollup` remains `onlyProver`, an ordinary unprivileged EOA cannot call `verifyRollup` directly. The dossier is therefore conditional on resumption of Payy batch settlement or acceptance of an attacker proof by the prover service. If Payy never resumes, funds are effectively frozen (not extractable by an unprivileged actor).
- If the owner Safe (2/4, no timelock) removes the verifier or upgrades `RollupV1` before settlement resumes, the path is closed. No on-chain evidence of such remediation exists at pin.
- The verifier was compiled by solc 0.8.29 at block 25,101,626; the exploit occurred ~10 months later; no `VerifierRemoved`/`VerifierAdded` event followed the exploit, so the same code remains the only accepted verification key.
- Confidence is HIGH that the verifier soundness flaw exists and is deployed (proven by the historical exploit and unchanged code hash); confidence in when/if the prover resumes is operational, outside on-chain observability.

## Sources

- Payy postmortem / incident coverage: `https://www.certora.com/blog/payy-exploit-forged-zk-proof-attack`; `https://unchainedcrypto.com/payy-rules-out-a-compromised-key-in-1-92-million-drain-of-users-deposits`; Payy X/Notion exploit postmortem (linked in coverage).
- Source code: Etherscan V2 verified `contracts/rollup3/RollupV1.sol` for `0x7d8837b547f4fea0053571cb149e845fc58e9b2d` (RollupV1, solc 0.8.20); `polybase/payy` GitHub repository (`next`, `ff-0.13` branches) for older Rollup families.
- Audits: Cantina Managed “Payy ZK Rollup” 2025-08-08 (`https://payy.network/assets/audits/2025-08-08-noir-proofs.pdf`); AuditOne “Burn Replacement” 2024-12-05; KALOS Halo2 2024-02-23.
- On-chain evidence: `waves/wave_19/work/payy/evidence/state.json`, `polygon_balances.json`, `polygon_creation_clusters.json`; exploit txs listed above; DefiLlama adapter `payy` (Ethereum+Polygon).
