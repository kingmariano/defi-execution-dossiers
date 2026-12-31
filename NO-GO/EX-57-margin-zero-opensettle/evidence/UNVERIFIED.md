# EX-57 UNVERIFIED blockers / caveats

1. **Source-to-bytecode compiler equivalence not independently recompiled.** Local source lineage
   files copied from the wave_12 verified-source cache; runtime code hashes are pinned at block
   84437256 and runtime behaviour matched raw `eth_call` + fork execution, but no independent
   solc rebuild/bytecode diff was run in this verdict pass. Blocker: no explorer API key used in
   this pass; source provenance is the dossier cache.
2. **Relay bridge quote is time-sensitive / off-chain.** Relay `/quote` responses captured
   2026-12-22T01:39Z; fees/time may change before broadcast. Sonic Gateway native bridge exact
   Fast Lane fee and minimum deposit are not specified in public docs and were not quoted.
   Blocker: no official Sonic Gateway fee API; Relay quote is the verified economic route.
3. **Shadow v3 pool same-pool exit output is model-dependent on settlement swap tick impact.**
   Fork execution at block 84437256 measured 40.540506697628385177 wS for 245.704781270541854700
   GOGLZ; the live `eth_call` profit is 245.706481782616840725 GOGLZ without the tiny
   acquisition swap. Different exit routes (Shadow v2 / Defive) are shallower and yield ~$0.61
   at displayed prices; same-pool exit is optimal but moves pool price. No off-chain quote
   guarantees the exit amount.
4. **Priority fee / inclusion price on Sonic not pinned.** Base fee at pin is 50 gwei; actual
   inclusion may require higher gas price; gas is ~$0.004 at 50 gwei and makes no difference to
   the <$5 NO-GO conclusion.
5. **Future profitable expired options unknown.** Max profit is current-state option 3 only;
   future options may add value but cannot be counted now. No loop exists at current state.
6. **No private mempool / protected relay verified for Sonic.** If none exists, atomic executor
   prevents mid-sequence theft but a competitor can still race to settle option 3 first; no
   protected endpoint was confirmed from public docs.
