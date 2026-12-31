# EX-22 — Goose Finance — BSC

**Verdict:** GO · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:23:33Z / BSC block `140736220`
**Dossier:** `extractables/executable_now/EX-22-goose-finance-share-accounting.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`StrategyGooseEgg` (VaultChef pool 60 on BSC) still prices deposited shares before `_farm()` harvests
and folds pending EGG, and the live strategy holds **61,775.219835 EGG** of harvestable pending rewards
at pinned block `140736220` (vs 50,718.319 at the dossier pin — +21.7%, W/S unchanged).
A one-transaction flash-swap exploit on the Pancake **V1** EGG/WBNB pair (actual fee **0.2%**, not the
dossier's assumed 0.25%) borrows **6,319,664.56 EGG**, uses a dust deposit to trigger the harvest and a
single second deposit + one withdraw to capture the folded rewards, repays the flash, and nets
**8,649.760057 EGG** = **$7.99 after all exit swap, gas and ETH↔BSC bridge costs** (spot exit $8.17;
gross before 0.2% flash fee 21,314.418 EGG (value ~$20.12)). Minimum capital from the ETH treasury is only
**~$0.765** (0.0005 ETH bridged for BNB gas; flash principal is borrowed and repaid in-tx), fitting the
$500 budget. The attack is permissionless, atomic and executes now; it is **not immediately loopable**
(a second attack in the same state loses 7,776.59 EGG per negative control) and re-arms after reward
accrual (~2 days for positive, ~3 days for >$5 net). **GO — `executable_within_budget`.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Goose Finance, BSC chain id 56; pinned live block **140736220**,
  hash `0x172e7c29e9865b52bcbb17e88036b855341724ab2f9928fa8545f5ea851f9085`, timestamp 1797899013.
- **Addresses and code hashes (live `eth_getCode` + `keccak256`):**
  - EGG `0xF952Fc3ca7325Cc27D15885d37117676d25BfdA6`, 12,299 bytes, hash `0x8162d372…4db8`.
  - VaultChef `0x3F648151f5D591718327aA27d2EE25edF1b435D8`, 14,248 bytes, hash `0x8787eafb…0f87`; 288 pools; pid 60 want=EGG/alloc=6000/strat=`0x0980…`.
  - StrategyGooseEgg `0x09806632AAbc99ae43a8644f336F38f9F559B26B`, 11,563 bytes, hash `0x3c5bc90f…be6d`; verified source `StrategyGooseEgg.sol` (solc 0.6.12, runs 5000); live `paused()==false`, `owner()==VaultChef`, `adminAddress()==0x9e40…`.
  - MasterChef `0xe70E9185F5ea7Ba3C5d63705784D8563017f2E57`, hash `0x733cd7d0…bfa`; pool 25 WEGG, allocPoint 2500, totalAllocPoint 18600, eggPerBlock `0.7e18`, lastRewardBlock `140078515`.
  - Flash source pair `0xd1B59D11316E87C3a0A069E80F590BA35cD8D8D3` (WBNB/EGG), 8,666 bytes, hash `0x3d0e7f1e…4061`, factory `0xBCfCcbde45cE874adCB698cC183deBcF17952812` (**Pancake V1, 0.2% fee**).
  - Alternate/exit pair `0x19e7cbECDD23A16DfA5573dF54d98F7CaAE03019` (BUSD/EGG), same hash, same V1 factory; router `0x05fF2B0DB69458A0750badebc4f9e13aDd608C7F` (factory = V1).
- **Bug path in deployed code (`StrategyGooseEgg.sol`):**
  - `_deposit` lines 74–88 compute `sharesAdded = _wantAmt * sharesTotal * 9990 / wantLockedTotal / 10000` **before** calling `_farm()`.
  - `_farm()` lines 94–102 wraps the full EGG balance and adds it to `wantLockedTotal`, then calls `MasterChef.deposit(pid, wantAmt)`; MasterChef harvests pending EGG to the strategy as idle EGG **after** `wantLockedTotal` was updated.
  - `_withdraw()` lines 132–156 harvests pending via MasterChef.withdraw, unwraps/transfers only `_wantAmt`, and subtracts only `_wantAmt` from `wantLockedTotal`; newly harvested EGG stays idle in the strategy until the next `_deposit`/`_farm` folds it.
  - Attack sequence (optimized vs dossier): (1) flash-borrow `A` EGG from V1 pair; (2) `VaultChef.deposit(60, 1e12 wei)` dust triggers harvest of all pending EGG into idle; (3) `VaultChef.deposit(60, A-1e12)` mints shares against stale `wantLockedTotal` (excluding idle) **then** `_farm()` folds idle + principal into `wantLockedTotal`; (4) one `VaultChef.withdraw(60, max)` redeems shares at the inflated `wantLockedTotal`; (5) repay V1 pair `ceil(A*1000/998)` and swap profit EGG→BNB via V1 router.
- **Live state reads (raw in `evidence/live_reads_bsc.json`):**
  - `wantLockedTotal()` = `9243765864186080670773198` wei (9,243,765.864186080670773198 EGG)
  - `sharesTotal()` = `1184578243937320484853962` wei (1,184,578.243937320484853962 shares)
  - `EGG.balanceOf(strategy)` = `0`; `MasterChef.pendingEgg(25, strategy)` = `61775219835366881900968` = **61,775.219835366881900968 EGG**
  - `MasterChef.userInfo(25,strategy).amount` = 9,243,765.864186080670773198 WEGG; `eggPerBlock` = `0.7e18`; pair1 reserves `(21.710162141170471574 WBNB, 10,101,052.826942308537000053 EGG)`; pair2 `(10,156.970387571484648231 BUSD, 10,758,488.424125514498881101 EGG)`.
  - No deposit/withdraw interaction since `lastRewardBlock=140078515`; W/S are exactly unchanged from the dossier pin. No post-dossier exploitation observed.
- **Fork reproduction (`evidence/fork_live_goose.log`, source `evidence/fork_tests_goose.sol`):**
  - pinned block 140736220, exact 3-call attack with `A=6,319,664.561920243505149706 EGG` returns `withdraw=6,340,978.980417530911547575 EGG` and net **+8,649.760056565475525825 EGG** after repaying `6,332,329.220360965436021750 EGG`; `W: 9243765864186080670773198 → 9284226665524151772724678`; `S → …963` (1 wei residual share); pending → 0; idle → 0; attack gas 917,199 (with swap ~1.01M; script deploy+attack estimate 2,187,595).
  - Negative controls: pre-harvesting via owner `earn()` before attack yields **−16,429.837 EGG** (from 50,000 buffer); a second identical attack after pending is 0 loses **−7,776.586 EGG**; a single deposit without the second folding deposit loses **−902.468 EGG** on 1M EGG (0.09% entrance fee). All PASS; controls in log.
- **Difference table:**

| Item | Dossier claim (pin 140618500) | Live observation (pin 140736220) | Difference / explanation |
|---|---|---|---|
| Pinned block | 140618500 | 140736220 | +117,720 blocks (~14.7 h at 0.45 s/block); fresh post-dossier state |
| `pendingEgg(25,strategy)` | 50,718.319126553145235105 EGG | **61,775.219835366881900968 EGG** | +10,989.46 EGG (+21.7%) accrued; W/S unchanged |
| `wantLockedTotal` / `sharesTotal` | 9,243,765.864186… / 1,184,578.243937… | identical | No deposits/withdrawals since pin |
| Pair type/fee | "Pancake EGG-WBNB pair"; assumed 0.25% (`*10000/9975` repay) | **Pancake V1** pair, factory `0xBCfC…2812`; source K check uses `balance*1000 - amountIn*2` → **0.2%**; repay `ceil(A*1000/998)` | Dossier overstated flash fee by 0.05% of A (~1,690 EGG at old size); corrected fee 12,664.658 EGG at optimized size |
| Attack path | 2 full deposit/withdraw rounds with A, then x (~A) | Dust deposit triggers harvest; second deposit A−dust mints all shares before idle fold; **one** withdraw | Removes one entrance fee (~0.1% of A) and lets optimum size rise to 6.319M EGG |
| Dossier flash net | 733.935 EGG at A=1.64M (~$0.70), gross stated 4,839.308, fee 4,105.372 | Optimized gross 21,314.418 EGG; V1 fee 12,664.658 EGG; **net 8,649.760 EGG**; exit 0.0185147 BNB; **$7.99 after all costs** | Dossier arithmetic also mis-stated gross/fee (log exact: final withdraw 1,644,844.211087 EGG − A 1,640,000 = gross 4,844.211; fee exact 4,110.276; net 733.935); live pending and optimized path raise net |
| Own-capital figure | 16,085.4 EGG at A=9.243M | Not used; acquisition/exit on thin pools costs ~5%+ each way | Flash path needs no EGG purchase and dominates |
| Verdict | EXTRACTABLE / HIGH | Still vulnerable; **GO executable_within_budget** | Live-verified, reproducible, net $7.99 > $5 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (gas funding):** bridge **0.0005 ETH** from Ethereum to BNB on BSC via LI.FI live quote
  (2026-12-22 ~00:40 UTC), route **LayerSwap**: `0.0005 ETH → 0.00166077 BNB` (min 0.00165247 BNB),
  execution ~**22 s**, fees: LI.FI fixed $0.0019 + LayerSwap 0.10% ≈ $0.0074 + Ethereum source gas
  ~$0.0212. Minimum quote amount 0.0005 ETH. Gas token BNB is acquired in the same bridge. Fallbacks:
  Relay / Stargate / deBridge via LI.FI, or CEX (Binance) BNB withdrawal (KYC, ~0.0005–0.001 BNB fee,
  minutes-hours). Evidence: `evidence/bridge_exit_quotes.json`.
- **BSC → ETH (repatriation):** attack auto-swaps net EGG profit → WBNB → native BNB to owner in the
  same tx via Pancake V1 router. Bridge **~0.02007 BNB** back via LI.FI route **Relay**:
  `0.02007 BNB → ~0.0058878 ETH` (quote for 0.020073 BNB: 0.00588982 ETH, min 0.00586037), ~**5 s**,
  fees: fixed ~$0.0221 + relayer gas ~$0.0069 + service 0.46% ~$0.0385 + BSC source gas ~$0.0029.
  Fallback: LayerSwap BNB→ETH (~24 s), Stargate/deBridge via LI.FI, or CEX BNB deposit → ETH withdrawal.
- **Net repatriated value:** spot exit value of 8,649.760 EGG is 0.018514684725 BNB = **$8.1628** (BNB
  $440.88); BUSD alternative exit is 8.143277 BUSD. Deducting BSC gas 0.00010938 BNB ($0.0482), exit
  swap fee/impact (~$0.01), funding source gas $0.0212, return source gas $0.0029, bridge fixed/service
  fees ~$0.0695, net returned to ETH treasury = **~0.005388 ETH = $7.99** (0.005388 ETH × $1487.37
  ≈ $8.01 before source-gas handler; exact calc in `calculations_goose_output.json` 7.9896).
- **Minimum amount / protected floor:** the attack enforces `minBnbOut = 0.0166 BNB` in the router
  call, so a degraded exit reverts rather than return less. Bridge minimum checked: 0.0005 ETH works.

## 3. Private mempool / front-running

- **BSC private routes (chain id 56 verified live):** **bloXroute BSC Protect RPC**
  `https://bsc.rpc.blxrbdn.com`; **PancakeSwap MEV Guard** `https://bscrpc.pancakeswap.finance`;
  **48Club privacy RPC** `https://rpc.48.club` / `https://privacy.bsc-rpc.com`. BSC has no trustless
  canonical Flashbots Protect; these are third-party private relays/builders.
