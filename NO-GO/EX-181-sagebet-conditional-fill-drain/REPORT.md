# EX-181 — SageBet — `Market._fillOrdersShares` conditional-fill drain — Arbitrum One

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:36:00Z / Arbitrum One block **536389736**
(`0xef9a3daba0c71d48a635f9b7a404c095bd8ed03843d4b251d682404162b1b854`)
**Dossier:** `extractables/executable_now/EX-181-sagebet-conditional-fill-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug real, live and fork-proven at pin 536389736:** `Market._fillOrdersShares()` conditional-share branch
  pays `price * 1e6 / finalAmountShares` and `(1e6-price) * 1e6 / finalAmountShares` instead of
  `finalAmountShares * price / 1e6` and `finalAmountShares * (1e6-price) / 1e6`. A self-backed
  `limitOrderSell` pair on active markets M0–M3 drains **1,823,602 raw USDC.e ($1.823602)** in one EOA flow
  (fork PASS; gas 3,561,108 in test; market balances drop 1,749,647→1,005, 58,372→3,624, 56,641→1,893,
  56,223→1,475 raw).
- **All-in expected net now from ETH treasury ≈ $1.636** (gross $1.823602 − target gas $0.11006 at 20,098,000
  wei × 3,561,108 and ETH $1,537.77 − USDC.e→USDC swap $0.00019 − Across native-USDC fee $0.019698 − funding
  bridge fees + source L1 gas $0.05735). Optimized boundary F lifts gross to 1,831,528 raw ($1.831528); best-case
  net with Aave flashloan ~$1.67. **Still far below the campaign's $5 GO floor.**
- **Hard ceiling on extractable value:** all active USDC.e collateral across all 53 SageBet markets is
  **1,920,899 raw ($1.920899)**; M0–M3 account for 1,920,883 raw, three dust active markets hold 16 raw. Inactive
  markets `0xe8FB...` ($14.793106) and `0xD0fB...` ($1.846155, omitted by dossier) are `isMarketActive()==false`
  and `toggleMarketStatus()` is `onlyOwner` (Safe `0x35475f...`); fork negative control confirms `E1` revert.
- **Flashloan:** Aave V3 `flashLoanSimple` is feasible and fork-tested (aToken USDC.e liquidity
  473,669,658,682 raw/$473,669.66; `FLASHLOAN_PREMIUM_TOTAL=5` bps = 500 raw on 1 USDC; loan repaid same tx,
  net +1,823,102 raw after premium), but **unnecessary**—working capital is only $0.464.
- **Verdict: NO-GO** (profit < $5; no role/victim/gate). What flips it: owner Safe activates inactive market
  `0xe8FB...` (holding $14.793106) or `0xD0fB...` ($1.846155), or a new active market receives ≥ ~$6.5 USDC.e.

## 1. Dossier re-derivation against live state

- **Chain/pin:** Arbitrum One, chain id 42161. Fresh pin **536389736** (`0xef9a3dab...`, ts 1798144560 =
  2026-12-24T20:36:00Z, baseFee 20,014,000 wei, eth_gasPrice 20,098,000 wei). Dossier pin 536135000
  (`0xf768e6f2...`, 2026-12-24T00:50:02Z): public Arbitrum RPC prunes state that far back (`missing trie node`);
  archived dossier `inventory.json` at that block matches fresh pin exactly for all M0–M3 and inactive balances/
  flags. Fresh bids sanity read at block 536395215 confirms order book unchanged (`evidence/bids_live_check.json`).
- **Code unchanged:** M0 `0x7a67A8d7...BE7A`, M1 `0x5fddE22b...1915`, M2 `0x77da7f75...f20d`, M3
  `0x6Cf33B87...13eF` all runtime **19,729 B**, keccak `0x14653a5413b0ad001585c0f286cc722520d0e11c9e8442b84d33c8681a5d4786`
  (matches dossier inventory code_hash; same cluster as G7 markets). CTF `0x4D47db23...2Ef1` 21,159 B
  `0x43c3afd9...`; USDC.e `0xFF970A61...5CC8` 2,091 B `0x2d240bb4...`; G7 factory `0xd350c2B3...26B6` 16,321 B
  `0xa2b96b35...`. Sourcify exact sources saved: `evidence/source/{Market.sol,MarketFactory.sol,
  IConditionalTokens.sol}` + `evidence/sourcify_*.json`.
- **Bug path (deployed Market.sol):** `Market.limitOrderSell(outcome, price, amountShares)` (L124-145) transfers
  outcome ERC1155 tokens to Market, fills existing bids via `_fillOrdersShares(outcome, price, amountShares)`,
  then posts a conditional bid on the opposite outcome at `1e6-price`, backed by received outcome shares.
  `_fillOrdersShares` conditional branch (L319-356):
  ```solidity
  IConditionalTokens(conditionalToken).mergePositions(... finalAmountShares);
  _transferTokensWithFee(creator, price * 1e6 / finalAmountShares);       // wrong units
  _transferTokensWithFee(msg.sender, (1e6 - price) * 1e6 / finalAmountShares); // wrong units
  ```
  `mergePositions` adds `finalAmountShares` raw collateral to Market; wrong payouts sum
  `≈ 1e12 / F` raw instead of `F`. For any `F < 1e6` raw (1 USDC notional), `1e12/F > F`; choosing `F` such
  that `P(F) <= B + F` (pre-existing market USDC.e `B`) lets attacker profit `0.985 * P(F) - F`.
  `_transferTokensWithFee` (L489-499) sends `feeAmount = amount * 15000 / 1e6` (1.5%) to `feeRecipient` and
  `amount - feeAmount` to recipient; attacker is both conditional bid creator and caller, so net receives 98.5%
  of P; 1.5% leaks to feeRecipient. `marketBuy` uses correct formula and is used once on M0 to remove the
  blocking conditional bid on outcome1 (price 899999, 100000 shares, creator `0x25D3...`); `marketBuy(0,
  10_001, 1_000_000)` costs net 10,000 raw, yields 98,500 outcome0 shares (1.5% CTF fee) which are not counted.
- **Live state at pin 536389736** (`evidence/raw_rpc_pinned_536389736.json`):
  - 8 factories (G0 `0x1ab5...` through G7 `0xd350...`), 53 markets total: 27 active / 26 inactive at fresh
    scan. All 27 active markets had balances scanned; **active USDC.e markets = 13**, total USDC.e balance
    **1,920,899 raw ($1.920899)**:
    - M0 `0x7a67...BE7A`: active true, fee 15000, minAmount 10000, USDC.e `1,749,647`, conditionId
      `0xfe9a743c...`; `bestBid(0)` normal price 100000 shares 497,000,000 creator `0x2BCC...`; `bestBid(1)`
      conditional price 899999 shares 100000 creator `0x25D3...` (isConditionalTokenShares=true), 9 outcome1 bids.
    - M1 `0x5fdd...1915`: active true, fee 15000, min 10000, USDC.e `58,372`; outcome1 bestBid normal price
      800000 shares 62,500,000 creator `0x2BCC...` (2 bids).
    - M2 `0x77da...f20d`: active true, fee 15000, min 10000, USDC.e `56,641`; outcome1 bestBid normal price
      100000 shares 100,000,000 creator `0x2BCC...` (1 outcome0 bid, 3 outcome1 bids).
    - M3 `0x6Cf3...13eF`: active true, fee 15000, min 10000, USDC.e `56,223`; outcome1 bestBid normal price
      100000 shares 499,000,000 creator `0x2BCC...`; outcome0 bestBid price 800000 shares 62,500,000 (2/2 bids).
    - Other active USDC.e dust: `0x7239b4...2593` 14 raw, `0x14b21D...1744` 1 raw, `0x5B36f0...7a8` 1 raw;
      remaining 7 active USDC.e markets 0 raw. Active TT markets total 0 TT? (TT balances not value-bearing;
      TT test token totalSupply 1e15, no DEX price/liquidity).
  - **Inactive markets with USDC.e:** `0xe8FB5b50...e1A1` holds **14,793,106 raw ($14.793106)**, active=false,
    resolved=true, bids 0/0; `0xD0fB78ba...3398` holds **1,846,155 raw ($1.846155)**, active=false, resolved=true,
    bestBid1 normal price 350000 shares 5,274,725 (this market was NOT mentioned in dossier); plus tiny inactive
    dust (1/1/1/3/8 raw). `isMarketActive()==false` blocks `limitOrderSell`/`marketBuy`/`marketSell` with `E1`
    (Market L125/154/185/266); `toggleMarketStatus()` is `onlyOwner` (Market L519) and factory owner is Safe
    `0x35475f6661a911c1448048344B3597bA6B13f28A` (threshold 1, owners `0x7104...` and `0xF3d4...`).
  - M0–M3 collateralToken USDC.e, conditionalToken CTF, conditionId distinct; all immutable params unchanged
    from dossier inventory.
- **Fork proofs (saved logs):**
  - `evidence/fork_fresh_pin.log` at pin 536389736: `test_sagebet_conditional_fill_drain_fresh_pin` PASS
    (gas 3,561,108; M0 before 1,749,647→after 1,005 delta 1,705,604; M1 58,372→3,624 delta 39,332; M2
    56,641→1,893 delta 39,333; M3 56,223→1,475 delta 39,333; total raw 1,823,602 = sum deltas);
    `test_negative_control_inactive_market_blocked` PASS (asserts `0xe8FB...` active false & 14,793,106 USDC.e;
    `limitOrderSell` reverts `E1`).
  - `evidence/aave_flashloan_fork.log` at block 536391977: Aave V3 `flashLoanSimple(1,000,000)` PASS; premium
    500 raw; balance before repay 2,823,602; net after repay **1,823,102 raw**; liquidity checked
    `473,669,658,682`.
  - `evidence/exit_liquidity_fork.log` at block 536393809: Uni V3 0.01% USDC.e→USDC swap of 1,831,528 raw
    returned **1,831,338 raw** (loss 190 raw), pool balances 17,028,946,846 USDC.e / 10,369,583,935 USDC.
- **Dossier difference table:**

| Dossier claim at block 536135000 | Live observation at block 536389736 | Difference |
|---|---|---|
| 53 markets / 8 factories; M0–M3 active balances 1,749,647 / 58,372 / 56,641 / 56,223 | Exact same live balances/flags/fees/codehash; 27 active / 26 inactive; same 53 markets | None for target; plus active USDC.e dust 16 raw found outside M0–M3 (total active 1,920,899 vs dossier 1,920,883 compiled M0–M3). |
| Inactive `0xe8FB...` holds 14,793,106 USDC.e; owner-only | Live match (active=false/resolved=true; `E1` revert fork-proven) | None; dossier omitted a second inactive market `0xD0fB...` holding 1,846,155 raw USDC.e (also owner-gated, no unprivileged path). |
| Gross 1,823,602 raw = $1.823602; gas 3,492,254 @0.02 gwei = $0.1066; net $1.7170 | Fork gross identical 1,823,602 raw; fresh test gas 3,561,108 @20,098,000 wei = $0.11006; all-in net from ETH treasury **$1.636** (after swap $0.00019, Across $0.019698, funding $0.05735) | Gas +$0.0035 (fresh gas price/gas), plus dossier omitted exit swap, bridge fee and funding/source L1 gas; net overstated by ~$0.081. |
| Max working capital ~$2 USDC.e; no flashloan needed | Minimum working capital 464,000 raw ($0.464) if M0 first; Aave flashloan feasible with 0.05% fee (tested), but unnecessary | Direct capital actually lower; flashloan feasible but doesn't raise revenue. |
| 1.5% feeRecipient additional; M0 leftover 100,000 raw outcome0 not counted | PoC M0 marketBuy returns 98,500 outcome0 after 1.5% CTF fee, not counted; fee flows 1.5% per `_transferTokensWithFee`; path remains | Minor description correction; total hard cap active USDC.e $1.920899. |
| "Executable immediately; no privileged role" | True; but profitability <$5 floor; 0xe8FB $14.79 + 0xD0fB $1.85 are owner-gated | Verdict changes to NO-GO on $5 rule. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum One:** native ETH is gas token. Live Across quote: **0.001 ETH → 0.000995413687 ETH**,
  fee `4,586,312,880,871` wei (0.000004586 ETH ≈ $0.00705), ~2s, minDeposit 0.00032436 ETH, max ~140 ETH.
  Canonical fallback: Arbitrum One Delayed Inbox on Ethereum `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`
  (~10-15 min, L1 gas only) or CEX withdrawal. Gas token is native ETH.
- **Capital acquisition (USDC.e):** Across Ethereum USDC → Arbitrum USDC.e: **1 USDC → 0.994104 USDC.e**
  (fee 5,896 raw = $0.005896, ~1s, minDeposit 500,104 raw); 0.6 USDC quote → 0.594191 USDC.e fee 5,809 raw;
  amount 500,104 raw rejected `Sent amount is too low relative to fees` (need ≥ ~500,118 raw). Alternative:
  Aave V3 flashloan needs no upfront USDC.e (only ETH gas + 5 bps fee repaid from proceeds), or swap ETH→USDC.e
  on Arbitrum. Canonical bridge fallback / existing Arbitrum balance.
- **Arbitrum → ETH treasury:** Across does **not** route USDC.e directly (HTTP 400 `ROUTE_NOT_ENABLED`,
  both to USDC and ETH). Exact route:
  1. Swap USDC.e → native USDC on Uniswap V3 0.01% pool `0x8e295789c9465487074a65b1ae9Ce0351172393f`
     (balances 17.03M USDC.e / 10.37M native USDC; fork: 1,831,528 raw → 1,831,338 raw; loss $0.00019).
  2. Across native USDC Arbitrum → Ethereum USDC: exact quote 1,823,412 raw → **1,803,714 raw** (fee 19,698
     raw = $0.019698, fill ~7s, minDeposit 500,118 raw, `isAmountTooLow=false`). Earlier quote at slightly
     different gas was 25,035 raw; live fee varies with L1 gas.
  3. Alternative: swap USDC.e→WETH via Uniswap V3 0.05% pool `0xC31E54c7a869B9FcBEcc14363CF510d1c41fa443`
     (136.1M USDC.e balance), then Across WETH/ETH Arb→Ethereum: 0.00115 ETH → 0.001131905 ETH, fee
     0.000018095 ETH (~$0.0279), fill 6s, minDeposit 0.00032418 ETH. Fallback: canonical 7-day Arbitrum
     withdrawal via Outbox + L1 claim gas, or CEX USDC withdrawal.
- **Net repatriated at target size:** gross 1.823602 USDC − swap 0.00019 − Across 0.019698 = $1.803714 on
  Ethereum before target gas/funding. Funding cost from ETH treasury: ETH bridge fee 0.000004498 ETH ($0.00692)
  + USDC bridge fee $0.005809 + source L1 gas 2×150k×96,724,874 wei = 0.000029017 ETH ($0.04462) = $0.05735;
  target gas $0.11006. **All-in net = $1.63631.** With Aave flashloan (skip USDC bridge, add $0.0005 premium):
  ~$1.6639; with optimized F + flashloan: ~$1.67. Non-target-chain assets (TT) have no price/liquidity.

## 3. Private mempool / front-running

- Arbitrum One is a centralized-sequencer L2 with **no public pending-tx mempool**; there is **no confirmed
  canonical Flashbots Protect / MEV Blocker Arbitrum builder relay**; bloXroute Arbitrum protected RPC support
  is UNVERIFIED. Use a trusted/MEV-protected Arbitrum RPC in env `PRIVATE_RPC_URL` (e.g., provider MEV-protected
  endpoint / own node) or direct sequencer `https://arb1.arbitrum.io/rpc`; never submit to a public mempool if
  state has value. Command: `forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv`
  after `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181 ./run.sh --broadcast`.
