# EX-306 — CryptoBlades — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** MEDIUM · **State checked at:** `2026-12-30T04:04:27Z` / Avalanche block **104415600** (`0x8cd49e609aaf77d7eb4ddfac85d762c9ec8756e7df6b6bb5183fe06f7cda5b56`, 2026-12-30T01:37:00Z)
**Dossier:** `extractables/conditional/EX-306-cryptoblades-phantom-staking.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
- The phantom-stake bug is real and still live on Avalanche at fresh pin **104415600**: `SkillStakingRewardsUpgradeable.unstakeToGame()` decreases `_balances[_totalSupply]` and sends SKILL to `Game` without calling `SpecialWeaponsManager.updateStakingReward()`, leaving `userStakedSkill` stale (8.4977 SKILL vs 0.18 residual) and accruing shards at 0.1 shard/SKILL/day forever. Fresh-pin fork test PASS (`evidence/fork_test.log`, 10,644,979 gas).
- **But the exploit has no cash exit.** CryptoBlades NFTMarket has only **10 weapon asks** (1–5 SKILL), **no bid/offer function**, and **0 `PurchasedListing` events in blocks 50,000,000..104,415,600** (since 2024-09-01, >2 years). Minted weapons (40 random + 1 event#10 special) have **observable realizable value $0**; external marketplace check was blocked (OpenSea API 401, `UNVERIFIED`).
- **Dossier error:** `orderSpecialWeaponWithShards` enforces `userOrderOptionForEvent[msg.sender][eventId] == 0` ("Limit 1"). After forging event#10 once, the same address can **never** order again; fresh-pin test confirms second order reverts (`second_order_success_expected_0 0`). The dossier's "repeat claim/order/forge indefinitely" is false per address.
- All-in setup cost is tiny: 8.4977 SKILL costs **1.701472 USDT.e ($1.70)** on the only real SKILL pool (Pangolin SKILL/USDT.e pair `0xF52B...7879`, 392.6656 SKILL / 76.690119 USDT.e) + gas **$1.19** = **$2.89 minimum capital** (fits $500). Yet net realizable now is **−$2.86** (residual 0.18 SKILL = $0.035 after 7 days, weapons $0).
- **Verdict NO-GO (`no_go`)**: no observable exit for weapons and only one special weapon per address after 353.04 days; cumulative net stays negative at every horizon. Flashloan is unnecessary for the $2.89 setup and atomically impossible for the 353-day/7-day-locked step.

## 1. Dossier re-derivation against live state
- **Chain / pin:** Avalanche C-Chain id 43114, fresh pin **104415600** (`0x6394170`), block hash `0x8cd49e...da5b56`, timestamp `1798594620` = 2026-12-30T01:37:00Z, baseFee `20,344,670,542` wei (20.34 gwei), gasLimit 80,000,000. All raw calls in `evidence/raw_rpc.json`, header in `evidence/block_header.json`, hashes in `evidence/code_hashes.json`.
- **Deployed code verified at pin (`evidence/code_hashes.json`):**
  - SKILL `0x483416eB3aFA601B9C6385f63CeC0C82B6aBf1fb`: 2,576 B, keccak `0x0292c4bd...8d5b0a8`
  - Staking proxy `0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5`: 2,141 B, `0xfc1ea81d...f03986`, EIP-1967 impl `0xd5Ec50b887F2d52Dc2fee54aaAFbD506378564Ff` (13,340 B, `0xb2e5bb50...f0147e`)
  - SWM proxy `0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800`: 2,141 B, impl `0x8c0199fa81e953494C25fFa857A23006Fd194684` (16,676 B, `0x656a5e8a...e60aca`)
  - Game proxy `0x46419526a59ec1d73b72620ae16da091bE8486bd`: 2,141 B, impl `0x93Afe8562C1F796f6334F8D50BE0509Db46D6AC0` (21,345 B, `0xcdcb07b3...8d0b30`)
  - Weapons proxy `0xe8f172B51186A4c8127D5eE05617dCA6aAf478fE`: 2,141 B, impl `0xcF70d1264376e5D760F59af95ee99449C2a75188` (23,622 B, `0x9fb33124...08158c`)
  - NFTMarket proxy `0x9469ED8d4b86e4442b4AA848bB94B9f9130f123E`: 2,141 B, impl `0x3d69c00b917c01885657fd55550fe64ad1aec5bc`
- **Exact bug path (Etherscan-verified source, identical to dossier saved source):** `SkillStakingRewardsUpgradeable.stake/withdraw/recoverOwnStake` call `specialWeaponsManager.updateStakingReward(msg.sender, _balances[msg.sender])`; `unstakeToGame()` (onlyGame) calls `_unstake(player, amount); stakingToken.transfer(address(__game), amount);` with **no** SWM sync. `Game.generateWeaponSeedUsingStakedSkill` → `_payContractStakedOnly` → `unstakeToGame`. `SWM.getUserShardsRewards` uses stale `userStakedSkill[user]`.
- **Live state read (`evidence/live_state.json`):**
  - Staking `paused=false`, `failsafeModeActive=false`, `minimumStakeAmount=1e15`, `minimumStakeTime=604800` (7 days), `periodFinish=0`, `totalSupply=0`, owner `0x15C899...7B8Be`, slot 217 = SWM `0x7825...C800`. SWM `GAME_ADMIN` role granted to staking = true.
  - SWM `eventCount=10`, active events `[10]`, event 10 = `"Charuzu's Bicentennial Blade"`, element 100, `endTime=3372409269` (2076-11-19T04:21:09Z), `supply=0` (unlimited), `orderedCount=2`. `vars[1..3]=200/250/300`, `vars[11]=1e17`. Fresh address shard rewards = 0.
  - SKILL totalSupply 1,000,000; token contract self-balance **982,773.5 SKILL (98.28%)**; Game 97.9781; anySKILL wrapper `0x2aD4...` 15,369.83 (supply 0, orphaned); Pangolin USDT.e pair `0xF52B...` 392.6656 SKILL.
  - Game `unit_cost_skill = 0.129964133118384719 SKILL` per weapon; one 10-weapon chosen-element cycle = **2.079426129894155504 SKILL**; 4 cycles + 0.18 residual = **8.497704519576622016 SKILL**.
- **Path reachable now?** Yes. Fork test at 104415600 (`evidence/fork_test.log`) reproduces: stake 8.4977 → 4 cycles leave 0.179999999999999940 SKILL and 40 weapons; 360d+1h rewards **305.952769806923295167 shards** vs honest residual 6.4807 (47.2×); claim 300 → order option 3 → forge yields 41st weapon; event `orderedCount` 2→3; 1 day later 6.8025 shards pending; second order reverts (Limit 1).
- **Reconciliation table (dossier vs live):**

| Claim / field | Dossier | Live at block 104415600 | Difference / finding |
|---|---|---|---|
| Pin | block 104285935 (2026-12-28) | block 104415600 (2026-12-30T01:37Z) | +129,665 blocks; state unchanged, still vulnerable |
| Event #10 | active, endTime 3372409269, unlimited, orderedCount 2 | identical | unchanged |
| vars 1/2/3/11 | 200/250/300, 1e17 | identical | unchanged |
| Staking state | unpaused, failsafe false, totalSupply 0, minStake 1e15, minStakeTime 604800 | identical | unchanged |
| `SWM` link | slot 217 = SWM | slot 217 = SWM; impl unchanged | unchanged |
| Repeatability | "repeat claim/order/forge cycle indefinitely" after phantom stake; "unlimited event#10 mint" | `orderSpecialWeaponWithShards` requires `userOrderOptionForEvent[msg.sender][eventId]==0` | **Dossier wrong**: Limit 1 per address per event; second order reverts; extra shards worthless per address |
| Acquisition / capital | says 8.4977 SKILL setup, no acquisition route checked | SKILL acquirable via Pangolin pair F52B (392.6656 SKILL/76.69 USDT.e), cost 1.701472 USDT.e = $1.70 | Added verified acquisition cost; setup fits $500 |
| Weapon exit / USD | "positive for any positive market value"; notes thin 10 listings, MEDIUM USD confidence | 10 asks only, no bids, 0 NFTMarket sales in blocks 50M..104.4M (>2 years) | **Dossier overstates**: realizable weapon value $0; no observable exit; external OpenSea UNVERIFIED (401) |
| Gas | "≈11 tx, <1 AVAX, negligible" | measured 10,644,979 gas = 0.21657 AVAX = $1.19 at pin | Quantified; still small vs exit problem |
| Flashloan | "no flash loan needed" (asserted) | no Aave/Balancer SKILL; pair flash max 392.66 but atomic repayment impossible due 7d lock/353d accrual; setup capital $2.89 dust | Verified unnecessary for setup / atomically impossible for time step |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Avalanche C-Chain:** Official Avalanche Bridge via Core UI (Ethereum EVM bridge enclave deposit `0x8EB8a3b98659Cce290402893d0123abb75E3ab28`; Avalanche side `0xEb1bB70123B2f43419d070d7fDE5618971cc2F8f`, which held 18,594.83 AVAX at pin). ETH arrives as **WETH.e** `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB` (not native AVAX). Documented fees (Avalanche Support FAQ): **$3 flat for WETH** (other tokens 0.025%, $3 min/$250 max); time ~20 minutes (96 Ethereum confirmations) + seconds on Avalanche. Exact live UI quote must be checked.
- **Gas-token acquisition:** bridge ETH→WETH.e, swap a small part to WAVAX on Pangolin and unwrap, or buy AVAX on a CEX and withdraw to C-Chain. Core cross-network swap is an alternative (~0.85% interface fee per third-party summary). Fallbacks: CEX withdrawal, Stargate/LI.FI/Relay intent bridge, Circle CCTP for USDC (0% protocol, ~15–19 min).
- **Avalanche → ETH:** swap SKILL→USDT.e on Pangolin pair `0xF52B3Df311182F43202806ee0E72aCB92d777879` (only $76.69 USDT.e; 0.3% fee + price impact), then Avalanche Bridge USDT.e→USDT/ETH (documented return fees per FAQ: WETH $20; other tokens 0.1%, $12 min/$1,000 max; confirm live quote) or CEX deposit. Failure modes: bridge pause/relay delay, USDT.e depeg (live $0.9993), shallow pool slippage, Ethereum gas.
- **Net repatriated value:** **$0**. There is no weapon exit to convert to SKILL/USDT.e; any repro of the path loses the $2.89 all-in cost (minus $0.035 residual after 7d).

## 3. Private mempool / front-running
- **Avalanche C-Chain has no canonical Flashbots Protect/MEV Blocker/Titan/Merkle private relay.** Submissions go to validators via the C-Chain mempool; mitigation is to use **your own node or a trusted private RPC** (`RPC_URL` env, never committed), preflight/dry-run first, and avoid public mempool rebroadcast. No bundle API is documented for this path; `submit.sh` uses the explicit RPC env.
- **Copycat analysis:** phantom stake is keyed by `msg.sender` in SWM, so a copycat cannot claim or redirect the attacker's accrual; they could only run the same strategy themselves, competing for the finite 392.66 SKILL in the only pair and for nonexistent weapon buyers. The initial `approve/stake` and `generate/mint` calls are not profit-bearing; the only valuable output would be a weapon sale, which requires a buyer and is not present. Worst-case MEV loss is negligible relative to the $2.89 setup; do not broadcast on public infrastructure for a NO-GO path.

## 4. Flashloan feasibility
All five hypotheses tested with live reads (`evidence/flashloan_liquidity.json`):
1. **Atomic flashloan of SKILL:** Aave V3 Avalanche Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (2,400 B code) holds **0 SKILL**; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (24,512 B) holds **0 SKILL**. Pangolin pair `0xF52B...` holds 392.6656 SKILL and supports flash swaps (0.3% fee), enough amount-wise for 8.4977 SKILL, but the path is non-atomic: 8.3177 SKILL is irrevocably sent to Game, 0.18 SKILL is locked in staking for 604,800 s, and the special weapon needs 353.04 days of accrual; no same-tx repayment value exists. **Impossible atomically** despite pair depth.
2. **Acquisition-only flashloan:** borrowing USDT.e/WAVAX to buy the 8.4977 SKILL ($1.70) still cannot be repaid from same-tx proceeds (SKILL spent into illiquid weapons; 0.18 locked 7 days; 353d special weapon). **Not viable**; also **unnecessary** because $2.89 all-in << $500.
3. **LP/receipt/PT token flashloan:** Pangolin pair LP totalSupply 164,052,361,185,032 exists, but no flash lender accepts it as a meaningful loan and redeeming LP is not a flashloan; no receipt/PT for phantom stake. **Not applicable**.
4. **Flashloan + collateralized loop:** no lending market accepts Weapons NFTs or phantom shard claims as collateral; Aave/Balancer hold 0 SKILL; no collateralized loop exists.
5. **Cross-chain / non-atomic variant:** best funding is own capital: ETH → Avalanche Bridge/USDT.e → Pangolin pair buy 8.4977 SKILL for 1.701472 USDT.e; setup fits $500 and needs no flashloan. No flashloan can bridge elapsed time.
- **Final determination:** **unnecessary for setup** (capital dust $2.89) and **impossible atomically for the time-accruing step**; `flashloan_feasible=false`, provider string in `verdict.json`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability
- **All-in minimum (documented 8.4977 SKILL path):** SKILL purchase **1.701472 USDT.e = $1.700262** (exact constant-product with 0.3% fee from pair reserves 392.665622542749210244 / 76.690119; avg exec $0.200227 vs spot $0.195306, 2.52% slippage) + gas **10,644,979 × 20,344,670,542 wei = 0.2165686 AVAX = $1.193566** + 0 (no flashloan) = **$2.893828**. Residual 0.18 SKILL is worth **$0.035130** at spot but locked 7 days by `minimumStakeTime=604800`. **Fits $500** with $497.11 to spare.
- **Loopability:** **not economically loopable.** Per address, event #10 can be ordered **once** (`canBeOrdered` checks `userOrderOptionForEvent==0`; fresh-pin test `second_order_success_expected_0 0`, revert `Limit 1`). Extra shards accrue forever but are unusable for another event#10 weapon from the same address; no other event is active. New addresses each need a fresh ~8.5 SKILL and 353-day wait, and still no exit.
- **Cumulative curve (realizable USD, 8.4977 SKILL):**
  - Day 0: cost −$2.8938; weapons 40 valued $0; residual locked → cumulative **−$2.8938**.
  - Day 7: residual 0.18 SKILL withdrawable $0.0351 → cumulative **−$2.8587**.
  - Day 353.04 (maturity): +1 event#10 4-star weapon, value $0 (no bids/sales) → cumulative **−$2.8587**; break-even requires an external buyer paying >$2.86 for all 41 weapons (zero observable buyers).
  - Day 706: same address cannot order again; extra shards worthless; cumulative stays **−$2.8587** (new address adds another −$2.86 + fresh 353d wait).
- **Scaled variant:** with $500 budget, pair has only 392.6656 SKILL; buying 300 SKILL costs **249.027243 USDT.e ($248.85)** and gives 30 shards/day → 300 shards in **10.0 days** (1 special weapon per address + ~1,440 random weapons). Gas for ~144 cycles at ~2 tx/cycle is roughly $25–$40 at pin fees, total ~$275–$290, still fits $500, but exit value remains **$0** because the market has zero sales/no bids. No capital-gated GO because no exit exists.
- **Stop condition:** do not execute; if already holding SKILL, the best recovery is withdraw residual 0.18 SKILL after 7 days (minus gas) — the rest is spent to Game for worthless weapons.

## 6. Maximum profit and siblings
- **Optimized size / max:** realizable max is **$0** because no weapon/exit liquidity exists. Even the 10 current asks total 30.39 SKILL (~$5.93 at spot) are asks, not bids, and only 10 units; attacker would hold 41 weapons with no buyers. The SKILL exit pool holds only 76.690119 USDT.e, so a bulk SKILL sale would collapse price; but the binding cap is **zero weapon buyers**, not the pool.
- **Siblings:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| CryptoBlades staking/SWM (primary) | Avalanche | Staking `0xE8f1...e4e5`, SWM `0x7825...C800` | SKILL/USDT.e pair $76.69; 10 asks; 0 sales >2y | **$0** | LIVE bug at 104415600; event #10 active; no exit; limit 1 per address | `evidence/live_state.json`, `fork_test.log`, `market_exit.json` |
| CryptoBlades BSC | BSC | SWM `0xB244c6d4059f5357Cd6558A041d2A7d622cAD555`; staking `0xd6b2D8f59Bf30cfE7009fB4fC00a7b13Ca836A2c` | BSC SKILL token is a different contract (`0x154A...1Fab`, Pancake pair ~$3.2k), no active event | $0 | `eventCount=13`, `getActiveEventsIds()=[]` at BSC block 142299969; cannot forge | `evidence/siblings_bsc_polygon.txt` |
| CryptoBlades Polygon | Polygon | SWM `0x9679517Bdfec8f130B7eC79e92a6c16472E38Cf1`; staking `0x96a5448BB59aD9Cccc3a4112c2c57a420768b499` | staking ~$4; no active event | $0 | `eventCount=10`, `getActiveEventsIds()=[]` at Polygon block 99931766 | `evidence/siblings_bsc_polygon.txt` |
| CryptoBlades Kava/Aurora/OKEx/Cronos | multi | campaign addresses JSON | dead/zero TVL; dossier reports event #10 endTimes 2023 | $0 | no live special event/exit; not individually re-queried | `addresses/cryptoblades.json` |
| Duplicate/overlap scan | all | `pocs/INDEX.csv` (416) + EX-01..EX-223 | only EX-306 references CryptoBlades | $0 | no duplicate | `pocs/INDEX.csv` line 307 |

- **Total cap:** $0 realizable; no sibling adds value because only Avalanche has an active event and its weapon market is dead.

## 7. Timing, locks and maturity
- **Best execution window / gate:** event #10 is active until `endTime=3372409269` = **2076-11-19T04:21:09Z**, supply unlimited, staking unpaused/failsafe false. No oracle/keeper/victim gate; only permissionless calls, but time accrual is required for the weapon and no exit exists.
- **Locks >24h:** residual 0.18 SKILL locked **604,800 s (7 days)** from stake until `withdraw`. Special weapon needs **300 shards / (8.4977045 × 0.1 shard/day) = 353.0365 days** → earliest maturity **2027-12-18T02:29:35Z** from T0 2026-12-30T01:37Z. Shortening: staking more increases shard rate linearly (e.g., 300 SKILL → 10 days) but requires buying 300 SKILL ($248.85) and still yields only **one** special weapon per address and $0 exit. No secondary market for shard claims or phantom stake.
- **Dated calendar (reproduction only; NO-GO):** T0 2026-12-30 preflight/fork proof → buy 8.4977 SKILL for 1.701472 USDT.e and stake/spend 4 cycles (day 0, ~10.64M gas) → **2027-01-06** residual 0.18 SKILL unlock → **2027-12-18T02:29Z** claim 300/order option 3/forge event#10 weapon → exit attempt: no buyer/bid, realizable $0. Do not execute for profit.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: staking paused/failsafe or code upgraded/fixed | M | H | Preflight code sizes/impl slots/paused/failsafe; owner EOA can pause/fix at any time | Path can disappear before 353d maturity |
| Smart contract: event #10 ended/changed or SWM vars changed by admin | L | H | Preflight endTime/vars/orderedCount; event ends 2076 | Admin can alter `vars`/end time; low near-term |
| Smart contract: `SafeRandoms` seed/manipulation or revert | L | M | Fork test proves forge path at fresh pin; check seed state before claim/forge | Could need retry/extra block |
| Market: no weapon exit / zero bids / zero sales >2 years | H | H | Verified 10 asks, no offers, 0 sales since 2024-09-01; treat realizable value $0 | Entire claimed profit is unrealizable |
| Market: SKILL price/slippage on shallow pair ($76.69 USDT.e) | M | M | Exact pair math 2.52% slippage for 8.5 SKILL; larger size explodes (~$11,246 for 390 SKILL) | Could lose setup cost if selling |
| Market: external NFT marketplace liquidity (OpenSea etc.) | Unknown (`UNVERIFIED`) | M | API returned 401 invalid key; no on-chain evidence; do not count | Speculative collector value only |
| Execution: RPC rate limits/failure, wrong chain, nonce/gas | M | L | Guarded scripts check chain/impl/code/paused; dry-run; gas cap; only $2.89 at risk | Tx revert costs gas |
| MEV/front-running/copycat strategy | L | L | No private relay on Avalanche; use trusted/own RPC; state keyed by msg.sender; no profit to steal | Copycats compete for dead market |
| Bridge: Avalanche Bridge delay/pause/fee, WETH.e/AVAX route | L | L | Official AB ~20 min/$3 WETH; fallback CEX/Stargate/CCTP; use only small amount | Bridge fee exceeds any profit |
| Regulatory/legal: gaming token/NFT tax, sanctions | L | L | Permissionless small-size interaction; no KYC in contracts; user handles reporting | Ordinary compliance/tax |
| Counterparty/admin: owner/deployer keys, token contract holds 982,773.5 SKILL | M | H | No reliance on admin/owner; token contract self-held supply not accessible; orphaned anySKILL supply 0 | Owner could change game rules or staking |
| Token behavior: SKILL standard ERC20 (no fee/rebase), anySKILL wrapper orphaned | L | L | Verified SkillToken source; pair transfer works | None material |

- **Worst-case loss:** on the documented 8.4977 SKILL path, **$2.86** net (acquisition $1.70 + gas $1.19 − residual $0.035); if a user scales to 300 SKILL, worst-case loss is **~$275–$290** (all spent into game/weapons/residual + gas) with **$0** recoverable from weapons. Do not scale. No flashloan/principal loan at risk.

## 9. Execution package
- **Files:** `broadcast/README.md` (addresses, commands, abort conditions, bridge/private-mempool/rollback), `broadcast/run.sh` (dry-run preflight + optional fork test + script simulation; `--broadcast` requires confirm), `broadcast/submit.sh` (env gate), `broadcast/script/CryptoBladesPhantomDemo.s.sol` (preflight + guarded actions approve/stake/spend/claim/forge), `broadcast/test/CryptoBladesFresh.t.sol` (fresh-pin proof + Limit 1), `broadcast/foundry.toml`, `broadcast/unsigned_txs.json`.
- **Exact commands:** see README. Dry-run: `cd execution-campaign/reports/EX-306-cryptoblades-phantom-staking/broadcast && RPC_URL=<avalanche-rpc> bash run.sh` (preflight + script simulation). Optional fork test: `AV_FORK_RPC=<archive-rpc> forge test --match-test test_fresh_pin_bug_and_limit_one -vv`. Guarded broadcast reproduction: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO ACTION=stake STAKE_WEI=8497704519576622016 RPC_URL=<rpc> PRIVATE_KEY=<env> bash submit.sh`. Env names only; no keys/URLs in files.
- **Expected output:** dry-run preflight prints `Preflight OK: chain=43114 ... paused=false failsafe=false event10_endTime=3372409269 event10_supply=0`, pair reserves, `DRY_RUN: preflight OK. VERDICT NO-GO...`, no tx sent. Fork test logs shard counts and `second_order_success_expected_0 0`, `[PASS]`.
- **Simulation/fork evidence:** `evidence/fork_test.log` (fresh pin 104415600 PASS), `evidence/broadcast_dryrun.log` (dry-run PASS).
- **Private-mempool submission:** no canonical Avalanche private relay; use trusted/own RPC `RPC_URL`; never submit via public mempool. `submit.sh` performs preflight and requires explicit confirm.
- **Rollback/exit:** residual 0.18 SKILL can be withdrawn via `withdraw(balance)` after 7-day `minimumStakeTime`; 8.3177 SKILL spent on mint cycles is unrecoverable from Game; weapons can be listed on NFTMarket but expect no buyer. Worst-case loss $2.86.

