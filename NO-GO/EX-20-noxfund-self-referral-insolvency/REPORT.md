# EX-20 — NoxFund — BNB Smart Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T01:20Z / BSC block 140737661
**Dossier:** `extractables/conditional/EX-20-noxfund-self-referral-insolvency.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

NoxFund (`0x433830E36585bdACC840E1caB419C4211bBf13f5`) is an ownerless immutable BSC Ponzi
paying 1.5%/day ROI, 20% 7-level referral instantly, 5% deposit fee, and returning
principal after a 45-day lock from a single USDT pool. Deployed bytecode is unchanged
(10,424 B, hash `0x1c3f2083…`), 32 selectors match the verified ABI exactly (no
owner/admin/pause/upgrade), and the dossier PoC reproduces exactly at dossier pin
140611880: +254,655.513445 USDT on 291,048.84 USDT initial capital. At live pin
**140737661** the same 8-address self-referral path still works in a frozen-state fork:
max big deposit `278,664.959026 USDT` + 7 USDT setup yields **+243,825.739148 USDT**
(PoC-only) / **+243,837.464148 USDT** if setup principals are also claimed; 45-day
maturity `2027-02-05T00:34:22Z`. **However**, the pool is **actively draining**:
balance fell from `269,808.19` to `258,272.76 USDT` in 15.73 h (**−17,598.9 USDT/day**
net; −11,535.44 USDT), outstanding principal claims `769,355.17` + pending referrals
`498.42` vs assets `258,272.76` (deficit **511,580.83 USDT**; claims 2.98× assets). A
45-day deposit of any size can recover principal only if net outflow ≤ `A/45 =
5,728.3 USDT/day` (current 17,598.9/day = 3.07×; 21-day average 10,244.6/day = 1.79×).
Expected recovery before maturity is negative unless a large new deposit wave reverses
the outflow. Together with max-path capital **$279.6k >> $500**, the verdict is **NO-GO**.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** NoxFund, BNB Smart Chain (chain id 56), contract
  `0x433830E36585bdACC840E1caB419C4211bBf13f5`, USDT `0x55d398326f99059fF775485246999027B3197955`
  (18 decimals), fee recipient `0xC9Bdfe5597e9030114860059045f3893DE84a1F6`. Deployed code
  identical at dossier pin 140611880 and live pin 140737661: size 10,424 B, keccak
  `0x1c3f2083944a99cdbf933888721f499b287c2e69e740e5d79635400c4ee48d1b`; verified source
  `evidence/NoxFund.verified.sol`, ABI `evidence/NoxFund.verified.abi.json`. Selector scan
  matches all 32 ABI functions exactly — no owner/admin/pause/upgrade/delegatecall path.
- **Exact bug path:** `deposit(uint256,address)` (`0x6e553f65`) rejects direct
  self-referral (`msg.sender != _ref`) and cycles (`_chainContains`), but allows a chain of
  distinct attacker-controlled addresses. Seven fresh addresses (actors 0..6) each deposit
  1 USDT (1e18) referring to the previous actor (first with ref 0), making all seven
  active depositors; actor 7 deposits `bigAmount` referring to actor6. `_payReferrals`
  credits L1..L7 8%/4%/3%/2%/1.5%/1%/0.5% = **20% of the deposit** to the seven attacker
  uplines, withdrawable immediately via `withdrawReferral()`; the 5% deposit fee
  (`500/10000`) goes to the fee recipient; after 45 days (`LOCK_PERIOD = 45 days`,
  `3,888,000 s`) `withdrawPrincipal(0)` returns principal plus 67.5% promised ROI
  (`45 × 1.5%`) if the pool has `available >= principal + ROI`, paying principal only and
  preserving ROI otherwise. Every payout comes from the single pooled USDT balance; there
  is no yield source, share token, or admin rescue.
- **Live state read (pinned block 140737661, 2026-12-22T00:34:22Z,
  hash `0x652ce977…`):** `contractInfo() =
  (balance 258,272.756113755438255769, available 257,774.337099152149864856,
  totalPendingReferrals 498.419014603288390913, globalDeposited 786,401.412033118694533162,
  globalWithdrawnROI 316,459.467431956439360939,
  globalWithdrawnPrincipal 17,046.245475, totalParticipants 2,108)`; fee recipient USDT
  `7.348358705934726656`; NoxFund native BNB 0; outstanding principal =
  `769,355.166558118694533162`; total liabilities = `769,853.585572721982924075`; deficit = **`511,580.829458966544668306 USDT`**; liabilities 2.98× assets.
  `getConstants() = (150, 3888000, 500, 0xC9Bd…a1F6, 365, 1e18, 200, 0x55d3…7955,
  800,400,300,200,150,100,50)` — unchanged from source. Sibling
  `0x6e1ae65aea61538fe589731ae0f8da38c84b18dc` has 0 USDT/0 BNB, deployer nonce 51.
  Post-pin drift check at block 140742544 (01:12Z) shows balance further down to
  `258,209.64` — decline continued after the pin.
- **Is the bug still present / path reachable?** Yes. Fork at 140737661 passes full
  `enter → referral → warp 45d → withdrawPrincipal` with profit matching formula; fork at
  140611880 reproduces dossier exactly (profit `254,655.513445437507762897 USDT`). No
  pause/owner/KYC; permissionless.

### Difference table — dossier vs live

| Item | Dossier claim (pin 140611880) | Live observation (pin 140737661) | Difference |
|---|---|---|---|
| NoxFund bytecode | 10,424 B, hash `0x1c3f2083…` | identical size/hash | none |
| USDT balance / TVL | 269,808.193687659577498478 | 258,272.756113755438255769 | **−11,535.437573904139242709 (−4.28%)** |
| Available balance | 269,222.955642319651063639 | 257,774.337099152149864856 | −11,448.6185431675 |
| Pending referrals | 585.238045339926434839 | 498.419014603288390913 | −86.8190307366 |
| globalDeposited | 785,169.965452967021710062 | 786,401.412033118694533162 | +1,231.4465801517 |
| globalWithdrawnROI | 308,674.711512675183544830 | 316,459.467431956439360939 | +7,784.7559192813 |
| globalWithdrawnPrincipal | 12,458.275416 | 17,046.245475 | +4,587.970059 |
| Participants | 2,104 | 2,108 | +4 |
| Outstanding principal | 772,711.690036967021710062 | 769,355.166558118694533162 | −3,356.5234788483 |
| Deficit (liabilities−assets) | 503,488.734394647370646423 | **511,580.829458966544668306** | deficit **+8,092.095064319** |
| Fee recipient USDT | derived 227.6615204682 | 7.3483587059 | recipient withdrew fees |
| Max PoC | 291,048.84 capital → **254,655.513445 USDT** at 45d | `278,664.959026` + 7 setup → **243,825.739148 USDT** (PoC) / **243,837.464148** package | −10,829.77 at lower pool; still positive frozen-state |
| Principal lock | 45 days | unchanged 3,888,000 s; same-timestamp +45d required | none |
| Pool trajectory | "other depositors may withdraw before day 45" (not quantified) | 15.73h: ROI 7,784.76 + principal 4,587.97 + referrals 332.59 − net deposits 1,169.87 = **−11,535.44 = −17,598.9 USDT/day**; Dec1→Dec21 average −10,244.6/day | **decisive conflict**: dossier assumed no withdrawal during 45d; live outflow > breakeven 5,728.3/day |

## 2. Cross-chain funding and repatriation (ETH treasury)

All quotes captured live 2026-12-22 via deBridge DLN public quote API
(`evidence/bridge_quotes.json`):
- **ETH/USDT → BSC USDT (funding):** deBridge DLN `Ethereum USDT -> BSC USDT`:
  278,700 USDT input → `277,776.340440597807387631` BSC USDT (fee ~**$923.66** =
  0.331%, `approximateFulfillmentDelay` 75 min); 1,000 USDT → `996.693726619095084533`
  BSC USDT (fee ~$3.31, 3 min). To deliver the live-pin `278,671.959 USDT` required
  balance, input ≈ **279,598.60 USDT** (bridge fee ≈ **$926.64**). If treasury holds ETH,
  swap ETH→USDT on Ethereum (Uniswap v3 ~5 bp + gas; direct deBridge 187 ETH → BSC USDT
  quote output `275,434.243780190709285383 USDT`, ETA 75 min, includes route slippage
  ~0.8%). Minimum: 1,000 USDT works; small $20 USDT round-trip works (~$0.05 fee).
  Fallbacks: Binance CEX USDT/ETH deposit → BSC BEP20 withdrawal (KYC, minutes, low fee);
  Stargate V2/LayerZero; canonical BSC bridge (Binance Bridge legacy).
- **BSC USDT → Ethereum (repatriation):** deBridge DLN `BSC USDT -> Ethereum USDC`:
  278,700 USDT → `277,999.957487` ETH USDC (fee **$700.04** = 0.251%, ETA 57 min);
  100 USDT → `99.750339` ETH USDC (fee $0.25, ETA 12 min); 20 USDT → `19.950101` ETH
  USDC (fee $0.05, ETA 12 min). BSC USDT → Ethereum USDT: 278,700 → `278,029.413152`
  ETH USDT (fee $670.59, ETA 57 min; efficiency 0.9975933). For the frozen-state max
  final balance `522,509.423 BSC USDT`, output ≈ `521,252.20` ETH USDT (fee ≈
  **$1,257.4**). Fallbacks: Binance USDT BEP20 deposit → ERC20 withdrawal (KYC, minutes,
  ~$1-5), Stargate V2/LayerZero, or hold USDT on BSC (treasury not ETH).
- **Gas token (BNB):** deBridge native `ETH -> BNB`: 0.01 ETH → `0.033445288079891863 BNB`
  (~$14.73, ETA 3 min); 0.05 ETH → `0.167335429452180773 BNB` (~$73.72, ETA 3 min).
  BSC gas price live `50,000,000 wei` (0.05 gwei); `enter` (8 deposits + referrals +
  sweeps) ~5.3M gas ≈ 0.000265 BNB (~$0.12 at ~$440/BNB); exit ~1M gas; daily
  `claimROI` ~1-2M gas/day. Smaller gas BNB can be bought via PancakeSwap USDT→BNB or
  Binance withdrawal; bridge input minimum ~0.01 ETH, leftover BNB retains value.
- **Net repatriated value (frozen-state max, all costs):** gross profit
  `243,837.464148 USDT` (package) − bridge-in `$926.64` − bridge-out `$1,257.4` − BSC gas
  `~$0.2` = **~$241,653 net**. (Using the PoC-only path `243,825.739` gives ~$241,641.)
  With Binance CEX fallback (~$25-50 total fees?) net is closer to gross, subject to
  KYC/CEX counterparty risk. Note the frozen-state max is **conditional on 45-day pool
  survival**, which live outflow contradicts.

## 3. Private mempool / front-running

- **BSC has a public mempool** with active MEV/sandwich bots. Primary private route:
  **bloXroute BSC Protect** (protected BSC RPC endpoint tied to your bloXroute account;
  set `RPC_URL`/`BSC_PRIVATE_RPC_URL` to it). Submission:
  `forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$BSC_PRIVATE_RPC_URL" --sig "runEnter()" --broadcast --slow`
  (or `cast send --rpc-url "$BSC_PRIVATE_RPC_URL" "$EXECUTOR_ADDRESS" "enter(uint256)" "$BIG_AMOUNT"`).
  Alternatives: validator-direct 48Club RPC (`https://rpc.48.club`) or NodeReal MegaNode
  private-mempool endpoint (verify account/auth). README gives exact guarded commands.
