# EX-359 — Clanker — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T03:45:43Z / Base block 77,059,838
**Dossier:** `extractables/executable_now/EX-359-clanker-lp-locker-fee-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy Clanker v4 LP locker `0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496` (`ClankerLpLockerFeeConversion` v1.0) is still deployed and still exposes permissionless `collectRewardsWithoutUnlock(address)` without caller check; the shared Uniswap-v4 PositionManager delta-preload theft path is real and was re-executed in a fresh fork. However, at fresh Base block **77,059,838** the dossier's pinned BUNKER position (`1146603`) has **0 pending fee** (`feeGrowthInside == feeGrowthInsideLast` for both currencies; the 4,045,841.541967855326390380 BUNKER fee at dossier pin 76,336,074 was honestly collected by the next swap's hook). Across the 325 token contracts active in old-locker logs in the last ~560k blocks at the fresh pin, only 203 have any pending fee, and their aggregate spot value is **$0.41949**; the single best token (`0x51FF...`) owes `0.0000247993 WETH` = **$0.038262**, and an actual fork attack preloading 99% returns `0.0000245513 WETH` = **$0.037878 gross**, versus ~$0.006956 L2 gas plus L1 data fee and bridge funding — net **≈$0.031 before funding / ≈$0.015 after funding** and far below the $5 floor. A sample of 60 older old-locker tokens (Jul/Oct/Dec 2025) all had exactly zero pending fee. No repeatable/locked stream exists: the locker hook auto-collects pending fees at the start of the very next swap, so waiting collects the fee to recipients rather than accruing to the attacker. Verdict **NO-GO (`no_go`)**.

## 1. Dossier re-derivation against live state

- **Chain/pin:** Base mainnet chain id 8453; fresh pin **77,059,838** (`0x497d6fe`), hash `0x9cd5f67afd6b15a1d477c38d2da7d54fbde7e64b1d723baadac6b18928f72ee1`, timestamp `1798602343` (`2026-12-30T03:45:43Z`). Dossier pin 76,336,074 (`0x48c93ca`), ts `1798457590` (2026-12-28T11:33:10Z) — 723,764 Base blocks / ~1.675 days earlier.
- **Deployed code unchanged at fresh pin (raw in `evidence/base_code_hashes.json`):**
  - Old locker `0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496`: 24,529 B, keccak `0x49a98b5202a1977a74052a1128c3e01793619d5fe0271bb3bf37276066499e60` (matches dossier exactly); owner `0xEea96d959963EaB488A3d4B7d5d347785cf1Eab8`; `positionManager()=0x7C5f...`; `factory()=0xE85A...`; `feeLocker()=0xF362...`; `universalRouter()=0x6fF5...`; `permit2()=0x0000...22D4`.
  - Patched v1.1 locker `0xffA37784D619F228D8B379d287a4D7282e500762`: 24,150 B, `0xf442a533bfc818c7808fa68c16be1dbe2800ba4c003f2c6e42cf455ce46b2ab5`; has hook caller check and delta guard.
  - v4 factory `0xE85A59c628F7d27878ACeB4bf3b35733630083a9`: deprecated=true, owner same 0xEea96...; FeeLocker `0xF362...` 2,663 B hash `0x771f...`; BUNKER token `0xCe16...` 12,791 B hash `0xf3bc...`; hook `0xb429...` 16,405 B hash `0xb067...`; PositionManager `0x7C5f...` 23,877 B; PoolManager `0x4985...` 24,009 B; WETH `0x4200...`; Universal Router `0x6fF5...`; StateView `0xA3c0...`.
- **Bug path re-derived from deployed source/bytecode:** old locker `deployed` verified source is `ClankerLpLockerFeeConversion` version "1" with:
  - `collectRewardsWithoutUnlock(address token) external { _collectRewards(token, true); }` (no `msg.sender` check; only v1.1 `0xffA3...` checks hook caller),
  - `_bringFeesIntoContract(..., withoutUnlock=true)` calls `PositionManager.modifyLiquiditiesWithoutUnlock(DECREASE_LIQUIDITY(positionId,0,0,0) + TAKE_PAIR(currency0,currency1,locker))`; `PositionManager` shares its PoolManager currency-delta account; preloading `TAKE(currency, attacker, X)` creates `-X` PositionManager delta, then `TAKE_PAIR` calls `_getFullCredit` and sends only `F-X` to locker, leaving attacker with X and reducing recipients by X. Exact path and security boundary confirmed by fresh fork and by dossier pin reproduction (pending fee formula below).
- **Live state at fresh pin (raw calls in `evidence/bunker_live_state.json`):**
  - `tokenRewards(BUNKER)` returns poolKey `(WETH, BUNKER, 8388608, 200, 0xb429...)`, positionId `1146603`, numPositions 1, rewardBps `[8000,2000]`, recipients `0x16C3019F72F800B011b508baCF10Db28EBF91FdF` (80%) and `0xFC426DFeAe55Dae2f936a592450C9ECEa87A5736` (20%).
  - Position owner = old locker; `getPositionLiquidity(1146603)=997519511065749950282714`.
  - PoolId `0x22d0b6e5b2bfa4a1bb4567114a448fe3cbfb7ba1baa79c8d974464de7e4854b3`; StateView `getFeeGrowthInside(poolId,120000,230400)` at fresh pin gives `(feeGrowth0=13878940886005037118523888735145147, feeGrowth1=5149497906730779295460145144696210131098201)`; `getPositionInfo` gives last values **identical**, so `pending0=0`, `pending1=0`.
  - FeeLocker `feesToClaim` at fresh pin: recipient0 BUNKER `28,752,236,736,309,924,488,971,838` (28,752,236.736 BUNKER), recipient0 WETH `7,194,509,933,839,229` wei, recipient1 WETH `1,952,544,804,471,044` wei (these are already-credited claims, not pending).
  - Old locker balances: 9,912 wei BUNKER, 218,374,684,252,258 wei WETH (dust only).
  - At dossier pin 76,336,074 the exact same formula gives `fee1 = 4,045,841.541967855326390380 BUNKER` (verified to the wei), `fee0=0`; that pending fee has since been collected by the next swap's `_beforeSwap -> _lpLockerFeeClaim` (recipient credits increased from ~25.546M to 28.752M BUNKER and WETH credits from ~0.000769 to 0.001953 WETH).
- **Pending fee across live tokens (fresh pin 77,059,838):**
  - 325 tokens appearing in old-locker `ClaimedRewards`/`FeesSwapped` logs in blocks 76,500,000–77,059,838 were view-scanned with exact StateView formula (`liquidity*(fgInside-fgLast)>>128`, including all positions `positionId..positionId+numPositions-1`): **203 tokens have nonzero pending fee; aggregate spot value $0.4194905825** (`evidence/clanker_pending_scan_325_active_tokens.json`).
  - Top pending: token `0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07` fee0 (WETH) `24,799,305,727,285 wei` = 0.0000247993 WETH = **$0.038262**; fork attack with 99% preload (`24,551,312,670,012 wei` TAKE) returns exactly `24,551,312,670,012 wei` WETH = **$0.037878 gross** (gas 751,390; `evidence/fork_fresh_top_token_WETH_attack.log`).
  - Sample of 60 older old-locker tokens deployed Jul/Oct/Dec 2025: 60/60 valid tokenRewards, **0 nonzero pending** (`evidence/old_token_sample_60.json`). A fast partial 3,114-token history-window scan additionally resolved 2,490 tokens / 25 nonzero / $0.0615 lower bound before public-RPC per-item rate limits (`evidence/clanker_calculations.json`).
- **Difference table (dossier vs live):**

| Item | Dossier claim at 76,336,074 | Live at 77,059,838 | Difference / result |
|---|---|---|---|
| Old locker code/version | v1.0 hash `0x49a98b...`, unpatched | same hash, version "1" | unchanged |
| Patched v1.1 locker | rejects direct call | same `0xf442...`, direct call still reverts (dossier test) | unchanged |
| BUNKER pending token1 fee | 4,045,841.541967855326390380 BUNKER | **0** | collected by later swap hook; dossier pin state is stale at fresh pin |
| BUNKER pending WETH fee | 0 | 0 | unchanged |
| BUNKER recipient credits | r0 BUNKER 25,546,034.288..., r1 WETH 0.0007687 | r0 BUNKER 28,752,236.736..., r1 WETH 0.0019525 | fees credited; pending now 0 |
| Old locker token/WETH balance | 9,912 / 218,374,684,252,258 wei | identical | dust unchanged |
| Token/position state | position 1146603 owner old locker, liq 9.975e23 | identical | unchanged |
| Profit claim | "~$3.73+ per extraction; repeatable" | top single pending $0.038 gross, ~$0.031 net before funding; aggregate 325 active tokens $0.419 gross / negative after 203 txs gas | **dossier overstates live value**; BUNKER example gone; per-extraction now dust; not repeatable as a deterministic stream |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Base gas token is ETH. Live Relay quote (`api.relay.link/quote`, 2026-12-30) for 0.01 ETH Ethereum→Base: output `0.009980110549801193 ETH`, relay fee `0.000019889450198807 ETH` (0.199%), ~1 s, 1 step. Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` depositETH to Base L2StandardBridge `0x4200000000000000000000000000000000000010` (~2–5 min, L1 gas), or CEX ETH withdrawal. Raw in `evidence/base_cross_chain_quotes.json`.
- **Base → ETH:** live Relay quote 0.01 WETH→ETH: output `0.009949559666006549 ETH`, fee `0.000050440333993451 ETH` (0.504%), ~5 s, 2 steps (unwrap/swap + bridge). Fallback: unwrap WETH then canonical L2StandardBridge withdraw (7-day challenge) or CEX. For the top pending $0.038 WETH, proportional bridge fee ~$0.00019 but dust minimum/policy is uncertain; at these amounts bridging is not economical as a standalone action.
- **Gas-token acquisition:** ETH on Base is the gas token; bridge 0.005–0.01 ETH from treasury (~$7.7–$15.4) at 0.2% (~$0.015–$0.031) or use existing Base ETH. Token proceeds are WETH (top token) or paired WETH/USDC for other pending positions; swap via Uniswap v4 pool then unwrap/bridge. Net outcome remains far below $5 after funding gas.
- **Net repatriated value:** top token gross $0.0379 – L2 gas $0.0070 – L1 data/priority ~$0.0005–$0.002 – funding $0.015–$0.031 = **≈$0.00–$0.015**; aggregate 325-token spot $0.419 cannot be profitably collected individually (203 nonzero × ~$0.007 gas = ~$1.41 > $0.419) and still <<$5.

