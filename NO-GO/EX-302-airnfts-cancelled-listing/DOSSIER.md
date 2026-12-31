# AirNFTs — EXTRACTABLE: cancelled NFT listings remain fillable at stale price through `buy(uint256)` (missing `status == 1` check)

- **Campaign / wave:** remaining-defi-categories, wave 40, agent 20
- **Slug:** `airnfts` (AirNFTs, NFT Marketplace, track `nft-gaming`, queue rank 1987)
- **Chains:** BSC (56) primary exploit; Ethereum (1), Polygon (137), Fantom (250) same V2 runtime deployed
- **Status:** positive; live state at BSC block 141954360; no EX number assigned (parent assigns campaign EX IDs)

## Protocol and value-bearing deployments

AirNFTs is a multichain NFT marketplace (BSC, Ethereum, Polygon, Fantom). The live marketplace contract used by the current app is the 6,423-byte V2 contract family with runtime code hash `0xa52184f09b68c558083f166d9ad7ca3f91c5476aa08f3b214c9fb27b2767ab29`. It is deployed byte-identically on all four chains:

| Chain | Role | Address | Runtime bytes / hash | Notes at pin |
|---|---|---|---|---:|
| BSC | **AirNFTs V2 marketplace (exploit target)** | `0x1EafA94080dc90DBf604F5f88284EAaa77A45216` | 6423 / `0xa52184f09b68c558083f166d9ad7ca3f91c5476aa08f3b214c9fb27b2767ab29` | creation tx `0x4a8c7784e6b4256aa6b1d2127dc3fe316274f7c310ccd524fa5df099856bd00d` block 29029444 from `0x4f2575...` nonce 15166; owner/contractOwner `0x4f2575...`; inventory counter `0xdd6fa499` = 2529; fee `0x28` = 40 (2.5%); 0.0051 BNB native dust |
| BSC | Legacy NFT mint | `0xF5db804101d8600c26598A1Ba465166c33CdAA4b` | 15564 / `0x279afe90d169e611f226b677441f884290f70111d289c6136e9e9793666f0808` | verified `NFT.sol` solc 0.7.6; the collection containing the exploited token IDs |
| BSC | AIRT token | `0x016cf83732f1468150d87dcc5bdf67730b3934d3` | 4318 / `0x156f574c423e75e8e1740ca228d363029ce6157f94612b73ffa67b878922cfd9` | verified `AirNFTToken` |
| BSC | AIRT staking | `0x36f176bd06b077424326ef5497d096109f00d77f` | 11600 / `0xc44115eb7eeb462c92e3de6ff97f457a1aa2ebe12a65dc207bbccf8eab2e4a52` | creation tx `0xb6a0ae...` block 17171405 |
| BSC | Payment bridge | `0xf9c9937D565022aD68f144047b0cEA6384d8F56F` | 2694 / `0x64b509c55a45a354bee85cfb2b1ad6178a1b399068cad63ffb0c48ab1bef3d31` | creation tx `0xe01cc9...` block 19981981 |
| BSC | Legacy marketplace v1 | `0xb0ea948281a9626bf3440e04d0d64c3481c8ffb1` | 12590 / `0x66d58fda517642fecac8d9c6bbf9b8559c584af17cda4c9c27d6f677dfcefa0f` | inventory counter 0; zero value |
| Ethereum | V2 marketplace | `0xfe0711df6c8d6a91eb7199eb7BB61213207A9E3D` | 6423 / same `0xa52184...` | creation tx `0x255811...` block 17462270 |
| Polygon | V2 marketplaces | `0xf57b25eA48e3050BF969dbBE35a78b1d2e33461b` and `0xd521bad4e21317bf6bf380e6ebff2baa59fc15e1` | 6423 / same `0xa52184...` | creation block 43818438 and CREATE nonce 21 |
| Fantom | V2 marketplace | `0xBCD287ca1C614Ecd8c5Ca95bFf3c13c392192df5` | 6423 / same `0xa52184...` | CREATE nonce 8 of deployer `0x4f2575...`; chain-specific address (same address is Polygon AIRT token on Polygon) |

