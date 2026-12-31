# EX-03 — Axis StakedUSDx — Ethereum mainnet

**Verdict:** **NO-GO** · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** `2026-12-22T00:31:47Z` / Ethereum block **26682367**
**Dossier:** `extractables/conditional/EX-03-axis-stale-share-cancel.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
The stale-share cancellation bug in `StakedUSDx.cancelRedeemRequest` is **real and still live** at block 26,682,367: a third-party deposit during an attacker's pending redeem request is diluted when the attacker cancels because `cancelRedeemRequest` restores the stale `assetsReserved` and shares without checkpointing vesting rewards (`+9.468765672 USDx` for a 3M/12M scenario in local fork testing).
But the dossier's conditional path is **not executable now** and does not clear the $5 floor: it requires a **third-party deposit** while the request is pending (the vault's `deposit` pulls USDx from `msg.sender`; no permissionless trigger exists), and only **6,044,289.27 USDx** is outside the vault at pin. Under that live circulating-supply cap the optimal conditional size is attacker 4.0M / victim 2.044M → **+3.396076 USDx gross ≈ $3.30 net** after ~$0.085 gas; with a $500 budget the gain is ~$0.0000003 (net −$0.085 after gas). Unvested rewards are down to 6,104.945 USDx and end at **2026-12-22T13:50:11Z**.

## 1. Dossier re-derivation against live state
- **Protocol:** Axis V2 Ethereum — `StakedUSDx` (sUSDx) ERC-7540-style async vault, asset `USDx`.
- **Addresses (Ethereum, chain id 1):**
  - `USDx` proxy `0xa1fA7777974312f7d801A8880714a218F76233f8` → impl `0x7c4Ba7477F180b0370338F722C3717B3fbFDA1C6`; runtime codehash `0x1009e212…65c4fa` (7,945 B; unchanged).
  - `StakedUSDx` proxy `0xEB892628D1E58BC475A6dCB7F5dBC4F591632AA4` → impl `0x1D8191c20c06c5628f1a977bc6D6aFe7dD541cf2`; runtime codehash `0x16a19f7582c45b67e1f16271cff626ba183e4c14c8f21ccb8698d649e00766b3` (23,897 B; unchanged from dossier/pin).
  - `USDxMarket` proxy `0x5aE365Ac83638418c4c30555d32F9A91ccAEf58C`; `MarketConfig` `0xce2cF8B00FCb5946F495ebD15ff9F0001E024D46`; ProxyAdmins owned by Timelock `0xd6BB04711E41aa41b9130Ad41eE6884755914c0b`; roles Safe `0xdeB538917b1C1AE6B81550a6C42A66d818cc6d6D` (3/5).
- **Pinned block:** dossier used block 26675420 (2026-12-21T01:17:47Z); live re-derivation used block **26682367** (2026-12-22T00:31:47Z, hash `0x1eb27ed5865e4349e779ba3cd83bb15c10fd36345cc7077339e22df02508473f`, timestamp 1797899507). Dossier's pinned state was reproduced against the same deployed bytecode; code hashes unchanged.
- **Bug path in deployed code:** `StakedUSDx.requestRedeem(shares,controller,owner)` calls `_checkpointRewards()`, burns shares at the current rate, subtracts `assets` from `_accountedAssets`, adds `assets` to `_pendingRedeemAssets`, records `RedemptionState.assetsReserved` and `shares`. While status is `PENDING`, rewards continue vesting (`_currentAccountedAssets() = _accountedAssets + _vestedRewards()`), so a new deposit mints fewer shares at the temporarily elevated rate. `cancelRedeemRequest(requestId,controller)` (impl lines ~474–510) restores `state.assetsReserved` to `_accountedAssets` and calls `_restoreCancelledShares(state.owner, sharesReturned)` **without `_checkpointRewards()` or current-rate conversion**. Restored stale shares are minted on top of the elevated-rate victim shares, dropping the post-cancel rate and diluting the victim in favour of all pre-existing holders (including the attacker). `_restoreCancelledShares` calls `super._update(address(0), account, shares)` directly, so it bypasses normal receive checks. No direct vault reserve drain; total assets/invariant conserved.
- **Live state read at pin 26682367** (`evidence/live_state.json`, `evidence/raw_rpc.json`, `evidence/live_reads.txt`):
  - `getVaultState()`: totalSupply `33481305018939659982118937`; totalAssets=accountedAssets `35617721797702975429620217`; pendingRedeemAssets `2490701421066271195649904`; claimableRedeemAssets `1427540018442203407306355`; redeemLiabilities `3918241439508474602956259`; requiredAssets=assetBalance `39542068182593773766625788`; exchangeRate `1063809244518837902`; cooldown 604800; **solvent true**.
  - `rewardState()`: accountedAssets `35617721797702975429620217`; unvestedRewards `6104945382323734049312` (6,104.945382323734049312 USDx); rewardRate `127441244620986428`/s; periodFinish `1797947411` (**2026-12-22T13:50:11Z**); 47,904 s remaining at pin.
  - `redemptionControls()`: cooldown 604800; maxServiceBatchShares 0; request/claim/service/cancel paused all **false**; serviceAuthority metadata `0x12dDC1D11605A78761c1c8475F0B487e3375CE63`; default policy cooldown 604800, maxRequestShares 0, enabled true; `depositPaused=false`; `USDx.paused=false`; Safe holds DEFAULT_ADMIN/REWARD_MANAGER/REDEMPTION_SERVICER; attacker holds no role.
  - USDx `totalSupply` `45586357449978912574693462`; vault `balanceOf` `39542068182593773766625788`; **outside-vault USDx = `6044289267385138808067674`** (6,044,289.267385138808067674).
  - `REQUEST_ID` = 435 (fork request IDs start 435); vault/fork request tests at pin produce requestId 435.
  - Recent logs: 12 `Deposit` events in the prior 20,000 blocks (2 in the last 10,000) — organic flow exists but is not permissionless/forceable; no attacker-visible guaranteed deposit.
- **What changed since dossier?**

| Item | Dossier (block 26675420) | Live (block 26682367) | Difference |
|---|---:|---:|---:|
| StakedUSDx totalSupply | 34,173,383.072365938353833537 | 33,481,305.018939659982118937 | -692,078.053426278371714600 |
| totalAssets / accountedAssets | 36,343,117.414790249682625858 | 35,617,721.797702975429620217 | -725,395.617087274253005641 |
| assetBalance / requiredAssets | 40,275,827.128095009730926216 | 39,542,068.182593773766625788 | -733,758.945501235964300428 |
| pendingRedeemAssets | 3,317,233.252316998056642885 | 2,490,701.421066271195649904 | -826,531.831250726860992981 |
| claimableRedeemAssets | 598,712.329905338952770241 | 1,427,540.018442203407306355 | +828,827.688536864454536114 |
| exchangeRate | 1.063491938677234782 | 1.063809244518837902 | +0.000317305841603120 |
| unvestedRewards | 16,764.131082423038887232 | 6,104.945382323734049312 | -10,659.185700099304837920 |
| periodFinish | 1797947411 | 1797947411 | unchanged (not extended) |
| USDx totalSupply | 46,596,294.728849023007020026 | 45,586,357.449978912574693462 | -1,009,937.278870110432326564 |
| USDx outside vault | ~6,320,467.60 | 6,044,289.267385138808067674 | -276,178.33 |
| Fork 3M/12M/1d attacker gain | +16.194722 USDx | +9.468765672 USDx | -6.725956 USDx |
| Fork 3M/12M/1d victim loss | -212.383621 USDx | -121.887386165 USDx | +90.496235 USDx |

  The bug is still present and flags are still open, but rewards available to create the distortion have shrunk ~63.6% and the complaint scenario's 12M victim deposit is **not possible from live external USDx** (only 6,044,289 USDx outside the vault). Dossier's economic conclusion (conditional victim-deposit dilution) is correct; its claimed profit magnitude is overstated for current live state, and it did not account for the external-USDx cap or the exit liquidity/servicing gate.

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → target:** Axis V2 is on **Ethereum mainnet (chain id 1)** — the treasury chain itself. No bridge, no wrapped asset, no cross-chain transfer. Gas token ETH is native; token capital is USDx. For the attacker to obtain USDx at scale: Curve USDx/USDT `0xE521BA88837B2726E5343ccA91adA6f19F356C45` holds only 1,240,583.13 USDx / 687,030.37 USDT; sUSDx/USDx `0x1C9A0b9bFF066756c4586CB6711483Cfa9f281eE` holds 430,387.84 sUSDx / 466,963.61 USDx. Buying ≥$350k USDx is already large relative to pool depth (slippage), and buying millions is not possible at a sane price. `USDxMarket` primary mint is operator-signature gated (MINT_OPERATOR), not permissionless.
- **Target → ETH:** same chain, no bridge. Small-size immediate route: swap sUSDx → USDx on Curve sUSDx/USDx (`0x1C9A...`, fee 0.01%, quote 1 sUSDx = 1.063807 USDx), then USDx → USDT on Curve `0xE521...` (fee 0.01%; 1 USDx = 0.999210 USDT; 500 USDx = 499.605058 USDT), then USDT → WETH → ETH on Curve `0x80466c64868E1ab14a1Ddf27A676C3fcBE638Fe5` (fee 0.138%; 500 USDT → 0.3338989 WETH ≈ $495.5 at pin ETH $1,480.62, ~0.9% roundtrip loss). At size, Curve sUSDx/USDx is capped: 1,000,000 sUSDx → 466,350.806 USDx; 3,000,000 sUSDx → 466,805.350 USDx (pool drained vs ~$3.19M nominal). The only size-capable exit is `requestRedeem` → 7-day cooldown (604800s) → `REDEMPTION_SERVICER_ROLE` Safe `serviceRedemptions`/`serviceRedeemRequest` → `claim`/`redeem` for USDx 1:1; then Curve USDx→USDT→WETH→ETH. That is >24h and depends on Safe servicing liveness. Fallback: hold sUSDx / Pendle PT-sUSDx; no instant large exit.
- **Gas-token acquisition:** ETH is native on Ethereum; no bridge or wrapped gas token. Funding cost is just ETH gas (~$0.085 for the full conditional round trip at pin).
- **Net repatriated at live conditional optimum:** gross 3.396076 USDx ≈ $3.3919 (after USDx/USDT 0.999210×0.9993); gas ~$0.0849; exit/claim ~$0.01; **net ≈ $3.30** if exit is serviced after 7 days; immediate Curve exit at 4M size is catastrophic (pool drains, loss >$2M). Under $500 budget gross ≈3e-7 USDx, net ≈−$0.085.

## 3. Private mempool / front-running
- **Ethereum mainnet private route:** Flashbots Protect RPC `REDACTED` (default in `submit.sh`), MEV Blocker `https://rpc.mevblocker.io`, or bloXroute/Merkle/Titan. Exact command:
  `PRIVATE_RPC_URL=REDACTED MODE_ENV=open|claim ... CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh`
  which runs `forge script src/AxisStaleShareAttack.s.sol:AxisStaleShareAttack --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv`. Standard RPC used for preflight/dry-run; never submit to public mempool: an open request is visible, a copycat with USDx can replicate or race the cancel, and a searcher can sandwich a victim deposit if it sees it.
