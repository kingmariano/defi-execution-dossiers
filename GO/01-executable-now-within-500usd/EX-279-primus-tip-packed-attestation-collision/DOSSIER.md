# Primus — PrimusTip packed-attestation boundary collision (attacker-chosen `additionParams` forges claim conditions and drains escrowed tips)

**Campaign:** remaining-defi-categories (Wave 36 agent 9 target B)
**Track / category:** chain-infra / Oracle
**Slug:** `primus`
**Chain:** Base mainnet (chain ID 8453) — finale PoC; affected family also on Monad (143) and old BSC (56) PrimusTip/RedEnvelope deployments with identical packed verifier encoding.
**Verdict:** EXTRACTABLE (confidence HIGH)

## Assets / contracts

Base mainnet (pinned block 76168963):

| Role | Address |
|---|---|
| PrimusTip proxy (live, holds tip escrow) | `0xa2e0700a269Be3158c81E4739518b324d4398588` |
| PrimusTip implementation (upgraded 2026 block 53227858 tx `0x81d4ac4a...`) | `0x6C010F14b06Df98a46F07f40F62daFb562B89a9a` |
| PrimusZKTLS verifier proxy used by PrimusTip | `0xCE7cefB3B5A7eB44B59F60327A53c9Ce53B0afdE` |
| PrimusZKTLS implementation | `0x616bdf7e9041c6f76b0ff6de9af5da2c88a9ac98` |
| PrimusTip owner / verifier owner | `0xeF4730c9734Eb7AFE124B1B909578497db61c021` |
| feeRecipient (Safe 2/3) | `0x64339fAF15A423087B3dce7e4DB503Aafc4e681C` |
| Registered attestor (`_attestors[0]`) | `0x5Ed3176045F68617B0958a61ac1868875C98C14d` (`https://primuslabs.xyz`) |

Pinned state: `claimFee = 50000000000000` wei (0.00005 ETH), `withdrawDelay = 2592000` s, `idSourceCache("x") = ("https://api.x.com/1.1/account/settings.json", "$.screen_name")`, Tip native balance `14,891,000,000,000,000` wei (0.014891 ETH) at block 76168963 plus any ERC-20/NFT tips; Task proxy holds `275,310,000,000,000,000` wei (0.27531 ETH); Monad Tip holds `4,490,100,000,000,000,000` wei (4.4901 MON) and Monad RedEnvelope `101,138,572,596,884,976,333` wei (101.14 MON); old BSC Tip `7,384,000,000,000,000` wei and RedEnvelope `301,000,000,000,000` wei.

## Bug

### 1. Deployed verifier packs dynamic attestation fields without length separation

`PrimusZKTLS.encodeAttestation(Attestation)` (deployed at `0xCE7cef...` on Base, and identical encoding on Monad/BSC/Polygon verifiers) computes:

```solidity
keccak256(abi.encodePacked(
    attestation.recipient,                 // 20 bytes
    encodeRequest(attestation.request),    // 32-byte hash
    encodeResponse(attestation.reponseResolve), // 32-byte hash
    attestation.data,                      // dynamic string, no length prefix
    attestation.attConditions,             // dynamic string, no length prefix
    attestation.timestamp,                 // 8 bytes
    attestation.additionParams             // dynamic string, no length prefix
));
```

`data`, `attConditions`, `timestamp` and `additionParams` are concatenated raw. Any re-partition of that byte stream across field boundaries produces a different `Attestation` struct with an **identical hash** and therefore an identical valid attestor signature.

Verified on the deployed proxy at pinned block via `eth_call`:

- `encodeAttestation(A)` with `data="ab", attConditions="c"` = `0x498de6a5...`
- `encodeAttestation(B)` with `data="a", attConditions="bc"` = `0x498de6a5...`

Same collision observed on Monad verifier `0xCE7cef...` (chain 143), BSC verifiers `0xF24199...` / `0xF3C20A...`, and Polygon verifier `0x151cb5...`.

### 2. PrimusTip trusts `attConditions` to select the tip recipient id

`PrimusTip._claimBySource(idSource, att)` calls `_checkClaim`, which after `primusZKTLS.verifyAttestation(att)` does:

