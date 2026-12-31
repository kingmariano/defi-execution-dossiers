# EX-289 UNVERIFIED / caveats

- **Existing staker count 14:** dossier claims 14 nonzero pool-1 stakers; we did not
  enumerate every staker. We verified at least the documented largest staker
  `0x37F3...d67A` has amount 896,381.299124309029192989 PED and that fresh
  deposit/withdraw revert. The count does not change the blocker: an attacker without
  any existing staker key cannot receive PED.
- **Old farm / vesting / vault insolvency secondary observations:** not re-verified
  live; they are not attacker paths and do not affect this verdict.
- **iZiSwap swap execution:** `state()` returns zero active liquidity/liquidityX;
  we used the pool's on-chain USDT balance 4.817651 as an upper bound on exit value.
  Whether a tiny swap would execute at all was not fork-tested; the bound is already
  < $5 either way.
- **Scroll bridge exact official withdrawal delay:** not timed; Relay quote ETA 2–4
  min was saved live, official Scroll bridge fallback uses L2→L1 proof/finalization
  and is slower. Only relevant if a cooperating staker existed.
- **BSC `$PED` token 0x274f...**: a separate token named "Perseid Finance"/"$PED"
  exists on BSC (code 11,246 bytes) with no farm at the Scroll farm address; no bridge
  or path connects Scroll PED to it. Treated as unrelated; not verified for liquidity
  or ownership.
