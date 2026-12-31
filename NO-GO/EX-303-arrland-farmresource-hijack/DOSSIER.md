# Arrland — EXTRACTABLE: `ResourceFarming.farmResource(isRestake=true)` lacks owner check and lets anyone hijack expired staked Inhabitants and drain their island resource storage

- **Campaign / wave:** remaining-defi-categories, wave 40, agent 20
- **Slug:** `arrland` (Arrland / Pirates of the Arrland, Gaming, track `nft-gaming`, queue rank 1988)
- **Chain:** Polygon (137)
- **Status:** positive; live state at Polygon block 99827581 (ts 1798446904); no EX number assigned (parent assigns campaign EX IDs)

## Protocol and value-bearing deployments

Arrland is an on-chain pirate/island strategy game on Polygon. Pirates (Inhabitants ERC-721 `0xa1B3...` and Genesis Pirates ERC-1155 `0x5e0a...`) are staked in `ResourceFarming` and assigned to island storage; `IslandManagement` lets a player move resources from a staked pirate's assigned island to their capital island. The current controller registry is `CentralAuthorizationRegistry 0xdAf8728C9eD7CBCCf8E24226B0794943E394f778` (86 authorized contracts, admin Safe `0x0cEc288905316197bA3BBf2F19D94286d684fe43`).

Current registry values (queried through `getContractAddress(keccak256(key))` on Polygon):

| Key / role | Address | Notes |
|---|---|---|
| `IResourceFarming` | `0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` | **exploit target**; verified source `ResourceFarming.sol` |
| `IStorageManagement` | `0x9E01862A7Ec1865e047834356B19d8E81111C45D` | current storage manager; maps `Inhabitants` → `InhabitantStorage`, `Islands` → `IslandStorage` |
| `IResourceManagement` | `0x526edd73d8f331f7469b36e8485fce643b09bacb` | resource balances mapping `resources[contract][tokenId][resource]` |
| `IIslandManagement` | `0xa28F15cf6F9E616A8870563325A47765B92a0290` | public `transferResourceToCapital` |
| `IResourceTransferManagerV2` | `0xAa899BaBA49c0F0865eCc6ABe8659F449ccd37D7` | alternative path; requires Ship NFT + burns 0.1 ARRC; also trusts `isPirateStakedByOwner` |
| `IPirateEquipmentRegistry` | `0xaf7b1ee03c21d957c04cfd511b9ff508ba32642d` | holds 372 `ArrlandItems` NFTs; `_checkAndUpdateStaker` uses raw pirate ownership only |
| `IPirateManagement` | `0xf34582b7e481a83ef79037edd99dd4cdd5fd8d48` | skills used for farming output |
| `IResourceTypeManager` | `0xa35fc33434152819007c08a4b63adad3d8d09440` (exact address in `addresses/arrland.json` / `recon/authorized_names.json`) | 28 valid resource types |
| `IFeeManagement` | `0x83823206c23b3570027050d5da8b18bd1f5c814c` | `rumFeePerDay=1e18`, `maticFeePerDay=5e16`, recipient admin Safe |
| `IResourceFarmingRules` | `0x61fb18374c24870f6ced87a0ee0658a7ab823a5f` | registry target; code 12,371B; flagged not present in authorized_names snapshot |

Value-bearing tokens/contracts: RUM `0x14e5386f47466a463f85d151653e1736c0c50fc3` (18 decimals, approx. 1.64B supply, price $0.0000707), ARRC `0xe5fba6ddd3767175ae7125c334c665a2e018f785`, Inhabitants ERC-721 `0xa1B3Afc3e025C617BAc5BF89ed259FDb789d506C` (577 staked in ResourceFarming at pin; 405 expired), Genesis Pirates ERC-1155 proxy `0x5e0a64e69ee74fbaed5e4ec4e4e40cb4a45e3b6c` (implementation `0x208fe3ece6645840782d0859aa7b79db3555f42c`), Islands ERC-721 `0xd861AE58F9F098Ed0D6Fe6347288Ff26bda6aAD1`, Ships `0x4DAeE3D7888B1CFC61432815FF209A554fbc1884`.

Other value-holding contracts were reviewed and no direct unprivileged theft was found in them: `StakingRumARRC 0x111e...` (817,642 RUM), `StakingRumLP 0xEAf6...` (430,498 RUM + LP), `StakingRumLP 0xb943...` (206,258 RUM + LP), `GameRewards 0xbEB0...` (214,539 RUM), V1 `VestingMechanism 0x41e5...` (65,638,478 RUM; its over-vesting formula window is historical), V2 vestings `0x9D4E...` (251.7M RUM), `0xf41e...` (115.7M RUM), `0xda45...` (158.9M RUM), early V2-like `0xe49a...` (691,978 RUM), and admin Safe `0x0cEc...` (680,134 RUM). Their source is flattened in `work/arrland/src_flat/`. Full lineage for 4 known deployers, 65 created contracts, 86 authorized registry addresses and 72 code-hash clusters is in `work/arrland/recon/lineage.json` and `addresses/arrland.json`; one authorized address `0x03ae96932f0271f488a7e4a437ab2659c5494fc2` has no code and is flagged.

