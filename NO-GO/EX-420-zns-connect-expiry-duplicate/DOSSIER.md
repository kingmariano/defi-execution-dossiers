# ZNS Connect — expiry-boundary duplicate registration / canonical-name takeover

**Status:** EXTRACTABLE candidate (wave 66, agent 16, queue rank 3279, primary track `services-tools`, DefiLlama category `Domains`, protocol id `4920`).
**Confidence:** **MEDIUM** — the state takeover is deterministic on deployed Base bytecode; the remaining uncertainty is economic (realizable value of a 1-character `.boss` name above the ~$3.80 registration cost) and the exact-timestamp inclusion race described below.
**No EX number assigned** (parent assigns campaign EX IDs from EX-01).

## 1. Target and verified addresses

- **Protocol:** ZNS Connect — multichain decentralized domain-name registry (`.boss` on Base, `.bnb`/BSC etc. across 22 readable live chains).
- **Primary evidence chain:** Base (chain id 8453), pinned block **77,334,484** (`block.timestamp = 1,798,657,272`, 2026-12-30 19:01:12 UTC).
- **Base active contracts at the pinned block:**
  - Registry (ERC-721 + AccessControl + Pausable): `0x55B867a955e4384bcac03ef7f2e492f68016c152` (`name="ZNS Connect"`, `symbol=".boss"`, `tld="boss"`, `tokenID()=3492`, not paused).
  - Oracle: `0xc11ee6c94a86e18481d9206c29ecdd3b40c59898` (`priceToUSD()=2155000000000000000000`, i.e. $2,155/ETH at the pin).
  - Gift card: `0xfb2cd41a8aec89efbb19575c6c48d872ce97a0a5` (`registry()=Base registry`, `oracle()=Base oracle`).
  - Deployer/admin/maintainer EOA: `0x2c020c499fe84438724a028ea937d55c159a4990` (`DEFAULT_ADMIN_ROLE` and `MAINTAINER_ROLE` on the registry). No unprivileged role is held by the attacker.
- **Full deployment map (22 live chains, 159 verified deployment rows, 3 deployers, 69 code-hash clusters):** `research/campaigns/remaining-defi-categories/addresses/zns-connect.json`.
  - Base active registry hash `46c5a7c0…`; BSC active registry `0x7e2cf06f092c9f5cf5972ef021635b6c8e1c5bb2` has the same `checkDomainStatus`/`mintDomains` logic in verified source (`recon/bsc_registry_src/`), and the identical logic is deployed on the other active registry families.
  - Blast is excluded as a dead chain (shutdown 2026-11-04, all public RPCs 403/unsupported, DefiLlama TVL $0); it is not part of the extraction claim.

## 2. Bug

`ZNSRegistry.checkDomainStatus(uint256)` returns `domainStatus.AVAILABLE` (enum value `0`) by default when the `expirationDate` is **exactly** `block.timestamp`:

```solidity
function checkDomainStatus(uint256 tokenId) public view returns (domainStatus status) {
    RegistryData memory _registryData = registryLookup[tokenId];
    if (_registryData.owner == address(0) &&
        _registryData.expirationDate == 0 &&
        _registryData.lengthOfDomain == 0) return domainStatus.AVAILABLE;
    else if (_registryData.owner != address(0) &&
             _registryData.expirationDate > block.timestamp) return domainStatus.REGISTERED;
    else if (_registryData.owner != address(0) &&
             _registryData.expirationDate < block.timestamp) return domainStatus.EXPIRED;
    // exact equality falls through to the default enum value 0 == AVAILABLE
}
```

`mintDomains` inside `registerDomains` only rejects `REGISTERED` and `EXPIRED`:

```solidity
if (checkDomainStatus(domainLookup[domainName]) == domainStatus.REGISTERED) revert AlreadyRegistered();
if (checkDomainStatus(domainLookup[domainName]) == domainStatus.EXPIRED) revert DomainExpiredButNotBurned();
```