- **Submission command:** `PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com CONFIRM_BROADCAST=I_UNDERSTAND_EX-22_BSC ./run.sh --broadcast`
  (or raw `forge script src/GooseAttack.s.sol:GooseAttackScript --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv`).
  Alternative: sign locally and call 48Club Puissant `eth_sendPrivateTransaction` at
  `https://puissant-builder.48.club/` (or bloXroute Cloud `bsc_private_tx` with account auth).
- **Copycat/front-run analysis:** the exploit is one atomic tx (flash swap + 3 VaultChef calls +
  repay + swap). A public-mempool searcher can either copy it with higher priority fee or grief it by
  front-running a dust `deposit(60, 1e12)` + `withdraw` that harvests pending EGG into idle (spoiling
  the pre-fold snapshot at cost of gas; the rewards remain in the strategy for existing holders).
  Copying requires seeing the pending tx; private routing removes that window. Because the tx is
  atomic, a searcher cannot exploit a half state; they either win the ordering or the tx reverts.
  Use a fresh low-balance key and `minBnbOut`; never submit via public RPC.
- No bundle/order requirement; a single private transaction inclusion is enough; BSC builder empty-block
  ordering risk is mitigated by using Protect/MEV Guard and retrying with a fresh simulation if pending
  changes.

## 4. Flashloan feasibility