Full 4-chain lineage (all deployer EOAs, every CREATE address code-checked by nonce on every chain) is recorded in `addresses/airnfts.json` and `work/airnfts/recon/lineage.json`: **4 deployer EOAs**, **37 chain-deployment CREATE rows**, **17 runtime code-hash clusters**, **no factories**. Legacy mints: BSC `0xF5db...` (NFT.sol), Polygon `0xCd494673999194365033D7A287af9f0a3b163874` (FlatAirNFT), Fantom `0x94e22c14118353651636f9af43cd0a5a08b93da3` (same runtime as FlatAirNFT). AIRT tokens: BSC `0x016c...`, Polygon `0xBCD287ca...`, Fantom `0xD96250...`, Ethereum `0xD96250...` (ETH bytecode differs; same address across chains due CREATE nonce sequence). Payment bridges exist on BSC/Polygon/Fantom and an Ethereum 1447-byte bridge.

Separately, the AirNFTs escrow EOA `0x396796821E67ab3616535b6e7Ca8eC152E505997` has live EIP-7702 delegation on BSC (`0xef0100...54fdde20362438f14f4d6d1ca632d535ac3f7526`) and Polygon (`0xef0100...0060c34fadd56f1267641879463954e99c4667ba`). Its sweepers are receiver-gated and were not an arbitrary-attacker path; see “Other observations”.

## Bug: `buy()` never checks listing status

The marketplace stores listings in `inventories` (getter selector `0xcd78ba01`; decompiled tuple `(seller, price, status, nft, tokenId, f5, f6)`). The enumeration of all BSC entries confirms `f5=0`, `f6=1` for all 2,529 entries (ERC-721 path).

`cancelListing(uint256)` (`0x95f136ac`) is seller-only and writes `status = 3`; it does **not** clear ownership/approval. `buy(uint256)` (`0xd96a094a`) checks only that the caller pays at least the stored price and is not the seller, then calls the NFT contract's transferFrom(seller, buyer, tokenId) and pays the seller `price - price/fee`. It never reads `status`.

Relevant decompiled logic from the deployed 6,423-byte bytecode (Heimdall output saved in `work/airnfts` / `/tmp/opencode/w40_agent20/airnft_decomp/decompiled.sol` during audit):

```solidity
// cancelListing: status = 3
function Unresolved_95f136ac(uint256 arg0) public {
    require(msg.sender == storage_map_b[arg0].field_0, "Only the seller can invoke this method");
    storage_map_b[arg0].field_2 = 0x03; // cancelled
    emit Event_e97ad5e6(storage_map_b[arg0].field_0, arg0, 0x03);
}

// buy: no `status == 1` / field_2 check anywhere before transfer
function Unresolved_d96a094a(uint256 arg0) public payable {
    require(store_a - 0x02, "ReentrancyGuard: reentrant call");
    store_a = 0x02;
    require(msg.value >= storage_map_b[arg0].field_1, "Error, the amount is lower");
    require(msg.sender != storage_map_b[arg0].field_0, "Can not buy what you own");
    // ... calls NFT transferFrom(listing.seller, msg.sender, listing.tokenId) ...
    // ... pays listing.seller price - price / fee (fee = 40 -> 2.5%) ...
}
```

Because the NFT remains in the seller's wallet until sale and sellers generally keep `isApprovedForAll(seller, V2) == true` to support the active listing, a cancelled stale listing stays fully fillable at its old price.

## Live on-chain proof (pinned BSC block 141954360, ts 1798447433)

BSC block hash: `0xee8104df5d6aebaf28d96cef690f703388a159ba20891c34ff5e31bd0b3421c9`.

Two same-token pairs were fork-tested with Foundry against deployed bytecode (`test/AirNFTsCancelledListing.t.sol`, logged in `work/airnfts/evidence/poc.log`):