- **Copycat analysis:** conditional order pair construction is deterministic once M0–M3 state is public; any
  searcher seeing the first tx can replicate M0–M3 drain and take the same ~$1.82 before us. Mitigation: our
  script checks exact balances/codehash and post-drain delta >=1,800,000 raw—if a copycat drained first, the
  preflight/post-check reverts (loss only gas ~$0.05-0.15; principal USDC.e remains in sender wallet). Because
  exploit requires no external victim/off-chain secret, the only race is the public tx; private RPC + immediate
  submission; total value at risk ≤$1.92. Not atomic across separate txs from script? Script calls sequentially
  in one broadcast run; even if some tx lands then another fails, gains/positions remain on sender/market and
  can be recovered via cancelOrder/trading; worst-case gas loss.

## 4. Flashloan feasibility

Tested every hypothesis with live reads/math:

1. **Atomic flashloan of required asset (USDC.e):** **FEASIBLE and fork-proven.** Provider: Aave V3 Pool on
   Arbitrum `0x794a61358D6845594F94dc1DB02A252b5b4814aD`; aToken USDC.e `0x625E7708f30cA75bfd92586e17077590C60eb4cD`
   holds **473,669,658,682 raw USDC.e ($473,669.66)** at pin (and fork block 536391977); `FLASHLOAN_PREMIUM_TOTAL()=5`
   bps (0.05%). Interface: `flashLoanSimple(address receiverAddress, address asset, uint256 amount, bytes params,
   uint16 referralCode)`; callback `executeOperation(address asset, uint256 amount, uint256 premium, address
   initiator, bytes params) returns (bool)`. Test `evidence/aave_flashloan_fork.log`: borrow **1,000,000 raw
   (1 USDC)**, premium **500 raw**, run M0–M3 in callback, approve `1,000,500 raw`, repay; balance before repay
   2,823,602 → net after repay **1,823,102 raw ($1.823102)**. Minimum loan 464,000 raw → premium 232 raw
   ($0.000232); gas measured in that test 2,060,411 (includes approvals/flashloan). Alternative providers:
   Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **122,121,385,537 raw USDC.e ($122,121.39)**
   (`flashLoan`/`receiveFlashLoan`, fee collector fee UNVERIFIED but Vault liquidity ample); Uniswap V3
   USDC.e/USDC 0.01% pool `0x8e29...` has 17.03M USDC.e as a DEX flash source. Aave is sufficient and proven;
   repayment path: use received flash loan + bug payouts to approve Pool and repay principal+500 raw same tx;
   net after fee +$1.823102.
