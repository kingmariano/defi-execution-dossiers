# EX-48 — Boxa V1 — Elysium

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:06:42Z / Elysium block 29117106
**Dossier:** `extractables/executable_now/EX-48-boxa-v1-holder-rewards.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The exploit is real, atomic, permissionless and live.** At Elysium chainId 99901 block **29117106** the Boxa own-PoolManager hooks (`BoxaV4Hook 0xBCc1…`, `BoxaV4PairsHook 0xB3E2…`, `BoxaV4MemePairsHook 0xD2F8…`) and the official-PM sibling `BoxaUniHookV1 0x00c0…` have permissionless `releaseHolderRewards(bytes32)` with no `isUnlocked` guard; launched tokens exclude the PoolManager from `earningSupply()`. One `PoolManager.unlock` → `take(token, attacker, pmBalance)` → `releaseHolderRewards` → return/settle → `claimRewards` captures holder rewards atomically with zero role/capital beyond gas.
- **We confirmed it on a current fork for 124 pools and negative controls:** 123/124 own-PM calls succeed in one tx (23,272,974 gas) paying **native HYPE 43,340,492,703,677,163 wei + wNVDAx 16,754,096,007,944,677 wei + KNTQ 2,270,862,027,954,580 wei + BOXA 2,481,593,065,884,650,738 wei**; the 124th is `BoxaUniHookV1` on the official PM, separately fork-proven to pay **23,583,691,654,792 wei HYPE**. Negative controls pass: without `take` → 0 credit; take without release → 0 credit; direct release by non-holder → 0; fixed hooks V2gen/V3/V4 revert when unlocked.
- **Dossier undercounted by missing Pairs/Meme/Uni pools and misread payout currencies; complete gross value is ~$5.38, still below $5 net.** Full current extractable value = **0.0836916583 HYPE-equivalent = $5.379** at Hyperliquid HYPE $64.2735 (or $5.421 at Opsis $64.7715): V4 HYPE $2.43; Pairs native HYPE $0.378; Pairs wNVDAx 0.016754 wNVDAx ≈ $2.59 (valued at 2.406 HYPE/wNVDAx); Meme BDX pool pays **2.481593 BOXA** (~$0.00013, **not HYPE**); BoxaUniHookV1 PRATA pays 0.00002358 HYPE ($0.0015); KNTQ dust. Gas for all pools $0.75 (optimized top-57 ~$0.34) leaves at most **$4.94** on-chain before wNVDAx exit/slippage, Elysium 2% exit and HyperEVM→ETH bridge; all-in estimate **$3.92**. **NO-GO** under the $5 threshold.
- The dossier's $1.27 was only WORTH at $66/HYPE; its partial scan (1,200 of 5,742 calls) found 0.03853 HYPE (~$2.54) and missed the 823 active Pairs pools (52 nonzero), the entire Meme pool, and the BoxaUniHookV1 sibling. Even so, the complete total is not enough after costs. No repeatable loop: pools are inactive (`vol24Hype=0`, pending unchanged since the dossier pin) and no new trading fees are accruing.

## 1. Dossier re-derivation against live state

### Chain / deployment / code
- Chain: Elysium chainId **99901** (Arbitrum Orbit L3 settling on HyperEVM 999), native gas **HYPE** (18 decimals). Pinned block **29117106**: hash `0x4b64c0cf2b299758cc8c56fdfb62b98ff1630d2ca29fe1b72ac5fc2f57590987`, timestamp 1797901602 = **2026-12-22T01:06:42Z**, L1 block `0x34030c6`, base fee **500,500,000 wei (0.5005 gwei)**. Latest observed: block **29129727** (2026-12-22T01:41:11Z), chain live.
- Code hashes at pin match dossier exactly for Boxa hooks/PM (keccak256 of `eth_getCode`; evidence `pinned_header_and_codehash.json`):
  - Boxa own `PoolManager 0x06C63714fBf1F5753017123E2fcfdEDE4540B2c4`: 24,009 B, `0x7d6d330e9684ed9645780f0909ef4b9f0fbfcca00dd8bc0b8c8b9cadb834b59f`.
  - `BoxaV4Hook 0xBCc1f22D137C1D98DFa5548E4d4261D7AeE06acC`: 9,975 B, `0x210aad55bc3dee165cb7855e5e08c4466e66640d9f73ad25a758d430929954c2` (matches dossier).
  - `BoxaV4PairsHook 0xB3E25cDF4a2F42e7F37Ab3ae43bFb90eE8052acc`: 10,313 B, `0x8241dd658e717e009a89c23d6365a209f3e23d46dc64ef2ad32f6edb6b8ad7c3` (matches dossier).
  - `BoxaV4MemePairsHook 0xD2F8e16ba85e9d160724e893b3ebce53d00e6Acc`: 10,313 B, `0x254a009a9d1cfba2d31faa5e46b4dfbc3322fda0d593658e9cd87da31c1c15f8` (matches dossier).
  - Official Uni v4 PoolManager `0xe2e105d3f7209a9da11f83ccf3e7398a753823f1`: 24,009 B, `0xbb5fb2091cfd38e71f56d14a2b6b5e71a22ac2b8e5881faa422ccf92b40df7a1`.
  - `BoxaUniHookV1 0x00c002cdae688f39a90cf2ad74c59421c9502acc`: 13,335 B, `0x1d27e76e5d5d09ce30d09b9ee4eed615751ed29f45de3b0fe2e78aeb402a69fd` (same decompiled no-guard release; official PM sibling).
  - Fixed hooks: V2gen `0x10f11002…` (`0x703e6093…`), V3 `0x22d63856…` (`0x2da607fc…`), audited V2 `0x5125be17…` (`0x47aec285…`) all check official PM unlocked state in `releaseHolderRewards` and revert when unlocked (decompiled `hook_uni_v2/v3/v4`; `staticcall` to official PM then revert path).
- No upgrade/pause entry point exists; hooks/PM bytecode immutable and identical at pin/latest.

### Exact bug path (verified by fork traces)
1. `PoolManager.unlock(data)` calls attacker contract `unlockCallback`; PoolManager is unlocked and accounting is flash-accounted.
2. Attacker takes **the entire PoolManager balance of launched token T**: `PM.take(T, attacker, T.balanceOf(PM))`. Launched token's `earns(PM)==false`; moving PM's tokens to attacker increases `earningSupply()` from its pre-unlock value (often 0 or small) to nearly total supply (e.g., WORTH 46,595,921,971,885,436,704,006,482 → 999,999,999,999,999,999,999,998,174; BDX 0 → 999,997,715,422,974,583,883,315,755).
3. Attacker calls permissionless `hook.releaseHolderRewards(poolId)`. Hook reads pending holder reward slot `mapping slot 4` (V4/Pairs/Meme) or slot 7 (BoxaUniHookV1), zeroes it, and calls `token.distribute(pending)`. Token implementation requires `earningSupply >= 1e18` and updates `magnifiedDividendPerShare += pending * 2^128 / earningSupply`; attacker holds ~95–100% of earningSupply while unlocked, so `rewardsOf(attacker)` receives ~95–100% of pending.
4. Attacker returns T to PM, `sync`, `settle`; flash delta zero.
5. After unlock, attacker calls `hook.claimRewards(T, attacker)`, which invokes `token.withdraw(attacker)` (credits T-units as ERC-6909 claim in PoolManager) and `PM.take(currency0, attacker, credit)` paying **currency0 of the pool**:
   - V4 hook pools: `currency0 = address(0)` native HYPE (confirmed WORTH/ETHEL fork gain == credit).
   - Pairs/Meme pools: `currency0` is the paired base token, not necessarily HYPE: e.g., BDX Meme pool pays **BOXA** (2.481593065884650738 BOXA, confirmed fork); many Pairs pools pay **wNVDAx** or **KNTQ**; only Pairs pools whose token0 is address(0) pay HYPE.
   - BoxaUniHookV1 pool PRATA on official PM pays native HYPE (fork-confirmed 23,583,691,654,792 wei).

### Live state / complete scan (post-dossier, pin 29117106)
- **Complete pool coverage:**
  - V4 hook 0xBCc1: 1,915 launch pools enumerated from 1,915 `0x719e98…` launch events (also = 1,915 PoolManager `Initialize` logs with hook 0xBCc1). 70 non-zero pending; captured HYPE total **0.0375053858**.
  - Pairs hook 0xB3E2: 43,439 pools from own-PM Initialize logs; all 16,355 `0xc9a001…` swap-hook events scanned → 823 active pools; 52 non-zero pending; captured **0.0058351069 native HYPE + 0.0167540960 wNVDAx + 0.0022708620 KNTQ**.
  - Meme hook 0xD2F8: 50 pools; 1 non-zero (`0xd47a3c…`, BDX): pending **2.481593065884650739** in currency0 **BOXA**; captured 100% (earningSupply 0 → PM balance) = **2.481593065884650738 BOXA**.
  - BoxaUniHookV1 0x00c0 on official PM: 657 pools; 1 non-zero (`0x1db7e5…`, PRATA): pending **23,583,691,654,793 wei**, captured **23,583,691,654,792 wei HYPE** at fork (1 wei rounding).
- **Top targets (full lists in `evidence/pending_scan_*.json`, fork output in `evidence/fork_all_124_targets.log`):** WORTH pending 20,307,201,564,806,229 → credit **19,360,968,785,225,168 wei HYPE**; ARC pending 10,582,069,787,986,592 → credit **10,450,486,801,345,760**; ETHEL 212,961,980,400,731 → **167,465,911,706,997**; BDX 2,481,593,065,884,650,739 → **2,481,593,065,884,650,738 BOXA**; top wNVDAx Pairs pools ECAT 6,518,400,000,000,000→6,518,400,000,000,000 wNVDAx, ELYSI 2,860,063,373,073,870, CPU 2,619,621,447,863,916, NVDAE 1,566,720,000,000,000, NVDAE/SI/etc total 0.016754096 wNVDAx; native Pairs top ELYSICHU 0.0004704 HYPE, ANUSES 0.0004424, BLOSH 0.00036, POKEMON 0.0003564, etc.
- **Fork reproduction (Foundry 1.10.1, pin 29117106):**
  - `forge test --fork-url https://rpc.elysium.kinetiq.xyz --fork-block-number 29117106 --match-contract BoxaVerifyTest -vv` → **6 passed** (WORTH/ETHEL HYPE gain = credit; BDX credit/BOXA gain exact; PRATA on official PM; 3 negative controls).
  - `... --match-contract BoxaAllTest -vv` → **PASS** for 123/124 own-PM targets in one call (1 expected failure was UNI_V1 because the loop used own PM 0x06C6 instead of official PM; separately fixed and proven in BoxaVerifyTest): **native HYPE gained 43,340,492,703,677,163 wei**, **wNVDAx 16,754,096,007,944,677**, **BOXA 2,481,593,065,884,650,738**, **KNTQ 2,270,862,027,954,580**, gas **23,272,974**.
  - Negative controls (`BoxaVerifyTest`): no `take` → credit 0, gain 0; `take` without `release` → credit 0, gain 0; direct `releaseHolderRewards` by non-holder EOA → attacker rewards 0; PM token balances return to pre-unlock value, attacker token balance after attack 0.