- **Copycat/front-run analysis:** the open request and cancel are separate txs; any searcher seeing a pending request can open their own request or replicate the code. The victim deposit itself is the trigger; if a victim deposit is seen in the public mempool, a searcher can attempt to insert a request before it and cancel after (JIT-style); attacker can only win with private orderflow/priority fee. Profit is tiny and capital huge, so copycat economic incentive is low, but private submission is still required. Atomicity: request/cancel cannot be made atomic with a third-party deposit; cancellation can only race `serviceRedemptions` after the 7-day cooldown + Safe role action.

## 4. Flashloan feasibility
- **Atomic flashloan of USDx:** **impossible** — `requestRedeem` and `cancelRedeemRequest` are separate transactions and a third-party deposit must land between them; a flashloan must be repaid within the same transaction. There is no way to flash-borrow, wait across blocks and cancel.
- **Acquisition-only flashloan:** **impossible** — same non-atomic constraint; also no Aave V3/Balancer/Euler USDx reserve observed/live on Ethereum (USDx is not a listed lending asset; attacker uses own USDx). Even if a lender existed, borrowed USDx cannot be locked across the pending window.
- **LP/receipt/PT token flashloan:** sUSDx is a non-borrowable vault receipt; Pendle PT-sUSDx/YT-sUSDx are separate yield tokens and cannot be used to open a vault `requestRedeem` for the stale-share path. No sUSDx lending/borrow market found.
- **Collateralized loop / non-atomic substitute:** could buy/hold USDx with own capital and open a request for up to 7 days, but leverage/borrow is non-atomic, debt cost and liquidation risk exceed the ≤$3.30 gross conditional gain; no viable collateral loop. **Verdict:** flashloan impossible and unnecessary; attacker must own USDx across the pending window; `flashloan_fee_usd = 0`.

