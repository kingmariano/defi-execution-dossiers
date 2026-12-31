# EX-376 — UNVERIFIED / caveats

- No material UNVERIFIED blocker for the NO-GO: deployed bytecode, codehashes, live state and
  the exact 17-cycle exploit were re-executed on a fresh Base fork at pinned block 77073274.
- Verified source was not fetched for the old hub 0x8ace/delegate 0x8896; the PoC executes the
  live 21,888-byte deployed bytecode and trace confirms `delegatecall` selector `0x76e2a4b3`
  and `calculatePurchaseCost` gross 7,150,000,000,000 wei. Source-level label UNVERIFIED
  (decompiled/bytecode behavior verified).
- ETH/USD reference is Coinbase spot $1,555.72 and DefiLlama $1,554.64; intraday variance cannot
  move gross above ~$0.19, far below $5.
- Base gas price variance (6M wei at pin) changes gas cost by <$0.01; gross ceiling remains
  below $5 even at zero gas.
- Dossier stated hub codehash prefix `0x7c1ce46481e9...`; live codehash is
  `0x4cc633878e0d5b5eb4b2f5f9468a5d34cb7c9a41ec8a965c1da1ce686d480da3` at 21,888 B. The
  dossier codehash is not reproducible; runtime length and exploit behavior match.