- Pending rewards are **unchanged from the dossier pin** for WORTH (20,307,201,564,806,229) and ETHEL (212,961,980,400,731); Opsis `vol24_hype=0`; no new fees accruing.

### Difference table (dossier vs live pin 29117106)

| Item | Dossier said | Live observation | Difference |
|---|---:|---:|---|
| Chain/block pin | Elysium 99901 / 28913000 | 29117106 / 2026-12-22T01:06:42Z | +204,106 blocks (~? hours; chain live); code hashes unchanged |
| Hooks code hashes | 0x210aad55 / 0x8241dd / 0x254a00 | Same | Exact match |
| WORTH pending / credit | 20,307,201,564,806,229 / 19,360,968,785,225,168 | Same; fork gain same | Exact match |
| ETHEL pending / credit | 212,961,980,400,731 / 167,465,911,706,997 | Same; fork gain same | Exact match |
| ETHEL capture ratio | 78.64% | 167,465,911,706,997 / 212,961,980,400,731 = 78.636% | Match |
| Aggregate scan | Partial 1,200-successful of 5,742 calls: 69 pairs, **0.038531 HYPE ($2.54)** | Complete: 124 nonzero pools, gross **0.083692 HYPE-eq ($5.379)** | Dossier missed Pairs active pools, Meme pool, BoxaUniHookV1; also treated all pending as HYPE |
| Pairs/Meme payout asset | implied all HYPE / “same V1 code” | Pairs/Meme `claimRewards` pays **currency0**: native HYPE only when token0=0; wNVDAx/KNTQ/BOXA otherwise | **Dossier currency error**: MEME giant pending 2.481593 is BOXA (~$0.00013), not HYPE; Pairs 0.012386 pending wNVDAx ~$2.6 at mark |
| BoxaUniHookV1 0x00c0 | Not scanned/proven; dossier says check earlier V1-family | Live vulnerable on official PM 0xe2e1; 657 pools; 1 nonzero PRATA; 23,583,691,654,792 HYPE credit | New sibling verified on fork |
| Fixed hooks V2gen/V3/V4 | Fixed per SolidProof | Decompiled `releaseHolderRewards` checks official PM unlocked state and reverts when unlocked | Confirmed fixed; no exploit |
| `claimRewards` gas/credit test | 260,799 gas per pool, credit == HYPE gain for WORTH | Fork: single WORTH+ETHEL wrapper 1.07M gas including deploy; all 124 calls 23.27M gas (~188k avg); gain == credit for native pools | Match directionally |
| Maturity/lock | atomic; no role/capital | Atomic single tx, no lock | Match |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Elysium:** Ethereum → HyperEVM (chain 999) via **Relay/Symbiosis** (step.exchange live example: 0.7073 ETH ($1,000) → 16.25 HYPE, fee ~$4.62 ≈0.46%, ~2s; fallbacks LiFi, deBridge, Symbiosis, or Hyperliquid bridge); then **official Elysium Inbox `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff`** on HyperEVM, `depositEth()` payable, **1–3 minutes**, no Synthra fee, user pays HyperEVM gas + retryable submission (retryable valid 7 days; credit same address for EOA; contracts get aliased address; do not withdraw from CEX directly). Source: Synthra docs `docs.synthra.org/docs/hype-bridge`, Elysa bridge.
- **Gas-token acquisition:** HYPE is native gas on both HyperEVM and Elysium. Need ~0.012 HYPE (~$0.75) for all-pool gas (or ~0.006 HYPE/$0.38 for top-57) plus buffer; fund by swapping ETH→HYPE on HyperEVM via Relay, then Inbox deposit; practical minimum bridge amount may be ~$0.5–$2; exact minimum is route-dependent (UNVERIFIED).
- **Elysium → ETH:**
  - **Instant (Synthra `ElysiumExitGateway 0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638`, `exit(recipient, true, gross)`)**: **2% fee**, min **0.01 HYPE**, max **3 HYPE per exit**, rolling **10 HYPE/24h** reserve limits, **~1 minute** to HyperEVM reserve `0x18a70381030a90A46c8B8E4363d2732545827945`. Contracts are **not audited**, 1-of-1 ISM validator; reserve shortfall records owed at regular pricing. Our ~0.08 HYPE profit is within limits.
  - **Regular (official Orbit withdrawal)**: `ArbSys` precompile `0x…0064` `withdrawEth`, challenge **483,840 HyperEVM blocks (~5.6 days)**, execute via Outbox `0xec6b106d…` on HyperEVM (Synthra regular fee 0.3% or direct official); permissionless keeper/anyone can execute; fallback if reserve paused/short.
  - **HyperEVM → Ethereum**: swap/bridge HYPE to ETH via Symbiosis/Relay (step.exchange HYPE→ETH: 44s, fee ~$0.64 on $100; ~0.64%); fallback Hyperliquid L1: transfer HYPE HyperEVM→HyperCore, sell to USDC, withdraw USDC to Arbitrum ($1 flat) then bridge to Ethereum; fallback CEX.
