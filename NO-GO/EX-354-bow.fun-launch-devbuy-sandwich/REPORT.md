# EX-354 — bow.fun — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:48:43Z / Robinhood Chain block 149526321 (`0xed63788a8ff575d241e96f5b22168b94cddc996548ac1555a4d6b4e62aeb0dae`)
**Dossier:** `extractables/conditional/EX-354-bow.fun-launch-devbuy-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and live: `FactoryHub` slot 3 is public (`isWhitelistEnabled=false`) and its helper `0x3f3E64…` function `0x9389daa4` swaps a launcher's `buyEth` through the shallow V4 ETH/NVDA pool with `sqrtPriceLimitX96=MIN+1` and no min-out; a fork at fresh pin 149526321 confirms the dossier's sandwich with a 0.1 ETH victim and 0.05 ETH front-run yields **+0.005338980060190990 ETH ($8.235)** gross.
- **But the trigger cannot happen or be exploited now.** `Hub.launchCount()` is **204**, identical to the dossier pin, and binary search shows the last launch was block **136400885** at **2026-12-12T15:01:58Z** — **17.53 days** with zero launches. Robinhood Chain is an Arbitrum Orbit Nitro L2 with a **private sequencer mempool** (PGA orders by tip in waiting-list/priority queue; public/Fast feed publishes only after ordering/execution; docs explicitly say nobody can see others' pending transactions). The dossier attack requires observing a pending victim launch to buy before and sell after it; this is impossible.
- **Triggering it yourself is value-negative**: a self-launched 0.1 ETH dev buy round-tripped through the new token pool loses **0.004809563747201 ETH**; a no-victim NVDA roundtrip loses **0.001076569495580756 ETH** (fresh fork, `evidence/fork_self_launch_negative.log`).
- With the documented 0.1 ETH victim, optimization raises the conditional gross from the dossier's 0.05 ETH front ($8.24) to **0.050927780030193559 ETH ($78.55)** at a 1.50 ETH front (all-in net after LI.FI bridge+gas **$66.05**, capital **$2,314 > $500**); a budget-sized 0.30 ETH front earns **$36.22** net on ~$463 capital. **Expected net now = $0** because no victim exists and none is observable.
- Dossier errors found: the printed PoolManager address has **41 hex digits** (`0x8366a39C670B4001A1121B8F6A443A643e40951`, invalid); the correct deployed PM (Hub slot config) is `0x8366a39CC670B4001A1121B8F6A443A643e40951`. Its "trace of a slot-3 launch at block 148486000" is the PoC's own simulated launch at fork block, not a historical user launch.
- **NO-GO** single blocker: external-victim action unobservable and absent (no public mempool, 17.5 days no launches); what would flip it: an orderable/public pending victim launch with `buyEth>0` and ineffective `devBuyMinTokens`, or a recurring discretionary launcher flow you can observe/rout around.

## 1. Dossier re-derivation against live state

- Chain: Robinhood Chain, chainId **4663** (Arbitrum Orbit/Nitro L2 settling on Ethereum, ETH native gas, ~100 ms blocks). Dossier pin 148486000 hash `0xe6a0fed4…be690e`, timestamp 1798476837 = 2026-12-28T16:53:57Z. Fresh pin **149526321** hash `0xed63788a…eb0dae`, timestamp 1798602523 = **2026-12-30T03:48:43Z**, base fee 20,038,000 wei, gas price 20,042,000 wei; delta +1,040,321 blocks (1.455 days).
- Deployed code sizes/hashes at both pins are **identical** (`evidence/raw_robinhood_fresh.json`):

| Contract | Address | Size | Codehash |
|---|---|---:|---|
| FactoryHub proxy | `0x229Faa919ABf14279E2461Dba53F039c5B4C7E29` | 130 B | `0x79bdc1e6…e2ccbf` |
| Hub implementation (EIP-1967 slot verified) | `0xda788f3CFcD27d145F4b16372f6B655F835FeCCb` | 21,643 B | `0x1d9def1f…15b982` |
| Slot-3 helper | `0x3f3E64A488F9642768Cb82e05120F4484cebBFa7` | 8,129 B | `0xa2a4cce…a814b0` |
| Uniswap v4 PoolManager | `0x8366a39CC670B4001A1121B8F6A443A643e40951` | 24,009 B | `0xbd388118…95626` |
| NVDA quote token | `0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC` | 283 B | `0x6c1fdd4…65630` |
| V4 PositionManager / locker3 / WETH | `0x58daec31…04fA7` / `0x90B667f3…efA24` / `0x0Bd7D308…AD73` | 23,877 / 4,121 / 2,202 B | unchanged |

- Hub live reads at fresh pin: `slotCount=5`, `launchCount=204`, `owner=0x039485D0…EA28a`, `codeProvider=0xF53C1Be2…2F1b`. `getSlotInfo(3)` = `(version 5, active true, launchEnabled true, locker 0x90B6…efA24, treasury 0x7722…2f0e, launchFee 0)`; `getSlotConfig(3)` = `(poolManager 0x8366a39CC670B4001A1121B8F6A443A643e40951, positionManager 0x58da…4fA7, permit2 0x000000000022D473030F116dDEE9F6B43aC78BA3, receiverBps 3500, poolFee 10000, tickSpacing 200, whitelister 0x4FEb91a4…04f6, isWhitelistEnabled false)`. Helper contains selectors `0x9389daa4` and `0x8f853750`; helper ETH balance 0.
- Bug path in deployed code (fork-verified at fresh pin 149526321, `evidence/fork_sandwich_fresh.log`): `Hub.launch(3, params)` forwards `buyEth` to helper `0x3f3E64…::0x9389daa4`, which calls `PoolManager.swap((address(0), NVDA, 10000, 200, 0), (zeroForOne=true, amountSpecified=-buyEth, sqrtPriceLimitX96=4295128740), "")` and then swaps NVDA to the new token with no `minOut`. The helper takes no caller-supplied minimum output; `LaunchParams.devBuyMinTokens` is only enforced elsewhere/for min tokens, and the docs sample uses `0.1 ETH` with `devBuyMinTokens=0`.
- No pause/upgrade/whitelist guard appeared at fresh pin; path reachable — but no live victim and no observable ordering window.

**Dossier vs live difference table**

| Item | Dossier said | Live at fresh pin | Difference / reconciliation |
|---|---|---|---|
| Pin | block 148486000 (2026-12-28T16:53:57Z) | block 149526321 (2026-12-30T03:48:43Z) | +1,040,321 blocks; all codehashes identical |
| PoolManager address | `0x8366a39C670B4001A1121B8F6A443A643e40951` | `0x8366a39CC670B4001A1121B8F6A443A643e40951` (via Hub slot config) | **Dossier typo: 41 hex chars, invalid address**; corrected address has 40 hex chars |
| Launch activity / victim gate | "victim transaction gate"; implies possible public launch tx | `launchCount=204` same as pin; last launch block 136400885 (2026-12-12T15:01:58Z); 17.53 days with 0 launches; mempool private per docs | No victim now; no public pending visibility; dossier did not check liveness/frequency or mempool model |
| "Trace of a slot-3 launch at block 148486000" | described as trace of a slot-3 launch | That block has no Hub launch (launchCount 204 first reached at 136400885); it is the PoC's simulated `Hub.launch` inside fork test | **Dossier overstatement**: PoC-simulated call, not historical on-chain victim |
| Sandwich gross (0.05 front, 0.1 victim) | `5,325,408,420,503,843 wei` = 0.005325408420503843 ETH | `5,338,980,060,190,990 wei` = **0.005338980060190990 ETH** | +0.25% due to V4 pool state change; still positive |
| Victim token baseline / sandwiched | 55,736,922,136,008,995,898,052,832 / 56,608,707,103,323,560,344,451,150 | 56,260,752,194,876,314,919,343,829 / 57,133,489,091,750,988,868,041,159 | Pool price/state moved; qualitative effect same |
| ETH/USD | $1,541.98 | $1,542.45 (Hyperliquid; CoinGecko $1,542.56; Coinbase $1,541.20) | +$0.47 |
| Gas estimate | ~1M gas conservative $0.03 | measured 1.554M attacker gas (deploy 1,295,574 incl extra test funcs + buy 136,658 + sell 121,804 + 63k intrinsic) × 0.020042 gwei = 0.0000324 ETH ($0.05); L1 data fee ~$0.0001/tx | Still negligible; all-in depends on bridge/victim |
| Self-trigger profitability | Not tested | Self-launch only loses 0.003904 ETH; full self-sandwich (front+own launch+back+sell launched token) loses **0.004809563747201 ETH ($7.42)**; no-victim roundtrip loses 0.0010766 ETH | Confirms impossible to manufacture victim profitably |

## 2. Cross-chain funding and repatriation (ETH treasury)

- ETH → Robinhood Chain (native ETH gas on both chains): live LI.FI `/quote` (2026-12-30T04:56Z, `evidence/bridge_quotes_lifi.json`) **0.3 ETH → 0.29923761 ETH** (0.258% all-in incl gas, Layerswap, ~10 s); **0.06 ETH → 0.05984134 ETH** (0.264%, Across, ~2 s); **1 ETH → 0.99745968 ETH** (0.255%, Layerswap, ~10 s). Fees are ~0.25% proportional + ~$0.02 source gas. Fallback: canonical Arbitrum Orbit bridge: L1 Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, deposit ~10 min, retryable ticket valid 7 days; or another LI.FI route/CEX.
- Robinhood Chain → ETH: live LI.FI **0.3 ETH → 0.29917297 ETH** (0.277%, Layerswap, ~22 s); **0.025 ETH → 0.02492905 ETH** (0.284%); **1 ETH → 0.99725703 ETH** (0.274%, LI.FI Intents, ~18 s). Fallback canonical withdrawal: initiate on L2 via ArbSys `0x…64`, wait ~7-day fraud-proof challenge, claim on L1 via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 gas. Canonical is cheaper in fee but locks >24 h and has L1 gas; use only if profit size justifies or no fast bridge.
- Gas token acquisition: ETH is native gas on Robinhood Chain; no swap needed. L1 data fee is in ETH; `ArbGasInfo.getL1BaseFeeEstimate()` at pin = 867,148 wei, and `gasEstimateComponents` gave ~109 L1 gas units for a simple call ⇒ ~$0.0001/L1 data per tx (negligible vs $8–66 profit; still counted in model).
- Net repatriated value (conditional documented 0.1 ETH victim, front 0.05 ETH): gross 0.00533898 ETH; roundtrip bridge model using live 0.99745968 deposit / 0.9972570347 exit ratios costs ~0.000279 ETH; attacker gas 0.000032 ETH; **net ≈ 0.005027 ETH = $7.75** returned to Ethereum treasury. For budget-optimized 0.30 front: gross 0.02516764 ETH; net after bridge/gas ≈ 0.023479 ETH = **$36.22** on ~$463 capital. For 1.50 front: gross 0.05092778 ETH; net ≈ 0.042821 ETH = **$66.05** on ~$2,314 capital. All conditional on a victim.

## 3. Private mempool / front-running

- **Robinhood Chain's mempool is private.** Official docs (Priority Gas Auction, live since 2026-12-17) state transactions enter a private waiting list, are ordered each 100 ms round by tip via PGA, and: *"The mempool stays private. PGA does not give anybody the ability to see or reorder other users' pending transactions."* The sequencer feed (and Fast Feed) publishes transactions after ordering/execution. Chainstack's guide likewise says there is no public mempool and not to treat pending subscriptions as a public feed.
- **Exact private route:** there is **no Flashbots Protect / MEV Blocker / bloXroute / Titan / builder relay** on this L2. Submit an EIP-1559 transaction directly to the sequencer-backed RPC (own full node or trusted provider) with `maxPriorityFeePerGas` tip (PGA example 0.05 gwei); ties go to earliest arrival. Dry-run: `RPC_URL=… bash broadcast/run.sh`; direct submission would be `cast send --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --priority-gas-price 0.05gwei <to> --value 50000000000000000`. The private route cannot help because the victim transaction is unobservable and you cannot insert before it.
- **Copycat analysis:** any observer sees your front-buy after inclusion (NVDA price moved) and can sell into the same move or arbitrage; a copycat does not need to see a victim either. Without a victim your position is pure NVDA inventory risk plus fees. Worst-case if a copycat sells ahead/after: you still unwind via `sellAll`, loss = fees/price move (~$1.66 no-victim roundtrip on 0.05 ETH) plus gas; copied front-runs cannot steal victim profit because there is no victim flow now.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount | Fee | Feasible? | Proof / exact reason |
|---|---|---|---|---|
| Atomic flashloan of required asset (ETH) | Checked canonical lenders on Robinhood 4663 at pin: Aave V3 Pool (Eth/Arb addresses) code=0; Morpho Blue code=0; Balancer V2 Vault and Uniswap V3 Factory/Router contain unrelated 2,109-byte stubs (distinct hashes, not functional lenders). Uniswap v4 PoolManager `0x8366…` holds 17,875.373 ETH in pool accounting and supports **same-tx** `unlock/take/settle` flash custody at 0 fee. | 0 if v4 flash accounting; external lender none | **Impossible (structural)** | Sandwich profit needs the front-buy position held across a separate external victim transaction, then sold after. A same-tx loan cannot span tx ordering. Without a victim, same-tx buy+sell loses 0.0010766 ETH fees/impact; self-launch buy+launch+sell loses 0.0048096 ETH. Borrowing ETH atomically and repaying from same-tx exit is value-negative. |
| Acquisition-only flashloan (borrow front ETH to acquire NVDA) | Same lenders; v4 PM same-tx only | 0 | **Impossible / useless non-atomically** | Acquisition-only borrow must be repaid before tx end; exit only occurs after victim tx in another block. Borrow-and-hold across blocks is not a flashloan; no verified fixed-term ETH lender on Robinhood Chain. Best non-atomic funding = own ETH bridged from treasury (LiFi 0.25%). |
| LP / receipt / PT token flashloan | None | — | **N/A** | No LP/receipt/PT token is acquired or redeemed; the trade is plain ETH↔NVDA V4 swaps; NVDA could not be borrowed from an identified external pool. |
| Flashloan + collateralized loop | None | — | **N/A** | No collateral/leverage market on chain (no Aave/Morpho); no loop; one victim trade only. |
| Cross-chain / non-atomic substitute | ETH→Robinhood via LI.FI 0.25% + gas; front capital 0.05–1.50 ETH | ~0.25% in + 0.28% out | **Best available but not atomic to victim** | Needs 0.05 ETH ($77) to 1.50 ETH ($2,314) capital; can hold NVDA across blocks but no pending victim observable and no launch in 17.5 days. |

**Final determination: `impossible` for atomic flashloan (requires multi-transaction victim ordering; no live victim), `unnecessary` in the sense that own capital is only $77–$463 within budget.** Recorded `flashloan_feasible=false`, provider "none; v4 PM same-tx flash accounting only / no atomic victim", fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital (conditional on a victim):** front principal + destination gas + bridge in/source gas. For documented 0.05 ETH front: 0.05/0.99745968 = **0.05121 ETH source capital = $78.96** (0.05 ETH front + ~$0.20 bridge fee + $0.05 gas). To clear $5 net on a 0.1 ETH victim: minimum front **0.03198 ETH**, all-in source capital **0.0321 ETH ≈ $49.45** (fork profit curve + live bridge ratios). Budget-optimized 0.30 ETH front: 0.301 ETH ≈ **$463** all-in (fits $500, 92.6% used). Max-size 1.50 ETH front: **$2,314** (capital_gated). If bridging via canonical Arbitrum instead of LI.FI, deposit/withdraw L1 gas (~$1–3) and 7-day lock; min capital comparable but maturity >24h.
- **Fits $500?** Yes for fronts ≤0.32 ETH (at $1,542/ETH), including documented 0.05 and optimized 0.30.
- **Loopability: not loopable.** Each victim launch is a discrete one-shot event; no staking/epoch/stream/reward accrual; no pending victim exists. Binding constraint = external victim launch + ordering visibility, not capital. Historical launches: only 5 launches in the last ~60.9 days (id 200 at 2026-10-12, 201 at 2026-10-17, 202 at 2026-10-20, 203 at 2026-10-30, 204 at **2026-12-12**), none in 17.53 days; only 34 slot-3 launches total out of 204 Hub launches per the historical evidence file. Even if a victim appears next, expectation is not a repeatable daily stream; one-shot profit stops when that victim tx is sandwiched. No decay curve to compute until a stream exists; stop condition = no victim/pending launch (current state).

## 6. Maximum profit and siblings

- **Optimized conditional extractable (documented 0.1 ETH victim, fresh pin 149526321, `evidence/fork_optimize_front_*.log`):**

| Front ETH | Gross profit ETH | Gross USD | All-in net after bridge+gas USD |
|---:|---:|---:|---:|
| 0.01 | 0.00109514 | $1.69 | $1.55 |
| 0.02 | 0.00217638 | $3.36 | $3.13 |
| 0.03 | 0.00324396 | $5.00 | $4.70 |
| 0.04 | 0.00429808 | $6.63 | $6.24 |
| 0.05 (dossier) | 0.00533898 | $8.24 | $7.75 |
| 0.10 | 0.01025194 | $15.81 | $14.90 |
| 0.30 (budget-opt) | 0.02516764 | $38.82 | **$36.22** |
| 0.40 | 0.03050916 | $47.06 | $43.62 |
| 0.75 | 0.04240323 | $65.40 | $59.06 |
| 1.00 | 0.04707943 | $72.62 | $64.21 |
| **1.50 (max)** | **0.05092778** | **$78.55** | **$66.05** |
| 2.00 | 0.05073705 | $78.26 | $61.68 |
| 3.00 | 0.04514671 | $69.64 | $44.92 |

  Arithmetic: `net = (front+profit)*0.9972570347 − front/0.99745968 − gas(1.554M gas × 20.042 gwei = 0.0000324 ETH)` using live LI.FI 1 ETH quote ratios; L1 data fee negligible. Live-liquidity cap: ETH/NVDA pool is shallow (~1.56 ETH virtual depth) and 0.1 ETH victim maxes near 1.5 ETH front; larger victim scales profit higher but victim size is unknown and no victim exists. **Max extractable now = $0**; conditional max net $66.05 (capital $2,314, >$500).
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---:|---|
| bow.fun Hub slot-3 dev-buy helper | Robinhood 4663 | Hub `0x229F…7E29`, helper `0x3f3E…BFa7`, PM `0x8366…0951` | ETH/NVDA V4 pool depth ~1.56 ETH | $0 now; conditional $8.24 (0.05) to $78.55 gross | Live vulnerable, fork-proven, no victim/no mempool |
| Slot-4 seed helper `0x8f853750` | Robinhood 4663 | same helper, slot4 locker `0x8855…c869` | same pool | $0 now | Same missing minOut but slot4 whitelist **true**; whitelister `0x4FEb…04f6`; not attacker-accessible; no recent launches |
| Legacy slots 0/1/2 launch helpers | Robinhood 4663 | Hub slots 0-2 | hub configs active | $0 | different helpers; prior fuzz/invariant suite found no caller gain; not primary |
| Helper `0x6426…` selector `0x752528d6` dust | Robinhood 4663 | `0x6426…` (per dossier) | launch dust | ~$0 | non-primary; not re-derived (UNVERIFIED) |
| Same addresses other chains | Ethereum / HyperEVM | Hub/helper addresses | no code | $0 | `evidence/siblings_overlap.json` probes = 0 code |
| Overlap/dupes | EX-354 is the only bow.fun entry in 416-row `pocs/INDEX.csv`; no bow.fun in EX-01..EX-223 reports; Robinhood Chain report EX-200 is unrelated RobinIndex | — | — | — | no duplicate GO |

- What caps total: absence of victim/orderable mempool; shallow pool depth caps per-victim profit; bridge fixed-ish ~0.25% each way; capital $500 budget caps front at ~0.32 ETH (~$39 gross/$36 net) unless `capital_gated`.

## 7. Timing, locks and maturity

- **Gate:** an external launcher transaction calling `Hub.launch(3, params)` with `buyEth>0`, `quoteToken` with an ETH V4 pool, and no effective min-out. It is **permissionless to call but not permissionless to manufacture profitably** (self-trigger loses 0.00481 ETH). Next expected gate: unknown/no launch since 2026-12-12T15:01:58Z (17.53 days); no scheduler/keeper/epoch exists; no pending tx visible.
- **Locks >24h:** none in the exploit itself (atomic swaps). Cross-chain canonical withdrawal would lock ~7 days if used; LI.FI fast route ~10–22 s.
- **Ways to shorten/bypass:** none for the victim; private mempool prevents pre-positioning; pre-buying NVDA and holding is directional inventory risk with no guarantee and negative expected value absent victim.
- **Dated calendar:** T0 = 2026-12-30T03:48:43Z (fresh pin) → gate = external slot-3 launch (none; last 2026-12-12, watch indefinitely) → execution would be same-block front/victim/back (impossible to order with private mempool) → exit via `sellAll`/LI.FI (~22 s) → repatriation ~$7.75 for 0.05 front. No maturity date because no live stream/gate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Hub/helper/PM code upgrade or changed config | L | M | Exact codehash/size and impl-slot checks in script; Hub slot3 config checked | Low; proxy upgrade key exists (owner `0x0394…`) so re-verify at broadcast |
| Market: NVDA/ETH price move between front and back; shallow V4 pool | H | M | Victim must execute in same/next block; fresh fork size optimization; abort absent victim | High if pre-positioned; no victim now |
| Execution: gas/RPC/nonce; base fee spike; tx ordering | M | L | Tip via PGA; preflight; dry-run; L2 gas tiny; abort if state changed | Low |
| MEV/front-run: private sequencer/PGA; copycats cannot observe victim; block space race | H | H | No public mempool; no Flashbots relay available; impossible to insert around unobservable victim | **Decisive blocker (H/H for exploit viability)** |
| Bridge/funding: LI.FI/Circle route failure, 0.25–0.28% fees, canonical 7-day | L | M | Live quote; fallbacks canonical Arbitrum/Relay/Across; only bridge what is needed | Low–M; worst loss principal if bridge fails (~$463 at 0.3 front) |
| Regulatory/legal: sandwiching victim MEV, Robinhood compliance filter | M | M | No mixer; standard EOA/DEX; sequencer may filter sanctioned addresses | M; not legal advice |
| Counterparty/admin: Hub owner pause/upgrade/fee; treasury; helper changes | L | H | Verify before send; no admin cooperation needed now | M over time |
| Token behavior: NVDA ERC-20 transfer/fee/rebase; launched-token pool behavior | L | M | Fork tests with actual NVDA and PM; no approvals; `sellAll` unwinds | Low |
| Self-trigger / no-victim inventory | H | M | Do not broadcast without external victim; unwind via `sellAll`; worst-case no-victim loss ~$1.66 + gas | Managed |

- **Worst-case loss:** if front-buy lands without victim and you unwind: **0.0010766 ETH ($1.66) + ~$0.03 gas + ~$0.27 roundtrip bridge ≈ $2** on the 0.05 ETH strategy. If a self-launch is used to manufacture a trigger: **0.0048096 ETH ($7.42) + gas/bridge**. If capital is fully bridged and stuck at 0.3 ETH size with bridge/RPC failure: up to **~$463** at risk (ERC-20/ETH recoverable from attacker contract; best unwind via `sellAll`). No locked principal in the pure exploit.

## 9. Execution package

- Files: `broadcast/script/Sandwich.s.sol` (owner-gated `SandwichAttacker` + `SandwichScript` preflight), `broadcast/tx_unsigned.json` (deploy bytecode + buy/sell calldata, placeholder sender), `broadcast/run.sh` (chain check; dry-run default), `broadcast/submit.sh` (env-gated broadcast), `broadcast/foundry.toml`.
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST`, `ACTION=deploy|buy|sell`, `ATTACKER`, `FRONT_WEI` (default 0.05 ETH). Never put keys in files.
- Exact commands: `cd execution-campaign/reports/EX-354-bow.fun-launch-devbuy-sandwich/broadcast && export RPC_URL=https://robinhood.drpc.org && bash run.sh` (dry-run). Broadcast (BLOCKED): `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX354_BROADCAST PRIVATE_KEY=… ACTION=deploy bash submit.sh` then `ACTION=buy ATTACKER=0x…` then `ACTION=sell`; README explicitly warns no live victim/orderable mempool exists.
- Preflight checks: chain id 4663; code size+codehash for Hub proxy/impl/helper/PM/NVDA; EIP-1967 impl slot; Hub slot3 active/enabled/PM/whitelist false; logs `launchCount`, slot config, helper ETH balance, dry_run.
- Expected output: see `evidence/broadcast_dryrun.log` (`hub_launchCount=204`, `slot3_version=5`, `slot3_receiverBps=3500`, `helper_eth_wei=0`, `dry_run=1`). Simulation/fork evidence paths: `evidence/fork_sandwich_fresh.log`, `evidence/fork_optimize_front_small.log`, `evidence/fork_optimize_front_large_a.log`, `evidence/fork_optimize_front_large_b.log`, `evidence/fork_self_launch_negative.log`.
- Private-mempool submission: no private relay on Robinhood Chain; direct sequencer RPC with priority tip (`--priority-gas-price 0.05gwei`); Fast Feed is post-execution only.
- Rollback/exit plan: `SandwichAttacker` holds no funds between txs. If `buy` landed and no victim: call `ACTION=sell` with `ATTACKER`; `sellAll()` swaps all NVDA back to ETH and forwards contract ETH to owner; expected loss 0.0010766 ETH. If any call reverts, only gas is spent; no approvals/allowances exist.