2. **Acquisition-only flashloan:** The required asset is USDC.e itself; no external token acquisition is needed
   beyond splitting collateral inside CTF (`splitPosition`), which the flashloan funds. Aave flashloan covers
   the whole working capital atomically; direct alternative is 0.464 USDC.e own capital. Feasible/proven but
   unnecessary because capital is dust ($0.464 << $500).
3. **LP/receipt/PT token flashloan:** Not applicable/no helpful token: the exploit creates outcome shares
   atomically via CTF `splitPosition`, then uses them in `limitOrderSell`; CTF ERC1155 positions are not
   ERC20 flash-lendable; no LP/receipt/PT token exists for Market. USDC.e direct is simpler and available.
4. **Flashloan + collateralized loop:** No lending market for CTF outcome tokens/attacker positions verified;
   looping cannot enlarge the drain because bug payout is bounded by each Market's pre-existing USDC.e balance
   (`B`) and total active collateral is only $1.920899. No advantage; not used.
5. **Cross-chain / non-atomic variant:** Not needed; exploit is atomic in one transaction/block and can run with
   $0.464 direct capital or 1 USDC Aave flashloan. Cross-chain pre-funding only adds bridge fees/L1 gas; no
   multi-block lock/time gate in Market code (only state changes by owner/copycat). Non-atomic alternative is
   simply EOA pre-funded with USDC.e.
