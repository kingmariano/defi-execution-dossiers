# EX-393 — CreateDAO (v1 DAOForum) — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:47:28Z / Base 77078364 (v2 sibling reads Ethereum 26741024, Arbitrum 537956975)
**Dossier:** `extractables/conditional/EX-393-createdao-v1-double-vote-presale-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The v1 double-voting bug is **real and still live** on Base DAOForum: `vote()` reads current
  `staking.getVotingPower(msg.sender)` with no snapshot/vote lock; the same DFT can be staked,
  voted, unstaked, transferred to a helper address, restaked and voted again. A fork test at
  the dossier block (3/3 tests, including 1,000 fuzz runs) drains the live presale's pre-existing
  ETH.
- **Decisive blocker — live gross value is $0.69, far below $5.** At fresh Base block **77078364**
  the live DAOForum presale `0x2aA2…d236` holds **450,000,000,000,000 wei = 0.00045 ETH**
  (unchanged from dossier). At live Base Chainlink ETH/USD **$1,540.95** (dossier assumed ~$3,100,
  overstating ~2.0×), gross is **$0.6934**. After ~$0.028 exploit gas and an estimated ~$0.37 L1
  bridge cost, net repatriated is **≈$0.29**; even before all costs it is <$5.
- The dossier's 1.4 ETH minimum is not optimal: the exact minimum buy for 892,575.5 DFT double-vote
  quorum is **1.270221594142851660 ETH** (446,287.75 DFT). With own capital that is **$1,957.35
  > $500**; however a **zero-fee Balancer V2 flashloan** (20,977.16 WETH liquidity at pin) makes
  phase 1 atomic with **$0 fee**, proven on a fresh-block fork at both 1.4 ETH and the 1.27022 ETH
  minimum (profit delta exactly 450,000,000,000,000 wei).
- No other live v1 treasury/presale holds ETH/USDC/USDT/WETH; 26 v1 DAOs exist across six chains
  (dossier said 23 because it counted 1 World Chain DAO; live factories show 4), all zero-value
  treasuries. DFT has **zero DEX liquidity** (all Uniswap V2/V3/Sushi pairs zero; no exit into
  cash). v2 DAOs hold real assets but use ERC20Votes snapshots + timelocks and are not
  permissionlessly reachable.
- The 3-day voting period is a real maturity gate (T0+3d = **2027-01-02T04:47:28Z** at pin), but
  because live gross < $5 it is **NO-GO**, not maturity_gated.

## 1. Dossier re-derivation against live state

- **Fresh pin:** Base (8453) block **77078364**, hash
  `0x8e0ab55ffb10baf6aa4f5d152994a7f8a69608e7eac52da4ee50eff0ef7a7d47`, ts 1798606048 =
  2026-12-30T04:47:28Z. Dossier Base pin was 76,714,816 (+363,548 blocks).
  Cross-chain/sibling reads: Ethereum block 26741024 (`0xb395…db1a6`, ts 1798608395), Arbitrum
  block 537956975 (`0x879d…f277`, ts 1798608337), Gnosis 50049674, Unichain 67859066, Polygon
  99935430, World Chain 39635900. Raw data in `evidence/live_state_probe.json`,
  `evidence/multichain_v1_state.json`, `evidence/rpc_raw_key_calls.json`.
- **Code identity (Base, fresh block):** all v1 code hashes/sizes match the dossier's verified
  deployment:
  - DAO proxy `0x2FE3973e226269a83aC17bEeE782af7AfEf05407` 276 B, keccak
    `0x384fdae6…c9cc72f`; impl `0xB145c8d584CedDccD4f94F66C89756A0631c75C6` 19,144 B keccak
    `0xcd62337f…877e99`.
  - Staking proxy `0x2479ae09301D6e31538A45EF5126d8A5fE0E45bc` 276 B; impl
    `0xD2F83f224fb0F80b2aCeDe80B434233Dcf12ea5F` 7,562 B keccak `0xce51f9db…26baa4`.
  - Token proxy `0xde076c66eAd84c962248E19CD0099cE36B9B5b38` 276 B; impl
    `0xaaFac8c7e69454227175CCa3b6b530a54F0bD328` 8,294 B keccak `0x221519e2…cc7fe7`.
  - Treasury proxy `0xbd8DFA2Aa2EC5C9b452569cF0F9a76069ADaFAa3` 286 B; impl
    `0x9242a33dc5e6C7b010866BDDb1e2C5c4931F5a4D` 4,839 B keccak `0xcf3d9120…e5660ab6`.
  - Presale proxy `0x2aA298C4CEe1f388228372a74675E242A570d236` 195 B; impl
    `0x2A19401B1586173766F6E9bb8E186519c23b7bC8` 8,792 B keccak `0xb4192b8f…d5416f3`.
  - Factory proxy `0x8d2D2fb9388B16a51263593323aBBDf80aee54e6` 276 B; factory nonce **37**,
    DAO nonce **2** (matches dossier; no new DAOs/presales since dossier).
- **Bug path in live deployed source (verified impl sources in research recon):**
  - `DAOStaking.getVotingPower(account)` = `stakedAmount[account] * multiplier / 10000` (live
    `multipliers[0]=10000`, 1× for fresh stakes; no checkpoints).
  - `DAOStaking.unstake(amount)` immediate; no lock.
  - `DAOProposals.vote(proposalId,support)` requires `!proposal.hasVoted[msg.sender]`, adds
    current `getVotingPower(msg.sender)`; `hasVoted` is per address.
  - `DAOExecutor.execute` computes `totalVotes = forVotes+againstVotes` and compares
    `(totalVotes*10000)/staking.totalStaked() >= quorum (5000)` at execution time, `forVotes > againstVotes`.
    Same tokens recycled through two addresses double-count.
  - Secondary `_authorizeUpgrade` check is skipped when `core.executingProposal==true` (reentrancy
    during proposal execution); not needed for the value path but would allow DAO takeover after
    one passed proposal.
- **Live state (Base 77078364):**
  - Presale ETH = **450,000,000,000,000 wei** (0.00045 ETH); `totalEthRaised=450000000000000`,
    `totalEthPaidOut=0`, `paused=false`, `getTokensSold=450e18` (450 DFT), token balance
    `499,550e18` DFT, `treasury` ETH = 0.
  - `totalStaked = 1,785,151e18` DFT; `quorum=5000`; `votingPeriod=259200` (3 days);
    `minProposalStake=1e18`; `paused=false`; `proposalCount=2`, both existing proposals have
    `executed=true` (proposal 0 historical Transfer, proposal 1 historical PresaleWithdraw).
  - Token totalSupply 100,000,000 DFT; treasury DFT 94,499,999; presale DFT 499,550; staking DFT 1,785,151.
  - `calculatePurchaseAcrossTiers(1.4 ETH)=464,358.762777612441616897 DFT` (live exact; dossier
    rounded to ...124). Binary search over live `calculatePurchaseAcrossTiers` gives minimum buy
    **1,270,221,594,142,851,660 wei = 1.270221594142851660 ETH** → 446,287.750000000000083886 DFT,
    which double-votes to ≥50% quorum.
- **Fork proof:** `forge test` at dossier block 76,714,816 passes
  `test_exploit_v1_doubleVote_presaleDrain` (gas 1,998,351), `testFuzz_buySell_roundtrip` (1,000
  runs), `test_known_positive_control`. Fresh flashloan fork at block 77,078,364 passes both a
  1.4 ETH and min-capital 1.270221594142851660 ETH Balancer zero-fee flashloan exploit, profit
  delta exactly 450,000,000,000,000 wei (`evidence/flashloan_fork_test.log`).

### Difference table (dossier vs live)

| Item | Dossier claim | Fresh live observation | Difference / note |
|---|---|---|---|
| Base pin | 76,714,816 | 77,078,364 (+363,548 blocks) | state unchanged |
| Presale ETH | 450,000,000,000,000 wei | same 450,000,000,000,000 wei | 0.00045 ETH |
| ETH price / profit | ~$3,100/ETH → $1.40 | Chainlink Base **$1,540.95** → **$0.6934 gross** | dossier ~2.0× overstated |
| Minimum buy | 1.4 ETH (464,358.76 DFT) | **1.270221594142851660 ETH** (446,287.75 DFT) at quorum | dossier not optimized; 1.4 ETH still works |
| Flashloan | not tested | Balancer V2 0-fee WETH flashloan, 20,977.16 WETH liquidity; fork-tested | eliminates $500 capital gate |
| v1 DAO count | 23 (Base 9, Arb 5, Polygon 5, Gnosis 2, Uni 1, World 1) | **26** (World Chain 4; factories 4×N+1 nonces; all treasuries 0 ETH) | dossier undercounted World Chain by 3, no extra value |
| Other chain value | 0 ETH / illiquid | confirmed 0 ETH/USDC/USDT/WETH across 9 treasury addresses on all 6 chains | matches |
| v2 assets | Ethereum ~$254 USDC/USDT; Arb 9.3M DFR + LP | Ethereum tl1 4.555 USDC+5.93 USDT, tl2 26.84 USDC+216.72 USDT; Arb timelock 9.3M DFR of 10M supply | unchanged; v2 protected |
| Proposal state | not stated | proposalCount=2, both executed=true; no pending competing proposal | no race to drain presale |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** canonical Base bridge via `L1StandardBridge
  0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / OptimismPortal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (deposit ETH to Base, ~1–5 min, L1 gas only,
  no meaningful minimum). Fallbacks: instant relay Across/Relay/LiFi (~seconds; live quote
  **UNVERIFIED**, APIs unreachable from session), or CEX ETH withdrawal on Base.