- **Copycat/front-run analysis:** the 8-address self-referral chain is permissionless and
  discoverable; a searcher seeing funding/deposit can copy it or claim referrals/ROI first.
  The `enter` executor bundles all 8 deposits + 7 referral withdrawals into one tx, so
  entry front-run is limited to ordering; however the 45-day gap is a wide window for
  competing depositors/withdrawers (and the live outflow already shows 1,263 ROI claims in
  15.7 h). Private RPC mitigates entry sandwiching but cannot prevent pool drain.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Math / result | Verdict |
|---|---|---|---|
| Atomic flashloan of USDT | Aave V3/Balancer on BSC (if listed) / any lender | **Impossible**: principal is locked `LOCK_PERIOD = 45 days`; funds cannot be returned in same tx. | Impossible |
| Acquisition-only flashloan | Any USDT lender | Flashloan cannot repay while 95% of deposit sits in NoxFund; only 20% referral + ≤1.5%/day ROI is withdrawable and principal remains locked. | Impossible |
| LP/receipt/PT token flashloan | — | NoxFund has no share/LP/receipt token (`totalSupply` concept absent); actor positions are internal structs, non-transferable. | Not applicable |
| Flashloan + collateralized loop | — | No collateral market accepts NoxFund deposit claims; 45-day lock blocks loop. | Not available |
| Non-atomic substitute | — | No uncollateralized 45-day lender; own capital required. | Only own capital |