6. **Final determination:** **feasible** (Aave V3 USDC.e; tested net $1.823102 after 500 raw premium; exact
   liquidity 473.67M USDC.e; interface above) but **unnecessary** for capital (direct $0.464 working capital).
   `verdict.json`: `flashloan_feasible=true`, `flashloan_provider="Aave V3 Pool 0x794a... (USDC.e)"`,
   `flashloan_fee_usd=0.0005` (tested 1 USDC loan; min 0.000232 for 0.464 USDC).

## 5. Minimum capital and loopability

- **All-in minimum capital:** direct package needs **464,000 raw USDC.e ($0.464)** working capital: M0
  `marketBuy(0,10_001,1_000_000)` nets 10,000 raw cost (10,001 in, 1 returned), then `splitPosition(454,000)`
  needs 454,000; total 464,000 exactly; M0 drain yields net +1,705,604 raw so subsequent M1–M3 F_SMALL=973,000
  are funded from proceeds (attacker balance after M0 ~2,169,604 raw). Add target gas ~0.00007157 ETH =
  **$0.11006** at pin; funding bridge fees + source L1 gas **$0.05735** (or with Aave flashloan skip $0.031
  USDC funding, add $0.0005 premium, capital min ~0.00035-0.0005 ETH bridged min). On-Arbitrum all-in min
  ≈ **$0.60**; from Ethereum treasury with minimum bridge deposits (0.0005 ETH + 0.500118 USDC = ~$1.27 upfront,
  leftover owned) still far under $500; **fits $500** with no shortfall. Flashloan route min capital ~$0.54
  from treasury (eth bridge minimum to cover gas); if already on Arbitrum, ~$0.11 gas + $0.0005 premium.