- **Net after all cross-chain costs:** gross value $5.379; on-chain gas $0.748 (all pools) or $0.344 (top57); wNVDAx exit haircut ~5% ($0.130); Elysium instant exit 2% (~$0.096); HyperEVM→ETH bridge/funding ~$0.8; **all-in ≈ $3.92**. Even excluding exit/bridge, optimal on-chain net is **≤$4.94** at pin. Full route JSON: `evidence/bridge_mempool_siblings.json`.

## 3. Private mempool / front-running

- **Elysium has no public mempool.** Single sequencer accepts transactions directly and orders by priority fee within each block, with no privileged lanes (per Elysium launch docs/Chainstack/QuickNode/elyscreener; Timeboost planned). There is **no Flashbots/MEV Blocker/private relay**; no non-EVM endpoint.
- **Mitigation:** deploy and execute atomically in **one type-2 contract-creation transaction** (`BoxaClaimer` constructor does all 57 attacks and forwards proceeds). There is no pending tx visibility; a copycat cannot front-run a deployment that isn't public. Submit directly to the sequencer RPC with a priority fee (`maxPriorityFeePerGas` >0, e.g., 0.1 gwei) if racing; do not split approval/attack into separate txs.
- **Copycat analysis:** Any external actor could also call `unlock`/`take`/`releaseHolderRewards`/`claimRewards`; the pending amount is one-shot and shared if multiple actors race in the same block/state (first release zeroes pending slot). Because extraction is atomic and pending is only $5.38 gross, copycat risk is low–medium; the private mempool + single-tx `BoxaRunner`/`BoxaClaimer` wrapper removes the usual front-run window. If a competitor lands first, subsequent calls see zero pending (our contract skips claim if `rewardsOf==0`; deploy could still succeed with less gain; user should verify recipient balance/receipt logs after broadcast).
- **Contract-call semantics:** the attacker must be a contract so `take` and `releaseHolderRewards` occur with contract balance; `tx.origin` has no restriction here. No `msg.sender == tx.origin` guard exists; hook release is open.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount | Fee | Feasible? | Proof / reason |
|---|---|---|---|---|
| Atomic flashloan of launched token from Aave/Balancer/Uniswap | No external lender has near-total supply | — | **Unnecessary / impractical** | Token supply is ~99.999% held by PoolManager; cannot borrow it externally. The exploit gets the same effect for free by `PM.take` of PM's own balance inside `unlock` (v4 flash accounting, settled back before unlock ends). |
| Acquisition-only flashloan (borrow token to inflate earningSupply) | None needed | 0 | **Not needed** | PM token balance is taken with zero fee; no external borrow. |
| LP/receipt token flashloan | No LP involved | — | **N/A** | Holder-reward token accounting only; no LP/receipt token. |
| Collateralized loop | None | — | **N/A** | No principal/loop; one-shot pending release; gas only. |
| Non-atomic substitute | — | — | **N/A** | Attack is already atomic; 1 tx, no lock. |
| v4 PoolManager `unlock/take` as free flash custody | Boxa own PM 0x06C6 (and official PM 0xE2e1 for UniV1) | **0** | **Feasible — proven** | Fork `BoxaVerifyTest` and `BoxaAllTest`: take/release/return/settle inside one unlock; PM balance returns unchanged; attacker token balance 0 after; credit persists and `claimRewards` pays native HYPE / currency0. |

