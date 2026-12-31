# EX-347 — Ether Share — Robinhood Chain (4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:30:30Z / Robinhood Chain block **149547922** (hash `0x4cfe0e2e0efa646f88bc9479bc13574945ab39c43ce7a5f56a9d5d7796119a44`)
**Dossier:** `extractables/executable_now/EX-347-ether-share-stale-snapshot.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live: old `LaunchpadRewardsDistributor.sync()` snapshots `token.balanceOf(msg.sender)` with no transfer proof, and Uniswap v4 `PoolManager.unlock()/take()/settle()` lets any contract transiently hold the entire pool token balance for free, permanently registering a phantom ~88–99.999% reward share while repaying the exact balance in the same tx. A fresh fork at latest (timestamp `1798603976`, L2 block 149,538,358) reproduces the dossier result (`984,601,666,357,963 wei` claimed from a 0.1 ETH victim trade; attacker token balance 0).

**But expected net now = $0.00 (NO-GO).** At the fresh pin all five old distributors hold **0 fee-token balance** and their ETH balance **equals `lastAccountedBalance`** exactly (`harvest(0)` returns 0; the dossier's "existing unharvested fees" claim is false — new `sync()` sets `userRewardPerTokenPaid = rewardPerTokenStored`). The attack itself costs ~$0.022 L2 gas. Only future third-party trading fees are capturable: live 24h holder fees across the old pools are **$0.1735 (GTI only; CARDIP/GRINCH/V1 = 0; FREEZE holder fee bps = 0)**, so attacker pace is **$0.152/day** at the 24h rate (33 days to $5 *if* repeated) and **$0.0787/day** on trailing 7 days (63.5 days) — a speculative, non-accruing volume stream (7 of last 14 days had zero trades; GRINCH/CARDIP/V1 zero for 7/25/47 days), not a lockable or permissionless yield. Per 0.1 ETH real trade the corrected live gross at $1,539.52/ETH is **$1.5158** (dossier's $2.95 assumed $3,000/ETH), not realizable now.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Robinhood Chain mainnet, chain id 4663 (Arbitrum Nitro L2, ETH gas). Fresh state pin block **149547922** (hash above), timestamp `1798605030`; baseFee `20,050,000 wei`, `eth_gasPrice` `20,072,000 wei`. Fork proof at latest timestamp `1798603976` = L2 block **149538358**, hash `0xfd1cec318c3ce15c74fa791e7c0c2513a9a30c15d6f9728a80d1eb13e1c236fa`; extended fork timestamp `1798604502`.
- **Deployed code unchanged:** Old `LaunchpadRewardsDistributor` runtime is 7,666 B; live keccak-256 codehash matches the discovery inventory at the dossier pin for CARDIP `0xb6b25855...3888d6`, GTI `0xc5e310b5...3a9dc3`, GRINCH `0x844ceb9a...23e8ba`, FREEZE `0xee2e58d2...2c92da`, V1 `0x03866ed2...2e2cf66`. Function selectors in live runtime include `sync`/`harvest`/`claim`/`registeredBalance`/`lastAccountedBalance`/`rewardPerTokenStored`; verified source is `github.com/jpretak/ether-share-contracts` commit `e28e8b7`, `src/LaunchpadRewardsDistributor.sol` (`evidence/source_notes.md`).
- **Bug path present:** `sync()` -> `_sync(msg.sender)` -> `_settle` then `registeredBalance = token.balanceOf(holder)` with no transfer check, added to `totalRegisteredSupply`. `harvest()` swaps fee-token balance, unwraps WETH, computes `delta = address(this).balance - lastAccountedBalance`, credits `rewardPerTokenStored += ethAdded*1e18/totalRegisteredSupply` minus caller gas rebate. `claim()` pays `registeredBalance*(rewardPerTokenStored-userRewardPerTokenPaid)/1e18`. No owner/admin/pause/upgrade in the distributor.
- **Path is still reachable & permissionless:** PoolManager `0x8366a39C...` still holds 99.94M CARDIP, 87.50M GTI, 99.77M GRINCH, 16.67M FREEZE. `PhantomSnapshot` borrows the whole PoolManager token balance inside `unlock`, calls `sync()`, and repays via `sync(token)/transfer/settle` in one tx. Fresh fork test passes with exact values: CARDIP share 9,999 bps, GTI 8,758 bps, GRINCH 9,989 bps, FREEZE 8,394 bps, V1 0 (PoolManager balance 0).
- **Critical live difference — zero unharvested delta:** Every old distributor's ETH balance == `lastAccountedBalance` and token balance == 0 at pin:

| Distributor | PoolManager token balance | totalRegistered before | share after sync | dist token bal | dist ETH bal | lastAccounted | harvest delta |
|---|---:|---:|---:|---:|---:|---:|---:|
| CARDIP | 99,942,564.727111214145199884 | 1,071.393957370965506474 | 99.9989% | 0 | 0.000209519960339142 | 0.000209519960339142 | **0** |
| GTI | 87,500,594.655391191895081569 | 12,401,068.438928141638974078 | 87.5867% | 0 | 0.004097637083816286 | 0.004097637083816286 | **0** |
| GRINCH | 99,766,634.818987030335996149 | 105,327.206399570337508344 | 99.8945% | 0 | 0.000761871191494852 | 0.000761871191494852 | **0** |
| FREEZE | 16,672,448.019092757580859998 | 3,188,671.080058474046637928 | 83.9452% | 0 | 0 | 0 | **0** |
| V1 GTI | 0 | 7,702,259.660245724985239067 | 0% | 0 | 0.001636633681467705 | 0.001636633681467705 | **0** |

  `eth_call harvest(0)` returns `0x0` on every old distributor; fork `harvest(0)` returns 0; a plain zero-balance `sync()` registers 0/claimable 0 (negative control).
- **Pools/factories enumeration:** Factory launch counts at pin: `0xE792` 3 (GTI/CARDIP/GRINCH old snapshot), `0x19a0` 1 (FREEZE old snapshot), `0xc759` 0, `0xE820` 2 (AURACAT/SleepTOKEN new fixed 8,244 B family), `0xE9b1` 1 (V1 GTI old snapshot), `0xb278` 0. Total 7 tokens/7+ distributors.
- **Difference table dossier vs live:**

| Claim | Dossier (pin 148474136) | Live (pin 149547922) | Difference / verdict impact |
|---|---|---|---|
| "Existing unharvested fees can also be harvested permissionlessly once registered" | asserted | token balance 0, ETH == lastAccounted, `harvest(0)` returns 0 for all old distributors; `sync()` resets `userRewardPerTokenPaid` | **Dossier wrong**; expected profit now = $0, not positive |
| Economics per 0.1 ETH trade | 0.0009846 ETH "~$2.95" at $3,000/ETH | same wei; at live ETH $1,539.52 = **$1.5158 gross**, ~$1.46 net after gas | Dossier used stale $3,000 price |
| "stream continues for every future trade" | asserted as executable now | 24h old-pool holder fees $0.1735 (GTI only); 7d $0.6291; 3 pools zero; FREEZE fee=0; V1 PM bal=0 | Future volume is speculative, not accruing now |
| Fork pin block | 148474136 | 148474136 timestamp `1798475504` matches; fork test also run fresh at L2 block 149538358 | PoC reproducible; pin valid |
| FREEZE as sibling | "each old live pool has its own distributor" | FREEZE distributor exists/share 83.9% but hook holder feeBps = 0 → zero fees | Not an extractable sibling |
| V1 as sibling | "if V1 curve holds tokens" | V1 curve holds 592,997,740 GTI but PoolManager balance 0; 47 days no trades; round-trip fees > future share | Not extractable now |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain (4663):** (a) Relay intent bridge (`relay.link/bridge/robinhood`) live quote: 0.0005 ETH → 0.000485912959675462 ETH, relayer fee 0.000014087 ETH ($0.0217) + L1 gas $0.0074, ~1s; 0.01 ETH → 0.009980216 ETH, fee $0.0305. (b) LiFi/Across quote: 0.0005 ETH → 0.000494130296440274 ETH, LiFi fixed $0.0019 + relayer gas $0.0071 + L1 send gas $0.0456, ~2s. (c) Canonical trustless Arbitrum bridge: Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D.depositEth()` / Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, ~10 min, L1 gas only; failed L2 leg redeemable via retryable ticket within 7 days (`docs.robinhood.com/chain/bridging`).
- **Robinhood Chain → Ethereum:** (a) Relay 0.0005 ETH → 0.000482248776003 ETH (fee $0.0274, 4s); 0.01 ETH → 0.009972748248776 ETH (fee $0.0421, ~0.27%, 4s). (b) LiFi/Layerswap 0.0005 → 0.00049562 ETH (fee $0.0067 + L2 gas $0.0152, 20s); 0.01 → 0.0099695 ETH. (c) Canonical withdrawal via ArbSys precompile `0x64`/Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` after 7-day challenge + L1 claim gas; CEX fallback depends on listed venue (UNVERIFIED).
- **Gas-token acquisition:** ETH is the native gas token on Robinhood Chain; same bridging route funds gas. Min capital from ETH treasury = 0.0005 ETH + L1 gas ≈ **$0.78** all-in (on-L2-only gas ~$0.022).
- **Net repatriated value now:** **$0.00**. No profit exists to repatriate; future fee ETH would incur ~$0.03 fixed Relay fee (acceptable only for claims ≥~$0.5, ~0.6% at $5).

## 3. Private mempool / front-running

- **Robinhood Chain is an Arbitrum Nitro L2 with a centralized Robinhood sequencer.** Docs (`docs.robinhood.com/chain/gas-and-fees`) state transactions are ordered by priority fee (tip) within each 100 ms round, ties go to first-arrived; there is no documented public pending-tx mempool and no Flashbots/MEV Blocker/bloXroute/Merkle/Titan private relay was verified for chain 4663. No non-EVM style separate mempool; submission is to the sequencer RPC `https://rpc.mainnet.chain.robinhood.com`.
- **Mitigation:** single atomic tx (`unlock -> take -> sync -> repay -> settle` all-or-nothing); submit directly to official RPC; optional small priority tip; deploy+attack in two txs but registration state is harmless and attacker holds 0 tokens. A copycat could copy the registration but there is **$0 immediate value** to steal; worst-case loss is gas (~$0.022). For future `harvest(minOut)`, use `quoteTokenToWeth()` plus slippage floor (never `minOut=0` with nontrivial balance) and private/low-slippage submission; any harvest is atomic and sandwich risk is bounded by the floor.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** Not needed and no verified external lender on chain 4663 — `eth_getCode` at pin: Aave V3 Pool canonical `0xA238Dd80...` **0 B**, Morpho Blue `0xBBBB...` **0 B**, Euler `0x2718...` **0 B**, Uniswap V3 Factory `0x33128a...` **0 B**, Base WETH predeploy `0x4200...` **0 B**; `0xBA12...` has 2,109 B (not a Balancer V2 Vault). The required transient balance comes from Uniswap v4 `PoolManager 0x8366...` itself: `unlock()` -> `take(token, attacker, pmBalance)` -> `sync()` -> repay exact `pmBalance` -> `settle()`. **Fee = 0, capital = 0**; fork-tested live for CARDIP/GTI/GRINCH/FREEZE (attacker token balance returns to 0; totalRegisteredSupply increases by exact borrow).
- **Acquisition-only flashloan:** Not applicable; attacker never needs to own or buy tokens; the transient take is free and non-recourse after repayment.
- **LP/receipt/PT token flashloan:** No receipt/PT token exists for these pools; LP NFT is burned per factory design; not applicable.
- **Flashloan + collateralized loop:** Not applicable; zero collateral and zero debt; no loop economics.
- **Cross-chain/non-atomic variant:** Not needed; exploit is a single atomic tx on one chain. Future fee capture is passive across blocks.
- **Final determination: unnecessary** — required working capital is zero; gas only: measured 457,981 deploy + 130,525 attack + ~2×21k intrinsic + calldata ≈ **~700,000 gas ≈ 0.0000140 ETH ≈ $0.022** (or ~$0.034 for all three targets in one batch).

