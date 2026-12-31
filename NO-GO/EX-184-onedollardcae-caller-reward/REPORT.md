# EX-184 — OneDollarDCAE caller reward / `burnForFee` burnTime=0 — Arbitrum One (42161)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:53:30Z (pin block 536380990)
**Dossier:** `extractables/conditional/EX-184-onedollardcae-caller-reward.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
- The caller-reward bug is real in immutable deployed `OneDollarDCAE` `0xA87619dEFaa9b63F5D78eA69a4fBAdEa7341347e`
  (live fresh pin block 536380990, codehash `0x4d04897c...`): `executeInvestment(1)` pays `msg.sender`
  90% of a reward carved from user principal (up to 9% of swapped WETH with 27 high-ratio fillers), and
  `burnForFee` treats a never-deposited caller's `burnTime=0` as >30d holding (112% multiplier).
- **But there is no live funded batch:** `totalUsers=2`, both batch-1 users have `balance=0`, contract
  USDC=0, and `executeInvestment(1)` reverts `No funds to invest`. The trigger is a third-party
  `depositUSDC` into batch 1; it cannot be manufactured permissionlessly. Self-funding 1027 USDC
  (27 fillers + 1000 self) returns only `1,021.360117 USDC` after exit swap — a loss of **$5.64 + gas +
  flashloan fee**, even after maximum DCAE burn recovery.
- **Expected net now: $0.00. Max live extractable now: $0.00. Min capital (conditional pre-position):
  $27.25** (27 USDC fillers + ~$0.25 gas/L1; fits $500). **NO-GO blocker:** victim deposit required;
  no permissionless trigger. Conditional 1000-USDC-victim scenario (not live) would yield ~$80.99 net.

## 1. Dossier re-derivation against live state
- **Chain / pin:** Arbitrum One chainId **42161**, pinned block **536380990**, hash
  `0x4cf6952c04122766ff7f4e7dbc6d4177c9a906bf6383a16b84d148d83814fc5c`, timestamp `1798142010`
  (2026-12-24T19:53:30Z), baseFee `20,254,000` wei. Dossier pin was 536128538 (252,452 blocks earlier).
- **Deployed code unchanged:** main `0xA876...` 15,320 B, keccak
  `0x4d04897c9db31714c4dd372e1cb3caa18ba9e4a379777dab4107ccc422cca35f`; Oracle
  `0xf0A358c3Eb979F7EFBb2Fd5F69899eaDaeC97d80` 2,339 B `0xc7420e0d...`; DCAE
  `0x0c083720131a22F576815EE6a691C7Ed94E86Ab3` 4,289 B `0x2e9baa88...`; router
  `0xE592427A0AEce92De3Edee1F18E0157C05861564`; verified source matches the dossier's
  OneDollarDCAE/Oracle logic (`executeInvestment`, `_processInvestmentBatch`, `burnForFee`,
  `_calculateBurnReward`). No proxy/upgrade/admin role in main; DCAE owner is main (`mint` only main).
- **Live state at fresh pin:** `totalUsers=2`; `getUsersInfo(1)` returns two users:
  `(balance=0, wETH=0, investAmount=1,000,000, rewardRatio=100, burnTime=1742100386)` and
  `(balance=0, wETH=1,064,582,448,554,677, investAmount=3,000,000, rewardRatio=100,
  burnTime=1742839208)`; userInfo(main).balance=0, `userInfo(main).wETH=22,607,220,400,310`; contract
  USDC balance **0**; contract WETH balance **1,087,189,668,954,988**; DCAE totalSupply
  **40,447,869,872,863,418**; Oracle `getTwap(1800)=1,537,842,506`; DCAE/WETH and DCAE/USDC Uniswap V3
  pools at all fee tiers (100/500/3000/10000) are zero address (no market; DCAE value is $0).
- **Live revert proof:** fork call `executeInvestment(1)` from fresh caller at pin reverts
  `No funds to invest` (evidence `fork_test_all.log`, `test_live_state_and_revert`).
- **Reconciliation dossier vs live:**

| Item | Dossier | Live at 536380990 | Difference |
|---|---|---|---|
| Main/oracle/DCAE codehash | `0x4d04...` / `0xc742...` / `0x2e9b...` | identical | unchanged |
| totalUsers / batch1 users | 2 / 2 | 2 / 2 | unchanged |
| Batch-1 balances | both 0 | both 0 | no funded batch |
| Contract USDC / WETH / main wETH | 0 / 1,087,189,668,954,988 / 22,607,220,400,310 | identical | unchanged |
| DCAE totalSupply | 40,447,869,872,863,418 | identical | unchanged |
| Oracle TWAP | 1,522,084,807 (pin 536128538) | 1,537,842,506 (pin 536380990) | +1.035% (ETH price moved) |
| `batches(1)` nextInvestmentTime | 1,746,370,813 (dossier) | **1,779,525,113** (`0x6a1165f9`) | later historical execution updated it; both far before pin timestamp 1,798,142,010 → eligible |
| Dossier conditional profit | +$80.63 on 1000 USDC victim (TWAP $1522) | **+$80.99 net** after exit/gas (caller WETH 0.054172955 WETH → 83.039289 USDC + fillers + burn 0.000523 WETH, gas ~$0.28) | TWAP/price changed; still conditional only |
| Gas note | ~0.5-1.0M gas (~$0.03) for execute | full 27-filler + execute + withdraws PoC 15.73M gas (~$0.32 at 20.254 gwei); self-funded 18.48M gas (~$0.37) | dossier understated setup gas; negligible vs conditional $81 |
| DCAE burn | adds ~0.0005 ETH | `burnForFee` pays 523,115,635,045,323 wei = 0.000523116 WETH immediately (burnTime=0 → 112% multiplier) | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Arbitrum One (primary, fast):** Across SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arbitrum SpokePool
  `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`; live quote native ETH 0.005 ETH: fee
  `4,963,339,655,650` wei (0.000004963 ETH), output `4,995,036,660,344,350` wei, fill ~2s, min
  `324,447,789,861,655` wei (0.0003244 ETH). For 0.03 ETH: fee 0.000007427 ETH, output 0.029992573 ETH.
- **ETH → Arbitrum (fallback):** canonical Arbitrum One Delayed Inbox on Ethereum
  `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` `depositEth()` ~10 min (L1 gas only ~$0.02-0.04 at
  0.1635 gwei); failure mode sequencer delay; retryable ticket/7-day manual path.
- **Arbitrum → ETH (primary):** Across Arbitrum SpokePool
  `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` → Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; live quote 0.005 ETH: fee
  `23,687,105,501,043` wei (0.000023687 ETH, 0.474%), output `4,976,312,894,498,957` wei, fill ~6s,
  min `324,447,789,861,655` wei. Fallback canonical 7-day challenge via Arbitrum One Outbox
  `0x0B9857ae2D4A3DBe74ffe1d7DF045bb7F96E4840` + L1 claim gas; Relay/LiFi/CEX alternatives.
- **Gas token:** ETH is native on Arbitrum One; bridge ETH itself (no gas swap). USDC for any capital
  is live on Arbitrum (USDC `0xaf88...`; Uni V3 0.05% pool 3,111,740.76 USDC; WETH/USDC exit pool
  `0xC6962004f452bE9203591991D15f6b388e09E8D0`). For the conditional exploitation path, profit WETH
  sells to USDC via that pool (fork quote 0.054172955 WETH → 83.039289 USDC; 32.28 bps all-in).
- **Net repatriated value:** live path has **$0** profit now (no victim). Conditional victim path:
  $81.27 gross exit minus ~$0.28 Arbitrum gas = ~$80.99; bridge capital/fees are small (≤ $0.05) and
  fit the $500 budget. Bridge failure modes: relayer downtime/quote drift, sequencer halt; keep
  canonical fallback. Fixed L1 deposit gas ~$0.04 is included in minimum capital estimates.

## 3. Private mempool / front-running
- Arbitrum One is an Arbitrum Nitro L2 with a centralized sequencer; there is **no public pending-tx
  mempool and no verified Flashbots Protect/MEV-Blocker private endpoint on chain 42161**. Submit via
  the Arbitrum sequencer/trusted private RPC or an own node; avoid shared public RPCs.
- **Copycat/front-run analysis:** `executeInvestment(1)` is permissionless; the first caller gets
  `callerRewardAmount` and advances `nextInvestmentTime` by 1 day. A searcher observing a pending
  call can copy/replace it and steal the caller reward, while the victim's funds are still swapped.
  Because the transaction itself has no attacker principal (zero-capital caller), private submission
  and same-block ordering are the mitigations; atomically pre-position fillers before a victim
  deposit is visible if possible. If front-run, attacker loses only gas; victim loss is unchanged.
- **Amplification setup ordering:** if a victim deposit is already in batch 1, attacker can deposit
  the 27 fillers/call execute in one private tx flow (flashloan-funded conditional); if the victim
  deposit and attacker fillers are in the same block, ordering determines whether victim/fillers all
  land in batch 1 (capacity 28 remaining slots; all fit) and who is first caller (first call claims
  reward and locks batch for 1 day). No public mempool means no observed pending victim tx to
  sandwich on Arbitrum public RPC; use private RPC/own node.

## 4. Flashloan feasibility
- **1. Atomic flashloan of the required asset:** The caller role needs **0 principal** — only gas —
  so a flashloan is unnecessary for the primary caller path. For the 27-filler amplification, live
  Arbitrum lenders were verified on-chain at pin:
  - Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`, USDC `0xaf88...`, aToken
    `0x724dc807b04555b71ed48a6896b6F41593b8C637` live balance **19,989,475.218631 USDC**
    (`19,989,475,218,631` raw); `FLASHLOAN_PREMIUM_TOTAL=5` (0.05% = 5 bps). Exact fee on 27 USDC =
    **0.0135 USDC** (`13,500` raw; fork `test_aave_flashloan_27_usdc` PASS), repayment 27.0135 USDC;
    fee on 1,027 USDC = **0.5135 USDC**.
  - Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` USDC balance **6,995.514382 USDC**
    (0-fee flash loans possible, but insufficient for 1027-scale self-fund; ample for 27 USDC).
  - Uniswap V3 USDC/WETH 0.05% pool `0xC6962004f452bE9203591991D15f6b388e09E8D0` USDC balance
    **3,111,740.756045 USDC** (flash fee 0.05%); 0.3% pool `0xc473...` 285,977.40443 USDC.
  - Exact conditional path: borrow 27 USDC, split across 27 filler accounts (1 USDC deposit +
    `setRewardRatio(1000)` each), execute `executeInvestment(1)` (caller gets 90% of reward + DCAE),
    withdraw all WETH credits, swap WETH→USDC on Uni V3 0.05%, repay 27.0135 USDC → conditional net
    positive (~$80 gross on a 1000 USDC victim) **only if a third-party funded victim already exists**.
    No victim exists at pin; the flashloan cannot create one.
- **2. Acquisition-only flashloan:** To acquire DCAE/position: DCAE has **no DEX market** (all
  Uniswap V3 fee tiers return zero pool); no position token is purchased. If borrowing 27 USDC to
  fund fillers after a victim deposit, acquisition-only is feasible conditionally (above). If
  borrowing 1,027 USDC to self-fund the whole batch, exit returns only **1,021.360117 USDC** (max
  recovery after selling full 0.666334 WETH; `test_exit_quotes_weth_to_usdc`), short of 1,027 +
  0.5135 fee by **~$6.15** before gas → impossible to repay.
- **3. LP/receipt/PT token flashloan:** Not applicable. OneDollarDCAE has no LP/receipt/PT token;
  DCAE is a plain ERC20 with total supply 0.0404 DCAE, no lending market or DEX pool; contract holds
  no DCAE balance (mint only to caller/investors). Cannot flash-borrow DCAE.
- **4. Flashloan + collateralized loop:** No lending/borrow venue accepts DCAE or the contract's
  internal WETH credits as collateral (no market/mark); no collateralized loop exists. Self-funded
  loop with 1027 USDC loses $5.64 on WETH exit + gas, plus 0.5135 USDC Aave fee if leveraged →
  impossible.
- **5. Cross-chain / non-atomic subset:** The only real external value is a future third-party
  depositor; no flashloan spans blocks/days. Non-atomic substitute: pre-position 27 fillers with 27
  USDC on Arbitrum (all recoverable via `withdrawUSDC` before execution, minus gas) and wait for a
  victim deposit; or directly watch for a victim deposit and react atomically with a 27 USDC Aave
  flashloan. Best non-atomic funding: bridge ~$27.5 USDC/ETH to Arbitrum via Across/canonical; but
  still requires the victim event.
- **Final determination:** **unnecessary** for the live caller path (zero principal; only gas) and
  **impossible** to profit self-funded (exact repayment shortfall $6.15 + gas); conditional 27-USDC
  Aave flashloan is feasible only after a third-party victim deposit. `verdict.json`:
  `flashloan_feasible=false` (no live trigger/profitable path), provider string documents verified
  Aave/Balancer/Uni liquidity and conditional fee; `flashloan_fee_usd=0.0135` (tested 27 USDC Aave).

## 5. Minimum capital and loopability
- **All-in minimum capital:** Live path: impossible (no funded batch); caller path requires 0
  principal, only gas (~0.3M-1M gas ≈ $0.01-0.02 at 20.254 gwei on Arbitrum plus L1 data fee).
  Conditional pre-position attack: **27 USDC** filler deposits (recoverable via `withdrawUSDC` if no
  execution; if executed, fillers recover ~24.5 USDC of WETH value) + gas for 27 deposits/ratio sets
  + execute/withdraw ~6.5-9M gas ≈ 0.00013-0.00018 ETH ≈ **$0.25** + L1 data fee ~$0.02 →
  **~$27.25 total**, well under $500. Conditional atomic flashloan reduces upfront to gas + 0.0135
  USDC fee (~$0.25) but still needs victim. Self-funded full amplification needs 1,027 USDC → $1,027
  > $500 and loses $5.64+gas.
- **Loopability:** false / 0 loops live. `executeInvestment(batch)` sets
  `batch.nextInvestmentTime = block.timestamp + 1 days`; one execution per batch per day, and each
  valid investor's `balance` is reduced by their investAmount, so no repeat profit from same funds;
  self-funding loses every cycle (swap fee + contract cut). No victim means no first loop.
- **Binding constraint:** victim deposit (external trigger), not capital; conditional capital $27.25
  is under budget. Dossier's 27-filler slot amplification requires exact batch positioning (2
  historical users + 27 fillers + victim = 30); without victim, executing own fillers returns
  ~99.1% WETH of own principal minus 0.3% swap + contract cut, net loss.

## 6. Maximum profit and siblings
- **Optimized live max:** **$0.00** at current state (no funded batch; `executeInvestment(1)` reverts).
  The conditional 1000 USDC victim scenario at pin: wETH received `0.666334015909071280` for 1027
  USDC; caller WETH credit `0.054172955493407494` (→ 83.039289 USDC via Uni V3 0.05%), caller DCAE
  burn adds `0.000523115635045323` WETH, 27 fillers get `0.015935569391180817` WETH (group total
  0.070631640519633634 WETH → ~108.268 USDC), minus 27 USDC fillers and ~$0.28 gas = **~$80.99
  conditional net**. If 28 max-1000-USDC victims filled batch 1 with default ratio 100 and no
  fillers, caller reward would be ~0.9% of swapped WETH (~$200+ gross estimate), but this is entirely
  demand-dependent future user activity, not live value; max live stays $0.
- **Live-liquidity cap / exit:** WETH exit via Arbitrum Uniswap V3 USDC/WETH 0.05% pool
  `0xC6962004f452bE9203591991D15f6b388e09E8D0` live 3.11M USDC; fork swap 0.054172955 WETH →
  83.039289 USDC (vs TWAP $83.31; ~32 bps fee). DCAE has zero Uniswap V3 pools → realizable DCAE
  value $0 (only burn-for-WETH accounting value via `burnForFee`, capped by contractUser.wETH).
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| OneDollarDCAE (primary) | Arbitrum 42161 | `0xA87619dEFaa9b63F5D78eA69a4fBAdEa7341347e` | 0.001087 WETH; 0 USDC; 0.0404 DCAE; no funded users | **$0 live** (conditional ~$81 on 1000 USDC victim) | live immutable bug; victim-gated | raw_rpc; fork_test_all.log |
| DCAE token market | Arbitrum 42161 | `0x0c083720131a22F576815EE6a691C7Ed94E86Ab3` | all Uni V3 DCAE/WETH & DCAE/USDC fee-tier pools = 0 | $0 (no exit) | no market | raw_rpc |
| Deployer/factories other chains | — | deployer `0x73f584...`, nonce 3 (dossier lineage) | only Oracle, main, DCAE; no factory | $0 | no siblings found in repo/EX dossiers | dossier lineage; address search |
- **Duplicate/overlap check:** `OneDollarDCAE`/`0xa87619...` appears only in EX-184 among all
  `extractables/` and prior `EX-01…EX-83` reports. No other EX covers this contract. Deployer lineage
  from dossier indicates single-chain deployments only (no orphan siblings on other chains verified
  on-chain; label UNVERIFIED for full chain-wide scan outside repo/Arbitrum RPC).

## 7. Timing, locks and maturity
- **Gate:** third-party `depositUSDC(amount)` into batch 1 (`totalUsers` 2 → next user becomes slot
  3; batch capacity 30; recent `nextInvestmentTime=1,779,525,113` << pin timestamp 1,798,142,010,
  so batch is immediately eligible once any valid investor with `balance >= investAmount` exists).
  No oracle/keeper/epoch gate; the gate is a victim deposit and **cannot be manufactured
  permissionlessly**. The 2 historical users remain permanently in `batches[1].users` with zero
  balance and are skipped by `_processInvestmentBatch`.
- **Execution window:** any time after a funded batch exists; caller should execute in the same
  block/next block as victim deposit (private ordering) before the victim can withdraw USDC or
  another actor calls. `nextInvestmentTime` only updates on execute; after execution a 1-day cooldown
  applies to batch 1 for any future deposits (but no attacker capital remains in batch 1 unless
  new users deposit).
- **Locks >24h:** none for attacker; victim deposit is invested immediately (balance debited, WETH
  credited; users can `withdrawWETH` anytime). Conditional attacker filler principal lock: deposit
  stays withdrawable via `withdrawUSDC` until execution; no lock >24h. maturity_days=0.
- **Dated calendar:** T0 pre-position 27 fillers (27 USDC; recoverable if no victim) → wait for
  victim deposit TxV (unknown ETA; cannot force) → same block/bundle call `executeInvestment(1)`
  (caller gets WETH+DCAE) → `withdrawWETH`, optional `approve`+`burnForFee`, swap WETH→USDC on Uni V3
  0.05% (~seconds) → repatriate USDC/ETH via Across (~2-6s) or canonical fallback.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert/no funded batch) | H (currently) | H | Fork proof live `executeInvestment(1)` reverts `No funds to invest`; script preflight aborts if validInvestors=0 | Bug real if victim appears; code immutable |
| Market (WETH/ETH price, exit slippage) | M | L | Live TWAP $1537.84, Uni V3 0.05% pool 3.11M USDC, fork exit 83.04 USDC; conditional profit large vs ~32 bps | ETH price move changes USD profit; still large conditional |
| Execution (gas spike, ordering, setup) | M | M | Arbitrum gas 0.020254 gwei; ~15.7M gas PoC ≈ $0.32; private RPC; atomic caller path | If fillers misorder slots, reward amplification smaller; if tx lands late, cooldown |
| MEV/front-running/copycat | H | H | No public Arbitrum mempool; private RPC/own node; same-block ordering; first caller wins | Another searcher can copy call or beat fillers; attacker loses gas only if no principal |
| Bridge (Across/canonical) | L | M | Across ETH 0.005 quote fee 0.000004963 ETH ~2s; fallback Delayed Inbox ~10 min; return Across ~6s | Relayer/quote drift; 7-day canonical fallback |
| Regulatory/legal (DCA/trading product) | L | M | Permissionless on-chain execution/read-only package; no KYC/allowlist path in contract | Jurisdiction compliance / securities characterization of DCAE token (unverified) |
| Counterparty/admin | L | L | Main has no owner/upgrade; DCAE owner only main; deployer has no role | Contract immutable; DCAE mint only main |
| Token behavior (DCAE no liquidity / burn cap) | H | M | DCAE DEX pools all zero; burn capped by `userInfo[main].wETH` (only own credit) and supply share; rely on WETH caller credit not DCAE | DCAE realizable value $0; do not count DCAE as profit |
| Victim availability / conditional trigger | H | H | Cannot manufacture; requires third-party depositor; monitored pre-position is only way | Victim may never deposit; NO-GO now |

- **Worst-case loss:** live action impossible; if self-funding a 1000+27 batch, loss is
  **$5.64 swap/exit loss + ~$0.37 gas + $0.5135 Aave fee ≈ $6.52** (and up to ~$1,027 locked/illiquid
  if swap/revert handling fails). Conditional pre-position: 27 USDC recoverable via `withdrawUSDC`
  if no execution; at risk only gas ~$0.25. Caller-only path worst case gas ~$0.02.

## 9. Execution package
- Files: `broadcast/README.md`; `broadcast/foundry.toml`; `broadcast/script/Ex184Execute.s.sol`;
  `broadcast/submit.sh`; `broadcast/run.sh`; `broadcast/unsigned_txs.json`.
- Commands (env names only):
```bash
cd execution-campaign/reports/EX-184-onedollardcae-caller-reward/broadcast
export RPC_URL="https://arbitrum-one.public.blastapi.io"   # use private/trusted RPC to broadcast
bash submit.sh                                              # DRY RUN preflight (NO-GO no victim)
export PRIVATE_KEY="<your key from env>"                    # never commit/echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184 bash submit.sh     # requires live funded batch 1
```
- Preflight/abort conditions: chain id 42161; main/oracle/DCAE codehash match; `getUsersInfo(1)`
  has validInvestor (`balance >= investAmount` and `investAmount>0`); if none, dry-run emits Plan
  with `note="NO-GO: no funded investor in batch 1; victim deposit required"` and broadcast reverts
  `No funded investor in batch 1 (victim required)`; public-RPC guard; `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX184`.
- Dry-run evidence: `evidence/broadcast_dryrun.log` (Plan totalUsers=2, batchUsers=2,
  validInvestors=0, contractUsdc=0; no tx). Fork simulation: `evidence/fork_test_OneDollarFresh.t.sol`
  + `fork_test_all.log` (5 PASS: live revert, dossier 1000 USDC victim scenario, self-funded loss and
  DCAE burn, Aave 27 USDC flashloan fee=13,500 raw, exit quotes WETH→USDC).
- Private-mempool submission: Arbitrum Nitro sequencer/trusted private RPC; no public pending
  mempool; no verified Flashbots Protect/MEV-Blocker on 42161.
- Rollback/exit plan: if `executeInvestment` reverts (no valid investor), no state changes; filler
  deposits can be withdrawn via `withdrawUSDC` if no execution. If execute succeeds but withdrawWETH
  or burnForFee fails, credits stay in `userInfo[sender]` and can be withdrawn/burned later; revoke
  DCAE approval to main after use; swap WETH→USDC on Uni V3 0.05% pool.

## 10. Verdict and reasoning
- **NO-GO (`no_go`)**, confidence HIGH. Decisive verified blockers: no live funded investor in batch
  1 at pin 536380990 (`totalUsers=2`, both balances 0, contract USDC 0; `executeInvestment(1)`
  reverts `No funds to invest`); the bug requires a third-party depositor and the trigger cannot be
  manufactured permissionlessly; self-funded 1027 USDC round-trip returns 1,021.360117 USDC, a
  **-$5.64** loss plus $0.37 gas plus $0.51 Aave fee if leveraged; DCAE has no DEX exit (value $0).
- What would change the verdict: a real third-party deposit of ≥1 USDC into batch 1 (preferably
  1000 USDC with attacker pre-positioned 27 high-ratio fillers) making a funded batch valid at
  execution time; then this becomes a conditional/triggerable execution worth up to ~$81 per 1000
  USDC victim, though still victim-dependent. Nothing live provides that trigger.
- Residual caveats for parent: dossier code/state/profit mostly match after TWAP update; dossier's
  `batches(1).nextInvestmentTime` 1,746,370,813 differs from live 1,779,525,113 (historical
  execution after dossier pin) but both elapsed; dossier gas estimate omitted 27-filler setup;
  full chain-wide deployer scan not re-performed (lineage dossier says single chain, only 4 txs).

## 11. Evidence index
- `evidence/raw_rpc_arbitrum_pin536380990.json` — raw block header, eth_getCode/hashes, eth_call
  results (totalUsers, users, balances, TWAP, batches, Aave reserves/liquidity, Balancer/Uni pools,
  DCAE factory pools) at pin 536380990.
- `evidence/fork_test_OneDollarFresh.t.sol` — fork tests at block 536380990 (all 5 passing).
- `evidence/fork_test_all.log` — PASS output/gas/exact numbers: live revert, victim scenario,
  self-funded loss/burn, Aave flashloan 27 USDC fee 13,500 raw, WETH→USDC exit quotes.
- `evidence/calculations.json` — exact conditional/self-funded arithmetic, provider liquidity,
  reconciliation.
- `evidence/prices_bridge.json` — Across ETH Arbitrum quotes, ETH prices, timestamps.
- `evidence/broadcast_dryrun.log` — guarded submit.sh dry-run output (no broadcast).
- `broadcast/*` — guarded package/README/unsigned tx templates.
- **UNVERIFIED:** full chain-wide deployer/nonce history outside dossier lineage and Arbitrum
  deployment (no factory/searcher beyond dossier data; no other-chain OneDollarDCAE found in
  workspace/addresses); legal/securities status of DCAE token; future victim behavior/probability.
