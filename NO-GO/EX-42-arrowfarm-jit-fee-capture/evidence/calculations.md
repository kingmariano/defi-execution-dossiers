# EX-42 calculations (Robinhood Chain 4663, pin 143741906, hash 0x192beb...d2b11c)

- Pin timestamp: 1797901768 = 2026-12-22T01:09:28Z; base fee 20,000,000 wei (~0.020 gwei); live gasPrice ~20.1M wei.
- Vault `spcx-usdg` balances at pin: 0.095433205030488574 SPCX + 2048.319414 USDG (~$2,063 total at SPCX $153.32; unchanged value vs dossier's ~$2,063, composition shifted with tick -226082 -> -225996).
- Pending fees unchanged: 1.424516335406607818 SPCX ($218.41 at $153.32) + 188.586344 USDG = **$407.00**.
- `lastHarvest` = 1796340899 = 2026-12-03T23:34:59Z (elapsed **18.07 days** before pin), fees still unharvested.
- Fresh fork deposit: 350 USDG -> 2.286846446387294368 SPCX; shares 351,692,215 = **14.46%** (1446 bps) of post-deposit supply.
- Keeper harvest (fork `vm.prank(KEEPER)` only): totalLocked/lockedProfit after harvest = **1.343345649539072142 SPCX + 178.643718 USDG** = $384.60; unlocked to 0,0 after warp +3601s.
- Exit: withdrawAll -> 0.538421256262537968 SPCX + 24,972.197115 USDG; sell SPCX -> +82.326185 USDG; final USDG 25,054.520900 vs initial 25,000.000000 => **gross net +$54.520900**.
- Early exit before keeper harvest (fork test): final USDG 24,998.970465 vs 25,000 => **- $1.029535** before gas (no fees captured).
- Attacker gas: conservative 3,617,205 gas (includes keeper harvest) * 20.13M wei = 0.00007281 ETH × $1487.504 = **$0.1083**; actual attacker-only txs are slightly less.
- Net on Robinhood after gas = **$54.4126**. Relay USDG→ETH bridge total impact ~0.28% (~$0.152) => **net repatriated max ≈ $54.26** conditional on keeper harvest. Expected now = $0 because gate is not permissionless; entering now and exiting before harvest loses ~$1.03 + gas.
- Capital all-in: 350 USDG principal + ~$0.13 USDG bridge impact/L1 gas + ~$0.11 RH gas ≈ **$350.25** (plus optional 0.01 ETH gas buffer ~$14.89 that remains mostly unspent); fits $500.
- Dossier note: totalLocked0/1 at old pin were 54,440,024,354,069,060 / 7,437,956 with lockedProfit 0,0 (stale >1h); dossier's table claiming 0/0 before harvest was inaccurate but immaterial. Target unlock/wait remains 1h after harvest; keeper has not harvested for ~18 days.