**Conclusion:** flashloan infeasible (lock is 45 days, non-atomic); fee 0 / provider none.
Own capital needed: $278.67k for max path, or ~$20 for a $5-profit slice (both far above
$500 for max; see §5).

## 5. Minimum capital and loopability

- **All-in minimum (max-profit path):** big deposit `278,664.959026` + 7 setup = 
  `278,671.959026 USDT` + bridge-in fee `~926.64` + gas `~0.2` = **~$279,598.8**
  (matches quote input `279,598.60 USDT` + gas). Compare **$500 budget: shortfall
  ~$279,099** (fits only after +$279.1k). If starting from ETH, add ~0.05–0.8% ETH→USDT
  swap/slippage ($140–$2,200; direct 187 ETH quote loses ~$2,261).
- **Smaller slices evaluated (frozen state, live pin):** D=1 USDT → profit −5.225;
  D=10 → +2.65; D=12 → +4.40; **D=15 → +7.025**; D=20 → +11.40; D=50 → +37.65;
  D=100 → +81.40; D=1,000 → +868.90. Formula ≈ `0.875·D − 6.1`; >$5 requires D ≥ ~12.69
  USDT ⇒ total initial ~$19.69 + bridge/gas ~$0.6 ⇒ **~$20.3 all-in**, which fits $500.
  But under live outflow every size (even $20) loses locked principal because the pool is
  projected to be depleted before day 45 (see below); smaller size reduces absolute loss
  but does not restore viability.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Maturity is fixed
  45 days per deposit; no transferable receipt/secondary market/early exit/borrow. Multiple
  independent chains can be opened only with more locked capital; daily `claimROI` is a
  partial withdrawal (max 67.5% over 45 days), not a compounding loop; the binding
  constraint is the 45-day lock vs pool depletion (not gas/loop count). Stop condition:
  do not enter while `net_outflow_per_day > available/45` (currently 17,598.9 > 5,728.3).