- **Gas token:** Base native ETH; send ~0.001 ETH (~$1.54) buffer from treasury for phase 1 + phase 2.
- **Base → ETH (profit 0.00045 ETH):** canonical withdrawal through OptimismPortal requires an L2
  withdrawal tx, L1 `proveWithdrawalTransaction` and `finalizeWithdrawalTransaction` after the
  7-day challenge window; L1 gas ~350k units at observed Ethereum gas price 0.686 gwei ≈
  0.000240 ETH ≈ **$0.37** (at 1 gwei $0.54; at 5 gwei $2.70, exceeding profit). Instant relay
  (Across/Relay) has fixed/min fees that likely exceed 0.00045 ETH; live quote **UNVERIFIED**.
  You could also leave ETH on Base or spend it there, but treasury is Ethereum. Net repatriated
  estimate = gross $0.693 − exploit gas ~$0.028 − bridge L1 gas ~$0.37 ≈ **$0.29** (gross on-Base
  net ≈$0.66). Either way <$5.
- **Net repatriated value now: ≈$0.29** (gross $0.69; $0 if bridge fee exceeds dust).

## 3. Private mempool / front-running

- Base uses the Coinbase-operated FCFS sequencer; there is no canonical permissionless
  Flashbots-Protect/MEV-Blocker builder relay on Base. Options: direct sequencer RPC
  (`https://mainnet.base.org`), own node, or commercial protected RPC (bloXroute Protect / other
  if supported) via `PRIVATE_RPC_URL`. 
