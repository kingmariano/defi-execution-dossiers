# EX-190 negative controls (live opBNB state)

All controls executed with `eth_call` state overrides against real deployed code and real USDT state; no transaction was signed or broadcast.

1. **Zero USDT balance attacker** (`negative_zero_balance.json`, pin `220114849`-series):
   - Candidate helper with computed outcome 1, no USDT balance override.
   - Result: revert `ERC20: transfer amount exceeds balance`.
   - Confirms the attacker must pay the minimum 1e-10 USDT stake; the exploit is not zero-cost, but the stake is dust.

2. **Wrong outcome choice** (`sim_outcome2_and_controls.json`, pin `220108855`):
   - Helper address whose computed outcome is 1, bet on choice `0` (`requireMatch=false`): `pendingRewards=0`; `claimReward()` reverts `No rewards to claim`.
   - Helper address whose computed outcome is 0, bet on choice `1`: `pendingRewards=0`; `claimReward()` reverts `No rewards to claim`.
   - Confirms the attacker must bet on the actual computed outcome; guessing wrong yields zero and loses only the tiny stake + gas.

3. **Outcome 0 collision control** (`sim_main_attack.json`, pin `220107829`):
   - First two candidate addresses 0x...a11c and 0x...a11d both computed `outcome=0`; `Attack.attack` reverted with `outcome0` before betting.
   - Third address 0x...a11e computed `outcome=1` and returned pendingRewards `1.11150095 USDT`; proves outcome 0 addresses must be skipped (or helper address ground off-chain / via factory).

4. **Sibling 0x859c BNB roulette direct path blocked** (`sim_bnb.json`, pin `220109988`):
   - AttackBNB on 0x859c (BNB roulette v1, balance 0.0009 BNB, min bet 0.01 BNB) reverted at bet with `No WhiteTokens staked` for outcomes 0/1/2.
   - Contrast: 0xe651 BNB roulette succeeded for outcome 2 (`pendingRewards=0.000026096 BNB`, net `0.000025996 BNB` after 0.0000000001 BNB bet).
   - Dossier listed 0x859c among "same primitive available" siblings without noting the WTE-staking gate; that claim is overstated.

5. **USDT balance storage slot check** (`sim_main_attack.json`):
   - `balanceOf(game)=1144800000000000000` equals `eth_getStorageAt(USDT, keccak(game,0))`; owner `balanceOf=57857335222765015` equals its slot-0 storage. Confirms USDT balance mapping is slot 0, so the simulation state override is exact.
