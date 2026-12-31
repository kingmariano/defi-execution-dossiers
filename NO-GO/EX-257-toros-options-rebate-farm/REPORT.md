# EX-257 — Toros Options — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:15:39Z (Base block 77032820, hash `0x2e7dcc0b7716d9d74f9e4cbd790c3f7417bec5c3e825834d95c118ef127b18b9`)
**Dossier:** `extractables/conditional/EX-257-toros-options-rebate-farm.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The live Base `OpenIncentive` still pays a 5% premium rebate to any address for
which Chamber `PoolFactory.isPool(user)` is true, and anyone can create a Chamber
pool permissionlessly. But the rebate is only paid from `_settleOpen` inside
`executeRfq`/`executeBook`, both **`onlyExecutor`** (`0xadf50d…`) and requiring an
**order-signer** (`0xe41e89…`) attestation. An unprivileged attacker cannot
manufacture a fill. On-chain history confirms the gate is not functioning:
**intents 402–444 (43 consecutive intents, 2026-12-24 → 2026-12-29) are all
Refunded(3)**; last executed intent is **401** at 2026-12-24T15:42:15Z; the last
`onOpen` day is **20810 (2026-12-23)**, and `spentToday6` is unchanged at
1.969151 USDC. In addition, at the fresh pin Chamber
`execTransaction(MARKET, submitIntent)` **reverts `no oracle mark`** because the
Toros mark age is 8,439s vs `assetMaxPriceAge(MARKET)=90s`; Toros surface pushes
occur only every 14,400s (next projected 2026-12-30T03:55:10Z), leaving a ≤90s
window, and the intent itself expires in 60s if unfilled. Expected net now is
**$0**. **Verdict: NO-GO.**

## 1. Dossier re-derivation against live state

**Chain / pin.** Base mainnet (chain id 8453). Dossier pinned block
**76126672** (`0xfe412cc3…`, timestamp 1798415710 = 2026-12-27T23:55:10Z). Fresh pin **77032820**, timestamp **1798596939 =
2026-12-30T02:15:39 UTC**, hash `0x2e7dcc0b…` (`evidence/base_state_raw.json`).

**Deployed code (unchanged vs dossier).** Fresh `eth_getCode` at pin 77032820
matches dossier byte sizes and SHA-256 exactly:
- `OpenIncentive 0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F`: 3,931 bytes, sha256 `ee0b50b0…5356a`
- `MarketProxy 0xcC3f04C5AF8dFa03a829C5648d05AC3713A7c9b8`: 118 bytes, `076585fb…334e` (impl `0x54B0a557…7aF2c`, 20,102 bytes `f94f8a9a…a7c0`)
- `ChamberFactory proxy 0x49Afe3abCf66CF09Fab86cb1139D8811C8afe56F`: 2,112 bytes `cbd134ac…697b`
- USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`: 1,852 bytes `98d785fc…f607`

Verified Etherscan source for `OpenIncentive` (`evidence/verified_openincentive_source.sol`) matches the dossier's described code: `vaultBps`, `dailyCap6`,
`vaultFactory`, `bpsOf`, `onOpen` with vault fallback and daily cap. Note: the
dossier recon artifact `recon/impl_src/src__OpenIncentive.sol` contains a stale
simple `discountBps` contract with no vault factory — that artifact is wrong;
live on-chain code and verified source at the address contain the vault logic.

**Exact bug path in live code.**
- `OpenIncentive.onOpen(user, premium6)` (`msg.sender == market` only): `bps = bpsOf[user]`; if `bps == 0 && vaultFactory != 0 && vaultFactory.isPool(user)` then `bps = vaultBps`; pays `premium6 * bps / 10000`, capped by daily cap and budget.
- `PoolFactory.createFund(...)` is permissionless and registers the new pool (`isPool(pool)==true`), so the attacker-created pool falls into the vault tier at `vaultBps = 500` with no allowlist, pool-age, manager or 24h-holding on-chain check (the 24h rule is off-chain only).
- Toros `TokenizedOptionsMarket._settleOpen` calls `_rebate(it.user, fillCost)` → `openIncentive.onOpen(it.user, fillCost)` after a successful open fill; `it.user` is the Chamber pool that called `submitIntent`.
- **Fill gate:** `executeRfq` and `executeBook` are `onlyExecutor` (`executor()` = `0xadf50D7486cE33d7352e5af283B06807cf4cAAA3` at pin) and verify an order-signer attestation (`orderSigner = 0xe41e89BAD9bdae863393C79d9e3a0020d15177c1`); `PreviewOk` reverts empty preview. No unprivileged path calls `_settleOpen`.