## 5. Minimum capital and loopability
- **All-in minimum:** principal `x` USDx + gas (~$0.085) + Curve acquisition slippage + lock. Under the live circulating cap, the best conditional gain is **3.396076 USDx gross / ~$3.30 net** at `x=4,000,000`, `victim=2,044,289` (table below). Break-even against ~$0.085 gas (using the x≈100k / y=5.944M two-point quadratic scaling from the fork sweep) requires **≈$352,164 USDx** — about **704× the $500 budget**, shortfall ≈$351,664.
- **At the $500 budget:** `x=500 USDx`, even with an impossible 12M victim, fork gain is `303,134,813,861 wei` = **3.031348e-7 USDx** (~$0.00000030); with the real external cap ~1.5e-7 USDx; gas ~$0.085, net **−$0.085**. No positive net possible under $500.
- **Loopability:** not economically loopable. Each loop needs a fresh third-party deposit while pending; unvested reward budget is finite (6,104.945 USDx total, periodFinish in 13h18m at pin); the attacker's share of dilution is small (fraction ≈ x/(A+x)); repeating without new victims yields zero gain (negative control `test_negative_noVictimDeposit` = exact hold value). Binding constraint: **third-party deposit flow × 6,104.945 USDx remaining rewards × live external USDx cap**; stop condition: `periodFinish` reached / unvested=0 or external USDx exhausted; loops = 0 executable now.