- **Atomic flash swap of EGG (chosen, fork-proven):** Pancake **V1** pair1 `0xd1B59…8D3`
  (WBNB/EGG, 0.2% fee). Borrow **A = 6,319,664.561924 EGG**; repay `ceil(A*1000/998) =
  6,332,329.220360 EGG`; flash fee **12,664.658441 EGG** = **$11.9566**; gross extraction
  21,314.418497 EGG; net **8,649.760057 EGG**. Pair1 EGG reserve 10,101,052.827 > A, so liquidity
  covers it; pair2 has 10,758,488.424 EGG as an alternate source. Repayment path: withdraw inside
  callback leaves enough EGG to repay; negative controls show insufficient profit reverts cleanly.
- **Acquisition-only flashloan / swap route:** borrowing BUSD/BNB and swapping to EGG incurs 0.2%
  swap fee plus price impact (5% at ~$500 against a $10.1k pair) and later exit costs; not economical
  vs direct EGG flash. Own-capital at $500 (529,611 EGG) gives 2,339.65 EGG gross before acquisition
  (~$2.21) but round-trip acquisition/exit impact/fees (~5.4%+) exceed it; do not use own capital.
- **LP/receipt/PT token flashloan:** EGG/WEGG has no usable external money-market pool; WEGG is a
  1:1 wrapper with no V1/V2/V3 external pair found; the LP token itself is the pair, and borrowing it
  does not provide EGG without unwrapping liquidity. Not applicable/not needed.
