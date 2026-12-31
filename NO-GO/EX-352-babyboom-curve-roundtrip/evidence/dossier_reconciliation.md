# EX-352 dossier vs live/snapshot reconciliation

| Item | Dossier | Live/snapshot verification | Difference |
|---|---|---|---|
| Chain status | presented as executable_now on BounceBit 6001 | Chain permanently halted/sunset; latest state fixed at snapshot block 20697260 (2026-08-19T21:02:35Z), no blocks since shutdown; bridge closed; BB reissued on BNB Chain | **Critical**: no live execution path |
| Block / state | pinned block 20697260 hash 0x7090... | same block/hash/timestamp; `total_blocks` = 20697260; latest = pinned | unchanged snapshot |
| Factory pairs | 358 pairs | `allPairsLength()` = 358; all 358 fetched and balance-scanned | match |
| Legacy pairs | 18 on beacon 0x8E46 (impl 0xAe5E), total 0.441470798743363703 BB | verified beacon slot for all 358: 18 old (0x8E46) total 441470798743363703 wei; 340 new (0x84e6) total 39,441,795,471,400,005 wei | match old; new total differs from dossier text line 41 (39,441,795,471,400,010, +5 wei) — dossier results JSON has correct ...005 |
| Impl / beacon codehashes | old impl 4,813 B 0x01309522... ; new 3,049 B 0x33a24cd2...; beacons 837 B 0xcd9bc72c... | exact match | match |
| Beacon ownership/impl | owner 0xCDf40a; old->0xAe5E; new->0xd5f2 | exact match via implementation()/owner() | match |
| Top pair state | 0x0ee6 native 328,601,900,185,222,503 wei; R1 10,659,559.125593213e18; R0 50e18+B | exact match storage slots 0x33-0x38 and eth_getBalance; token balanceOf(pair) = 10,659,559.125593213 tokens | match |
| 0xa2d9 state | native 85,858,898,558,141,200; R1 10,711,283.751694571e18 | exact match | match |
| Exploit / profit | 0x0ee6 drains B with x=2.794616079539513687 BB; 18 pairs 0.441470798743363703 BB ≈ $0.001386 at $0.00313865 | local exact-runtime test with live token bytecode and live storage drains 0.328601900185222503 BB; all 5 nonzero old pairs sum 0.441470798743363703 BB; at live stats price $0.0032313 gross $0.001427; net after gas ~$0.00135 | economically same dust; dossier price slightly stale |
| Gas | ~10.01 gwei, <=0.006 BB per pair | eth_gasPrice 10,009,345,794 wei, basefee 10 gwei; local test 350,245 gas; 500k conservative = 0.0050047 BB ($0.000016) | match |
| Economics/capital | x=2.7946 BB upfront, no flashloan | capital x=$0.00891 + gas=$0.000016 = $0.00893, under $500 but chain halted; theoretical max net $0.00135 << $5 | dossier omitted chain halt and $5 threshold |