**Verdict:** No external flashloan is needed or useful; the v4 `unlock/take` primitive is free flash custody and is the core exploit. `flashloan_feasible` = false in the sense of external providers; fee = $0; gas-only.

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain gas only. Measured all-124-pool extraction 23,272,974 gas × 0.5 gwei = **0.011636 HYPE = $0.748** at HYPE $64.2735; optimized 57-pool subset ~10.7M gas = **0.00535 HYPE = $0.344**; plus contract deployment/creation overhead (~1M–1.5M gas, ~$0.05–$0.10). Funding across chains: need ~0.01–0.02 HYPE on Elysium (~$0.7–$1.3) + bridge/quote cost (~$0.5–$2); still **far below $500** (min capital ~$1–$3 all-in, `min_capital_usd` ≈ 0.75–1.0 on-chain; no principal at risk). Fits $500 budget easily, but profit <$5.
- **Loopability:** **not loopable** at current state. Pending holder rewards are one-shot per pool and are zeroed by `releaseHolderRewards`; all 124 nonzero pools' pending was static/unchanged from dossier pin and Opsis `vol24_hype=0`, `swaps24=0`. New pending would require organic trading fees/volume; attacker cannot profitably manufacture them by self-trading (paying swap fees to capture ~95% back is negative). No rewards stream to farm after claim; no decay curve; stop condition = all nonzero pending released. Any future trades create new tiny pending that can be claimed again (watch for volume), but none now. Binding constraint = total live pending value ($5.38 gross), not capital/lock.