## 3. Private mempool / front-running

- **Base (OP Stack L2):** no public pending-transaction mempool; centralized sequencer orders blocks. There is no official Flashbots Protect/MEV Blocker Base endpoint; submit via own node / direct sequencer RPC (e.g., official `https://mainnet.base.org`, or private builder/relay such as your configured Merkle/partner endpoint via `PRIVATE_RPC_URL` in `broadcast/submit.sh`). Keep exploit calldata off public shared RPCs.
- **Copycat:** `collectRewardsWithoutUnlock` is permissionless and the preload delta is visible in calldata if sent publicly. A searcher can race the same token's pending fee with its own preload (or the next swap's hook honestly auto-collects it and credits recipients). At fresh pin the top pending fee is $0.038 and gas is ~$0.007, so net margin is ~$0.03; a competing bot can trivially front-run/sandwich or simply make the next swap collect it. Worst-case loss is gas (~$0.007) plus any token acquisition; single atomic tx limits exposure. Because tx value < $5 and likely negative after funding, no private route changes verdict.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee / repayment | Proof / result |
|---|---|---|
| Atomic flashloan of required asset (WETH/token) | Base lenders exist: Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` (WETH reserve liquidity exists on Base), Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, Uniswap v3 pools. However the attack needs **no principal** because `TAKE` preload is unbacked and nets against `collectRewardsWithoutUnlock`'s fee credit in the same unlock; borrowing WETH would add a 5 bps Aave / 0 bps Balancer fee and repayment is only possible from the tiny fee. | **Unnecessary and unprofitable**: max gross pending at pin $0.0383 (top token); any flashloan fee (≥0) plus gas > fee value for most tokens; exact math: gross $0.03788 – gas $0.00696 – flash fee $0 (Balancer) = $0.0309 max; Aave 5 bps on 0.000025 WETH = negligible but still <<$5. No flashloan needed for the call itself. |
| Acquisition-only flashloan | Borrow token/WETH to seed/acquire? No acquisition is required; preload is unbacked within unlocked PoolManager and fee credit settles the delta. If one misused a flashloan for the delta, must repay converted WETH/token; fee token from PositionManager is only the existing pending fee (wrapper not extractable from other users). | **Not applicable/impossible**: no token purchase or seed; if borrowing WETH 0.000025, repayment + fee from $0.038 gross leaves <$0.038; gas makes it negative. |
| LP/receipt/PT token flashloan | Old locker holds LP position NFTs, not transferable/lendable ERC20 LP receipt; no PT token; no old-locker LP token in a lending market. | **Not applicable**. |
| Flashloan + collateralized loop | No loop: attacker has no position/collateral; old locker isn't borrowable; no repeatable stream. | **Not applicable**; no lender loop. |
| Cross-chain / non-atomic substitute | Legacy exploit is already atomic on Base; cross-chain mismatch (Arc/TON etc.) not needed. For funding from ETH treasury, bridge ETH→Base (~$0.03 fee) is the only cross-chain step; borrow on Ethereum not useful. | **Not applicable**; bridge funding only. |

**Final determination:** flashloan **unnecessary** (capital is dust: top attack requires zero principal, only gas ~$0.007; max pending $0.0383), and **unprofitable** at current state (<$5). `flashloan_feasible=false`, `flashloan_provider="none needed; Aave V3 Base / Balancer V2 exist but fee & gas exceed max $0.038 pending"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum for current top token:** principal 0 (unbacked TAKE within unlock); gas 751,390 × Base gas price 6,000,585 wei (0.006000585 gwei) = 0.000004508927 ETH = **$0.006956**; L1 data fee positive small (UNVERIFIED exact wei, estimated <$0.001); Base ETH funding/bridge ~0.2% on $7.7–$15.4 (or existing Base ETH) = ~$0.015–$0.031. Total minimum if starting from ETH treasury ≈ **$0.04**; well within $500. But expected gross is only ~$0.038, so net after funding ≈$0.00–$0.015 and no path to $5. `min_capital_usd` recorded as 0.04 all-in (0.007 gas + 0.031 funding buffer); conditional per-token gas-only minimum ~0.01 if Base ETH pre-funded.
- **Fits $500:** yes, but profit <$5 and negative after realistic funding. No need to evaluate capital-gated sizes; max pending fee across active tokens is $0.038.
- **Loopability:** not loopable. There is no stake/lock/epoch/vesting/referral/reinvest stream; pending fee is generated only by swaps in old-locker pools and **auto-collected by the hook at the next swap's `_beforeSwap`** (`ClankerHookV2._lpLockerFeeClaim` -> `collectRewardsWithoutUnlock(token)`). The only way to intercept is to back-run/collect the most recent swap's fee before the next swap; waiting does not accrue value to the attacker (the hook credits recipients), and each extraction is a one-shot state-dependent MEV opportunity. There is no decay curve or maturity date (maturity_days=0).
- **Repeatable stream check (per WAVE3 §3):** we did not stop at one day: we scanned 325 active tokens across the last ~560k blocks (203 nonzero, aggregate $0.419 spot) and sampled 60 older tokens across Jul/Oct/Dec 2025 (all 0); we computed the aggregate fee stream cannot exceed $5 even if every nonzero token were collected (gross $0.419, and 203 separate txs gas ~$1.41 => net negative). Top single token $0.038. Thus even cumulative multi-tx/day stream is <$5 after gas. No maturity_gated classification; no time-accruing position exists.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** top pending token `0x51FF...` pending fee0 WETH `24,799,305,727,285 wei`; attack preload `24,551,312,670,012 wei` returns exactly that WETH in fork (gross $0.037878). It is already WETH so exit is WETH itself; no DEX slippage needed (top token address > WETH, currency0=WETH; poolKey checked via tokenRewards). For token-denominated pending fees (e.g., `0x6f89...` 2,344.68 tokens worth $0.0097 spot), selling through its Uniswap v4 pool adds LP/dynamic fee and slippage, reducing realizable value below the already-violated spot figure. Max gross aggregate $0.419 across 325 active tokens, net negative after gas per tx; max realizable single-token net before funding $0.0309, after funding ~$0.015. **Max profit now ~$0.42 gross / <$0.05 net; expected profit now recorded $0.031 (best single token before funding) — both <$5.**
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Old locker v1.0 (vulnerable) | Base | `0x63D2DfEA64b3433F4071A98665bcD7Ca14d93496` | 2.2M-position locker; at pin max single pending $0.0383; 325 active aggregate $0.419 | $0.03 net best token; aggregate neg after gas | LIVE unpatched, value dust | `bunker_live_state.json`, `clanker_pending_scan_325_active_tokens.json`, `fork_fresh_top_token_WETH_attack.log` |
| BUNKER position 1146603 | Base | token `0xCe16...` pool `(WETH,BUNKER,8388608,200,0xb429...)` | pending 0 at pin; 4.045M BUNKER ($3.73) at dossier pin | $0 at pin (collected) | LIVE, pending zero | `bunker_live_state.json` |
| Top pending token | Base | `0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07` | pending 0.0000247993 WETH ($0.0383) | 0.0000245513 WETH ($0.0379) gross; ~$0.03 net | LIVE | `fork_fresh_top_token_WETH_attack.log` |
| Active token set | Base | 325 token contracts in old-locker logs blocks 76.5M–77.06M | 203 nonzero; aggregate $0.419 spot | <$0.42 gross; negative after >$1.4 gas for 203 txs | LIVE scan | `clanker_pending_scan_325_active_tokens.json` |
| Older sampled tokens | Base | 60 tokens deployed Jul/Oct/Dec 2025 (API sample) | all pending0/pending1 = 0 | $0 | LIVE sample | `old_token_sample_60.json` |
| Patched locker v1.1 | Base | `0xffA37784D619F228D8B379d287a4D7282e500762` | 73,905 positions | $0 direct call reverts Unauthorized + delta guard | PATCHED | dossier PoC + code hash `0xf442...` |
| v5 FeeEscrow/Tax suite | Base | factory `0x572e...`, FeeEscrow `0x5dd2...` etc. | claimed balances | $0 (claimFor fixed recipient; claimTo own balance) | not vulnerable | dossier review, no sweep found |