## 6. Maximum profit and siblings

- **Frozen-state max (no other depositor action during warp, live pin 140737661):**
  big deposit `278,664.959026110432286330 USDT` (computed as `available*1000/925 − 10e18`);
  total initial incl. 7×1 USDT = `278,671.959026110432286330`; contract after referral
  sweep = `467,277.225383338262470521`; pending ROI at day 45 =
  `188,098.847342624541793272` (45 days × 1.5% × big); total final controlled =
  `522,497.698173957060536864`; **profit PoC-only = `243,825.739147846628250534 USDT`**;
  package also withdraws setup principals/ROI (+11.725) → **243,837.464147846628250534**;
  remaining contract = `513.419014603288390919` (pending ref `498.419014603288390913`,
  available `15.0`). Progressive daily ROI variant works in frozen state: recovers
  `188,098.847342624541793230` ROI before principal, then `available_before_principal =
  278,679.959` permits principal withdrawal; same total profit.
- **Live-state adjustment for outflow (decisive):** over the 15.73 h pin→live window net
  pool outflow is **17,598.9 USDT/day** (`evidence/events_summary_pin_to_live.json`: 27
  deposits 1,231.45; 1,263 ROI withdrawals 7,784.76; 29 principal withdrawals 4,587.97 +
  12.45 ROI; 34 referral withdrawals 332.59; fee recipient 61.57; net balance −11,535.44).
  For a deposit D with setup, after referral the pool is `A + 0.75D` (A=257,774.34); after
  45 days of external net outflow r, full principal+ROI requires
  `A + 0.75D − 45r ≥ 1.675D ⇒ A − 45r ≥ 0.925D`. Since D≥0, solvency requires
  **r ≤ A/45 = 5,728.32 USDT/day**. Current r = 17,598.9/day (3.07× threshold);
  Dec 1→Dec 21 average = 10,244.6/day (1.79×; balance fell 474,699.47 → 269,808.19 over
  20 days). With current r, even D=0 depletes the pool in `258,272.76 / 17,598.9 ≈ 14.7
  days`; any D>0 adds own ROI claims (0.015D/day) and cannot satisfy the inequality.
  A watcher should not rely on future inflows; the dossier's assumption of no withdrawals
  during the 45-day warp is **falsified by live withdrawal flow**.
