# EX-346 — ErgoPad all-in arithmetic (pinned Ergo mainnet height 1,949,265, block id 21e69821...95b37c, ts 1798604976459 = 2026-12-30T04:29:36Z)

Reference prices at pin/capture: **ERG/USD $0.152451** (CoinGecko simple price at capture; DefiLlama $0.152172; later 05:15Z preflight CoinGecko $0.154596) and **ETH/USD $1,540.79** (CoinGecko). ERGOPAD token has **2 decimals**; total supply `40,000,000,000` base units = 400,000,000 ERGOPAD.

## 1. Live state at pin (raw in `live_state_raw.json`, fresh POC in `poc_run.log`)
| Box | Box id | Value (nanoERG) | Tokens | R4 |
|---|---|---:|---|---|
| stakeState | `fd1a5bce...201cc` | 1,000,000 | stakeStateNFT 1; stakeToken 999,998,226 | `[24514691332, 1095, 1774, 1740595860900, 86400000]` |
| stakePool | `6ee44193...6adab` | 1,000,000 | stakePoolNFT 1; ERGOPAD 18,084,994 (180,849.94) | `[29300000]` |
| emission | `fe57dcbb...57993` | 1,000,000 | emissionNFT 1; ERGOPAD 1,076 (10.76) | `[26204054477, 1094, 0, 29300000]` |
| stake contract | P2S address `3eiC8ca...` | — | 428-byte ErgoTree; blake2b256 `25b7486b1a78647ad7d50a287e5e958b4e452a4bc86938c94218d706bc377ff0` embedded in live stakeState | — |

- Total remaining protocol emission = 18,084,994 + 1,076 = **18,086,070 base = 180,860.70 ERGOPAD** (0.0452% of 400M supply).
- Fresh live validation (`poc_run.log`): all 5 chained PoC txs pass `TransactionContext::validate` against the actual live ErgoTrees at pin; fake unstake rewrites total `24,514,691,332 → 1,000`; emit moves `18,086,070`; compound pays `18,086,070` to the 1,000-unit stake box (total `18,087,070`); immediate unstake (25% penalty) gives `13,565,303 base = 135,653.03 ERGOPAD`, penalty burned `4,521,767`; 8-week wait gives `18,087,070 base = 180,870.70 ERGOPAD`.
- Live `stakeState` NFT/tree unchanged vs dossier pin 1,948,227 (box id identical, same creationHeight 1,941,068). State total `24,514,691,332` base = 245,146,913.32 ERGOPAD staked across 1,774 boxes; those user stake boxes are protected by per-user key boxes and not spendable by this exploit.

## 2. Exit liquidity (only two live ERGOPAD/ERG pools; Spectrum/ErgoDEX v1 template, 0.3% fee assumed, reserve = box.value − 1,000,000 nanoERG min box)
| Pool box | ERG reserve | ERGOPAD reserve (base / tokens) | Price ERG/ERGOPAD |
|---|---:|---:|---:|
| deep `075dd21b...fcbf1` | 272.728188165 ERG | 869,539,897 / 8,695,398.97 | 3.1364e-5 |
| shallow `9f9d786a...24e8` | 0.154905131 ERG | 500,319 / 5,003.19 | 3.0961e-7 (much worse; tiny) |

- Constant-product with 0.3% fee (`dx_eff = dx×0.997`, `dy = y×dx_eff/(x+dx_eff)`):
  - **Immediate 135,653.03 ERGOPAD:** deep-only output **4.176979 ERG**; optimal split with shallow **4.176991 ERG** (4,514.9 base to shallow) → **$0.6368 gross** at $0.152451/ERG.
  - **8-week full 180,870.70 ERGOPAD:** deep-only **5.541017 ERG**; optimal split **5.541047 ERG** → **$0.8447 gross**.
- Shallow pool only adds 0.000014 ERG; deep pool caps realized ERG at ~5.54 regardless.

## 3. Costs / net now / max
- Real broadcast needs **7 transactions**: 2 helper-token mints (PoC placeholder token ids `0x…01/0x…02` cannot exist as UTXOs; real path mints two 30,000,000,000-unit helper tokens — verified in `signer selftest`), normal stake, forged unstake, emit, compound, unstake.
- Miner fee 0.0011 ERG/tx × 7 = **0.0077 ERG**; conservative buffer for min box values/storage rent **0.01 ERG**; total cost **0.025 ERG = $0.00381**.
- **Net now (immediate, 25% penalty):** gross 4.176991 − 0.025 = **4.151991 ERG = $0.6330**.
- **Max at 8-week maturity (0 penalty):** gross 5.541047 − 0.025 = **5.516047 ERG = $0.8409**; maturity date if staked 2026-12-30 = **2027-02-24 (56 days)**. Both far below **$5**.
- **Minimum capital:** on-chain only 1001 base ERGOPAD (10.01 ERGOPAD ≈ $0.000048) + 0.025 ERG fees/rent = **0.0253 ERG ≈ $0.0039**. From ETH treasury, Rosen Bridge min fee **greater of $10 or 0.5%** (+ network fees, practical min transfer ~64.16 ERG ≈ $9.78) → **all-in min capital ≈ $10.01** (practical ~$20 if buying ERG+paying fee). Fits $500 but dominates the <$1 gross.

## 4. Loop / time curve
- **Not loopable:** the exploit drains the entire remaining protocol ERGOPAD (18,086,070 base) in one 5-step sequence; after that pool/emission are empty and state total is corrupted; ErgoPad is dead (DefiLlama deadFrom 2026-03-01, API DNS dead) with no future emission inflow. Waiting 8 weeks only removes the 25% penalty (+$0.208), still **$0.84 < $5**.
- Could earlier/later state changes increase amount? No: total staked and emission are fixed singletons; any other user/staker action can only advance boxes/checkpoints, and our preflight+signer re-verify live box state and recompute amounts dynamically.
- Break-even vs $5 threshold would need gross ERG output ≥32.8 ERG (≈5.9× current 5.54 ERG cap) — i.e., pool ERG reserve ≈1,600 ERG at same price or ERG price ≥$0.90 with 5.54 ERG; neither exists. Rosen min $10 fee alone exceeds max gross regardless.

## 5. Verdict arithmetic
Expected net now **$0.633**; max **$0.841**; min capital **$10.01** all-in (dust $0.004 on-chain); **NO-GO / no_go**. Decisive blockers: (1) max extractable <$1 vs $5 floor; (2) ERGOPAD exit depth caps at 5.54 ERG; (3) Rosen min $10 fee / CEX withdrawal minimum > gross → not economically repatriable; (4) one-shot, non-loopable, protocol dead. What would flip: exit depth/price ≥ ~5.9× (so gross ≥$5 with a <$1 bridge/CEX route) or a cheaper bridge (<$0.50) plus a much larger emission balance; also if a large ERGOPAD/ERG liquidity venue (e.g., CEX market) exists.