- **Loopability:** **not loopable; loops=0.** Binding constraint is active collateral: M0–M3 drain leaves only
  1,005 + 3,624 + 1,893 + 1,475 = 7,997 raw across those markets; other active USDC.e dust total 16 raw; total
  remaining active USDC.e <$0.008, below gas. Total active USDC.e ceiling $1.920899; no repeated extraction.
  Profit per one pass = $1.823602 gross; cumulative max = $1.831528 optimized gross; decay/stop condition: stop
  when market balance < F_needed/minAmount or remaining USDC.e < gas; no accumulation possible.

## 6. Maximum profit and siblings

- **Optimization arithmetic:** For a self-backed fill at conditional price `p`, gross payout
  `P(F)=floor(p*1e6/F)+floor((1e6-p)*1e6/F)`, attacker net `G(F)=0.985*P(F)-F` (fee 1.5% each side) subject to
  `P(F) <= B + F` and `F*createPrice/1e6 >= minAmount&&F*p/1e6 >= minAmount`. Since G decreases with F, optimum
  is smallest F satisfying `P(F)<=B+F`; solving exact floor boundary at live balances:
  - M0 B=1,749,647, p=899999: F*=453,829; P=2,202,829? constraint exact; profit after 10,000 marketBuy =
    **1,706,592** raw (vs PoC F=454,000 profit 1,705,604).
  - M1 B=58,372, p=199999: F*=971,240; profit **42,928** raw.
  - M2 B=56,641, p=899999: F*=972,080; profit **41,211** raw.
  - M3 B=56,223, p=899999: F*=972,283; profit **40,797** raw.
  - Total optimized gross = **1,831,528 raw ($1.831528)** vs fork PoC 1,823,602 raw ($1.823602); +$0.007926.
  Hard ceiling all active USDC.e = 1,920,899 raw ($1.920899); cannot exceed ~$1.92.
