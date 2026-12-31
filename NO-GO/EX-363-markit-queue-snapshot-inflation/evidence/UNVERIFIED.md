# EX-363 UNVERIFIED items

- **Owner action/timing:** vault owner EOA `0x3161B79244ca5E128EbfaAE7F4a0B56D35900884` must call `resolveAndCollect(0x7eE7..., outcome)` (onlyOwner). Nonce 2790 is identical at dossier pin 76444485 and fresh pin 77063942; no off-chain signal or contract guarantee of future action. Cannot be forced permissionlessly.
- **Primary fork proof uses model prank:** the full exploit test uses `vm.prank(vaultOwner)` only for the trigger (same model change as dossier) and funds the test attacker via protocol treasury `vm.prank`; no protocol state is modified. The negative-control test proves attacker cannot resolve or process the queue at pin.
- **Secondary `placeBet` post-close path:** source-verified from MarketEngine (`CloseOnly` allows skew-neutral/reducing bets when liabilities equal; resolve onlyOwner), not separately fork-simulated; depends on owner resolve + ordering/outcome choice.
- **Bridge fill:** Relay quotes captured 2026-12-30 from live API; actual fill can differ slightly; Base gas/L1 data fee varies.
- **No broadcast/sign:** all work read-only/forked/local; no key was used and no transaction was signed or sent.