- **Sibling/duplicate table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| NoxFund (only value-holding contract) | BSC | `0x433830E36585bdACC840E1caB419C4211bBf13f5` | 258,272.76 USDT at pin; 511,580.83 deficit | frozen max 243,837 gross / 241,653 net; live expected 0/negative | live, ownerless, immutable, but 45d lock vs outflow | `raw_rpc_pin_live.json`, `fork_live_pin.log`, `events_summary_pin_to_live.json` |
| Deployer sibling helper | BSC | `0x6e1ae65aea61538fe589731ae0f8da38c84b18dc` | 0 USDT, 0 BNB, 182 B code | 0 | non-value helper | raw RPC both pins |
| Other deployer nonce creations (0..50) | BSC | — | none live value-holding (dossier nonce scan; live deployer nonce 51) | 0 | no sibling | `addresses/noxfund.json` + live nonce |
| DefiLlama protocol family | BSC only | NoxFund | single contract | — | only claimed chain | result JSON/lineage |

- **Duplicates/overlap:** grep of `extractables/` for NoxFund / `0x433830…` finds only
  EX-20. No other EX dossier targets NoxFund or shares its contract. **What caps total:**
  borrowed pool balance only; the contract is a closed single-pool insolvent system (no
  external TVL). Even frozen max is limited by `available` 257,774 (residual 513 USDT is
  reserved referrals + 15 available).

## 7. Timing, locks and maturity

- **Gate:** fixed **45-day principal lock** (`LOCK_PERIOD = 3,888,000 s`,
  `withdrawPrincipal` requires `block.timestamp >= startTime + 45 days`). Cannot be
  manufactured or shortened permissionlessly; no secondary market, receipt transfer,
  borrow, or early-exit. Referral (20%) is immediate; ROI (1.5%/day) claimable daily if
  pool available; principal remains locked until maturity.