## Bug: missing ownership check in the `isRestake=true` branch of `farmResource`

Verified deployed source: `work/arrland/src_flat/137_0x2B448C5218c3aABf8517B5B3DE54b0E817231daF/contracts__ResourceFarming.sol` (solc 0.8.25; deployed code hash matches the current registry target).

Lines 158–208:

```solidity
function farmResource(
    address collectionAddress, uint256 tokenId, string memory resource,
    uint256 days_count, bool useRum, string memory resourceToBurn, bool isRestake
) public payable validPirateCollection(collectionAddress) {
    ...
    if (!isRestake) {
        stakePirate(collectionAddress, tokenId);                    // requires caller owns NFT
    } else {
        require(farmingInfo[collectionAddress][tokenId].tokenId == tokenId, "This pirate is not staked on this contract");
        // confirms NFT is held by this contract (ownerOf/balanceOf == address(this))
        require(block.timestamp >= farmingInfo[collectionAddress][tokenId].endTime, "Previous pirate work has not ended yet");
        // BUG: no require(farmingInfo[collectionAddress][tokenId].owner == msg.sender)
    }
    ...
    farmingInfo[collectionAddress][tokenId] = FarmingInfo({
        owner: msg.sender,                                          // overwrites previous owner
        ...
    });
    if (!isRestake) {
        workingPirates[msg.sender][collectionAddress].push(tokenId);
    }
    ...
}
```

`isPirateStakedByOwner` (lines 435–438) simply returns `farmingInfo[collection][tokenId].owner == owner`. The storage subsystem trusts this function as the authorization oracle for staked NFTs:

`InhabitantStorage.transferResource` (`137_0x437ff60e6b79da4983b3ea2306848f87064c92e4/.../InhabitantStorage.sol` lines 110–125, `_checkOwnership` lines 155–162):

```solidity
function transferResource(uint256 fromTokenId, address fromOwner, uint256 toTokenId,
    address toOwner, address toStorageContract, string memory resource, uint256 amount) external onlyAuthorized {
    _checkOwnership(fromTokenId, fromOwner);                       // passes after hijack:
    // _checkOwnership: nftCollection721.ownerOf(tokenId)==owner || resourceFarming.isPirateStakedByOwner(..., owner)
    uint256 fromStorageTokenId = _getAssignedStorage(fromTokenId);
    require(fromStorageTokenId != 0, "No storage token assigned");
    ...
    BaseStorage(storageContract).transferResource(fromStorageTokenId, fromOwner, toTokenId, toOwner, toStorageContract, resource, amount);
}
```

`IslandManagement.transferResourceToCapital` (`137_0xa28F.../contracts__IslandManagement.sol` lines 133–145) requires only that the caller has a capital island and that the caller satisfies the same spoofable ownership condition:

```solidity
require(_isERC1155(...) && balanceOf(user, tokenId) > 0
     || _isERC721(...) && ownerOf(tokenId) == user
     || resourceFarming.isPirateStakedByOwner(collection, tokenId, user), "User does not own this pirate token");
_transferResourceToIsland(user, collection, tokenId, capitalIslandId, resource, amount);
```

`_transferResourceToIsland` (lines 105–124) checks only destination island ownership, victim storage balance and destination capacity; `ResourceManagement.transferResource` (`137_0x526e.../contracts__ResourceManagement.sol` lines 48–65) is `onlyAuthorized` and has no ownership check of its own; it just subtracts `resources[fromContract][fromTokenId][resource]` and adds to the destination. Thus after `farmingInfo.owner` is overwritten to attacker, the entire resource balance of the island storage assigned to that pirate becomes transferable to the attacker's island.

`farmResource` itself is external/public payable; no role is required. For an attacker with no island, the only additional asset needed is one island NFT to call `setCapitalIsland` (or a Ship NFT + destination NFT for the pricier `ResourceTransferManager` path). The capital island is recoverable/reusable; the attacker does not need to own the victim's island or pirate NFT.

## Live on-chain state at pin (Polygon block 99827581)

RPC enumeration (`work/arrland/recon/exploit_state.json`, `exploit_summary.json`):

