# EX-429 dossier reconciliation (Reverse, Harmony) — live final-block re-derivation

Pinned live state: Harmony shard 0 final block **93,624,315** hash
`0xfe561c86435707025a2652675585da26382eef247b97aafdc9452c4e78c67c90`, timestamp
`1789051303` = **2026-09-10T14:41:43Z** (same block as dossier; two RPCs agree; block
93,624,316 returns `null`; peerCount 1; syncing `{0,0,0}`). Chain permanently halted.
Raw: `live_state_harmony_raw.json`, `live_state_harmony_decoded.json`,
`shutdown_evidence.json`, `broadcast_status.log`.

| Dossier claim | Live observation at final block / external source | Difference / status |
|---|---|---|
| Pin block 93,624,315, timestamp 1789051303 | Same block/hash/timestamp; latest block on api.harmony.one, s0 and harmony-0.drpc.org = 0x59497fb (93,624,315); block 93624316 = null | Confirmed; chain frozen at pin |
| Dossier treats exploit as executable_now; no halt warning in body | Harmony L1 ceased block production 2026-09-10T14:41:43Z; ONE migrated to ERC-20 on Ethereum; official sunset/proof URLs in `shutdown_evidence.json` | **Decisive blocker: NO-GO** (no tx can be mined; requires chain resume/fork) |
| ReverseVault 0x9a50... token/masterchef/treasury, totalShares 2312000000000000000000, performanceFee 200, callFee 50, paused false | All exactly match live (`paused=false`; eth_call earn() from EOA succeeds, from contract reverts "contract not allowed") | Confirmed |
| CoffinMakerV2 0xa385... rewardToken T2, fund Reverseum, dev_fund/marketing_fund 0x2b1f..., rewardPerSecond 1.5e18, totalAllocPoint 100, endTime 0, pool0 alloc 40 lastRewardTime 1636839426, pool1 alloc 50 lastRewardTime 1636742629, lpSupply 0 | All match live; poolLength=4; pool0 lpToken=T2; endTime()=0; rewardPerSecond=1500000000000000000; totalAllocPoint=100; poolInfo(0)=[T2,40,1636839426,54274132039292248]; poolInfo(1)=[pair0x006d,50,1636742629,108122383770429410]; poolLength=4 | Confirmed; dossier omitted pool2/3 (no value) |
| T2 totalSupply 10,001,400,606.349999583102959616; 18 decimals | 10001400606349999583102959616 raw /1e18 = 10,001,400,606.349999583102959616; decimals=18 | Confirmed |
| Pair T2/WONE 0x006d... reserves 105.011713960651436257 T2 / 98.064115410053324169 WONE | Exact match live; Reverseum LP balance 100,356,656,314,599,949,127 / 101,341,687,345,063,671,318 = 99.028% | Confirmed |
| Pair UST/T2 0x5135... reserves 1.384891535296890658 UST / 1.523674171492158375 T2 | Exact match live | Confirmed |
| UST/WONE pair cited as `0x4dab…`, 0.9742 WONE/UST | `0x4dab5e7bba2f14295b35792c0b01488af6d0c57a` has **no code** (size 0); official Reverse map UST/WONE pair is `0x61356c852632813f3d71d57559b06cdff70e538b` reserves 68,380.526603996030555866 UST / 66,693.932643983361143137 WONE = 0.97533 WONE/UST | Dossier pair address wrong; official pair ratio close to claim; not used in PoC |
| PoC output: 365,849.697985337133541459 T2 callFee; 98.035813655829633956 WONE; 1.382778291998577443 UST; gas 645,790 | Fork test at final block passes exact same outputs; gas 647,810 test / 639,944 exploit slice; `broadcast_dry_run.log` reproduces same WONE/UST gains | Confirmed |
| Value: WONE ≈ $0.1796 from WONE/1USDC pair (1USDC=$1), net ≈ **$17.84** | WONE market price at final block **$0.00064727** (DefiLlama historical `1789051303`; CoinGecko 2026-09-10 close $0.00064558). WONE/1USDC reserves imply 0.179626 1USDC per WONE, so Harmony bridged 1USDC clearance is **$0.003603** (depegged), not $1. True gross = 98.0358 WONE * $0.00064727 + 1.3446 WONE from UST swap * $0.00064727 = **$0.064326**; gas $0.0000418 => **net $0.064284** | Dossier overstated 277.5× (`economics_calc.json`); even without halt value is <$5 by ~78× |
| "The alternate first-depositor empty-pool path pool 1 first depositor can capture ~102M T2" | Same root cause; dump still bounded by pair reserves; at true price max exit from T2/WONE+UST/T2 pools ≈ $0.0644 | No additional realizable value |
| No flashloan/role/approval needed; EOA only | True pre-halt; only gas 0.064579 ONE ($0.0000418 at true price); chain now halted so broadcast impossible | Flashloan unnecessary; impossible now |
