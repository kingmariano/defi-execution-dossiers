# EX-132 — PFWA Markets — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:50:03Z (Robinhood Chain L2 block 145911552, hash `0x17f6eeba9adb344916860e633e27815ed788a83a99bb931865571b1a73a8ab53`)
**Dossier:** `extractables/conditional/EX-132-pfwa-markets-legacy-zero-cost-no.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The zero-cost mint bug is real and live: legacy factory `0xFd8c...` market 0 is unresolved,
expired 2026-09-01 and past its 2-day grace; YES holds **941,718,365,738,548 wei = 0.000941718365738548 ETH**
and NO has totalSupply 0; `costToBuy(1)=0` so `NO.buy(1)` with `msg.value=0` mints 1 wei NO, and a
permissioned `resolveMarket(0,1)` followed by `claimWinnings()` pays the entire YES pool. **However
resolution is gated to the protocol owner (`0x4209...`) or relayer (`0x4f77...`)**: an unprivileged
caller reverts, there is no permissionless trigger/time unlock, and the profit even if the resolver
acts is only **$1.42 net** after conservative gas and the Robinhood→Ethereum bridge — **below the $5
GO floor**. Expected net now without the privileged resolver is **$0**; max gross if resolver acts is
**$1.45**. Verdict **NO-GO** (`no_go`); complete guarded audit package included.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Robinhood Chain chain id **4663**, L2 block **145911552**
  (`0x17f6eeba9adb344916860e633e27815ed788a83a99bb931865571b1a73a8ab53`), timestamp
  **1798145403 = 2026-12-24T20:50:03Z**, baseFee **20,076,000 wei** (0.020076 gwei), gasPrice
  **20,008,000 wei** (raw `evidence/pinned_state.json`, `evidence/raw_rpc.json`).
  (On Arbitrum Nitro, EVM `block.number` inside contracts reports the L1 height ~26,702,8xx,
  while the L2 height is 145,911,552; our fork test logged EVM `block.number` 26,702,850 at live
  timestamp 1798146943.)
- **Dossier pin:** block 145046917 (timestamp 1798047974, 2026-12-23 17:46 UTC). Live state at
  145911552 (and at fork test live state 20 min later) is **identical** for the target.
- **Deployed code (live):** legacy factory `0xFd8c213013144922Ed0f9Bc29195DE20a1Fd0D57`
  15,325 B keccak `0x76ba0150ff6600cb416841f53e16ccef91c3a4212e1e73255f1a30873d1234f8`;
  implementation `0x5d7280c76D1497af55dAf71D48C84fA429Bc3aaa` 10,641 B
  `0xaffe770252b633d29b7728bceb8bcd7f5fa1bb2ef3ab1ca0fdd0e706f471a18f`; YES/NO tokens are
  45-byte EIP-1167 clones (both hash `0xcc983f097211159d67733f8cf79f9e87abbe2f316c693480802cfd426737e786`)
  pointing exactly to implementation `0x5d7280...`; no EIP-1967 impl/admin slots nonzero on
  factory or clone tokens. Owner `0x4209...` and platform have 23-byte delegated code; relayer
  `0x4f77...` is an EOA.
- **Exact bug path verified live:**
  1. `getMarket(0)` = CUSTOM type 2, expirationTime **1788303260** (2026-09-01 22:54:20 UTC),
     resolved **false**, creator owner `0x4209...`, winningOption 0, optionCount 2; grace
     `postExpirationGrace()=172800`; overdue since `1788476060` (**~112 days** at pin).
  2. Option tokens `[0x86F1895b12211F2385F128c5F99E46d2223C057F (YES), 0x507C5052E5493746Fac99b2b8E74371B02d50800 (NO)]`.
     YES `totalSupply=249,563,812,994,953,333,332`, ETH balance **941,718,365,738,548**; NO
     `totalSupply=0`, ETH balance 0; both `marketResolved=false`, `fixedRedemptionPrice=0`;
     factory `marketBonusPot(0)=0`, `totalBonusPotLocked=0`.
  3. `NO.costToBuy(1)=0` and `costToBuyWithFee(1)=0`; `NO.buy(1)` with value 0 simulates OK and
     fork test mints 1 wei NO; `costToBuy(10,000,000)=0` (rounding floor below 33.3M wei).
  4. `resolveMarket(0,1)` from arbitrary `0x...bEEF` **reverts**; from relayer **succeeds**; from
     owner **succeeds** (eth_call at pin). Fork test: relayer resolves, `fixedRedemptionPrice =
     941718365738548e18`, `claimWinnings()` pays exactly `941,718,365,738,548 wei`.
  5. A fork test with `receiver = random` on `claimWinnings()` before resolution reverts; a second
     random-resolve attempt reverts. `tradingActive` getter not exposed, but zero-cost behavior
     proven via `costToBuy` and the fork mint.
- **Live fork proof (`evidence/fork_test.log`, 3/3 PASS at live state ts 1798146943):**
  `test_poc_fresh_pin_and_controls`, `testFuzz_zeroCostNoMint` (1,000 runs),
  `test_owner_can_also_resolve`; logs `yes_pool_wei 941718365738548`,
  `unprivileged_resolve REVERTED`, `buy_1wei_internal_gas 141083`, `claim_before_resolve REVERTED`,
  `claim_internal_gas 62872`, `attacker_gain_wei 941718365738548`.
- **Full market scan (`evidence/full_market_scan.json`, 288 markets at block 145903696–145924k):**
  legacy factory 2 markets, v2a 1, v1 92, v2 193. Only legacy market 0 is unresolved+expired with a
  one-sided zero-supply pool. v1 markets 79/80 hold expired unresolved pools 0.00836056 + 0.00287953
  ETH but both sides have huge supply and `buy(1)` **reverts** post-expiry; v2 markets 51/181/183/186
  hold 0.0178678 ETH but are unresolved and **not yet past grace** (future expiry Dec 27–28, both
  sides have supply; resolver also unauthorised for random caller). See §6.
- **Difference table (dossier vs live):**

| Item | Dossier claim (block 145046917) | Live observation (block 145911552 / fork) | Difference |
|---|---|---|---|
| Market0 resolved / expiry | false / 1788303260 | false / 1788303260 | unchanged |
| YES pool / supply | 941,718,365,738,548 / 249,563,812,994,953,333,332 | identical | unchanged |
| NO supply / costToBuy(1) | 0 / 0 | 0 / 0 | unchanged |
| Resolver auth | owner or relayer only | random reverts; owner/relayer OK | unchanged (privileged gate) |
| Gas estimate | ~120k-180k for buy+claim | live buy estimate 143,242; claim internal 62,872 => ~233k total | dossier understated by ~30–90k; still only ~$0.007 |
| Profit | ~$1.41 (ETH $1505) | gross $1.4507; net after gas/bridge **$1.4204** at ETH $1540.48 | price move; still <$5 |
| Resolution outcome NO | GeckoTerminal historical OHLCV assertion | **not independently re-queried** (external data) | marked UNVERIFIED; not needed for NO-GO because gate + <$5 |
| Siblings | v1 79/80 0.011236 ETH; v2 51/181/183/186 0.018 ETH | scan confirms exact pools; v1 buy reverts, v2 future expiry and resolver-gated | no better sibling |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** Across v3 native ETH (zero token address):
  Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood SpokePool
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978`. Live quote 0.0005 ETH: fee
  **4,629,079,902,924 wei = 0.000004629080 ETH** ($0.00713), output 0.000495370920097076 ETH,
  fill **2 s**, min deposit `0.000323496871785249 ETH` (~$0.498), max instant 128,390.55 ETH.
  Fallbacks: canonical Arbitrum bridge for Robinhood Chain (Nitro) — Ethereum Delayed Inbox
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()`, L1 Bridge
  `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, ~10 min, L1 gas only (~$0.01); CEX withdrawal
  (KYC/custody risk). Gas token is native ETH; acquired directly by the bridge.
