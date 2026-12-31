# EX-177 — DumpEX deployed code / source verification

Fresh live pins (see `live_state_all_chains.json` for raw block headers, `eth_getCode`, `eth_getBalance`, `eth_call`):

| Chain | Pin block | Pin timestamp | Version | Address | Code len | Code hash | Balance wei |
|---|---:|---:|---|---|---:|---|---:|
| Ethereum | 26702499 | 1798142687 | v1 | `0xbc06b693a1b6a02739ea7c6b3d3660bcea3fd186` | 9,632 | `0x3ac75f76df...` | 250,000,000,000,000 |
| Ethereum | 26702499 | 1798142687 | v0 | `0x3e85b944d6388a95e366f3f8435affcfc79a3bda` | 3,840 | `0xeb4c44f512...` | 9,999,999,999,999,995 |
| Arbitrum | 536383315 | 1798142697 | v1 | `0xa570f965681d15a2b760adda2693d624295221d4` | 9,632 | `0x3ac75f76df...` | 249,999,999,999,998 |
| Optimism | 161271961 | 1798142699 | v1 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 9,632 | `0x3ac75f76df...` | 100 |
| Base | 74761623 | 1798142700 | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,632 | `0x3ac75f76df...` | 250,000,000,000,000 |
| BSC | 141277513 | 1798142701 | v1 | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0x1c7866c7c6...` | 1,000,000,000,000,000 |
| BSC | 141277513 | 1798142701 | v0 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 3,948 | `0x342193934e...` | 99,999,999,998,811 |
| Polygon | 99624779 | 1798142701 | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,632 | `0x28e6947168...` | 100 |
| Avalanche | 104003589 | 1798142696 | v1 | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0xd58ca3dba8...` | 10,000,000,000,000,000 |
| Avalanche | 104003589 | 1798142696 | v0 | `0xffadfa2855513f353b10cbbaad23c7d8dba5a068` | 3,948 | `0x083d19542f...` | 10,000,000,000,000,000 |
| Fantom | 124503814 | 1798142688 | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,993 | `0x23b84ca05d...` | 1,000,000,000,000,000,000 |
| Fantom | 124503814 | 1798142688 | v0 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 3,948 | `0xd9e6efb076...` | 999,999,999,999,999,990 |
| Gnosis | 49958790 | 1798142700 | v1 | `0x35629b4749e0bf0396a11bd626ced54c6a4c2f55` | 9,632 | `0xd58ca3dba8...` | 999,999,999,999,999,999 |
| Linea | 32983207 | 1798142703 | v1 | `0xffadfa2855513f353b10cbbaad23c7d8dba5a068` | 9,993 | `0x23b84ca05d...` | 250,000,000,000,000 |
| Cronos | 113834941 | 1798142701 | v1 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 9,632 | `0x1c7866c7c6...` | 10,000,000,000,000,000,000 |

All v1 deployments have `admin() = 0xb55d5B59f121E497b2833d658a8093B38d3A7c64` and `pendingAdmin() = 0x0`. Full 32-byte hashes are in `live_state_all_chains.json`. Balances and code hashes match the dossier's snapshot blocks exactly (the protocol is dormant; no drains occurred between dossier and fresh pins).

## Deployed source (verified DumpEX v1, `research/.../wave_26/work/dumpex/source/DumpEX_v1_ethereum.sol`)

Critical CEI violation in `sellNft`:

```solidity
function sellNft(address nftAddress, uint256 tokenId) external {
    IERC721 nft = IERC721(nftAddress);
    if (nft.getApproved(tokenId) != address(this)) { revert ("Not approved"); }
    nft.transferFrom(msg.sender, address(this), tokenId);
    uint price = _getNftSellPrice(nftAddress);
    if (address(this).balance < price) { revert NotEnoughEther(); }
    (bool success, ) = payable(msg.sender).call{value: price}("");
    require(success, "Transfer failed.");
    lastSaleNfts[nftAddress] = Deal(block.number, price); // EFFECT AFTER INTERACTION
    emit NftSold(msg.sender, nftAddress, tokenId, price);
}
```

- `_getNftSellPrice` returns `lastPurchaseNfts[nft].price` when `lastPurchaseNfts[nft].timestamp > lastSaleNfts[nft].timestamp`, otherwise 1 wei.
- `buyNft` sets `lastPurchaseNfts[nft] = Deal(block.number, price)` and accepts any `nftAddress`; it calls `nft.safeTransferFrom(address(this), msg.sender, tokenId)` and pays the protocol fee to admin. A fake ERC-721 with `getApproved() => DumpEX` and no-op transfer functions works.
- `_getNftBuyPrice`: on a fresh fake collection (`lastPurchaseNfts.timestamp == 0`), `_calculateDecay(1500e18, block.number - 0, 1e15)` returns 1 wei (large decay clamps to 1). After prime, for `k` blocks since last purchase, `P(k) = max(1, 1e18 + 1 - k*1e15)`.
- Reentrancy: `sellNft` sends `price` with `.call` (all gas) before writing `lastSaleNfts`; attacker's `receive()` calls `sellNft` again while `lastSaleNfts` is stale. Number of payouts from pre-existing balance `B` (plus prime's 1 wei) after buying at `P` is `n = floor((B + 1 + P) / P)`, net gross = `n*P - (P + fee(P)) - (1 + fee(1))`, where `fee(x) = max(x*3/100, 0.0001e18)`.
- Secondary defects: `multibuyNft` stores the batch price as a single `Deal`, `adminWithdrawEther` lacks a caller check but sends to hardcoded admin (no attacker gain), `buyToken(amount=0)` division-by-zero DoS.
- Legacy v0 contracts pay only 1 wei on `sellNFT`/`sellToken` after updating timestamp; buy paths underflow after decay windows; `adminWithdrawEther` is correctly gated. Non-extractable.

## Fresh fork proof

- `fork_test.sol` / `forge_fresh_fork.log`: forked at fresh pins; deployed-code exploit reproduced:
  - Gnosis: k=1 profit `968,930,000,000,000,000` wei, DumpEX residual `999,999,999,999,999`, reentries 1; same-block negative control loses `30,100,000,000,000,001` wei and has 0 reentries.
  - Cronos: k=1 profit `9,959,930,000,000,000,009` wei, 10 reentries, DumpEX residual `9,999,999,999,999,991`.
  - BSC: k=999 profit `800,000,000,000,000` wei, 1 reentry, DumpEX drained to 0.
  - Arbitrum: k=999 with top-up `750,000,000,000,002` wei, profit `49,999,999,999,998` wei, DumpEX 0.
  - Base: k=999 with top-up `750,000,000,000,000` wei, profit `50,000,000,000,000` wei, DumpEX 0.
- `gnosis_optimization_17m_gas.log`: at Gnosis pin, k=991 (`P=9e15+1`, 112 payouts) is the highest proven single-chain net: gross `0.99863` xDAI, strike gas ~1.89M, total gas ~2.71M, net `0.99858` xDAI = `$0.9985`. k=992..999 exceed the practical recursive-gas/call-depth envelope and OOG-cascade into a caught partial drain (gross < `0.46` xDAI), so they are not better. Dossier's k=1 was suboptimal by ~$0.0298.
- `gnosis_k_grid.log` / `gnosis_catch_grid.log`: grid and negative/partial controls.