## 5. Minimum capital and loopability

- **All-in minimum capital:** ~$0.78 from ETH treasury (0.0005 ETH bridge input $0.770 + L1 gas $0.0074 via Relay; receive 0.0004859 ETH, spend ~$0.022 L2 gas); or **$0.022** if ETH already on Robinhood Chain. Well within the $500 budget; capital is not the blocker.
- **Loopability:** **not loopable / no accrual loop.** Registration is one-time per distributor; there is no stake/lock/epoch/reward emission and no time-based accrual. Revenue happens only when third parties trade after registration. `loops=0`, `maturity_days=0`.
- **Cumulative curve (conditional, not guaranteed):** GTI trailing 7-day attacker share $0.551/week ($0.079/day → 63.5 days to $5); 14-day average $0.2736/day (18.3 days) inflated by the 2026-12-20/22 GRINCH spike; 24h pace $0.152/day (33 days). CARDIP/GRINCH/V1/FREEZE contribute $0 at 24h/7d. **Because this is event-driven third-party volume rather than a permissionless time-accruing stream, and expected net now is $0, it cannot satisfy the GO threshold.** Break-even on the ~$0.02 attack gas requires ~$0.02 of captured fees (~0.000013 ETH), i.e., ~0.0009 ETH of GTI volume; break-even on a $0.78 bridge round-trip requires ~$0.81 captured (~0.00053 ETH GTI volume). Wash trading cannot manufacture this profitably (creator+platform+price impact > captured holder share).