Therefore, at the **exact expiry timestamp**, an existing active name is classified `AVAILABLE`. `registerDomains` accepts a normal paid registration, mints a **new second token id** for the same string, and overwrites `domainLookup[domainName] = newRecordId`. The old token is neither burned nor transferred and remains owned by the victim, while `registryLookupByName(domainName)` and all canonical name resolution return the attacker's new token. This bypasses the intended **30-day post-expiry grace period** enforced by `burnExpiredDomains` (`expirationDate + 30 days > block.timestamp` reverts `DomainIn30dayPeriod`), during which the old owner is supposed to be able to renew and keep the name.

## 3. Exploit path (Base deployed code)

Pinned state before the exploit:

- `domainLookup("t") = 3085`.
- `registryLookupById(3085) = (owner=0x7d477EA91aBc560c1E5f36821C140B96cADa766e, domainName="t", lengthOfDomain=1, expirationDate=1803242789)`.
- `checkDomainStatus(3085) = 1 (REGISTERED)` at `exp - 1`.
- `priceToRegister(1) = 1,763,341,067,285,382 wei = 0.001763341067285382 ETH` at the pin (USD price $3.80 at oracle $2,155/ETH).

Steps (all executed in `test_boundary_at_exact_expiry_duplicate_takeover_deployed_code`):

1. Wait for the Base block whose `block.timestamp == 1803242789` (2027-02-21 20:46:29 UTC for token `t`; `j`, `h`, `7` have adjacent expiries listed in §5).
2. Call `registerDomains([attacker], ["t"], [1], address(0), 0)` with `msg.value = 1,763,341,067,285,382 wei`.
3. At equality, `checkDomainStatus(3085)` returns `0 (AVAILABLE)`. `mintDomains` increments `tokenID` from `3492` to `3493`, records token `3492` for the attacker, sets `domainLookup["t"] = 3492`, and `_safeMint`s token `3492` to the attacker.
4. Canonical resolution is now hijacked:
   - `ownerOf(3085) == victim` (old token still exists);
   - `ownerOf(3492) == attacker` (new duplicate);
   - `domainLookup("t") == 3492`;
   - `registryLookupByName("t").owner == attacker`.
5. **Even if the victim renews in the grace period, the takeover is permanent.** At `exp + 1`, `checkDomainStatus(3085) = 2 (EXPIRED)`; `renewDomain(3085, 1)` called by the victim still succeeds because `renewDomain` only checks `registryLookup[tokenId].owner == msg.sender` and extends the old token's expiry, restoring `checkDomainStatus(3085) = 1 (REGISTERED)`. But `domainLookup["t"]` remains `3492` and `registryLookupByName("t").owner` remains the attacker. The victim pays to renew a name whose canonical mapping has already been overwritten. (`test_boundary_duplicate_survives_victim_renewal_in_grace`, PASS.)

### Boundary controls (same deployed Base bytecode)

- At `exp - 1`: `checkDomainStatus = 1`; the same `registerDomains` call **reverts** (`test_boundary_at_expiry_minus_one_reverts`, PASS).
- At `exp + 1`: `checkDomainStatus = 2`; `registerDomains` **reverts** (`test_boundary_at_expiry_plus_one_reverts_until_maintainer_burn`, PASS). The name remains frozen for the 30-day grace / maintainer-burn path.

## 4. Why the exact timestamp is reachable on Base

- At the pinned block, `block.timestamp = 1798657272`; target `t` expiry is `1803242789`, 4,585,517 seconds (~53.07 days) later. The other active 1-character names expire between 52.22 and 55.71 days after the pin.
- Base produces ~1-second blocks. Recent observed blocks `77,358,348..77,358,358` had timestamps `1798662045` (4 blocks), `1798662046` (5 blocks), `1798662047` (2 blocks) — consecutive seconds are included, with repeated timestamps. Thus the exact integer timestamp `1803242789` will occur in at least one Base block; an attacker can target that block/timestamp (with priority fee if competing). The PoC uses `vm.warp(exp)` to place the transaction in that block.
- On BSC, blocks repeat timestamps as well; the same verified registry logic is present on the active BSC registry, so the same boundary applies where expiration parity is reachable.
- If a target is missed at `exp`, it becomes `EXPIRED` and is not permissionlessly re-registerable until the maintainer burns it after the 30-day grace. If the victim renews before expiry, the expiration moves to a new timestamp and the attacker can retry at the new boundary. The bug is therefore a one-second per-expiry window, not a permanent open registration path.

