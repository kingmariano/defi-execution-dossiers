# Namoshi Name Service — Cross-TLD shared ERC-721 token allows permissionless takeover of registered names

**Detection:** verified on a Citrea mainnet fork at block **17230783** (`https://rpc.mainnet.citrea.xyz`, chain id 4114)
**Protocol:** Namoshi Name Service (DefiLlama `Domains`, services-tools track; queue rank 2974)
**Primary contracts (Citrea mainnet):**
- Namoshi Registry `0x9fA2e2370dF8014EE485172bF79d10D6756034A8`
- Base Registrar `0xDB814a8C706e040F6615F37509ae3a38721577e8`
- ETH Registrar Controller `0xa08728ca65b6b980059dB463AD2714dfffa848cf`
- NameWrapper `0xd141a197c8A68D9175C201229ae3bf5a7972e8b1`
- Public Resolver `0x716342C3231A50B55522F16f55ed76B5Bf29df76`
- PriceOracle `0x6eb37645602835CEAd80a34d17B00029369d7C0d`

## Bug

`BaseRegistrar` implements **one ERC-721 token per label hash** (`tokenId = uint256(keccak256(bytes(label)))`) but serves **two independent TLD namespaces**, `.btc` (root node `0xf702f1b03281458158bc938ae02bb9e415467e8a03af28a2c5e55b6a55192b77`) and `.citrea` (root node `0x45e2eb5062b833c50fa834c0e45b3051fe61426b0a0a4d9e6b19239b600a033d`). Expiry is stored per TLD (`nameExpires(id,bool)`), and `available(id,isBTC)` only checks the chosen TLD's expiry slot. ERC-721 ownership (`ownerOf(id)`) is **not** separated by TLD.