- **Siblings table** (`evidence/siblings_and_overlap.json`):

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Active USDC.e M0–M3 (target) | Arbitrum One | M0 `0x7a67...BE7A`; M1 `0x5fdd...1915`; M2 `0x77da...f20d`; M3 `0x6Cf3...13eF` | 1,920,883 raw USDC.e ($1.920883); deep USDC.e/USDC exit pool 17.03M/10.37M | 1,823,602 raw PoC; 1,831,528 optimized ($1.831528) | NO-GO <$5; fork PASS fresh pin | raw_rpc_pinned_536389736; fork_fresh_pin.log; aave_flashloan_fork.log |
| Active dust USDC.e markets | Arbitrum One | `0x7239b4...2593`(14), `0x14b21D...1744`(1), `0x5B36f0...7a8`(1), 7 zero active markets | 16 raw ($0.000016) | $0.000016 | Dust; not worth gas | raw JSON market_scan |
| Inactive `0xe8FB5b50...e1A1` | Arbitrum One | `0xe8FB5b50E3eFC3fc61d467BBA420d3f82f96e1A1` | 14,793,106 raw USDC.e ($14.793106) | $0 unprivileged | `isMarketActive=false`; all order paths E1; toggle onlyOwner Safe `0x3547...`; fork negative control E1 | fork_fresh_pin.log; raw JSON |
| Inactive `0xD0fB78ba...3398` (omitted by dossier) | Arbitrum One | `0xD0fB78baF051C03E5fF723A1eCC9402a26Dd3398` | 1,846,155 raw USDC.e ($1.846155) | $0 unprivileged | `isMarketActive=false`, resolved=true, owner-only toggle | raw JSON market_scan |
| Older G0/G2–G6 TT markets (5 factories) & G1 resolved USDC.e markets | Arbitrum One | 53 markets total across 8 factories; TT `0xFC0b...` 6 dec | TT totalSupply 1e15, no DEX price/liquidity; G1 active resolved USDC.e 0/1 raw | $0 | TestToken valueless; resolved G1 dust | inventory.json; raw JSON |
| Other chains | none | n/a | 0 | $0 | DefiLlama lists SageBet only Arbitrum One; deployer 0x5721... nonce 32 created 20 contracts all Arbitrum | inventory.json |

- Caps: active USDC.e collateral $1.920899; exit swap/bridge/fees; $5 threshold. Duplicate/overlap:
  `pocs/INDEX.csv` only EX-181; no prior EX-01..EX-83 report contains SageBet/_fillOrdersShares/these market
  addresses; no duplicate dossier or cross-chain sibling.

## 7. Timing, locks and maturity

- **Gate:** none. No oracle print, epoch, keeper, surveillance, report, NAV or victim action required; M0–M3
  active, fees/minAmount set, order books have needed bids (M0 conditional bid at 899999/100000; M1–M3 normal
  bids at 800000/100000/100000). Any unprivileged EOA with USDC.e + gas can execute immediately at/after pin.
- **Next event risk:** owner Safe can `toggleMarketStatus`/`setFee`/`setFeeRecipient`/`bulkCancelOrders` or
  markets can receive trades; preflight checks exact state and aborts on change. M0 `marketBuy` can remove
  blocking conditional bid only while present; current state verified at fresh pin and at block 536395215.