## 6. Maximum profit and siblings
Exact fork sweep at block 26682367 (all sizes in USDx, 1-day vesting window = all remaining 6,104.945 USDx; file `evidence/fork_verify.log`):
| Attacker x | Victim y | Attacker gain (USDx) | Victim loss (USDx) | Notes |
|---:|---:|---:|---:|---|
| 500 | 12,000,000 | 3.031348e-7 | 0.021594 | $500 budget; victim impossible (>external cap); net −$0.085 |
| 100,000 | 12,000,000 | 0.012066 | 4.309843 | still >external cap |
| 1,000,000 | 12,000,000 | 1.155194 | 42.300571 | >external cap |
| 3,000,000 | 12,000,000 | 9.468766 | 121.887386 | dossier scale; victim impossible |
| 4,000,000 | 2,044,289 | **3.396076** | 33.636200 | **live circulating-cap optimum** |
| 3,000,000 | 3,044,289 | 2.918422 | 37.567609 | cap-constrained |
| 20,000,000 | 40,000,000 | 515.633048 | 1,433.916770 | theoretical only; mints/moves >live supply/cap, not live-feasible |

- **Live-liquidity-capped max:** **+3.396076 USDx gross ≈ $3.30 net** at attacker 4.0M / victim 2.044M; victim loss only $33.64, most goes to other pre-existing sUSDx holders, not attacker. Total attacker gain is below the $5 floor even before gas. (Theoretical unbounded x=20M/y=40M = $515.63 gross is not live feasible: only 6,044,289 USDx is outside the vault and the attacker cannot acquire 20M USDx at a sane price; exchange/primary mint is operator-gated.)
- **Sibling table:**
  - **Axis V2 Ethereum StakedUSDx** `0xEB8926...` — vault assets $35.62M, unvested $6,104.95 — bug live, conditional max net $3.30 — target.
  - **Axis V2 Ethereum USDx/USDxMarket/MarketConfig** — core token/market, no other unprivileged drain; `USDx`/vault paused flags false; roles Safe; no unprivileged admin path found; unchanged.
  - **Axis V1 Plasma legacy** (chain id 9745; Plasma block 40842427): AxisUSD `0xA1FA77779e6866fa3eF48FC0720657E042158387`, AxisUSDMinting `0xa4B199087d34A03718eF2c80c8103c711a990cD9`, StakedAxisUSDV2 `0x13A099765B34b3aAFedb8698CF7fd418E7730012`, AxisUSDSilo `0xa17Da86D6EfDa0cfa1B2b2209426c7Fce0d8125d`, distributor `0x59d8F09032d859F8731EfA4aC837978D5E8467F1`, rate provider `0x24891F7852021413D4AcB0641994d045eEaDc9bE`, owner EOA `0xc3bBBF00c09C1889102827F8aE83Eb611E1EABA3` — totalSupply 12.412 AxisUSD, StakedAxisUSDV2 totalAssets 10.706 USDx, cooldown 0; source reviewed no unprivileged drain; tiny.
  - **Other chains / duplicate:** Axis deployment only Ethereum + Plasma; no other EX targets Axis/StakedUSDx (`extractables/` grep only EX-03). No same-bug sibling found.

