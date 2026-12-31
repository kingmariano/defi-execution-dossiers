# PixelDeed — EXTRACTABLE: `burnForMerge` burns an actively rented NFT, orphan­ing the renter's paid rental while the owner re-mints the same grid cells for free

- **Campaign / wave / agent:** remaining-defi-categories, wave 43, agent 4
- **Slug:** `pixeldeed` (PixelDeed, NFT Marketplace, track `nft-gaming`, queue rank 2105)
- **Chain:** Robinhood Chain (chain id 4663), primary and only chain
- **Pinned block:** `148286422` (`0xe525e90bf0bf2887b3bf6c76b709aa0abc0896535944cb928389adcc5f5a010d`, ts `1798453872`)
- **Status:** positive; no EX number assigned (parent assigns campaign EX IDs)

## Protocol and value-bearing deployments

DefiLlama lists `pixeldeed` with `module: dummy.js`, chain `Robinhood Chain`, TVL 0 and no addresses. Full discovery (website Next.js bundle + Blockscout + RPC + creator lineage) finds four immutable, verified contracts deployed by EOA `0x99eAA018Ca518D79be021C62A9919DC0c1013C29` at blocks 48028161–48028163:

| Role | Address | Runtime size/hash | Source / creation |
|---|---|---:|---|
| Core grid NFT (`PixeldeedNFT`, ERC-721/2981/AccessControl/CellRegistry) | `0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810` | 15,389 B / `0x96a216e532f86ef6abdcfb324cc205fcbefe5f7e29f68185c08d49d6c8930571` | Verified Blockscout `PixeldeedNFT.sol` (solc 0.8.24); CREATE tx `0x2e7946311cb5cb4487e5c090b2642d54c743a60a219fc2b1d8311ff297040ea8` |
| Secondary marketplace (`Marketplace`) | `0xfCb0Db509dBBF995F692f7B84Ab8423542270DeF` | 4,790 B / `0x323bc2bfbddf7bcaaadd99d25f2449b7a95c7d60e1ce7591c3bd791ae92c607e` | Verified `Marketplace.sol`; 550 bps fee + 250 bps ERC-2981 royalty; CREATE tx `0x940d2029...` |
| Merge/split controller (`MergeController`) | `0xDa22790487177788F2e221618415bb91fCcA69c3` | 5,873 B / `0x6fdccf88a8ef7b706d554f422b858b5e16690737b4a2ced388ab43dbc4467b9e` | Verified `MergeController.sol`; has `MERGE_CONTROLLER_ROLE` on NFT; `rentalManager=0xF26Be69a...`; CREATE tx `0x08e26660...` |
| Rental manager (`RentalManager`) | `0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7` | 5,641 B / `0xcfd788fd4b255653a89e4ca4b2f9c06e7b1f7f75ec6a09d8f00584db98b766db` | Verified `RentalManager.sol`; 250 bps fee; has `RENTAL_MANAGER_ROLE` on NFT; CREATE tx `0x3421fb7f...` |

Lineage sweep: creator `0x99eAA018...` has 105 normal txs on Robinhood Blockscout and exactly these four `contractAddress` creations; no factory and no other value-holding cluster. The three calls from that EOA to `0x4cD00E387622C35bDDB9b4c962C136462338BC31` are to external `RelayDepository` (CREATE2-deployed by the deterministic deployer, Blockscout flags scam), not PixelDeed. Full details in `addresses/pixeldeed.json` and `waves/wave_43/work/pixeldeed/recon/pixeldeed_state_pin.json`.

At the pin: `currentPhase = 4` (Public, free mint), `nextTokenId = 1631`, `adminPhaseCellsMinted = 1000`, all **10,000 / 10,000** grid cells occupied; `Marketplace` 550 bps, `RentalManager` 250 bps; all four contracts hold 0 ETH and no NFTs; treasury `0x56e6c7A1Ed5B9bE41785c89e1ccc2297d470EEF8`; deployer holds `DEFAULT_ADMIN_ROLE` and `ADMIN_MINTER_ROLE`; `MERGE_CONTROLLER_ROLE` only on MergeController, `RENTAL_MANAGER_ROLE` only on RentalManager. There are 43 active marketplace listings and 14 active rental listings, but **0 `Rented` events ever** (`rentalOf` empty at pin).