## 10. Verdict and reasoning

- **NO-GO.** Decisive verified blocker: the exploit requires a victim's `Hub.launch(3, params)` with `buyEth>0` to be observable/ordered around, but Robinhood Chain's sequencer mempool is private (no pending visibility, PGA post-order feeds), no launch has occurred in **17.53 days** (`launchCount=204`, last block 136400885, 2026-12-12T15:01:58Z), and self-triggering loses **0.0048096 ETH ($7.42)**. Expected net now = **$0**.
- Conditional economics if a victim existed: documented 0.1 ETH victim / 0.05 front = **$8.24 gross / $7.75 net**; optimized $36.22 net at 0.30 front (~$463 capital, fits $500); max $66.05 net at 1.50 front (~$2,314, capital_gated). Thus this is **not** an economics NO-GO; it is a victim/ordering NO-GO.
- What would flip verdict: a public/orderable mempool or guaranteed victim launch flow (e.g., documented/observable launcher bot with predictable buyEth and no minOut), or a permissionless way to trigger a loss-making launch that pays more than the 0.00481 ETH loss (not present). If such a victim flow appears, re-run preflight and consider `executable_within_budget` for ~0.30 ETH front (~$36 net) or `triggerable_conditional`.
- Residual caveats for parent: dossier had an invalid PM address typo (fixed here); dossier's block-148486000 "launch trace" was PoC-simulated; bridge quotes at 1.5 ETH size were linearly scaled from live 0.3/1.0 ETH quotes (LI.FI rate-limited at fetch; UNVERIFIED exact 1.5 ETH quote); helper `0x6426…` dust path not re-derived; slot4 whitelist path not exploit-tested.