- **Robinhood Chain → ETH treasury:** Across native ETH Robinhood SpokePool
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978` → Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. Live quote 0.000941718365738548 ETH: fee
  **15,057,679,143,207 wei = 0.000015057679 ETH (1.599%)**, output
  **0.000926660686595341 ETH**, fill **6 s**, min deposit 0.000323496871785249 ETH. Fallbacks:
  canonical Arbitrum withdrawal via Robinhood Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`
  (7-day challenge + L1 claim gas); Across USDG→Ethereum USDC only if the ETH profit is first
  swapped (not needed; native ETH route is direct); CEX. **Net repatriated:** gross $1.4507 − gas
  $0.0071 − exit bridge fee ~1.6% ($0.023) ⇒ **≈$1.42** (also ≈$1.42 after entry fee/min float).
- **Funding gas token:** min deposit 0.000323497 ETH (~$0.50) leaves ~0.000319 ETH on Robinhood,
  far more than the ~0.0000047 ETH gas needed; leftover can be bridged back with profit.

## 3. Private mempool / front-running

- **Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and no public pending-tx
  mempool / no known Flashbots Protect, MEV Blocker, bloXroute, Merkle or Titan private relay.**
  Submit through the official sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted
  private RPC; FIFO ordering. Broadcast package exposes `BROADCAST_RPC_URL` and README notes no
  private relay exists; `cast send --rpc-url "$BROADCAST_RPC_URL"`.
