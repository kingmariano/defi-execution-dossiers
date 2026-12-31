# EX-237 calculations (Ink pin 65094680, ETH/USD $1,532.95800914)

- Primary `0x8763` WETH at dossier pin `999,681,582,479,183` wei (~$1.58) → **0** at fresh
  pin (drained block 64914940 tx `0x474fb869...` via Multicall3). Not extractable now.
- Live secondary `0x51d3` portal ETH: `69,858,300,865,675` wei = `0.000069858300865675 ETH`.
- Gross USD: `0.000069858300865675 × 1532.95800914 = $0.10708984`.
- Ink gas: fresh fork test 90,978 gas + 21,000 intrinsic = 111,978 gas at 2,109,244 wei =
  `0.0000002361757 ETH` = **$0.0003621**.
- Minimal repatriation estimate: official withdrawal ~200k L1 gas × 0.04504088 gwei +
  100k Base L2 gas ≈ `0.000009607 ETH` = **$0.014729**; inbound Across fee ~$0.00075.
- Net after costs: `$0.1070898 − $0.0003621 − $0.014729 − $0.000749 ≈ $0.09125`.
- Maximum possible gross (zero bridge cost): **$0.1070898**; still 46.69× below $5.
- Across API returns `AMOUNT_TOO_LOW` for 69,858,300,865,675 wei to both ETH and Base.
- Minimum capital: Across inbound min deposit `323,283,526,118,076` wei (~$0.4955) +
  ~$0.007 L1 gas ≈ **$0.503**; on-chain-only Ink gas ~$0.00036.
- Loopability: `0x51d3` balance becomes 0; no accrual; `loops=0`; not loopable.
- Siblings: `0x6b2d` WETH 1,999,474,424,265,647 (~$3.06) non-drainable fork-proven;
  `0xC8e4` 1,998,345,352,106 wei ETH (~$0.003) owner-only; all other 54-contract and
  cross-chain deployments dust/zero. Total accessible ≤ $0.1071 < $5 → NO-GO.