**Live state at pin 77032820 (raw in `evidence/base_state_raw.json`).**
- `OpenIncentive.usdc()` = USDC; `market()` = MarketProxy; `vaultFactory()` = ChamberFactory; **`vaultBps()=500`**; **`dailyCap6()=25,000,000,000` (25,000 USDC)**; `keeper()=0xe65f8ebc…2AaF`; `currentDay()=20810`; `spentToday6()=1,969,151` (1.969151 USDC); `MAX_BPS()=1000`.
- USDC balances: `OpenIncentive` **20,195.105999**; `MarketProxy` **140,015.693129**; `OwnerSafe` 13.605821; `DustProxy` 0.017779; `ChamberFactory` 0.
- ChamberFactory `isPaused()=false`, `getExitCooldown()=86400s`, `owner()=0x4A83129Ce9C8865EF3f91Fc87130dA25b64F9100` (Safe, threshold 3/5, nonce 367, no modules).
- Market config: `openPaused=false`, `closePaused=false`, `driftPaused=false`, `feeBps=5`, `intentTtl=60`, `hourlyOpenCapGlobal=25,000e6`, `dailyVolumeCap=100,000e6`, `dailyVolumeUsed=0`, `nextIntentId=445`, `totalEscrowed=0`, `settlementReserved=37,348,649,089`, `availableBuffer=102,667,044,040`, `executor=0xadf5…`, `orderSigner=0xe41e89…`.
- Live ETH call instrument `optionAsset 0x4BB4…1eB4` / `subId 39614082287924319838578023168`: `allowed=true, isCall=true, expiry=1806048000 (2027-03-26T08:00Z), strike=2400e18`; `bsBand` at pin `lo=0, hi=519.647972…e18` (per-unit mid $259.82). The dossier prose says `subId …180` — that key is not allowed (`instruments=false`); **dossier typo: correct subId is `…168`** (the dossier's own PoC test constant uses `…168`).
- Oracle `getUpdatedAt(ETH key) = 1,798,588,500` (2026-12-29T23:55:00Z); pin timestamp 1,798,596,939 → **mark age 8,439s**; `assetMaxPriceAge(MARKET)=90s`; oracle `maxPriceAge=172800s` (so `hasPrice` returns true while the Chamber guard’s tight 90s check reverts).

**On-chain activity (all 445 intents read at pin 77032820; `evidence/all_intents.json`).**
- State totals: 363 Executed, 82 Refunded, 0 Pending.
- Last executed intent: **id 401**, user `0xe5f8a81f…`, kind 5 (CloseStrategy), created **2026-12-24T15:42:15Z**.
- Intents **402–444**: 43 consecutive intents, all **Refunded(3)**; includes 40 valid-looking open intents from `0xaeb4bd33…` between 2026-12-26T01:55Z and 2026-12-29T05:55Z (amounts 0.01208–0.01487 BTC contracts, limits $62.19–$137.70, submitted hourly at `:55`), plus 3 from `0xe5f8a81f…` on Dec 24. No fill for >5.5 days.
- `OpenIncentive.currentDay=20810` (UTC day beginning 2026-12-23) and `spentToday6=1,969,151` unchanged: no `onOpen` rebate since 2026-12-23 (7 days).

**Fresh fork tests at block 77032820 (`evidence/fresh_fork_tests.log`, `FreshToros.t.sol`; original dossier PoC at fresh block in `evidence/dossier_poc_fresh_block.log`).**
- `test_fresh_state`: timestamp 1798596939, mark age 8439, assetMaxPriceAge 90, vaultBps 500, dailyCap 25,000e6, currentDay 20810, spent 1,969,151, incentive USDC 20,195.105999, factory not paused.
- `test_create_pool_fresh`: permissionless `createFund` + 500 USDC `deposit` succeeds; pool is registered; `bpsOf(pool)=0`, `isPool=true`.
- `test_rebate_prank_market`: calling `onOpen(pool, 1000e6)` from the market address pays exactly 50,000,000 units (50 USDC, 5%) — deterministic entitlement if a fill occurs.
- `test_submit_intent_fresh`: **FAILS `no oracle mark`** in Chamber `TxGuard.isAddAssetCheckGuard` after `getUpdatedAt` and `assetMaxPriceAge=90`; exact trace captured.
- `test_cooldown`: immediate `withdraw` reverts `dh11`; after `warp(+86400)` the fork withdraw reverts `Chainlink price expired` only because the fork timestamp was warped without refreshing the Chainlink feed (artifact of warp; on live chain feed updates hourly). Cooldown 86,400s confirmed.
- Original dossier PoC at fresh block: 4 pass / 2 fail (`oracle mark not fresh at fork block: 8439 > 90`; `no oracle mark` on open via guard). Deterministic `onOpen` prank tests still pass.

**Dossier vs live difference table.**

| Claim | Dossier at block 76126672 | Live at block 77032820 | Difference |
|---|---|---|---|
| Code hashes | OpenIncentive 3931B `ee0b50b0…`; MarketProxy/Impl/Factory/USDC hashes | identical at fresh pin | unchanged |
| OpenIncentive budget | 20,195.105999 USDC | 20,195.105999 USDC | unchanged |
| vaultBps / dailyCap6 | 500 / 25,000e6 | 500 / 25,000e6 | unchanged |
| currentDay / spentToday6 | 20810 / 1,969,151 | 20810 / 1,969,151 | unchanged; last rebate day 2026-12-23, 7 days stale |
| Executor / order signer | 0xadf5… / 0xe41e… | same | unchanged |
| Oracle mark age | 10s (fresh; test passed) | **8,439s** (stale > 90s) | **new blocking state**; surface pushes every 4h (14,400s) |
| `bsBand` mid per unit (ETH call) | $276.215 (hi $552.43) | hi $519.648 → mid $259.824 | spot/time moved; inside band |
| `subId` | prose `…180` | allowed key uses `…168` | **dossier typo**; test constant was …168 |
| Dossier recon `OpenIncentive.sol` | stale `discountBps` source | verified source has `vaultBps`/`dailyCap6`/`vaultFactory` | **recon artifact mismatch** (on-chain code matches dossier description) |
| Fill feasibility | "normal executor flow fills valid user intents" | 43/43 recent intents refunded; last fill 2026-12-24T15:42Z | **dossier assumption not supported live** |
| Theoretical max | ~$19.8k net over 4.04 days at 100k/day | same arithmetic **if executor fills existed**; but no fills and mark window 90s/4h | theoretical only; realizable now $0 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** canonical OP Stack Standard Bridge deposit (Ethereum L1→Base L2, ~10–20 min, gas only; withdrawal via canonical bridge takes ~7 days, so do not use for exit) or Circle **CCTP V2** USDC Ethereum domain 0 → Base domain 6 (Ethereum `TokenMessengerV2 0x28B5a0e9…cf5d`; Base `MessageTransmitterV2 0x81D40F21F12A8f0e3252Bccb954D722d4c464B64`), no protocol fee, gas ~$0.1; or Across/Stargate/LiFi fast bridge (~$0.2–$1, minutes). Gas token: bridge USDC→Base and swap USDC→ETH on Base (Uniswap/Aerodrome), or bridge ETH; fallback CEX withdrawal.
- **Base → ETH:** CCTP V2 USDC Base domain 6 → Ethereum domain 0 (~15–30 min standard, gas only) or Across/Stargate for speed; canonical bridge withdrawal has 7-day delay. Fallback aggregator or CEX.
- **Expected cost:** ~$0.10–$0.50 round trip gas/bridge at Ethereum 0.076 gwei and Base ~0.005 gwei; Base L1 data fee small (calldata ~500 bytes × 16 gas/byte × L1 base fee). For a $500 cycle, peak capital ~$500.10 including bridge float.
- **Repatriation:** profit would be USDC (same asset as bridge); if the rebate path were live, USDC on Base could be returned via CCTP/Across cheaply. Since there is no fill trigger, no profit is earned to repatriate; realizable value now $0.

## 3. Private mempool / front-running

Base is an OP-Stack L2 with a centralized sequencer; there is no Ethereum-style
public mempool and no Flashbots Protect/builder auction by default. Submission
goes directly to the Base sequencer via an RPC provider; finality ~2s.
Mitigation/route: submit through a direct Base RPC or private relay endpoint if
your provider supports one (e.g., Flashbots Protect Base / bloXroute Base if
enabled, otherwise direct Coinbase sequencer RPC); never submit the exploit via
a public third-party RPC that front-runs. Copycat analysis: because the open
path needs the permissioned executor anyway, another searcher cannot steal value
by copying the setup txs; if an executor fill were available, a copycat could
front-run the attacker's pool open with its own pool and consume the shared
daily/hourly caps or trade ahead of the option fill. This copy risk is
secondary to the fill gate. No broadcast performed.

## 4. Flashloan feasibility

**Required asset:** USDC capital to pay the option premium/escrow in a Chamber
pool (theorized $100–$500 for a $5–$25 rebate, or up to $100,000/day for the full
budget). Exact live lender checks at pin 77032820 (`evidence/base_lender_liquidity.json`):
- **Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`**: `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps = 0.05%); USDC reserve aToken `0x4e65fE4D…5c0AB` holds **21,896,903.919789 USDC**; fee for $500 = $0.25 (repay 500.25), for $100,000 = $50.
- **Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`**: USDC balance **52,215.045286**; `getFlashLoanFeePercentage()=0` (0 fee; repay principal).
- **Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`**: USDC balance **180,770,353.1093**; `flashLoan(address,uint256,bytes)` has no fee parameter (repay principal).
- **Uniswap V3 USDC/WETH 0.05% pool `0xd0b53D9277642d899DF5C87A3966A349A798F224`**: USDC balance **1,054,377.961897**; flash-swap fee 5 bps.