- **Flashloan + collateralized loop:** no loop needed; EGG is not listed on Venus (55 markets checked,
  live) or Aave V3 BSC (8 reserves checked, live), so no collateralized borrow/carry path exists;
  the exploit is complete in one atomic pair flash swap.
- **Non-atomic substitute:** not needed; atomic swap is feasible and lower cost than any borrow-and-hold.
  If a lender flash were unavailable, own-capital route would need pre-existing EGG and is not acquirable
  at sane cost within $500.
- **Conclusion:** **flashloan feasible** via Pancake V1 pair flash swap; provider `0xd1B59…8D3`
  (or `0x19e7…3019`); asset EGG; fee 0.2% / $11.96; fork proof in `evidence/fork_live_goose.log`.

## 5. Minimum capital and loopability

- **All-in minimum capital (ETH treasury → execution):** principal **$0** (atomic flash-borrowed EGG,
  repaid in same tx); BSC gas 2,187,595 gas × 0.05 gwei = 0.00010938 BNB = **$0.0482**; bridge funding
  0.0005 ETH = **$0.7437** + Ethereum source gas ~$0.0212; bridge funding fees ~$0.0093; token
  acquisition $0 (EGG not purchased); lock $0. **Minimum funded wallet = 0.0005 ETH + source gas ≈
  $0.765**; consumptive cost (gas + source gas) ~$0.07, funding principal recovered. Compare **$500**:
  fits with **$499.24 headroom** (no shortfall). If the user already holds BNB on BSC, minimum at-risk
  capital is **~$0.048** gas.
- **Loopability:** **not immediately loopable** — `loopable: false`, `loops: 0`. After the first
  extraction pendingEgg=0 and idle=0; the identical second attack in the same state loses
  **−7,776.586 EGG** (negative control, buffer 50k) because the 0.1% entrance fee and 0.2% flash fee
  have no reward to capture.
- **Binding constraint / decay / stop condition:** pending rewards accrue from MasterChef at
  `0.7 × 2500 / 18600 = 0.094086 EGG/block`; observed BSC block time 0.45 s → **18,064.5 EGG/day**.
  Break-even for positive net is ~27–28k pending EGG (~1.5 days); at 2 days net exits ~$0.70,
  3 days ~$5.36, 4 days ~$12.33 (table in `calculations_goose_output.json`). After each cycle W grows
  by R − profit (~0.4% at first cycle), slightly diluting future capture (decay <1%/cycle). Stop when
  pending computed net ≤ gas+bridge+exit (~$0.08) or strategy paused/owner changed/pool admin changes
  emission. Re-run the guarded dry-run before each re-arm; do not keep capital idle/locked.