## 10. Verdict and reasoning
- **NO-GO (`no_go`)**. Decisive verified blockers:
  1. **No cash exit for minted weapons:** CryptoBlades NFTMarket has 10 asks, no bid/offer function, and 0 sales in the last 54,415,600 blocks (since 2024-09-01); realizable value of 40 random + 1 event#10 special weapon is **$0**. External marketplaces unverified (API 401). Therefore expected profit now = **$0** and every cumulative horizon is negative (−$2.86).
  2. **Per-address limit destroys the alleged repeatable stream:** `orderSpecialWeaponWithShards` requires `userOrderOptionForEvent==0`; fresh-pin test confirms second order reverts `Limit 1`. Each address gets at most one event#10 weapon after 353.04 days; extra shards are worthless.
  3. **Timing/maturity vs capital:** even if weapons had a buyer, the 8.5 SKILL path takes 353.04 days to one weapon (residual locked 7 days) and no flashloan can shorten time; at best a scaled 300 SKILL path reaches 10 days but still one weapon per address and no exit.
- **What would change the verdict:** an observable bidder/market with real ETH/USDT volume paying enough for weapons (e.g., ≥$0.07 per random weapon or ≥$2.86 for the bundle) or a protocol/game sink that pays SKILL/ETH for weapons, making the 353-day accrual profitable; or a newly activated event on a chain with a live weapon marketplace. As of pin 104415600, none exists.
- **Residual caveats:** OpenSea/external marketplace liquidity `UNVERIFIED`; other dead chains (Kava/Aurora/OKEx/Cronos) not live-queried individually; Avalanche Bridge fees/time are documented FAQ values, not live UI quotes; BSC/Polygon re-queried live show no active events.