## 6. Maximum profit and siblings

- **Optimized max at current state:** **$0** (no unharvested fee-token or unaccounted ETH balance; no live victim trade). Conditional per 0.1 ETH real CARDIP trade: gross $1.516, net ~$1.46; per $1 of trade volume holder fee depends on pool bps (CARDIP 1%, GTI/GRINCH 1.5%, V1 2%, FREEZE 0) × attacker share.
- **Cap:** live exit/volume, not attacker capital: no ability to force volume; only real third-party trades generate fees. Total lifetime old-family holder fees already paid: CARDIP 0.00731 ETH, GTI 0.05988 ETH (V4) + V1 0.03718 ETH, GRINCH 0.02025 ETH; all already accounted/claimed, not available now.

| Sibling target | Chain / address | TVL / liquidity | Est. extractable now | Status / evidence |
|---|---|---|---:|---|
| CARDIP old distributor | 4663 / `0x185598...D525a` | PoolManager 99.94M CARDIP; 24h vol 0 | $0 | Phantom works (99.9989% share); no unharvested delta; last trade 2026-12-04; future 1% fees conditional |
| GTI old distributor | 4663 / `0x7aa29c...3468` | PoolManager 87.50M GTI; 24h vol 0.007512 ETH | $0 | Phantom works (87.59% share); 24h holder fee $0.1735; future 1.5% fees conditional |
| GRINCH old distributor | 4663 / `0x3DdBC1...eC92` | PoolManager 99.77M GRINCH; 24h vol 0 | $0 | Phantom works (99.89% share); zero 7d volume; last trade 2026-12-22 |
| FREEZE old distributor | 4663 / `0xA6722C...8877` | PoolManager 16.67M FREEZE; 24h vol 0.0286 ETH | $0 | holderFeeBps=0 → zero holder revenue despite volume; excluded |
| V1 GTI distributor/curve | 4663 / `0x492e...189C`, curve `0x33Cf...262c` | PoolManager bal 0; curve 592.998M GTI; 24h vol 0 | $0 | PM borrow gives 0; frantic buy/sell fees > future share; dormant since 2026-11-12 |
| AURACAT / SleepTOKEN new family | 4663 / E820 dists `0xc6c1...94a`, `0xD18f...11d` | 4,736 B token + 8,244 B live distributor; 24h vol 0 | $0 | New live-balance accounting; not affected; excluded |
| Ink chain deployment | Ink 57073 / factory `0x53c1...8300` | launchCount 1: token `0x913a...4888` 4,736 B, dist `0xad36...6ad8` 8,244 B | $0 | New live-balance family only; no old 7,666 B snapshot distributor found; not vulnerable |
| Duplicate/overlap check | all 416 `pocs/INDEX.csv` + prior reports | — | — | No overlap with EX-347/addresses; not related to EX-400/401 (fan.fun Keys), EX-371 vs EX-150 (Poolz), or EX-346 (ErgoPad) |