- **Time-gated repeat calendar:** T+0 after first harvest: pending=0; T+2d: $0.70; T+3d: $5.36;
  T+4d: $12.33; T+7d: $38.19 (single pair cap ~10.1M EGG at large R; nested two-pair flash possible
  but not modelled past cap).

## 6. Maximum profit and siblings

- **Live-liquidity-capped optimized max (now):** optimize exact integer model over A with V1 0.2% fee:
  - A* = **6,319,664.561924 EGG** (pair1 EGG reserve 10,101,052.827 — cap not reached)
  - gross `withdraw − A` = **21,314.418497 EGG**
  - V1 flash fee = **12,664.658441 EGG** ($11.9566)
  - net EGG = **8,649.760057 EGG** (net spot $8.1661 at pair2 spot $0.00094408898/EGG)
  - exit BNB = **0.018514684725 BNB** ($8.1628 at $440.88/BNB); exit BUSD = 8.143276831 BUSD
  - final net after gas + exit swap + ETH↔BSC bridge round trip = **$7.99** (calc 7.9896).
- **Size table (spot net before gas/bridge):** 100k A → $0.34; 500k → $1.60; 1M → $2.94; 2M → $5.03;
  4M → $7.40; 5M → $7.93; 6.32M → **$8.17**; 8M → $7.86; 10M → $6.84 (full table in `calculations_goose_output.json`).
  Theoretical own-capital ceiling with unlimited pre-held EGG is ~R − 0.1%W ≈ 52.5k EGG (~$50), but
  EGG is not acquirable at sane cost and own capital far exceeds $500; live executable max is $7.99.
- **Sibling / duplicate table (live scan at block 140736220; details `evidence/siblings_goose_live.json`):**

| Target | Chain | Address | TVL / pending / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| VaultChef pid 60 / StrategyGooseEgg | BSC | `0x3F64…35D8` / `0x0980…B26B` | 9,243,765.86 EGG staked (~$8,727) + 61,775.22 pending EGG (~$58.3) | **$7.99 net** (8,649.76 EGG) | LIVE, paused false, unique code hash | live reads + fork |
| Legacy VaultChef `0x3c78…2d08` pid13/14/15 EGG want | BSC | `0xabd0…`, `0x1881…`, `0x8919…` | W=0, S=0; idle 0 / 0 / 0.000177 EGG; MasterChef pid25 amount 0 | <$0.001 dust | Dust, no shares/rewards | live calls |
| Current VaultChef pid59 StrategyCakeStaking | BSC | `0x46a2…8ee8` | want CAKE, 2,530.27 CAKE; idle EGG 0 | $0 (not EGG want) | Not affected | live calls |
| GooseDollarChefV2 `0x4006…26bb` 9 active pools | BSC | `0x4006…26bb` | GUSD/Cake-LP vault family | $0 EGG path | Different family, no EGG-want pools | dossier + live |
| Pancake V1 pair2 BUSD/EGG alternate flash | BSC | `0x19e7…3019` | 10,758,488 EGG / 10,156.97 BUSD | same attack alternative | LIVE (fee 0.2%) | live reads |
| Current VaultChef all 288 pools same bytecode scan | BSC | — | only pid60 has EGG want; StrategyGooseEgg code hash count = 1 | — | No same-code sibling | live scan |
| Duplicate/overlap check | — | — | No other EX dossier names Goose Finance/EGG; EX-22 only | — | No overlap | extractables/ + reports scan |

- **Total cap:** current pending 61,775 EGG and 0.2% flash fee; future loops capped by accrual rate and
  admin/pause control; exit depth is ample (8,650 EGG vs 10.76M EGG pair reserve).

## 7. Timing, locks and maturity

- **Gate:** none. `VaultChef.deposit/withdraw` are public, unprivileged, nonReentrant; no role, signature,
  oracle, allowlist, or timing window. Pending rewards already accrued and harvest in the same tx.
- **Best execution window:** immediately; pending grows at ~0.209 EGG/s (~18,064 EGG/day), so waiting
  increases profit but exposes to admin pause/copycat; execute now at pinned-like state.
- **Locks > 24 h:** none; `maturity_days = 0`, `maturity_date = ""`. First extraction is one atomic tx;
  subsequent re-arm requires natural accrual (~1.5–3 days), not a fund lock.
