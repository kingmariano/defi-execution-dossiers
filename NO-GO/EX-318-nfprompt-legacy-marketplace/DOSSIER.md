# NFPrompt — Legacy NftMarketplace v0 `listItem` seller spoof + residual approvals (BSC)

- **Protocol:** NFPrompt (NFT Marketplace / AI-generated NFT platform)
- **Chain:** BSC mainnet (chain ID 56); opBNB deployments also mapped and non-extractable
- **Queue rank:** 2087 (wave 42, agent 20)
- **Verdict / confidence:** EXTRACTABLE / HIGH
- **Campaign EX number:** not assigned (parent assigns EX IDs)

## Addresses

| Role | Address | Notes |
|---|---|---|
| Vulnerable legacy marketplace | `0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4` | NftMarketplace v0, deployed by `0x9a940d63e18180e01652179D415639f7d7d05f3B` nonce 0; runtime 7656 bytes, codehash `0xa33926bf05d7b41df1e6039a90c0f48a5e53ad1ed34613d3abe42ae64ea37525`; `marketStatus=true`; admin Safe `0x2589c0b673b2033ca7a064580adb73273182cbd0`; beneficiary Safe `0x9071CbbC6cF6AC7dE7cbAA5161878a6E3f902007` |
| Nft721 collection (NFPMT) | `0x4cb680a2589d742c30556e359a352f9C511EeF54` | Standard ERC-721; deployed by `0x9a940d63...` nonce 1; runtime 14401 bytes, codehash `0x3dca2f9ee91963bf4ea23891dd6620d667a0b657acc65fc7719fdf541aa4a474` |
| Victim token 8 owner | `0x2F5c3C5f387FFbb86039F139AD96BE534765ed7b` | Owns tokenId 8 at block 141968000; `isApprovedForAll(victim, 0x203b) == true` and approved to current v2 |
| Alternate sampled victim | `0xcF22A710ca424730C7D0560E3461C5eE777BbFa1` | Owns tokenId 10; also approved to `0x203b` in sampled first 40 tokens |
| Patched legacy marketplace | `0x2239cd9e6487ce40A74d589647Ed395f5c2092a1` | Same deployer nonce 284; `marketStatus=true`; includes `msg.sender == seller` check; rejects spoof |
| Paused legacy marketplace | `0xfb8cd07ab53b18834491f5ce276e62725c0199cb` | Same deployer nonce 54; `marketStatus=false` |
| Current marketplace v2 proxy | `0x27b0F2B249D48a0f48ae874646267872Dc209EDe` | Proxy impl slot `0x1c6c10f0835afcdbef537cd21469a8909b5f3c47`; ProxyAdmin `0xee87acaadbed5f1105c4cbd5eb6c66175784b6a8`; fee beneficiary Safe `0x58d296c30268c43bf6b8248f43adf75e335d3bd1` |
| Legacy beneficiary Safe | `0x9071CbbC6cF6AC7dE7cbAA5161878a6E3f902007` | Safe v1.3.0, threshold 2/3; owners `0x5D0cC1f3cAd2aE238b1fB99D059633F0bFb787C1`, `0xf8d17eB4DDEAe05bBAFF2D47a0D931a816DB35BB`, `0x6Cd56293cbD958552bD41B8b6E2DEBC0e5175f46`; modules `[]` |

Full inventory, proxy/admin slots, code hashes and lineage are in `research/campaigns/remaining-defi-categories/addresses/nfprompt.json` and the target evidence folder.

## Bug

Legacy NftMarketplace v0 `0x203b` exposes:

```solidity
listItem(address nftAddress, address seller, uint256 tokenId, uint256 price)
```

The function checks that `seller == IERC721(nftAddress).ownerOf(tokenId)` and that
`isApprovedForAll(seller, address(this)) == true`, but it **does not check
`msg.sender == seller`**. Any unprivileged caller can therefore create a listing on behalf
of any owner who has granted the marketplace `ApprovalForAll`.

`buyItem(nftAddress, tokenId)` requires `msg.value == listing.price`, pays royalty,
market fee and seller proceeds, deletes the listing, and calls
`safeTransferFrom(listedItem.seller, msg.sender, tokenId)`. The transfer succeeds because
the victim's `ApprovalForAll` to `0x203b` is still live.

The legacy contract pays the beneficiary Safe using a 2300-gas stipend (`.transfer`).
Calling it cold reverts `OutOfGas` at the Safe fallback. The attacker contract warms the
Safe proxy slot 0 and singleton code/storage in the same transaction by calling
`masterCopy()` and `getThreshold()` before `buyItem`, after which the 2300-gas payout
succeeds.