- **Dated calendar (UTC), if one proceeded at pinned state:**
  - **T0 = 2026-12-22T00:34:22Z** (pin 140737661): preflight + bridge USDT/ETH to BSC
    (deBridge ETA 75 min for ~$278.7k; gas BNB ETA 3 min).
  - **T0+~80 min**: `enter()`: 7×1 USDT setup deposits + big deposit `278,664.959 USDT`;
    immediately withdraw 7 referrals (`55,733.89 USDT` swept to owner).
  - **T0+80 min → +45d**: optional daily `claimROI()`; accumulated projected ROI
    `188,098.85 USDT`; pool continues to drain from 1,263+ ROI claims/15.7h etc.
  - **Maturity = 2027-02-05T00:34:22Z** (`1797899662 + 3888000 = 1801787662`): earliest
    `withdrawPrincipal(0)`; expected available under live outflow << principal → abort /
    principal loss.
  - **T+45d+57 min**: if successful, deBridge BSC USDT→Ethereum USDC (57 min) then
    swap USDC→ETH if required.
- Waiting is uneconomic at current outflow: pool depleted ~14.7 days (or ~21 days at
  Dec-1→21 average 10.2k/day) vs 45-day lock. Gate cannot be bypassed.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert on withdraw, reentrancy, hidden guard | L | M | Verified 32-selector ABI, no owner/admin/pause/upgrade; nonReentrant; fork full path passes; exact bytecode hash checked | Closed pool insolvency; `withdrawPrincipal` reverts if available < principal |
| Market: pool depletion / competing depositors (victim inaction fails) | **H** | **H** | Preflight computes outflow vs A/45; `exit` aborts if available < big; use smaller size only reduces absolute loss | **Decisive NO-GO**: current net outflow 17,598.9/day vs 5,728.3 breakeven; 45d principal at risk |
| Execution: gas/BNB, RPC/nonce failure, wrong chain, key handling | L | M | Chain-id 56 check, balance/BNB check, `--slow`, private RPC, dry-run simulation; no key in files | Failed tx gas; BSC gas cheap (~$0.14 enter) |
| MEV/front-run/copycat | M | M | bloXroute BSC Protect/private RPC; bundle enter atomically; use unique fresh actors | Copycats can replicate chain or withdraw ROI/principal first; 45d window huge |
| Bridge: deBridge contract/delay/asset, CEX fallback | M | M | Live quotes; failover CEX/Stargate; bridge small chunks? large 75-min delay; verify tx hash | 75/57 min delays; ~$2,184 round-trip fees on max; bridge exploit risk |
| Regulatory/legal: Ponzi scheme, securities/lottery, sanctions, KYC | M | H | No KYC on NoxFund; use self-custody; but participating in insolvent Ponzi can be legally/operationally toxic in some jurisdictions | Legal/regulatory/reputational risk dominates small upside; consult counsel |
| Counterparty: admin/upgrade/off-chain keeper | L | L | No owner/admin/upgrade/keeper in bytecode/source; deployer EOA has no role | None from protocol admin; BSC USDT issuer blacklist risk |
| Token behavior: BSC USDT (Binance-Peg) proxy/blacklist | L | M | Canonical BSC USDT; no approvals to third parties beyond NoxFund/actors; use fresh actors | Issuer could blacklist addresses in extreme cases |

**Worst-case loss including gas/bridge (max path):** deposit `278,671.959`; referral
immediately returns `55,733.892`; bridge-in fee `~926.64`; gas `~$0.2`; at-risk after
referral = **222,938.07 USDT**; if pool empties before day 45 and no ROI is recoverable,
worst-case loss ≈ **$222,938.07 + $926.64 + $0.2 ≈ $223,865** (plus ETH→USDT swap if
applicable; if daily ROI partly claimed, loss somewhat lower). For a $20 small slice,
worst-case loss ≈ $20 + bridge/gas ~$0.65. Not a bounded-risk arbitrage; the downside
dominates even at frozen-state odds once outflow is accounted for.

## 9. Execution package