Hypotheses:
1. **Atomic flashloan of required asset (USDC):** provider liquidity and fees are
   proven above, but an atomic flashloan **cannot** be used for this path: the
   only user action (`PoolLogic.execTransaction → Market.submitIntent`) merely
   transfers/escrows USDC from the pool to the market and returns an intent id;
   it yields **no USDC or option token in the same transaction** to repay the
   lender. The rebate is paid later only when the separate, permissioned
   `executeRfq`/`executeBook` transaction (onlyExecutor + order-signer
   signature) settles the intent. A flashloan in the attacker's transaction
   would have to be repaid from funds not returned until an executor tx we
   cannot send or force. Atomic flashloan **impossible** (also unnecessary if
   the path is non-atomic capital; see below).
2. **Acquisition-only flashloan:** No — same reason; acquiring the option
   requires two separate permissioned/attacker txs; cannot repay in the
   submission tx. The attacker's Chamber `execTransaction` cannot be composed
   into the executor's fill tx (not executor; no callback).
3. **LP/receipt/PT token flashloan:** Not applicable. The relevant asset is
   plain USDC; the Chamber pool token is minted only after deposit and does not
   help pay the market premium; option tokens only exist after a fill. No
   useful receipt/PT collateral.
4. **Flashloan + collateralized loop:** Could borrow USDC across blocks via a
   collateralized loan (Aave/Balancer non-atomic) and deposit into the pool,
   but the loop still requires the permissioned fill; borrowing cost + option
   spread > any expected rebate, and no fill has occurred. Not feasible.