## 6. Maximum profit and siblings

- **Maximum extractable value at pin (all 124 pools, fork-measured captured amounts):**
  - Native HYPE own-PM: **43,340,492,703,677,163 wei HYPE** (V4 0.0375053858 + Pairs native 0.0058351069)
  - BoxaUniHookV1 PRATA: **23,583,691,654,792 wei HYPE**
  - wNVDAx (Pairs): **16,754,096,007,944,677 wei** = 0.016754096 wNVDAx × 2.406462 HYPE = **0.0403181 HYPE-eq**
  - KNTQ (Pairs): **2,270,862,027,954,580 wei** × 0.003314159 HYPE = **0.000007526 HYPE-eq**
  - BOXA (Meme): **2,481,593,065,884,650,738 wei** × 7.868755e-7 HYPE = **0.000001953 HYPE-eq**
  - Total `0.0836916583 HYPE` × $64.2735 = **$5.379** gross; × $64.7715 (Opsis) = **$5.421**.
  - Costs: all-pool gas **$0.748** → on-chain net **$4.631**; optimized top-57 subset gross 0.08226337 HYPE ($5.287) − gas 0.005349 HYPE ($0.344) = **$4.943** before exit/slippage. With wNVDAx 5% haircut ($0.130), Elysium instant exit 2% ($0.096) and HyperEVM bridge estimate ($0.80) → **$3.918 all-in**. Even if HYPE were $64.77 and exit/bridge were free, optimized on-chain net is **$4.98 < $5**.
- **Live exit liquidity / capped value:** wNVDAx is the second largest component ($2.59 at Opsis mark). Its Opsis market pool `0x9f6256b3…` has **liquidity()=0**, token balances 11,238/11,196 wei; price 2.406462 HYPE/wNVDAx comes from that empty pool's slot0. Real V3 pools: `0x306408f9…` (fee 2%, liquidity 8.973e18, balances 0.5771 wNVDAx / 0.1593 WHYPE) and `0x8c2827a0…` (fee 1%, liquidity 2.98e18, balances 0.1426 wNVDAx / 0.1138 WHYPE). Selling 0.016754 wNVDAx is ~2.9% of pool 0x306408 token balance (or 11.7% of 0x8c2827), so realistic exit is below mark (we conservatively applied 5% haircut; exact swap not fork-simulated — UNVERIFIED). `evidence/exit_liquidity.json`.
- **Sibling / duplicate table:**

