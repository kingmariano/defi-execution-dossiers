# EX-377 — corrected live-state arithmetic (Robinhood Chain pin 149550708)

- Pin: block 149550708, hash `0x2c5ca92a652e0aa3566e8eac83e0f084c624da9f1a277635289eca7a34882e65`,
  timestamp 1798605376 (2026-12-30T04:36:16Z), gasPrice 20,046,000 wei.
- ETH price: $1,555.72 (Coinbase 2026-12-30T04:44Z; DefiLlama $1,554.64).
- 16 unpatched pads checked fresh (8 v2orig 24,257 B, 8 v1quoted 24,486 B, 1 v1eth 24,456 B):
  launchCounts unchanged vs dossier (0x8f67=145, 0x77103b=82, 0xfcd6=428, 0x0c3b=29, ...);
  v1eth launchFeeWei=1e24 wei (1,000,000 ETH) blocks squat; v1quoted fee=2.5e14 wei.
- Bug path: `abort(id)` has no `l.aborted` guard, no `launchIdOfToken[l.token]==id` check, and
  transfers `IERC20(l.token).balanceOf(address(this))` (whole pad balance) to `l.creator`.
- Fresh fork PoC (state = latest live; Foundry header reports stale block 26740892 same as dossier
  tooling artifact): `test_exploit_stale_abort_steals_victim_supply` PASS with synthetic 100 WETH
  victim arm (attacker receives 100e18 WETH); fuzz 256/256 PASS (default runs); gas 1,042,947
  test gas (including victim deposit/approve). Attacker-only cost is two txs (createLaunch +
  abort) ~400k gas; 0 launch fee on V2orig.
- Live victim state = 0: all 5 pre-existing aborted launches have pad token balance 0 and
  `launchIdOfToken=0` (`negatives_and_siblings.json`). All active external-token launches have
  nonzero `launchIdOfToken`, so `createLaunch` for those tokens reverts `TokenInUse` and no
  attacker-owned stale id exists. No armed supply currently shares a token with an attacker id.
- Permissionless stray sweep (no victim needed on unpatched pads with launchIdOfToken=0):
  - 28 reachable entries with balance>0: 20 on v2orig, 8 on v1quoted.
  - Gross realizable value using live DexScreener prices or active Uniswap V3 pool spot prices:
    **$0.020625 total** (v2orig $0.010119 + v1quoted $0.010507).
  - Largest single entry: USDG `0x0ef3...` 5e18 on pad 0x77103b = $0.007858 (v1quoted);
    next TSLR 7e18 on 0x8f67 = $0.005456 (v2orig); USDG `0xa913...` 2e18 = $0.003112 (v2orig);
    JUGGERNAUT $0.001203; BYCOCKET $0.001111; others <$0.001.
  - No observable exit (price $0): NVDA 25e18 (transferable, fork-swept!) has no DEX pair on
    DexScreener, no v3/clFactory pool, no Blockscout exchange rate; CLOCKIN, SPROUT, 0xUSD,
    other USDG/PONS/STONKS/0xUSD/MOONCOIN/STOCK/MANCER/AGI/CACA-clones with no pair; AVNT 2,026e18
    transfer-from-pad reverts (Vyper hook); USDG 0x98b2 20e18 transfer reverts "balance too low".
  - Per-sweep gas measured in fork: 403,815 gas (NVDA), 379,233 (PEPONS) -> at 20,046,000 wei
    = `0.00000809487549 ETH = $0.012593` (plus any intrinsic tx gas; ~$0.013-0.015). Best single
    token gross $0.007858 < one sweep's gas; giant v1eth CLOCKIN strays require 1e24 wei fee and
    are unreachable.
- Net now: **$0.00** (no victim; even the best permissionless stray sweep is net-negative).
- Conditional victim value: 100 WETH = $155,572 at $1,555.72, but requires a third-party victim
  to `createLaunch(X)+arm` on an unpatched pad after attacker pre-squat; not extractable now.
- Minimum capital: 0 principal (V2orig launchFee=0) + ~$0.013 gas on Robinhood Chain; ~$0.39
  launch fee + gas on v1quoted; bridge fixed fee ~$0.03 if funding from ETH treasury. << $500.
- Loopability: no standing loop. If a victim ever arms, stale id is reusable for repeated
  sweeps of any later balance of that token (including sellbacks/strays), but victim supply is
  a one-time external event, not a time-accruing stream. No maturity date.