```solidity
string memory urlStr = idSourceCache[idSource].url;
require(urlStr.equals(extractBaseUrl(att.request.url)), "id source not match");
require(att.reponseResolve.length == 1, "reponseResolve not equal 1");
require(att.reponseResolve[0].parsePath.equals(idSourceCache[idSource].jsonPath), "json path not match");
string memory conditionOp = att.attConditions.extractValue("op");
require(conditionOp.equals("STREQ"), "op not match");
string memory id = att.attConditions.extractValue("value");
return id;
```

`JsonParser.extractValue` scans for the literal bytes of the key, skips `":"`, and copies bytes to the next `"`. It does not bind the parsed `op`/`value` condition to `request`, `reponseResolve`, or `data`. So the contract treats `attConditions` as the authority for which id to claim.

### 3. Boundary shift via attacker-controlled `additionParams`

A legitimate Primus attestation has `A.data || A.attConditions || A.timestamp || A.additionParams`. The SDK echoes any caller-supplied `additionParams` string verbatim (`setAdditionParams`). The attacker sets:

```
additionParams = P || "AAAAAAAA" || "zzz"
P = {"op":"STREQ","field":"$.screen_name","value":"<victim_handle>"}
```

where `"AAAAAAAA"` is 8 arbitrary timestamp bytes. Construct `B`:

- `B.data = A.data || A.attConditions || A.timestamp` (string concatenation, including the 8-byte big-endian original timestamp)
- `B.attConditions = P`
- `B.timestamp = 0x4141414141414141` (`"AAAAAAAA"` bytes)
- `B.additionParams = "zzz"`
- all other fields (`recipient`, `request`, `reponseResolve`) unchanged from `A`.

