# EX-416 — Duplicate / overlap and sibling checks

## Duplicate / overlap

- `pocs/INDEX.csv` has 416 entries; the only TRONSAVE / `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` / `bulksendToken`
  entry is **EX-416 itself**. No other dossier in `extractables/` references TRONSAVE or this contract.
- Grep across all `execution-campaign/reports/EX-*/` for `tronsave|multisender|TVy3BzRk|bulksend` found no prior
  report overlap.
- Batch overlap candidates explicitly checked:
  - `EX-51` (fan.fun, HyperEVM) vs `EX-400`/`EX-401` (Fan App Perps/Spot, HyperEVM): same Keys contract family,
    unrelated to EX-416 (Tron).
  - `EX-150` (Poolz Network, BSC) vs `EX-371` (Poolz Vesting, BSC): same Poolz family, unrelated to EX-416.
- Conclusion: **no duplicate**; EX-416 is a distinct Tron target.

## Sibling table (scanned live)

| Target | Chain | Address | Code hash / status | TVL / value | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|---|
| TRONSAVE MultiSender (primary) | Tron | `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` | sha256 `2c118dab...`, 3,481 B, immutable; matches dossier | 3.0 USDT + 448 sun + 13 unvalued TRC10 | $2.997 gross max (net negative) | **live bug**, NO-GO on economics; `evidence/poc_simulation_fresh.json` |
| TRONSAVE other 11 deployer contracts | Tron | TronSave `TFsHUj...`, RelayHubToken `THKmzy...`, ResourceQuery `TYLUEy...`/`TXNWK...`, Migrations `TEbcq...`/`TYyaz...`, RelayHubWTRX `TNMdt...`, ExampleDapp `TTGS...`, ExampleDapp2 `TXEte...`, Forwarder `TSbK9...`, BatchQuery `TGVxu...` | all distinct code hashes, no proxy; live balances | 0 USDT, 0 TRX each | $0 | no value; `evidence/all_deployer_contract_balances_fresh.json`, `evidence/deployer_contracts_codehash_fresh.json` |
| Tronscan contracts named MultiSender/Multisender/etc. | Tron | 179 contracts returned by `/api/contracts?search=MultiSender` (full list in `evidence/sibling_scan_named_multisender.json`) | `eth_getCode` all 179, 0 fetch errors; **only TVy3 matches target bytecode** | some other different-code multisenders hold native TRX (e.g. `TDk3...` 3,580 TRX, `TLCjZ...` 998 TRX, `TAodz...` 770 TRX) | not proven extractable by this bug (different bytecode; no same-bug path) | no same-bytecode clone; residual name-search gap UNVERIFIED |
| TRONSAVE on other chains | — | — | DefiLlama id 5864 chains only `["Tron"]`; GitHub org only docs/sdk/mcp/node repos, no contracts | — | $0 | no cross-chain sibling; `evidence` dossier artifacts re-read |
| TRC10 spam balances on primary | Tron | 13 asset IDs (1004990..1005207) in `evidence/multisender_trc10_balances.json` | Pay.bi, HX28com, BestAdsCoin etc. | no price/exit in Tronscan overview ($0) | $0 | worthless spam; no exit |
| Native TRX dust on primary | Tron | 448 sun | `bulksendEther([0,448])` simulation reverts Panic(17); not proven drainable | $0.00013 | $0.00013 if it were drainable | negligible |

Residual sibling caveat: Tronscan does not provide bytecode-hash search, so a differently named contract with the
same runtime cannot be ruled out exhaustively; scanned 179 named variants found none. This does not change the
primary NO-GO because the target itself is < $5 gross.