- **Locks >24h:** none; maturity_days=0, maturity_date=""; no token lock (outcome shares are created/burned
  inside tx; any leftover 98,500 outcome0 tokens are liquid market positions but not needed). Calendar:
  T0 preflight/approvals (same block or txs) → M0 `marketBuy` + split + two limitOrderSell → M1/M2/M3 pairs →
  (if any approvals needed) already done; T0+1 block exit swap USDC.e→USDC; T0+seconds Across native USDC→
  Ethereum USDC (~7s fill); T0+minutes ETH/USDC in treasury. No wait to shorten.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: source/bytecode mismatch, fee/min/order path changed, revert in `_fillOrdersShares`/CTF merge | L | M | Live codehash M0–M3 checked; fork PASS at pin; exact fee/min/active/balances preflight; abort on mismatch | Low; code immutable (no proxy) |
| Market: USDC.e depeg, exit pool slippage, market balance changes before tx | L | M | USDC.e is canonical bridged USDC; Uni V3 0.01% pool 17M/10.4M deep, fork swap loss only 190 raw; exact balance preflight; total value $1.92 | Low |
| Execution: gas spike, RPC failure, nonce/order, partial multi-call sequence, approvals | M | M | Dry-run default; exact preflight; private/trusted RPC; post-drain ≥1.8M raw guard; approve only once; idempotent market state; worst-case gas <$0.15 | Some partial fills recoverable via cancel/marketSell |
| MEV/front-run copycat: searcher copies self-backed pair and drains M0–M3 first | M | M | Private/trusted RPC; no public Arbitrum pending mempool; if copycat drains first, our preflight/post-check reverts (only gas loss); monitor state immediately | Gas loss ~$0.05-0.15; value capped $1.92 |
| Bridge: Across USDC.e direct route disabled; fee/minDeposit; bridge outage | M | M | Exact exit path swap USDC.e→native USDC first, Across native USDC→Ethereum (quote live, 7s, min 0.500118); fallback canonical 7-day Outbox / CEX / ETH route | Fee ~$0.02 + source L1 ~$0.04; if bridge down hold USDC on Arbitrum |
| Regulatory/legal: prediction-market legality/gambling, sanctioned jurisdictions, no KYC | L | M | Not executing; audit-only; no funds move; no securities/market manipulation; local legal advice before any real use | Low |
| Counterparty/admin: owner Safe can pause/toggle markets, set fee/recipient, cancel orders; feeRecipient receives 1.5% | M | L | Preflight active/fee/min/recipient/state; markets immutable bytecode; owner actions would change preflight and abort; value dust | Admin can stop attack before tx; no loss beyond gas |
| Token behavior: USDC.e blacklisting/freeze? USDC.e bridged USDC standard; CTF ERC1155 standard; TT test token valueless ignored | L | L | Verified token address/source/code; no fee-on-transfer observed in fork; exact balance checks; TT ignored | Low |

**Worst-case loss:** ~**$0.60** direct (gas ~$0.110 + funding fees/source gas ~$0.057 + possibly stranded
0.464 USDC.e working capital which remains recoverable via cancelOrder/marketSell if orders rest). No levered
or locked funds. If gas spikes 10×, gas ~$1.10 still <$5? actual net then ~$0.6, still positive but verdict
already NO-GO due <$5.

## 9. Execution package

- `broadcast/README.md` — addresses, commands/env, expected output, abort conditions, explorer, private route,
  cross-chain routes, rollback.
- `broadcast/test/FreshPinProof.t.sol` — fresh pin M0–M3 drain + inactive `0xe8FB` negative control.
- `broadcast/test/AaveFlashProof.t.sol` — Aave V3 `flashLoanSimple` 1 USDC.e proof (net after repay
  1,823,102 raw; liquidity 473.67M); `test/ExitLiquidity.t.sol` — USDC.e→USDC swap proof (190 raw loss).
- `broadcast/script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(pk)` from env `PRIVATE_KEY`;
  preflights chain 42161, M0–M3 codehash/active/fee/minAmount/collateral/CTF/exact balances, sender USDC.e ≥
  `MIN_USDC_BALANCE` (default 464,000) and ETH ≥0.0002; executes approvals + M0–M3 sequence; post-check profit
  ≥1,800,000 raw.