5. **Cross-chain / non-atomic substitute:** USDC on Base is native/cheaply
   transferable from Ethereum treasury via CCTP/Across (section 2); but
   non-atomic funding does not solve the onlyExecutor fill gate. Best case if a
   fill somehow occurred is a $500 single cycle (net ~$24.49 before spread, plus
   86,400s cooldown and option exit risk).

**Final determination:** Atomic flashloan **impossible** for the reason above
(no same-tx repayment source; permissioned fill is a separate tx); provider
liquidity is ample and fees are proven but unusable atomically.
`flashloan_feasible=false`, `flashloan_provider` documents verified lenders,
`flashloan_fee_usd=0` (none usable). Non-atomic capital requirement if a fill
returned: ~$102 for ≥$5 net before spread (minimum), ~$500 for $24.49 net.

## 5. Minimum capital and loopability

- **Minimum capital if the fill gate were solved:** premium P such that
  5%×P − round-trip fees 0.10%×P > $5 → P ≥ 102.0408 USDC; with open fee,
  **~$102.09**; peak deposit ~$102.1 plus Base gas (~$0.01–$0.05) and bridge
  float. Fits the $500 budget (and a $500 cycle yields max rebate $24.99, net
  $24.49 before spread; full daily 100k volume needs ~$100k capital).
