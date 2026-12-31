# EX-233 dossier vs fresh live state (2026-12-30)

Dossier pin: Robinhood block 147932523 (hash 0x50f2fb63…0924, ts 1798410720, baseFee 20,000,000 wei); Elysium block 32,508,086.
Fresh pin: Robinhood block **149466882** (hash 0x114140680824f57a81ed40027b5e1c09518f91cfd3cb038a9204776536b38240, ts 1798594769 = 2026-12-30T01:39:29Z, baseFee 20,124,000 wei, gasPrice 20,132,000 wei); Elysium block **33353041** (hash 0x3fda2358…d82, codehash 0x5b0064a5…0c0d, native 0).

Dossier said X at block B; live is Y at block C; difference:
| Item | Dossier | Fresh live | Reconciliation |
|---|---|---|---|
| Router codehash/size | 0xd72b21b3…14a0, 10,601 B | identical at 149466882 | No upgrade/fix |
| owner / feeRecipient / pendingOwner / ponsFactory | 0xd2DD…, 0xd21B…, 0, 0x7eD5… | identical | No admin change |
| MAX_FEE_BPS / TARGET_DELAY / MAX_LEGS | 100 / 86400 / 16 | 100 / 86400 / 16 | Same |
| targets(V2 router 0x89e5…) / targets(MancerAdapter 0x1175…) | true / false | true / false (plus Kyber true) | Same allowlist |
| Router native balance | 0 ETH | 0 ETH | Same |
| 53 ERC-20 balances | all 53 non-zero, nominal $0.517839 | all 53 non-zero, **0 changed** vs dossier pin, same raw amounts | Still vulnerable |
| Sweep reachability | 7/7 CI tests + 1000 fuzz PASS | Fresh `eth_call` swap(amountIn=0) succeeds **53/53**; fresh fork latest-state 3/3 PASS (codehash/sweep/swapMany/Multi/latent ETH) | Still reachable. Exact-block fork for 149466882 failed because RPC does not serve historical state; latest-state fork + exact-block eth_call used |
| Auxiliary contracts (Partner/Multi/MultiBuy/Schedules/4 CandyRouter) | 0 native, 0 tokens | 0 native and 0 tokens across all 53 tokens for all 8 contracts (fresh batch eth_call) | Same |
| Token exit marks | top token 0xA1e87… 11e18 = $0.079716 (API price $0.0072469, liquidity $5.39M in evidence); all 53 nominal $0.517839 | API price still $0.0072469 but liquidityUsd now $1.2158; live sell quote 11e18 → 0.000002369861855338 ETH = $0.00366 (KYBER); all 53 live exit quotes sum **$0.177206** (36/53 quoted; 17 no route HTTP 400) | Dossier overstated realizable value by ~2.9× overall and ~22× on top token; no-liquidity tokens marked at API price are not cash |
| Gas/economics | top token gas 197,221 = $0.006228; top-8 multi gas 1,309,052 = $0.041340; top-8 nominal $0.267997 net $0.226657 | Fresh gasPrice 20,132,000 wei, ETH $1544.89: single $0.006134, top8 multi $0.040714; top-8 live exit sum $0.097263 → net $0.05655; optimal 16 tokens in 2 Multi batches: gross $0.146044, gas $0.081428, **net $0.064616**; all 53 gross $0.177206, gas $0.284996 → net **-$0.107791** | Dossier ignored exit-liquidity discount and claimed nominal net; corrected max local net $0.0646, still <<$5 |
| Elysium router | 0 HYPE / 0 tokens at 32,508,086 | codehash identical, native 0 at 33,353,041; token inventory not re-enumerated (UNVERIFIED; dossier evidence said 0) | No value observed |
| Verdict | EXTRACTABLE HIGH | Bug live/fork-proven; realizable gross $0.177 < $5; all-in after bridge negative | **NO-GO** |
