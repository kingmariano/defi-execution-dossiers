# EX-106 — OnyxDAO prelaunch OnyxVault2 harvest call fee — Arbitrum One (chain id 42161)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:35:00Z / block **536389525** (`0x7a50faec87e20a8657be3f3195c32d4548868aa414007afd368f8e14515408ad`)
**Dossier:** `extractables/executable_now/EX-106-onyxdao-prelaunch-harvest-callfee.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live on the exact deployed prelaunch OnyxDAO family on Arbitrum: `OnyxVault2.harvest()` is permissionless (`notContract`), triggers `MasterChef2.updatePool(0)` which hits the cap branch and mints the **entire remaining 1,746,860.982683982684 ONYX2 cap** to pool 0 stakers; it then pays a 0.25% `callFee` to `msg.sender`.
- Fresh pin block **536389525** (2026-12-24T20:35:00Z): ONYX2 totalSupply **8,253,139.017316017316017254** (unchanged), cap **10,000,000**, `onyxPerSecond=1e18`, pool0 `lastRewardTime=1679161395`, vault not paused, codehashes of ONYX2/MC2/VAULT2 identical to dossier. A fresh fork test reproduces **callFee = 4,258.227912267569307960 ONYX2** and **WETH out = 16,788,986,057,969 wei = $0.025824** at ETH $1538.18.
- All-in target-chain economics at fresh pin: 3 tx gas **439,668** × fresh gas price **20,010,000 wei** = $0.013526 L2 + ~$0.000019 L1 poster (dossier observed 12,388,428,618 wei) = **net on Arbitrum $0.012279** (second harvest pays 0; one-shot).
- **NO-GO blockers:** profit **$0.01228 < $5**; funding from Ethereum via Relay costs ~$0.0376 (all-in from ETH treasury **−$0.025**); exit/repatriation is uneconomic — Relay arbitrum→ethereum accepts minimum 0.00002 ETH and pays only 0.000000495 ETH (97.5% fee, $0.030) while our 0.000016789 ETH is below the accepted minimum; canonical 7-day withdrawal gas exceeds value ⇒ **realizable value to ETH treasury $0**.
- Flashloan **unnecessary**: zero principal required; only gas ETH, which cannot be flashloaned. Aave V3 Arbitrum WETH liquidity 14,859.555688 WETH confirms lending exists but adds only cost (5 bps) with no leverage benefit.

## 1. Dossier re-derivation against live state

- **Chain / addresses / code (fresh pin 536389525, raw in `evidence/pinned_state.json`):**
  - ONYX2 `0x8605B705159646d86c003e8Ebb171ef91b9b0B9B`: 6,550 B, keccak `0x2fab921f2c6fb24af335f9fbf729400eccda249e43e0f901c2c6ddb836198988` — matches dossier (`0x2fab921f…198988`).
  - MasterChef2 `0xD5630D19A5c44C6A40EcC8f0F5896cCa78bf0318`: 8,688 B, keccak `0x57b7ea7df27e4702432680e256cf5bbcf31805b41d4af85f1f85589131971a6d` — matches.
  - OnyxVault2 `0xAdF5863c964e78cebe93c201179923Bc957317dd`: 8,148 B, keccak `0x5cdbdcf1ed5d68fa1dfb1d1ee41f817edfc85a65a4e0fe1f33687ee3d149aa37` — matches.
  - ApeSwap pair `0x4d3fa63b65A3d2C38Ac1606718E55F7819ea0E2A`: 11,254 B, keccak `0xd5556525…95b15bf`; `token0=WETH 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`, `token1=ONYX2`.
- **Exact bug path in deployed code** (verified source in `research/.../wave_18/work/onyxdao/recon/{masterchef2_MasterChefOnyx.sol, onyxvault2_OnyxVault.sol}`):
  - `MasterChefOnyx.updatePool(0)`: elapsed multiplier × `onyxPerSecond` × `allocPoint/totalAllocPoint` exceeds remaining cap; `if (onyx.totalSupply() + totalOnyx > onyx.cap()) totalOnyx = onyx.cap() - onyx.totalSupply();` does **not** scale to allocPoint; mints `forDevs=10%` to `devaddr` and `onyxReward=90%` to MC, credits pool0 `accOnyxPerShare`, updates `lastRewardTime`, and in cap branch with remaining > 0 leaves `onyxPerSecond` at 1e18 until next update (when `totalOnyx==0` triggers `_updateEmissionRate(0)`).
  - `OnyxVault.harvest()` `notContract whenNotPaused`: calls `masterchef.deposit(0,0)` (credits/sends pending ONYX2 to vault), `bal=available()` (vault ONYX2 balance), transfers 2% `performanceFee` to treasury, 0.25% `callFee` to caller, then `_earn()` restakes remaining ONYX2.
- **Live state reads (raw JSON-RPC responses in `evidence/pinned_state.json`):**
  - `ONYX2.totalSupply() = 8253139017316017316017254`; `cap() = 10000000000000000000000000`; `owner() = MC2`.
  - `MC2.onyxPerSecond() = 1000000000000000000`; `owner() = 0xd8a8ca8883af165fc66ec75774a0b1c59326b0ad`; `devaddr() = same`; `devFee() = 100`; `totalAllocPoint() = 1500`; `poolLength() = 4`; pool0 `(stakeToken=ONYX2, rewarder=0, allocPoint=1000, totalStaked=167261900378990846930079, lastRewardTime=1679161395, accOnyxPerShare=46198243904468, depositFeeBP=0)`.
  - `VAULT2.available() = 0`, `balanceOf() = 153586108842432553952239` (153,586.108842432553952239 ONYX2), `totalShares() = 1165217485505192610368`, `getPricePerFullShare() = 131808963350600287024` (131.808963 ONYX2/share), `paused() = false`, `callFee() = 25`, `performanceFee() = 200`, `pid() = 0`, `admin=treasury=0xd8a8...`.
  - ApeSwap pair reserves: WETH `29494634217111` wei, ONYX2 `3212894144503521505958` wei; last update 1797541244 (reserves unchanged since dossier).
  - Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`: `FLASHLOAN_PREMIUM_TOTAL()=5`; `getReserveData(WETH)` returns aToken `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8`; WETH balance of aWETH = `14859555687575554951325` wei = 14,859.555687575554951325 WETH.
