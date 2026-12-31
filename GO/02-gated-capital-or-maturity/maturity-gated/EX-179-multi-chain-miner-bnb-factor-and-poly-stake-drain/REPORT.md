# EX-179 — Multi-Chain Miner — BSC (+ Polygon secondary)

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:52:10Z (BSC block 141,291,800; Polygon 99,629,000 at 21:50:33Z)
**Dossier:** `extractables/conditional/EX-179-multi-chain-miner-bnb-factor-and-poly-stake-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Two permissionless value-holding contracts in the Multi-Chain Miner deployer lineage remain live and
drainable. **Primary (BSC):** `BNB_FACTOR_v3` `0xB91Ffc…D364` holds 0.062296019716426339 BNB; a
0.01 BNB plan-0 deposit plus a 0.01 BNB plan-1 helper deposit with attacker as referrer, then 65
three-day `compound()` calls and a tuned 242,786 s final wait, drains it for **+0.058003664651775017
BNB net** (net vs 0.02 BNB setup; fork-proven at block 141,291,800) — **$26.34 all-in net at maturity**,
gross $26.837, after BSC gas ($0.236), ETH→BNB funding ($9.768 cost), and BNB→ETH return. Maturity is
**197.81 days** from pin: **2027-07-10T17:18:36Z** (daily-compound shortcut: 188 calls, ~191.0 days,
~$26.0 net). **Secondary (Polygon):** MATIC_STAKE clone `0x3DE0…9181` holds 6.832140625 POL; deposit
10 POL, wait 7 h, withdraw capped at 15.032140625 POL → **+5.032140625 POL gross**, **~$0.108 all-in
net** (<$5 standalone, optional). Combined expected/all-in net **$26.45**, minimum capital **$10.48**
(<$500). No atomic flashloan can span the 197.8 d / 6.04 h waits; capital fits the budget, so flashloan
is unnecessary. **GO — `maturity_gated`.**

## 1. Dossier re-derivation against live state

- **BSC primary (chain id 56):** pin block **141,291,800** (`0x86bf118`, hash
  `0x810c5ddd…5ddd3`, timestamp 1798149130 = 2026-12-24T21:52:10Z); dossier pin 141,120,961
  (`0x86955c1`, hash `0x90b37c…0763`). `BNB_FACTOR_v3` `0xB91Ffc5a421D636D24654f3A68c12F62103CD364`: runtime
  **10,211 B**, keccak **0xa7eef53c78e8102ff6033824ccb6c8bfc858753342a1ea1e3f565fb6b28cd59c** (identical
  at both pins). Live: native balance **62,296,019,716,426,339 wei** (0.062296019716426339 BNB),
  `started()=true`, `totalInvested()=76,765,000,000,000,000,000` (76.765 BNB), `totalRefBonus()=0`,
  `chainTokenRewards=15,500,000,000,000,000,000,000,000`, `INVEST_MIN_AMOUNT=0.01 BNB`,
  plans `0:(100d,2.5%/d)`, `1:(40d,7%/d)`, `2:(60d,6.5%/d)`, `3:(90d,6%/d)`. Verified source solc 0.6.12
  in `research/.../sources/bsc_b91f/source.sol`.
- **Bug/path (source + fork):** `compound()` computes `share = amount * 25 / 1000` (2.5%), adds
  `share * period / 1 days` to `cDeposits[i].amount`, extends `compoundExtension` by `period`, and resets
  `cutoff = now + 3 days` when there are no non-compounding deposits. This creates unfunded nominal claim
  growth (65×3-day compounds turn 0.01 BNB into 1.1004 BNB nominal). `withdraw()` only pays if
  `referralBonus > 0`; a helper plan-1 0.01 BNB deposit with attacker referrer credits 0.0007 BNB bonus.
  `withdraw()` caps `totalAmount` to contract balance but still transfers 4% `devFee` of `divAmount`, so
  final wait must satisfy `div + bonus + 0.04*div <= pool`; optimized 242,786 s leaves
  208,478,580,322 wei. Fork at 141,291,800 (`evidence/fork_test_fresh_pin.log`):
  `poolBefore=62296019716426339`, `poolAfterDeposits=81096019716426339`, `div=77303664651775017`,
  `bonus=700000000000000`, `received=78003664651775017`, **`net` vs 0.02 BNB = `58003664651775017`**,
  pool after = `208478580322` wei.
- **Polygon secondary (chain id 137):** pin block **99,629,000** (`0x5f037c8`, hash `0x49884a8a…0da6`,
  timestamp 1798149033 = 2026-12-24T21:50:33Z); dossier pin 99,579,466. `0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181`:
  runtime **6,995 B**, keccak **0xfaa528f86b39d0741f1e0688f885a110b10d30dffdc54c68321f87196db4efb5**
  (matches dossier prefix); native balance **6,832,140,625,000,000,000 wei** (6.832140625 POL) unchanged;
  `owner()=dev()=pro()=0x8285A274316496165682E984Ebd11183814aeb2F`, `startUNIX=1628455228`,
  `INVEST_MIN_AMOUNT=10 POL`, `totalStaked=10 POL`, `getPercent(0)=5972` at pin (dossier 5969),
  `getPercent(1)=5957`, `getResult(0,10e18)=[5972, 836.08e18 POL, finish 1799358633]`, no ERC20
  balances held. Source unverified (empty `source.sol`); 33/33 selectors match BNB_STAKE/MATIC_STAKE
  clone and bytecode fork tests pass.
- **Polygon bug/path:** `getUserDividends` pays `amount * getPercent(plan)/1000 * elapsed/1 days`
  (percent grows 3/day since startUNIX). `withdraw()` sends accrued amount capped to contract balance.
  Fork at 99,629,000: invest 10 POL → pool 15.032140625 POL; 6 h accrued 14.93 POL (net +4.93 POL);
  7 h raw accrued 17.418333333333333333 POL > pool, withdraw caps to **15.032140625 POL**, net
  **+5.032140625 POL**, pool ends 0. Immediate withdraw reverts `User has no dividends`; 9.999 POL
  deposit reverts. Fork-proven.
- **Dossier vs live differences:**

| Item | Dossier said | Live observation | Explanation |
|---|---|---|---|
| BSC pin state | balance 62,296,019,716,426,339; totalInvested 76.765 | identical at fresh 141,291,800 | unchanged, dormant |
| BNB net profit | +0.057727928103586748 BNB (2.8 d final wait) | **+0.058003664651775017 BNB** (242,786 s = 2.810023 d wait) | optimized final wait leaves 2.08e8 wei vs 2.87e14 wei dust; +0.0002757 BNB (~$0.128) |
| Maturity | ~198 days | **197.81 days** (2027-07-10T17:18:36Z); daily loop 190.98 d | fork-proven; daily 188 compounds + 257,447 s wait |
| BNB/POL prices | BNB $453.28, POL $0.056427 | BNB **$462.678215**, POL **$0.057030336** | fresh DefiLlama 1798150721 |
| BSC net USD | $25.94 after gas | **$26.34 all-in** (gross $26.837) | higher BNB price + optimization − bridge fees |
| Polygon 6h | getPercent 5969, div 14.9225 POL | fresh pin getPercent **5972**, 6h div **14.93 POL** (+4.93 POL) | 3/day growth over 34,536 blocks; 7h caps at 5.032140625 POL |
| Polygon net USD | ~$0.276 (gross) | gross $0.2870, **all-in ~$0.108** | bridge funding/return fees + source gas ~$0.18 |
| BNB_FACTOR_REFUND | 13 hardcoded addresses | **23 live `refundBNB` assignments** (source lines 29-41); 2.04 BNB still held | dossier count wrong; still non-extractable |
| `owner()` on BNB_FACTOR | implies owner/renounce | no `owner()` function (call reverts); ceo1/ceo2/assoc/buyback/marketing fee wallets only | source view; no admin sweep |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC:** LiFi/LayerSwap live quote **0.0062 ETH → 0.02081761 BNB**
  (`executionDuration=22 s`, fees LiFi $0.0242 + LayerSwap $0.00718, source gas $0.0834; total treasury
  cost **$9.76792** = 0.0062×$1,562.02 + $0.0834). Needed: 0.02051 BNB (0.02 deposits + 0.00051 gas),
  leaving 0.00030761 BNB buffer. Minimum ETH for ≥0.02051 BNB ≈ 0.00611 ETH (~$9.54). Fallbacks:
  Relay (earlier live quote 0.007 ETH → 0.02338–0.02352 BNB), Across/Stargate, or CEX BNB withdrawal.
  Gas token is BNB itself.
- **BSC → ETH:** After withdraw, final BNB = 0.02081761 − 0.02051 + 0.078003664651775017 =
  0.078311274651775017; subtract return source gas 0.00002465 BNB = **0.078286624651775017 BNB**.
  LiFi/LayerSwap live quote → **0.02311923 ETH** (`$36.11270`, fees LiFi $0.0909 + LayerSwap $0.10767 +
  source gas $0.0114, ~26 s). Fallback: PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E`
  WBNB/USDT path (live quote 0.078003664651775017 BNB → **356.92510552826791575 USDT**; pair
  `0x16b9a82891338f9ba80e2d6970fdda79d1eb0dae` holds 13,534.442 WBNB / 6,208,576.684 USDT), then bridge
  USDT via LiFi/Relay or CEX. **Net primary = $36.11270 − $9.76792 = $26.34478.**
