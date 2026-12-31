# EX-64 UNVERIFIED blockers

1. **Arc native USDC precompile execution (UNVERIFIED real broadcast / modeled in fork).**
   Arc's USDC at 0x3600...0000 is a chain-native precompile that cannot execute inside
   local revm/forge. The fork PoC etches MockUSDC at 0x3600 and seeds the EXACT pinned
   token balances (hook 385,075,048; PoolManager 2,456,679.941385 USDC at block 37616682).
   Hook/factory/PoolManager/BIRDIE bytecode and storage are from the pinned Arc fork. The
   real node's `eth_call` to `compound` with the PoC args succeeded at block 37616682
   (returns `0x...02f47159...02fe5230`), so the deployed bytecode path is live; an actual
   signed broadcast was not performed (hard rule).
2. **Exact cooldown length (240 blocks).** Immediate repeat of `compound` after the attack
   reverted on the fork with selector `0x11d1c18c`; the 240-block length is from the
   wave_13 Panoramix/Heimdall decompilation, not re-measured by rolling 240 blocks here.
3. **Robinhood Chain V4 deployment (UNVERIFIED exploit).** Live V4 deployment on chain
   4663 (factory 0xC739..., hook 0x2c66..., LpVault 0x7Baa...) has different bytecode
   hashes (factory 23,282 bytes / hook 23,315 bytes) and was not fork-tested or enumerated
   for pending balances; only Arc was proven.
4. **Other 274 Arc pools (UNVERIFIED individual optimal profit).** Live `pendingOf`/`grossOf`
   were scanned for all 275 launches at block 37616682; CATTAX was optimized and negative
   (-0.1944 USDC best); other pools were not individually fork-tested. Aggregate pending
   + gross upper bound implies < $5 even at BIRDIE's ~1.12% capture rate.
5. **Bridge quotes are time-sensitive** (Across API 2026-12-22 ~01:20Z); re-quote before
   any future action. Actual broadcast tx not run.