- **Bug still present / path reachable?** Yes. Independent fresh fork run `evidence/fork_harvest_pin_536389525.log` (test `test_early_family_harvestDustAndL2Gas`) passes: callFee 4,258.227912267569307960 ONYX2, WETH out 16,788,986,057,969 wei, 3 tx gas 439,668. `evidence/fork_second_harvest_negative.log` proves second `harvest()` pays 0 and supply reaches cap 10,000,000 ONYX2; developer/treasury receives 208,751.921566538822861956 ONYX2 (10% dev mint 174,686.098268398268398275 + 2% vault performance fee 34,065.823298140555703? sum 208,751.921566538822861956). `evidence/fork_siblings_negative.log` shows prelaunch staking pools (6) ended with no fresh extraction/reward change/admin open; `test_upstreamInvariantsAtPin` failed only on a stale hardcoded mainnet MC balance (live mainnet family: ONYX totalSupply=cap 1,570,000, MC `onyxPerSecond=0`, pending VAULT=0 — still no extraction; live MC ONYX balance 55,844,111.380867023981605 vs test hardcoded 55,844,117.514439052579956, a ~6.13 ONYX change from unrelated mainnet staker activity since older pin).
- **Operational nuance discovered:** the common Hardhat default test EOA `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266` has 23-byte EIP-7702 delegation code (`0xef0100…`) on Arbitrum and therefore `notContract` reverts for it; a clean no-code EOA is required. Dry-run script tested with a generated clean address succeeds.

### Difference table (dossier vs live)

