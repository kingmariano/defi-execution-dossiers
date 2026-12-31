# EX-309 dossier vs fresh live reconciliation

| Item | Dossier (pinned slot 486,931,066) | Fresh live (slot 487,617,557, blockTime 1798595518 = 2026-12-30T01:51:58Z) | Difference |
|---|---|---|---|
| Program | mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4, ProgramData EpjVg..., upgrade authority 3sPEBs..., last deployed slot 483411089 | same program; ProgramData meta slot 483411089; ELF slice sha256 8e644342... identical; verify.osec.io still verified commit 25a627e... | unchanged code |
| Source claim | deployed commit 25a627e removed MIN_STAKE_HOLD; withdraw checks only created_at+lock_duration | fresh live program bytes match; source `withdraw_v2.rs` unlock check `created_at + lock_duration.max(0)`; `deposit_v2.rs` accepts lock=0 and weight_version=1 (1x) | verified |
| Treasury.total_staked | 137,541,967,396,203,243 = 1,375,419.674 weighted GODL | 139,075,632,905,870,996 = 1,390,756.329 weighted GODL | +15,336.655 GODL (+1.1%) from new staking; dilution slightly lowers attacker share |
| Treasury.balance | 0.51822839 SOL | 0.193582148 SOL | -0.324646242 SOL: bury operations happened since dossier; live stream active |
| Treasury.total_unclaimed / refined | 538,424.277 / 209,186.498 GODL | 540,841.342 / 210,563.474 GODL | moved with mining/bury |
| GoldVault | total_sol_swapped 787.1425 SOL; total_xaut_distributed 18.379282; claimed 16.145594; stake_outstanding 0.129740 XAUT0 | total_sol_swapped 803.6535 SOL; distributed 18.652225; claimed 16.477382; stake_outstanding 0.074401 XAUT0 | +16.51 SOL swapped, +0.272943 XAUT0 distributed since dossier; BuyGold events active |
| SolMotherlode.amount | 0.04608585 SOL | 0.883305073 SOL | pending gold distribution grew 19x; live recheck 18.5 min later shows 0.318623294 after another BuyGold |
| Config stake_gold_round / stake_gold_lamports | 494130 / 7,680,976 lamports | 494130 / 147,217,504 lamports (fresh recheck 53,103,888, consistent with partial pre_buy stage) | active staker-gold share ~1/6 of motherlode; round already started so immutable |
| Market price GODL | $0.38454 | Jupiter/DEX $0.43107 (CoinGecko/DefiLlama stale $0.40996) | +12% DEX price; used live executable Jupiter quotes |
| Market price XAUT | $3,587.18 | Solana XAUT0 Jupiter exit ~$3,537/unit; DefiLlama $3,536.69 | small difference |
| Dossier profit model | 100k GODL captures $0.186/event at 0.518 SOL event; predicts tiny per-event cash; calls conditional due ordering | Fresh stream observation: 93 Bury + 5 BuyGold events in 9.4-9.6h = ~$639/day to all stakers; unlocked deposit can hold continuously and capture pro-rata share without JIT ordering; $300 90d net $12.55, max $141.08 at $498/365d | Dossier evaluated single event/order gate and ignored continuous unlocked stream; fresh GO maturity_gated |
| Dossier "requires ordering before distribution" | Says JIT must front-run/order before Bury/BuyGold | False for economics: unlocked StakeV2 can be deposited once and held (no lock); rewards accrue via stake_rewards_factor / stake_factor at each distribution; ordering only matters for single-event JIT which is impractical/operator-private | classification corrected to maturity_gated stream |
| Flashloan | "existing GODL holder or flash/borrowed GODL" | No GODL lending market; operator-only distribution makes same-tx capture impossible; own capital $100-500 used | flashloan impossible atomically, unnecessary non-atomically |
| Task scope | dossier calls it conditional, HIGH confidence | Fresh verdict GO maturity_gated, MEDIUM confidence due 90-day operator/price/upgrade externalities | confidence calibrated |