- `ResourceFarming` has **577 staked Inhabitants**; **405 have `endTime < 1798446904`** (expired at pin).
- 405 expired Inhabitants are assigned to **112 distinct island token IDs** (all 405 have assigned storage; none unassigned).
- **101 of those islands still hold resources**: total **100,616.424121344441011834** resource units (18-decimal units) across **38 island owners**.
- Resource breakdown (units): fish 19,314.44; bricks 14,671.17; cotton 8,226.25; citrus 8,174.04; coconut 7,718.13; wild game 6,987.10; tobacco 6,041.62; wood 4,588.11; meat 4,284.61; planks 3,385.57; pig 2,733.70; grain 2,325.41; plus bags, sugarcane, coconut liquor, barrels, stone, clay, crates and packed goods.
- Top at-risk islands: **island 1088 = 5,639.046 units** (32 expired assigned tokens, owner `0x72ca...`); island 1097 = 5,548.433 (2 expired); island 1098 = 5,224.055 (14 expired); island 3275 = 4,360.514 (3); island 22 = 3,645.375 (1); island 3279 = 3,634.915 (8); island 3330 = 3,397.198 (4); island 1110 = 2,780.447 (12); island 1111 = 2,682.742 (8); island 3277 = 2,540.687 (4).
- Because resources are held per **assigned island storage token**, not per pirate, draining one expired pirate assigned to an island drains the full balance of that island — including resources farmed by that owner's other (possibly still active) pirates.