| Item | Dossier claim (pin 535958500) | Live observation (pin 536389525) | Difference / assessment |
|---|---:|---:|---|
| Pin block / time | 535,958,500 | **536,389,525** / 2026-12-24T20:35:00Z | +431,025 blocks |
| ONYX2 totalSupply / cap | 8,253,139.017316018 / 10,000,000 | 8,253,139.017316017316017254 / 10,000,000 | unchanged |
| MC2 pool0 lastRewardTime / acc | 1679161395 / 46198243904468 | 1679161395 / 46198243904468 | unchanged |
| VAULT2 callFee / pending path | 4,258.227912267569307960 ONYX2 | fresh fork 4,258.227912267569307960 ONYX2 | unchanged |
| Pair WETH reserve | 29,494,634,217,111 wei | 29,494,634,217,111 wei | unchanged |
| Pair ONYX2 reserve | 3,212.8941445035216 (rounded) | 3212894144503521505958 wei = 3,212.894144503521505958 | difference 94,042 wei = 9.4e-14 ONYX2 (dossier rounding) |
| Pair WETH out | 16,788,986,057,969 wei | 16,788,986,057,969 wei | unchanged |
| ETH price | $1522.17 | $1538.177 (DefiLlama 1798144576); CoinGecko $1537.86 | +1.05% |
| Gross WETH USD | $0.02556 | **$0.025824** | +$0.000269 |
| L2 gas price / cost | 20,102,000 wei / $0.01345 | 20,010,000 wei / **$0.013526** | fresh gas price slightly lower, USD higher |
| Net before L1 / after L1 | $0.01210 / ~$0.012 | **$0.012298 / $0.012279** (L1 12,388,428,618 wei = $0.00001906) | consistent; +$0.00018 |
| Funding/exit | not quantified in dossier ("no bridge assumed") | Relay ETH→Arb 0.0005 costs $0.0376; Relay Arb→Eth min 0.00002 pays 0.000000495 ETH (97.5% fee); our WETH 0.000016789 below min | dossier omitted bridge/exit cost; realizable to ETH treasury **$0** |
| Mainnet OnyxDAO family | at cap, emissions 0, pending 0 | ONYX supply=cap 1,570,000; `onyxPerSecond=0`; `pendingTokens(0,VAULT)=0` | confirms no sibling extraction |
| Attacker EOA requirement | dossier says EOA/no capital | `notContract` requires code-free EOA (7702-delegated addresses revert) | new operational note |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum gas funding (primary: Relay live quote 2026-12-24, raw in `evidence/bridge_routes.json`):** Ethereum chain 1 → Arbitrum chain 42161, asset native ETH, deposit to Relay depository `0x4cd00e387622c35bddb9b4c962c136462338bc31`; quote 0.0005 ETH → **0.000486171585322608 ETH** (relayer fee 0.000013828414677392 ETH = $0.02126; L1 deposit gas 32,433 gas ≈ 0.000010614819 ETH = $0.01632); total cost ≈ **$0.0376 (2.77%)**; 0.00002 ETH quote accepted but costs 67.71% ($0.0209) and outputs 0.000006457 ETH. `timeEstimate=4.5` for tiny quote, 1 for 0.0005. Minimum accepted in tests 0.00002 ETH; 0.00001/0.000005 rejected (HTTP 400). Failure modes: relay downtime/liquidity, solver delay, quote slippage, Ethereum gas spike, KYC not required for Relay intent but destination recipient blacklist risk unknown (`UNVERIFIED`).
- **Gas-token acquisition:** native ETH arrives directly on Arbitrum; no swap needed. If using canonical bridge fallback (Arbitrum L1 Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`), deposit takes minutes plus L1 gas > Relay.
- **Arbitrum → Ethereum (return/repatriation):** asset WETH held by attacker; must unwrap to ETH then bridge. Relay live quote at minimum accepted **0.00002 ETH** outputs only **0.000000495162823065 ETH** with fee 0.000019504837 ETH = **$0.029982 (97.52%)**; at 0.00001 and 0.000005 Relay returns HTTP 400. Our WETH proceeds 0.000016788986 ETH are **below the 0.00002 accepted minimum**; even adding 0.000003212 ETH to reach min returns $0.00076. Canonical Arbitrum rollup withdrawal goes through a ~7-day challenge period and costs more gas than value; CEX withdrawals have minimums/fees > value; selling to USDC on Arbitrum still leaves <$0.03 stranded and cannot bridge economically. **Net repatriated value to ETH treasury: $0 (realizable USD ~$0.026 only if kept/sold on Arbitrum).** Fallback routes: hold WETH/ETH on Arbitrum; accumulate not possible (one-shot); canonical bridge only if future value > fixed gas (does not apply).
- **All-in economics from ETH treasury:** funding outlay $0.78542 (0.0005 ETH + L1 gas) buys 0.0004862 ETH on Arbitrum; extraction gas $0.01353 is paid from that; extraction gross $0.0258; exit negative ⇒ **net ≈ −$0.0253 before exit** (all-in −$0.785 + retained ETH/WETH on Arbitrum ≈ $0.760, stranded). Even ignoring funding/exit, target-chain net $0.01228 < $5.

## 3. Private mempool / front-running

- **EVM ordering:** Arbitrum One has a centralized sequencer; there is no public Ethereum-style mempool. Submit via direct sequencer RPC `https://arb1.sequencer.arbitrum.io/rpc` or a private builder (bloXroute Protect / Merkle) for `--broadcast` (`PRIVATE_RPC_URL`); public RPC only for preflight/simulation. Raw tx JSON also provided in `broadcast/unsigned_txs.json`.
- **Copycat / front-run analysis:** `harvest()` is permissionless and one-shot; a searcher/bot watching the sequencer feed or preconfirmed feed can replicate it before/right after inclusion. Whoever calls first captures the 4,258 ONYX2 callFee (~$0.0258) and advances totalSupply to cap, making all later harvests pay 0. Because the transaction is not atomic with secret state, there is no way to prevent a copycat except private submission/short window. Worst-case loss if copycat wins after funding: gas $0.0135 + optional bridge fee $0.0376; value at risk max $0.0258. No sandwich/profit from price impact because pair swap is tiny vs reserves ($0.026 vs pool ~$0.045 WETH? pair WETH reserve 0.00002949 WETH ≈ $0.0454; wait output $0.0258 is 57% of WETH reserve!). Important: the sale itself moves the pair price substantially because pair is tiny (only 0.00002949 WETH ≈ $0.0454 total); computed WETH out $0.0258 is ~57% of WETH reserve, leaving pair with 12,705,648,159,142 wei = 0.000012706 WETH; quote math exact for 4,258 ONYX2 in; no further large sale possible. Any front-run sell/copycat would dilute output; max WETH out cannot exceed pair reserve.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee | Result / proof |
|---|---|---|
| Atomic flashloan of required asset | Required principal = **0 ONYX2/ETH**; only gas ~0.0000088 ETH. Aave V3 Arbitrum Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` WETH reserve aToken `0xe50f…8c8` holds **14,859.555687575554951325 WETH** at pin; `FLASHLOAN_PREMIUM_TOTAL()=5` (0.05%). Flashloaning 0.0000088 ETH would repay 0.0000088044 ETH (fee ~0.00000000044 ETH = $0.00000068) and cannot pay gas from loaned funds. | **Unnecessary** — no principal; adds fee + contract complexity; exact cost if used fee 5 bps of 0.0135 = $0.00000068. |
| Acquisition-only flashloan | No token acquisition: harvest mints ONYX2 directly to EOA; sale is of minted token. ONYX2 not listed as Aave reserve; pair holds only 3,212.894144 ONYX2. Borrowing ONYX2/selling would require buying back; Uniswap V2 pair flash-swap available up to pair balance but useless. | **Not applicable / unnecessary** — no upfront token needed; borrowing ONYX2 only adds repayment/price risk. |
| LP / receipt / PT token flashloan | No LP/receipt token involved. OnyxVault2 shares are internal `userInfo` accounting, not transferable ERC20; no PT token. | **Not applicable** — vault share token does not exist; no receipt market. |
| Flashloan + collateralized loop | No collateral/loop: cap one-shot; second harvest pays 0 proven (`fork_second_harvest_negative.log`); no ONYX2 lending market on Arbitrum. | **Impossible/irrelevant** — cap limits to one harvest, no repeat leverage. |
| Cross-chain / non-atomic substitute | Exploit is single-chain atomic; only cross-chain need is funding/exit (Relay), negative as shown. Non-atomic alternative is simply holding Arbitrum ETH for gas; no flashloan across chains can repay. | **Not needed** — atomic 3-tx path already has zero principal; cross-chain funding $0.0376 > profit. |
| **Final determination** | — | **Unnecessary (capital is dust):** required principal 0; gas $0.013526; Aave liquidity 14,859.56 WETH verified but no leverage. `flashloan_feasible=false` (not needed), `flashloan_provider="none - flashloan unnecessary; zero principal, gas-only"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **All-in minimum capital from Ethereum treasury:** Relay funding deposit 0.0005 ETH = $0.76909 (ETH $1538.18) + Ethereum L1 deposit gas 0.0000106148 ETH = $0.01633 → **$0.78542** outlay; Arbitrum extraction gas $0.01353 is paid from the 0.000486 ETH received on Arbitrum; lower bound if already holding Arbitrum ETH is **$0.01353** (3 tx gas). Both fit the **$500** budget (well under); exact shortfall none. But net is negative after funding/exit.
- **Sizing at $500:** no size scale-up possible; extraction is fixed 4,258 ONYX2 one-shot, pair WETH reserve only 0.00002949 WETH ($0.045) so max WETH out capped by constant-product at 16,788,986,057,969 wei ($0.02582). Cannot buy more cap tokens; no loop.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). After first harvest totalSupply == cap 10,000,000, `onyxPerSecond` becomes 0 on next update; second harvest callFee 0. Binding constraints: microscopic pair liquidity ($0.045 WETH reserve), one-shot cap, profit <$5, exit bridge minimum/fee. Stop condition reached immediately after one call.