- **Caps:** real DEX exit for each pending token (v4 pool dynamic fee 1%? per Clanker pool; price impact for the tiny amounts); top WETH fee is already canonical WETH; gas per collect (`~751k` for top WETH-only; token-attack may be similar/larger). Aggregate $0.419 spot is gross oracle mark; after per-token gas > $1.4 if separate txs, and even a batched multi-token unlock has >20M gas (≈$0.12–$0.37) leaving <$0.3 and if any token swap adds slippage, still <$5.
- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-359 for Clanker; existing reports EX-01..EX-340 do not include Clanker LP locker; batch overlaps EX-400/401 vs EX-51, EX-371 vs EX-150 are unrelated. No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** any new swap on an old-locker pool (before the next swap's hook collect). The next swap on a token simultaneously generates a new pending fee and auto-collects the previous one; the attacker must act in the window after a swap and before any subsequent swap on that token. This is an MEV/ordering opportunity, not a scheduled epoch: no oracle/epoch/weekly/report/victim-triggered event. At pin no token has a pending fee > $0.038; BUNKER zero.
- **Locks >24h:** none (no attacker lock requirement); maturity_days=0, maturity_date="".
- **Dated calendar:** T0 2026-12-30 03:45 UTC pin: scan threshold fails ($0.419 aggregate gross, <$5); prepare no tx. If a future large swap occurs on an old-locker pool, monitor pending fee formula; only act if pending fee value > gas + bridge and expected net ≥$5 (would require fee >~$5; not present now). No lock/maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old locker owner could upgrade/replace? (old locker non-upgradeable, but factory deprecated and owner multi-sig can maybe rotate fee locker/collector?) | L | H | Code hash verified at pin; old locker is non-proxy with immutables; monitor codehash/owner; tx preflight checks code exists | L–M |
| Market: pending fees auto-collected by next swap; low liquidity/fee size; no stream | H | H | Exact StateView formula preflight; only collect when pending value > gas+bridge; current pin max $0.038 means do not act | H |
| Execution: revert due dust swap in `_handleFees` (20% swap) or out-of-gas; L1 data fee; RPC rate limit/revert | M | M | Leave ~1% dust; fixed gas limit; simulate fork; check preflight; private RPC; atomic revert returns only gas | L–M |
| MEV/front-running: copycat races pending fee / next swap auto-collects / sandwich exit swap | H | M | Private route/own node; single atomic tx; top fee is dust and not worth competitive bot; do not expose large amounts | M |
| Bridge: Relay/CCTP bridge fee/latency; dust amount minimum; wrapped asset on Base; ETH gas funding | M | M | Bridge only after net>$5; fallback canonical Base bridge; keep ETH for gas; at current value don't bridge | M |
| Regulatory/legal: fee-claim permissionless interference/ToS; sanctions; jurisdiction | L | M | Read-only/own execution; no victim targeting; no securities; check sanctions/ToS | L |
| Counterparty: old locker owner / factory admin keys (0xEea96...), FeeLocker admin, hook owner, pool hook upgrade/pause (hooks immutable, factory deprecated) | M | M | Old locker source verified immutable except owner withdrawERC20 of stray balances; no admin role needed; verify live state; execute quickly | L–M |
| Token behavior: non-standard ERC20/revert, fee-on-transfer, broken swap path in `_handleFees`, hook module interplay | M | M | Fork exact token runtime; require receipt; preflight tokenRewards registered; abort if call fails | L–M |

**Worst-case loss:** top token max gross $0.0383; gas cost ~$0.0070 + L1 data fee <$0.002 + bridge/funding ~$0.015–$0.031 => worst-case loss if attack tx reverts or cannot exit = gas + funding ≈ **$0.02–$0.04** per attempt (plus if bridging 0.005–0.01 ETH, the bridged ETH remains yours on Base, not lost). Aggregating 203 tokens in separate txs worst-case gas ~$1.41 against $0.419 gross = **~$1 loss**. No borrow/locked collateral. Worst-case if preloading wrong amount is a revert (atomic, only gas).

## 9. Execution package

- Files: `broadcast/README.md` (exact commands, env names only, addresses, abort conditions, explorer links, private route), `broadcast/submit.sh` (dry-run default; chain-id 8453 guard; broadcast requires `CONFIRM_BROADCAST=YES` + env `PRIVATE_KEY` + optional `PRIVATE_RPC_URL`; warns NO-GO), `broadcast/run.sh` (wrapper), `broadcast/Exploit.s.sol` (guarded Foundry script: preflight target/code, deploy `H13Attacker`, preload TAKE, collect, sweep WETH/token; reads PRIVATE_KEY/RPC_URL from env; no key in CLI), `broadcast/unsigned_txs.json`, `broadcast/foundry.toml`.
- Exact commands: `cd execution-campaign/reports/EX-359-clanker-lp-locker-fee-theft/broadcast && set -a; . ../../../../.env; set +a && export RPC_URL="https://base-rpc.publicnode.com" TARGET_TOKEN="0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07" PRELOAD_WETH=24551312670012 PRELOAD_TOKEN=0 && ./submit.sh --dry-run`. Expected output: Foundry simulation only (no tx sent), preflight code checks, attacker deployment/call/sweep; txs succeed at fork reproducing 24,551,312,670,012 wei WETH gain; gas ~751k. Captured fork evidence logs in `evidence/fork_fresh_top_token_WETH_attack.log` and `fork_fresh_BUNKER_pending_probe.log`.
- Preflight/abort: chain id 8453; old locker code exists/hash unchanged; `TARGET_TOKEN` set and registered; pending fee value > gas + bridge; preload <= pending; leave dust for `_handleFees`; broadcast requires explicit env confirmation and private RPC; any revert rolls back atomically.
- Private-mempool submission command: set `PRIVATE_RPC_URL` to your own Base sequencer-forwarding/private endpoint and run `CONFIRM_BROADCAST=YES ./submit.sh --broadcast` (not recommended; verdict NO-GO). Never submit via public shared RPC.
- Rollback/exit plan: attack is atomic; if deployment or `attack` reverts, only gas spent and `H13Attacker` not deployed (or if deployed, no funds); if attack succeeds, `sweep` transfers WETH/token to owner immediately; no approvals/positions left. If `sweep` fails due token weirdness, owner can call `sweep` again from same owner address.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Live pending value is far below $5:** at fresh pin 77,059,838, BUNKER pending = 0 (4.045M BUNKER at dossier pin was collected by next swap); 325 active-token scan: 203 nonzero, aggregate $0.41949 spot; top single token = 0.0000247993 WETH ($0.038262), fork-realized gross $0.037878; 60 older tokens sample all 0; partial 3,114-token scan lower bound $0.0615 before rate-limits. Even ignoring gas/bridge, total known gross $0.42 < $5.
2. **After all-in costs it is negative or ~$0.015:** top token gas 751,390 at 0.006000585 gwei = $0.006956 L2 plus L1 fee, plus ETH bridge funding ~$0.015–$0.031 (0.2% on $7.7–$15.4) => net ≈$0.00–$0.015; aggregate 203 separate txs gas ~$1.41 > $0.419. No real exit/market issue for WETH top, but value is dust.
3. **No repeatable/time-accruing stream:** legacy hook auto-collects at the start of the next swap; pending fees are not a locked/staked accrual, and no attacker position/loop exists. Waiting causes recipients to get fees, not attacker; cumulative stream cannot reach $5 after gas/bridge (gross active aggregate $0.419, per-tx gas dominates).
4. The mechanism itself is real (permissionless old locker + shared PositionManager delta), but exploitability is purely timing/MEV for tiny amounts; dossier's "~$3.73+ per extraction repeatable" is based on the stale BUNKER pin state which no longer exists at fresh pin.

What would flip to verdict: a live old-locker token with pending LP fee > gas + bridge + $5 (i.e., >~$5.05 at current costs) — e.g., a large new swap on an old-locker pool followed by back-run before hook collection, with pending WETH/token value ≥$5; then single-tx attack could be GO `executable_within_budget` (principal dust, gas <$500). Also if an accumulation bug/stream existed or old locker ownership/allowlist changed to create a large pending balance. Residual caveats: exact L1 data fee not measured (small <$0.002; cannot change <$5); 3,114-token full scan rate-limited (partial lower bound + 325 active reliable + 60 old zero; any unseen older token with >$5 pending would flip — not observed); Arc/precompile not relevant to Base.

## 11. Evidence index

- `evidence/base_pinned_block.json` — Base block 77,059,838 header/hash/timestamp/gas.
- `evidence/base_code_hashes.json` — raw code/size/keccak for old/new locker, factory, FeeLocker, BUNKER token/hook, PositionManager, PoolManager, WETH, StateView, Universal Router, Permit2.
- `evidence/bunker_live_state.json` — raw `tokenRewards`, owner/liquidity, StateView fee growth/position info and exact pending formula at fresh pin (0) and dossier pin (4,045,841.541967855326390380 BUNKER).
- `evidence/clanker_pending_scan_325_active_tokens.json` — exact pending scan for 325 active tokens in blocks 76.5M–77.059M: 203 nonzero, aggregate $0.41949; top token 0x51FF pending 0.0000247993 WETH.
- `evidence/clanker_calculations.json` — arithmetic, gas, funding, aggregate net, repeatability, ETH price.
- `evidence/base_eth_usd_chainlink.json` — Chainlink ETH/USD at pin ($1542.85486348).
- `evidence/base_gas_price.json` / `base_pinned_block.json` — gas price 6,000,585 wei, base fee 5,000,000 wei.
- `evidence/fork_fresh_BUNKER_pending_probe.log` — fork at 77,059,838: control/attack deltas 0, old locker balances dust.
- `evidence/fork_fresh_top_token_WETH_attack.log` — fork attack on top pending token: gain 24,551,312,670,012 wei WETH, gas 751,390.
- `evidence/old_token_sample_60.json` — 60 older old-locker tokens all valid, pending0=pending1=0.
- `evidence/base_cross_chain_quotes.json` — live Relay ETH→Base / Base WETH→ETH quotes.
- `evidence/broadcast_dry_run.log` — captured Clanker dry-run/compile output (no tx sent; if present — see broadcast test).
- **UNVERIFIED blockers:** (1) exact Base L1 data fee in wei for the attack tx (estimated <$0.002; cannot flip <$5); (2) full historical token enumeration before block 64,000,000 unavailable on free archive RPC (60-token sample all zero; 325 active + partial 3,114 history-window scan cover live value; unseen dormant token with >$5 pending is the only flip risk); (3) dust Relay bridge minimum/policy for <$0.05; (4) DEX exit slippage for token-denominated pending fees not individually fork-swapped (their spot values are ≤$0.01 each and only lower realizable value).