- **Copycat analysis:** phase 1 is one atomic flashloan tx. A searcher copying the calls from
  their own address only creates proposals paying *their* address, not yours; they cannot steal
  your proposal's recipient. They could try to drain the presale first with their own 1.27 ETH
  flashloan and 3-day proposals; at $0.69 profit that is economically irrational and no pending
  proposal exists at pin (`proposalCount=2`, both executed). Phase 2 execution is permissionless
  and recipient-fixed: a copycat executing first only pays gas for you. Worst-case MEV loss ≈ gas.

## 4. Flashloan feasibility

Mandate hypotheses tested with live Base state at block 77078364:

1. **Atomic flashloan of required asset:** **FEASIBLE — Balancer V2 Vault
   `0xBA12222222228d8Ba445958a75a0704d566BF2C8`**, WETH `0x4200…0006`, live WETH balance
   **20,977.164630998647636 WETH**; `getProtocolFeesCollector()` =
   `0xce88686553686da562ce7cea497ce749da109f9f` reports `getFlashLoanFeePercentage() = 0`
   (0 bps). Borrow **1.270221594142851660 WETH** (or 1.4 WETH), unwrap to ETH, buy/stake/vote/
   unstake/double-vote/sell DFT back, wrap 1.270221594142851660 WETH and repay Vault; **fee $0**.
   Fork-tested at fresh block: both 1.4 ETH and min 1.27022 ETH cases PASS with profit delta
   450,000,000,000,000 wei (`evidence/flashloan_fork_test.log`). Aave V3 is **not** preferred:
   aToken `0xD4a0…8bb7` holds 21,013.7 WETH but `FLASHLOAN_PREMIUM_TOTAL=5` bps → fee on
   1.27022 ETH = 0.0006351 ETH ≈ **$0.979 > gross $0.693**, negative before gas. Uniswap V3
   WETH/USDC 0.01% pool `0xb4cb…00e5` holds 136.25 WETH, fee 0.01% = 0.000127 ETH ≈ $0.196, net
   still <$5; 0.05% pools charge $0.979 > profit. Uniswap V2 pair `0x88a4…bb9c` holds 348.36 WETH,
   flash-swap fee 0.30% ≈ $5.87, far above profit.