- **Current realizable capital:** $0; any attempt to submit an open intent is
  blocked by the 90s oracle-mark window and, more fundamentally, cannot be
  filled by the attacker.
- **Loopability:** not a live repeatable stream. If fills existed, each open
  fill would pay 5% of premium (rebate) and could be repeated across days up to
  the 100,000 USDC/day volume cap and 20,195.106 USDC total budget (4.04 days
  at full cap, capital-gated at ~$100k/day). But there have been **zero fills in
  5.5 days** despite 43+ valid intents; the 5% rebate is also offset by option
  market spread and requires exiting the option (second permissioned fill or
  expiry: nearest BTC expiry 2027-01-01T08:00Z, ETH 2027-03-26T08:00Z) plus a
  86,400s Chamber withdrawal cooldown. No cumulative profit curve exists because
  no fill is live. `loopable=false`, `loops=0`, maturity not applicable.

## 6. Maximum profit and siblings

**Optimized size at current state:** $0 realizable. Theoretical cap if the
executor resumed filling and capital were unconstrained: budget
**20,195.105999 USDC** = 5% of **403,902.12 USDC** cumulative open premium;
round-trip protocol fees at 5 bps each side = **$403.90**; net before option
spread/hedging = **$19,791.20** over ≥4.04 days at the 100,000 USDC/day volume
cap (daily rebate cap 25,000 > 5,000 actual max/day). With a $500 budget, a
single full cycle yields max gross rebate **$24.99**, round-trip fees $0.50,
net **$24.49** before spread, and is locked through the option position and
1-day Chamber cooldown. All arithmetic in `evidence/calculations.json`.

**Sibling / target table.**

| Target | Chain | Address / scope | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| OpenIncentive rebate budget | Base | `0x4cF72aca…dc3F` | 20,195.106 USDC | $0 realizable; $19,791 theoretical if fills | **blocked by onlyExecutor + stale mark + zero fills** | `base_state_raw.json`, `all_intents.json` |
| Toros MarketProxy buffer | Base | `0xcC3f04C5…c9b8` | 140,015.69 USDC (37,348.65 settlementReserved + 102,667.04 buffer) | $0 (no path to user/settlement funds) | not a rebate budget | `base_state_raw.json` |
| Owner Safe USDC dust | Base | `0x4A83129C…9100` | 13.605821 USDC | $0 (3/5 Safe) | not vulnerable | `base_state_raw.json` |
| Legacy Toros dust proxy | Base | `0x2d69EF8E…21c9` | 0.017779 USDC | $0 | dust, not live market | dossier/base scan |
| ChamberFactory USDC | Base | `0x49Afe3ab…e56F` | 0 | $0 | no funds | `base_state_raw.json` |
| Other OpenIncentive/Toros value holders | Base | 399 code creations from two deployers scanned; only 4 USDC holders above | $0 other | $0 | none found | dossier `lineage.json` (read-only) |
| Legacy Arbitrum Toros Perpetual Options vaults | Arbitrum | Chamber vaults discontinued Nov 2026 | n/a | $0 | not live market, no OpenIncentive budget | dossier scope note |
| Same-bug OpenIncentive on other chains | — | no other deployment budget found | $0 | $0 | none | dossier lineage + Base scan |

**Duplicate/overlap checks.**
- `pocs/INDEX.csv`: only EX-257 for Toros; no other Toros/OpenIncentive report in EX-01…EX-223.
- **EX-07 Chamber Vaults** (`0x…`, Optimism) shares only the dHEDGE Chamber PoolFactory/cooldown family; its bug is zero-supply first-deposit inflation, not OpenIncentive vault auto-whitelist; distinct target/path, no duplicate GO.
- The brief's overlap candidates EX-400/401 (Fan App Keys) and EX-371/EX-150 (Poolz) are unrelated: different protocols/chains/root causes; confirmed no shared address or exploit path with EX-257.
- No other EX report references `OpenIncentive` or `Toros`; unique finding.

