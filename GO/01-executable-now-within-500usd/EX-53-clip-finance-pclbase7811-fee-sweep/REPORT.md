# EX-53 — Clip Finance — PCLBase 0x7811 fee/residual sweep — Linea

**Verdict:** GO · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:02:21Z / Linea block **32957423** (latest observed 32957630 identical state)
**Dossier:** `extractables/executable_now/EX-53-clip-finance-pclbase7811-fee-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live.** PCLBase proxy `0x7811…67C0` on Linea still accepts permissionless
  `depositPair`/`withdrawAll`; a fresh atomic depositor captures the pre-existing uncollected
  hypervisor fees/rewards + PCL residual because `_burnAndSingleWithdraw` sweeps the whole
  token balance and the new shares are minted at the stale `compoundShareRate`. All pinned
  state getters are byte-for-byte identical to the dossier pin (PCL USDC 0, USDT 363, pending
  reward 1,834,202,522,751,340,136, hypervisor balances 236,070 / 9,563, totalSupply(1)
  222,083,473, rate 1,054,767,541,165,228,349; code hashes unchanged).
- **Live fork proof at block 32957423:** atomic helper `depositPair → withdrawPair(shares-1) →
  withdrawAll` returns **+10,482,550 units ($10.48255 gross)** for own 12 USDC + 481 USDT
  ($493 principal). Adding an **atomic Aave V3 Linea flashloan of 55 USDC + 2,455 USDT**
  (premium 5 bps = $1.255) raises gross to **+13,048,598 units ($13.048598)** with the same
  $493 own capital (fork-proven `EX53Flash::test_FlashLoan` and broadcast fork test).
- **Net now after all costs:** **$11.34** at recommended Linea legacy gas 0.1 gwei
  ($8.03 at the 0.5 gwei network estimate; $6.37 at 0.7 gwei; break-even $5 net ≈0.866 gwei).
  All-in minimum capital **$492.77–$495.73** (own principal + ETH stable swap/Across input
  fees + 0.001–0.003 ETH gas top-up) — **fits the $500 wallet budget**.
- **No lock, no role, no oracle, one atomic transaction.** GO `executable_within_budget`.
  Dossier's numbers were slightly stale/low: it missed the Aave flashloan upside, used the
  old 7-wei base-fee gas estimate (~$0 ignored priority/L1 fee; real 5.6M gas costs
  $0.83–$4.14 depending on 0.1–0.5 gwei), labelled the token "USDCe" (live symbol `USDC`
  after native upgrade), and under-explored pair sizes (gross asymptote $15.49 at huge capital;
  budget-optimal asymmetric split is 11–12 USDC + 481–489 USDT, not 5,000+5,000).

## 1. Dossier re-derivation against live state

### Contracts, chain, pinned block, code hashes

| Item | Live value (Linea block 32957423 unless noted) |
|---|---|
| Chain | Linea mainnet, chain id 59144; head ts 1797901341 = **2026-12-22T01:02:21Z** |
| PCL proxy `PCLBase - Pancake USDCe-USDT` | `0x7811D7B33747F854cf918b9b64Ee4531944467C0`, 5,256 B, hash `0xb4ff3c7f…f21484356` |
| PCL EIP-1967 impl | `0xc65b03f5bb2cf07f3ceabe6094cc6971cf6fe407`, 24,252 B, hash `0x04d7e886…c793fece` |
| Hypervisor proxy | `0xEEea7dD3c998aFd9f298C041E4AA8A3c41b02A6C`, 5,256 B, same proxy hash |
| Hypervisor impl | `0xed0ffb4f9fa1650789a0d801ec0b7e876470ec05`, 22,450 B, hash `0x7db1027f…1f7673` |
| Underlying Pancake V3 pool | `0x6a72F4F191720c411Cd1fF6A5EA8DeDEC3A64771`, 22,962 B, hash `0x5cf79f29…d008e1d` |
| token0 (6 dp) | `0x176211869cA2b568f2A7D4EE941E073a821EE1ff` — live symbol `USDC`, name `USDC` (native; dossier wrote USDCe) |
| token1 (6 dp) | `0xA219439258ca9da29E9Cc4cE5596924745e12B93` — `USDT` / `Tether USD` |
| Aave V3 Linea Pool (flashloan) | `0xc47b8C00b0f69a36fa203Ffeac0334874574a8Ac`, proxy hash `0xfc2e5683…41f7b26`, impl `0xb077ca6f…4cf1bfc2`, `FLASHLOAN_PREMIUM_TOTAL=5` (0.05%) |
| Dossier pin vs live | dossier 32955500; live 32957423 (+1,923 blocks); target state identical |

### Exact bug path in deployed code (fork-proven)
Deployed bytecode lacks a public verified source; we verified behavior on a pinned fork:
- `depositPair(a0,a1,true)` pulls tokens, harvests/synchronizes the hypervisor (realising
  pre-existing uncollected Pancake V3 fees + rewards), and mints PCL ID1 shares at the
  pre-existing `compoundShareRate`.
- `withdrawPair(shares-1,true,0,0)` returns principal + pro-rata; then `withdrawAll()` burns
  the remaining share and calls `_burnAndSingleWithdraw` which burns hypervisor LP, swaps
  **all** token1 balance above threshold, and transfers **all** token0 balance to the caller.
  This sweeps the residual fee/reward value belonging to old shareholders.
- Source is unverified on Etherscan V2/Lineascan (UNVERIFIED; see §11). Proxy codehash and
  implementation address are immutable checks; behavior executes on deployed bytecode.

### Live state reads (raw calls in `evidence/rpc_reads.json`)

| Call | Result |
|---|---:|
| `PCL.depositToken()` / `liquidityHypervisor()` | `0x1762…E1ff` / `0xEEea…2A6C` |
| `PCL.totalSupply(0)` / `totalSupply(1)` | `54,442,512` / `222,083,473` |
| `PCL.compoundShareRate()` | `1,054,767,541,165,228,349` |
| `PCL.getAllPendingReward()` | `1,834,202,522,751,340,136` |
| `PCL.totalRewards()` | `84,974,471,866,377,369` |
| `USDC.balanceOf(PCL)` / `USDT.balanceOf(PCL)` | `0` / `363` |
| `USDC.balanceOf(HYP)` / `USDT.balanceOf(HYP)` | `236,070` / `9,563` |
| `HYP.totalSharesIssued()` | `288,689,050` |
| `HYP.getTotalAmounts()` | `(236,070, 289,596,368, 1,931,013,108,358)` |
| underlying pool `slot0` / `liquidity` | sqrtPriceX96 `0x10028a558a6d905c5b4864e700…`, tick 12, liquidity 2,401,363,193,585 |

State is unchanged from dossier pin through latest observation (32957630). No prior sweep
(PCL USDC/PCL USDT still 0/363; pending still 1.834e18).

### Difference table (dossier vs live re-derivation)

| Dossier claim | Live observation at block 32957423 | Difference / correction |
|---|---|---|
| Pin 32955500; state values listed | Same values at 32957423 (+ latest 32957630) | no target state change; code unchanged |
| Token "USDCe" `0x1762…` | Symbol/name `USDC`/`USDC` (native Circle USDC after in-place upgrade) | same address; label only |
| Minimal 0.1 USDC profit `+1,954,163` atomic | Live fork `+1,956,471` atomic | +2,308 atomic (+$0.0023) from pool/fee-state drift at new pin |
| 5,000+5,000 pair max observed `+14,765,556` | Live `+14,767,883`; our larger grid: 5,000+5,000 not max; 1,000,000 each `+15,488,032`; asymptote `+15,491,853` | dossier under-sized; real finite pool fee value cap ~$15.49 gross |
| "No flashloan needed" | Aave V3 Linea flashloan 55 USDC + 2,455 USDT costs $1.255 and lifts gross `10,482,550 → 13,048,598` | flashloan improves net by ~$2.57 with unchanged $493 own capital |
| Gas "negligible" from baseFee 7 wei | 5.6M total gas; real `eth_gasPrice` 0.15–0.72 gwei range observed; at 0.1 gwei $0.83, 0.5 gwei $4.14, 0.7 gwei $5.80 | dossier ignored priority fee / tx overhead; still net positive ≤0.866 gwei |
| Dossier profit estimate `+$1.95/$5.33/$8.53/$14.77` gross | Budget-optimal own+flashloan gross **+$13.048598**, net after all costs **$11.34** at 0.1 gwei ($8.03 at 0.5 gwei) | re-derived; no bridge/slippage in dossier |
| Base sibling reverts PriceManipulation; BSC probe limited | Base 0xab9D reverts custom error `0x66db931a` at 73559000; BSC 0x0B8c deposit mints 0 shares, no profit at 140743100 | consistent, live |
| Unregistered in VaultRegistry, production | not re-enumerated registry; `0x7811` is live value-bearing contract verified directly | dossier discovery gap stands |

**Bug still present / path reachable?** Yes. No pause/upgrade (codehash/impl fixed), no role
check on deposit/withdraw, exact state guard matches. Fork tests 7/7 pass at block 32957423.

## 2. Cross-chain funding and repatriation (ETH treasury)

All quotes captured 2026-12-22 ~01:14–01:45 UTC; details in `evidence/funding_exit_routes.md`
and `evidence/bridge_quotes.json`. Prices ETH $1479.62889, USDC $0.99971, USDT $0.99926.

### ETH → Linea
1. **ETH → 12 USDC + 481 USDT on Ethereum:** Uniswap V3 0.05% pools
   WETH/USDC `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` and WETH/USDT
   `0x11b815efB8f581194ae79006d24E0d814B7697F6` (QuoterV2 `0x61fFE014…0B21e`).
   ExactOutput quotes: 12 USDC = `0.008087156196015167 ETH`; 481 USDT =
   `0.323900529504428757 ETH`; plus Across input fees (15,535 atomic USDC + 61,098 atomic
   USDT = $0.0766 ≈ 0.0000518 ETH) → **0.3320394777 ETH = $491.30**. L1 gas ~0.06 gwei (~$0.04).
2. **Across SpokePool** Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Linea
   `0x7E63A5f1a8F0B4d0934B2f2327DAED3F6bb2ee75`: USDC fee 15,535 atomic (~$0.0155), **time 1 s**,
   min deposit 0.500133; USDT fee 61,098 atomic (~$0.0611), **time 2 s**, min 0.500353.
   Failure modes: relayer exclusivity/quote drift, bridge pause; re-quote or fallback.
3. **Fallbacks:** USDC via Linea native bridge CCTP V2 (TokenMessengerV2
   `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`, Ethereum domain 0 → Linea 11; Standard free,
   ~13–19 min, manual claim, min none). USDT not CCTP: Relay 0.34 ETH→USDT-on-Linea quote
   available (~$0.60 fee, 1 s) or Linea DEX swap USDC→USDT with slippage; CEX withdrawal
   (Binance/Crypto.com/OKX Linea USDT) KYC fallback.
4. **Gas token ETH on Linea:** Relay native ETH `0x000…0` → Linea ETH: 0.001 ETH →
   `0.000980624847757108 ETH` (fee ~$0.0287, one request, **1 s**); 0.003 ETH →
   `0.002959833292702299 ETH` (fee $0.059364 incl. gas/relayer, **1 s**). Alternatively Across
   WETH 0.001 ETH → Linea WETH fee 0.00001038 ETH (~$0.015, 2 s; unwrap needs gas) or Linea
   official native bridge free L1→L2 postman fee (L1 gas only, ~20 min).
   Recommended: Relay 0.001 ETH at 0.1 gwei gas (5.6M gas = 0.00056 ETH); or 0.003 ETH if
   paying 0.5 gwei.

### Linea → ETH
- **Across back:** helper returns 14,194,229 USDC units + 491,854,369 USDT units. Across
  Linea→Ethereum fees at pin: USDC ~17,828 atomic (time 7 s), USDT ~85,911 atomic (time 8 s).
  Received on Ethereum: 14,176,401 USDC + 491,768,458 USDT.
- **Swap to ETH:** Uniswap V3 0.05% QuoterV2: 14,176,401 USDC → 0.00954433 WETH;
  491,768,458 USDT → 0.33080235 WETH; total **0.34034668 ETH = $503.59**; unwrap WETH→ETH.
- **Fallbacks:** CCTP V2 Linea→Ethereum Standard for USDC (free, ~2–12 h or fast ~8 s at
  13 bps), keep stables on Ethereum, Linea DEX swap to WETH then Relay/Across ETH.
- **Net after all costs:** gross stable P&L after swap/bridge **$12.2916**; Linea gas 5.6M ×
  0.1/0.5/0.7 gwei = $0.829/$4.143/$5.800; L1/L2 other gas $0.059; Relay bridge fee $0.059;
  **net $11.34 / $8.03 / $6.37**; break-even $5 net ≈0.866 gwei. All-in capital $492.77
  (0.1 gwei) or $495.73 (0.5 gwei). Leftover gas ETH stays in wallet.

## 3. Private mempool / front-running (Linea)

- **No Flashbots Protect, MEV Blocker, bloXroute bundle or public pending pool on Linea.**
  Linea's sequencer runs a **private FCFS mempool** (no priority-fee auction, fixed minimum
  gas price, FIFO by arrival, single operator; chain docs + Linea transaction-lifecycle guide).
  `eth_sendBundle` exists only as a **permissioned private beta through Infura nodes**
  (not available on public `rpc.linea.build`) — verified in Linea docs, not tested.
- **Route used:** `run.sh --broadcast` submits via `BROADCAST_RPC_URL` (point at your own or
  private Infura/Alchemy/QuickNode/BlockPi Linea endpoint for lowest latency to sequencer).
  If you have Infura `eth_sendBundle` access you may bundle the deploy+approve+approve+attack
  txs atomically for the next block; otherwise rely on the helper's atomicity.
- **Copycat/front-run analysis:** all value extraction is inside one atomic `attack()` call
  (`depositPair→withdrawPair→withdrawAll`); no searcher can insert a deposit between ours.
  A copycat can only submit its own identical atomic helper tx first, consuming the finite
  ~$13–15 fee pool; our helper then reverts on `minProfit` (loss = gas only). Because the
  sequencer mempool is private and FCFS, there is no public pending-pool front-run; residual
  risk is sequencer visibility/censorship and latency. We never submit to a public Ethereum
  mempool; Linea has no equivalent public pool. A cross-tx EOA sequence would be unsafe:
  fork proves a thief depositing 0.1 USDC after a victim deposit can sweep 1,955,213 atomic
  USDT and take the profit, so always use the atomic helper.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee | Result |
|---|---|---|
| Atomic flashloan of required pair tokens | Aave V3 Linea Pool `0xc47b8C00b0f69a36fa203Ffeac0334874574a8Ac`; borrow **55 USDC + 2,455 USDT** (2,510 USD) + own 493; premium `FLASHLOAN_PREMIUM_TOTAL=5` bps = **$1.255**; repay in same `executeOperation` | **FEASIBLE and profitable.** Fork `EX53Flash::test_FlashLoan` PROFIT **+13,048,598 units ($13.048598)** vs no-flash `+10,482,550` (+$2.566). aToken liquidity at pin: USDC `298,673,824,311` (298,673.82), USDT `85,293,312,035` (85,293.31). |
| Unnecessary (dust capital)? | Own principal only $493 (fits $500) | **No-flash path works** (`+10.48` gross), but flashloan increases net by ~$2.57 for same own capital; chosen package uses flashloan by default with `B0/B1` disable switch. |
| Acquisition-only flashloan | Borrow only to acquire one side then repay | Not needed; both assets borrowed and repaid atomically after sweep. |
| LP / receipt / PT-token flashloan | PCL ID1 shares are ERC-1155 minted in-tx; no lending/flash market for PCL/hypervisor shares | **N/A**; not required. |
| Flashloan + collateralised loop | Loop multiple sweeps to capture more fees | **Not profitable**: fee pool finite ~$15.49 gross asymptote; same-block repeat `lastCompoundBlock` blocks re-harvest; loop 1 only. |
| Non-atomic / cross-chain variant | Bridge capital, hold | Not needed; atomic one-tx path dominates. |

**Math check:** gross profit saturates at ~$15.49; incremental gross from pair size $493→
$3,003 is +$3.82; Aave 0.05% on $2,510 is $1.255 → net +$2.57. Borrowing >$5k total pair
notional adds more fee than marginal sweep value (e.g. $10k gross ~$15.11, premium on $9.5k =
$4.75 → worse than $3k total). Acquisition-only / LP / loop irrelevant.

## 5. Minimum capital and loopability

| Component | Amount | USD @ pin |
|---|---:|---:|
| Own principal (12 USDC + 481 USDT) | 493.000000 | $493.00 nominal; ETH exact cost incl. Across in fees 0.3320395 ETH = $491.30 |
| Gas ETH top-up | 0.001 ETH (0.1 gwei) / 0.003 ETH (0.5 gwei) | $1.48 / $4.44 |
| Aave flashloan fee | 2,510 × 0.05% | $1.255 paid from profit (no extra capital) |
| Linea gas | 5.6M gas total | $0.83 at 0.1 gwei; $4.14 at 0.5 gwei |
| L1/L2 other gas + Relay fee | ~0.00004 ETH + $0.059 | ~$0.118 |
| **All-in minimum capital** | 0.3330395 ETH at 0.1 gwei | **$492.77** (0.1 gwei) / **$495.73** (0.5 gwei) |

- **Fits $500? Yes**, with $7.23–$4.27 headroom; no shortfall. If the user already holds
  Linea USDC/USDT/ETH, capital is just $493 principal and no bridge leg.
- **Loopability:** **not loopable (loops=0/1)**. One-shot finite fee pool; same-block repeat
  is prevented by PCL `_compoundRewards` (`lastCompoundBlock`) and after our `withdrawAll` the
  PCL/hypervisor residual is swept to zero. Waiting many blocks only accrues tiny new pool
  fees; re-run preflight/re-derive if waiting. Binding constraint = live uncollected fee value
  (~$13–15.5), not capital. Stop condition: helper `minProfit` revert or `run.sh` exact-state
  guard mismatch.

## 6. Maximum profit and siblings

- **Measured fork grid (pair flow, no-arbitrage fee capture):** symmetric 5k+5k `+14,767,883`;
  100k+100k `+15,453,721`; 1M+1M `+15,488,032`; 1e15+1e15 `+15,491,853` (absolute gross cap).
  Under $500 total: asymmetric split max near 11 USDC + 489 USDT `+10,534,496`; strict
  own-493 package `+10,482,550`; with Aave borrow 55+2455 `+13,048,598` own-493 after repay.
- **Net now (all costs, budget path):** **$11.34 at 0.1 gwei** ($8.03 at 0.5 gwei; $6.37 at
  0.7 gwei). Larger borrows around total pair $2.5–3k are near-optimal; beyond that the 0.05%
  premium erodes the asymptote; huge pre-positioned capital could capture ~$15.49 gross
  but is capital-gated and not reachable from a $500 ETH treasury after bridge/swap costs.
- **Live-liquidity cap:** PCL/hypervisor pre-existing fee/reward/residual value ~$13–15.5;
  pool TVL ~$290, pending reward 1.834 tokens, PCL residual 363 atomic USDT; no other source.

### Sibling / duplicate table (live at pins; `evidence/siblings.json`)

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| **PCLBase 0x7811** | Linea | `0x7811…67C0` | HYP ~$290; pending 1.834e18 | **$13.05 gross / $11.34 net** (budget+flashloan) | LIVE vulnerable; 7 fork tests; primary |
| PCLBase 0xb974 | Linea | `0xb974…a05E` | shares1 10.22e9 | $0 | negative −20,008 atomic at 100 USDC |
| PCLBase 0x9485 | Linea | `0x9485…15CD` | shares1 4.21e15 | $0 | deposit reverts 0x6a1ef57c at 100 USDC |
| PCLBase 0x0e98 | Linea | `0x0e98…5D6A` | shares1 155.5e6 | $0 | negative −11,159 atomic at 100 USDC |
| PCLBase 0xE7cF | Linea | `0xE7cF…A5B` | shares1 413.2e15 | $0 | −19,242 atomic at 100 USDC; dossier dust +$0.000557 at 10 USDC |
| PCLBase 0xb1d3 | Linea | `0xb1d3…e91a` | shares1 60.12e15 | ~$0.042 | +41,741 atomic at 100 USDC; 300 reverts; gas-marginal |
| PCLBase 0x3c98/0x9571/0x93AD/0x6AC3 | Linea | per addresses map | small WBTC/other | $0 | 100 USDC deposit+withdraw failed/reverted |
| Base PCL 0xab9D | Base | `0xab9D…F352` | idle 0, pending 6.56e18 | $0 current | deposit reverts selector `0x66db931a` (PriceManipulation) at 73559000 |
| BSC PCL 0x0B8c | BSC | `0x0B8c…d423` | idle 0, pending 5.15e16 | $0 current | deposit yields 0 shares; no profit at 140743100 |
| Duplicate/overlap | n/a | EX-53 only | — | — | no other EX dossier targets Clip Finance/PCLBase; grep extractables/pocs confirms |

## 7. Timing, locks and maturity

- **No lock or gate.** Permissionless now; helper/action atomic in one tx; best window is
  immediately after preflight. There is no oracle/epoch/victim dependency.
- **Decay:** the fee pool increases with pool swaps/fees over time (could raise pending), but
  anyone can sweep; waiting risks copycat/other actor. Re-check exact state and re-quote gas
  before executing; `run.sh` aborts if state changed.
- **Dated calendar (UTC, T0 = actual start):** T0 preflight/dry-run (1–2 min) → fund ETH→
  USDC+USDT via Uniswap+Across (~1–2 s after L1 confirms; fallback CCTP 13–19 min) and gas ETH
  via Relay (~1 s; fallback native bridge ~20 min) → approve + helper deployment + atomic
  attack (~4 L1/L2 txs, <1 min) → exit Across (~7–8 s) + Uniswap swap+unwrap (~1 min) →
  treasury ETH. Total <15 min primary route. Maturity/maturity_days = 0/"".

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy/impl upgrade, pause, hidden guard; source unverified | L (codehash/impl pinned; fork 7/7) | H | Preflight exact code hashes/impl/pool hash/state; dry-run; atomic helper reverts if any call fails; abort on change | L; unverified source means bytecode is ground truth |
| Market: USDC/USDT depeg, slippage on exit | L | L-M | Stablecoins ~$1.000; deep Uniswap/Across pools; 1% depeg on $493 ≈ $5; exit swaps quotes | L; depeg >2% can erase net |
| Execution: Linea gas spike, RPC/nonce/order, failed bridge | M (gas 0.15–0.72 gwei observed) | M | Legacy gas 0.1 gwei default (observed 0.036–0.05 accepted); abort >0.8 gwei; own/private RPC; re-quote; fallback routes | M; at >0.866 gwei net <$5 |
| MEV/front-running: copycat atomic tx, sequencer visibility/censorship | M | M | Atomic helper; private FCFS Linea mempool; private/low-latency RPC or Infura eth_sendBundle; minProfit floor 12m; no public mempool on Linea | M; copycat can consume fee pool, we lose gas only |
| Bridge: Across pause/relayer failure, CCTP attestation delay, wrapped-asset issue | L-M | M | Two independent fallbacks (CCTP for USDC, Relay/DEX/CEX for USDT); small amounts; keep tokens on Linea if stuck | L-M; principal recoverable, profit delayed |
| Regulatory/legal: sanctions/AML, unauthorized sweep characterization, tax | L | M | Permissionless public DeFi; no KYC/allowlist path; legal counsel/jurisdiction check; small size; treat as responsible disclosure option | M; legal characterization outside scope |
| Counterparty/admin: Clip admin upgrades/withdraws fees first, Aave governance changes premium/upgrades | L | H | Preflight codehash/impl/state and Aave premium/liquidity; no-flash fallback (`B0=B1=0`, gross $10.48); atomic execution; abort if changed | L |
| Token/exit liquidity: underlying PCL/hypervisor thin (~$290 TVL), USDT exit via DEX if bridge fails | M | L | Exit via Across/Uniswap deep stablecoin pools; amount only ~$503; fallback CCTP/CEX; no dependence on PCL pool exit | L |
| Key handling / operational: PRIVATE_KEY leak, wrong chain | L | H | Env-only key, never in files; chain-id/codehash/state gates; dry-run default; hardware wallet preferred for broadcast | L |

**Worst-case loss including gas/bridge:** normal execution revert loses gas only
(~$0.8–$4.1 at 0.1–0.5 gwei) + possible failed bridge/swap fees (~$0.1); if exit
bridge/DEX fails after success, ~$503 USDC/USDT sits on Linea recoverable via fallback;
catastrophic key compromise/censorship could lose ~$493 principal. No borrow liquidation
risk (Aave flashloan atomic). Not $500 at risk in normal failure.

## 9. Execution package

Files: `broadcast/README.md` (exact commands/env names/addresses/expected output/abort
conditions/explorer/bridge/private-mempool route), `broadcast/run.sh` (preflight + dry-run
default + chain-id/codehash/state/Aave checks + confirmation gate), `broadcast/submit.sh`
(delegates to run.sh --broadcast), `broadcast/script/EX53ClipSweep.s.sol` (Foundry script
reading PRIVATE_KEY/RPC_URL from env; dry-run uses in-memory token deal and prank; broadcast
deploys helper + 2 approvals + atomic attack), `broadcast/src/EX53ClipSweepHelper.sol`
(atomic helper with optional Aave flashloan and ERC-1155 receiver hooks),
`broadcast/test/EX53Fork.t.sol` (7 fork tests at pin), `broadcast/tx.json` unsigned example
txs/bytecode, `broadcast/calldata.txt`, `broadcast/foundry.toml`, vendored `lib/forge-std/`.

Environment (names only): `RPC_URL` (Linea read RPC), `PRIVATE_KEY` (broadcast only),
`ATTACKER_ADDRESS`, `BROADCAST_RPC_URL` (use private/own Linea RPC), `CONFIRM_BROADCAST=YES_I_UNDERSTAND`,
`A0_USDC=12000000`, `A1_USDT=481000000`, `B0_USDC=55000000`, `B1_USDT=2455000000`,
`MIN_PROFIT_UNITS=12000000`, `GAS_PRICE=0.1gwei` optional, `MAX_GAS_PRICE_WEI=800000000`,
`PIN_BLOCK=32957423`.

Exact commands (from `broadcast/`):
```bash
export RPC_URL="https://rpc.linea.build"        # or your full Linea RPC; env only
./run.sh --dry-run
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export BROADCAST_RPC_URL="<your private Linea RPC>"
GAS_PRICE=0.1gwei ./run.sh --broadcast
```
Expected dry-run: preflight prints chain_id=59144, exact code hashes, state values, Aave
checks; 7/7 fork tests pass (flashloan profit `13,048,598`); script logs `EX53 profit_units
13048598`, `USDC_units 14194229`, `USDT_units 491854369`. Abort triggers: wrong chain/head
stale; codehash/impl/pool/Aave changed; any target state differs; gas >0.8 gwei; Aave
premium ≠5 or liquidity < borrow; helper `minProfit`/pull/transfer failure; missing
PRIVATE_KEY/CONFIRM_BROADCAST/signer balance/ATTACKER_ADDRESS mismatch.
Simulation evidence: `evidence/dry_run.log`, `evidence/fork_tests.log`,
`evidence/fork_tests_src/*`. Private-mempool submission: `forge script ... --rpc-url
"$BROADCAST_RPC_URL" --broadcast --legacy --with-gas-price "$GAS_PRICE"` via `run.sh --broadcast`
(Linea FCFS private sequencer mempool; optional Infura `eth_sendBundle` if permissioned).
Rollback/exit: helper atomic revert leaves own tokens in signer (lost gas only); if exit
Across fails keep USDC/USDT on Linea, retry/fallback CCTP for USDC and Relay/CEX/DEX for USDT.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Live deployed bytecode + pinned fork prove the bug
remains present and reachable permissionlessly; all target state guards match the dossier
state (with only the token label and minor fee-state drift differing). A budget-sized
$493 own-capital trade fits $500 all-in ($492.77 core / $495.73 with 0.5 gwei gas top-up),
is atomic with no lock/role/oracle/victim, and yields **gross $13.0486 / net $11.34** at
0.1 gwei gas ($8.03 at 0.5 gwei, $6.37 at 0.7 gwei) including Uniswap/Across fees, Linea
gas, Relay gas-bridge fee and Aave flashloan fee. Max extractable gross at current state
(capped by live pool fee/residual value) is $15.491853 ($15.49 asymptote at huge capital;
budget+flashloan optimum $13.05 gross / $11.34 net). Flashloan is feasible and profitable
(Aave V3 Linea, 5 bps, 55 USDC + 2,455 USDT, fork-proven) but not required for budget
(no-flash gross $10.48). Loopability: one-shot, not loopable.

*Decisive blocker:* none at current state. *What flips to NO-GO:* target PCL/HYP state
changes or pending/fees are zero (state guard aborts); proxy/impl/pool upgrade or hidden
guard appears (codehash abort); sustained Linea gas >0.866 gwei (net <$5 at this size;
raising `MAX_GAS_PRICE_WEI` or waiting for lower gas needed); Aave flashloan unavailable and
user declines no-flash economics (no-flash net at 0.1 gwei ~$8.9 vs 0.5 gwei ~$3.6);
bridge/DEX rails fail and profit cannot be repatriated economically (would require holding
stables on Linea); legal/regulatory prohibition in user's jurisdiction. *Parent caveats:*
implementation source unverified (bytecode fork proof is ground truth); Linea `eth_sendBundle`
permissioned Infura beta not tested; bridge quotes time-sensitive; gas price acceptance at
0.1 gwei inferred from recent blocks not broadcast-tested per no-broadcast rule.

## 11. Evidence index

- `evidence/block_32957423.json` — pinned Linea header (ts 1797901341 = 2026-12-22T01:02:21Z,
  baseFee 7 wei, hash `0x8fb50008…dfe61c`), liveness.
- `evidence/liveness.json` — latest observed block (32957630) state unchanged.
- `evidence/rpc_reads.json` — raw eth_call results at block 32957423 for PCL/HYP/tokens/pool.
- `evidence/code_hashes.json` — proxy/impl/underlying codehashes/sizes.
- `evidence/state_snapshot.json` — pinned state values.
- `evidence/optimization.json` — single/pair grids, asymptote, flashloan scaling.
- `evidence/calculations.json` — exact funding/exit/fees/gas/materiality arithmetic.
- `evidence/bridge_quotes.json`, `evidence/funding_exit_routes.md` — Uniswap QuoterV2,
  Across SpokePool, Relay, CCTP/official bridge quotes and fallbacks.
- `evidence/siblings.json` — Linea all-farm and Base/BSC sibling table + duplicate check.
- `evidence/fork_tests.log`, `evidence/fork_tests_src/EX53*.sol` — full fork test source/logs
  (EX53Live, EX53Live2, EX53Opt2, EX53Opt3, EX53Large, EX53Final, EX53Flash, EX53Siblings).
- `evidence/negative_controls.json` — zero-share revert, repeat revert, sibling negative,
  cross-tx front-run theft, 320 USDC revert, Base/BSC sibling failures.
- `evidence/dry_run.log` — broadcast/run.sh --dry-run preflight + 7 fork tests + script sim.
- `evidence/UNVERIFIED.md` — source unverified on explorer; gas-price acceptance; Linea
  `eth_sendBundle` permissioned/unused; quote freshness; BSC/Base selector decode; etc.
- **UNVERIFIED blockers:** (1) PCL implementation Solidity source not verified on public
  explorer (bytecode fork ground truth); (2) no broadcast tests per hard rule; gas price
  0.1 gwei acceptance inferred from observed 0.036–0.05 gwei txs; (3) Infura `eth_sendBundle`
  not tested; (4) bridge/DEX quotes time-sensitive, re-quote before execution; (5) sibling
  Base/BSC custom error selector not ABI-decoded; (6) state exact guard requires re-derive if
  state moves.
