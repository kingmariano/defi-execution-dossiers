# Alt Fun bytecode equivalence proof (HyperEVM chain 999, pinned block 54514660)

Script: `verify_equivalence.py` (+ Pair check appended to `equivalence_report.json`); RPC `https://rpc.hyperliquid.xyz/evm` at block 54514660.

| Contract | Deployed address | Size | Normalized equal | Proof |
|---|---|---:|---|---|
| Bonding impl | 0xa86c98783D2ed24075BD22A699EFaf44941580Ec | 24418 | YES | metadata stripped + 3 UUPS `__self` immutable slots zeroed; matches reconstructed current Guardian `src/Bonding.sol` + owner-only `adminTransferCreator(address,address)` / `CreatorReassigned` event (added on top of commit 9b83b55) |
| Zap impl | 0xf457a883284851b1d92C07A098c2903B4D86c571 | 12972 | YES | metadata stripped + 3 UUPS `__self` slots zeroed; matches Guardian `src/Zap.sol` |
| FeeVault impl | 0xEBE048d9478d2e6B9EDebb5030928326Af9BEfa2 | 6523 | YES | metadata + immutables zeroed; matches old alt-fun-contracts `FeeVault.sol` |
| LPLock impl | 0x5D4886E94160677C029Fcdb0e7c0734EBFA2B12f | 3904 | YES | metadata + immutables zeroed; matches old `LPLock.sol` |
| Token impl | 0xfbEc3D3c42427Dc2c08A2401e53758F02cecB540 | 5454 | YES | exact runtime match (0 raw diffs) |
| Router | 0x70c7eC6f85B960379b7ee60Af72E0f419d915878 | 5573 | YES | exact runtime match (0 raw diffs) |
| Factory | 0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC | 4980 | logic-equal | source byte-identical; only 32-byte diff is embedded Pair metadata IPFS hash at offset 4852..4883 |
| Pair (ALT/USDC) | 0x3a4b772db277ff711d805b7e62f95b241444964f | 1921 | YES | metadata stripped + 11 immutable slots (router/token0/token1) zeroed; matches `src/Pair.sol` |

Runtimes are fetched from HyperEVM at block 54514660; normalized equality = stripping Solidity CBOR metadata and zeroing compiler-reported immutable reference slots (and documenting the 32-byte embedded Pair metadata hash for Factory). Local build: solc 0.8.24, evm cancun, optimizer 200 runs, via_ir=false; `forge build` succeeded with no errors.
