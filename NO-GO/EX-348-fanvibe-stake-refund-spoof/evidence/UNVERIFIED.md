# EX-348 UNVERIFIED items

- **Backend source full repository**: only the dossier's excerpts of `src/server.ts`
  (`POST /stake/report`) and `src/engine/referee.ts` (`reportStakeTx`, `processStakeTx`,
  `refundRejectedStake`) were available locally; the Railway backend is deleted/404 so the
  deployed source and live `REFEREE_PRIVATE_KEY` account cannot be inspected. The logic
  excerpts plus local Node simulation are the evidence.
- **Alternative Railway deployments**: only `https://xcup-fanvibe-production.up.railway.app`
  and its `wss://` twin appear in the production bundle; no other backend host was found.
  Other undiscovered deployments are possible but UNVERIFIED.
- **FVB referee token balance exit value**: referee EOA holds 54,555.579483 FVB not mentioned
  in the dossier. `refundRejectedStake` sends only native OKB (`value: tx.value`), so this
  token balance is not reachable through the described vulnerability. Dexscreener returned
  `pairs: []`; Eulr API was unreachable; exit liquidity/value is UNVERIFIED and not counted.
- **Live X Layer bridge quote**: official bridge contract code and docs were verified; exact
  live LI.FI quote was rate-limited (HTTP 429), so third-party bridge fee figures are
  indicative from Dec 2026 quotes. Any bridge/CEX funding cost exceeds the ~$0.056 ceiling,
  so exact quote does not change the verdict.