## 7. Timing, locks and maturity

- **Gate:** none for registration (permissionless atomic tx now). For revenue, the only gate is a **future third-party trade** on an old pool — cannot be manufactured profitably or scheduled. No oracle/epoch/keeper/victim-role requirement in the exploit itself.
- **Locks >24h:** none in the exploit; registration is permanent. If waiting for future fees, there is no maturity date or lock; cumulative only reaches $5 if enough external volume recurs (scenario: ~33 days at 24h pace, ~63.5 days at 7d pace, ~18 days at 14d pace — all conditional and non-binding; no dated entitlement).
- **Dated calendar:** T0 (today 2026-12-30) bridge 0.0005 ETH via Relay (~1s) → deploy PhantomSnapshot + attack in 2–3 txs (~1 min) → registration permanent from block T0; no maturity/exit date; harvest/claim only after future trades, then bridge back via Relay (~4s) or canonical 7-day withdrawal. If no third-party trades occur, realized profit stays $0 indefinitely.
- **Shorten/bypass:** none needed; future-volume dependence cannot be shortcut without losing value to fees/price impact.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old distributor immutable source/bytecode verified; phantom sync works; no admin/pause/upgrade | L | M | Verified live codehash/source and fork at latest; preflight codehash check in broadcast script | Low; only pool abandonment/zero volume reduces revenue |
| Market/volume: 4 of 5 old pools zero 24h volume; fees event-driven and tiny; no deterministic stream | H | H | NO-GO; do not spend capital; monitor real volume/fee inflow before reconsidering | High; may stay $0 forever |
| Execution: gas/RPC/nonce/sequencer 12s drop, priority-fee ordering | L | L | Single atomic tx; dry-run and preflight; official RPC; small priority fee | Low; worst-case gas loss ~$0.02 |
| MEV/front-run: copycat sees registration or sandwiches future harvest | L | M | No public mempool; atomic tx; for harvest use quoteTokenToWeth + slippage floor; no immediate value to steal | Low |
| Bridge: Relay/LiFi quote fragility, canonical 7-day challenge, L1 gas | L | L | Live quotes; fallback LiFi/Across/canonical; small 0.0005 ETH amount | Low; ≤$0.03 fee |
| Regulatory/legal: memecoin launchpad fee capture; KYC on CEX fallback; jurisdiction | L | M | No execution (NO-GO); if ever executed, legal review; no securities claim | Medium |
| Counterparty/admin: distributor has no owner; factory/hook settings immutable after launch; PoolManager/factory admins cannot change distributor ledger | L | L | Immutable contracts verified; no privileged calls in path | Low |
| Token behavior: FREEZE holder fee=0; V1 PM balance=0; plain ERC20 transfers return bool | M | M | Excluded FREEZE/V1; preflight requires exact token/dist binding and balance >0 | Low |
| Time/opportunity: capital/time spent waiting on speculative volume | H | M | Classify NO-GO; do not bridge/execute | High |