- **ETH → Polygon (secondary):** LiFi/LayerSwap live quote **0.0004 ETH → 10.77202649 POL**
  (~17 s, source gas $0.0834; total cost **$0.708208**). Fallbacks Relay/Across/CEX.
- **Polygon → ETH:** after 7 h withdraw and gas (in+out 0.331 POL incl. return source gas), final POL
  15.473167115; LiFi/LayerSwap quote 15.794166 POL → 0.00053344 ETH (fees $0.0711 + source gas $0.0093);
  scaled output **0.000522598 ETH = $0.81631**. **Net secondary = $0.81631 − $0.70821 = $0.10810.**
- **Net repatriated combined = $26.34478 + $0.10810 = $26.45288.**

## 3. Private mempool / front-running

- **BSC:** no canonical Flashbots relay. Use **bloXroute Protect BSC** `https://bsc.rpc.blxrbdn.com`
  (alternatives: 48Club `https://rpc.48.club`, PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`).
  **Polygon:** **bloXroute Protect Polygon** `https://polygon.rpc.blxrbdn.com`. Submission command:
  `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh bnb-withdraw --broadcast`
  (same for every stage; run.sh enforces chain id 56/137).
- **Copycat analysis:** BSC position is keyed to `users[msg.sender]`; a copycat cannot withdraw or steal
  attacker's accrued claim (66 txs, attacker-controlled). Helper referral must be attacker address and
  helper deposit is another EOA's key. The only external race is another user/withdrawer draining the
  finite pool first: contract has `totalInvested=76.765 BNB` but only 0.0623 BNB; monitor balance and
  `totalInvested` during the 197.8 days. Final `withdraw()` should be sent privately (single atomic tx).
  Polygon secondary: pool 6.832 POL is already mostly from a dormant 10 POL deposit; if that staker or
  another actor withdraws during the 6–7 h wait, pool balance falls and profit shrinks/negates; send
  invest/withdraw privately and check balance before investing. **Worst-case loss:** capped at committed
  capital + gas/bridge (~$10.5 primary, ~$0.72 secondary).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Primary needs native BNB (payable `invest`); BSC **Aave V3
   Pool** `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` holds **124,831.220185788714309665 WBNB**
   (`aWBNB` 0x9B00…4Df9), `FLASHLOAN_PREMIUM_TOTAL=5` bps; fork test borrows 0.02 WBNB with premium
   **10,000,000,000,000 wei = 0.00001 WBNB ($0.0046)** (WBNB must unwrap to BNB in receiver). Balancer V2
   Vault BSC holds only 0.0004352867 WBNB @0% (insufficient but not needed); PancakeSwap V2 WBNB/USDT pair
   holds 13,534.442 WBNB, 0.25% flash-swap fee = 0.00005 WBNB on 0.02 WBNB. **Impossible to repay
   atomically:** exploit takes 65 compound calls over 195 days + 2.81 d final wait. Secondary needs 10 POL:
   Polygon **Aave V3 Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD` holds **28,308,031.973041716541249952
   WPOL** (`aWPOL` 0x6d80…9Ea97) @5 bps; fork test borrows 10 WPOL, premium **0.005 WPOL ($0.000285)**;
   Balancer V2 Polygon holds 869,208.876 WPOL @0%; QuickSwap pair `0x604229…` holds 815,726.27 WPOL
   (0.3% swap). **Impossible atomically:** 6.04 h accrual.
2. **Acquisition-only flashloan:** borrowed 0.02 BNB/10 POL cannot be held across 197.8 d / 6 h; own
   capital 0.02051 BNB ($9.49) + 10 POL ($0.57) fits $500 easily.
3. **LP/receipt/PT token flashloan:** not applicable — both contracts store deposits in internal mappings
   and issue no transferable receipt/LP/PT token; `forceWithdraw` only owner/dev; no position token.
4. **Flashloan + collateralized loop:** not applicable — no lender accepts the deposit/claim as collateral;
   no secondary market.
5. **Non-atomic variant:** own capital bridged ETH→BNB (LiFi 0.0062 ETH→0.02081761 BNB) or own BNB; helper
   needs 0.01 BNB (separate EOA). Secondary own capital 0.0004 ETH→10.772 POL.
6. **Final determination:** **impossible** atomically (multi-month/multi-hour gates); **unnecessary** since
   capital fits budget. `flashloan_feasible=false`, `flashloan_fee_usd=0`; notional fees would be
   $0.0046 (BNB) / $0.000285 (POL) if a loan could span time.

## 5. Minimum capital and loopability

- **Primary all-in minimum:** 0.02 BNB setup + 0.00051 BNB gas = 0.02051 BNB ($9.49) plus funding cost;
  LiFi ticket **0.0062 ETH = $9.6845 + $0.0834 gas = $9.7679** (ticket outputs 0.02081761 BNB, leftover
  returned on exit). **Secondary:** 0.0004 ETH ticket **$0.7082** (outputs 10.772 POL; covers 10 POL
  deposit + gas). **Combined minimum $10.4761** — **fits $500**, shortfall $0.
- **Loopability:** **Yes** (`loopable=true`, `loops=65` compound cycles in the recommended path; 188
  daily cycles alternative). Binding constraint is the 3-day `cutoff` (`CUTOFF_STEP=3 days`) and
  `finish = start+100d+compoundExtension`; each compound extends term and adds 2.5%/day of elapsed period
  to nominal principal. Profit per compound grows exponentially (0.01 → 1.1004 BNB nominal after 65
  cycles); cumulative payout is capped by pool balance (0.081096 BNB after deposits); stop condition is
  `div + bonus + 0.04*div <= pool` — withdraw after 242,786 s final wait. No repeat after withdraw: pool
  left 0.000000208478580322 BNB. **Helper cost:** 0.01 BNB deposit is forfeited (its plan-1 40-day term
  has 3-day cutoff; 40d wait pays only 0.0021 BNB div + 0.0007 bonus = net −0.0172 BNB vs helper 0.01 +
  no recovery; negative control fork-proven).

## 6. Maximum profit and siblings

- **Live max primary:** gross 0.058003664651775017 BNB × $462.678215 = **$26.83703**; net **$26.34478**
  at maturity. Maximum is capped by pool 0.0622960197 BNB + 0.0188 deposits − 0.0007 bonus − fees; cannot
  scale with size (larger deposit loses 6% fee and only adds 0.94× to pool; minimal 0.01+0.01 is optimal).
- **Live secondary:** gross 5.032140625 POL × $0.057030336 = **$0.28698**; net **$0.10810**; capped by
  pool 15.032140625 POL after deposit. Combined max **$26.45288**.
- **Sibling table (51 Multi-Chain Miner deployments scanned across BSC/Polygon/Avalanche/Fantom at fresh
  pins; `evidence/siblings_and_value_scan.json`):**

| Target | Chain | Address | Live TVL/balance | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| BNB_FACTOR_v3 | BSC | `0xB91Ffc…D364` | 0.0622960197 BNB | **$26.34 net at 197.81d** | LIVE exploitable | fork-proven, verified source |
| MATIC_STAKE clone | Polygon | `0x3DE0…9181` | 6.832140625 POL | **$0.108 net at 7h** | LIVE exploitable | fork-proven, bytecode |
| BNB_FACTOR_v3 #2 | BSC | `0xf8074a872df43bdebcb3508baca50b84b9e3665e` | 0.0010164629 BNB | $0 (below 0.02 setup) | live, negative | scan/source |
| BUSD_FACTOR_v3 | BSC | `0x74c6ab0e…4f01f` | 0.174044 BUSD | $0 (min deposit 10 BUSD; dust) | live | scan |
| BUSD_FACTOR_v3 | BSC | `0xbd03efe9…79d1` | 0.174691 BUSD | $0 (below min) | live | scan |
| BNB_FACTOR_REFUND | BSC | `0xefa1fe0a…6bb0` | 2.04 BNB | $0 | refund only 23 hardcoded addresses; `exit()` only `von` | source + scan |
| BNB_CHRISTMAS_MINER | BSC | `0xa217d370…ecf0` | 0.0008530578 BNB | $0 (dust) | live | scan |
| BUSD_MINTER | BSC | `0xe5973c04…0a25` | 6.4544 CAKE + 0.6923 BUSD | $0 CAKE stuck (only BUSD used); BUSD dust | live | source/scan |
| Other BSC core/treasury | BSC | `0xd5d338…`, `0x212a…`, etc. | 0.2236 CAKE / 0.000321 ETH / 0.000367 USDT / dust BUSD | <$1 | dust/no path | scan |
| Polygon core dust | Polygon | `0xf086…`, `0x9139…` | 0.10194 POL / 0.0095 POL | <$0.01 | dust | scan |
| AVAX_MINER | Avalanche | `0x0c01328a…966d` | 0.0117371519 AVAX | dust (<$0.1) | live | scan |
| FTM_MINER | Fantom | `0x69e7d335…5899` | 0.8000971384 FTM | dust (<$0.1) | live | scan |

- **Cap:** finite pool balances; no other live value-holding sibling has a positive unprivileged path
  above dust. Overlap: none in 224-line `pocs/INDEX.csv` or existing reports (`evidence/duplicate_check.txt`).

## 7. Timing, locks and maturity

- **Gate:** BSC plan-0 compounding requires calls within `CUTOFF_STEP=3 days`; each call extends
  `compoundExtension` by elapsed period and adds 2.5%/day of amount. 65 calls spaced 3 days = 195 days;
  final wait tuned 242,786 s (2.810023 d) → total **197.810023 days**. `startUNIX` not involved; no owner
  action needed. Permissionless. **Maturity date from fresh pin: 2027-07-10T17:18:36Z.**
- **Shorten/bypass:** daily compounding (188 calls, 1 day apart) + 257,447 s final wait = **190.98 days**
  (fork-proven: received 0.0780037915 BNB, net 0.05800379 BNB) at ~123 extra tx gas (~0.0006 BNB / $0.28);
  net ~$26.06, maturity ~2027-07-03T21:52Z. Plan-1/2/3 shortcut blocked: 40-day wait accrues only 3-day
  cutoff → received 0.0028 BNB vs 0.02 cost = **−0.0172 BNB** (fork negative control). No early-exit,
  transfer, borrow, or secondary market for the internal deposit.
- **Secondary gate:** `getPercent` grows 3/day; 10 POL deposit accrues 5.972×10 POL/day; need ~6.04 h to
  reach full pool cap 15.03214 POL; 7 h safe. No lock beyond withdrawal availability; same-day.
- **Dated calendar (T0 = 2026-12-24T21:52:10Z):**
  - **T0** — fund attacker 0.0062 ETH→0.02082 BNB and helper 0.01 BNB; `bnb-invest` plan 0; helper
    `bnb-invest-helper` plan 1 with REFERRER=attacker (same day; helper key separate).
  - **T0 → T0+195d (2027-07-07T21:52Z)** — call `bnb-compound` every 3 days, 65 calls total; each resets
    cutoff and extends term. (Alternative: daily calls ×188 for 190.98 d.)
  - **T0+195d → T0+197.81d (2027-07-10T17:18:36Z)** — final wait 242,786 s; preflight `div+bonus+0.04div
    <= pool`; call `bnb-withdraw` privately; receive 0.078003664651775017 BNB.
  - **2027-07-10T17:18Z** — bridge 0.078286624651775017 BNB → 0.02311923 ETH via LiFi/LayerSwap (~26 s),
    or PancakeSwap BNB→USDT + bridge/CEX; repay treasury.
  - **Secondary optional:** T0 fund 0.0004 ETH→10.772 POL → `poly-invest` 10 POL → wait 7 h (~2026-12-25
    04:52Z) → `poly-withdraw` 15.03214 POL → bridge POL→ETH (~41 s).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: BNB_FACTOR/Polygon stake changed/paused/drained before execution | L | H | verified immutable bytecode hashes at fresh pins; preflight reads balance/started/plans; monitor during 197.8 d; re-fork before each stage | Pool competition can drain finite 0.0623 BNB; abort before deposit if balance low or owner changes |
| Smart contract: BNB_FACTOR withdraw cap/devFee revert at final wait | M | M | exact preflight `div+bonus+0.04div <= pool`; binary-search wait; run.sh/script abort if violated; 2.81 d window gives tuning | Third-party call could change pool? only deposits/withdrawals; recheck state |
| Smart contract: Polygon unverified bytecode differs from assumed logic | L | M | exact selector match to BNB_STAKE/MATIC_STAKE; full fork test at pin passes; withdraw caps to pool; do 10 POL test | Minor unknown branch; fork-proven path works |
| Market: BNB/POL/ETH price moves over 197.8 d | M | M | profit measured in BNB; BNB price change ±20% moves net ±$5.3; hedge/sell BNB forward or accept; small capital at risk (~$10) | Unhedged BNB price risk; maturity value could be ~$21–32 |
| Market: liquidity/exit for BNB/POL | L | L | native BNB/POL bridge direct via LiFi/Relay; PancakeSwap deep; Polygon POL→ETH route live | Fixed fee ~0.2; price impact negligible on 0.078 BNB |
| Execution: gas spike / tx failure during 68 calls | M | L | BSC 0.05 gwei; 10.2M gas = 0.00051 BNB ($0.236); retry if tx fails; phases over 3-day windows | Extra gas ~$0.2–0.5; if >3 days missed compounding, cutoff delays/changes amount — monitor |
| Execution: RPC/ordering/nonce/key handling | M | M | guarded run.sh checks chain id, balances, deposit/bonus, private RPC, env-only keys; separate helper key | Lost/mis-timed compound call resets cutoff but doesn't lose principal (still withdrawable once bonus exists) |
| MEV/front-run: copycat/competition withdraws pool first | M | H | position tied to attacker; final withdraw private; monitor pool balance; enter early; worst-case loss bounded ~$10.5 | Pool can be drained by existing stakers/other users during 197.8 d (main risk) |
| Bridge: LiFi/LayerSwap delay/failure, chain mismatch | M | M | live quote; fallbacks Relay/Across/Stargate/CEX; run.sh chain-id check; small amount | If stuck, 0.02 BNB remains in attacker wallet; recoverable |
| Regulatory/legal: jurisdiction/sanctions/KYC | L | L | permissionless contracts; no KYC; CEX fallback requires user KYC; user responsibility | Low |
| Counterparty/admin: ceo wallets only receive fees; no sweep | L | M | verified source: ceo1/ceo2/assoc/buyback/marketing only fee recipients; no owner sweep; refund `exit` only `von` | Admin/EOA could change fee wallets? no effect on accrued user claim; no pause found |
| Token behavior: CTN reward token illiquid | L | L | CTN not counted in economics (no DEX pair); 15.5M CTN claimed is $0 | Ignore CTN; no impact |
| Flashloan/time gate | H | L | time gate blocks atomic flashloan; own capital $10.48 < $500; documented | None |

- **Worst-case loss:** if pool is drained by competition before withdraw, primary loses deposit +
  gas + funding/return fees: ~0.02051 BNB + 0.00051 gas + ~$0.136 funding loss + ~$0.198 return fee
  ≈ **$10.5**; secondary worst-case ~10 POL + 0.168 POL gas + funding $0.708 ≈ **$1.3** (total <$12).
  No liquidation/leverage; helper's 0.01 BNB deposit is forfeited by design.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`,
  `broadcast/script/BnbFactor.s.sol`, `broadcast/script/PolyStake.s.sol`,
  `broadcast/unsigned_txs.json`, vendored `broadcast/lib/forge-std/`.
- Commands (env names only):
  `cd execution-campaign/reports/EX-179-multi-chain-miner-bnb-factor-and-poly-stake-drain/broadcast`;
  `export BSC_RPC_URL=<BSC_ARCHIVE_RPC>`; `export POLYGON_RPC_URL=<POLYGON_ARCHIVE_RPC>`;
  `./run.sh status-bsc`; `./run.sh status-poly`; `./run.sh simulate-bsc`; `./run.sh simulate-poly`
  (dry-run, no keys); live stages require `PRIVATE_KEY` and explicit `--broadcast` with
  `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL` (chain id checked): `bnb-invest`, `bnb-invest-helper`
  (with `REFERRER`), `bnb-compound` ×65, `bnb-withdraw`, `poly-invest`, `poly-withdraw`.
- Preflight/abort: chain id 56/137; `started()==true`; contract balance > 0; sender deposit count > 0
  for compound; helper REFERRER has deposit and != helper; withdraw has bonus>0/div>0 and
  div+bonus+devFee ≤ pool; Polygon withdraw dividends > 10 POL; forge simulation passes; profit guards.
- Expected output: BSC dry-run net `58003664651775017` wei, 197.81 d, 242,786 s final wait, pool after
  `208478580322`; Polygon dry-run net `5032140625000000000` wei at 7 h, pool after 0
  (`evidence/broadcast_simulate.log`, `evidence/fork_test_fresh_pin.log`).
- Private submission command: `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh bnb-withdraw --broadcast`
  (same pattern for each stage).
- Rollback/exit: if only attacker invests and helper deposit fails, attacker has no bonus and withdraw
  reverts; helper can be funded/executed before or after attacker, as long as attacker has a deposit.
  If withdraw is premature/oversized and reverts, funds stay in contract and attacker can retry after
  tuning wait; helper's 0.01 BNB is sunk cost. BNB/POL remain native in signer wallet if bridging fails
  and can be retried via fallback routes. No contract positions are transferable/locked beyond deposit.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Decisive numbers: primary gross **0.058003664651775017 BNB ($26.837)**; all-in
net after BSC gas, LiFi/LayerSwap funding and BNB→ETH return **$26.34478**; optional Polygon secondary
all-in net **$0.10810**; combined expected/maximum net **$26.45288**; all-in minimum capital
**$10.4761** (primary $9.7679 + secondary $0.7082), well under $500; maturity **197.810 days**,
**2027-07-10T17:18:36Z** (daily-compound option ~190.98 d, net ~$26.06). The path is permissionless
(unprivileged `invest`/`compound`/`withdraw`, verified BSC source; Polygon clone fork-proven), gates
are timing/staleness only and cannot be shortened below eventual compounding/final wait except the
documented daily loop. Flashloan is impossible atomically (time gates) but unnecessary given the $10.48
capital. Residual caveats: pool competition can drain the finite 0.0523 BNB (net after our deposits)
during 198 days; BNB price unhedged; Polygon stake source unverified though bytecode fork-proven;
fallback bridges/CEX not all quoted live. No keys were used or broadcasts made.

## 11. Evidence index

- `evidence/block_headers.json` — BSC/Polygon dossier+fresh headers, plus Avalanche/Fantom sibling pins.
- `evidence/live_state_and_raw_rpc.json` — raw JSON-RPC calls and parsed state (code keccak/size, native
  balances, getters) at dossier/fresh pins; BSC archive from blastapi, Polygon drpc; bytecode elided in
  raw dump with keccak stored.
- `evidence/fork_test.sol`, `evidence/fork_test_fresh_pin.log`, `evidence/daily_accelerated_test.log` —
  9 Foundry tests at fresh pins: BNB optimized path, daily shortcut, plan-1 cutoff negative, immediate
  withdraw negative, Polygon 6h/7h/negative controls, Aave BSC/Polygon flashloan proofs.
- `evidence/broadcast_simulate.log` — guarded `run.sh status-*` + `simulate-*` outputs.
- `evidence/providers_and_flashloan_proof.json` — live lender balances/fees (Aave V3 BSC/Polygon,
  Balancer, Pancake/QuickSwap, Venus no-flashLoan), fork premium tests, all five hypotheses, final.
- `evidence/bridge_quotes.json`, `evidence/prices.json` — live LiFi/LayerSwap quotes (fresh) and
  DefiLlama prices read at 2026-12-24T22:18:41Z; Relay rate-limited entries recorded.
- `evidence/calculations.json` — exact all-in arithmetic, maturity, min capital, dossier reconciliation,
  verdict summary.
- `evidence/siblings_and_value_scan.json` — multicall3 scan of all 51 deployments on 4 chains at fresh pins.
- `evidence/venus_abi_check.json` — Etherscan V2 ABI check: vBNB 45 functions, no `flashLoan`.
- `evidence/duplicate_check.txt` — overlap check against 223 dossiers/prior reports (none).
- `UNVERIFIED`: fallback bridge routes (Relay/Across/Stargate/CEX) not all live-quoted (LiFi/LayerSwap
  primary quoted live; Relay unauthenticated quote throttled); Polygon stake source unverified but
  deployed bytecode behavior fork-proven; CEX KYC/fee tier not checked; long-horizon pool competition
  cannot be predicted.