- **Copycat analysis:** the buy transaction is public only to the sequencer/provider; a copycat
  that sees it and mints 1 wei NO first would make winningSupply=2 and halve the eventual 1-wei
  claim payout (attacker still loses nothing but gas). More importantly the resolver gate is the
  dominant risk: any NO dust holder before resolution can capture pro-rata pool; a resolver
  EOA/relayer could even mint its own NO to capture it. Mitigation: private RPC, buy early, but
  cannot eliminate privileged resolver/race risk — another reason NO-GO.

## 4. Flashloan feasibility

| Hypothesis tested | Provider / asset / fee / repayment | Math / proof | Result |
|---|---|---|---|
| 1. Atomic flashloan of required asset | Required principal = **0 wei** (`NO.costToBuy(1)=0`, `costToBuyWithFee(1)=0`; `buy(1)` with msg.value 0 mints 1 wei NO). No Robinhood flashloan provider verified or needed; any positive loan would require repayment from the 0.0009417 ETH payout plus a fee and cannot unlock the resolver | Borrow 0: amount 0, fee 0, repay 0. Positive loan (e.g. 0.001 ETH) would repay 0.001+fee from $1.45 gross, reducing already <$5 net; no liquidity provider verified on chain | **Unnecessary** (required borrow 0) |
| 2. Acquisition-only flashloan | Token acquired by direct `NO.buy(1)` with 0 value; acquisition cost 0 | No market purchase/AMM swap; 1 wei NO costs 0; max useful amount for full pool is exactly 1 wei (any larger winningSupply reduces attacker payout) | **Unnecessary** |
| 3. LP/receipt/PT token flashloan | Option tokens are EIP-1167 clones with no LP/receipt/PT wrapper; not listed on any lender | No venue exists at pin | **Not applicable** |
| 4. Flashloan + collateralized loop | No lending collateral market for NO dust; no loop / repeated payout (one-shot legacy market) | `fixedRedemptionPrice = totalETH*1e18/winningSupply`; holding 1 wei wins whole pool only once; after resolution market one-shot | **Impossible/unnecessary** |
| 5. Cross-chain / non-atomic substitute | Exploit requires resolver action between buy and claim (non-atomic across time); attacker only funds gas ETH via Across (min 0.0003235 ETH, ~2 s) | Attacker capital outlay 0 wei principal; min gas float ~$0.50 bridge; flashloan cannot bypass resolver gate or time delay | **Non-atomic gate; own gas float only** |

