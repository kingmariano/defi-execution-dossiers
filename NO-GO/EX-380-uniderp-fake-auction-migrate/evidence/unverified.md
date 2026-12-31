# UNVERIFIED / caveats EX-380

- Old launcher implementations `0xbadac38e...` and `0x9fc3a869...` were not decompiled with heimdall in this run (verify by selectors + prior recon clade); their function selector sets match the older admin-withdrawETH group and lack `migrate`/`0xce5494bb`. UNVERIFIED: no hidden public ETH-spend function in those two binaries (decompiled `0x970d` and `0x54a7` show only role-gated `withdrawETH` references `address(this).balance`).
- Unichain L1 data fee / gas can vary; used historical 4,962,923 gas @ current gas price 1.5 gwei + historical L1 fee 341,438,309,187 wei; even 10x gas does not change NO-GO.
- Exact canonical bridge live quote not fetched (no bridge API key); reserved $0.15 funding; bridge route addresses from Superchain registry live.
- Whether Unichain sequencer has private orderflow / private mempool is not publicly documented/verified; irrelevant to NO-GO because attack itself is negative EV (-$1.10), so copycat/front-run cannot steal positive value.
- Historical exploit tx input bytecode contains constructor args (launcher, attacker) verified by patching last 20 bytes to arbitrary recipient in fork test; no source for helper beyond bytecode/decompile.
