# EX-353 — BaseStonk — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:50Z / Base block 77058887
**Dossier:** `extractables/executable_now/EX-353-basestonk-basket-spot.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and still live** at fresh Base block **77058887** (hash
  `0xf3fd60c51b99ec93aa12a6bb40799d5fa757267d57eca65427395b8c10395072`, timestamp
  `1798602153` = 2026-12-30T03:42:33Z): FOMOO V6 `HolderRewards`
  `0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA` (codehash
  `0xb46bbf7dd8e67bac1d532558831d6e2744c3561260a2f82e076955a182d11d92`) still holds
  **195,090,901,688,071 wei WETH** equal to `fillableFor(0)`; `payoutFloor` reads raw V2 pair
  `balanceOf` on the stored 1-hop WETH→MIGGLES route `0x17A3Ad8c74c4947005aFEDa9965305ae2EB2518a`,
  so a direct WETH donation inflates implied MIGGLES price and reduces required MIGGLES, while
  `pair.skim()` recovers the donation.
- **Fork-proven atomic path at fresh pin:** **Morpho Blue** `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`
  offers **zero-fee** WETH flashloans (live WETH balance **93,931.305713865969714167 WETH**).
  Borrowing 2,000 WETH, buying 30 MIGGLES for `22,930,516,326,754` wei, donating the rest,
  filling slot 0 (payout `195,090,901,688,071` wei), and skimming recovered all 2,000 WETH plus
  `172,160,385,361,317` wei WETH profit and `19,357,223,161,065,036,561` wei leftover MIGGLES.
  Negative control without donation loses WETH (buying 300 MIGGLES for 229,305,704,293,838 wei
  yields payout below cost).
- **Economics are far below $5:** gross payout **$0.300997** at Chainlink ETH/USD
  **$1542.85486348**; optimal exact-out MIGGLES cost $0.012551 => net before gas **$0.288446**;
  Forge simulation estimates **2,378,119 gas**, max-fee cost **0.0000256 ETH = $0.0395** (actual
  at base fee $0.0184); Across at profit amount returns **AMOUNT_TOO_LOW** (min ~0.0004 WETH);
  topping up to 0.0004 WETH costs a **$0.01653** fee => all-in net **~$0.2324** (base-fee case
  ~$0.254). Minimum capital with zero-fee flashloan is **gas only ~$0.04 << $500**.
- Single-use, one slot, no repeatable stream; sibling scan of all **959** Base reward
  distributors finds only **90** basket-enabled contracts; largest fillables are COBIECAP
  `2 × 20.545307 USDC` and JEWELS `2.092156 USDC` but both `fillBasket` revert **EmptyRoute** at
  pin; PAYD 6303.969 BSTONK ≈ **$1.558**; none yields verified ≥$5.
- **Verdict: NO-GO** (`no_go`), confidence HIGH.

## 1. Dossier re-derivation against live state

- **Chain / pin.** Base mainnet chain id **8453**; fresh exact pin **77058887** hash
  `0xf3fd60c51b99ec93aa12a6bb40799d5fa757267d57eca65427395b8c10395072` timestamp 1798602153
  (2026-12-30T03:42:33Z), base fee `0x4c4b40` = 5,000,000 wei (0.005 gwei). Dossier pinned
  76390000; chain advanced 666,887 blocks since; all target state re-read fresh.
- **Code hashes / sizes at pin** (`evidence/live_state_raw.json`):
  - Rewards `0xE7aF...`: 24,562 B, keccak `0xb46bbf7dd8e67bac1d532558831d6e2744c3561260a2f82e076955a182d11d92` (matches dossier truncated hash `0xb46bbf7dd8e67bac...`).
  - V2 pair `0x17A3...`: 11,293 B, `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5`.
  - ConvertPricing `0x0d4d...`: 15,997 B, `0xe65e03c4302bbf34aaad816bbf4ecec13fbccbd56af35c78c3667b472c095e92` (matches docs).
  - MIGGLES `0xB1a03...`: 2,603 B, `0xe9c889429bc3801eec6fea7ef107e7345a6084a65b0b0d28190da2ee1456be35`; WETH 2,041 B.
- **Bug path in deployed code (re-derived from source `hooks__HolderRewards.sol` +
  `libraries__ConvertPricing.sol` + live calls):** `fillBasket(uint256,uint256,Hop[],Hop[],address,address)`
  selector `0xfd8ef1e3` is external `nonReentrant` only (no role). It calls `_floorFor` →
  `ConvertPricing.payoutFloor`: when `payoutToken != dollar && hops.length > 0`, it overwrites
  `usdPayout = marketUsdPerAsset(...)`; for the stored 1-hop V2 route,
  `impliedUsdPerAsset` probes `0x3850c7bd`/`0x97ce1c51` (fail on V2 pair) then falls back to
  `quoteWhole = WETH.balanceOf(pair)`, `assetWhole = MIGGLES.balanceOf(pair)` raw balances instead
  of `getReserves()`. Donating WETH directly to the pair raises `quoteWhole` without reserves;
  `pair.skim()` later returns `balance - reserve` to attacker. `fillBasket` then pulls reduced
  MIGGLES via `transferFrom` and pays WETH `pairOut` to caller.
- **Live state at fresh pin (raw calls in `evidence/live_state_raw.json`):**
  - Rewards WETH balance **195,090,901,688,071 wei**; MIGGLES balance 0; `fillableFor(0)` =
    **195,090,901,688,071**; `basketSize()` = 1; `basketSlot(0)` = MIGGLES weight 10000
    reserve 0 pairRetired 0; `convertHopCount(0)` = 1; `rewardToken()` = WETH;
    `dollar()` = USDC; `gate()` = `0x27538A...`.
  - V2 pair `token0=WETH`, `token1=MIGGLES`; `getReserves` = WETH
    `87,206,323,662,512,299,020`, MIGGLES `114,435,390,206,021,529,009,224,124`; actual
    `balanceOf(pair)` equals reserves exactly (no pending donation).
  - Chainlink ETH/USD `0x71041d...` at pin: answer `154,285,486,348` (8 dec =
    **$1542.85486348**), updatedAt 1798601632 (fresh).
- **Fresh fork proof** (`evidence/fork_poc_run.log`, test source `evidence/poc_test_source.sol`):
  - deterministic 2000 WETH donation: `amountIn_weth=22,930,516,326,754`,
    `payout_weth=195,090,901,688,071`, `mig_required=10,642,776,722,011,033,734`,
    `mig_left=19,357,223,277,988,966,266`, `weth_profit=172,160,385,361,317` (test PASS).
  - Morpho zero-fee flashloan: borrow 2000 WETH; `fl_balance_after_skim =
    2,000,000,172,160,385,361,317`; after Morpho pulls 2000 WETH, owner keeps
    `172,160,385,361,317` WETH + `19,357,223,161,065,036,561` MIGGLES; PASS.
  - negative control no donation: buy 300 MIGGLES for `229,305,704,293,838` wei; required
    `254,724,191,615,270,510,853` MIGGLES; WETH ends below start (PASS, expected loss).
- **Difference table (full in `evidence/dossier_reconciliation.md`).**

| Dossier claim | Fresh pin 77058887 | Difference |
|---|---|---|
| Pin 76390000 hash 0x3b9251... | Pin 77058887 hash 0xf3fd60c5... timestamp 1798602153 | advanced 666,887 blocks; state re-read |
| Rewards WETH/fillable 195090901688071 | unchanged 195090901688071; fillableFor(0) equal | still live, same payout |
| Pair reserves 86.562491e18 WETH / 115.127193e24 MIGGLES | 87.206323e18 WETH / 114.435390e24 MIGGLES; balances==reserves | ordinary trading drift |
| amountIn_weth 22,624,450,445,394 | 22,930,516,326,754 | +306,065,881,360 wei |
| mig_required 10,710,419,951,991,329,250 | 10,642,776,722,011,033,734 | −67.64 MIGGLES |
| weth_profit 172,466,451,242,677 | 172,160,385,361,317 | −306,065,881,360 wei |
| ETH $1538.71 / payout $0.30019 | ETH $1542.85486348 / payout **$0.300997** | price changed |
| Net ≈$0.2877 before gas | optimal net before gas $0.288446; after max-fee gas $0.24895; after Across fee **$0.2324** | dossier omitted gas + bridge |
| "no flash loan required if attacker has capital" | 2000 WETH donation >$500; **Morpho Blue zero-fee flashloan** works (fork-proven) | dossier missed feasible lender |
| Other slots "TOOTSIEROLL ~$0.173, JESSE ~$0.576, COBIECAP ~$41" | 959 rewards scanned, 90 basket-enabled; COBIECAP $41.09 but reverts **EmptyRoute**; JEWELS $2.092 also EmptyRoute; PAYD **$1.558** BSTONK; JESSE $0.288 USDC; FOMOO $0.301; MSM BYEMONEY dust | dossier incomplete/misvalued; none ≥$5 reachable |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base (canonical).** Ethereum `L1StandardBridge`
  `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (2,513 B code) / `OptimismPortal`
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (2,096 B code) / `L1CrossDomainMessenger`
  `0x866E82a600A1414e583f7F13623F1aC5d58b0Afa`; deposit ETH ~1–3 min, cost = L1 gas only.
  ETH is the native Base gas token; WETH is `0x4200...0006` (wrap/unwrap 1:1). Gas-token
  acquisition is simply ETH on Base; fallback Across V3 SpokePool Base
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` (680 B code) from Ethereum or CEX withdrawal.
  For this exploit, flashloan supplies all WETH; wallet only needs ~$0.04 Base ETH for gas
  (a $500 budget already covers it; a bridge deposit of $0.04 is uneconomic due fixed L1 gas).
- **Base → Ethereum (repatriation).** Across V3 SpokePool Base
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, WETH/ETH route. Live Across API quote at the
  exact profit amount `195,090,901,688,071` wei returns **`AMOUNT_TOO_LOW — Sent amount is too
  low relative to fees`**; probes show minimum ~`0.0004 WETH` (3e14 wei also AMOUNT_TOO_LOW;
  4e14 wei succeeds with `totalRelayFee.total = 10,716,167,685,105` wei = **$0.016534**,
  estimated fill 6 s). At 0.001 WETH fee is 10,986,988,373,848 wei. Fallback canonical Base
  `L2StandardBridge 0x4200000000000000000000000000000000000010` → Ethereum
  `L1StandardBridge` requires 7-day challenge + L1 gas (uneconomic for $0.30); CEX withdrawal
  minimum/fee >$5. **Net repatriated value:** user must temporarily add ~0.000213 WETH to reach
  0.0004 WETH, fee $0.01653; after gas ($0.0395 max fee; $0.0184 at base fee) and bridge fee,
  all-in net **~$0.2324** (base-fee case ~$0.254). Still far below $5; direct amount cannot be
  bridged without top-up.
- **Net repatriated value after all bridge/swap costs: ≈$0.232** (assuming max-fee gas; range
  $0.23–$0.25).

## 3. Private mempool / front-running

- **EVM route:** Base is an OP Stack L2; its sequencer has **no public mempool** — normal RPC
  transactions are sent directly to the sequencer for ordering (priority fee / FCFS). Flashbots
  Protect is Ethereum-mainnet only; no canonical Base private relay is documented for this
  path. Options: submit directly to the Base sequencer RPC via your own node/localhost or a
  private/priority endpoint (bloXroute Protect Base if account; otherwise direct sequencer RPC).
  Submission command is simply `forge script ... --rpc-url "$RPC_URL" --broadcast` or
  `CONFIRM_BROADCAST=YES ./submit.sh`; never use a public RPC if racing copycats.
- **Copycat analysis:** a searcher who sees the pending calldata can copy the 2000-WETH
  Morpho flashloan + fillBasket + skim bundle for itself. Because `fillBasket` pays the caller and
  slot balance is single-use, whichever tx lands first drains the 195e12 wei WETH. Mitigation:
  helper is owner-gated and atomic; single tx means first inclusion captures or reverts if slot
  already filled (no partial loss beyond gas); submission via direct/private route; min payout
  check prevents loss if state changes. Value at stake ($0.30) is below MEV searcher gas/bribe
  threshold, so copycat risk is low but non-zero.

## 4. Flashloan feasibility

All hypotheses tested with live reads at block 77058887 and fork proof where practical:

1. **Atomic flashloan of required asset (WETH) — FEASIBLE, ZERO FEE, fork-tested.**
   Provider: **Morpho Blue** `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` on Base (15,623 B
   code). Live WETH balance at pin = **93,931.305713865969714167 WETH** (`balanceOf` raw
   `93,931,305,713,865,969,714,167`). Interface: `flashLoan(address token, uint256 assets, bytes
   data)` calling back `onMorphoFlashLoan(uint256 assets, bytes data)`. Amount: **2,000 WETH**
   (or optimized ~2,000). Fee: **0 wei (0 bps)** — `test_morpho_flashloan` borrowed 2,000 WETH,
   repaid exactly 2,000 WETH via `transferFrom`, kept profit; no fee pulled. Repayment path:
   borrowed 2,000 WETH → buy 30 MIGGLES (`22,930,516,326,754` wei) on pair → donate remaining
   `1,999,999,977,069,483,673,246` WETH to pair → `fillBasket(0, 195,090,901,688,071, ...)`
   pulls `10,642,776,722,011,033,734` MIGGLES and sends `195,090,901,688,071` WETH → `pair.skim`
   recovers donation → reserve `2,000.000172160385361317` WETH → Morpho pulls 2,000 WETH,
   leaving `172,160,385,361,317` wei WETH + leftover MIGGLES. **Net after fee = +$0.288 before
   gas** (gas ~$0.018–0.040). Other lenders checked with numbers: Aave V3 Pool
   `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` exists with `FLASHLOAN_PREMIUM_TOTAL=5`
   (0.05% = 5 bps; on ~658 WETH needed to fully suppress MIGGLES cost, fee 0.329 WETH ≈ $507
   >> $0.30 payout) → unprofitable; Balancer V2 Vault `0xBA12...` exists with
   `getFlashLoanFeePercentage()=0` but only **20.9007 WETH** total balance at pin, limiting
   donation and profit (~$0.06 before gas); Uniswap V3 WETH/USDC pools charge pool fee
   (0.01–0.05%) > payout at needed size; Uniswap V2 flash swap 0.3% > payout. Morpho is the
   decisive feasible provider.
2. **Acquisition-only flashloan — feasible in the same atomic call.** The borrowed WETH buys
   the required 30 MIGGLES (`22,930,516,326,754` wei) before donation; no own token capital is
   needed. Minimum own capital = gas only. (Without flashloan, same-tx donation capital is
   2,000 WETH ≈ $3.086M > $500 budget.)
3. **LP/receipt/PT token flashloan — applicable but unnecessary.** The V2 LP token exists at
   pair `0x17A3...` (fee 0.3% swap + standard pair mint/burn), but a WETH flashloan from Morpho
   is zero-fee and simpler; LP flashloan would add 0.3% fee and not avoid donation mechanics.
4. **Flashloan + collateralized loop — N/A.** Atomic zero-fee Morpho loan already covers the
   entire capital requirement; no collateral/loop is needed or beneficial.
5. **Cross-chain / non-atomic variant — not needed; also infeasible under budget.** Atomic on
   Base proven. Without flashloan and with ≤$500 capital (≤0.324 WETH donation at $1542.85),
   the raw-balance inflation factor is only `(87.206+0.324)/87.206 = 1.00372`, reducing required
   MIGGLES only from ~254.72 to ~253.78; exact approximate P&L is payout $0.3010 − MIGGLES cost
   ~$0.2993 = **~$0.0017 before gas** (negative after $0.018–0.04 gas). Larger own donation
   requires >$500 and is unnecessary because Morpho fee is 0.
6. **Final determination:** **feasible** (provider Morpho Blue, asset WETH, amount 2,000 WETH,
   fee 0, repayment 2,000 WETH atomic after skim, net before gas +$0.288). Recorded
   `flashloan_feasible=true`, provider Morpho Blue, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **$0** (atomic zero-fee Morpho flashloan 2,000 WETH,
  no own WETH required; MIGGLES is bought from borrowed WETH); gas only:
  Forge script dry-run at pin estimates **2,378,119 gas**, max fee 0.0107647 gwei =>
  **0.0000255997375993 ETH = $0.03949** (base-fee-only 0.005 gwei => $0.01835). Plus optional
  Across bridge top-up/fee ($0.01653) for repatriation. All-in minimum capital **~$0.04** (use
  $0.02–0.04 depending on gas; far below **$500**). No lockup: donation recovered in same tx.
- **Fits $500?** Yes, with >10,000× headroom; not capital-gated.
- **Loopability:** **No.** Single-use slot: after one `fillBasket`, `pairRetired` consumes the
  entire `fillable` and contract WETH balance goes to 0; no auto-compounding stream, no epochs,
  no referral/vesting; loops 0; cumulative profit = one-time $0.232 all-in. No time accrual and
  no maturity.

## 6. Maximum profit and siblings

- **Optimized target profit:** contract WETH balance caps payout at **195,090,901,688,071 wei
  = 0.000195090901688071 WETH = $0.300997** at ETH $1542.85486348. Optimal exact-out MIGGLES
  purchase costs **8,134,810,803,498 wei WETH = $0.012551**, so maximum net before gas is
  **$0.288446** (buying 30 MIGGLES and selling leftover gives $0.288309). After max-fee gas
  $0.03949 and Across fee $0.01653: **$0.2324**; at base-fee gas: ~$0.254. Absolute ceiling $0.
  3010 even with zero gas/fees — still **16.6× below $5**.
- **Sibling scan (Base, fresh pin):** 959 Base `HolderRewards` distributors enumerated from
  BaseStonk API (`features=rewards`); on-chain `basketSize()` all 959: **90** have baskets, 87
  revert (non-basket older versions), 0 unresolved non-basket; scanned slots/rewardToken/balance.
  Top priced fillables (`evidence/siblings_summary.json`, raw `siblings_scan_raw.json`):

| Target / distributor | Chain | Address | Fillable / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| COBIECAP rewards | Base | `0x187f8815627a2290b353cfd8014af95d5df0ee7d` | 2 slots × 20.545307 USDC = **$41.0906** | $0.00 | **Blocked: `fillBasket` reverts `EmptyRoute`** (pairQuoteIssuer=0, payoutQuoteIssuer=0 at pin); slot1 token 0 bytes code, slot2 TSLAc code `0xef` |
| JEWELS rewards | Base | `0xadcef8544d1edd8310360a1b1bd1f9940197a7eb` | 2.092156 USDC | $0.00 | **Blocked: `fillBasket` reverts `EmptyRoute`** at pin |
| PAYD rewards | Base | `0x8906d6d2846f6d9b81710ef6f6c943db0c03c06d` | 6303.969009 BSTONK | **$1.558** at BSTONK $0.00024716 | live fillable, hops=2; requires PAYD input (call reverts allowance, not free); <$5, exploitability unverified |
| **FOMOO rewards (target)** | Base | `0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA` | 0.0001950909 WETH | **$0.301** gross / $0.232 all-in | fork-proven; <$5 |
| JESSE rewards | Base | `0x9857af84e9e64d65a4e600635e4d49e67bbc0726` | 0.287957 USDC | $0.288 | slot2 fillable; small; no manipulation route verified |
| MSM rewards | Base | `0xe3f8bab47874c13aaff91c97936a9be8ad8c878c` | 6901.59 BYEMONEY (`0xa12a...`) | **$0.00024** | BYEMONEY DEX price $3.434e-8 (Uniswap $3.05k liq); dust |
| TOOTSIEROLL rewards | Base | `0xef0c30b2092ce9bf8f4e097d066285b3b6164506` | 0.0016925 wtTR (Tootsie Roll ST0x) | <$0.10 | hops=0; small |
| BASIC / MEMEX500 / BOWL / other BSTONK rewards (aggregate) | Base | multiple (see `siblings_summary.json`) | ~800+ BSTONK across distributors | **<$0.25** | each <$0.04; total BSTONK-equivalent ~$1.8; <$5 |
| GAYBORHOOD / DEEZDOUGHNUTS / WENDYS / MELON (ST0x stocks) | Base | multiple | 0.0199 wtGRND / 0.00746 wtDNUT / 0.00382 wtWEN / 0.00365 wtPLBY | each <$0.10 | hops=0, tiny unit amounts |
| Robinhood Chain 4663 / Arc 5042 deployments | RH/Arc | launcher/hook/rewards factories (per docs) | no basket vaults / RoutedQuoteGate | $0 | docs state no basket surface; no ConvertPricing basket path; not counted |

- **What caps total:** contract WETH balance ($0.301) and single-use; overall siblings cap
  individually <$5 after verified blockers; even crude sum of all prices across 90 basketed
  contracts is ~$4.5–5 before gas/slippage and many are EmptyRoute/untradeable, with per-contract
  gas ~$0.02 and route risk.
- **Duplicate/overlap checks:** `pocs/INDEX.csv` has only EX-353 for BaseStonk/FOMOO; grep over
  all existing `execution-campaign/reports` (332 folders) finds no BaseStonk/FOMOO/0xE7aF target
  report (EX-48 Boxa V1 is a different protocol's HolderRewards; no overlap). No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** none. `fillBasket` is permissionless and atomic; no oracle print, epoch, keeper,
  victim or admin action required. Any actor can execute at next Base block.
- **Locks:** no lock; donation recovered in the same transaction via `skim`; maturity_days = 0,
  maturity_date = none.
- **Dated calendar (if ever broadcast):** T0 = deploy helper tx (Base block ~N, gas ~1.47M),
  T0+1 block = `attack()` tx with Morpho flashloan/fill/skim (gas ~0.91M), ~6 s later Across
  fill to Ethereum; no maturity wait; all-in net <$0.26. Because NO-GO, no execution scheduled.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: slot already filled by another actor / ConvertPricing upgrade / route refresh | M | M | Fresh pin fillableFor=0.195e12; script checks fillable>0 and payout>=fillable; atomic revert; owner-only helper | Tx reverts, gas-only loss |
| Market: MIGGLES price/slippage/liquidity moves; BSTONK/stock marks thin | M | L | Optimize exact-out purchase; fork test at fresh pin; pair reserves read on-chain; no oracle mark counted | Profit ±$0.01; still <$5 |
| Execution: gas spike, RPC/nonce failure, helper deploy succeeds but attack reverts | M | L | Max-fee gas estimate 2.378M = $0.0395; atomic attack; test dry-run; preflight checks | Loss gas ~$0.02–0.04; helper holds no funds |
| MEV/copycat: public submission racing the same fillable WETH | L | M | Base sequencer no public mempool; direct/private endpoint; single atomic tx; owner-gated; value $0.30 likely below searcher threshold | Could lose opportunity, no capital loss |
| Bridge: Across minimum/fees; profit below direct bridge minimum | H | M | Quote measured: direct AMOUNT_TOO_LOW; top-up to 0.0004 WETH; canonical bridge 7d+L1 gas not economic | Repatriation reduces net to ~$0.23 |
| Regulatory/legal: tokenized stock/B20 assets, securities labels on partner tokens; no KYC for contract call | L | M | Exploit touches only WETH/MIGGLES/base market; no stock token in target path; read-only/local package | none material |
| Counterparty/admin: BaseStonk/ConvertPricing libraries immutable; retired V6 rewards not upgradeable; owner cannot pause fillBasket | L | M | Codehash fixed; no admin role in path; source matches docs | Route refresh by anyone could change path before tx (re-read state before broadcast) |
| Token behavior: MIGGLES standard ERC20 (no fee-on-transfer observed; transfer/approve fork works); reward WETH standard | L | L | Fork test executes real ERC20; arrived check in fillBasket; pair swap/skim verified | none |
| Capital/atomicity: using non-atomic 2000 WETH donation instead of flashloan | L | H | Package uses zero-fee Morpho flashloan; do not pre-send donation outside atomic tx | If misused, $3.09M donation at risk; documented |

- **Worst-case loss:** recommended atomic package loses only gas on revert (**~$0.02–0.04**;
  max-fee reserve 0.0000256 ETH = $0.0395). If someone follows the non-flashloan manual path and
  sends 2000 WETH to the pair outside the atomic tx, worst-case loss is up to **2,000 WETH
  (~$3.09M)** (anyone can `skim` it). No bridge/bridge-loss exposure if profit <$0.30; if
  attempting repatriation, top-up exposure capped ~$0.33 returned minus fee. Not a capital-loss
  risk at recommended sizes beyond gas.

## 9. Execution package

- Files: `broadcast/README.md` (commands/env names/addresses/preflight/expected output/explorer
  links/private mempool/rollback), `broadcast/run.sh` (default dry-run at fork block 77058887;
  chain-id 8453 check; broadcast only with `CONFIRM_BROADCAST=YES --broadcast`),
  `broadcast/submit.sh` (refuses without explicit `CONFIRM_BROADCAST=YES` and env `RPC_URL`/
  `PRIVATE_KEY`), `broadcast/src/BaseStonkExploit.sol` (owner-gated helper with Morpho
  flashLoan callback, buy MIGGLES, donation, fillBasket, skim, repay, unwrap/send profit),
  `broadcast/script/Exploit.s.sol` (reads `PRIVATE_KEY` via `vm.envUint`, checks chain id 8453,
  deploy + attack; dry-run uses ephemeral key if absent), `broadcast/unsigned_tx.json`
  (deploy bytecode + attack calldata, chainId 8453), `broadcast/foundry.toml`.
- **Commands:** `cd execution-campaign/reports/EX-353-basestonk-basket-spot/broadcast && ./run.sh`
  (dry-run). Broadcast (not recommended):
  `export RPC_URL=... PRIVATE_KEY=...` then `CONFIRM_BROADCAST=YES ./submit.sh`.
- **Expected output:** dry-run simulation at block 77058887 logs `Done(payout:
  195090901688071, wethProfit: 172160385361317, migglesLeft: 19357223161065036561)`,
  `Estimated total gas used for script: 2378119`, `Estimated amount required:
  0.0000255997375993 ETH` (see `evidence/broadcast_dryrun_summary.txt`). Post-flashloan
  owner receives ~0.00017216 WETH unwrapped to ETH + ~19.3572 MIGGLES.
- **Preflight/abort conditions:** chain id 8453; `fillableFor(0) > 0`; pair token0=WETH,
  token1=MIGGLES; reserves nonzero; `sum(r0,r1) > MIGGLES_BUY`; payout >= fillable; post-skim
  WETH > 2000 ether; wrong state → atomic revert.
- **Private mempool:** Base sequencer no public mempool; direct/private endpoint or own node;
  no Flashbots Protect on Base. Copycat analysis §3.
- **Rollback/exit:** helper owner-only; `attack()` reverts atomically if any step fails; if
  deployed but not called, holds zero assets. If a user accidentally sends tokens to helper, no
  rescue function; do not do that. Never pre-donate WETH to pair outside atomic tx. Repatriation
  top-up/fee documented; no token lock.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified facts: (1) live target payout is only **195,090,901,688,071 wei
WETH = $0.300997** at pin ETH $1542.85486348; optimal all-in net after MIGGLES cost, max-fee
gas and Across fee is **~$0.2324** (ceiling $0.301 even with zero costs), ~16.6× below the
**$5** threshold; (2) single-use slot, zero loopability/time accrual — once filled, contract
balance is 0; (3) direct Across repatriation is AMOUNT_TOO_LOW (min ~0.0004 WETH) and canonical
bridge (7 days + L1 gas) / CEX min >$5 make exit uneconomic at this size; (4) sibling scan of
959 Base rewards finds all larger fillables blocked (COBIECAP/JEWELS `EmptyRoute`) or <$5
(PAYD $1.558 max), and no duplicate report target. Capital is not the blocker: zero-fee Morpho
flashloan makes min capital ~$0.04 gas-only, well under $500; `flashloan_feasible=true`.

**What would change the verdict:** FOMOO rewards WETH/fillable balance ≥ **0.00324 WETH**
(≈$5 at current ETH, i.e. ~16.6× current 0.000195 WETH) or ETH ≥ **$25,629**; or a new
permissionless path draining ≥$5 across multiple verified sibling slots with net-of-gas proof;
or a larger exploit on the same ConvertPricing bug. Current state does not meet any. Residual
caveats: PAYD/JESSE/stock-token sibling exploitability not exhaustively fork-tested (all
individually <$5); RH/Arc basket absence from docs not byte-level re-derived (no basket path
documented/code-verified in dossier).

## 11. Evidence index

- `evidence/live_state_raw.json` — raw RPC request/response pairs at Base block 77058887
  (header, chain id, gas price, code hashes of rewards/pair/libraries/providers, storage/state
  calls: fillableFor, basketSlot, convertHopCount, balances, reserves, Chainlink ETH/USD feed,
  GasPriceOracle L1/blob fees, Morpho/Balancer balances, Aave premium).
- `evidence/fork_poc_run.log` + `evidence/poc_test_source.sol` — Fresh fork PoC at 77058887:
  deterministic 2000 WETH exploit, zero-fee Morpho flashloan proof, negative control no-donation
  loss, with gas/logs.
- `evidence/broadcast_dryrun_summary.txt` — Forge script dry-run summary (gas 2,378,119, max-fee
  cost 0.0000255997375993 ETH, payout/profit/migLeft logs).
- `evidence/bridge_routes_raw.json` — Across API raw quotes (profit amount AMOUNT_TOO_LOW;
  0.0004/0.001 WETH fees) and route metadata; evidence canonical Base/Ethereum bridge code
  checks in live_state_raw/calculations.
- `evidence/siblings_scan_raw.json`, `evidence/siblings_summary.json`,
  `evidence/tokens_enumerated_959.json` — 959 Base rewardsDistributor enumeration, 90
  basket-enabled scan, slot fillable/hop/balance reads, sibling order/prices.
- `evidence/calculations.json` — exact arithmetic (gross/net, gas, bridge fee, min capital,
  flashloan hypotheses, sibling summary; all values internally consistent).
- `evidence/dossier_reconciliation.md` — claim-by-claim dossier vs fresh-pin differences.
- **UNVERIFIED:** sibling PAYD/JESSE/stock-token exploitability beyond fillable reads (each
  <$5; not needed for target verdict); RH/Arc no-basket conclusion relies on docs/dossier
  because target exploit is Base-local; exact POA/Morpho flashloan availability beyond pin
  assumed static (re-verify at broadcast). No material unverified dependency for FOMOO verdict:
  codehash, slot balance, pair reserves, ETH price, Morpho zero-fee flashloan, fork exploit,
  gas estimate and Across quote are all directly verified.
