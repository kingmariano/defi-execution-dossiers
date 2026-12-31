# EX-346 dossier reconciliation (dossier pin height 1,948,227 vs fresh pin 1,949,265)

| Item | Dossier said (height 1,948,227) | Live at height 1,949,265 (block 21e69821..., 2026-12-30T04:29:36Z) | Difference / impact |
|---|---|---|---|
| stakeState box | `fd1a5bce...201cc`, R4 `[24514691332,1095,1774,1740595860900,86400000]`, stakeToken 999,998,226 | identical box id/tokens/R4 | unchanged (no activity) |
| stakePool | `6ee44193...6adab`, ERGOPAD 18,084,994 | identical | unchanged |
| emission | `fe57dcbb...57993`, ERGOPAD 1,076, R4 `[26204054477,1094,0,29300000]` | identical | unchanged |
| stake contract hash | 428-byte tree blake2b `25b7486b...77ff0` | identical, embedded in live state tree | verified |
| Remaining emission | 180,860.70 ERGOPAD | 18,086,070 base = 180,860.70 ERGOPAD | same |
| Deep ERGOPAD/ERG pool | box `3dcccfdb...` 272.872579254 ERG / 8,690,765.94 ERGOPAD; spot 3.1398e-5 ERG/ERGOPAD | live pools: `075dd21b...fcbf1` 272.729188165 ERG / 8,695,398.97 ERGOPAD (3.1364e-5); shallow `9f9d786a...` 0.155905 ERG / 5,003.19 ERGOPAD | Box id changed (pool traded/moved since dossier pin); reserves slightly different; spot nearly same. Dossier's box id stale. |
| ERG price | ~$0.1525 (DefiLlama/CoinGecko 2026-12-28) | $0.152451 CoinGecko at capture ($0.152172 DefiLlama; $0.154596 at 05:15Z) | ~same |
| Immediate exit | Dossier claims "selling 180,870.70 ERGOPAD ... ≈5.6 ERG ≈ $0.85" in economics but step 5 immediate gives 135,653.03 ERGOPAD; mixes immediate vs 8-week quantities | Immediate 135,653.03 ERGOPAD → **4.176991 ERG = $0.6368 gross**; 8-week 180,870.70 → **5.541047 ERG = $0.8447 gross** | Dossier conflates 25%-penalty immediate amount with 8-week full amount; immediate is $0.637 not $0.85 |
| Transaction count | 5 txs | 5 exploit txs + 2 helper-token mints needed = **7 txs** | PoC uses impossible placeholder token IDs 0x…01/0x…02; real attacker mints helper tokens (verified in signer selftest); fees +0.0022 ERG |
| Gas/fees | "~5 Ergo tx fees (~0.005 ERG)" | 7 × 0.0011 = 0.0077 ERG + 0.01 buffer = 0.025 ERG ($0.0038) | minor, still dust |
| Profit conclusion | "~$0.84 net positive, extractable_now" | max net **$0.841** after 8-week wait; **$0.633** immediate; both **<$5**; Rosen min $10 bridge > gross | **NO-GO** (profit < $5 and non-repatriable economically) |
| Script/state still valid | yes | fresh POC validates all 5 txs; signer selftest validates 7 signed txs incl proofs | exploit real; verdict economic only |
