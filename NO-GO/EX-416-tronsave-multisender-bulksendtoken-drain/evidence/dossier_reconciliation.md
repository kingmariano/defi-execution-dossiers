# EX-416 — Dossier vs fresh live-state reconciliation

| Item | Dossier (pin block 89303487, 2026-12-29T23:05Z) | Fresh live (pin block 89310946, 2026-12-30T05:19:33Z) | Difference / assessment |
|---|---|---|---|
| Chain / chain id | Tron mainnet | Tron mainnet, `eth_chainId=0x2b6653dc` (728126428) | same |
| MultiSender address | `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` | same | same |
| Runtime code size / sha256 | 3,481 B, `2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd` | 3,481 B, `2c118dab...` (fresh `eth_getCode` both publicnode JSON-RPC and TronGrid) | **identical** |
| USDT balance of MultiSender | 3,000,000 raw = 3.0 USDT | 3,000,000 raw = 3.0 USDT | same (also re-confirmed at dry-run block 89311711) |
| TRX balance of MultiSender | 448 sun | 448 sun | same |
| Attacker USDT | 0 | 0 | same |
| Attacker account existence | implied unprivileged; no account check shown | `getaccount(T9y...)= {}` (unactivated) | **omission**; real sender needs active funded account |
| Exploit simulation | `result=true`, energy 177,885, Transfer(0→MultiSender,0), Transfer(MultiSender→attacker,3,000,000) | identical result/logs/energy; `energy_penalty=118,391` included in 177,885 (base 59,494) | same; penalty field not shown in dossier JSON |
| Gross USD | 3.0 × $0.999 = $2.997 | 3.0 × $0.999 = $2.997 (fresh USDT $0.999, TRX $0.285714) | same |
| Energy burn cost | 17.7885 TRX ≈ $5.086 (dossier TRX $0.285908) | 17.7885 TRX × $0.285714 = **$5.0824** (`getEnergyFee=100` SUN) | same mechanism, small price diff |
| TronSave own quote | 65 SUN/900s = 11.5625 TRX ≈ $3.31 | live TronSave API: 65 SUN/900s, 11,562,525 sun = 11.562525 TRX = **$3.3036** | same |
| “Market energy 15–18 SUN” | claimed “observed external market providers ~15–18 SUN/energy”, net +$2.08 | **not reproduced**; live TronSave 65 SUN, JustLend reference 55 SUN/day; no evidence file/URL for 15–18 | **dossier claim unverified / likely wrong**; even 18 SUN net $2.082 < $5 |
| Break-even energy price | ≈58.9 SUN/energy before bandwidth | exact before exit = 58.97 SUN/energy (10.4895 TRX gross / 177,885 energy); with optimal 64,285-energy exit transfer = 43.30 SUN/energy | same order; live 65 SUN is above break-even |
| TRC10 / other tokens | “all other 11 contracts hold 0 TRX/indexed TRC20; MultiSender holds 3 USDT + 448 sun” | target also holds 13 unvalued TRC10 spam assets (assetV2); Tronscan `totalTokenCount=12`, `totalAssetInUsd=$2.99698` counting only USDT+TRX | **omission**, realizable value $0; other 11 contracts still 0 USDT / 0 TRX |
| Contract USDT history | not analyzed | recent incoming/outgoing TRC20 transfers show active legitimate bulk-send usage; residual balance stays 3 USDT | adds state-change/race risk |
| Pin timestamp | prose `1798585536000` ms vs saved JSON `1798585590000` ms (54 s mismatch) | fresh `1798607973000` ms, blockID `000000000552c6e2dad96fd45ea561d19fb8f32dc3afbcce197571f2e5b662c0` | minor dossier internal inconsistency |
| Economics conclusion | “net ≈ +$2.08 before bandwidth/tx fee … absolute upside small, one-shot/raceable” | All-in target-chain net **-$1.500** (live TronSave energy for exploit + plain USDT transfer exit) and negative after any bridge/CEX fee; absolute max gross **$2.997 < $5** | **dossier profit overstated** by ignoring exit energy/repatriation; verdict NO-GO |

## Dossier errors/omissions to record

1. “Observed external market 15–18 SUN/energy” has no source, URL, or transaction in the dossier evidence and was not
   reproducible live. Do not rely on it.
2. Dossier stops economics at energy for the exploit only (“before bandwidth/tx fee”); it omits the mandatory exit
   USDT transfer energy (64,285–130,285) and all bridge/CEX repatriation fixed fees, which push net negative.
3. Dossier omits that the example attacker address is unactivated and omits 13 valueless TRC10 balances.
4. Dossier's `pinned_block` assignment value is `"?"`; fresh pin is block `89310946`.
5. No error in the core bug: deployed code hash is unchanged, path is live and permissionless, and the exact
   `Transfer(MultiSender -> attacker, 3,000,000)` drain reproduces at the fresh pin and at dry-run block 89311711.