| Target / sibling | Chain | Address / identifier | TVL or liquidity | Estimated extractable (pin) | Status / evidence |
|---|---|---|---:|---:|---|
| BoxaV4Hook 0xBCc1 (1,915 launch pools; 70 nonzero) | Elysium 99901 | `0xBCc1f22D137C1D98DFa5548E4d4261D7AeE06acC` | PM balances ~95–99.99% of token supply; no protocol TVL needed | **0.037505 HYPE = $2.43** | Live vulnerable; WORTH/ETHEL fork-verified; native HYPE currency0 |
| BoxaV4PairsHook 0xB3E2 (43,439 pools; 823 with swaps; 52 nonzero) | Elysium | `0xB3E25cDF4a2F42e7F37Ab3ae43bFb90eE8052acc` | 23 native + 29 token0 (wNVDAx/KNTQ) pools | **0.005835 native HYPE ($0.378) + 0.016754 wNVDAx ($2.59 at mark) + 0.002271 KNTQ ($0.0005)** | Live vulnerable; currency0 payouts; fork all-tests passed; wNVDAx thin exit |
| BoxaV4MemePairsHook 0xD2F8 (50 pools; 1 nonzero) | Elysium | `0xD2F8e16ba85e9d160724e893b3ebce53d00e6Acc`; pool `0xd47a3c17…` (BDX) | PM holds 999,997,715.4229746 of 1B BDX; earningSupply 0→PM bal | **2.481593 BOXA = $0.00013** (NOT HYPE) | Live vulnerable but payout currency BOXA; fork-confirmed `BOXA_gain==credit` |
| BoxaUniHookV1 official PM 0xe2e1 (657 pools; 1 nonzero) | Elysium | `0x00c002cdae688f39a90cf2ad74c59421c9502acc`; pool `0x1db7e5ac…` PRATA | PRATA PM balance ~1e27 | **0.00002358 HYPE = $0.0015** | Live vulnerable via official PM unlock/take; fork-confirmed |
| BoxaUniHookV2gen / V3 / audited V2 | Elysium | `0x10f11002…`, `0x22d63856…`, `0x5125be17…` | n/a | $0 | Fixed: release checks official PM unlocked state and reverts; no exploit |
| Boxa V3 family (104 tokens) / other chains | Elysium only | V3 factory `0xd5a7c1…` | unknown | $0 | Different V3 AMM; no releaseHolderRewards/earningSupply pair; DefiLlama Boxa single chain |
| Other campaign EX overlap | — | EX-48 is the only Boxa dossier; README/repo grep no other Boxa entry | — | — | No duplicate/overlap |

- **Arithmetic shown:** `0.0375053858 + 0.0058351069 + 0.0000235837 + 0.0167540960×2.4064624684 + 0.0022708620×0.0033141594 + 2.4815930659×0.0000007868876 = 0.0836916583 HYPE`. `×64.2735 = $5.37916`. `23,272,974 gas × 0.5 gwei = 0.011636487 HYPE = $0.74792`. Optimized 57 pools: gross 0.0822633725 HYPE ($5.2873) − 10,698,061 gas (0.0053490303 HYPE = $0.34380) = $4.9435.
- **Where dossier wrong:** (1) partial scan only 1,200/5,742 successful calls; missed all 657 BoxaUniHookV1 pools and 823 active Pairs pools (plus Meme pool) — incomplete aggregate 0.038531 HYPE ($2.54) vs complete 0.083692 HYPE-eq ($5.379); (2) treated all hooks' pending as native HYPE; actual Pairs/Meme pay currency0 (wNVDAx/KNTQ/BOXA), Meme giant 2.4816 is BOXA not HYPE; (3) dossier $1.27 for WORTH alone matches (0.019361 HYPE × $66), but whole protocol gross is only ~$5.38 before costs; (4) dossier said no code change; verified; (5) dossier didn't note wNVDAx mark comes from zero-liquidity pool; exit haircut needed.

## 7. Timing, locks and maturity

- **No gate/trigger/wait:** exploit is atomic single tx; no oracle/epoch/keeper/victim/role; current pending already accumulated and static; release is permissionless now.
- **Maturity/lock:** 0 days; profit is liquid HYPE/wNVDAx/KNTQ/BOXA on Elysium immediately. Only cross-chain exit: instant Synthra ~1 min (2%), or canonical Orbit withdrawal challenge **483,840 HyperEVM blocks (~5.6 days)**.
- **Dated calendar (UTC):**
  - T0 = **2026-12-22T01:06:42Z** pin. Funding: Ethereum→HyperEVM swap ~2s, Inbox deposit HyperEVM→Elysium ~1–3 min; on-chain attack 1 tx ~seconds.
  - T0+~2–5 min: attack + claim complete; proceeds at recipient (0.0419 HYPE native for top57 + 0.01675 wNVDAx; if all pools 0.04334 HYPE + wNVDAx + dust).
  - T0+~1 min after attack: Synthra instant exit to HyperEVM reserve (2% fee; min 0.01 HYPE; cap 3 HYPE/exit; 10 HYPE/24h); then HyperEVM→ETH ~44s–2 min via Symbiosis/Relay (total ~3–5 min to ETH).
  - Fallback if using canonical Orbit withdrawal: challenge ends ~**2026-12-27T15:30Z** (T0+5.6d) and requires proof/outbox execution on HyperEVM; then HyperEVM→ETH.
  - No reward stream; pending static; no decay curve/next epoch (unlike farming vaults).
