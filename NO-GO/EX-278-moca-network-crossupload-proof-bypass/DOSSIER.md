# Moca Network — UniversalVerifier public `crossUploadStatus()` forges arbitrary ZK proof verification status

- **Protocol:** Moca Network (Moca Chain L1, EVM chainId 2288 / Cosmos chainId `moca_2288-1`; AIR identity / UniversalVerifier verification layer)
- **Category / track:** Chain / `chain-infra` (wave 36, agent 2, queue rank 1752)
- **Verdict:** **EXTRACTABLE / MEDIUM** (unprivileged, proven on deployed code at pinned block; direct on-chain USD at pin = 0; value realization via relying identity applications/off-chain credential gates)
- **Addresses (Moca Chain 2288):**
  - UniversalVerifier proxy (live): `0xf409D1b4951332eb8AEd487bC0e1cEba8D016a21` → implementation `0x337A00B1B3e6C73B434303DcF5483e102d044CdD` (EIP-1967 slot verified; impl codehash `0x48535655c45b38ff56034ee8099eeaa1ba3509acc89c8a5550e32222261a189b`)
  - State proxy: `0xbaBF424Ed21BD1d36215D82915CC80B6efF066F8` → `0x3013c289887a4e0f86C0BE7247706Ddfd10b3d18`
  - Whitelisted validators: CredentialAtomicQuerySigV2Validator proxy `0x177F0026888ee12F897551819f5B9c1E2225764e`; CredentialAtomicQueryMTPV2Validator proxy `0x78B71cE4012A7A557736B8B7f650E22907402C1f`
  - Request owner: `0x9eA05E1447889cF23E20e8306F3A8F481D2F0761`; live request IDs (19, all enabled) listed in `work/moca-network/evidence/requests.json`
- **Pinned block:** Moca Chain block **39250000**, hash `0x9299ed7fa6e1847c42337d63334ffe5ac1bf2b6f497ce0515239bfc9a5d303eb`, timestamp `1798418832`; chainId 2288; `rpc.mocachain.org` (second RPC `moca.drpc.org` serves chainId 2288).
- **PoC:** `waves/wave_36/work/moca-network/fuzz/test/MocaNetwork.t.sol` (CI run `52211494561`, 8/8 tests pass, 1000 fuzz runs) — `test_exploit_crossUploadStatus_forges_verified_status`, `test_exploit_arbitrary_nonexistent_request_status`, `test_exploit_emitCrossChainEvent_public_without_proof`, `test_guarded_paths_revert_for_attacker`.

## Bug

`ZKPVerifierBase` (implementation `src/contracts/verifiers/ZKPVerifierBase.sol`, inherited by live `UniversalVerifier`) defines:

```solidity
function crossUploadStatus(address userAddress, uint64 requestId) public {
    ZKPVerifierStorage storage $ = _getZKPVerifierStorage();
    ICircuitValidator.Signal[] memory signals;
    $.writeProofResultsV3(userAddress, requestId, signals);
}
```

`VerifierLib.writeProofResultsV3` sets `proof.isVerified = true`, `validatorVersion = "default"`, `blockNumber = block.number`, `blockTimestamp = block.timestamp` for `_proofs[userAddress][requestId]` **without checking that `requestId` exists, is enabled, has a whitelisted validator, or that any ZK proof/validators passed**. The Moca fork added `crossChainUpdateStatus(address,uint64)` with `onlyRole(OPERATOR_ROLE)` which calls this base function, but did not restrict the base public function; because `crossUploadStatus` is `public` and not overridden with access control in `UniversalVerifier`, any EOA can call it directly.

## Attack path (single unprivileged call)

1. Attacker has no roles (`hasRole(OPERATOR_ROLE, attacker)=false`), is not request owner, and `isProofVerified(attacker, RID)=false` at block 39250000.
2. Attacker calls `UniversalVerifier(0xf409...).crossUploadStatus(attacker, 1797564050861386345)` (or any of the 19 live enabled request IDs; or `crossUploadStatus(victim, RID)` for any victim).
3. `writeProofResultsV3` writes `isVerified=true`, `validatorVersion="default"`; no ZK proof is supplied or checked.
4. `isProofVerified(attacker, RID)` now returns `true`; `getProofStatus(attacker, RID)` returns `(true,"default",block.number,block.timestamp)`.
5. For an arbitrary nonexistent `requestId` (e.g. `0xDEADBEEF`), `getProofStatus(attacker, fakeId).isVerified` also becomes `true` (any consumer not checking `requestIdExists` is fooled). `isProofVerified` reverts for nonexistent request IDs.

Guarded sibling path `crossChainUpdateStatus` reverts for the attacker with `OPERATOR_ROLE` missing, proving the missing guard on `crossUploadStatus`.

## Before / After state (pinned block 39250000)