2. **Acquisition-only flashloan:** Same flow; only ETH/WETH is acquired transiently and repaid from
   the presale sell-back in the same tx. Feasible with Balancer 0 fee (tested); Aave/Uni fees
   versus gross profit as above. Acquisition without flashloan requires 1.27022 ETH = $1,957.35
   own capital, recovered same tx (only 3-day proposal wait holds no capital).
3. **LP/receipt/PT token flashloan:** No relevant LP/receipt/PT token; the bought asset is DFT
   (18-dec ERC20 with zero DEX liquidity). Flashloaning DFT would require an external LP/whale and
   does not avoid the ETH quorum-buy roundtrip; none identified. Not applicable.
4. **Flashloan + collateralized loop:** Not needed; flashloan is uncollateralized via Balancer V2
   with 0 fee; no lending loop improves on 0 fee and any positive fee exceeds or consumes profit.
5. **Cross-chain/non-atomic substitute:** Not necessary; phase 1 is atomic within Base. The 3-day
   voting period is a state/time gate, not a capital lock because the DFT is sold back and loan
   repaid in phase 1. Non-atomic funding would need 1.27022 ETH bridged from Ethereum (capital
   >$500) and offers no advantage over 0-fee flashloan.
- **Final determination: feasible** (Balancer V2, WETH, 1.27022–1.4 WETH, fee 0, atomic repayment),
  but profit still <$5. `flashloan_feasible=true`, `flashloan_provider="Balancer V2 Vault ..."`,
  `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Minimum all-in capital:** with Balancer 0-fee flashloan, principal is borrowed and repaid
  atomically; own capital = exploit gas ~0.000018 ETH (~$0.028 for a conservative 3.0M L2 gas at
  6,000,000 wei; L1 data fee `getL1Fee(4000 bytes)=579,073,418 wei ≈$0.0000009`) plus optional gas
  buffer. If not using a flashloan: **1.270221594142851660 ETH = $1,957.35** (minimum for quorum
  with double-vote; dossier's 1.4 ETH = $2,157.33) — **$1,457 above the $500 budget** (shortfall
  $1,457.35 at min buy). Either way profit is gross 0.00045 ETH.
- **Loopability:** no `loopable=false`, `loops=0`. Presale ETH is a one-time static balance. After
  draining it, presale has 0 ETH and DFT remains illiquid. Staking pays no rewards (only voting
  power multipliers: 1×, 1.25× after 7d, 1.5× after 30d, 2× after 90d); waiting 90 days for 2× would
  halve DFT needed to 446,287.75 DFT but requires ~$1,957 capital locked/exposed 90 days with
  opportunity cost (~$24 at 5%/yr) versus $0.69 gross — uneconomic and cannot use a 3-day flashloan.
  Buy/sell rounding loop: exact math/fuzz shows buy/sell roundtrip can only move rounding dust from
  the presale's own ETH balance (observed max ~100,001 wei per roundtrip across 200k sampled sizes;
  gas per loop ~1.8e9 wei, ~18,000× larger than gain); total possible dust ≤ 450e12 wei. No positive
  loop.
- **Binding constraint:** live presale ETH balance 0.00045 ETH.

## 6. Maximum profit and siblings

- **Max extractable at live state:** 0.00045 ETH = **$0.6934 gross**, **$0.66 on-Base net** of
  exploit gas, **≈$0.29 repatriated** net of estimated bridge L1 gas. Extraction is capped by the
  presale's ETH balance; treasury/DFT cannot be converted to more because DFT DEX liquidity is zero
  and presale `sell` pays only from its ETH balance. Arithmetic:
  `450,000,000,000,000 wei / 1e18 × $1,540.95 = $0.6934275`; gas `3,000,000 × 6e6 = 1.8e13 wei =
  0.000018 ETH = $0.02774`; L1 fee `579,073,418 wei = $0.00000089`; net on Base `$0.66569`;
  bridge L1 est `350,000 × 0.686 gwei = 0.00024025 ETH = $0.37025` → `$0.2954`; report rounds
  to $0.29.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| DAOForum v1 presale (target) | Base | `0x2aA298C4CEe1f388228372a74675E242A570d236` | 0.00045 ETH; 499,550 DFT | $0.69 gross / $0.29 net | **live bug**, presale ETH $0.69, 3-day gate | `live_state_probe.json`; flash fork |
| DAOForum v1 DAO/staking/token/treasury | Base | `0x2FE3…` / `0x2479…` / `0xde07…` / `0xbd8D…` | treasury 0 ETH; 94.5M DFT illiquid | $0 | same bug, no external value | `live_state_probe.json` |
| ShillDAO v1 presale | Base | `0xee5cac0450edb2a267557c4109eee40dfabbf05b` | 0 ETH | $0 | presale empty | `multichain_v1_state.json` |
| 8 other Base v1 DAOs | Base | `0x2571…`,`0xD80d…`,`0x7981…`,`0xe358…`,`0xa191…`,`0x35EB…`,`0x846b…`,`0x061a…` | treasuries 0 ETH/USDC/USDT/WETH | $0 | no external value | `multichain_v1_state.json` |
| Arbitrum 5 v1 DAOs | Arbitrum | same addresses | treasuries 0 ETH/USDC/USDT/WETH; factory nonce 21 | $0 | no presale code, empty | `multichain_v1_state.json` |
| Polygon 5, Gnosis 2, Unichain 1, World Chain 4 v1 DAOs | multiple | same 9 treasury addresses | all treasury ETH/USDC/USDT/WETH 0; factory nonces 21/9/5/17 | $0 | no value; World Chain count 4 not 1 | `multichain_v1_state.json` |
| Ethereum v2 Zenland timelocks | Ethereum | `0xcF3f…B0FB` / `0xA979…20dD` | 4.555 USDC+5.93 USDT; 26.84 USDC+216.72 USDT ≈ $254.05 | $0 permissionless | v2 snapshots + timelock (minDelay 1d / 3h) | `v2_siblings_live.json` |
| Arbitrum v2 DAOForum timelock | Arbitrum | `0x27c5…25E8` | 9,300,000 DFR of 10M supply; minDelay 3h; dossier LP ~$1,119 | $0 permissionless | ERC20Votes snapshot; no 100k DFR threshold reachable | `v2_siblings_live.json` |
| DFT DEX markets | Base | Uniswap V2/V3/Sushi/Aerodrome | **0 pairs / 0 liquidity** | $0 exit | token cannot be sold for ETH/USDC | `live_state_probe.json` |

- **Cap:** presale ETH balance; no other positive-value permissionless v1 target; DFT token
  balances have no exit. Duplicate/overlap check: `pocs/INDEX.csv` only EX-393; no prior
  EX-01..EX-223 report mentions CreateDAO; not related to keys/EX-400/401 or EX-371.

## 7. Timing, locks and maturity

- **Gate:** 3-day DAO voting period (`votingPeriod()=259,200 s`). If phase 1 executes at T0 =
  2026-12-30T04:47:28Z (pin time), proposal `endTime = T0 + 259,200 = 2027-01-02T04:47:28Z`.
  After that anyone may call `execute(pidWithdraw)` then `execute(pidTransfer)`. No capital is
  locked during the wait (phase 1 buys/stakes/votes/unstakes/sells/repays in one tx).
- **Ways to shorten:** none for `endTime` (3-day constant; cannot be changed without governance).
  You can avoid the 3-day wait only by not relying on this governance drain; no secondary market
  for proposals. Voting multiplier 2× requires 90 days and is worse economically.
- **Dated calendar:** T0 2026-12-30T04:47Z phase 1 (flashloan+votes+sell, profit still in presale) →
  T0+3d **2027-01-02T04:47:28Z** phase 2 `execute(pid1)` (presale ETH→treasury) + `execute(pid2)`
  (treasury ETH→recipient, 0.00045 ETH) → if repatriating: Base L2 withdrawal + Ethereum prove at
  ~T0+3d, finalize after 7-day challenge ~2027-01-09 → ETH treasury. Current time value of all
  steps <$1, far below threshold.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: DAO/staking/token upgrade or pause by governance/owner | L | M | Preflight code hashes/impl, paused, presale balance; phase1 reverts atomically if changed | L |
| Market: zero DFT DEX liquidity; ETH price move changes USD | M | L | Only ETH balance is extracted; USD at live oracle; gross stays 0.00045 ETH | M |
| Execution: wrong chain/RPC/nonce/gas; script preflight abort | M | L | Script enforces chain 8453, oracle freshness, balance, thresholds; env-only key; atomic phase1 | L |
| MEV/front-run: copycat creates own proposals or tries to drain presale first | L | L | Phase1 atomic; recipient fixed to signer; no pending proposal; phase2 permissionless recipient-fixed | L |
| Bridge/funding: L1 withdrawal 7-day delay, gas > profit, relay minimum/failure | H | M | Do not bridge dust; leave on Base or require higher gross; fallback relay/CEX; worst-case bridge loss avoided by not bridging | H |
| Regulatory/legal: governance exploit / unauthorized DAO drain; tax/KYC | M | M | Self-custody, legal review; exploit is on-chain unprivileged but may violate terms; low value | M |
| Counterparty/admin: factory owner deprecated v1 but contracts live; original staker could unstake changing quorum denominator | L | L | Script reads live totalStaked and chooses buy size; can leave 1 wei staked if denominator changes; no effect on small profit | L |
| Token behavior: DFT transfer tax zero at pin; owner could set tax/whitelist | L | L | Live taxRate=0; preflight reads tax; script verifies token transfer | L |
| Time/maturity: 3-day wait; presale ETH could be swept by another governance proposal | L | L | At pin no pending proposals; only permissionless approval requires 1.27 ETH economic outlay for $0.69 | L |

- **Worst-case loss:** phase 1 revert loses Base gas only (~$0.02–0.03); flashloan is atomic and
  reverts with it, so no debt. If phase 1 lands and phase 2 never executes, loss = gas only; no
  principal at risk (DFT sold back, ETH recovered same tx). If using own capital, capital is also
  recovered in phase 1; bridge failure after phase 2 risks only the $0.69 dust plus bridge gas.

## 9. Execution package

- Files: `broadcast/CreateDAOExploit.s.sol` (phase 1 script + exploit/voter helpers),
  `broadcast/ExecuteProposals.s.sol` (phase 2), `broadcast/run.sh` (phase 1 guarded runner),
  `broadcast/submit.sh` (phase 2 guarded runner), `broadcast/unsigned_tx.json` (parameter templates),
  `broadcast/foundry.toml`, `broadcast/README.md`.
- Dry-run (no key):
  ```bash
  export RPC_URL="https://mainnet.base.org"
  export RECIPIENT="0x000000000000000000000000000000000000dEaD"
  export CONFIRM_BROADCAST=0
  ./broadcast/run.sh
  ```
  Expected: logs `presale_eth_wei 450000000000000`, `gross_usd_cents 70`, then reverts
  `ABORT: gross profit below $5 threshold (NO-GO at live state)`. Captured in
  `evidence/preflight_dryrun.log`.
- Broadcast (only if user accepts sub-$5 or gates change): set `PRIVATE_KEY`, `RECIPIENT`
  (must equal signer), `CONFIRM_BROADCAST=1`, `ALLOW_SUB_THRESHOLD=1`; record `pid1`, `pid2`,
  `maturity_timestamp`. After maturity set `PROPOSAL_ID_1/2`, `CONFIRM_BROADCAST=1` and run
  `./broadcast/submit.sh`. No keys on CLI/files; env names only.
- Preflight aborts: chain ≠8453, stale oracle >1 day, presale empty, borrow <1.270221594142851660
  ETH or >10 ETH sanity cap, gross <$5 unless override, recipient ≠ signer on broadcast; phase 2
  aborts if voting not ended or already executed.
- Private mempool route: Base sequencer FCFS, no canonical private relay; direct/private RPC via
  `PRIVATE_RPC_URL`; phase 1 atomic, copycat cannot redirect recipient; phase 2 permissionless.
- Rollback/exit: phase 1 flashloan atomic; revert loses gas only. Phase 2 has no funds locked; if
  not executed, proposals expire without draining. After execution, presale/treasury ETH = 0.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The v1 double-voting bug is confirmed live on Base and fork-proven, and the
minimum capital can be reduced to gas (~$0.03) using a zero-fee Balancer V2 flashloan, but the
entire live prize is **0.00045 ETH = $0.6934** at live Chainlink ETH/USD $1,540.95 — **$4.31 short
of $5 before any cost**. After exploit gas and repatriation L1 gas, net is ≈**$0.29** (on-Base
net ≈$0.66), and there are no other live v1 treasuries/presales with value. The 3-day voting period
is a maturity gate (2027-01-02T04:47:28Z for T0=pin), but with gross <$5 it is a no-go rather than
maturity_gated. No permissionless repeatable stream exists: staking has no rewards, DFT has zero
DEX liquidity, and buy/sell rounding dust moves only tiny amounts out of the same 0.00045 ETH
balance while costing ~18,000× more in gas per loop.
- **What would change the verdict:** presale/treasury ETH balance above ≈0.00327 ETH (~$5.04 at
  current price) or another v1 presale/treasury holding ≥$5 of ETH/stablecoins with exit liquidity;
  if funds are locked behind the 3-day period and ≥$5 net, classify `maturity_gated` with exact
  maturity date. Flashloan funding is already solved (0 fee).
- Residual caveats: live Across/Relay quotes UNVERIFIED (bridge L1 gas estimate only); v2 assets
  verified live but full v2 governance-exploit analysis relies on OZ ERC20Votes/timelock semantics
  from dossier/source.

## 11. Evidence index

- `evidence/live_state_probe.json` — Base fresh state, code hashes, presale/staking/token/treasury,
  min-buy binary search, ETH/USD, gas/oracle, DEX pairs, 9 Base v1 DAOs.
- `evidence/rpc_raw_key_calls.json` — 29 raw Base JSON-RPC request/response pairs.
- `evidence/multichain_v1_state.json` — Arbitrum/Base/Optimism/Polygon/Gnosis/Unichain/World Chain
  factory nonces, treasury ETH/USDC/USDT/WETH balances, presale code/balances.
- `evidence/v2_siblings_live.json` — Ethereum Zenland timelocks + Arbitrum DAOForum v2 timelock live.
- `evidence/providers_base.json` — Balancer/Aave/Uniswap/Morpho lender live balances/fees.
- `evidence/historical_fork_test.log` — dossier block 76,714,816: 3/3 tests pass (exploit gas
  1,998,351; fuzz 1,000 runs; positive control).
- `evidence/flashloan_fork_test.log` — fresh block 77,078,364: 2/2 Balancer zero-fee flashloan
  exploits pass at 1.4 ETH and 1.270221594142851660 ETH min, profit 450,000,000,000,000 wei.
- `evidence/economics.json` — exact arithmetic, price comparison, gas, bridge estimate, dust loop.
- `evidence/negative_controls.json` — zero external value, DEX zero, v2 protected, dust loop bounds.
- `evidence/preflight_dryrun.log` — script compile + preflight abort at live state.
- **UNVERIFIED:** exact live Across/Relay bridge quotes (API unreachable); Arb v2 LP NFT position
  value (dossier ~$1,119; only 9.3M DFR balance re-read live); complete v2 role-member enumeration.