- **Why not wait for more pending?** Pools have `vol24_hype=0`, `swaps24=0`; no new trading fees appear; pending is static from dossier pin to current pin (WORTH/ETHEL unchanged exactly). No permissionless way to manufacture pending without self-paying swap fees (negative).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hook/token immutable, no upgrade; `releaseHolderRewards` could be fixed only by new deployment | L | H | Verified codehash/bytecode at pin/latest; execute promptly; atomic tx | If protocol deploys new tokens nobody uses V1; existing hooks immutable |
| Smart contract: token `distribute` returns false if `earningSupply<1e18` or weird token decimals; custom token edge | L | M | Fork-tested 123/124 own PM + PRATA; scan filters captured ratio >0; claim only if credit>0 | Some dust pools skip/claim revert; atomic constructor reverts if any target fails |
| Market: HYPE price falls; wNVDAx price/exit liquidity collapses (mark pool has 0 liquidity; real pools thin) | H | H | Value HYPE at live mark; apply 5% wNVDAx haircut; could skip wNVDAx if exit < threshold; realize quickly | wNVDAx $2.59 component may fetch less; still cannot lift net above $5 |
| Market: pending already claimed by someone else between scan and execution (one-shot) | M | H | Re-scan `storage slot 4` immediately before send; atomic constructor; preflight pending check | If claimed, credit drops; tx may revert or yield less (no principal at risk) |
| Execution: gas price spike; Elysium base fee 0.5 gwei × 23M gas | L–M | M | Optimize to top57 (~10.7M gas), set maxFee cap, check estimate; gas currently 0.5 gwei | Higher gas can push net below current $4.9; already below $5 |
| Execution: RPC failure/revert; deployment constructor reverts on any target (all-or-nothing) | M | M | Dry-run `forge script` before send; verify codehashes; use try/catch or top57 tested subset | Lost gas only (~$0.4–0.8), no principal |
| MEV/front-running: copycat claims pending first; Elysium no public mempool; priority fee ordering | M | H | Single atomic constructor tx; submit directly with priority tip; no split txs; min-gain check | Competitor could land same block; shared/zero pending |
| Bridge: Synthra instant exit unaudited, 1-of-1 validator, reserve caps (3 HYPE/exit, 10 HYPE/24h), pause risk; canonical 5.6 days | M | H | Amounts within reserve limits; fallback regular exit 0.3% / official Orbit withdrawal + Outbox; keep HYPE on Elysium if concerned | If reserve paused/short, funds delayed ~5.6 days; validator forge risk up to reserve limits |
| Regulatory/legal: token launchpad assets, claim of holder rewards; no KYC; securities classification of tokens | L | L | No fiat on-ramp or securities offering by attacker; exploit is protocol accounting; report not legal advice | Low |
| Counterparty: Boxa team/launchpad admin; PoolManager immutable; Elysium sequencer liveness; Synthra validator/timelock | M | M | Immutable own-PM/hook code; no admin function in path; monitor release state; exit via official fallback | Sequencer outage/censorship or bridge partner risk |

- **Worst-case loss:** no principal is at risk; worst case is gas for the atomic deployment/attack (~0.006–0.012 HYPE = **$0.34–$0.75** all pools) + cross-chain funding/return fees (~$0.5–$2) if the attack yields zero or is front-run; total worst-case loss ≈ **$1–$3**, vs max gross $5.38. If using account abstraction/extra txs, add gas. No liquidation/borrow exposure.

## 9. Execution package

- Files in `broadcast/`: `README.md` (exact commands/env names/addresses/expected output/aborts/explorer/bridges/private mempool), `run.sh` (chain-id check 99901, sender print, dry-run default, `CONFIRM_BROADCAST=YES` gate), `submit.sh`, `foundry.toml`, `script/BoxaClaimer.sol` (`BoxaClaimer` attacker contract + `BoxaRunner` single-tx wrapper; constructor deploys already-code-existing BoxaClaimer then calls attackMany atomically; forwards currency0/HYPE to recipient; skips claim if credit 0), `script/Claim.s.sol` (Foundry script reading `PRIVATE_KEY`, `RECIPIENT`; preflight chainid + exact codehashes of PM + 3 hooks; `vm.startBroadcast(pk)` deploys BoxaRunner with 57 optimal targets), `targets.json` (57 optimal pools), `unsigned_txs.json` (unsigned create-tx with initcode + ABI args, owner placeholder; no signature; regenerate for real recipient), vendored `lib/forge-std/` (not listed in verdict files).
- Env names only: `PRIVATE_KEY`, `RPC_URL`, `RECIPIENT`, `CONFIRM_BROADCAST`. No keys/secrets in any file.
- Commands: `./run.sh` dry-run; `CONFIRM_BROADCAST=YES ./submit.sh` broadcast; direct forge commands in README. Single tx deploy+attack; preflight codehash/chain checks; atomic revert protects against partial loss.
- Rollback/exit: if constructor reverts, only gas lost, no funds left in contract; if lands, proceeds already forwarded to `RECIPIENT`; convert wNVDAx via V3 pool 0x306408 (fee 2%) or 0x8c2827 (fee 1%) — avoid 0x9f6256 (liquidity 0). If wNVDAx proceeds remain, keep as token or swap; native HYPE is gas/asset.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive numbers at pin 29117106:
- The bug is live and fork-proven (WORTH/ETHEL/BDX/PRATA + 123 own-PM pools; negative controls pass), with no role/capital/atomicity blocker. But **complete live extractable value across every Boxa V1 hook/pool is 0.0836916583 HYPE-equivalent = $5.379 gross** at HYPE $64.2735 (the highest valuation using Opsis $64.7715 is $5.421).
- **On-chain gas alone** for all 124 pools is **23,272,974 gas = 0.011636 HYPE = $0.748**; optimized top57 (57 pools, gas ~10.7M = $0.344) yields **$4.943 on-chain before exit**; with realistic wNVDAx exit haircut (~5%, $0.130), Elysium instant exit 2% ($0.096) and HyperEVM→ETH bridge (~$0.8) all-in net is **≈$3.92**. Even assuming zero exit/bridge cost and using the higher Opsis HYPE price, optimized net is **≤$4.98 < $5**.
- The dossier's partial scan ($2.54) missed the largest non-HYPE pools; its named WORTH example ($1.27) is accurate but tiny. Meme pool's 2.4816 "pending" is **BOXA**, not HYPE (~$0.00013). There is no loop/new fees: pools are inactive and pending is unchanged since the dossier pin.
- **What flips a NO-GO:** gross HYPE-equivalent rises by ~0.0009 HYPE (to ~0.0846) at current HYPE price to push optimized on-chain net over $5 (or ~0.02–0.03 HYPE for a robust all-in >$5 after exit/bridge); equivalently HYPE price rises to ~$65+ for on-chain net or ~$80+ for all-in; OR new trading volume accrues pending; OR wNVDAx exit liquidity/price improves materially above mark; OR gas/exit/bridge costs approach zero. None present at pin.