**Worst-case loss:** on-L2-only execution gas **~$0.022**; if bridging 0.0005 ETH in and back out, fees ~$0.06–$0.09 plus retained ETH recoverable, so worst-case net loss **<$0.10**. No principal/token exposure and no lock.

## 9. Execution package

- `broadcast/README.md` — commands, addresses, expected output, abort/preflight, explorer links, private-mempool route, cross-chain routes, rollback.
- `broadcast/run.sh` — default dry-run (dummy key 1, local simulation, no tx); `--broadcast` requires `CONFIRM_BROADCAST=YES` + `ALLOW_NOGO_EX347=YES` + `PRIVATE_KEY` env (never printed).
- `broadcast/submit.sh` — explicit double-confirmation broadcast entrypoint.
- `broadcast/script/EtherSharePhantom.s.sol` — Foundry script + `PhantomSnapshot` contract; verifies chain 4663, WETH/PoolManager code, target bindings + old distributor codehashes; dry-run simulates CARDIP/GTI/GRINCH registration and logs live delta; confirmed path deploys + attacks.
- `broadcast/foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted).
- `broadcast/unsigned_txs.json` — deploy bytecode (1,861 B) + 3 attack calldata templates, chainId 4663.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-347-ether-share-stale-snapshot/broadcast
  export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
  ./run.sh                # dry-run; no key, no tx sent
  ```
  Expected: logs CARDIP share 9999 bps, GTI 8758 bps, GRINCH 9989 bps, `unaccountedEthDelta 0`, `attackerTokenBalanceAfter 0`, `DRY-RUN COMPLETE`. Abort conditions: wrong chain, missing code, binding mismatch, codehash changed. Broadcast condition (not recommended, NO-GO): `CONFIRM_BROADCAST=YES ALLOW_NOGO_EX347=YES PRIVATE_KEY=... ./submit.sh --broadcast`.
