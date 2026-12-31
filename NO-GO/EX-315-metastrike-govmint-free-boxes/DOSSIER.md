# Metastrike — unguarded `govMint`/`govMintBatch` lets anyone mint the entire remaining paid BoxV3 inventory for free

**Status:** EXTRACTABLE — confidence **HIGH** (no EX number assigned; parent assigns this campaign's EX IDs from EX-01)  
**Target:** Metastrike (`metastrike`, queue rank 2072, category Gaming, primary track `nft-gaming`)  
**Chain:** BSC mainnet (chain ID 56), pinned block **141957000** (`0xf7f0dc5165dfb5326febb41c11fa432b8f1291664f933a045887c9bd11d6f02e`, ts 1798448622)  
**Primary contract:** `MetastrikeBoxV3Operator` `0xc81C42411c65eD25FE70dc2661D7b0374E51b1a7`  
**Related contracts:** `MetastrikeBoxV3` `0xA80baC5965c4b2393a20Df13E99646159cBDaCAA` (ERC-1155; operator has `MINTER_ROLE`), USDT `0x55d398326f99059fF775485246999027B3197955`  
**Address set:** `research/campaigns/remaining-defi-categories/addresses/metastrike.json` (64 contract deployments + lineage)  
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_42/work/metastrike/fuzz/test/MetastrikeExploit.t.sol`  
**Evidence:** `waves/wave_42/work/metastrike/evidence/pinned_state.json`; CI run **52270435199** (`waves/wave_42/work/metastrike/ci-artifacts/run-52270435199/.../ci-run-poc.log`)

---

## 1. Summary

`MetastrikeBoxV3Operator` is the sale/minter contract for Metastrike's three ERC-1155 loot-box collections (Donate Box, Genesis Box, Beginner Box), priced on-chain at 5.99, 19.99 and 49.99 USDT. It is intended to sell boxes through `mint()` / `mintBatch()` (which pull USDT via `transferFrom`), and reserve privileged supply operations for the default admin through `govMint` / `govMintBatch`.

**Both `govMint` and `govMintBatch` are declared `public` with no `onlyRole(DEFAULT_ADMIN_ROLE)` (or any role) modifier.** They remain only protected by `nonReentrant`, and they call `metastrikeBoxV3.mint(...)` from the operator contract, which legitimately holds `MINTER_ROLE` on `MetastrikeBoxV3`. Any unprivileged EOA/contract can therefore call:

- `govMint(attacker, tokenId, amount)` — up to `maxAmount = 10` per call, no payment; or
- `govMintBatch(attacker, [0,1,2], [9887,9967,9966])` — no per-token `maxAmount` check and no payment, draining the whole remaining supply in one call.

The operator takes **zero USDT** in these paths; its USDT balance (837.1179 USDT sale proceeds at the pinned block) is untouched, and the attacker pays only BSC gas. At block 141957000 the remaining unissued supply of the three box types is 9,897 + 9,967 + 9,966 = **29,830 boxes**, with protocol list value **59,283.03 + 199,240.33 + 498,200.34 = 756,723.70 USDT**.

A second missing-access-control bug exists in the same family: `MetastrikeBattlePassV2Operator.govRenew(address,uint256)` has no role check, allowing any caller to overwrite any holder's expiration (0 = unlimited pass). Also noted below as a latent (not currently armed) bug: `MetaMarketplace.cancelOffer()` has no creator check and `acceptOffer()` zeroes `offer.amount` before transferring the NFT; the offers array is empty and `offerOperating=false` at the pinned block.

---

## 2. Root cause and exact code

`MetastrikeBoxV3Operator.sol` (verified source, solc 0.8.20):

```solidity
// lines 238-261
function mint(uint256 _tokenId, uint256 _amount) public nonReentrant {
    require(checkTokenIdExists(_tokenId) == true, "_tokenId not exists");
    require(_amount > 0, "amount must larger than 0");
    require(_amount <= maxAmount, "can not exceeds max amount");
    BoxType storage boxType = boxTypes[_tokenId];
    require(boxType.minted + _amount <= boxType.supply, "can not exceeds box type supply");
    boxType.minted += _amount;
    boxType.token.transferFrom(msg.sender, address(this), boxType.price * _amount);
    metastrikeBoxV3.mint(msg.sender, _tokenId, _amount, "");
    ...
}

// lines 325-346 — MISSING onlyRole(DEFAULT_ADMIN_ROLE)
function govMint(
    address _user,
    uint256 _tokenId,
    uint256 _amount
) public nonReentrant {
    checkTokenIdExists(_tokenId);        // return value ignored
    require(_amount > 0, "amount must larger than 0");
    require(_amount <= maxAmount, "can not exceeds max amount");
    BoxType storage boxType = boxTypes[_tokenId];
    require(boxType.minted + _amount <= boxType.supply, "can not exceeds box type supply");
    boxType.minted += _amount;
    metastrikeBoxV3.mint(_user, _tokenId, _amount, "");
    emit BoxMint(_user, _tokenId, _amount, true);
}

// lines 348-370 — MISSING onlyRole(DEFAULT_ADMIN_ROLE)
function govMintBatch(
    address _user,
    uint256[] memory _tokenIds,
    uint256[] memory _amounts
) public nonReentrant {
    checkBatchLengths(_tokenIds, _amounts);      // return value ignored
    checkTokenIdsExists(_tokenIds);              // return value ignored
    for (uint i = 0; i < _tokenIds.length; i++) {
        BoxType storage boxType = boxTypes[_tokenIds[i]];
        require(boxType.minted + _amounts[i] <= boxType.supply, "can not exceeds box type supply");
        boxType.minted += _amounts[i];
        metastrikeBoxV3.mint(_user, _tokenIds[i], _amounts[i], "");
    }
    emit BoxMintBatch(_user, _tokenIds, _amounts, true);
}
```

By contrast, all real admin functions in the same file (`govAddBoxType`, `govChangeBoxType*`, `govSetMaxAmount`, `govSetMetastrikeBoxV3`, `govWithdraw`) correctly carry `onlyRole(DEFAULT_ADMIN_ROLE)`. The omission on `govMint`/`govMintBatch` is clearly a bug, not an intentional open mint: `govMint` requires `_amount <= maxAmount` while the public sale `mint` charges `boxType.token.transferFrom(...)`. `MetastrikeBoxV3.mint` is `onlyRole(MINTER_ROLE)` and the operator was granted `MINTER_ROLE` (`hasRole(MINTER_ROLE, 0xc81c...) = true` at pinned block), so the built-in access control of the box token does not stop the call — it only checks the operator contract.

Additional consequence: `govMintBatch` does **not** enforce `maxAmount` or `_amount > 0`, allowing the complete remaining supply of all three box types to be minted in a single transaction.

---

## 3. Pinned on-chain state (block 141957000)

`MetastrikeBoxV3Operator.boxTypes(uint256)` at block 141957000:

| tokenId | name | supply | minted | burned | price (USDT, 18 decimals) | token | active | remaining `supply-minted` |
|---:|---|---:|---:|---:|---:|---|---|---:|
| 0 | Donate Box | 10,000 | 103 | 90 | 5.99e18 | USDT | true | **9,897** |
| 1 | Genesis Box | 10,000 | 33 | 27 | 19.99e18 | USDT | true | **9,967** |
| 2 | Beginner Box | 10,000 | 34 | 34 | 49.99e18 | USDT | true | **9,966** |

- `MetastrikeBoxV3` circulating supply (`totalSupply(id) = minted - burned`): id0 = 13, id1 = 6, id2 = 0.
- Operator USDT balance: **837,117,900,000,000,000,000 = 837.1179 USDT**.
- `maxAmount = 10`; `metastrikeBoxV3 = 0xa80bac5965c4b2393a20df13e99646159cbdacaa`; `paused = false`; `MINTER_ROLE` held by operator = true; `BURNER_ROLE` held by operator = true.
- Attacker `0x000000000000000000000000000000000000bEEF` box balances before: 0 / 0 / 0; USDT balance before: 0.
- `MetaMarketplace`: 269 listings (57 active with available=1; all 57 NFTs verified held by marketplace at pinned block), offers array length = 0, `listingOperating=true`, `offerOperating=false`, `marketFee=2500`, `marketTreasury[MTS]=9885.325 MTS` equal to contract MTS balance. No active offers, so `cancelOffer` is not currently armed.
- `MetastrikeBattlePassV2Operator`: USDT balance 90.57; `price=29.99e18`; `expirationSeconds=3,888,000` (45 days); holder `0xCaAde72414bf7eb3263251446454FD217Ab83Aec` (owner of BattlePassV2 tokenId 1) has expiration `1,716,089,344`.

---

## 4. Exploit path (unprivileged, executable now)

Preconditions: none (no role, no capital, no oracle/time dependency).

1. From any address `A` (PoC uses `0x000000000000000000000000000000000000bEEF`), call
   `MetastrikeBoxV3Operator.govMint(A, 0, 10)`.
   - `A` receives 10 Donate Box ERC-1155 tokens (id 0); `boxTypes[0].minted` becomes 113.
   - No USDT is transferred; `msg.sender` needs no USDT balance or allowance.
2. From the same address, call
   `MetastrikeBoxV3Operator.govMintBatch(A, [0,1,2], [9887,9967,9966])`.
   - `boxTypes[0..2].minted` reaches `[10000, 10000, 10000]` (caps exhausted).
   - `A` receives 9,887 Donate Box + 9,967 Genesis Box + 9,966 Beginner Box = 29,830 ERC-1155 tokens.
   - `A`'s final box balances: `9897, 9967, 9966`; USDT spent = 0; operator USDT balance unchanged at 837.1179 USDT.
3. Optional: sell/transfer the boxes on the Metastrike game/secondary market at any price above gas. (BoxV3 is standard transferable ERC-1155; transfers are permissionless.)

Because `govMintBatch` has no `maxAmount` check and loops arbitrary `_amounts`, the whole remaining inventory is minted in one call; an attacker can also repeat `govMint` 2,983 times (10 per call) if they prefer.

### Before / after state

| State item | Before (block 141957000) | After PoC |
|---|---:|---:|
| `boxTypes[0].minted` | 103 | 10,000 |
| `boxTypes[1].minted` | 33 | 10,000 |
| `boxTypes[2].minted` | 34 | 10,000 |
| `BoxV3.balanceOf(attacker, 0)` | 0 | 9,897 |
| `BoxV3.balanceOf(attacker, 1)` | 0 | 9,967 |
| `BoxV3.balanceOf(attacker, 2)` | 0 | 9,966 |
| `BoxV3.totalSupply(0/1/2)` (circulating) | 13 / 6 / 0 | 9,910 / 9,973 / 9,966 |
| Attacker USDT | 0 | 0 |
| Operator USDT | 837.1179 | 837.1179 |
| Gas used (both txs in fork test) | — | 518,605 gas |

---

## 5. Economics

Protocol list prices (the on-chain `boxTypes.price` used by the paid `mint()` path):

| Box | Quantity minted free | Unit price (USDT) | Nominal value (USDT) |
|---|---:|---:|---:|
| Donate Box (id 0) | 9,897 | 5.99 | 59,283.03 |
| Genesis Box (id 1) | 9,967 | 19.99 | 199,240.33 |
| Beginner Box (id 2) | 9,966 | 49.99 | 498,200.34 |
| **Total** | **29,830** | — | **756,723.70** |

- Capital required: **0** (no USDT approval, no flash loan, no MTS purchase). The only cost is BSC gas: PoC used 518,605 gas for both transactions; at typical BSC gas prices this is negligible (<$1) and is the same regardless of whether the attacker also sells boxes.
- No slippage/price impact on-chain because no pool trade is required to mint. Realization of full USD value depends on external/in-game demand for the boxes (no on-chain AMM for BoxV3; `MetaMarketplace` does not have BoxV3 configured as an allowed collection at pin: `nfts(0xA80b...).allowed=false`). Even if boxes liquidate at 1% of protocol list price, gross value is ~$7,567 versus <$1 gas — positive net. The protocol itself had 29,830 unsold units it sold at these prices, so the mint destroys that inventory/revenue outright even without immediate resale.
- Lockup: none; boxes are transferable immediately.

---

## 6. Secondary findings (same target, same pinned block)

1. **`MetastrikeBattlePassV2Operator.govRenew` missing access control** (`0xD087C6Ca708f07c14a0ACD1bbD9e1AbeeF38e93D`). `govRenew(address _user, uint256 _expiration)` is `external` with no role modifier; it writes `holder.expiration = _expiration` for any existing holder. In the PoC, attacker `0xbEEF` calls `govRenew(0xCaAde...Aec, 0)` and changes expiration from `1,716,089,344` to `0`. Code treats `expiration == 0` as unlimited (`renew()` requires `holder.expiration != 0`, otherwise "user already has unlimited battle pass"), so any holder can self-approve an unlimited pass and bypass 29.99 USDT renewals; anyone can also grief any holder by setting a past/zero expiration or arbitrary value. No direct token theft; BattlePassV2 is soulbound ERC-721. Primary impact is paid-entitlement bypass / arbitrary holder-state mutation. Fix: add `onlyRole(MINTER_ROLE)` / appropriate admin role and validate `_expiration`.
2. **`MetaMarketplace` latent offer bugs** (`0x5aFED82DAeDc7fB94ff3Bc3FC81D46dd2F65d5E9`, holds 9,885.325 MTS marketTreasury). `cancelOffer(_offerId)` never checks `msg.sender == offer.creator` and refunds `offer.amount * offer.unitPrice` to the caller; any caller could steal escrowed offer payments if any offer existed. `acceptOffer(_offerId)` has no seller check and sets `offer.amount = 0` *before* calling `_transferAsset(..., offer.amount, ...)`, so for ERC-1155 offers it pays the seller from escrow while transferring 0 NFTs (and for ERC-721 it reverts because `_transferAsset` requires amount==1). **Not armed at pinned block**: `offers.length == 0` (storage slot 3 = 0; `offers(0)` reverts) and `offerOperating == false` (createOffer/acceptOffer pause), so no current extraction; flag as latent if owner re-enables offers. `marketTreasury` 9,885.325 MTS is withdrawable only by owner via `withdraw`.
3. **`MetaStrikeBox` openBox2 modifier typo (`0x3a7d...`)**: `whenOpenBox2Operating` checks `openBoxOperating` (true) instead of `openBox2Operating` (false), making `openBox2` reachable; however `randomRegistry = 0x0`, so the verichains call reverts at decode, and the function only burns caller-owned boxes / charges MTS fee; not currently extractable.

Other value-holding contracts were reviewed and found no unprivileged gain at pin: vesting contracts (only owner-configured user claims; owner renounced on some and claims pay only `msg.sender` allocations), staking V2/V3/LP/Fixed (periods finished; standard Synthetix accounting; penalty/cooldown; no free rewards on new stake because `updateReward` sets `userRewardPerTokenPaid` on entry; V3 requires NFT ownership and has zero totalSupply), airdrop (standard merkle with `claimed` set before transfer; roots nonzero; merkle proofs unavailable to attacker), MetaLuckyNumber (claim only owner-set `userClaimable`), ConversionMTT (MTT token address is zero/unset on both ConversionVestingMTT and ConversionStakingMTT; no MTT held; standard MTS transferFrom), boxes/battlepasses (paid `mint`/`buy` paths pull token before NFT mint; nonReentrant on the sale variants; no zero-price active sales), MetaMetal/MetaStrikeCore/DAO mint (payments pulled, mint restricted; DAO sell 0 sold=supply), and the `Lock` contracts (1 gwei each, unlock 2030, owner-only).

---

## 7. Proof of concept / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_42/work/metastrike/fuzz/` (`foundry.toml`, `test/MetastrikeExploit.t.sol`, `run.sh`).

GitHub Actions CI (machine `github-actions`, run **52270435199**, job `poc`, timeout 30m, artifact dir `waves/wave_42/work/metastrike/ci-artifacts/run-52270435199/`):

```bash
bash ci/ci_heavy.sh --wave 42 --slug metastrike --job poc --timeout 30 \
  --command 'TEST_LABEL=poc bash fuzz/run.sh --match-test "test_poc|test_access_control|testFuzz" -vv'
```

CI log result (from `ci-run-poc.log`):

```
Ran 4 tests for test/MetastrikeExploit.t.sol:MetastrikeExploitTest
[PASS] testFuzz_govMint_free_for_arbitrary_caller(uint8) (runs: 1000, μ: 121071, ~: 121071)
[PASS] test_access_control_control_govWithdraw_reverts() (gas: 37678)
[PASS] test_poc_govMintBatch_drains_free_box_inventory() (gas: 518605)
Logs:
  free boxes minted: 29830
  nominal USDT value: 75672370
[PASS] test_poc_govRenew_unauthorized_unlimited_pass() (gas: 76681)
Logs:
  holder: 0xCaAde72414bf7eb3263251446454FD217Ab83Aec
  expiration_before: 1716089344
  expiration_after: 0
Suite result: ok. 4 passed; 0 failed; 0 skipped; finished in 1.02s
```

Local reproduction (uses a public archive BSC RPC; pinned block 141957000):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/metastrike/fuzz
FORK_URL=https://bsc.publicnode.com forge test --match-test "test_poc|test_access_control|testFuzz" -vv
```

Gas used by `test_poc_govMintBatch_drains_free_box_inventory`: 518,605 (both calls). No mainnet broadcasts; all tests are read-only forks.

---

## 8. Risks / caveats and fix

- **Resale liquidity risk:** the nominal $756,723.70 uses the protocol's own on-chain `boxTypes.price`; there is no on-chain BoxV3 AMM/pool and `MetaMarketplace` does not allow BoxV3 at pin, so attackers must realize value through the game/secondary market. Even at a deep discount, zero capital and <$1 gas make the exploit net-positive; descending 29,830 paid NFTs from the protocol's own sale inventory is a direct unauthorized mint.
- **Admin trust:** the owner can `govWithdraw` accumulated USDT and pause, but the operator is not paused and the missing role checks cannot be mitigated by pause (`govMint`/`govMintBatch` have no `whenNotPaused`).
- **Fix:** add `onlyRole(DEFAULT_ADMIN_ROLE)` (or a dedicated `GOV_MINTER_ROLE`) to `MetastrikeBoxV3Operator.govMint` and `govMintBatch`; require `checkTokenIdExists(_tokenId)` with `require`; add `_amount > 0` and `_amount <= maxAmount` checks to `govMintBatch`; add role guard + expiration validation to `MetastrikeBattlePassV2Operator.govRenew`; add creator check to `MetaMarketplace.cancelOffer`, fix `acceptOffer` to transfer before zeroing and require seller; correct `whenOpenBox2Operating` modifier.
- **Falsifier / what would overturn:** if at the pinned block `hasRole(MINTER_ROLE, 0xc81c...)` were false (it is true), or `govMint`/`govMintBatch` reverted for an arbitrary caller (CI PoC succeeds and mints 29,830 tokens with zero USDT delta), or the call only minted to a privileged address/required payment. No such guard exists in verified source or on-chain state.
- **Address/lineage confidence:** all 64 Metastrike contracts are drawn from two deployer EOAs via CREATE nonce enumeration and verified on two BSC RPCs; no other chain/family/value-holding contract found. `govMint`/`govMintBatch` are live at the pinned block and `MetastrikeBoxV3` has `MINTER_ROLE` granted to the operator.