- `broadcast/README.md` — env names, exact guarded commands, addresses, expected outputs,
  abort conditions, explorer/bridge/private-mempool/rollback.
- `broadcast/run.sh` — default dry-run; chain-id 56 check; bytecode-hash check; preflight
  computes `bigAmount`; broadcast gates on `CONFIRM_BROADCAST=YES_EX20_BSC`; checks sender
  USDT/BNB; full simulation before broadcast; `enter/claim/exit`; exit preflight enforces
  45-day maturity and `available >= bigDeposit`; records executor/amount/timestamp.
- `broadcast/submit.sh` — guarded broadcast wrapper requiring the confirm env.
- `broadcast/script/NoxFundBsc.s.sol` — Foundry script: `runFullSim()` deals USDT on fork,
  runs 8-address chain, warps 45d, exits; `runEnter()` / `runClaimROI()` / `runExit()` use
  `vm.startBroadcast(pk)`, reading `PRIVATE_KEY` and requiring `RPC_URL`; exact chain id 56.
- `broadcast/src/NoxFundExecutor.sol` — `NoxFundExecutor` deploys 8 `NoxActor` children;
  `enter(bigAmount)` performs 7 setup deposits + big deposit + referral withdrawal/sweep in
  one tx; `claimROI()`; `exitAll()` after 45 days; `rescueUSDT()`; `onlyOwner`.
- `broadcast/unsigned_tx.json` — structured unsigned intents (deploy, USDT transfer,
  enter, optional claimROI, wait 3,888,000 s, exitAll) with bytecode/calldata.
- `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/` (not listed in verdict).

Exact commands are in `broadcast/README.md`. Dry-run evidence:
`evidence/dryrun_broadcast_script.log` (exit 0; `SIM_PROFIT_USDT
243837464147846628250534` at fork block 140737661); guard abort:
`evidence/guard_abort_check.log` (`ABORT: real broadcast requires
CONFIRM_BROADCAST=YES_EX20_BSC`). Private-mempool command:
`forge script ... --rpc-url "$BSC_PRIVATE_RPC_URL" --broadcast --slow` (bloXroute BSC
Protect / validator-direct) as in README. Rollback: before enter, `rescueUSDT`; after
enter 45-day lock immutable — only daily `claimROI` while pool pays, no early principal
exit.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified numbers:
- Live pinned block 140737661: assets `258,272.756114 USDT`; outstanding principal
  `769,355.166558` + pending referrals `498.419015`; **deficit 511,580.829459 USDT**
  (claims 2.98× assets). Pool fell **−11,535.44 USDT in 15.73 h = −17,598.9 USDT/day**
  net; Dec1→Dec21 avg −10,244.6/day. Break-even outflow for 45-day principal recovery is
  **A/45 = 5,728.32 USDT/day** (current is 3.07×; even average is 1.79×). Projected pool
  life at current net outflow ≈ **14.7 days < 45-day lock**; any deposit's locked
  principal is likely impaired before maturity (at max, at-risk after immediate referral =
  222,938.07 USDT).
- Frozen-state max profit is **243,837.464148 USDT gross / ~$241,653 net** after
  bridge+gas (PoC-only 243,825.739148), requiring **278,664.959026 USDT big deposit
  (+7 setup)** = **~$279,598.8 all-in capital** (shortfall vs $500 = **~$279,099**;
  smaller D≈12.7 → ~$20 all-in yields >$5 only under frozen-state assumption, but loses
  locked principal under live outflow).
- Flashloan impossible (45-day lock); no sibling contracts; no path to shorten matures.