## 7. Timing, locks and maturity

- **Oracle mark gate:** ETH option surface pushes observed every **14,400s
  (4h)**: 2026-12-29 07:55:10, 11:55, 15:55, 19:55, 23:55:10 UTC (feed
  timestamps 10s earlier); last block 76990672. Next projected push
  **2026-12-30T03:55:10Z** (next ~1h40m after pin). Chamber
  `assetMaxPriceAge(MARKET)=90s`, so the guard allows `execTransaction(MARKET,…)`
  only for ~90s after each push (mark feed age ~10s at push).
- **Intent TTL:** 60s (`intentTtl=60`), so even inside the 90s mark window a
  submitted open expires/refunds after 60s if the permissioned executor does not
  fill it. The attestation must also be signed by the order signer.
- **Observed:** 43 consecutive intents 402–444 since Dec 24 (including many
  submitted at `:55` UTC, matching the 4-hour schedule) all refunded; no fills.
- **Chamber cooldown:** 86,400s (1 day) before pool withdrawal; verified `dh11`
  revert immediately after deposit.
- **Option expiries:** live ETH call expiry **2027-03-26T08:00Z** (1806048000);
  BTC instruments observed expiry **2027-01-01T08:00Z** (1798790400) and
  **2027-02-26T08:00Z** (1803628800). Holding an option to expiry requires
  settlement reporting by keeper/owner (`reportExpiryPrice` / fallback after
  `settlementFallbackDelay=86400s`) and then redeem; no direct permissionless
  instant cash conversion.

**Dated calendar (under current state):**
- T0 2026-12-30T02:15Z: pin; mark stale 8,439s; no permissionless trigger.
- Next mark window ~**2026-12-30T03:55:10Z–03:56:40Z** (projected; 90s) — only
  window to call `execTransaction` via Chamber guard; intent still needs fill
  within 60s.
- 2026-12-24T15:42Z: last observed fill (id 401); no fills since.
- 2027-01-01T08:00Z nearest BTC expiry; 2027-03-26T08:00Z ETH expiry if held.
- Maturity for a hypothetical filled cycle: 1-day Chamber cooldown after exit;
  not reached because no fill. **No live maturity path.**

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: permissioned executor/order-signer gate blocks fill (onlyExecutor; no permissionless trigger) | H | H | None: cannot manufacture order-signer attestation or executor tx; monitor, only fill with external cooperation | **H — decisive blocker** |
| Market: no fills / market dormant (43/43 intents refunded since 2026-12-24, 0 executed; last rebate Dec 23) | H | H | Verify with fresh IntentExecuted logs; do not submit capital without confirmed live fill channel | **H** |
| Oracle/mark freshness: Chamber guard `no oracle mark` unless within 90s of 4-hourly surface push; intent TTL 60s | H | H | Only attempt immediately after push; automate monitoring; still no fill guarantee | H |
| Option market risk: spread/price moves, exiting option requires second permissioned fill or expiry settlement | H | H | Hold to expiry/delta hedge not practical at $500; would consume ~5% subsidy | H |
| Capital lock: 86,400s Chamber exit cooldown + option expiry/settlement delay | H | M | Smaller slice; wait cooldown; use only capital you can lock 1–4+ days | M |
| Token/caps: shared daily 25,000 USDC rebate cap, 100,000 USDC volume cap, hourly 25,000/50,000 caps | M | L | Budget 20,195 USDC; caps not binding at $500 size | L |
| Counterparty/admin: 3/5 Owner Safe can withdraw 20,195 USDC budget; any Safe signer or keeper can lower rates/vaultBps to 0 without threshold | M | H | Execute fast if GO; no timelock; monitor DiscountSet/VaultBpsSet events | H |
| Smart contract: Toros UUPS proxy upgrade/admin modules; OpenIncentive source mismatch in recon artifact | L | H | Verified live bytecode hashes + Etherscan source; recheck before any action | M |
| Legal/regulatory: rebate farming may be viewed as incentive abuse; jurisdiction/ToS | M | M | Permissionless on-chain code; no KYC/allowlist; legal review; small size | M |
| Bridge: CCTP cross-chain delay/attestation, gas spike | L | L | CCTP standard + Across/CEX fallback; only $500 at risk; base gas low | L |
| Execution/MEV: Base sequencer ordering, copycat pools consume caps | M | M | Private/direct Base RPC; atomic setup; only attempt with confirmed fill | M |