## 6. Maximum profit and siblings

- **Optimized max profit:** WETH out formula `rWeth*amt*997/(rOnyx*1000+amt*997)` with fresh reserves `rWeth=29,494,634,217,111`, `rOnyx=3,212,894,144,503,521,505,958`, `amt=4,258,227,912,267,569,307,960` → max **16,788,986,057,969 wei WETH = 0.000016788986 WETH = $0.025824** gross. Net on Arbitrum after gas/L1 **$0.012279**; realizable to ETH treasury **$0** (bridge min 0.00002 > 0.000016789 and fee 97.5%). No parameter can increase size (callFee fixed 0.25% of `available()`; pair reserve caps output; selling more ONYX2 would require owning staked pool0 share ~153,586 ONYX2 not acquirable/extractable unprivileged).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Prelaunch OnyxVault2 (target) | Arbitrum One | `0xAdF5863c964e78cebe93c201179923Bc957317dd` / MC2 `0xD563…0318` | ONYX2 remaining cap 1,746,860.98; pair WETH 0.00002949 ($0.045) | **$0.02582 gross / $0.01228 net** | live, one-shot, NO-GO | `pinned_state.json`, `fork_harvest_pin_536389525.log` |
| Prelaunch factory2 other staking pools (6) | Arbitrum One | `0xe6e92D…eb67`, `0xC9a8…B611`, `0x748F…BA37`, `0x9914…F79`, `0x6415…67A2`, `0xCdd8…A8b8` | reward dust balances only (e.g., older recon pool1 WETH 0.000438, pool2 USDC 8.18, pool3 WETH 0.001, pool4 USDC 2.06); bonusEnded 2023 | $0 unprivileged | no fresh pending; admin functions revert; reward balances unchanged | `fork_siblings_negative.log` (`testFuzz_earlyFamilyStakingPoolsNoFreshExtraction` 20 runs) |
| Mainnet OnyxDAO family (ONYX/MC/Vault/38 pools) | Arbitrum One | ONYX `0xB7cD…8854`, MC `0xF9C8…45CcE`, Vault `0x94D2…8B2` | ONYX supply=cap 1,570,000; `onyxPerSecond=0`; pending VAULT=0 | $0 | at cap/ended; no extraction | `pinned_state.json` |
| Other OnyxDAO deployments / chains | — | recon deployer EOA `0xd8a8ca…` factory2 deployment logs; DefiLlama mainnet family | only Arbitrum prelaunch + mainnet family found in recon; no other chain deployment in deployer txlist/recon | n/a | no cross-chain sibling found in recon scope; **UNVERIFIED** beyond recon/Arbitrum (no exhaustive multi-chain factory scan) | `research/.../onyxdao/recon/{deployer_d8a8_txlist.json,factory2_deploy_logs.json}` |
| Duplicate EX dossiers/reports | — | `pocs/INDEX.csv`, `execution-campaign/reports/` | grep onyx/OnyxDAO addresses finds only EX-106 | none | no duplicate/overlap found | `evidence` grep |