## PoC (deployed-code fork test)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/arrland/fuzz/test/ArrlandExploit.t.sol` (self-contained Foundry test, no forge-std dependency). Run:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_40/work/arrland/fuzz
forge test --match-test test_exploit_hijack_expired_pirate_and_drain_island_resources -vv
```

Result (`work/arrland/evidence/poc.log`): **PASS**, Polygon block 99827581, gas 7,953,593, 45.9s.

Trace / assertions:

- Pin block hash `0x59992b590a8d2814e652ade4b343c83e79d2c7224a01bd9606e3bb5bc7adc107`, fork timestamp **1798446904**.
- Victim token **487** (`Inhabitants`): old `farmingInfo.owner = 0x0124b3ef01938106BBe79f04462D6944D78b6AE2`; old `endTime = 1787486476`; `ownerOf(487) == ResourceFarming`; assigned storage `(IslandNft, 3475)`.
- Victim island 3475 total resources before: **1,555,544,267,999,999,999,459** wei (= **1,555.544267999999999459** units).
- PoC models attacker acquiring one transferable island NFT: donor owner `0xbc695124...` transfers island **2** (6,000-unit capacity) to attacker `0x...bEEF`; attacker calls `setCapitalIsland(2)`.
- **Pre-hijack negative control:** attacker's `transferResourceToCapital(Inhabitants,487,"cotton",0.1e18)` reverts before hijack.
- **Hijack:** attacker calls
  `farmResource(Inhabitants, 487, "cotton", 1, false, "", true)` with `msg.value = 0.05 ether`.
  The `isRestake=true` branch sees token 487 staked, NFT held by `ResourceFarming`, prior `endTime` passed; it does **not** check owner; writes `farmingInfo[Inhabitants][487].owner = 0x...bEEF`, new `endTime = 1798533304`.
- `isPirateStakedByOwner(Inhabitants,487,0x...bEEF)` now returns **true**.
- **Drain:** for each of the 10 non-zero resource balances on island 3475, attacker calls `IslandManagement.transferResourceToCapital(Inhabitants,487,resource,balance)`.
- Victim island 3475 resources after: **0**; attacker island 2 resources after: **1,555,544,267,999,999,999,459 wei** (exact pre-balance).

Other candidate paths checked in the same source/fork reasoning:

- `claimResourcePirate` / `cancelFarming` call `unstakePirate`, which calls `removeWorkingPirate(msg.sender, collection, tokenId)`. An attacker who hijacked the entry has no `workingPirates[attacker][collection]` entry for the victim token; removing a missing token underflows/reverts (length-1 and copy loop), so the attacker cannot cleanly unstake or cancel farming and cannot steal the NFT itself. The resource-transfer path does not need `workingPirates`.
- `ResourceTransferManager.transferResourcesToDestination` is an alternative path (it also trusts `isPirateStakedByOwner`), but requires a Ship NFT and burns 0.1 ARRC; `IslandManagement` is cheaper and suffices.

## Before / after state

| State | Before | After |
|---|---|---|
| `farmingInfo(Inhabitants,487).owner` | `0x0124b3ef...6AE2` (victim) | `0x000000000000000000000000000000000000bEEF` (attacker) |
| `Inhabitants.ownerOf(487)` | `ResourceFarming` | `ResourceFarming` (NFT not moved) |
| `isPirateStakedByOwner(Inhabitants,487,attacker)` | false | true |
| Island 3475 resources | 1,555.544267999999999459 units | 0 |
| Attacker island 2 resources | 0 | 1,555.544267999999999459 units |
| `workingPirates[attacker][Inhabitants]` | empty | unchanged (attacker cannot add without owning a pirate) |

## Economics / positive net USD

At pin: POL price **$0.05469427** (DefiLlama, 2026-12-28), RUM price **$0.00007068**; FeeManagement `maticFeePerDay = 0.05 POL`, `rumFeePerDay = 1 RUM`. Attack cost per victim island = one hijack fee (0.05 POL) + gas for hijack and each resource transfer (PoC test gas 7,953,593 total; Polygon gas 276.25 gwei): `7,953,593 * 276.25 gwei = 2.19718 POL = $0.12016`; plus `0.05 POL = $0.00273`; total ≈ **$0.1229** per island (worst-case entire PoC test gas; actual batched/optimized attacker cost is lower). The capital island NFT is a reusable/recoverable asset (PoC models acquiring island 2; it can be resold with stolen resources or reused for the next victim).

Resource valuation: Arrland's litepaper/whitepaper documents 1 RUM/day burned per Pirate NFT during resource gathering and player-to-player resource/goods trade; sample `simulateResourceProduction` for pirate 487 gives 0.4–2 units/day for basic resources (e.g., cotton 0.4/day, fish 0.5/day, tobacco 0.533/day), so replacement cost is roughly 0.5–2.5 RUM per unit for basic goods, with advanced goods (bricks, barrels, packed goods) requiring extra inputs/burn. Using a deliberately conservative **2.5 RUM/unit** illustrative replacement value:

- PoC victim token 487 (1,555.544 units): `1,555.544 * 2.5 = 3,888.86 RUM = $0.2749`; net after `$0.1229` cost = **+$0.1520**.
- Top island 1088 (5,639.046 units): `5,639.046 * 2.5 = 14,097.6 RUM = $0.9964`; net at similar ~8M gas ≈ **+$0.87** (more if capacity requires fewer transfer calls than 10-resource PoC; top island has 15+ resource types).
- Aggregate 101 islands / 100,616.424 units: at 1 RUM/unit = 100,616 RUM = **$7.11 gross**; at 2.5 RUM/unit = **$17.78 gross**; at 5 RUM/unit = **$35.56 gross**; at 10 RUM/unit = **$71.12 gross**. Total gas for 101 islands is roughly ~100 * 8M * 276 gwei ≈ $9–12 worst-case plus 5.05 POL hijack fees ≈ $0.28, so cherry-picking the top ~20–30 islands gives clear positive net even at 1–2.5 RUM/unit; full 101-island sweep is positive at ~2.5 RUM/unit and above. Market/player prices in ARRC can exceed the RUM burn-cost proxy.

The exploit steals already-produced resources from 101 islands, so the attacker's net benefit is the player-market value of those units (use for island upgrades, trade for ARRC, or sell the loaded island NFT) minus sub-dollar gas/fees. No flash loan or oracle manipulation is required; the only capital lockup is one island NFT (potentially a Large/Huge island for capacity, recoverable on resale).

## Risks / fix

- **Primary fix:** in `ResourceFarming.farmResource`, in the `isRestake=true` branch require
  `farmingInfo[collectionAddress][tokenId].owner == msg.sender` before overwriting. Even better, never change `owner` on restake; keep the original owner stored separately and only allow the current owner (or an authorized game contract) to restake. Consider enforcing owner consistency in `isPirateStakedByOwner` against the role/registry and emitting an owner-change event only for legitimate migration.
- **Defense in depth:** in `InhabitantStorage.transferResource` / `IslandManagement.transferResourceToCapital`, verify the source NFT owner or a non-spoofable staking receipt and that the caller is the source island owner/authorized game contract; do not rely solely on `farmingInfo.owner`.
- **Operational:** the current `ResourceFarming` has no pause/upgrade guard visible in source; if an admin pause exists only via registry replacement, rotate `IResourceFarming` / freeze expired entries quickly. The `ResourceFarmingRules` registry target `0x61fb...` is not in the authorized list snapshot and should be verified by the team. `PirateEquipmentRegistry` holds 372 ArrlandItems NFTs; its `_checkAndUpdateStaker` uses raw pirate owner and was reviewed without finding a direct unprivileged item theft, but it remains a high-value secondary surface.

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/arrland/fuzz/test/ArrlandExploit.t.sol`; `foundry.toml` in same directory; fork RPC `https://polygon.drpc.org` (archive), block `99827581`.
- Log: `research/campaigns/remaining-defi-categories/waves/wave_40/work/arrland/evidence/poc.log`.
- Evidence state: `work/arrland/recon/exploit_state.json`, `exploit_summary.json`, `rf_inhabitant_farming.json`, `lineage.json`.
- No mainnet broadcasts, no private keys, read-only fork only.