**Worst-case loss:** if someone broadcasts setup txs despite this NO-GO: Base
gas ~$0.05–$0.20 plus USDC premium escrowed at most `limit` (~$260 for 1 ETH
call, or $500 if deposit) which is **refundable after 60s** via `refundIntent`;
Chamber pool withdrawal subject to 1-day cooldown; option spread if and only if
a fill unexpectedly lands. No principal is irreversibly lost without a fill,
but the path produces $0 net now and risks ~$0.20 gas per attempt.

## 9. Execution package

`broadcast/` is complete and guarded (even for NO-GO):
- `README.md` — NO-GO warning, exact commands, addresses, expected output, all abort/preflight checks, private-mempool note, Base↔ETH bridge routes, rollback/exit plan.
- `src/TorosRebateFarm.s.sol` — Foundry script. Dry-run performs live preflight and, on a fork, simulates createFund/deposit/approve/submitIntent using prank+whale USDC (dry-run only; never in broadcast branch). Broadcast branch requires env key and calls `vm.startBroadcast(pk)`; reads PRIVATE_KEY from env only.
- `run.sh` — fork dry-run via `forge script` (no `--broadcast`), default `PIN_BLOCK=77032820`, `BASE_RPC_URL` from env only.
- `submit.sh` — requires `EXPLICIT_BROADCAST=YES`, `CONFIRM_EX_257=YES`, `PRIVATE_KEY`; no key in CLI.
- `unsigned_txs.json` — unsigned calldata templates for steps 1–5 (createFund, approve, deposit, pool approve market, pool submitIntent), placeholder pool/address; no secrets.
- `foundry.toml`, `lib/forge-std/` — build config and vendored forge-std (unlisted vendored folder).

Exact commands:
```bash
cd broadcast
chmod +x run.sh submit.sh
export BASE_RPC_URL="https://base-rpc.publicnode.com"   # or your RPC env
PIN_BLOCK=77032820 ./run.sh
# Historical fresh-mark path simulation only (old block; never broadcast):
PIN_BLOCK=76126672 ./run.sh
```
At fresh pin the script safely aborts:
`ABORT: oracle mark stale > assetMaxPriceAge; Chamber guard reverts no oracle mark; wait for next 4-hourly surface push (~03:55 UTC) window`.
At historical pin 76126672 it runs through createFund/deposit/approve/submitIntent
in fork simulation (`evidence/broadcast_dryrun_oldpin.log`), proving the package
works when the mark is fresh, while explicitly logging that fill requires the
permissioned executor. Expected explorer links: `https://basescan.org/address/<POOL>`
and `https://basescan.org/tx/<HASH>`.

Rollback/exit plan: if createFund/deposit succeeds but later setup fails, the
private pool can be abandoned (gas only) or withdrawn after 86,400s; pending
intent escrow is permissionlessly refundable after 60s via `refundIntent(id)`
(refund fees 0). If a fill somehow lands, the option token + rebate accrue to
the pool; exit requires close fill or expiry settlement, then withdraw after
cooldown. Do not broadcast while the fill gate is absent.

## 10. Verdict and reasoning

**NO-GO (category `no_go`).** Decisive verified blockers:
1. **No permissionless trigger:** `executeRfq` and `executeBook` are
   `onlyExecutor` (`0xadf50D7486cE33d7352e5af283B06807cf4cAAA3`) and require an
   order-signer (`0xe41e89BAD9bdae863393C79d9e3a0020d15177c1`) attestation;
   `OpenIncentive.onOpen` reverts unless called by the market. The 5% rebate
   cannot be reached by an unprivileged caller.
2. **Zero fills live:** 445 intents read on-chain at pin 77032820: 363
   Executed, 82 Refunded; **43/43 intents 402–444 refunded**, last executed
   **401** at 2026-12-24T15:42:15Z; last `onOpen` day 20810 (2026-12-23),
   `spentToday6` unchanged at 1.969151 USDC.
