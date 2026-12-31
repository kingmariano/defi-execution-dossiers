# Foundation — Malicious collection royalty recipient steals seller proceeds (H-02 pattern)

- **Protocol:** Foundation NFT Marketplace
- **Chains:** Ethereum mainnet (primary PoC), Base (same market family deployed; see `addresses/foundation.json`)
- **Category / track:** NFT Marketplace / `nft-gaming`
- **Verdict:** EXTRACTABLE — confidence **HIGH**
- **No EX number assigned** (parent assigns campaign EX-01+).

## Addresses (pinned state)

Ethereum mainnet, pinned block **26727560**:

| Role | Address | Code / notes |
|---|---|---|
| NFTMarket proxy | `0xcDA72070E455bb31C7690a170224Ce43623d0B6f` | ERC1967 proxy, runtime code hash `0xb5fa17d256c693e8c6e7402853192fc291835cb40f5653a98f73d0287862ee7d` |
| NFTMarket current implementation | `0x60D0A9f06B4cd5ac1CC3824F7Dad156693dBD328` | solc 0.8.28, Sourcify exact match; runtime hash in recon |
| **MarketUtils (buggy logic)** | `0xB6D575c22872621F8C99ad5384E818Be22454af3` | runtime code hash `0x313910320a136115884e0314474e7b06ef2822a6491e69885cc31acd1539f1b5`; Sourcify exact match |
| ProxyAdmin | `0x72DE36c8ebEAcB6100C36249552e35fefF0EE099` | 1-of-2 Safe owner `0x63baDeb1Eec77DB1d1257d5581C22ff598d84B1f` |
| FETH | `0x49128CF8ABe9071ee24540a296b5DED3F9D50443` | totalSupply == ETH balance (`268774840543240936706` wei at pin) |
| Treasury | `0x67Df244584b67E8C51B10aD610aAfFa9a402FdB6` | 0 ETH at pin; receives protocol fee |

Base mainnet pinned block **76264782**: NFTMarket proxy `0x7b503e206dB34148aD77e00afE214034EDF9E3fF`, implementation `0x36166Cd13f8dFd266397Ee2364AB442B58f4cC76` (source identical to Ethereum `60D0`), MarketUtils `0x564a7Fa4C159713CeCFF35C366ce6766422c22Ee`; full list in `addresses/foundation.json`.

## Bug

`MarketUtils.getTransactionBreakdown()` trusts arbitrary `getRoyalties()` data returned by the NFT collection. When more than one royalty recipient is returned, the loop at `MarketUtils.sol` (deployed `0xB6D575...`) contains:

```solidity
if (creatorRecipients[i] == options.seller) {
    // If the seller is any of the recipients defined, assume a primary sale
    creatorRev += sellerRev;
    sellerRev = 0;
}
```

and later pays all of `creatorRev` according to `creatorShares`. If a malicious collection returns `recipients = [attacker, victimSeller]` with shares `[10000, 0]` (length 2), then:

1. Foundation enters the secondary-sale branch: `creatorRev = price / 10` and `sellerRev = price - protocolFee - creatorRev`.
2. The loop sees `creatorRecipients[1] == seller`, sets `creatorRev += sellerRev` and `sellerRev = 0`.
3. `totalShares = 10000 + 0`; recipient 1 receives `creatorRev * 0 / 10000 = 0`; recipient 0 (attacker) receives `creatorRev - 0 = price - protocolFee`.
4. Seller receives `0` while their escrowed NFT is transferred to the buyer.