## 7. Timing, locks and maturity
- **Best execution window:** none now because no pending victim deposit exists. If a third-party deposit arrives, attacker must have an open PENDING request before it and cancel after; pending status persists until `serviceRedemptions` (role, ≥cooldown 7d) or cancel.
- **Gate:** `periodFinish = 1797947411` = **2026-12-22T13:50:11Z** (13h18m24s after pin). Reward vesting is the distortion source; after periodFinish unvested=0 and the path yields zero (verified negative control `test_negative_afterRewardsFinished`: gain/loss = 0). New rewards require `REWARD_MANAGER_ROLE` Safe `fundRewards`, not permissionless.
- **Locks >24h:** request cooldown is 604,800 s (7 days). If attacker requests at pin, earliest service is `2026-12-29T00:31:47Z`; cancellation can happen earlier, but exit of the restored sUSDx via vault requires another request + 7-day cooldown and Safe servicing; capital is locked >24h for any size larger than Curve liquidity. Ways to shorten: sell sUSDx on Curve only for small amounts (pool depth $923k but 3M position impossible); Pendle/OTC not guaranteed; no flash/atomic shortcut.
- **Dated calendar:** **T0 2026-12-22T00:31:47Z** (pin) → open request (if attempting) → **gate 2026-12-22T13:50:11Z** (end of vesting; victim deposit must occur before this for distortion, or new Safe funding) → cancel immediately after victim deposit (if before service) → **maturity 2026-12-29T00:31:47Z** earliest post-cancel vault request eligibility/service (Safe liveness) → claim USDx → Curve USDx→USDT→WETH→ETH → ETH treasury. Waiting is uneconomic; NO-GO.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: bug not triggered / victim deposit never arrives | H | H | Monitor deposit flow; abort if no victim; don't broadcast | H — decisive NO-GO |
| Smart contract: rewards end before trigger (`periodFinish` 13:50Z) or reward paused/redirected by REWARD_MANAGER | H | H | Check `unvestedRewards>0` and `periodFinish>now`; script aborts if zero | H — window closes today |
| Smart contract: vault upgrade/pause/restriction/blacklist by Safe/Timelock | L | H | Timelock 2-day delay; preflight checks flags/codehash/roles; abort on change | M |
| Market: USDx depeg / Curve sUSDx-USDx or USDx-USDT pool imbalance; small exit spread | M | M | Use USDx/USDT and sUSDx/USDx quotes at execution; size small; net <$5 | M |
| Execution: gas spike, nonce/RPC failure, wrong pin/state drift | M | L | Preflight chain/head/codehash; retry with private RPC; gas ~$0.085 | L |
| MEV/front-running: copycat replicates open request/cancel; searcher sandwiches victim deposit or censors bundle | M | H | Flashbots Protect/MEV Blocker/private bundle; copycat needs USDx capital; no public mempool | M |
| Bridge/repatriation: no bridge (same chain); large-size Curve exit drains pool | H | H | Use 7d vault redemption after service; do not attempt Curve exit at multi-million size | H |
| Regulatory/legal: USDx stablecoin/securities classification, restrictions/blacklist, sanctions/off-chain backing | L | M | No KYC in contract, but Compliance RESTRICTION_ROLE can block; treat as synthetic-dollar risk; not main blocker | L |
| Counterparty/off-chain: REWARD_MANAGER funds, REDEMPTION_SERVICER servicing liveness, off-chain CeDeFi hedge backing | M | H | Monitor roles/events; small size; plan for 7d servicing failure; docs disclose off-chain backing | M |
| Worst-case loss | — | — | Small attempt loses only gas ~$0.085; large attempt can lock $352k–$4M for >7 days with servicer/depeg/blacklist risk and ~$0.09 gas; no principal drain by attacker path itself | — |