3. **Stale oracle mark blocks the Chamber path** at fresh pin: mark age 8,439s
   vs `assetMaxPriceAge(MARKET)=90s`; Chamber `TxGuard` reverts `no oracle mark`
   (fresh fork test + original dossier test fail). Surface pushes are only every
   14,400s (next projected 2026-12-30T03:55:10Z), giving a ≤90s window, and
   `intentTtl=60s`.
4. **Economics even if filled are fragile and capital/time-gated:** $500 budget
   yields max $24.99 rebate less $0.50 round-trip fees = $24.49 before option
   spread and exit; option exit needs a second permissioned fill or expiry
   (nearest BTC 2027-01-01T08:00Z; ETH 2027-03-26T08:00Z) + 86,400s cooldown;
   $19,791.20 full-budget net requires ~$100k/day and 4+ days of fills, plus
   the 3/5 Safe can withdraw the 20,195.106 USDC budget or keeper/any signer can
   cut vaultBps to 0 at will.

What would flip the verdict: (a) an actual, repeatable permissioned fill
channel accessible to an unprivileged user (e.g., live RFQ/executor that fills
public intents), with fresh oracle marks more often than every 4h or an
attacker-controllable market path; and (b) evidence that 5% rebate exceeds
option spread/exit cost and 1-day lock economics; then re-evaluate as
capital_gated/maturity_gated (or executable at $102–$500 if atomic fill obtained).
Until then, expected net now is **$0**.

Residual caveats for parent: executor/order signer off-chain behavior is an
externality (confidence MEDIUM); the dossier's recon `OpenIncentive.sol` file is
stale, but verified live source matches the documented bug; dossier subId prose
typo `…180` vs actual `…168`; dossier's "normal flow fills valid intents" is
contradicted by 5.5 days of zero fills.

## 11. Evidence index

- `evidence/base_state_raw.json`, `fetch_base_state.py`, `fetch_base_state.log` — pinned block 77032820 header + all raw `eth_call`/`eth_getCode` reads (OpenIncentive params/balances, factory, Safe, market config, bsBand/instruments, oracle mark, code hashes).
- `evidence/base_activity_raw.json`, `fetch_base_activity.py`, `.log` — oracle config, Chainlink feed (ETH, 8 decimals, updatedAt 1798596541), intents sample, block base fee 5,000,000 wei (0.005 gwei).
- `evidence/all_intents.json` — all 445 intents at pin 77032820 decoded; 363 Executed / 82 Refunded; last executed id 401; intents 402–444 all refunded.
- `evidence/oracle_surface_history.py`, `.json`, `.log` — SurfaceUpdated/SignedSpotUpdated logs; ETH surface pushes exactly 14,400s apart; last 2026-12-29T23:55:10Z; next projected 2026-12-30T03:55:10Z.
- `evidence/base_lender_liquidity.py`, `.json`, `.log` — Aave V3 / Balancer / Morpho / Uniswap V3 Base USDC balances and fees at pin.
- `evidence/FreshToros.t.sol`, `fresh_fork_tests.log`, `dossier_poc_fresh_block.log` — fork tests at 77032820; original dossier PoC 4 pass / 2 fail.
- `evidence/broadcast_dryrun_currentpin.log`, `broadcast_dryrun_oldpin.log` — guarded script behavior at fresh pin (safe abort) and historical fresh-mark pin (full fork simulation).
- `evidence/verified_openincentive_source.sol` — Etherscan V2 verified source at OpenIncentive address (matches live vault logic).
- `evidence/calculations.json`, `negative_controls.json` — arithmetic and negative-control summary.
- Dossier evidence read-only: `research/campaigns/remaining-defi-categories/waves/wave_34/work/toros-options/` (PoC, pinned_state, lineage, CI artifacts).

**UNVERIFIED:** off-chain Toros RFQ/executor willingness to fill any future
public intent (no permissionless on-chain way to force it; observed 43/43
refunds); exact next surface push wall-clock time (projected from 7 observed
14,400s intervals; can drift by seconds); exact future owner/keeper action.
No secret keys, signatures, broadcasts or fund movements occurred.