- **What caps total:** one-shot cap and tiny ApeSwap pair WETH reserve ($0.045); cannot scale, cannot loop; copycat can race.

## 7. Timing, locks and maturity

- **Gate:** no time gate — condition `ONYX2.totalSupply() < cap()` and pool0 stale reward index hold at the fresh pin. Permissionlessly triggerable now by any clean EOA. Best window is immediate; risk is someone else harvesting first (one-shot), or owner/admin pausing? Admin cannot pause (owner of vault is deployer EOA; admin also dev; paused false).
- **Locks/maturity:** none; `maturity_days=0`, `maturity_date=""`; no funds locked (gas only). Execution calendar: T0 preflight + ensure clean EOA Arbitrum ETH ≥0.000009 ETH (~$0.014 if already there; bridge 0.0005 ETH via Relay ~seconds, cost $0.0376) → T0+seconds 3 txs harvest/transfer/swap → exit impossible economically (hold WETH on Arbitrum; revisit only if pair/liquidity or bridge minimums change).
- **Timing/race:** pair reserve unchanged since dossier; no other harvester before fresh pin (supply still below cap). No expiry; but copycat/keeper race instantaneous. Stop condition: totalSupply==cap.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: path reverts / paused / already harvested | L | H | Fresh preflight reads paused=false, supply<cap; fork test passes; script aborts on mismatch | LOW residual; if already harvested tx reverts/no gain |
| Smart contract: vault `notContract` blocks caller (EIP-7702 delegated EOA) | M | H | Use clean no-code EOA; preflight should check code size 0 | MEDIUM (`eth_call` dry-run with delegated test key reverted; clean address works) |
| Market: pair liquidity drained/reserve low; our 4,258 ONYX2 sale is ~57% of WETH reserve | M | H | Compute output live preflight; max WETH out $0.0258 already tiny; price impact included in formula | If reserve drained or WETH out <= gas, abort; profit <$5 anyway |
| Execution: gas spike / tx fails after harvest | L | M | `--slow`/private RPC; preflight gas; max loss ~$0.0135 | LOW |
| MEV/front-running: copycat harvest steals 4,258 ONYX2 callFee | H | M | Private/sequencer RPC, no public mempool; small value cap | HIGH likelihood in public mempool; max loss gas $0.0135 + bridge fee if funded |
| Bridge/funding: Relay downtime, quote slippage, Ethereum gas | M | M | Use canonical Arbitrum bridge fallback or already hold Arbitrum ETH; verify quote immediately before send | Funding/exit uneconomic regardless ($0 realizable) |
| Regulatory/legal: none specific (permissionless DeFi harvest); sanctions/KYC only if CEX used | L | L | No CEX required; use non-custodial bridge/wallet | LOW |
| Counterparty/admin: dev EOA owns MC2/vault admin & treasury; they can mint? Cap already binding, can pause vault/admin; they cannot remove harvested fee after tx | L | L | Execute immediately; only $0.0258 at stake | LOW |
| Token behavior: ONYX2 standard ERC20 with cap; transfer to pair works; no fee-on-transfer | L | L | Fork test confirms transfer/swap; verify preflight pair token order | LOW |
| Exit/repatriation: Relay minimum 0.00002 ETH > proceeds, 97.5% fee; canonical 7-day gas > value | H | H | No fix at current size; keep WETH on Arbitrum or accumulate (not possible, one-shot) | **Decisive blocker**: realizable to ETH treasury $0 |