| Pair | Cancelled listing | Stale price | Active newer listing by same seller | Active ask | Spread | Fork result |
|---|---|---:|---|---:|---:|---|
| Token `278873` on `0xF5db...`, seller `0xa863a86487d993a51e3d96484bff77fd20cd3fbc` | **id 63**, status 3 | 0.001 BNB (`1000000000000000` wei) | **id 65**, status 1 | 0.1 BNB | 0.099 BNB | `buy(63)` PASS; owner becomes test attacker; seller receives `0.000975` BNB (2.5% fee); active id65 becomes stale (`buy` fails after stale fill) |
| Token `277442` on `0xF5db...`, seller `0x26eb44141b4607662e668a27b7384ce854b04121` | **id 816**, status 3 | 0.031 BNB (`31000000000000000` wei) | **id 820**, status 1 | 11.3 BNB | **11.269 BNB** | `buy(816)` PASS; owner becomes test attacker; seller receives `0.030225` BNB; active id820 becomes stale |

Preconditions asserted in the fork test before each buy:

- cancelled listing `status == 3`; same seller/token active listing `status == 1`;
- `nft.ownerOf(tokenId) == cancelledSeller` (seller still owns the NFT);
- `nft.isApprovedForAll(cancelledSeller, MARKET) == true`.

Additional BSC `eth_call` probes at the latest state showed the same `buy()` success for cancelled listings `746` (token `279427`, 0.01 BNB), `2100` (token `280744`, 0.001 BNB), `2449` (token `175651`, 0.2 BNB), and `577` (token `279276`, 5000 BNB); these were not all fork-tested but confirm the status check is absent on the live contract.

Dataset enumeration (`work/airnfts/recon/airnftv2_listings.json`, `listing_stats.json`, `stale_pairs.json`):

- 2,529 BSC listing entries: status 1 = 2,072, status 2 = 279, status 3 = 178.
- 15 same-seller/same-token pairs have a cancelled listing plus a higher-priced active listing; sum of self-ask spreads = **5,690.399 BNB**.
- Top pairs include 577 (5,000 BNB) vs 588 (10,000 BNB); 250 (80 BNB) vs 257 (500 BNB); 2452 (100 BNB) vs 2496 (300 BNB); 2449 (0.2 BNB) vs 2377 (30 BNB); 816 (0.031 BNB) vs 820 (11.3 BNB); 63 (0.001 BNB) vs 65 (0.1 BNB).
- The `0xF5db...` legacy collection has 1,704 active listings and a low floor ask (~0.0001 BNB) for common items; therefore the active self-ask is a mark-to-market reference, not a guaranteed bid (see Risks/Economics).

## Before / after state (id 816 fork test)

| State | Before | After `buy(816)` |
|---|---|---|
| `legacyNFT.ownerOf(277442)` | `0x26eb4414...` seller | attacker test contract |
| Attacker BNB balance | 20 BNB | 19.969 BNB (paid 0.031 BNB price; gas not charged inside test) |
| Seller BNB balance delta | — | `+0.030225` BNB (2.5% fee withheld) |
| `inventories(816).status` | 3 (cancelled) | remains 3 (never mutated by buy) |
| `inventories(820)` active listing | status 1, price 11.3 BNB | still status 1 in storage, but stale/unfillable for old seller because NFT moved |

## Economics / gate

- BNB price used: **$454.06** (CoinGecko/DefiLlama, 2026-12-28).
- BSC gas price at pin: 0.05 gwei; fork test gas 338,907 for the full test (buy path); cost `338,907 * 50,000,000 wei = 0.000016945 BNB ≈ $0.0077`.
- **id 816 case:** attacker pays 0.031 BNB ($14.08) and receives an NFT whose seller's same-token active ask is 11.3 BNB. Gross mark-to-market spread = 11.269 BNB = **$5,116.83**; net after gas = **≈ $5,109.14**. The 0.031 BNB is the purchase price of the acquired asset, not a lost fee; attacker recovers it on resale or holds the NFT.
- **id 63 case:** 0.001 BNB paid vs 0.1 BNB active ask; gross 0.099 BNB = **$44.95**; net after gas ≈ **$44.94**.
- No flash loan, oracle, signature, allowlist, or timing gate. The stale listing is fillable immediately; the only economic risk is resale liquidity (the active ask is an ask, not an executed bid). Even a sale at any price above the stale purchase price (0.031 BNB for id816 / 0.001 BNB for id63) is net-positive after sub-cent gas.
- Attacker capital: the stale price (max 0.031 BNB for the demonstrated pair); no ERC-20 approval or token balance needed; the NFT is delivered atomically.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/airnfts/fuzz/test/AirNFTsCancelledListing.t.sol` (self-contained Foundry test, no forge-std dependency). Local command:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_40/work/airnfts/fuzz
forge test --match-test "test_exploit_buy_cancelled_listing" -vv
```