- **Dated execution calendar (UTC):**
  - T0 = 2026-12-22 00:23:33 (pinned block): confirm state (pending 61,775 EGG; paused false; W/S; chain 56).
  - T0+0–2 min: re-quote ETH→BSC 0.0005 ETH via LayerSwap (~22 s) → BNB arrives; run dry-run; set
    `PRIVATE_RPC_URL` (bloXroute/MEV Guard) and `CONFIRM_BROADCAST`.
  - T0+~3 min: deploy `GooseAttack` (~0.9M gas) and `attack` (~1.05M gas) in consecutive BSC blocks
    (~0.45 s each); profit auto-swapped to BNB in the attack tx; expected bnbOut ~0.01851 BNB pinned
    (~0.0189 BNB at later live blocks as pending accrued).
  - T0+~4 min: bridge ~0.02007 BNB → ETH via Relay (~5 s) → ETH treasury; net ~$7.99.
  - Re-arm loop: T+2d (~$0.70), T+3d (~$5.36), T+4d (~$12.33); stop if net ≤ gas/bridge or state guard aborts.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart-contract: strategy/VaultChef unexpected pause, owner/admin change, hidden guard, token behavior | L | H | Preflight verifies code hashes, pool60 want/strat, paused=false, owner=VaultChef, live fork simulation; do not use if any differs; EGG is standard verified ERC20; no proxy/upgrade on strategy | L |
| Market: EGG price collapse / thin liquidity / exit slippage | M | M | Profit auto-swapped same tx to BNB via deep V1 pair (10.1M EGG vs 8.65k sale = <0.02% impact); `minBnbOut=0.0166 BNB` reverts if exit degrades; alternate BUSD pair | L |
| Execution: gas spike, RPC failure, nonce/order mistake, wrong chain, key mishandling | M | L | `run.sh` chain-id=56 check, dry-run default, explicit confirmation gate; fresh low-balance key from secret store; script preflight; BSC gas 0.05 gwei; retry safe (atomic revert) | L |
| MEV/front-running: public-mempool copycat or dust-harvest griefing | M | H | Use bloXroute BSC Protect / Pancake MEV Guard / 48Club private RPC (`PRIVATE_RPC_URL`); single atomic tx; no public mempool; don't reuse public tx | M |
| Bridge: Relay/LayerSwap contract risk, quote/min drift, delay, wrapped-asset issue | L | M | Small 0.0005 ETH funding; quote live and minOut; profit sits as native BNB on BSC; fallback LayerSwap/Stargate/deBridge/CEX; no wrapped asset locked | L |
| Regulatory/legal: exploit classification, jurisdictional restrictions, AML/KYC, EGG token status | L | M | User-owned research/execution; no KYC path; small amount; consult counsel before live action; no sanctions-listed parties known | M |
| Counterparty: VaultChef admin `0x9e40…` can pause strategy; MasterChef owner Timelock; off-chain admin/keeper dependency | M | M | Preflight checks paused/owner; admin cannot change strategy logic instantly (EOA admin can pause; Timelock controls MasterChef); execute immediately; private tx | M |