- `broadcast/run.sh` — dry-run default runs `forge test --match-path test/FreshPinProof.t.sol -vv` no key;
  broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181` + `PRIVATE_KEY` +
  `PRIVATE_RPC_URL`; chain 42161 + preflight checks balances/active/fee/min/expected exact; `submit.sh` wrapper;
  `unsigned_txs.json` calldata templates (no keys).
- Commands:
  ```bash
  cd execution-campaign/reports/EX-181-sagebet-conditional-fill-drain/broadcast
  export RPC_URL="<archive Arbitrum RPC supporting block 536389736>"
  ./run.sh                                      # DRY-RUN (no key, no broadcast)
  # optional flashloan proof at recent block:
  # FORK_BLOCK=<recent block> forge test --match-path test/AaveFlashProof.t.sol -vv
  # broadcast (expected net ~$1.64 < $5; do not broadcast for profit):
  # export PRIVATE_KEY="0x..."  (env only); export PRIVATE_RPC_URL="<trusted Arbitrum RPC>"
  # CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181 ./run.sh --broadcast
  ```
- Expected dry-run output: `FreshPinProof` 2 passed; total delta `1823602`; market deltas 1705604/39332/
  39333/39333; inactive control `E1` revert. Abort conditions: wrong chain, inactive market, fee != 15000,
  minAmount != 10000, balance changed, codehash changed, sender USDC.e < MIN, sender ETH <0.0002, missing
  confirmation, post-drain delta <1.8M. Rollback/partial failure: USDC.e/outcome positions remain on sender
  or Market; resting conditional bid can be cancelled by creator (`cancelOrder` with prevBest) or outcome sold
  via `marketSell`; no external custody; worst-case loss gas + stranded recoverable USDC.e.

## 10. Verdict and reasoning

- **NO-GO (`no_go`) — HIGH confidence.** The bug is live, real and fork-proven, but **profit < $5**:
  gross $1.823602, optimized boundary gross $1.831528, hard active collateral ceiling $1.920899; all-in net
  from ETH treasury **$1.63631** direct (best-case flashloan+opt ~$1.67). No lock/role/victim required, but
  campaign rule requires ≥$5 expected net for GO; min capital fits $500 easily.
- **Single blocking fact:** maximum extractable active USDC.e across all 53 markets is **$1.920899** and
  expected net is **$1.636 < $5**. The two large inactive markets ($14.793106 and $1.846155) are owner-gated
  (`isMarketActive=false`; toggle onlyOwner Safe), so no unprivileged route.
- **What would change the verdict:** owner Safe activates inactive `0xe8FB...` (then drainable >$14, net >$5)
  or `0xD0fB...` ($1.85 alone still under $5 unless combined with others), or a new active market is funded
  with ≥ ~$6.5 USDC.e collateral; or campaign threshold lowered below ~$1.7. Also if fee were 0 and gas zero,
  gross ceiling still $1.9209 < $5 (only more collateral flips it).
- **Residual caveats:** public RPC lacks old pin 536135000 state (dossier inventory matches fresh pin exactly);
  inactive D0fB omission; source L1 gas estimate for funding (~$0.045) uncertain ±50% but margin to $5 is >$3;
  optimized F computed algebraically not fork-run (+$0.008); no cross-chain sibling. No sign/broadcast/transfer
  or approval was performed; all work read-only/fork.

## 11. Evidence index

- `evidence/raw_rpc_pinned_536389736.json` — raw RPC requests/results at pin 536389736: block header/hash/
  timestamp/baseFee/gasPrice, code lengths/keccak for M0–M3/CTF/USDC/G7, fresh + dossier scan of all 53 markets
  (active, fee, minAmount, collateral, USDC.e balances), factory active/inactive arrays, M0–M3 conditionIds/
  bestBid/bid counts, inactive `0xe8FB`/`0xD0fB` state.
- `evidence/bids_live_check.json` — fresh order book check at block 536395215 (M0 conditional bid 899999/100000
  creator 0x25D3..., M1/M2/M3 best bids, matches pin).
- `evidence/source/{Market.sol,MarketFactory.sol,IConditionalTokens.sol}` + `evidence/sourcify_*.json`.
- `evidence/fork_fresh_pin.log` — FreshPinProof 2 tests PASS (drain + inactive control).
- `evidence/aave_flashloan_fork.log` — Aave V3 flashloan test PASS at block 536391977.
- `evidence/exit_liquidity_fork.log` — USDC.e→USDC swap at block 536393809 (1,831,528→1,831,338).
- `evidence/bridge_quotes.json` — DefiLlama ETH prices at pins; Across quotes (ETH Arb funding, USDC/USDC.e,
  native USDC exit, USDC.e route disabled, minDeposit errors, ETH Arb→ETH).
- `evidence/calculations.json` — exact arithmetic for gross, optimized, gas, fees, funding, net, caps.
- `evidence/siblings_and_overlap.json` — sibling table, inactive gates, overlap/duplicate check.
- `evidence/unverified.json` — UNVERIFIED items: old-pin live state (archived inventory matches fresh),
  other-chain search, source L1 gas estimate, algebraic optimized F (not fork-run).