## Bug: direct owner burn bypasses the active-rental guard

`MergeController` deliberately blocks merge/split of a currently rented token (source comment lines 18–24 and `_requireNotRented` lines 61–64):

```solidity
/// ... `merge()`/`split()` can block a token that's currently rented out — burning
/// a token mid-rental would silently orphan the renter's paid-for, still-active
/// rental record (RentalManager keys rentals by tokenId; the new token ... has a different id),
/// letting an owner merge/split out from under a renter who already paid.
function _requireNotRented(uint256 tokenId) internal view {
    if (address(rentalManager) == address(0)) return;
    if (rentalManager.userOf(tokenId) != address(0)) revert TokenCurrentlyRented(tokenId);
}
```

`RentalManager.rent()` (lines 102–133) takes the full rent up-front, stores `rentalOf[tokenId] = ActiveRental(renter, expiresAt)`, and pays `ownerProceeds` directly to `nft.ownerOf(tokenId)` (no escrow, no refund/cancel path). `PixeldeedNFT.burnForMerge` (lines 369–374) is the owner's direct burn path and has **no rental check**:

```solidity
function burnForMerge(uint256 tokenId) external {
    if (ownerOf(tokenId) != msg.sender) revert NotTokenOwner();
    _burnAndFree(tokenId);
}
```

`_burnAndFree` calls `_freeRectangle` (clears the CellRegistry bitmap bits), `_burn` (ERC-721 burn), and deletes `positionOf`/`metadataOf`, but never touches `RentalManager.rentalOf[tokenId]`. `editAdAsRenter` still succeeds afterwards because it only checks `rentalOf` and `expiresAt`, and writes metadata for a burned tokenId (no NFT exists). The renter loses the paid service (the token and its ad content are gone), and the owner can recover the exact same land via `mintPublic` because the freed cells can be re-claimed for free by a fresh address in the active Public phase.

A malicious owner contract can even burn atomically inside the `owner.call{value: ownerProceeds}("")` payment callback of `RentalManager.rent()` (line 124), so the renter's `rent()` transaction succeeds while the NFT is destroyed in the same transaction and the renter has no window to react.

## Exploit path (minimal)