**What would change the verdict:** sustained net inflow that keeps `net_outflow/day <
~5,728 USDT/day` (or equivalently keeps `available > ~280k` and growing) so the pool
survives to `2027-02-05`; a shorter lock / transferable deposit claim / early-exit or
borrow market; or evidence that existing depositors have stopped claiming ROI/principal
and new deposits exceed outflows. If such liquidity persisted, the path would be
`maturity_gated` GO (45-day maturity, frozen max ~$241.65k net at ~$279.6k capital; still
capital-gated vs $500). Alternatively if NoxFund were considered a legal/regulatory
non-starter, that independently supports NO-GO.

**Residual caveats for parent:** (1) Frozen-state fork reproduction is genuine — the
contract is still vulnerable and insolvent by design; NO-GO is driven by live outflow
kinetics + capital gate, not a false positive. (2) Future deposit inflows are possible
(TVL grew $340k→$478k Nov 25→30 before declining); the verdict is state/time-dependent
and should be re-checked if the pool balance trend reverses. (3) «Available» math uses
`_availableBalance()` = balance − totalPendingReferrals; the contract can pay
`withdrawPrincipal` principal if `available >= principal` even when ROI is preserved; our
preflight aborts below principal and warns below principal+ROI. (4) Our package's `exitAll`
also withdraws the 7 setup principals (+11.725) vs dossier PoC, hence the +11.725
difference; both are reported.

## 11. Evidence index

- `evidence/raw_rpc_pin_live.json` — raw JSON-RPC at dossier pin 140611880 and live pin
  140737661: full block headers, NoxFund/USDT/deployer/sibling code + keccak, `contractInfo`,
  `getConstants`, USDT balances (fund, fee recipient, sibling), total supply, native
  balances, deployer nonce.
- `evidence/events_pin_to_live_raw.json` (1,567 raw logs from blocks 140612366..140736594)
  and `evidence/events_summary_pin_to_live.json` (event counts/amounts/top users:
  Deposited 27/1,231.45; ROIWithdrawn 1,263/7,784.76; PrincipalWithdrawn 29/4,587.97;
  Referrals 34 withdrawn/332.59; ReferralPaid 185/245.77; FeeSent 27; UsernameClaimed 2).
- `evidence/NoxFund.verified.sol`, `evidence/NoxFund.verified.abi.json` — verified
  BSCScan source and ABI; 32 selectors match deployed bytecode exactly.
- `evidence/fork_live_pin.log` — fork tests at 140737661: state snapshot, max attack
  (profit 243,825.739148), size sweep (1 USDT..max), progressive ROI (188,098.85 before
  principal), negative controls.
- `evidence/fork_pin_poc.log` — dossier pin 140611880 reproduction PASS
  (`big 291,041.843937…`, profit `254,655.513445437507762897`, remaining `600.238045…`).
- `evidence/dryrun_broadcast_script.log` — `run.sh` default dry-run PASS at fork block
  140737661 (`SIM_PROFIT_USDT 243837464147846628250534`, exit 0).
- `evidence/guard_abort_check.log` — confirmation gate aborts without
  `CONFIRM_BROADCAST=YES_EX20_BSC`.
- `evidence/bridge_quotes.json` — deBridge DLN quote details (ETH/BSC funding, BNB gas,
  BSC→ETH USDC/USDT, amounts/fees/delays/cost breakdown).
- `evidence/live_context.json` — gas prices (Arbitrum 20,092,000 wei; BSC 50,000,000 wei),
  latest blocks seen, ETH USD reference.

**UNVERIFIED / blockers:** (a) Future 45-day net outflow is projected from realized
15.73 h and Dec1→21 history; actual future deposits/withdrawals can change the rate
(marked projection; current state decisive). (b) deBridge/CEX quotes are API quotes, not
executed on-chain here; 57–75 min fulfillment delays and relayer states may vary. (c) BNB
price used ~$440 from 0.01 ETH→0.033445 BNB quote; exact gas USD varies. (d) bloXroute BSC
Protect endpoint requires user account/credentials and was not live-tested; 48Club/NodeReal
alternatives need account/endpoint verification. (e) Legal/regulatory treatment of
participating in a Ponzi not legal advice.