The bug is the same class as Code4rena Foundation 2022 H-02 / 2022-11 M-02. The deployed contract still contains the vulnerable branch at the pinned block. The attacker role (malicious collection creator or controller of a collection's mutable royalty recipients) is permissionlessly obtainable by deploying a collection; the victim gate is the victim listing an NFT from that collection.

## Attack path (Ethereum mainnet, block 26727560)

1. Attacker deploys/controls an ERC-721 collection that implements `getRoyalties(tokenId)` returning two recipients: `[attacker, victimSeller]` with basis points `[10000, 0]` (and reports ERC-165 support for `IGetRoyalties`). The second recipient is the seller to be targeted.
2. Victim owns a token of that collection and calls `NFTMarket.setBuyPrice(nft, tokenId, price)` after approving the market. Market escrows the NFT.
3. Attacker calls `NFTMarket.buyV2(nft, tokenId, price, referrer=0)` with `value = price`.
4. Market calls `MarketUtils.getTransactionBreakdown`; the seller-in-recipients loop moves all seller revenue to attacker's creator share. Market pays attacker `price - protocolFee`, transfers the NFT to attacker, pays seller 0.
5. Attacker owns the NFT, has recovered the purchase price (in the observed fork sale protocol fee is 0, so net ETH delta is 0 excluding gas), while victim lost the NFT and received no proceeds.

## Before / after state (PoC)

`test_malicious_royalty_seller_is_recipient` on `MockERC721` with `tokenCreator = ATTACKER`, `getRoyalties(1) = [ATTACKER, SELLER]`, `bps = [10000, 0]`, `price = 1 ETH`:

| State | Before | After |
|---|---|---|
| NFT owner | `SELLER` (escrowed by Market after listing) | `ATTACKER` |
| Seller ETH balance | baseline `S` | `S` (delta **0**) |
| Attacker ETH balance (after `vm.deal(ATTACKER, 1 ether)`) | `1 ETH` | `1 ETH` (delta **0** in fork test; no gas charged by Foundry) |
| Market-held ETH | baseline `238500000000000000` wei | same baseline after settlement |
| Victim proceeds | expected `price - creatorRoyalty` | **0** |

Observed logs:

```
H02_seller_delta 0
H02_attacker_delta 0
H02_attacker_owns_nft true
```

## Economics

- Attacker capital outlay: `P` (sale price) for the duration of the atomic purchase; recovered immediately as creator payout `P - protocolFee`. In the pinned mainnet state the protocol fee was 0 for this path, so attacker net ETH delta = 0 minus gas; if a non-zero market fee applies, attacker cost is `protocolFee + gas`.
- Attacker receives the victim's NFT (worth `P` or more at market) essentially for gas; victim loses an NFT worth `P` and receives nothing.
- Profit = victim NFT value − gas (and any protocol fee), conditional on victim listing an NFT from a collection whose `getRoyalties` attacker controls.
- No flash loan or privileged role is needed beyond deploying the malicious collection (or controlling mutable royalties of an existing collection). The only victim action is listing the token for sale via the normal market UI/contract.

## Why it is not admin-only

- The attacker does not need Foundation governance, ProxyAdmin, Treasury, or operator privileges.
- Any externally owned account can deploy an ERC-721 implementing `getRoyalties`/`tokenCreator` and have tokens listed by holders. The market's trust boundary improperly delegates royalty recipient authenticity to the collection contract.
- Permissionless collection creation is standard on Foundation (FactoryV1/FactoryV2 accept anyone).

## PoC and reproduction

- **Harness:** `waves/wave_41/work/foundation/fuzz/`
- **Test:** `test/FoundationAudit.t.sol::test_malicious_royalty_seller_is_recipient`
- **Fork:** Ethereum mainnet block `26727560`; `ETH_FORK_RPC` archive (e.g. `https://eth-mainnet.public.blastapi.io` or `$BLOCKPI_RPC_URL`); `BASE_FORK_RPC=https://base-rpc.publicnode.com` for Base tests.
- **Command:**

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_41/work/foundation/fuzz
ETH_FORK_RPC="$ETH_ARCHIVE_RPC" BASE_FORK_RPC=https://base-rpc.publicnode.com \
  forge test --match-test test_malicious_royalty_seller_is_recipient -vv
```

Expected output: test passes, logs `H02_seller_delta 0`, `H02_attacker_delta 0`, `H02_attacker_owns_nft true`.

Supporting evidence:
- `waves/wave_41/work/foundation/evidence/foundation-full.log` — full Foundry unit/fuzz/invariant run.
- `waves/wave_41/work/foundation/recon/` — pinned state, proxy upgrade history, deployer/factory lineage, source verification (`MarketUtils.sol`, `NFTMarket.sol`).
- `waves/wave_41/work/foundation/src/verified/market_utils_b6d5/contracts/MarketUtils.sol` — verified deployed source containing the buggy loop.

## Risks / caveats

- **Victim-action gate:** the victim must hold and list a token whose collection's royalty recipients are attacker-controlled (e.g., malicious collection airdropped to victim; or a collection where the creator can mutate royalty recipients). This is a real but gated path; it is not a drain of existing Foundation ETH/FETH custody.
- **Protocol fee:** in the pinned fork sale the protocol fee was observed as 0; with a nonzero fee, the attacker's ETH delta is `-protocolFee` and profit is `NFT value - protocolFee - gas`.
- **Base chain:** Base market/implementation and MarketUtils are deployed as sibling contracts; the source/ABI family is the same, but this PoC was executed on the Ethereum fork. Base-specific fee configuration should be checked before exploiting there.
- **Not in scope of this finding:** royalty registry override paths, FETH custody/accounting, DropMarket, other functions were fuzzed/inspected and showed no direct unprivileged drain; this dossier promotes only the H-02 seller-proceeds theft.

## Suggested fix (reference)

Do not classify a sale as primary merely because any later royalty recipient equals the seller, and do not move `sellerRev` into `creatorRev` unless the seller is the actual creator/recipient 0 with valid primary-sale semantics. More generally, ignore or cap seller-address recipients in collection-supplied `getRoyalties` unless the seller is verified as `tokenCreator`, or compute primary-sale status before applying the recipient list and exclude the seller address from attacker-controlled splits. A migration would require deploying a new MarketUtils implementation and updating the market's immutable `marketUtils` reference via ProxyAdmin upgrade (governance-controlled), which the vulnerable deployment has not done at the pinned block.