## 9. Execution package
- Files in `broadcast/`: `README.md`, `foundry.toml`, `run.sh`, `submit.sh`, `src/AxisStaleShareAttack.s.sol`, `test/AxisForkVerification.t.sol`, `unsigned_tx.json`; vendored `lib/forge-std/`.
- Env names: `RPC_URL` (standard/archive Ethereum), `PRIVATE_KEY` (only broadcast; env only), `MODE_ENV=open|cancel`, `ATTACK_USDX`, `REQUEST_ID`, `MIN_PROFIT_USDX`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, `PIN_BLOCK`.
- Exact commands are in `broadcast/README.md`:
  - `RPC_URL=... ./run.sh --dry-run` → preflight + `forge test --fork-url "$RPC_URL" --fork-block-number 26682367 --match-path test/AxisForkVerification.t.sol -vv` → 12/12 pass (log `evidence/dry_run.log`/`evidence/fork_verify.log`).
  - `MODE_ENV=open ATTACK_USDX=... CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast` (no-go override; not recommended).
  - `PRIVATE_RPC_URL=REDACTED ... ./submit.sh` (private mempool; guarded).
- Expected output: `run.sh --dry-run` prints chain id 1, impl codehash OK, vault state, rewardState/controls, then 12/12 fork tests pass (`evidence/fork_verify.log`); live preflight in `evidence/dry_run.log` was captured at a later head 26682600 (unvested 5,747.09 USDx, consistent live drift); pinned state at 26682367 is the reference in section 1.
- Preflight checks: chain id 1; head age; impl codehash; USDx/vault pause flags; rewardState vesting/window; roles; abort if changed.
- Simulation/fork evidence: `evidence/fork_verify.log` (12 tests); `evidence/raw_rpc.json`; `evidence/live_state.json`.
- **Rollback/exit plan:** if open request lands and no victim appears, call `MODE=cancel` to restore sUSDx shares (principal preserved minus gas); if you need USDx, open a new redeem request and wait 7d for Safe servicing then claim; if `cancel` reverts because request was serviced (after 7d service), claim the pending serviced assets instead (same assets, no stale-share gain). No funds are sent to a third party by the scripts.

## 10. Verdict and reasoning
**NO-GO (`no_go`).** Decisive numbers: live circulating-cap conditional optimum **+3.396076 USDx gross / ≈$3.30 net** at $4.0M attacker + $2.044M victim, below $5; under the **$500 budget** the gain is ~**3e-7 USDx** and net **−$0.085**; break-even capital **≈$352k** (704× budget); no third-party deposit exists and none can be triggered permissionlessly; reward vesting ends **2026-12-22T13:50:11Z**; Curve exit cannot absorb size (1M sUSDx -> 466,351 USDx); vault exit is 7-day/role-gated. What would flip the verdict: a permissionless way to cause a third-party USDx deposit (not found), **and** a new reward funding schedule > current 6,105 USDx with enough freshly-minted/external USDx to exceed the 6.044M cap, **and** scalable exit/servicing; even then it would be `capital_gated` (>$500), not executable within budget. Residual caveats parent must know: dossier's original 3M/12M +16.19 USDx / −212.38 victim loss is not a live-state feasible number (victim exceeds external USDx; live unvested lower); code path/bug itself is verified.

## 11. Evidence index
- `evidence/block_header.json` — pinned Ethereum block 26682367 header/timestamp/hash.
- `evidence/raw_rpc.json` — raw `eth_getBlockByNumber`, `eth_chainId`, `eth_gasPrice`, `eth_getCode`, `eth_getStorageAt`, `eth_call` results for vault/reward/controls/policy/USDx/roles/Curve quotes.
- `evidence/live_state.json` — parsed live state, code hashes, roles, outside-vault USDx.
- `evidence/live_reads.txt` — human-readable calls/results and fork summary.
- `evidence/prices.json` — CoinGecko/DefiLlama price snapshot (BTC $44,893, ETH $1,480.62; captured 2026-12-22T01:03Z).
- `evidence/exit_liquidity.json` — Curve pool balances/fees/quotes, exit limits, vault exit notes.
- `evidence/fork_verify.log` / `evidence/fork_verify.sh` — 12-test fork verification at block 26682367 (exploit, timing, size sweeps, 4 negative controls).
- `evidence/dry_run.log` — `run.sh --dry-run` preflight + test output.
- `evidence/calculations.json` — exact arithmetic/scenario table/net/gas/min-capital.
- **UNVERIFIED blockers** (`evidence/UNVERIFIED.md`): future victim deposit timing/size unknown; no exhausted search for every external contract holding USDx that might expose a public deposit call (no such wrapper in Axis protocol/docs); Safe `REDEMPTION_SERVICER` future servicing timing; exact gas at future tx; CoinGecko snapshot point-in-time. None change the NO-GO because even the theoretical live-cap maximum is <$5 and the trigger is absent/unmanufacturable.