## 5. Live one-character targets on Base at the pinned block

Only 21 one-character labels exist in the Base registry's `idToDomain` history (`idToDomain` scan 1..3491, block 77,334,484); four are active at the pin and all four share the same vulnerable boundary:

| Name | Token id | Owner at pin | Expiration (unix) | Expiration (UTC) | Status at pin |
|---|---:|---|---:|---|---|
| `j` | 2845 | `0x12b581d51C95aD0Bb8824e31cE588df0429a5c0c` | 1803169099 | 2027-02-21 00:18:19 | REGISTERED |
| `t` | 3085 | `0x7d477EA91aBc560c1E5f36821C140B96cADa766e` | 1803242789 | 2027-02-21 20:46:29 | REGISTERED |
| `h` | 3190 | `0x63A3BB359Ec36656B0D1c242099483110CAAC839` | 1803390175 | 2027-02-23 13:42:55 | REGISTERED |
| `7` | 3230 | `0x286438884Aadabd18058edA12EFE3FDFf840eFf3` | 1803470441 | 2027-02-24 12:00:41 | REGISTERED |

The remaining 17 one-character tokens are already expired at the pin (e.g. `l,v,s,1,2,x,0,i,3,4,m,5,f,k,6,b,a`), so their exact boundary has passed and they are `EXPIRED` until maintainer burn.

## 6. Economics and profitability

- **Attacker cost for one 1-character Base name:** `0.001763341067285382 ETH` at the pin = **$3.80** (oracle `priceToUSD = 2155e18`). Base gas is small relative to this (typically well under $0.10 at normal Base fees; exact gas depends on tx context). The attacker pays this to the registry; the fee is not recovered.
- **Value captured:** canonical control of a scarce 1-character `.boss` domain, plus destruction of the prior holder's 30-day renewal protection. Only 4 of the 21 one-character labels are active, and 21 one-character labels total out of 36 possible alphanumeric one-character strings (lowercase letters+digits; 36 one-char possibilities, plus hyphen). The registration price is flat by character length (`domainPricing[0] = $3.80` regardless of scarcity), so the attacker pays the same floor price as a 5+ character name.
- **Net-positive gate and external value evidence:** the attacker must realize more than **~$3.80 + gas** from resale, use, or negotiated transfer of the hijacked name. ZNS itself markets 1- and 2-character domains as the premium tier and documents NFT marketplace trading on Element/OpenSea (`https://docs.znsconnect.io/user-guide/nft`). ZNS's 2025 Hemi launch post priced 1-character domains at **$24** (2-character $12), and a 2023 ZNS giveaway valued a single-letter domain at **1,000 MATIC (~$650)** (`https://paragraph.com/@znsconnect/zns-exclusive-domain-giveaway-1000-matic-650-usdt`). Using the conservative $24 reference less the $3.80 on-chain Base cost gives **~$20.20 gross net per 1-character name before gas** (historical/promotional references, not a live bid; exact `.boss` floor was not independently quoted). That still leaves confidence **MEDIUM** rather than HIGH because no live marketplace order book for these exact labels was retrievable; if the name sells for less than ~$3.81, the attacker loses the registration fee. Multiple active 1-char names can be registered in one `registerDomains` batch at ~4×$3.80, amortizing fixed costs.
- **Victim harm:** victim retains an ERC-721 token and can pay `renewDomain` (1-year extension), but canonical `domainLookup`/`registryLookupByName` remains attacker-controlled; victim cannot recover unless the maintainer/admin intervenes (e.g. `protectDomains`, pause, admin registration, or set mapping—admin-only, not attacker-accessible).

## 7. Proof of concept and reproduction

Harness (deployed Base code, no model):