**Final determination: unnecessary / gate impossible to bypass with flashloan.**
`flashloan_feasible=false`, provider `"none needed — required principal 0 wei; no Robinhood lender used; flashloan cannot bypass owner/relayer resolution gate"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0 principal + gas ~230,000 × 20,076,000 wei = **0.000004617 ETH
  ($0.0071)** + Across minimum deposit `0.000323497 ETH` + entry fee ~`0.000004629 ETH` =
  **~0.0003327 ETH ≈ $0.51** (leftover gas float recoverable). Fits $500 comfortably.
- **Loopability:** **false, loops=0**. One-shot legacy market: after resolution NO winningSupply
  is fixed; cannot replay. If unresolved and never resolved, no payout; if resolved YES, NO pays 0.
  Binding constraint: privileged resolver action, not capital. A second market/claim would require
  a different market and new resolution.

## 6. Maximum profit and siblings

- **Maximum extractable:** gross payout **941,718,365,738,548 wei = 0.000941718365738548 ETH =
  $1.4507** (at Chainlink ETH $1,540.48; live DefiLlama $1,542.47 changes <0.2%); **net after
  gas + bridge ≈ $1.4204**, short of $5 by **$3.58**. With no resolver action, expected net = $0
  (attacker spends only gas; 0 principal at risk).
- **Sibling table (live 288-market scan + `siblings_negative_checks.json`):**

| Target | Chain | Address / factory | Pool / supply | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| PFWA legacy market 0 (primary) | Robinhood | factory `0xFd8c...`, NO `0x507c...` | YES 0.000941718 ETH, NO supply 0 | **$1.42 net** if resolver resolves NO | live; resolver-gated (owner/relayer) | `pinned_state.json`, `fork_test.log` |
| PFWA legacy market 1 | Robinhood | factory `0xFd8c...` market1 | 0 ETH, both supply 0 | $0 | unresolved, expiry 1788743743, empty | `siblings_negative_checks.json` |
| PFWA v1 markets 79, 80 | Robinhood | factory `0x2502aB...` | pools 0.00836056 + 0.00287953 ETH | $0 | expired unresolved, `buy(1)` reverts, both sides supply ~428/610 and ~254/356 tokens, unauthorized resolve reverts | `full_market_scan.json`, `siblings_negative_checks.json` |
| PFWA v2 markets 51,181,183,186 | Robinhood | factory `0x7B38...` | pools 0.01336785 + 3×0.0015 ETH = 0.0178678 ETH | ~$0 immediate | expiry 1798357363–1798470479 (future, Dec 27–28), grace 7200s; both sides large supply; resolver unauthorized | `full_market_scan.json` |
| PFWA v2a market 0 | Robinhood | factory `0x5a6b79...` | 0 ETH, supply 0 | $0 | empty | `full_market_scan.json` |
| Other PFWA dossiers | Robinhood | EX-185 PFWA Sherwood | different protocol/contracts (`0x097A...` arena) | n/a | no overlap | `overlap_check.txt` |
| Other chains | — | — | no PFWA Markets factory found outside Robinhood Chain | $0 | none found | `overlap_check.txt` |
- **Overlap/duplicates:** only EX-132 and EX-185 mention PFWA; EX-185 is Sherwood arena and
  distinct addresses; no duplicate across 223 INDEX entries/prior reports.

## 7. Timing, locks and maturity

- **Gate:** `resolveMarket(0,1)` is callable only by owner `0x4209...` or relayer `0x4f77...`
  (random caller reverts). Market expired 2026-09-01 22:54:20 UTC; grace ended 2026-09-03 22:54:20
  UTC; already **~112 days overdue** at pin. **Cannot be manufactured permissionlessly** and no
  next scheduled event/keeper is guaranteed. No unprivileged maturity date exists.
- **Dated calendar (hypothetical):** T0 now → Across ETH→Robinhood ~2 s → `NO.buy(1)` with 0 ETH
  (one tx, ~143k gas) → **wait indefinitely for owner/relayer resolver** (overdue 112 days already;
  resolver never called in months) → after resolution, `NO.claimWinnings()` (~63k internal gas) →
  Across native ETH Robinhood→Ethereum ~6 s. Attacker risk capital = gas only; if resolved YES,
  claim reverts / pays 0 and attacker loses ~$0.007 gas. No lock >24 h in the unprivileged steps,
  but the economic trigger is gated and non-manufacturable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/factory upgrade or pause | L | M | Fresh pin codehashes/impl clone target match; market expired; no admin slot on factory/tokens; preflight abort on change | Factory owner could upgrade behavior/implementation? No proxy found; codehash checked |
| Smart contract: zero-cost mint rounding changed | L | H | Live `costToBuy(1)=0`, fork mint PASS, fuzz 1,000 runs; preflight abort if cost !=0 | None observed |
| Resolver liveness/privilege: owner/relayer never resolves or resolves YES | H | H | Cannot control or force; expected net now $0; monitor; do not broadcast | **Decisive NO-GO blocker** |
| Outcome/oracle data (GeckoTerminal historical INJOH FDV) | M | M | Dossier external data says NO; not re-queried (UNVERIFIED); NO dust costs 0 so if YES only gas lost | Resolution outcome could differ; no principal at risk |
| Market/race: another actor mints NO 1 wei first | M | M | Buy early; but anyone can front-run; if winningSupply>1 attacker's 1 wei share is diluted | Dust race can erase payout |
| Execution: RPC/gas/revert | L | L | Preflight state checks, chain-id/signer checks, dry-run default, NO-GO override gate | Gas loss ~$0.007 |
| MEV/front-running: no private mempool on Robinhood | M | M | Sequencer/trusted private RPC; tx atomic buy/claim; no public mempool | Sequencer/provider sees tx; copycat can dilute NO |
| Bridge: Across/canonical delay or fee | L | M | Across quote 2–6 s, min/max verified; canonical fallback ~10 min/7-day outbox | Funds could stick; small $0.50 float |
| Regulatory/legal: prediction market/gambling/sanctions | M | M | Do not execute; lawful venue/jurisdiction; small value | Regulatory risk dominates marginal $1.42 gain |
| Counterparty/admin: owner/relayer EOA keys control resolution | H | H | No mitigation available without privileged role; package requires explicit NO-GO override | Absolute gate |
| Worst-case loss | L | M | Buy costs 0; if resolved YES only ~$0.007 gas lost; bridged gas float ~$0.50 recoverable | Max loss ~$0.51 float if bridge/recovery fails; no principal |

## 9. Execution package

Files in `broadcast/`: `README.md` (commands/env names/addresses/expected output/abort/explorer/
bridge/private-mempool/rollback), `src/PfwaClaim.sol` (interfaces), `script/Execute.s.sol`
(preflight checks and `status`/`buy`/`claim`; env-only `PRIVATE_KEY`/`RPC_URL`), `test/PfwaFork.t.sol`
(3 tests incl. 1,000-run fuzz + owner/relayer + negative controls), `run.sh` (dry-run default,
preflight, confirm gates including `CONFIRM_NO_GO_OVERRIDE=YES`), `submit.sh` (delegates to
`run.sh --broadcast`), `unsigned_tx.json` (buy/resolve/claim templates, no keys), `calldata.txt`,
`foundry.toml` (temp `/tmp` out/cache/broadcast; vendored `lib/forge-std` unlisted).
Exact commands:
```bash
cd execution-campaign/reports/EX-132-pfwa-markets-legacy-zero-cost-no/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or trusted RPC; env only
./run.sh --dry-run                                         # preflight + 3 fork tests + simulated buy(1)
# Broadcast is NOT recommended (NO-GO); if auditing anyway:
export PRIVATE_KEY="<env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX132"
export CONFIRM_NO_GO_OVERRIDE="YES"
ACTION=buy ./run.sh --broadcast                            # 0-value buy(1), requires private/trusted RPC
# after a permissioned owner/relayer resolves market 0 to NO:
ACTION=claim ./run.sh --broadcast                          # only works if marketResolved=true and NO balance>=1
```
Expected dry-run output (`evidence/broadcast_dryrun.log`): preflight logs
`EX132-market-resolved false`, `EX132-yes-pool-wei 941718365738548`, `EX132-no-supply 0`,
`EX132-no-costToBuy1 0`, `EX132-no-costToBuyWithFee1 0`, `EX132-STATUS_OK`; fork tests 3/3 PASS
(1,000-run fuzz) with `attacker_gain_wei 941718365738548`; simulated buy logs
`EX132-buy-minted-1wei-NO`. Abort conditions: chain id ≠4663; codehash mismatch; owner/relayer/
grace/market/token/pool/supply/fixed price changed; not past grace; costToBuy(1)≠0; for `buy`,
NO supply !=0 or sender already holds NO; for `claim`, market not resolved or no NO balance;
missing env confirmations (NO-GO override); gas price >1 gwei; signer balance <0.0001 ETH.
`evidence/broadcast_gate_abort.log` records guard failures. Private-mempool: no public mempool/
private relay on Robinhood Nitro; submit through sequencer/trusted RPC. Rollback/exit: if buy(1)
lands, only gas/0-wei position is at risk; if market resolves YES, claim reverts and attacker
simply abandons the dust position (no principal); if bridge fails, gas float remains recoverable.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Two independent decisive blockers: **(1) privileged resolver gate:**
`resolveMarket(0,1)` reverts for any unprivileged caller and only the protocol owner `0x4209...` or
relayer `0x4f77...` can trigger the payout; the market has been unresolved for ~112 days past grace
and there is no permissionless way to manufacture resolution, so this is not `triggerable_conditional`.
**(2) Profit below threshold:** even if the resolver acts and resolves NO, net after gas and bridge
is **$1.42**, which is **$3.58 below the $5 GO floor** (gross $1.45). Minimum capital is only ~$0.51
and fits $500, and the bug itself is real and live (fork PASS 3/3), but the capital/trigger verdict
is no-go. **What would change the verdict:** a permissionless resolution function (or a resolver
commitment / proof that owner/relayer will resolve) combined with a larger one-sided unresolved pool
≥ ~$5.3 gross (e.g., a future expired v2 market with zero-supply side and permissionless resolution);
none exists in the 288-market live scan (v2 51/181/183/186 have both sides supplied and expire
Dec 27–28, 2026, grace 7200s, and remain resolver-gated). Parent caveats: external GeckoTerminal
outcome data not re-queried (UNVERIFIED); v2 future expiry could be monitored as a sibling only after
expiry+grace if some side still has zero supply (currently all have both sides supplied).

## 11. Evidence index

- `evidence/pinned_state.json` — block 145911552 header/code/clones/factory/market/token states/sims/estimateGas; raw calls `evidence/raw_rpc.json`.
- `evidence/fork_test.sol`, `evidence/fork_test.log` — 3/3 PASS live fork tests (controls, 1,000-run fuzz, owner/relayer resolve).
- `evidence/full_market_scan.json` — 288 markets across 4 factories with expiry/resolved/options/supply/ETH.
- `evidence/siblings_negative_checks.json` — v1 79/80 buy revert + unauthorized resolve; v2 51/181/183/186 future/unauthorized resolve; legacy market1 empty.
- `evidence/siblings.json` — summary of unresolved pools/gates.
- `evidence/calculations.json`, `evidence/calculations.md` — exact gross/gas/bridge/net/min-cap arithmetic.
- `evidence/bridge_quotes.json` — live Across quotes (ETH Base/Robinhood and USDC).
- `evidence/price_sources.json` — Chainlink Base $1,540.48 at pin; live DefiLlama $1,542.47 / CoinGecko $1,542.98.
- `evidence/overlap_check.txt` — duplicate scan over 223 dossiers/prior reports.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_gate_abort.log` — dry-run/guard logs.
- `broadcast/` — complete guarded audit package (NO-GO override gated).
- **UNVERIFIED:** external GeckoTerminal INJOH historical OHLCV outcome data (dossier source) not re-queried; future v2 expiry behavior after Dec 27–28 2026.
