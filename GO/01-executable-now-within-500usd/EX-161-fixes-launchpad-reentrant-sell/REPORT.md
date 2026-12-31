# EX-161 — Fixes Launchpad — Flow (FixesTradablePool sellTokens reentrancy)

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:00Z (Flow Cadence pinned height 175445626)
**Dossier:** `extractables/executable_now/EX-161-fixes-launchpad-reentrant-sell.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`FixesTradablePool.sellTokens` still pays the caller's `recipient` (an external Cadence
`FungibleToken.Receiver.deposit`) **before** depositing the sold tokens into `self.vault`
and updating circulating supply. A 4-sale recursive receiver (rounds=3, atomic combined
buy+attack) drains each active bonding-curve FLOW reserve to dust inside Flow's 9999
compute limit; fork tests at pinned height 175445626 pass on RDB, SFF, WAVE and FFR
exactly as modelled. Across the **15 net-positive active pools** the sweep extracts
**716.01009566 FLOW gross** (~$9.28 at live FLOW $0.012955; 96.2% of the 744.0085
active FLOW reserves). Funding with **6.20 USDC** on Ethereum gives **471.316 FLOW**
bootstrap capital ($7.53 all-in incl. Stargate fee/gas), enough to run all 15 pools in
`plan.json` order; exiting 1,187.326 FLOW via Increment FLOW/USDC → Flow VM bridge →
Stargate USDC → Ethereum Uniswap V3 yields **$13.86**, net **$6.34** after all costs
(above $5 floor). All 15 pools are one-shot; no lock/maturity. **GO.**

## 1. Dossier re-derivation against live state

- **Flow Cadence pin 175445626** (block id `52d8974c5b8e0bbe41db5f3de443f00025f78a8d733876b640b2795c6ebce52a`,
  timestamp 2026-12-24T19:52:00.637Z). Dossier pin was 175335350; state is unchanged
  because Fixes pools had no trades in the interval.
- **Contracts:** Fixes main account `0xd2abb5dbf5e08666` has 38 verified Cadence contracts;
  live `FixesTradablePool` code is **97,984 bytes**, sha256
  `64881c3e1049fe09fcbebba0a630c6ef4eb4feee3a3412b21553bec2c8c0b588` — identical to
  dossier/source. `FixesTVL` sha256 `392011b995c79a18bfdb8b1fcf5e04cc2fd1dbeb6a92a1f654bc036919592d7b`,
  `FixesBondingCurve` sha256 `0ad858556c0f8c012d0034bd7aa896498a84dca2ef133a62901829da1956c284`,
  `Fixes` sha256 `354686dc5ccd78d84a9a17e18585f6885fd67b14c0afda015e7d68fc4e1e3125`.
- **Bug path (deployed code lines 1350-1412):** `sellTokens` computes
  `totalPrice = getSellPrice(tokenVault.balance)` using `getTradablePoolCirculatingSupply()`,
  withdraws FLOW from `flowVault`, pays protocol (0.5%) + subject fee, calls
  `recipient.deposit(from: <- payment)` at line 1408, then only at line 1412 does
  `self.vault.deposit(from: <- tokenVault)`. During `recipient.deposit` a custom receiver
  re-enters `sellTokens` with another token chunk; circulating supply is still the
  pre-sale supply, so every nested sale is paid the same stale high price. No reentrancy
  guard, no role/allowlist/pause on `sellTokens`; `isLocalActive()==true` on all 17
  active pools.
- **Live state:** `FixesTVL.getAllLockedCoinFlowValue() = 2557.86930838 FLOW` (unchanged);
  18 child pools with `FixesTradablePool` resources, **17 active local** with total
  `flowVault` reserves **744.00850000 FLOW**; 1 inactive/handovered `$FIX` pool at
  `0xb9cd93d3bb31b497` (0 flow). All flow/supply/token balances match the dossier's table
  (RDB 301.32536912 FLOW, SFF 199.60805859, WAVE 137.66796395, FFR 51.70933340,
  ROGER 23.36528838, BUCKSY 13.63836455, VENUS 5.09963571, USDC 3.04944000,
  TRUMP 1.89916186, RUG 1.87906635, OLDO 1.72771539, BIFF 1.34162689, CAM 1.11938407,
  RND 0.45640388, TIT 0.05670786, FLOW 0.06498000, TORU 0). Live pool pricing fee 0.5%
  (`getProtocolTradingFee=0.005`), Flow price oracle `getFlowPrice=0.01327 USD`.
- **Fresh fork proofs (all at height 175445626, deployed mainnet code):**
  - Original dossier PoC rerun `evidence/flow_fork_poc_original_rdb.log`: PASS; RDB
    flow 301.32536912 -> 69.50883342, attacker +221.53155180 FLOW, tokens bought
    1,187,669.39466453 (matches dossier exactly). Needed attacker address update from
    old `0x4cde...` to fresh fork's deterministic `0xccbb1d712c6047e3` because `Test.createAccount()` address differs by fork height; tx logic unchanged.
  - Optimized **combined atomic** buy+attack (4 sales, rounds=3) PASS on RDB, SFF, WAVE,
    FFR: `evidence/flow_fork_combined_{rdb,sff,wave,ffr}.log`; RDB pool 301.32536912 ->
    0.00000001 FLOW, attacker 900.001 -> 1190.86875880 (+290.86775879 FLOW); SFF
    +192.62637795; WAVE +132.80109449; FFR +49.51382474 (pool residual 0.25601907 FLOW
    due to subject fee 0.5%). Exact match to `flow_calculations.json`.
  - Combined 5- or 6-sale variants fail Flow max compute limit 9999
    (`evidence/flow_fork_combined6_compute_limit_exceeded.log`, `computationUsed:9999`),
    establishing the 4-sale atomic design as the safe broadcast variant.
  - Increment SwapPair flashloan fork test PASS (`evidence/flow_flashloan_pair900.log`).
- **Differences vs dossier / corrections:**

| Item | Dossier claim | Live observation / correction |
|---|---|---|
| Dossier fork pin vs fresh | 175335350; 17 active pools 744.0085 FLOW | 175445626; identical to 8 decimals (no pool trades); 18 pools, 17 active, 744.0085 FLOW |
| FLOW price | implied $0.0111674/FLOW (TVL $28.56) | live oracle 0.01327; CoinGecko/DefiLlama $0.012955; 716 FLOW gross = $9.28 at mark |
| Single RDB profit | 221.5315518 FLOW (~$2.47); pool 69.50883342 left | **Optimized 4-sale atomic nets 290.86775879 FLOW (~$3.77) and drains pool to 0.00000001**; dossier under-sized chunk/rounds |
| Total extractable | stated 744 FLOW ≈$8.31 at risk, not aggregated as achievable | **716.01009566 FLOW achievable across 15 positive pools ≈$9.28 gross; $6.34 net after funding+exit** |
| Capital | "~3× pool reserve; 900 FLOW / ~$10"; flashloan or own cash | **Min bootstrap 457.32 FLOW needed; funded 471.316 FLOW for 6.20 USDC = $7.53 all-in** |
| Dossier capital gate | 900 FLOW (~$10) | Within $500 by ~$492; funding 6.2 USDC + bridge fee $1.26 + gas $0.09 |
| Computation limit | "computation limit ~10,000 caps depth ~6–8" | **Max 9999**: separate 6-sale tx passes, but combined buy+attack requires ≤4 sales; 5/6 sales combined revert at 9999. 4-sale combined passes and drains >99.9% |
| Subject-fee pools | Not analyzed | FFR/BUCKSY/OLDO subject fee 0.5% leaves tiny residual 0.16/0.04 FLOW; excluded tiny TIT/FLOW as net-negative |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Flow Cadence (capital $7.53):**
  1. Ethereum: swap ~6.20 USDC worth of ETH→USDC (Uniswap V3 USDC/WETH 0.05% pool
     `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`; ~$0.003 fee + ~$0.019 L1 gas).
  2. **Stargate Ethereum→Flow:** `StargatePoolUSDC` Ethereum
     `0xc026395860Db2d07ee33e05fE50ed7bD583189C7` (endpoint EID 30101) to Flow EVM EID
     30336 `StargateOFTUSDC` `0xAF54BE5B6eEc24d6BFACF1cce4eaF680A8239398`. Live
     `quoteSend` at Ethereum block 26702735: nativeFee **0.000819020517990788 ETH**
     (~$1.263); `quoteOFT` for 10/15 USDC receipt = 1:1 (no USDC base fee at size),
     min limit 1 unit; typical fill seconds–minutes (LayerZero executor). Source L1 gas
     approve+send ~$0.04. Raw values in `evidence/flow_exit_quotes_and_economics.json`.
  3. Flow EVM: bridge USDC EVM→Cadence via Flow VM Bridge `FlowEVMBridge`
     `0x1e4aa0b87d10b141` (Solidity factory/registry `0x1c6dea788ee774cf15bcd3d7a07ede892ef0be40`,
     `0x8fdec2058535a2cb25c2f8cec65e8e0d0691f7b0`, escrow COA
     `0x00000000000000000249250a5c27ecab3b`; initiated from Cadence COA; burn/release no fee).
  4. Swap Cadence USDC→FLOW on Increment volatile pair `0x2a4891e141a64884`
     (`A.1654653399040a61.FlowToken` / Cadence USDC `A.1e4aa0b87d10b141.EVMVMBridgedToken_f1815...`,
     reserves 2,511,538.67121211 FLOW / 32,786.55159715 USDC, 30 bps fee):
     **6.20 USDC → 471.31600251 FLOW**; swap fee/price impact included.
  - **Fallback:** CEX Crypto.com/Coinbase USDC/FLOW deposit (KYC), or bridge USDC via
    `bridge.flow.com` (Superbridge) / Circle CCTP route; Flow Wallet subsidies gas
    sometimes. Minimum Flow account creation 0.001 FLOW + storage; 14 FLOW buffer
    ($0.18) included in 471.316 vs 457.322 needed.
- **Gas token on Flow Cadence/EVM:** Native FLOW. For Flow EVM Stargate fee, deposit
  native FLOW to the Flow EVM address via `EVMAddress.deposit(from: @FlowToken.Vault)`
  (native VM bridge special address `0x0000000000000000010000000000000000`); reserve
  **122 FLOW** on Cadence for Stargate `nativeFee = 121.899018825482914275 FLOW` +
  Flow EVM gas (gasPrice 80.19 gwei, tx gas ~300k → ~0.024 FLOW; leftover recoverable).
- **Flow → ETH (profit + capital exit):** Swap 1,065.32609817 FLOW → **13.92152004 USDC**
  on Increment pair `0x2a4891e141a64884`; bridge Cadence USDC→Flow EVM USDC via Flow VM
  bridge; Stargate Flow EVM→Ethereum `quoteOFT(13,921,520) = receipt 13,899,746 USDC`
  (0.1564% fee) with `quoteSend nativeFee = 121.899018825 FLOW` already reserved;
  Ethereum Uniswap V3 0.05% `13,899,746 USDC → 0.009007287057182777 WETH` at block
  26702735 (QuoterV2 `0x61fFE014bA17989E743c5F6cB21bF9697530B21e`), unwrap WETH→ETH;
  L1 gas for approve+swap+unwrap ~163k gas at 0.124 gwei = ~$0.031. Exit net
  **$13.8633**; initial funding cost **$7.5277**; **net profit $6.3356** (rounds to
  **$6.34**). Fallback: CEX FLOW deposit or bridge.flow.com USDC. All-in time minutes.

## 3. Private mempool / front-running

- **Flow:** no EVM-style public pending-tx mempool and no Flashbots/MEV-Blocker relay;
  transactions gossip to collection/consensus nodes. Mitigation: submit through a
  trusted/own Flow Access node, keep buy+exploit **atomic in a single Cadence transaction**
  (proven `tx/attack_combined.cdc`, rounds=3), never split into buy-then-attack (split
  leaves bought tokens exposed to state/copycat and exceeds 9999 only when combined).
- **Copycat analysis:** a searcher who sees a pending combined tx could only copy the
  same atomic pattern; ordering is by collection-node inclusion, and the tx is
  all-or-nothing. If copied first, the pool drains to dust and our tx reverts cleanly
  (only Flow compute fee <$0.001, no token purchase loss because buy is inside the same
  tx). Searchers do not gain the bought tokens from our tx; do not announce plan/pools.

## 4. Flashloan feasibility

Required capital is only **$7.53 all-in** (6.2 USDC + $1.33 bridge/gas) vs $500 budget;
flashloan is **unnecessary**. Every hypothesis was tested with live liquidity/fees:

1. **Atomic flashloan of required asset (FLOW):** Flow **Increment SwapPair**
   `0x2a4891e141a64884` exposes `PairPublic.flashloan(executor, requestedTokenVaultType,
   requestedAmount, params)` and holds **2,511,538.67121211 FLOW** and 32,786.55159715
   USDC at pin (enough for 900 FLOW; max single pool cost 882.46438280 FLOW). Live
   `SwapFactory.getFlashloanRateBps() = 0` (0 bps; current fee 0). Fork test
   `evidence/flow_flashloan_pair900.log` borrowed **900 FLOW**, received 900 FLOW back
   and repaid 900 FLOW in the same tx: **PASS** (executor resource stored in account;
   required repayment `requestedAmount * (1 + 0/10000) = 900 FLOW`). So a real atomic
   provider is feasible for the required asset in isolation. However, wrapping the
   combined exploit inside the flashloan callback was not fork-tested: combined 4-sale
   attack already fits close to the 9999 compute ceiling (5-sale combined reverts at
   9999), and flashloan callback adds calls/state writes. Since $7.53 own capital is
   <1.6% of $500, **own capital is used**; borrowing 882.46 FLOW at 0 bps would save
   only the ~$0.01 funding opportunity and add compute/revert risk.
2. **Acquisition-only flashloan:** Would borrow the 882.46 FLOW cost for RDB (or 471.316
   bootstrap), buy tokens inside callback and attack atomically; same compute ceiling +
   provider lock constraints as above; not needed with $7.53 capital.
3. **LP/receipt/PT token flashloan:** Not applicable; exploit buys the pool's FRC20 token
   from the bonding curve (mints vault via buy) and sells it during the same tx; no LP,
   receipt, or PT token is required as collateral or hold.
4. **Flashloan + collateralized loop:** No debt/collateral loop needed or used; no
   Flow Cadence lending market with these FRC20 tokens was found; own capital suffices
   and the 15 pools are finite one-shot targets.
5. **Cross-chain / non-atomic variant:** Exploit itself is single-chain atomic on Flow
   Cadence; cross-chain Stargate/VM bridge legs are only capital funding and profit exit
   (non-atomic, documented in §2), not part of the exploit.
- **Final determination:** **unnecessary (capital $7.53 << $500)**; provider verified
  feasible live (Increment SwapPair, FLOW, 2,511,538.67 FLOW liquidity, 0 bps fee,
  fork-tested 900 FLOW repayment), not used in broadcast due to compute safety.

## 5. Minimum capital and loopability

- **Minimum initial FLOW to execute all 15 positive pools in bootstrap order:** **457.32204593
  FLOW** (max deficit occurs at final RDB cost 882.46438280 minus cumulative prior profits
  425.14233687). Funded package uses **6.20 USDC → 471.31600251 FLOW** (14 FLOW buffer
  for storage/gas/rounding). Funding costs: 6.2 USDC × $0.99980 = $6.1988 + Stargate
  nativeFee $1.2634 + L1 gas $0.0926 + ETH→USDC swap fee $0.0031 = **$7.5277** (~$7.53),
  vs $500 budget → fits with **$492.47 spare** (1.5% of budget). Below $500.
- **Loopability:** Sequential multi-pool sweep is feasible and profitable: **15
  one-shot pool extractions** (each pool drained to near-zero residual; can't repeat on
  the same pool). Binding constraint is active pool reserves (744.0085 FLOW total).
  Profit per loop and cumulative path in `flow_calculations.json`/`broadcast/plan.json`:
  RND +0.302, CAM +0.931, BIFF +1.145, OLDO +1.511, TRUMP +1.688, RUG +1.667,
  USDC +2.794, VENUS +4.774, BUCKSY +12.957, ROGER +22.432, FFR +49.514,
  WAVE +132.801, SFF +192.626, RDB +290.868 FLOW (cumulative 716.010 FLOW); stop
  condition: after RDB (or when remaining active pool flow < cost/rounding or
  `isLocalActive` false). Two tiny pools TIT (-0.095 FLOW) and FLOW (-0.098 FLOW) are
  net-negative and excluded; TORU has 0 flow.

## 6. Maximum profit and siblings

- **Optimized size:** each pool's buy cost and chunk solved against live quadratic curve
  (`FixesBondingCurve.Quadratic`, `getFreeAmount`, circulating supply, 0.5% protocol fee,
  subject fee) and validated on fork for top 4 pools. Total gross **716.01009566 FLOW**
  = $9.2759 at $0.012955 (or $9.50 at live oracle $0.01327); **net all-in $6.3356**.
  Max profit capped by 744.0085 FLOW active reserves and 9,999 compute limit (4 sales);
  extracted 96.2% of active reserves.
- **Sibling/active-pool table (live pin 175445626; full raw `flow_siblings_duplicates.json`):**

| Pool ($ticker) | Child address | Live flow reserve (FLOW) | Est. extractable net (FLOW) | Status / evidence |
|---|---|---:|---:|---|
| $RDB | 0x84509c2a28c0de41 | 301.32536912 | 290.86775879 | Fork-verified atomic combined PASS (RDB = top sibling) |
| $SFF | 0x763991b1118c20e7 | 199.60805859 | 192.62637795 | Fork-verified atomic combined PASS |
| $WAVE | 0x50a5877cb54ce2fb | 137.66796395 | 132.80109449 | Fork-verified atomic combined PASS |
| $FFR | 0x0ad212f89f63aded | 51.70933340 | 49.51382474 | Fork-verified atomic combined PASS (subject fee 0.5% residual 0.256 FLOW) |
| $ROGER | 0xf5e1e769f8cc612a | 23.36528838 | 22.43245777 | Modeled from live state; same code, not separately forked |
| $BUCKSY | 0x790b8e6b2fa3760b | 13.63836455 | 12.95737416 | Modeled (subject fee 0.5%) |
| $VENUS | 0x282cd67844f046cf | 5.09963571 | 4.77419413 | Modeled |
| $USDC | 0x054cdc03e2b159f3 | 3.04944000 | 2.79369060 | Modeled |
| $TRUMP | 0xa9102e56a8b7a680 | 1.89916186 | 1.68816725 | Modeled |
| $RUG | 0x2fc0d080618ee419 | 1.87906635 | 1.66698621 | Modeled |
| $OLDO | 0x3a15920084d609b9 | 1.72771539 | 1.51057559 | Modeled (subject fee 0.5%) |
| $BIFF | 0x30c7989ef730601d | 1.34162689 | 1.14515933 | Modeled |
| $CAM | 0xce0ebd3df46ea037 | 1.11938407 | 0.93061866 | Modeled |
| $RND | 0x0169af3078d4efff | 0.45640388 | 0.30181599 | Modeled |
| $TIT | 0x1437d34056f6a49d | 0.05670786 | -0.09504750 | Excluded net-negative |
| $FLOW | 0x65929e41f67275de | 0.06498000 | -0.09804613 | Excluded net-negative |
| $TORU | 0x9f8b11f87bdbde26 | 0.00000000 | 0 | No reserve |
| $FIX (inactive) | 0xb9cd93d3bb31b497 | 0.00000000 | 0 | Handovered/inactive; not exposed to stale-supply branch |

- **Cross-check siblings/duplicates:** `pocs/INDEX.csv` unique EX-161 for
  `fixes-launchpad`; EX-102 is Fixes EVMAgent signature replay on the same main account
  but different contract/bug, no overlap with this exploit. No prior EX-01..EX-83 report
  targets Fixes Launchpad. The 744 FLOW active curve reserves are the only directly
  drainable TVL in Fixes; LockDrops/locked ~1813 FLOW-equivalent is not touched by this
  path. Other EVM deployments of same code on Flow EVM not found (contract is Cadence).

## 7. Timing, locks and maturity

- **No lock/maturity/gate:** active local bonding curves settle immediately; no role or
  oracle waiting; profit available in same transaction. Maturity days 0, date "".
- **Execution calendar:** T0 fund 6.20 USDC via Stargate/Flow VM bridge/Increment (minutes,
  non-atomic; wait for USDC on Cadence); T0+minutes deploy ReentrantSeller; then run 15
  atomic attack txs in `plan.json` order (seconds/minutes); then swap/exit via Increment
  → VM bridge → Stargate → Ethereum Uniswap (minutes). Total <~30 minutes.
- **Handover monitor:** local pools are far below 32,800 USD target market cap (RDB ~11.6
  USD); heartbeat cannot handover while below target, but abort if `isLocalActive()`
  becomes false or flow/supply shifts >0.5%.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Fixes code upgraded/state handover/pool flow changed or sellTokens guard added | L | H | Pinned code sha256 + live preflight script; abort if change; atomic tx | Minimal; re-check before each tx |
| Smart contract: compute limit reverts 4-sale variant on some pool | L | M | 4-sale tested on 4 largest/different pools; per-tx revert rolls back buy; skip failed pool / recompute | Gas <$0.001 per revert; top 3 still net >$5 |
| Market: FLOW/USDC price, DEX slippage, thin exit | M | M | Live pair reserves 2.51M FLOW/32.8k USDC; size 1,065 FLOW = 0.04% pool; Quoter/quote verified; 0.3% fee | ~$0.1-0.2 price impact included; fallback CEX |
| Execution: Flow transaction/key/sequence errors, wrong account signature algo | L | H | Guarded run.sh dry-run default; temp config from env; preflight; compute limit 9999; one tx per pool seeded plan | Gas only; capital remains FLOW |
| MEV/copycat/front-run: Flow collection ordering race | L | M | Atomic combined tx; own access node; no public announcement; pool drains on first success | Failed tx loses gas only; if copycat drains, our profit lost |
| Bridge/exit: Stargate/LayerZero/Celer bridge failure, relayer delay, USDC depeg, VM bridge onboarding issue | L | M | Verified contracts in Flow docs & code; quoteOFT/quoteSend at pins; alternate bridge.flow.com/Celer/CEX; USDC $0.9998 | Capital + profit ~$15.4 at risk, recoverable in FLOW/CEX |
| Regulatory/legal: cross-chain bridge/DeFi exploit classification, sanctions | L | M | Permissionless public code, no KYC target, read-only analysis; legal review before real execution | Compliance risk |
| Counterparty: token subject/admin/owner changes fee or pauses | L | M | Live `isLocalActive`, subject fee 0 or 0.5%, protocol fee 0.5% verified; abort on change | Minor residual in subject-fee pools |

- **Worst-case loss:** funding cost **$7.53** (6.2 USDC + $1.26 Stargate + ~$0.09 gas)
  if all attacks fail or FLOW price collapses; plus stuck FLOW not recoverable only if
  Flow chain fails (~$6 capital value at risk). If attacks succeed but exit fails, ~$15.4
  value remains recoverable as FLOW/CEX. Max per-revert loss <$0.01 compute fee.

## 9. Execution package

- Files: `broadcast/contracts/ReentrantSeller.cdc`, `broadcast/tx/deploy_attack.cdc`,
  `broadcast/tx/attack_combined.cdc` (placeholder `0xATTACKER` substituted at runtime),
  `broadcast/tx/fund.cdc` (test only), `broadcast/scripts/*.cdc`,
  `broadcast/EX161DryRunFork.cdc`, `broadcast/plan.json`, `broadcast/flow.json`,
  `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/README.md`.
- Exact commands: dry-run `FLOW_CLI=flow ./run.sh` (fork test at 175445626; PASS,
  `evidence/broadcast_dryrun.log`); broadcast `CONFIRM_BROADCAST=1 FLOW_PRIVATE_KEY=...
  FLOW_ADDRESS=0x... ./run.sh` (deploys contract, then 15 atomic txs using plan.json;
  temp key config in /tmp deleted by trap; no keys in files/commands printed).
- Preflight/abort: read `scripts/preflight_state.cdc(pool)` compare flow/supply/active;
  abort if `isLocalActive=false` or flow differs >0.5%; compute limit 9999; stop plan on
  any failed tx. Expected dry-run output: before 900.001, after 1190.86875880, pool0
  301.32536912, pool1 0.00000001. Explorer: flowdiver accounts listed in README.
- Private mempool: no Flow public mempool; own/trusted access node; atomic tx.
- Rollback: failed deploy/attack leaves no stuck tokens (atomic); deployed contract is
  harmless; accumulated FLOW can be exited at any time via Increment/VM bridge/Stargate.

## 10. Verdict and reasoning

**GO — executable_within_budget.** Live code and state verified at Flow height 175445626;
atomic combined exploit fork-verified; gross **716.01009566 FLOW**, net **$6.34** after
$7.53 funding and full exit costs (above $5 floor); minimum capital **$7.53** (well under
$500); 15 one-shot pools loopable via bootstrap plan; no lock/maturity. Residual caveats:
11 smaller pools modelled on same code not individually forked; exact bridge extras/CEX
fallback UNVERIFIED as listed in `evidence/UNVERIFIED.md`; top 3 alone still yields
~$6.2 net exit if small pools revert.

## 11. Evidence index

- `evidence/pins.json` — Flow Cadence 175445626 (id 52d8974c…ce52a), Flow EVM 89444938, Ethereum 26702735.
- `evidence/flow_contract_hashes.json` — 38 main-account contract sha256/sizes; FixesTradablePool 64881c3e…b588 (97,984 bytes).
- `evidence/flow_tvl_live.json`, `flow_pools_raw.json`, `flow_pool_params.json`, `flow_symbols_inscription_cost.json`, `flow_tradablepool_fees.json` — raw live script reads.
- `evidence/flow_fork_poc_original_rdb.log`, `flow_fork_combined_{rdb,sff,wave,ffr}.log`, `flow_fork_combined6_compute_limit_exceeded.log`, `broadcast_dryrun.log` — fork proofs at height 175445626.
- `evidence/flow_flashloan_pair900.log` — Increment SwapPair flashloan 900 FLOW PASS (0 bps fee).
- `evidence/flow_exit_quotes_and_economics.json`, `flow_calculations.json` — exact quotes, prices, arithmetic.
- `evidence/flow_siblings_duplicates.json`, `prices.json`, `UNVERIFIED.md`.
