# EX-430 duplicate / overlap check

- `pocs/INDEX.csv` (436 lines incl header): only **EX-430** mentions UnusDao / 0x1F9E3432 / 0xB91Ec4F9 / Treasury impl 0x55A615. No other dossier targets these addresses.
- Grep across all `execution-campaign/reports/EX-*/REPORT.md` (EX-01..EX-416): zero prior reports mention UnusDao, 0xB91Ec4F9, 0x1F9E3432, 0x55A615bc, 0x01CDdb5 or sUDO; no prior GO to double-count.
- Same-family reserve-currency dossiers in this batch (e.g., EX-423 Jade, EX-424 Kronos, EX-419 Zero1, EX-427 O2 DAO) are different protocols/contracts/chains; no shared addresses or path.
- Known prior overlaps (EX-400/401/51, EX-371/150, EX-296/350, EX-311/382) are unrelated; no overlap.
- Siblings checked live (`extra_checks.json`, `live_state_decoded.json`):
  - UnusDao early family on BSC: EarlyTreasury `0x805771EA…AFFD` (old impl 0x70A4, totalReserves 1,086,607.799728407, excessReserves 1,037,392.856339722, holds fake fBUSD), EarlyUDO `0x8459B1a4…6d67` totalSupply 49,214.943388685, EarlyDistributor `0x1A0964…1b27` stale nextEpochBlock 12,879,905 rate 2600/recipient Early Staking. EarlyUDO has **zero** Pancake V2 BUSD and WBNB pairs; fBUSD is self-created with no external market → realizable value $0. Not a sibling GO.
  - Zero-supply UDO clones (3 addresses in recon: 0xa3ed955d…, 0x08a1b706…, 0xc072bf2c…, 0xe961d3d9… listed in addresses/unusdao.json) have supply 0 / no value.
  - Other UDO pairs live: Biswap UDO/WBNB 0xef7b0d8d… (1,914.04 UDO / 0.0004465 WBNB ≈ $0.20, ~1,914 UDO borrowable but <1.5% of pair1 and adds rounding/gas; excluded from optimal; could be added later for negligible +0.04% share), Biswap UDO/USDT 0x53eb6667… (0.1149 UDO / 0.000104 USDT dust), Pancake UDO/WBNB 0xd8d137… (0.2556 UDO dust), ApeSwap UDO/BUSD 0x8e67b2… (0.1412 UDO dust), Pancake UDO/BUSD Pair2 0x364952… (4,632.11 UDO / 0.5367 BUSD — included in exploit). Uniswap/Pancake V3 UDO pools: none; Aave V3/Balancer/Venus/DODO UDO balances 0.
  - sUDO/BUSD Pancake pair 0x6e4903… holds only 109.986 sUDO / 0.0035686 BUSD; flash-borrowing sUDO gives ~0.0024% share and ~$0.00001 exit → negligible; not used.
  - DefiLlama UnusDao chains = Binance only; no cross-chain siblings.
- Conclusion: primary target unique; no duplicate GO; sibling family has no realizable USD.