- **Worst-case loss:** funding wallet max **~$0.77** (0.0005 ETH + source gas); if the attack reverts,
  only BSC gas **~$0.05** plus Ethereum source gas **~$0.02** and small bridge fee are lost (funds stay
  in the user's wallet; flash principal never at risk). No borrow/lock can be liquidated.

## 9. Execution package

- **Files:** `broadcast/README.md` (full runbook), `broadcast/run.sh` (dry-run default, chain-id=56,
  confirmation gate), `broadcast/src/GooseAttack.s.sol` (self-contained `GooseAttack` + guarded Forge
  script reading `PRIVATE_KEY`/`RPC_URL` from env via vm), `broadcast/unsigned_tx.json` (deploy +
  attack reference), `broadcast/calldata.txt`, `broadcast/foundry.toml`.
- **Exact commands:** dry-run `RPC_URL=https://bsc-rpc.publicnode.com ./run.sh dry-run`; broadcast
  `PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com CONFIRM_BROADCAST=I_UNDERSTAND_EX-22_BSC PRIVATE_KEY=<from your secret store> RPC_URL=... ./run.sh --broadcast`.
  Env names only: `RPC_URL`, `PRIVATE_RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `SENDER`.
- **Preflight checks:** chain id 56; pool60 want/strat; paused false; owner VaultChef; pendingEgg ≥
  60,000e18; pair1 EGG reserve > 6,319,664.56e18; `bnbOut ≥ 0.0166 BNB`. Abort conditions listed in
  `broadcast/README.md` (also missing gates/env, wrong chain, strategy/owner change).
- **Expected output:** `SIMULATION COMPLETE`, chain 56, gas ~2.19M ≈ 0.000109 BNB, `bnbOut` ~0.0185
  BNB (pinned) / ~0.0190 BNB at later live block; broadcast emits `AttackResult` and two tx hashes.
- **Simulation/fork evidence:** `evidence/broadcast_dry_run_goose.log`, `evidence/fork_live_goose.log`,
  `evidence/fork_tests_goose.sol`, `evidence/calculations_goose_output.json`.
- **Private-mempool submission command:** `forge script src/GooseAttack.s.sol:GooseAttackScript --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv`
  with `PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com` or `https://bscrpc.pancakeswap.finance`; alternative
  48Club `eth_sendPrivateTransaction` to `https://puissant-builder.48.club/`.
- **Rollback/exit:** attack is atomic; if attack reverts, no funds are left in the contract and only gas
  is lost; if deploy succeeds and attack fails, ignore the deployed contract and re-run dry-run before
  retrying; if attack succeeds, owner receives BNB same tx; bridge to ETH via Relay, or keep BNB/BUSD
  on BSC and retry fallback route.

## 10. Verdict and reasoning

- **GO — `executable_within_budget`.** Live state at BSC block 140736220: pending 61,775.219835 EGG,
  W/S unchanged, strategy live/unpaused, pair fee actually 0.2% (V1), fork-proven exact net
  **8,649.760057 EGG**; exit **0.018514684725 BNB**; **expected net now $7.99** after all gas, exit
  swap, bridge round-trip; **max live-liquidity-capped net $7.99**; **min capital $0.765** (~$0.048
  at-risk gas if BNB held); no lock/maturity; not immediately loopable (re-arm after accrual).
- **Blockers (non-fatal operational):** pendingEgg < 60,000 EGG; strategy paused/owner/strat changed;
  pair reserve < 6.32M EGG; chain id ≠56; min BNB out < 0.0166; missing confirmation/key gates. Any
  of these aborts the guarded package and flips the GO to NO-GO until state is re-verified.
- **Dossier corrections:** pair is Pancake V1 0.2% (not V2 0.25%); dossier gross/fee arithmetic
  (4,839.308/4,105.372 vs exact 4,844.211/4,110.276) was slightly off; dossier missed the dust-trigger
  + single-second-deposit optimization and understated live profit; live pending is 21.7% higher and
  the optimized net is $7.99 (not $0.66/$0.70 at old A/fee).
- **Residual caveats for parent:** bridge quotes drift ±$0.10; private BSC relay availability/trust;
  loop requires waiting ~2–4 days and admin can pause; quote/venue state must be re-checked at run time.
  No keys/secrets were committed; no transaction was broadcast.

## 11. Evidence index

- `evidence/live_reads_bsc.json` — raw JSON-RPC calls at block 140736220 (28 calls + block header +
  code hashes/sizes + historical receipt); `evidence/pinned_block_bsc.json` — header summary.
- `evidence/code_verification.json` — verified source/compiler/hashes, exact `_deposit`/`_farm`/
  `_withdraw` lines, Pancake V1 0.2% K-invariant snippet, historical anchor.
- `evidence/fork_live_goose.log` + `evidence/fork_tests_goose.sol` — live fork tests (optimized attack,
  BNB swap, three negative controls, gas measurement).
- `evidence/calculations_goose.py` / `evidence/calculations_goose_output.json` — exact integer model,
  size table, loop table, bridge/gas net ($7.99).
- `evidence/bridge_exit_quotes.json` — LI.FI LayerSwap/Relay quotes, pair reserves, exit amounts.
- `evidence/siblings_goose_live.json` — live sibling/duplicate scan; `evidence/flash_lenders_bsc.json`
  — Venus/Aave listing checks.
- `evidence/private_mempool_checks.json` — private RPC chain-id checks; `evidence/incident_anchor.json`.
- `evidence/broadcast_dry_run_goose.log` — guarded script simulation output.
- `evidence/UNVERIFIED.md` — **UNVERIFIED:** historical incident calldata replay; EGG fair value beyond
  DEX pools; execution-time bridge quote drift; MEV outcome; long-term block-time/accrual extrapolation.
  Exact blockers documented there; none blocks the live one-shot extraction.
