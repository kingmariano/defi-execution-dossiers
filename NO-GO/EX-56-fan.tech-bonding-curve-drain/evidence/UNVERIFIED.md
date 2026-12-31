# EX-56 — UNVERIFIED items and exact blockers

1. **Full live re-scan of all FanTech subjects not re-executed in this run (UNVERIFIED coverage).**
   - Dossier reported a 7,441-subject sweep at block 104,873,971 finding exactly three profitable pools (P1/P2/P3). The raw subject list is not persisted in the wave folder.
   - Exact blocker: Mantle public RPC returned HTTP 400 for `eth_getLogs` over the requested range (`eth_getLogs` range/limit restriction), and no indexed subject list was saved; therefore we could not enumerate every subject fresh.
   - Mitigation: (a) all three known vulnerable pools have byte-identical live state at pinned block 104,885,530 to the dossier pin 104,873,971; (b) all 28 legacy FanTech/Gift implementations/proxies in `lineage_contracts.json` were checked live at block 104,885,530 — every non-canonical FanTech proxy has native balance **0**; only canonical proxy `0x5316...` (42,088.35 MNT) and separate Gift proxy (50,949.4 MNT, solvent) hold funds; (c) DefiLlama lists fan.tech only on Mantle. Residual risk: an unreported fourth pool with >~25 MNT extractable value could exist and would need fresh log enumeration.

2. **Mantle explorer verified source fetch failed in this run (UNVERIFIED source retrieval).**
   - Exact blocker: `explorer.mantle.xyz` returned HTTP 502 and Etherscan V2 API returned "Missing/Invalid API Key" for chain 5000.
   - Mitigation: dossier states implementation `0x20aa28...` is verified `FanTech v0.3.0`; our fork proof runs directly against deployed proxy bytecode (code hashes match pinned and latest and lineage metadata) and reproduces exact profit/state deltas and negative controls without relying on reconstructed source.

3. **Exact Relay quote for post-gas 1.757505 MNT exit (UNVERIFIED exact quote).**
   - Exact blocker: Relay API returned HTTP 429 after anchor quotes were collected. Interpolation uses live anchors `1.805405537960697912 MNT -> 0.000216367212789946 ETH` and `2 MNT -> 0.000241571866951186 ETH` from `bridge_quotes.json`. Even the most favorable anchor impact (~7.16%) leaves net ≈$0.31, far below $5, so the NO-GO verdict is insensitive to this estimate.

4. **Full pool balance accounting difference (UNVERIFIED classification).**
   - Canonical proxy native balance `42,088.351151466623480533 MNT` exceeds dossier's summed 7,441 `pool.value` (`40,837.57780396228 MNT`) by ~`1,250.77 MNT`. This is likely accumulated/unclaimed protocol/creator fees or untracked accounts but was not classified; no unprivileged function to sweep it was found in the fuzz/negative controls, and it does not change the three live exploitable pools' 1.8054 MNT profit.