- **Worst-case loss:** if starting from Ethereum treasury: Relay funding outlay **$0.7854** (0.0005 ETH + L1 gas), receive ~$0.7479 ETH on Arbitrum; extraction gas $0.01353; if copycat steals harvest or pair drained, recover ~$0.734 ETH on Arbitrum (unrepatriable) ⇒ economic loss = fees/gas + stranded ≈ $0.051; if already funded on Arbitrum, max loss = 3 tx gas **$0.01353**. No borrowed principal/loan liquidation risk. Upside max net $0.01228 (not worth bridge fee; <$5).

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, env names, addresses, explorer links, abort conditions, private route, rollback), `broadcast/run.sh` (guarded dry-run/broadcast + preflight reads: chain 42161, vault not paused, ONYX2 supply<cap, pair WETH>0), `broadcast/submit.sh` (requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL`, `PRIVATE_RPC_URL`), `broadcast/script/Execute.s.sol` (Foundry script with `vm.startBroadcast()`, env-only keys; dry-run local prank simulation for `notContract`), `broadcast/unsigned_txs.json` (3 unsigned tx templates, no key/signature), vendored `broadcast/lib/forge-std/` (not listed).
- **Exact commands:** see `broadcast/README.md`; dry-run: `DRY_RUN=1 CONFIRM_BROADCAST= RPC_URL=https://arb1.arbitrum.io/rpc PRIVATE_KEY="${PRIVATE_KEY}" ./run.sh --dry-run` (tested successfully with clean generated EOA: logs callFee 4258227912267569307960 / WETH out 16788986057969); live: `CONFIRM_BROADCAST=YES RPC_URL=... PRIVATE_RPC_URL=https://arb1.sequencer.arbitrum.io/rpc PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh`.
- **Preflight/abort:** paused true, supply≥cap, pair WETH=0, chain id wrong, zero callFee/output, missing env confirmation all abort. **Private-mempool route:** direct Arbitrum sequencer / bloXroute Protect via `PRIVATE_RPC_URL`; never submit to public feed if copycat concern.
- **Simulation/fork evidence:** `evidence/fork_harvest_pin_536389525.log`, `evidence/fork_second_harvest_negative.log`, `evidence/fork_siblings_negative.log`.
- **Rollback/exit plan:** no contracts/approvals; if harvest succeeds but transfer/swap fails, ONYX2 call fee stays in EOA (sellable ~$0.0257 WETH); if harvest fails/copycat wins, no funds locked, loss gas only; stop and do not attempt exit bridge for dust.

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** Single decisive facts: (1) expected target-chain net **$0.012279** and gross **$0.025824**, far below **$5** GO threshold; (2) **exit/repatriation uneconomic** — our WETH proceeds 0.000016789 ETH are below Relay's 0.00002 ETH accepted minimum; Relay min quote pays only $0.00076 after $0.02998 fee (97.52%), canonical 7-day withdrawal gas exceeds value; (3) funding from Ethereum costs $0.0376 > extraction, and all-in net from ETH treasury is negative (−$0.025 before exit; $0.785 outlay leaves ~$0.760 stranded on Arbitrum); (4) one-shot cap, second harvest pays 0, max pair WETH reserve only $0.045. No min-capital gate ($0.7854 full outlay or $0.0135 on Arbitrum fits $500), no loop, no maturity.
- **What would flip verdict:** ONYX2/WETH pair WETH reserve grows enough that a 4,258 ONYX2 sale yields ≥$5 net after all gas/exit/funding (needs ~200× current WETH reserve and economic exit route), or another recipient/pool pays ≥$5 for harvested ONYX2/other cap-mint path becomes accessible (none exists now), plus bridge minimum/fee falls enough for repatriation. Otherwise remain NO-GO dust; do not broadcast.
- **Residual caveats for parent:** (a) L1 poster fee not re-observed on a fresh Arbitrum tx this session — used dossier's same-block observed 12,388,428,618 wei ($0.000019); even 100× larger would not flip <$5. (b) Other-chain sibling search beyond Arbitrum/DefiLlama/recon is **UNVERIFIED**; no evidence of other OnyxDAO deployments in recon. (c) ApeSwap pair is tiny and stale since block ~1797541244; reserves could be traded by someone else at any time; re-check before any execution.

## 11. Evidence index

- `evidence/pinned_state.json` — fresh raw JSON-RPC responses at block **536389525** (hash `0x7a50faec…15408ad`, ts 2026-12-24T20:35:00Z), block header, chain id, gas price, 38 eth_call responses, code hashes/sizes for ONYX2/MC2/VAULT2/PAIR/WETH/AAVE/aWETH.
- `evidence/calculations.json` — exact arithmetic: remaining cap, callFee 4,258.227912267569307960 ONYX2, WETH out 16,788,986,057,969 wei, gas $0.013526, L1 $0.000019, net $0.012278957, funding/exit quotes, flashloan facts.
- `evidence/fork_harvest_pin_536389525.log` — fresh fork test output (PASS, exact callFee/WETH/gas/net).
- `evidence/fork_second_harvest_negative.log` — second harvest pays 0, supply reaches cap; dev/treasury gain 208,751.921566538822861956 ONYX2.
- `evidence/fork_siblings_negative.log` — prelaunch other staking pools inactive/no extraction (fuzz 20 runs); note stale mainnet MC balance assertion failure explanation in §1.
- `evidence/bridge_routes.json` — Relay live quotes ETH→Arbitrum 0.0005/0.00002 and Arbitrum→ETH 0.00002/0.00001/0.000005 (with failures); canonical Arbitrum fallback address.
- `evidence/prices_live.json` — DefiLlama/CoinGecko ETH & USDC prices (ETH $1538.1771183 at ts 1798144576; CoinGecko $1537.86).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json`, `broadcast/foundry.toml` — guarded runnable package; `broadcast/lib/forge-std/` vendored and unlisted.
- **UNVERIFIED items:** fresh Arbitrum L1 poster fee for our exact tx (used dossier observed 12,388,428,618 wei; <$0.00002 impact); Across API returned HTTP 404 at check (not used; Relay + canonical verified); exhaustive sibling scan outside Arbitrum/DefiLlama/recon; EIP-7702 delegation status of end-user EOA must be checked by user (must be code-free).