- `research/campaigns/remaining-defi-categories/waves/wave_66/work/zns-connect/fuzz/test/ZnsAudit.t.sol`
  - `test_boundary_at_exact_expiry_duplicate_takeover_deployed_code` — PASS, logs domain `t`, victim `0x7d477...`, expiration `1803242789`, price `1763341067285382`, new token `3492`, canonical owner after `0x...A11CE`.
  - `test_boundary_duplicate_survives_victim_renewal_in_grace` — PASS.
  - `test_boundary_at_expiry_minus_one_reverts`, `test_boundary_at_expiry_plus_one_reverts_until_maintainer_burn` — PASS.
  - `test_giftcard_credits_conservation_no_inflation_on_deployed_code`, `test_unprivileged_admin_and_value_functions_revert`, `test_known_positive_control_vulnerable_registry_drained` — PASS.
  - `testFuzz_attacker_no_net_native_extraction` — 1,000 runs PASS.
  - 4 stateful invariant tests (`test_statefulInvariant_zns_part1..4`) — 4 × 12,800 = **51,200** role-gated unprivileged calls; balances/oracle price/tokenID unchanged, PASS.
- Original compact PoC: `work/zns-connect/poc/test/ZnsBoundary.t.sol` (`test_boundaryDuplicateOnDeployedBaseFork`).
- Local log: `work/zns-connect/evidence/local-fuzz.log` (13/13 PASS, 9.97s).
- CI attempt: `bash ci/ci_heavy.sh --wave 66 --slug zns-connect --job fuzz --timeout 10 ...` dispatched run `52834304199` (`https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52834304199`), which returned `startup_failure` with 0 jobs/artifacts; repository-wide dispatches (e.g. 8ightdao run 52829385142 and all recent run-list entries) return `startup_failure`. Short suite (<60s) run locally on `prized-local-fallback`; no lock needed under the <60s short-test allowance.

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_66/work/zns-connect/fuzz
BASE_RPC=https://mainnet.base.org forge test --match-test "test_boundary" -vvv
# full: BASE_RPC=https://mainnet.base.org forge test -vv
# original: cd ../poc && forge test --fork-url https://mainnet.base.org \
#   --fork-block-number 77334484 --match-test test_boundaryDuplicateOnDeployedBaseFork -vvv
```

## 8. Secondary findings / risks (not the promoted path)

- `burnDomain` deletes `registryLookup[tokenId]` before `_burn`, so the `TransferredDomain` event emitted via `_beforeTokenTransfer` has an empty `domainName` (`registryLookup[tokenId].domainName` is already zero). Accounting/event-only.
- `_beforeTokenTransfer` resets `userLookup[from].primaryDomain` to `0` when transferring or burning a **non-primary** token if the user has other tokens (`if (newOwnedDomains.length > 0 && primaryDomain == firstTokenId)` else branch). Legitimate users can lose their displayed primary domain.
- Gift-card transfers do not appear to update the recipient's/owner's `ownedGiftCards` array consistently (gift-card transfer leaves stale ownership records), potentially locking transferred gift cards for the recipient; not required for the main extraction.
- `registerDomains` accepts `msg.value >= totalPrice` but never refunds excess native value; renewal likewise only checks `< price`.
- `strlen` counts malformed/truncated UTF-8 leading bytes as 2–6 bytes without validating continuations; `isValidDomainName` allows bytes >0x7F. This can misprice/miscount malformed non-ASCII labels. Not needed for the boundary takeover; a separate pricing/invariant review is warranted.
- `checkDomainStatus` default-enum fallthrough also affects any zero-initialized mapping as intended `AVAILABLE`; the bug is specifically the missing equality branch for populated entries.
- Admin/maintainer roles are centralized at the deployer EOA on all active chains; `protectDomains`, pause, pricing, oracle, and admin registration are trusted-admin powers. This is a centralization risk, not an unprivileged path.

## 9. Escalation and limits

- All 22 readable live chains were discovered and verified at code level; the bug logic is shared by the registry family. Full map and lineage: `addresses/zns-connect.json` (3 deployers: `0x2c02…` 127 rows, `0x6dc8…` 18 rows, `0xca06…` 14 rows; 159 rows, 69 code-hash clusters).
- Blast is excluded as a dead chain (2026-11-04 shutdown; RPC `403 unsupported platform`, publicnode `unsupported platform`, drpc free-plan unavailable, blastapi retired; DefiLlama TVL $0).
- Abstract/zkLink active registry/oracle/gift were verified by chain-state reads and creation tx traces; explorer metadata APIs were unreachable, but no value-bearing core contract is unaccounted.
- No mainnet transactions were sent; all state changes occurred in a local fork.