1. Attacker owns any PixelDeed token (e.g. token `1`, 20×20 cells at (40,40), area 400 ≤ `MAX_CELLS_PER_MINT=2500`; alternatively buys one of the 43 active listings; attacker may be a contract implementing `onERC721Received`/`receive`).
2. `RentalManager.listForRent(tokenId, pricePerDay, 1, 1)` (owner lists; 14 other listings show normal live usage).
3. Victim renter calls `RentalManager.rent{value: 0.01 ether}(tokenId, 1)`. Contract stores `rentalOf[tokenId] = (victim, now+1 day)`, sends 97.5% (`0.00975 ETH`) to attacker and 2.5% (`0.00025 ETH`) to treasury.
4. Attacker calls `PixeldeedNFT.burnForMerge(tokenId)` (or executes it in the `receive()` callback during step 3's payment). `ownerOf(tokenId) == msg.sender` passes; no rental check exists; cells are freed and token is burned; `rentalOf[tokenId]` remains pointing at the victim.
5. Attacker uses a fresh address (or any address with `publicClaimed == false`) to call `mintPublic(originX, originY, w, h)` on the now-free rectangle (Public phase, free mint). `nextTokenId` advances and a new equivalent land NFT is minted to the attacker's new address.
6. Attacker keeps the 0.00975 ETH rent and the land NFT; victim paid 0.01 ETH for a rental whose token no longer exists. Repeat with a new fresh mint address each cycle.

## Before / after state (pinned block 76317486 for Base; Robinhood pin 148286422; exact values from fork test)

| Variable | Before | After `rent()` | After `burnForMerge()` + `mintPublic()` |
|---|---|---|---|
| `PixeldeedNFT.ownerOf(1)` | owner (attacker) | owner (attacker) | old id 1 reverts (`ERC721NonexistentToken`); new id `1632` owner = attacker fresh wallet |
| `CellRegistry` cells of token 1 `(40,40,20,20)` | occupied (`isRectangleFree=false`) | occupied | free after burn → re-occupied by token 1632 (`isRectangleFree=false`) |
| `RentalManager.rentalOf(1)` | `(0,0)` | `(victim, now+86400)` | unchanged `(victim, now+86400)` for burned tokenId |
| Attacker ETH | `B` | `B + 0.00975 ETH` (minus gas) | `B + 0.00975 ETH - gas` |
| Treasury ETH | `T` | `T + 0.00025 ETH` | unchanged |
| Victim renter ETH | `V` | `V - 0.01 ETH` | `V - 0.01 ETH`; `editAdAsRenter` still writes only deleted metadata |
| Protocol contracts ETH | 0 | 0 | 0 |

PoC fork test (passed locally and in CI run 52284819804: 8/8 tests PASS, 3 fuzz tests × 1000 runs, invariant 2000 calls 0 reverts): `waves/wave_43/work/pixeldeed/test/PixelDeedFork.t.sol::test_rental_burn_asset_reclaim_poc` asserts `ownerOf(1)` reverts after burn, `isRectangleFree(40,40,20,20)==true`, `userOf(1)==RENTER` (orphaned), fresh `mintPublic(40,40,20,20)` mints token `1632` to the re-minter, and `RentalManager.balance==0` (no refund path). Additional invariants/fuzz tests in the same workdir cover marketplace/rental conservation and merge/split tiling. CI log: `waves/wave_43/work/pixeldeed/ci-artifacts/run-52284819804/audit-ci-w43-pixeldeed-fuzz3/ci-run-fuzz3.log`.

## Economics

- Rent example: `0.01 ETH` for 1 day (`minDays=1`); attacker receives `0.00975 ETH`; treasury fee `0.00025 ETH`; victim loses `0.01 ETH`. At pin Blockscout exchange rate ~$1,536/ETH, gross attacker gain ~$14.98 per 1-day rental (minus Robinhood gas, very low), and the attacker keeps the land by re-minting the freed rectangle for free (only gas + one fresh EOA required).
- Capital/gate: attacker must own a token (temporary capital, recoverable as the same land after re-mint) and needs a renter to call `rent()` on the listed token (14 live rental listings show the flow is live; 0 `Rented` events so far — realization is conditional on victim renter). No admin/governance role is needed; `burnForMerge` owner check is satisfied by the token owner. A contract owner can make the theft atomic by burning inside the ETH payment callback during `rent()`.
- Repeatability: after re-minting, list again and repeat indefinitely (fresh addresses are free to mint while `currentPhase=4` and grid cells are free).

## Risks, limitations and classification

- This is an unprivileged token-owner path (no admin role); it steals the renter's up-front rent and violates the explicit protocol invariant that an active rental prevents burning. Missing check is a direct omission in `PixeldeedNFT.burnForMerge` (the merge/split path already enforces the same invariant).
- Requires a renter counterparty to call `rent()`; at pin there are 0 rental executions, so the exploit is currently **conditional on a renter** (not `executable_now` against existing protocol-owned funds). It does not drain protocol ETH (the contracts hold 0 ETH); the loss is the renter's payment and the broken rental entitlement.
- Fix: in `PixeldeedNFT.burnForMerge`, require no active rental (e.g., mirror `MergeController._requireNotRented` by checking a rental-manager pointer / `userOf(tokenId)==address(0)`), or remove owner burn while rented; additionally clear/refund `RentalManager.rentalOf[tokenId]` on any burn and prevent `editAdAsRenter` on burned tokenIds.
- Reproduction: fork Robinhood Chain block `148286422` with `RH_ARCHIVE_RPC=https://robinhood.drpc.org` (or any archive RPC); `forge test --match-test test_rental_burn_asset_reclaim_poc -vvv` from this target workdir (see `waves/wave_43/work/pixeldeed/foundry.toml`; deployer sources in `src_verified/`). CI run 52284819804 success: 8/8 tests (7 fork tests incl. PoC + 3 fuzz tests ×1000 runs + invariant 2000 calls/0 reverts); artifacts at `waves/wave_43/work/pixeldeed/ci-artifacts/run-52284819804/` and recorded in `waves/wave_43/results/pixeldeed.json`.