Consequences:
1. Registering the same label on the other TLD is allowed through the public controller even after the label exists on the first TLD. Because `NameWrapper.registerAndWrap(...)` calls `BaseRegistrar.register(id, address(NameWrapper), duration, isBTC)`, this **overwrites/re-mints the shared BaseRegistrar ERC-721 owner to NameWrapper** (verified: when an unwrapped victim owned the BaseRegistrar NFT, another user's registration of the same label on the other TLD changed `ownerOf(labelhash)` from the victim to NameWrapper).
2. `NameWrapper` exposes a public unwrap path (confirmed ABI selector `0x0222b979`, arguments `(bytes32 labelhash, address registrant, address controller, bool isBTC)`) which transfers the shared BaseRegistrar ERC-721 token `labelhash` to the caller for the requested TLD.
3. `BaseRegistrar.reclaim(uint256 id, address owner, bool isBTC)` (selector `0xaacbefce`) authenticates only the caller's ownership/approval of the shared ERC-721 token, then calls the Registry for the **chosen** TLD root to set the node owner to `owner`. A `.btc` unwrap/reclaim therefore lets the holder of the shared token rewrite the Registry owner of the **`.citrea` node** (and vice versa).

This is a coupled-state failure: `BaseRegistrar.ownerOf(labelhash)` is shared between two Registry nodes (`namehash(label.btc)` and `namehash(label.citrea)`), while `Registry.owner(node)` and NameWrapper's ERC-1155 token ownership (tokenId = per-TLD namehash) are separate. Every mutation path that authenticates via the shared ERC-721 (`unwrap`, `reclaim`, and `register`) gives authority over both TLD nodes to one owner.

## Exploit path (any unprivileged external actor)

Prerequisite: victim has any live `.citrea` name (all names registered through the controller are wrapped by `NameWrapper`; the same attack is symmetric for `.btc`). At the pinned block the `.btc` namespace has zero registered names and `available(label,true)` is true for `.citrea` labels, so every existing `.citrea` name is targetable.

1. Choose the victim's label `<label>` (e.g., the live mainnet name `unique.citrea`, owned by `0x0994feA13A3d771b9Af0ce5D465EdfC5AAee8ee5`, wrapped ERC-1155 token `namehash("unique.citrea") = 0xc21501e520ef75985021bf5731a8194254f77d48c78def794c6a8647303cb358`).
2. Call the public `ETHRegistrarController` for `<label>.btc`:
   - `commit(makeCommitment(name, attacker, duration, secret, resolver, data, false, fuses, true))`
   - after `minCommitmentAge` (10 s), `register(..., isBTC=true)` paying `rentPrice(label, duration, true)`.
   - At block 17230783, 365-day price for `unique` was `249,023,793,825,819 wei` = `0.000249023793825819 cBTC` (~$12 at the PriceOracle's BTC/USD `48188.166342`).
   - NameWrapper registers the shared BaseRegistrar token to itself and mints ERC-1155 `unique.btc` to attacker.
3. Call NameWrapper unwrap `0x0222b979(keccak256("unique"), attacker, attacker, true)`. BaseRegistrar `ownerOf(labelhash)` becomes `attacker`.
4. Call `BaseRegistrar.reclaim(uint256(labelhash), attacker, false)`. `Registry.owner(namehash("unique.citrea"))` becomes `attacker` (was `NameWrapper`).
5. Attacker is now the Registry owner of `unique.citrea`: `Registry.setResolver(unique.citrea, maliciousResolver)` succeeds and controls all resolution data/records; `setOwner`/subnode operations are available. Victim's NameWrapper ERC-1155 balance is unchanged (`balanceOf(victim, tokenId) == 1`) but victim has lost Registry ownership and cannot update/transfer resolution at the Protocol level.

The PoC also verifies that if the victim first unwraps `<label>.citrea` (BaseRegistrar ERC-721 owner = victim; Registry owner = victim), attacker can still register `<label>.btc`, which overwrites `BaseRegistrar.ownerOf(labelhash)` from victim to NameWrapper, then unwrap `.btc` to steal the NFT and reclaim `.citrea`. Non-owner `reclaim` attempts revert, confirming the ERC-721 ownership check.

## Before / after state (real live `unique.citrea` at block 17230783)

| Item | Before | After |
|---|---|---|
| `Registry.owner(unique.citrea)` | `0xd141a197c8A68D9175C201229ae3bf5a7972e8b1` (NameWrapper) | `0x0000000000000000000000000000000000a77acC` (attacker) |
| `Registry.resolver(unique.citrea)` | `0x716342C3231A50B55522F16f55ed76B5Bf29df76` | `0x000000000000000000000000000000000000dEaD` |
| `BaseRegistrar.ownerOf(keccak256("unique"))` | `0xd141197... NameWrapper` | `0x0000000000000000000000000000000000a77acC` (attacker) |
| NameWrapper ERC-1155 `unique.citrea` balance of victim | 1 | 1 (still 1; token now stale wrt Registry owner) |
| `nameExpires(keccak256("unique"), false)` | `1810004269` | victim expiry preserved |
| `nameExpires(keccak256("unique"), true)` | `0` | attacker `.btc` expiry (new) |

Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_60/work/namoshi-name-service/poc/poc-run.log`
PoC: `research/campaigns/remaining-defi-categories/waves/wave_60/work/namoshi-name-service/poc/test/Exploit.t.sol`
(test names: `testRealNameTakeover`, `testRandomReclaimAndUnwrappedVictim`).

## Economics

- Cost to attacker: one opposite-TLD registration fee for one year plus gas on Citrea. For a 6-character label this is ~0.000249 cBTC (~$12 at the pinned oracle); 3-character labels cost 0.0010376 cBTC (~$50). The fee is paid to the protocol, not a loss cap; it is recovered economically by gaining control of the victim's name.
- Gain: control of any existing name with the same label: resolver hijack redirects the victim's address records and payments sent to the name; the name's ownership/records can be transferred/sold; victim permanently loses Registry ownership until they re-acquire the shared ERC-721 (which requires winning the same race/reclaim).
- Gate: requires the victim label to exist on one TLD and the attacker to pay the normal registration fee on the other; no allowlist, signature, role, or special state required. The `.btc` namespace is empty at the pinned block, so the first mover can target any `.citrea` name of any label. The attack is fully permissionless and repeatable for every duplicate label; no capital lockup beyond the registration fee.

## Files / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_60/work/namoshi-name-service/poc
forge test --match-test "testRealNameTakeover|testRandomReclaimAndUnwrappedVictim" -vv
```

The PoC forks Citrea mainnet at block 17230783. No private keys or broadcasts are used (local Foundry fork only).

## Fix direction

- Do not use the same ERC-721 tokenId for both TLDs. Key BaseRegistrar ownership by TLD (for example a separate BaseRegistrar per TLD or `tokenId = namehash(TLD_NODE, labelhash)`) and make `register`/`renew`/`reclaim`/`ownerOf`/`nameExpires` all use the same TLD-scoped key.
- If the shared token design is kept, `register` must refuse a label that already has an owner/expiry on either TLD, and `reclaim` must require that the existing Registry owner matches the TLD being reclaimed (or derive the TLD from the token and reject cross-TLD writes).
- Re-audit NameWrapper unwrap/register handoff to ensure wrapping preserves any per-TLD ownership invariant; add invariant tests asserting that an action authorized by the BaseRegistrar NFT for TLD A can never mutate Registry state for TLD B.