## Attack path

1. Deploy an attacker contract implementing `onERC721Received(...) returns (0x150b7a02)`.
2. In one transaction call `ISafe(0x9071...).masterCopy()` and
   `ISafe(0x9071...).getThreshold()` to warm the Safe beneficiary.
3. Call `0x203b.listItem(NFT, victim, 8, 1)`.
   - `seller == ownerOf(8)` is true.
   - `isApprovedForAll(victim, 0x203b)` is true.
   - Missing `msg.sender == seller` lets the attacker contract create the listing.
4. Call `0x203b.buyItem{value: 1}(NFT, 8)`.
   - Royalty: `0`.
   - Market fee: `(1 * 250) / 10000 = 0`.
   - Seller (victim) receives `1 wei`.
   - Listing is deleted.
   - `safeTransferFrom(victim, attacker, 8)` transfers the NFT to the attacker contract.
5. Repeat for every token whose owner retains `ApprovalForAll` to `0x203b`.

## Before / after state (block 141968000)

| Field | Before | After |
|---|---|---|
| `ownerOf(8)` | `0x2F5c3C5f387FFbb86039F139AD96BE534765ed7b` (victim) | attacker contract |
| Attacker NFT balance | 0 | 1 |
| Victim NFT balance | 1 | 0 |
| Victim BNB balance | `X` | `X + 1 wei` |
| `isApprovedForAll(victim, 0x203b)` | true | true (approval not revoked) |
| `marketStatus` | true | true |
| Legacy market BNB balance | 0 | 0 |
| Listing `(NFT, 8)` | empty | empty (consumed on buy) |

## Economics

- Lowest active comparable listing observed at the pinned snapshot: **0.01 BNB**
  (`0x2239` token 7); current v2 active listings are 0.03–0.06 BNB. Using **0.01 BNB**
  as a conservative value: `10,000,000,000,000,000 wei`.
- Attacker pays `1 wei` price plus gas. Attack-path gas measured at block 141968000:
  `≈447,145` gas (PoC test gas `522,547` includes attacker-contract deployment) at
  `0.05 gwei` (`50,000,000 wei/gas`) → `22,357,250,000,000 wei` (`0.00002235725 BNB`).
- Net value gain per NFT:
  `10,000,000,000,000,000 - 1 - 22,357,250,000,000 = 9,977,642,749,999,999 wei`
  = `0.00997764275 BNB` ≈ **$4.55** at BNB `$456.13`.
- The path is repeatable across residual approvals (tokenIds 8 and 10 both approved in the
  sampled first 40 tokens), so aggregate value is larger; realized USD depends on exit
  liquidity for the stolen NFTs.
- No capital lockup, no flash loan, no privileged role, no oracle/timing gate.

## PoC

- Source: `research/campaigns/remaining-defi-categories/waves/wave_42/work/nfprompt/fuzz/test/PoC_LegacyMarketplace.t.sol`
- Tests:
  - `test_exploit_steal_approved_nft_token8` — **PASS**, gas `522,547`
  - `test_control_patched_marketplace_rejects_spoof` — **PASS**, gas `89,995`
- Fork: BSC mainnet block `141968000` via `https://bsc.publicnode.com`
- CI run: `52283949278` (`machine: github-actions`), log:
  `research/campaigns/remaining-defi-categories/waves/wave_42/work/nfprompt/ci-artifacts/run-52283949278/audit-ci-w42-nfprompt-poc/ci-output/poc.log`

Control results:
- Patched legacy `0x2239` rejects `listItem(NFT, victim, 8, 1)` because
  `msg.sender != seller`.
- Legacy `0x203b` rejects listing tokenId 1 because its owner never approved `0x203b`.

## Risks / caveats

- Only affects tokens whose owner has granted `ApprovalForAll` to legacy `0x203b`; at the
  pinned block at least tokenIds 8 and 10 among sampled owners qualify.
- The admin Safe `0x2589...` (2/3) can call `modifyMarketStatus(false)` and stop new
  listings; the exploit must be executed while `marketStatus == true`.
- Warming the Safe beneficiary is mandatory for `buyItem` success; without it the
  transaction reverts outside gas.
- Attacker must accept ERC-721 safe transfers (`onERC721Received`).
- Comparable listing values are not guaranteed sale prices; net USD is an estimate based
  on the conservative 0.01 BNB floor and current BNB price.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/nfprompt/fuzz
forge test --match-test \
  'test_exploit_steal_approved_nft_token8|test_control_patched_marketplace_rejects_spoof' -vvv
```

The test forks BSC mainnet at `141968000`; all calls are read-only fork simulations and
no mainnet transaction is broadcast.