| State | Before | After unprivileged `crossUploadStatus(attacker, RID)` |
|---|---|---|
| `_proofs[attacker][RID].isVerified` | false | **true** |
| `validatorVersion` | `""` | `"default"` |
| `blockNumber` | 0 | 39250000 |
| `blockTimestamp` | 0 | block timestamp |
| `isProofVerified(attacker, RID)` | false | **true** |
| `hasRole(OPERATOR_ROLE, attacker)` | false | false (unchanged) |
| request count / request owner / whitelist | 19 / `0x9eA05E...` / whitelisted | unchanged |

Live request state at pin: 19 requests all `isZKPRequestEnabled == true`, all owned by `0x9eA05E1447889cF23E20e8306F3A8F481D2F0761`, created blocks 14,938,129–38,215,956 (2026-05-09 to 2026-12-18), validators `0x177F...` (SigV2, 12 requests) and `0x78B71c...` (MTPV2, 7 requests); 18 historical `ZKPResponseSubmitted` events show real production/proof usage.

## Secondary issue: public `emitCrossChainEvent`

`UniversalVerifier.emitCrossChainEvent(uint64 requestId, address userAddr, uint32 srcChainId, uint32 chainId)` is `public` and emits `VCCrossChainPackage(srcChainId, chainId, 11, seq, abi.encode(CrossData(requestId,userAddr)))` with arbitrary arguments and no proof/role check (sequence is incremented in `_chainSequenceMap`). An off-chain cross-chain identity relayer that trusts these events and calls the guarded `crossChainUpdateStatus(user,requestId)` on destination chains could be induced to mark arbitrary users verified on those chains. No on-chain relayer consumer of this event was found in the verified contract set; recorded as off-chain trust boundary.

## Economics / gate

- Gate: **none** for the state forgery. Any EOA; no victim signature/approval, no role, no capital, no flash loan, no oracle/timing condition.
- Gas: `cast estimate` for `crossUploadStatus(address,uint64)` at pin = **122,756 gas**. Base fee at block 39250000 = **1 gwei** → `122,756 * 1e9 = 122,756,000,000,000 wei = 0.000122756 MOCA` (negligible; exact MOCA/USD not required because net_usd direct = 0).
- Direct USD realization at pinned state: **0** — a source scan of all 243 custom-named verified contracts (out of 409 verified Moca Chain contracts; 617 of 1,447 total contracts unverified) found no target-owned on-chain reward/vault contract reading `isProofVerified`/`getProofStatus` at pin. The extracted asset is **verified credential/identity status** for Moca AIR Verification Programs (and arbitrary request IDs via `getProofStatus`), which relying AIR partner applications/off-chain credential gates use for KYC/identity/membership/loyalty access and rewards. Any such consumer that grants value on verification status is bypassed at zero cost. Confidence is therefore MEDIUM: bug proven live; monetary realization depends on the relying app/off-chain integrator.
- Cross-chain relayer realization (secondary `emitCrossChainEvent`): off-chain-dependent; no on-chain relayer contract found.

## Fix

- Restrict `crossUploadStatus` with `onlyRole(OPERATOR_ROLE)` (or make it `internal`) and only invoke it from the guarded `crossChainUpdateStatus` wrapper; require `requestIdExists(requestId)` and enabled state.
- Add a request-existence check to `getProofStatus` (or require callers to check `requestIdExists`).
- Remove or restrict `emitCrossChainEvent` (operator/bridge-only) and authenticate cross-chain package events against actual verified proof/State; bind destination chain and nonce/domain to prevent spoofed replay.
- Upgrade the proxy via its owner (`0x195A190FCd48e939F0E33A68eDDE28b4269000a2`) and re-verify the implementation.

## PoC / reproduction

`work/moca-network/fuzz/test/MocaNetwork.t.sol` forks Moca Chain at block 39250000 via `vm.createSelectFork("https://rpc.mocachain.org", 39250000)` and calls the live proxy directly. CI run **52211494561** (GitHub Actions, machine `github-actions`) passed 8/8 tests including `testFuzz_crossUploadStatus_arbitrary` (1,000 runs, μ 143,103 gas). Logs: `work/moca-network/ci-artifacts/run-52211494561/audit-ci-w36-moca-network-pocfuzz/ci-run-pocfuzz.log`. Local quick deterministic run: 7/7 pass in 4.32s under `/tmp/phase6-heavy-1.lock`.

## Risks / limitations

- Value realization requires a relying application to honor `isProofVerified`/`getProofStatus` (Moca AIR credentials are designed to gate partner services); no direct target-owned token/reward consumer found on-chain at pin.
- The same issue applies to the uninitialized legacy Jan-2026 UniversalVerifier `0xFc04E0911dfEf420fF9c6a1e70D7Be72eD5A387F` (owner 0/uninitialized) but it has no live requests; production proxy `0xf409` is the live affected deployment.
- `crossChainUpdateStatus` guard exists on the wrapper, showing the intended access-control design; the base public function remained exposed.
- Full Moca scope audited: Moca token/OFT bridge, adapters, PaymentsControllers/wMoca, State/validators/verifiers. No unprivileged drain/mint found in those; details in `addresses/moca-network.json` and `evidence/moca_state_pin.json`.