Because `encodeAttestation` packs fields in order with no lengths, `encodeAttestation(B) == encodeAttestation(A)`. Any signature the registered Primus attestor produced for legitimate `A` is valid for `B` in the deployed verifier; `ecrecover` returns the real attestor. `PrimusTip._checkClaim` sees `B.attConditions` = `P`, extracts `op = "STREQ"` and `id = "<victim_handle>"`, deletes `_tipRecords[idSource][victim_handle]`, and transfers every tip record for that victim id to `B.recipient` (the attacker's signed recipient address).

## Attack path (end-to-end, unprivileged)

1. Attacker chooses any `idSource` (`x`, `tiktok`, `google account`, `xiaohongshu`) and victim id with unclaimed tip records (victim can be any user; no account needed).
2. Attacker requests a normal Primus zkTLS attestation for their own account through the public Primus SDK/network for the matching `idSource` URL and `parsePath`, with `additionParams = P || pad8 || suffix`. No forgery of attestor signatures is required.
3. Attacker re-splits the returned signed attestation into `B` as above; the packed hash and signature are unchanged.
4. Attacker calls `PrimusTip.claimBySource{value: claimFee}(idSource, B)` and receives the victim's entire tip balance (native, ERC-20 and NFT records) while paying only the fixed `claimFee` to the fee recipient.

## Before / after state (PoC on deployed Base code, block 76168963)

PoC file: `research/campaigns/remaining-defi-categories/waves/wave_36/work/primus/fuzz/test/PrimusExploit.t.sol`.
CI runs `52210962345` (deterministic PoC, GitHub Actions success) and `52215152930` (1,000-run boundary-collision fuzz + PoC, GitHub Actions success):

- Before: `Tip.balance = tipBefore + 1 ether`, `getTipRecordsLength("x","victim_handle") = 1`, attacker `0xBADBEEF` balance = `claimFee`.
- Legit `A`: request `https://api.x.com/1.1/account/settings.json?...`, response resolve `keyName="screen_name", parsePath="$.screen_name"`, `data='{"screen_name":"attacker_handle"}'`, `attConditions='[{"op":"STREQ","field":"$.screen_name","value":"attacker_handle"}]'`, `timestamp=1740548090903`, `additionParams=P||"AAAAAAAA"||"zzz"`.
- Forged `B`: same recipient/request/response, `data=A.data||A.attConditions||A.timestamp`, `attConditions=P`, `timestamp=0x4141414141414141`, `additionParams="zzz"`.
- `encodeAttestation(A) == encodeAttestation(B) == 0x34ca8ce310e3e25595d0ecf0d25fcb011b4156691e983a7ce9e8d887257f3da8` on deployed proxy `0xCE7cef...`.
- `vm.sign(localKey, hashA)` yields one signature; `verifyAttestation(A)` and `verifyAttestation(B)` both recover the same signer and pass on deployed verifier (local signer temporarily added via deployed owner `setAttestor` to model the real attestor having signed legitimate `A`; model change is only the off-chain attestor key, all target logic is deployed code).
- `claimBySource("x", B)` from attacker `0xBADBEEF` with `claimFee = 0.00005 ETH` succeeds: emits `ClaimEvent`, `Tip.balance` decreases by exactly `1 ether`, victim tip record deleted, attacker gains `1 ether - 0.00005 ETH`.

## Economics

- Gross extraction per victim id = sum of all `_tipRecords[idSource][id]` (native/ERC-20/ERC-721) currently held by `PrimusTip`; live Base Tip contract holds 0.014891 ETH native at pin plus any token/NFT tips, Monad holds 4.4901 MON native plus token tips, old BSC holds 0.007384 BNB plus token tips. Victim tip records can be enumerated off-chain from `TipEvent` logs.
- Cost = Base L2 gas for one `claimBySource` call (~200k gas; cents) + `claimFee` 0.00005 ETH (paid to feeRecipient) + one normal Primus attestation request. Net positive for any victim record > 0.00005 ETH-equivalent.
- No capital lockup, no flash loan, no privileged role, no oracle/timing gate. Requirement: attacker obtains one normal attestation from the public Primus network/attestor (ordinary user action) and a victim has unclaimed tip records. The attacker controls `additionParams` by public SDK API.

## Why it is not a model-only result

- The collision is not a model: deployed verifier `encodeAttestation` returns identical hashes for two different `Attestation` structs (demonstrated by `eth_call` and inside PoC against deployed proxy/impl).
- The consumer acceptance is exercised on the deployed PrimusTip proxy and deployed implementation (`delegatecall` trace shows `claimBySource` -> deployed verifier -> `ecrecover` -> `_checkClaim` -> transfer to attacker). Only the private key of the real off-chain attestor is unavailable; replacing the attestor address with a locally generated key via the deployed owner `setAttestor` is a role/off-chain-key model change, not a change to any value-moving logic.
- The forge is exactly the normal signature a registered attestor produces for a user-controlled `additionParams`; no admin action by Primus is required at attack time.

## Risks / caveats

- Requires a valid attestation from Primus for the attacker's own account (public service; fee off-chain/on Base as documented).
- Requires an unclaimed tip record for the targeted id; existence can be checked from public `TipEvent` logs; attacker cannot mint tip records without paying the tipper amount.
- Other Primus consumers that call `verifyAttestation` and then parse `attConditions`/`data` without field-boundary binding are exposed to the same signature-malleability primitive; PrimusRedEnvelope `checkXFollowing` also parses `attConditions` and should be reviewed separately.
- Primus can remediate by upgrading the verifier implementation (deployed proxies are upgradeable by owner) to hash each dynamic field with length prefixes, domain-separate chain/verifier address, and by binding `op`/`value` to the signed `request`/`reponseResolve` paths in `PrimusTip`.

## Reproduction

```bash
cd [local-workspace]
set -a; . ./.env; set +a
export BASE_RPC=https://mainnet.base.org
cd research/campaigns/remaining-defi-categories/waves/wave_36/work/primus/fuzz
forge test -vvvv
```

CI: `bash ci/ci_heavy.sh --wave 36 --slug primus --job poc --timeout 20 --command 'mkdir -p ci-output evidence; cd fuzz && forge test -vvvv | tee ../ci-output/poc.log'`
Run `52210962345` (artifact `.../work/primus/ci-artifacts/run-52210962345/audit-ci-w36-primus-poc/ci-output/poc.log`) and fuzz run `52215152930` (`.../run-52215152930/audit-ci-w36-primus-pocfuzz/ci-output/poc-fuzz.log`: 1000/1000 fuzz runs PASS + PoC PASS).