## 11. Evidence index

- `evidence/raw_robinhood_fresh.json` — pins 148486000/149526321 headers, code sizes/hashes, Hub calls/configs, launchCount binary-search history, gas/L1 base fee, PM balance.
- `evidence/fork_sandwich_fresh.log` — fresh-pin 4/4 fork tests (baseline/attack/no-victim/positive net).
- `evidence/fork_optimize_front_small.log`, `fork_optimize_front_large_a.log`, `fork_optimize_front_large_b.log` — front-size optimization 0.01→3.0 ETH with gas per buy/sell.
- `evidence/fork_self_launch_negative.log` — self-launch and self-sandwich losses on fork.
- `evidence/fork_OptimizeTest.t.sol`, `evidence/fork_SelfTest.t.sol` — fork harness sources.
- `evidence/bridge_quotes_lifi.json` — raw live LI.FI ETH↔Robinhood quotes (0.06/0.3/1 ETH and reverse).
- `evidence/lenders_robinhood.json` — lender probes (Aave/Morpho empty; Balancer/UniV3 stubs; v4 PM 17,875.37 ETH).
- `evidence/mempool_chain.json` — Robinhood private mempool/PGA/canonical bridge facts and doc sources.
- `evidence/siblings_overlap.json` — 416-INDEX/EX-report overlap checks and sibling probes.
- `evidence/prices.json` — live ETH price sources.
- `evidence/calculations.json` — full arithmetic, front-size table, bridge/gas/min-capital/max/sensitivities.
- `evidence/broadcast_dryrun.log` — guarded dry-run output at fresh pin.
- `broadcast/*` — README, foundry.toml, run.sh, submit.sh, script/Sandwich.s.sol, tx_unsigned.json.

**UNVERIFIED:** exact LI.FI quote at 1.5 ETH front (linearly scaled from live 0.3/1.0 quotes after HTTP 429); helper `0x6426…` dust/selector observation; slot4 helper exploitability (whitelist gated, not fork-tested). Core NO-GO blockers (no victim, private mempool, self-trigger loss) are fully verified.