## 11. Evidence index

- `evidence/pinned_header_and_codehash.json` — Elysium pinned header 29117106, latest header, code sizes/hashes for PM, hooks (V4/Pairs/Meme/UniV1/fixed V2gen/V3/V4), tokens (WORTH/ETHEL/BDX/BOXA/PRATA/wNVDAx).
- `evidence/raw_rpc_reads_pinned.json` — raw RPC for pending storage slots (slot 4/7), earningSupply, earns(PM), PM token balances, totalSupply, pinned header.
- `evidence/pending_scan_v4_meme_uni.json` and `pending_scan_pairs.json` — complete nonzero pending lists with token0/Token1, earningSupply, PM balances, capture ratios, captured amounts (V4 70 pools, Meme 1, UniV1 1; Pairs 52 of 823 active pools; scan method: launch logs + all PM init logs + swap logs + storage slot reads).
- `evidence/fork_top_and_negative_controls.log` — `BoxaVerifyTest` at block 29117106: 6 passed (WORTH/ETHEL exact, BDX pays BOXA, PRATA official PM, no-take/no-release/direct-release negative controls); includes exact credit/gain logs.
- `evidence/fork_all_124_targets.log` — `BoxaAllTest` at block 29117106: all 123 own-PM targets success in 23,272,974 gas, 1 failure = UNI_V1 due own-PM loop (separately proven), exact gains per currency.
- `evidence/fork_test_BoxaVerify.t.sol`, `evidence/fork_test_BoxaAll.t.sol` — full fork test sources.
- `evidence/economics.json` — prices, gross HYPE-equivalent, gas, optimized/all-in net, component breakdown.
- `evidence/exit_liquidity.json` — wNVDAx V3 pool liq/balances/fees and haircut assumptions.
- `evidence/bridge_mempool_siblings.json` — exact Elysium funding/exit routes, fees/time/min/fallbacks, private-mempool facts, sibling table.
- `evidence/external_prices.json` — Hyperliquid allMids snapshot (HYPE $64.2735, ETH $1478.5) and Opsis $64.7715.
- **UNVERIFIED blockers:** (1) exact wNVDAx swap output and WHYPE unwrap route not fork-simulated (pool balances/liquidity/slot0 inspected; 5% haircut assumed; blocker: need fork swap with router/callback; note even zero haircut leaves optimized on-chain net $4.94 <$5). (2) Exact fast bridge/funding quotes (Relay/LiFi APIs returned 400/429); route facts from Synthra/Triport/Elysa docs and step.exchange quotes; blocker does not change NO-GO because on-chain net already <$5 before bridge. (3) 42,616 Pairs pools with no swap-hook event were not individually storage-read; pending accrues on swaps and all 16,355 swap events/823 active pools were scanned; assumption residual risk low (inactive pools have pending 0) — could be closed by full 43,439-slot scan. (4) BoxaUniHookV1 fixed/family classification is from decompiled code + fork tests; exact historical deployment metadata via Opsis index is stale at block 7.99M, so tokens/pools created after that index were checked via on-chain Initialize logs (all 1,915 own-PM V4 + 43,439 Pairs + 50 Meme pools; 657 UniV1 launch events).
