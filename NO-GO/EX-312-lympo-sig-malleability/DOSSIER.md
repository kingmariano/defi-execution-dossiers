# Lympo — unbounded SPORT claim replay via signature malleability + `abi.decode` trailing bytes (EXTRACTABLE)

## Protocol / chain / addresses

- **Protocol:** Lympo (`lympo`, DefiLlama Gaming, primary track `nft-gaming`, wave 42 agent 9)
- **Chain:** Polygon (chain id 137), pinned block **99,829,900** (`0xcf1f9ba1af2fc64b397f0e9f1585958bf6874f02796f083149e43dfc81b15b5b`, ts 1798450382)
- **Claim contract (vulnerable):** `0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a` (unverified source, 2,731-byte runtime at pin; owner/verifyAddress `0x57765e6916408c2ac49ff84a8fb53d8c48738091`)
- **SPORT token:** `0x503836c8c3A453c57f58CC99B070F2E78Ec14fC0` (18 decimals, totalSupply 1,250,000,000 SPORT)
- **Claim contract SPORT balance at pin:** `213,548.461256456` SPORT (`213548461256456000000000` wei)
- **Top historical voucher:** caller `0x611909B813359e3FAcC833812559E07dF37E418F`, amount `7,890.0` SPORT, deadline `1442397427550`, tx `0xd724c5685b6ac8792fd7b3b1c6824ceeba6311ae5c143f8e5ea758b6fe9fa074` (block 32,954,987); signature `v=28, r=0xb42f3bc3ec45c0cc92b99c37c37ab0ea5e7338d08f415dd9f5edda9177bfb6c7, s=0x1e4b828bacd4c10f76d3ec222895dc6ed708d71e7489633fc0565c58009771bd`
- **Address set / lineage:** `addresses/lympo.json` — full discovery found 165 Polygon code-bearing contracts (145 runtime code-hash clusters) from sole deployer `0x57765e...` (nonce 0..2031) plus 5 legacy Ethereum contracts from the same deployer (including legacy LMT/SAND LP staking `0x470034...`, solvent, owner-gated, no extraction found). 3 unrelated BSC deployments by the same nonce sequence are excluded.

## Bug

The claim contract verifies a backend voucher signature over:

```
keccak256("\x19Ethereum Signed Message:\n32" || keccak256(abi.encodePacked(
    msg.sender, token, amount, deadline, address(this)
)))
```

using `ecrecover`, and records replay protection as `usedSig(fullSignatureBytes)` (a mapping keyed by the entire `bytes` argument). Two independent encoding flaws break replay protection:

1. **ECDSA malleability** — `ecrecover` accepts both low-s and high-s signatures; flipping `v` (`27↔28`) and using `s' = secp256k1n - s` produces a second accepted signature for the same voucher, and `usedSig` is keyed by bytes so it sees a "new" signature.
2. **Unbounded trailing-byte replay** — `verify()` decodes `(v,r,s)` with `abi.decode(signature, (uint8,bytes32,bytes32))`. Solidity's ABI decoder accepts arbitrary trailing bytes beyond the 96-byte tuple and ignores them. `usedSig` consumes the *full* `bytes` argument, so appending any 32-byte suffix (e.g. `uint256(i)`) creates a brand-new dedupe key while `ecrecover` still recovers the same `verifyAddress`. There is no exact-length check and no canonicalization.

`deadline` is included in the signed hash but is never compared with `block.timestamp` (no expiry enforcement), though all observed vouchers have future deadlines.

## Exploitation path

1. Take any public historical claim transaction (calldata contains `token, amount, deadline, signature` bound to the original `msg.sender`; 455 historical claim events / 386 unique claimants exist on Polygon).
2. Attacker must control that claimant address because `msg.sender` is part of the signed preimage. No admin/owner role is required.
3. Call `claim(token, amount, deadline, signatureBytes)` where `signatureBytes = abi.encodePacked(originalSig, uint256(i))` for successive `i = 1,2,3,...`.
4. Each call passes `usedSig` (new bytes hash), passes `verify` (`abi.decode` reads the first 96 bytes, ignores suffix, `ecrecover` returns `verifyAddress`), marks `usedSig`, and transfers `amount` of the token to `msg.sender` until the claim contract balance is exhausted.

## Before / after state (Polygon block 99,829,900)

| State | Before | After 27 replayed claims |
|---|---:|---:|
| Claim contract SPORT balance | 213,548.461256456 SPORT | 518.461256456 SPORT |
| Top caller `0x611909...` SPORT balance | 25,114.0 SPORT | 238,144.0 SPORT |
| `usedSig` for original voucher | true | true (plus 27 new suffix entries) |
| Attacker token delta | — | **+213,030.0 SPORT** |

The 27 replay calls cost ~2.8M gas total in the Foundry fork PoC and use no capital, flash loan, oracle, or timing gate. The small remaining 518.461 SPORT can be claimed by any claimant with a voucher of that size or smaller.

## Economics

- **Net token gain:** +213,030 SPORT (99.76% of the remaining claim contract balance) for one historical voucher of 7,890 SPORT; unbounded replay means cost is only gas.
- **USD value:** DefiLlama coin price API has no current price for SPORT at audit time (`{"coins":{}}`), and SPORT is illiquid; `net_usd` is conservatively recorded as 0 in the result JSON, but the token gain is positive and the exploit is permissionless given one claimant address.
- **Gate:** control of any historical claimant address (top voucher shown; 386 unique historical claimants exist and all historical signatures are public). No privileged role.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_42/work/lympo/fuzz/test/LympoDoubleClaim.t.sol`
- GitHub Actions CI (Foundry 1.11.0, direct Polygon fork at block 99,829,900):
  - **Run 52300185665** — 6/6 tests PASS in 3.25s:
    - `test_poc_extraBytesUnlimitedReplay_drainsClaim` PASS — 27 × 7,890 SPORT = 213,030 SPORT paid; claim balance 213,548.461256456 → 518.461256456 SPORT
    - `test_poc_signatureMalleabilityDoubleClaim` PASS — malleated twin of an already-used 68 SPORT voucher pays again
    - `test_context_originalVoucherAlreadyUsedAndMalleableUnused` PASS
    - `testFuzz_verify_bindsAmount`, `testFuzz_verify_bindsCaller` PASS
    - `test_knownPositive_control_publicSweepDetected` PASS
  - **Run 52291235832** — 2 fuzz tests × 1,000 runs PASS
  - **Run 52287780784** — 3 deterministic tests including malleability PoC PASS
- Command: `bash ci/ci_heavy.sh --wave 42 --slug lympo --job final2 --timeout 20 --command 'cd fuzz && forge test -vvv'`
- Log: `waves/wave_42/work/lympo/ci-artifacts/run-52300185665/audit-ci-w42-lympo-final2/ci-run-final2.log`
- Result JSON: `waves/wave_42/results/lympo.json`

## Risks / notes

- Attacker must be/control an address that previously claimed a voucher (signature is caller-bound). The vulnerability lets that unprivileged claimant take far more than their one-time entitlement and drain nearly the whole contract; if any claimant address is purchasable/compromised, extraction follows immediately.
- Fix: enforce low-s canonical signatures (`s <= secp256k1n/2` and `v in {27,28}`), decode with exact-length check (`signature.length == 96`), mark `usedSig` by `keccak256(abi.encode(amount, deadline, caller))` or the message hash rather than raw signature bytes, and enforce `deadline >= block.timestamp`.
- Witnessed contract is unverified; runtime bytecode recovered at pinned block matches the analyzed behavior (no proxy/upgrade).
