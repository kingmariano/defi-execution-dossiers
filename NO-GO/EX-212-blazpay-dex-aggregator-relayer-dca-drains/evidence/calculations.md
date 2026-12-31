# EX-212 calculations (live pin Base 74764681 / Linea 32983272 / Arbitrum 536385433)

- Prices (DeFiLlama, 2026-12-24T20:50Z): ETH $1540.2910, USDC(Base) $0.999800, USDC(Linea) $0.999797, POL $0.056240.
- Base fork-proven DEX exit: 4,976,721 raw native USDC = $4.975724.
- Base gas: drains 489,233 call gas + 96,192 intrinsic/calldata = 585,425 gas; swaps 510,688 call gas + 90,864 intrinsic/calldata = 601,552 gas; total 1,186,977 gas × 6,001,504 wei = 0.0000071236 ETH = $0.010972; L1 data fee 13193282063 wei = $0.000020; total Base gas $0.010993.
- Base local net after gas = $4.964731.
- Across Base->Ethereum USDC quote @4,976,721 raw: fee 31,966 raw ($0.031966), output 4,944,755 raw = $4.943764; net after Base gas + bridge = $4.932772.
- ETH->Base gas funding @0.001 ETH: fee 1,976,151,764,489 wei = $0.003044; min deposit 0.000325194791680216 ETH; Ethereum deposit gas ~$0.021003; Base USDC bridge deposit gas ~$0.001109.
- ALL-IN net to ETH treasury = $4.907615 (recorded 4.91); min capital consumed = $0.068115.
- Linea USDC 54,507 raw = $0.054496; gas 159,600 × 56,250,000 wei = $0.013828; local net $0.040668; repatriation uneconomic/blocked -> treasury $0.
- Combined local pre-funded-gas (NOT treasury) = $5.005399; still only $0.0054 over $5 and not all-in/bridge-compliant. Base alone local net $4.964731 < $5.