## 11. Evidence index
- `evidence/block_header.json` — Avalanche block 104415600 header (hash `0x8cd49e...`, timestamp 1798594620, baseFee 20344670542).
- `evidence/raw_rpc.json` — 48 raw JSON-RPC calls at pinned block (eth_getBlockByNumber, eth_getCode, eth_call, eth_getStorageAt).
- `evidence/code_hashes.json` — sizes + keccak of all verified contracts.
- `evidence/live_state.json` — full decoded staking/SWM/SKILL/Game/NFTMarket state.
- `evidence/dex_liquidity.json` — Pangolin pairs, reserves, exact acquisition constant-product math and cost.
- `evidence/market_exit.json` — 10 asks, no bids, zero `PurchasedListing` events 50M..104.4M, realizable $0.
- `evidence/flashloan_liquidity.json` — Aave/Balancer 0 SKILL, pair flash-swap math, 5 hypotheses, final determination.
- `evidence/calculations.json` — all-in cost $2.8938, cumulative curve, scaled 300-SKILL variant, sensitivity.
- `evidence/bridge_quotes.json` — ETH↔Avalanche routes/fees/times/fallbacks and gas-token acquisition.
- `evidence/siblings.json`, `evidence/siblings_bsc_polygon.txt` — sibling scan and BSC/Polygon live event queries.
- `evidence/fork_test.log` — fresh-pin fork test at block 104415600 (`[PASS]`, gas 10,644,979, Limit-1 revert).
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` preflight + script simulation PASS.
- `evidence/market_sales_query.json` — raw query showing 0 `PurchasedListing` events in blocks 50,000,000..104,415,600.
- `evidence/prices.json` — DefiLlama price snapshot used for all USD conversions.
- `evidence/UNVERIFIED.md` — OpenSea 401, dead chains not individually re-queried, bridge quote caveat, fork-cheat funding note.