Result (`work/airnfts/evidence/poc.log`): **2/2 PASS**, 1.13s:

- `test_exploit_buy_cancelled_listing_63` (gas 338,878): cancelled price `1000000000000000`; active price `100000000000000000`; discount `99000000000000000`; seller delta `975000000000000`; attacker balance `19999000000000000000`; stale open listing buy success `0`.
- `test_exploit_buy_cancelled_listing_816` (gas 338,907): cancelled price `31000000000000000`; active price `11300000000000000000`; discount `11269000000000000000`; seller delta `30225000000000000`; attacker balance `19969000000000000000`; stale open listing buy success `0`.

The test uses `vm.createSelectFork("https://bsc-rpc.publicnode.com", 141954360)`, funding the test attacker with 20 BNB and running the actual deployed bytecode. No mainnet transactions were broadcast; no private keys used.

## Risks / fix

- **Fix:** in `buy()` require `listing.status == 1` (active) before any payment/transfer. Also check and clear listing status (or delete/invalidate the listing) on sale, and prevent stale duplicates from being active: enforce a single active listing per `(nft, tokenId)` or invalidate all older listings of the same `(seller, nft, tokenId)` when a new listing is created or cancelled. Apply the same status check in offer/accept paths.
- **Operational hygiene:** sellers should revoke `isApprovedForAll` only if no active listing remains; the vulnerability is a classic cancel/fill validation bug, not an approval theft by an unauthorized spender. The seller still owns the NFT and has approved the marketplace for the active listing, so the stale buy is an unprivileged third-party fill at the old price.
- **Liquidity caveat:** same-token active self-asks provide strong value evidence but do not guarantee a buyer. The PoC proves acquisition below the seller's current ask and the 2.5% fee conservation; a conservative economic case is any resale above the stale price (gas < $0.01). The 15 observed stale pairs show ~5,690 BNB of self-ask spread; even a small fraction realization is positive after gas.

## Other observations (not the primary exploit)

- **EIP-7702 delegated escrow EOA `0x396796821E67ab3616535b6e7Ca8eC152E505997`:** BSC code is 23 bytes `0xef0100...54fdde...7526`; Polygon code is `0xef0100...0060c3...67ba`. The delegate bytecode exposes sweeping functions (`schaubSweep`, `schaubbBatch`, `schaubbNative`) gated to receiver `0x26370092b6b437bebf1206a38a7ae6b38c036594` (BSC/ETH) or `0xc3d695ce8e442d6371f1d70fb71bf0bed54fb634` (Polygon). A recent Polygon type-4 transaction (`0x092dd1d8...`, block 99216035) moved MOVE tokens from the escrow to `0xc3d6...`. The path is receiver-gated and not arbitrary-attacker, but the live delegation is a genuine custody/trust risk and should be reviewed/revoked by the protocol.
- **Legacy marketplace v1 `0xb0ea...`** (BSC) has the same selector family but `0xdd6fa499` inventory count = 0 and zero native balance; no live listings to fill.
- **No direct native drain**: V2 native balance is 0.0051 BNB on BSC, 0.3 POL on Polygon (same-address V2 clone), 0 on others; the primary extraction is the stale NFT purchase, not contract ETH drain.
- **Full deployment lineage** is in `addresses/airnfts.json` / `work/airnfts/recon/lineage.json`: no factories, all direct EOA CREATE; every deployer nonce was scanned for code across all four chains, including BSC deployer `0x4f257...` nonce 0..15192, `0x393a...` nonce 0..74, `0x2841...` nonce 0..22, `0x672239...` nonce 0..453.
