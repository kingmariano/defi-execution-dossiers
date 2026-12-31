# EX-291 — Siblings, duplicates and overlap check

## Same-protocol targets
- Only one `Staker` deployment exists: `0xa42BadB71271e9A460ED93C501308ECaab770c37`
  (runtime 13,354 B, keccak `0x57a83872fffb3835bed1b8b2d67e0c2985cc0439405b0f78be59f5f5ae61aa28`;
  dossier address-discovery result lists a single Staker implementation, no clones/factory family).
- All 9 whitelisted reward assets share the same `distributeReward`/`ampShares` bug; there is no
  separate sibling contract to attack. Reward sources:
  | source | chain | address | live pending/flow | status | evidence |
  |---|---|---|---|---|---|
  | CollectorHelper + collector1 (PLSX/PXDC) via LQTYStaking `0xd92DF...` | PulseChain | `0xc66E...`, `0xf7f4...`, `0xd92D...` | $11.02 pending at pin (PLSX $8.19 + PXDC $2.83) | live, fork-verified | `evidence/live_state.json`, `pending_rewards.json` |
  | collector2/distributor (HEX/HEXDC) via LQTYStaking `0xCeC2...` | PulseChain | `0xc4D6...`, `0x6845...`, `0xCeC2...` | $6.29 pending at pin (HEX $3.50 + HEXDC $2.79) | live, fork-verified | same |
  | Collector0/3/4 (WPLS/USDL/LOAN/EARN/PXDC/PLSX) | PulseChain | `0x8675...`, `0xa3A1...`, `0x3030...` | 0 balances at pin | live, empty | `live_state.json` |
  | Staker other chains | — | — | none (DefiLlama protocol `powercity` PulseChain only; result `chains_covered: pulse`, missing none) | no deployment | dossier discovery |
- Other protocol contracts (Metadata, Zapper, 2a7f/045a/...) hold no reward value per dossier; the
  Staker itself holds reward token balances owed to existing ampShares ($0 attacker-claimable).
- Dust LP underflow edge (`test_postWithdrawDustLpUnderflow`) is a separate non-extractable
  liveness bug (moves no value), consistent with dossier; not used here.

## Duplicate / overlap against 416 pocs/INDEX.csv and EX-01…EX-223 reports
- `pocs/INDEX.csv` row EX-291 is the only row naming POWERCITY/PowerCity or this Staker/pair;
  no other EX ID targets `0xa42Bad...`, `0xc66E...`, `0x956f...`.
- Grep of all `execution-campaign/reports/EX-*/` for the Staker/pair/helper addresses: **0 hits**.
- Known batch duplicate candidates checked and **not related**: EX-400/EX-401 vs EX-51 (`Keys`
  contract), EX-371 vs EX-150 (Poolz vesting); neither touches POWERCITY.
- No prior campaign-repo overlap known.