- Fork evidence: `evidence/poc_fresh.log` (original PoC pass at latest) and `evidence/extended_fork.log` (all 5 old distributors + negative controls). Rollback: if deploy succeeds and an attack call reverts, no tokens were moved; skip target; no approvals to revoke; worst-case loss gas ~$0.02.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The phantom-snapshot vulnerability is genuine and fork-reproven, and the attack is free (zero capital, zero flashloan fee). But at the fresh pin it yields **$0 now**: all old distributors have 0 fee-token balance, ETH balance == `lastAccountedBalance`, `harvest(0)` returns 0, and new `sync()` cannot claim historical rewards. The only upside is future third-party fee flow: live 24h holder fees across old pools are $0.1735 (GTI only), giving attacker pace **$0.152/day**; trailing 7-day pace $0.079/day; 3 of 5 pools have zero volume, FREEZE holder fee is 0 and V1 has no PoolManager balance. The stream is event-driven, not time-accruing; there is no lock/maturity and no permissionless way to manufacture volume profitably (wash trading loses non-holder fees + price impact). Expected net now $0 < $5 threshold; all-in min capital $0.78 (or $0.022 on L2). **Single blocking fact:** zero unharvested fee delta / no guaranteed or present fee inflow. **What would flip the verdict:** observed real ongoing third-party trading generating ≥ ~$5 net captured holder fees within a defined window (e.g., ≥0.00325 ETH/day holder fee to attacker, ~0.0037 ETH/day total GTI holder fees at 87.6% share, verified on-chain), or any unaccounted token/ETH fee balance ≥ $5 harvestable at pin. Dossier errors to carry forward: (1) "existing unharvested fees can also be harvested" is false; (2) $2.95 per 0.1 ETH trade uses $3,000/ETH, live is $1.52 gross; (3) rounding/claim of positive executable-now profit is wrong. Confidence HIGH: live state, codehash/source, fork simulation and economics verified; only future volume (not needed for the NO-GO) is uncertain.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw RPC state at block **149547922**: block header, chain id, gas, code bytes/hashes, all `eth_call` values for 7 tokens/distributors, factory `launchCount`/`launches`, hook pool configs, `/api/prices`, fee-trace API snapshot.
- `evidence/live_state_decoded.json` — decoded table of balances/shares/supply/hook params/factory launches.
- `evidence/poc_fresh.log` — original PoC fork test at latest (ts `1798603976`, L2 block 149538358): PASS, 984,601,666,357,963 wei claim, share 9999 bps, gas 1,721,881.
- `evidence/extended_fork.log` + `evidence/Extended.t.sol` — fresh fork at latest (ts `1798604502`): negative plain-sync control, deploy/attack gas, all 5 old distributors, harvestNowWei=0, attacker token balance 0.
- `evidence/broadcast_dryrun.log` — exact dry-run output of `broadcast/run.sh` (no tx sent).
- `evidence/calculations.json` / `calculations.md` — all arithmetic, bridge/min-capital, per-trade, cumulative fee curve.
- `evidence/fee_stream_history.json` — 1/7/14/30-day volume & holder-fee windows per token from fee-trace API.
- `evidence/bridge_quotes.json` — live Relay + LiFi/Across quotes for 1→4663 and 4663→1 (0.0005 and 0.01 ETH).
- `evidence/lender_code_checks.json` — flashloan provider `eth_getCode` proofs on chain 4663.
- `evidence/siblings.json`, `evidence/ink_sibling_check.json`, `evidence/duplicate_check.json` — sibling / cross-chain / duplicate search results.
- `evidence/source/LaunchpadRewardsDistributor.sol` + `evidence/source_notes.md` — verified source at commit `e28e8b7`, codehash/selector evidence.
- `evidence/negative_controls.md`, `evidence/unverified.md` — controls and UNVERIFIED items: archive RPC unavailable for older block tags (fork run at latest), Blockscout API 403 (source via GitHub + codehash), Across API 404 (Relay/LiFi used), off-chain fee-trace volume data, Ink search limited to factory/launch/code-size.
