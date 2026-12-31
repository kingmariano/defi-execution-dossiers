# EX-191 — DIMO — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:53:04Z / Polygon block **99624301**
**Dossier:** `extractables/conditional/EX-191-dimo-oracle-fallback-dcx.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is live and fork-proven at a fresh pin: `TwapV3.getSqrtTwapX96()` silently falls back to Uniswap V3 `slot0()` when `observe([1800,0])` reverts. After 125 tick-moving swaps in 125 distinct blocks, the DIMO/WMATIC pool's 125-slot observation ring overwrites its old history, `observe` reverts `OLD`, and a 300,000 WMATIC pump makes `DimoCredit.mint` issue **1,000,000 DCX** for only **382.800465 DIMO** paid to the receiver (vs 99,780+ DIMO at the normal TWAP).
- Live all-in cost at block 99624301 is **3,900.297783 WMATIC = $218.48** plus ~$0.35 gas (22M gas at 280 gwei = 6.16 POL) = **$218.83**. A Balancer V2 flashloan (0% fee) makes this executable with ~$219 own working capital (under the $500 budget); without flashloan the pump needs 302,000 WMATIC (~$16.9k).
- **Realizable value of DCX is $0.** DCX is non-transferable (`transfer` onlyRole TRANSFERER_ROLE, `approve`/`transferFrom` revert `InvalidOperation`, `burn` onlyRole BURNER_ROLE, no redeem/withdraw), cannot form a DEX pair, and has no observable on-chain or off-chain cash market. The $0.001/DCX accounting rate is not cash.
- Therefore net now = **−$219** for every executed path, max realizable profit = **$0**, and the dossier's `$781` / `$9,746` face-value gains are not monetizable. **NO-GO** on economics/no-exit (not a false positive: the oracle manipulation and unbacked DCX mint are real).

## 1. Dossier re-derivation against live state

**Live pins:** dossier block 99584868 (2026-12-24T03:27:10Z, hash `0x505cb117…`) and fresh block **99624301** (2026-12-24T19:53:04Z, hash `0x69aa27b0…`). All addresses and code hashes were read at both pins and are identical (`evidence/live_state_raw.json`):

| Contract | Address | Runtime bytes / codehash |
|---|---|---|
| DIMO/WMATIC Uniswap V3 pool (token0 WMATIC, token1 DIMO, fee 10000 = 1%) | `0x41e64a5Bc929fA8E6a9C8d7E3b81A13b21Ff3045` | 22,142 / `0x9a7c6f2b…` |
| WMATIC/USDC Uniswap V3 pool (fee 500) | `0xB6e57ed85c4c9dbfEF2a68711e9d6f36c56e0FcB` | 22,142 / `0x01852aa8…` |
| `TwapV3` oracle source | `0x9F69397e4DA560A5189d8cEC1f2c0B6354d48c01` | 5,089 / `0xaf5decf7…` |
| `NormalizedPriceProvider` (single source = TwapV3, primary index 0) | `0x5d6CF6603f74Dea0037A18456Db4b8093e3FE22c` | 3,814 / `0xc96110eb…` |
| `DimoCredit` ERC1967 proxy (impl `0x73028679…`, slot `0x3608…2bbc`) | `0x7186F9aC35d24c9a4cf1E58a797c04DF1b334322` | 170 / `0xa13c38e7…`; impl 8,918 / `0x6f94b52e…` |
| DIMO ERC20 (18 decimals) | `0xE261D618a959aFfFd53168Cd07D12E37B26761db` | 680 / `0x330b9f1a…` |
| DIMO proceeds receiver (Developer License Admin Safe) | `0x62b98e019e0d3e4A1Ad8C786202e09017Bd995e1` | 171 / `0xb89c1b3b…` |
| WMATIC (wrapped POL) | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` | 3,000 / `0xae820ea5…` |

Verified source was re-fetched from Etherscan V2 at both pins (`evidence/source_review.md`). `TwapV3.getSqrtTwapX96()` lines 97–115 catch **any** `IUniswapV3Pool.observe` revert and return `slot0().sqrtPriceX96`. `DimoCredit.mint()` (public, no role) computes `amountDimoTokens = amountDimoCredits * dimoCreditRate / provider.getAmountUsdPerToken(data)` and `_mint` transfers DIMO to `receiver` and credits `to`; it does not require `amountDimoTokens > 0` and ignores the transfer return. The pool has `observationCardinality=125`, `observationCardinalityNext=125`, and Uniswap V3 writes at most one observation per block timestamp when the tick changes.

**Live state (fresh block 99624301):** pool `slot0` sqrtPriceX96 `184317279461775256821739045621`, tick **16887**, observationIndex **74**, cardinality **125/125**; `observe([1800,0])` **succeeds**; TwapV3 `getAmountUsdPerToken()` = **10,367,529,913,681,157** wei USD/DIMO ($0.0103675299); `provider.getLastAmountUsdPerToken()` = 10,582,324,270,525,367 at timestamp 1797393767; DimoCredit `dimoCreditRate()=1,000,000,000,000,000` (1e15), `periodValidity()=86,400`, `totalSupply()=1,654,072.120244745504281897e18` (exactly identical at both pins), `receiver()`/`provider()`/`dimoToken()` match the dossier. Oracle admin is not needed for the attack; no pause/guard exists.

**Fresh fork proof (block 99624301, `evidence/fork_fresh_rotation_mint.log`):**
- Initial observe works; 125 alternating 80 DIMO / 15 WMATIC tick-moving swaps across 125 distinct blocks (+ initial 1000 WMATIC buy write = 126 writes; observation index 74→75 after full ring) makes `observe([1800,0])` revert with 100-byte `OLD` error. Fallback `TwapV3.getAmountUsdPerToken()` returns spot **10,427,529,533,350,132** ($0.0104275).
- Same-block negative control (`test_same_block_negative_control`): 3 tick-moving swaps in one block advance observationIndex by ≤1, confirming one write per timestamp → minimum 125 distinct blocks is binding.
- Pump 300,000 WMATIC: spot Twap becomes **2,612,327,025,034,435,024** wei ($2.612327/DIMO, ~252x initial). `DimoCredit.mint(this, 1_000_000e18, "")` mints **1,000,000e18 DCX** and charges **382,800,465,032,442,964,065 wei DIMO (382.800465 DIMO)** to the receiver. Reversing all DIMO returns final WMATIC **298,099.702217 WMATIC** from total deposits 302,000 WMATIC → **3,900.297783 WMATIC loss**. For 10,000,000e18 DCX the same pump charges 3,828.004650 DIMO and total WMATIC loss is 4,536.606172 WMATIC.

**Difference table (dossier vs fresh live):**

| Claim in dossier | Live at fresh pin 99624301 | Assessment |
|---|---|---|
| Block 99584868, initial TWAP $0.0100220467 | Same old TWAP at 99584868; fresh TWAP $0.0103675299 (+3.45% over 15.7h) | Market moved; logic unchanged |
| Pool tick 17261, cardinality 125/125, index 47 | Tick 16887, cardinality 125/125, index 74, `observe(1800)` succeeds | Normal pool activity; rotation still works |
| 140 swaps / 1M mint: 397.603636 DIMO paid, ~$218.64 cost | 125 swaps + initial buy: 382.800465 DIMO paid, 3,900.297783 WMATIC = $218.48 + $0.35 gas = **$218.83** | Dossier cost was approximately right (its $218.64 used $0.056306 WMATIC and omitted gas; fresh WMATIC $0.056017 from WMATIC/USDC pool) |
| 10M DCX ≈ $254.5 cost | 4,536.606172 WMATIC = $254.13 + $0.35 gas = **$254.48** | Matches within 0.02% |
| DCX realization "minting to a paying buyer/partner or burning via DIMO identity; no on-chain redemption" | `transfer` reverts unless TRANSFERER_ROLE; `approve`/`transferFrom` always revert `InvalidOperation()`; no redeem; no DEX/market; recent 224k blocks show 20 DCX Transfer logs from two addresses all amount 0 (burns of 0), totalSupply unchanged across pins | **No realizable exit.** The dossier's $781/$9,746 face gains are not cash; off-chain buyer demand is UNVERIFIED and cannot be assumed |
| "capital can be flash-borrowed (WMATIC via Aave/Balancer)" | Balancer V2 Vault has 870,233.28 WMATIC, 0% fee; Aave V3 aWMATIC has 28,307,492.51 WMATIC underlying, 5 bps (150 WMATIC fee on 300k). Both fork-tested | Correct; Balancer is fee-optimal. Flashloan does not make attack profitable; own loss ~3,900 WMATIC still required |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (funding):** Primary CEX route: send ETH on Ethereum to a CEX, sell to POL/USDC, withdraw POL on Polygon (internal fee/withdrawal minimum account-dependent, UNVERIFIED live quote; usually minutes). On-chain fallback: Polygon PoS bridge `RootChainManagerProxy` `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` on Ethereum (verified code 2,949 bytes at block 26702440) paired with Polygon `ChildChainManagerProxy` `0xA6FA4fB5f76172d178d61B04b0ecd319C5d1C0aa` (verified 2,949 bytes at block 99624301). The legacy `ERC20Predicate` address `0x40ec5B33f54e0E8A33D975bc9230c2DEF113faDa` had **zero code** at block 26702440 — do not use that address; locate the current predicate before relying on it. Across Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` has code (680 bytes) but the Polygon SpokePool address `0x9295ee1d8C5b022Be115A2AD3c30C72E717EC7C5` had zero code at pin; current deployments and live fee quotes (public quote APIs returned HTTP 400) are UNVERIFIED. Gas token is POL (wrapped as WMATIC); buy/bridge POL or swap USDC→POL on Polygon. Bridge/CEX fixed costs (~$1-5) are small relative to the ~$219 capital at risk.
- **Polygon → ETH (repatriation):** **There is no profit asset to repatriate.** DCX cannot be transferred, approved, bridged, or redeemed; it has no DEX pair, no bids, no observable market. Converting any residual WMATIC/DIMO to ETH is possible (WMATIC→USDC via `0xB6e57ed85c4c9dbfEF2a68711e9d6f36c56e0FcB` then bridge/CEX), but the net result of the exploit is a **loss of ~$219**, not a profit to bridge. Any off-chain sale of DCX access to a buyer is UNVERIFIED and must be treated as $0 per the no-observable-exit rule.
- **Net repatriated value:** $0.00 (max realizable); attack net −$218.83 with Balancer flashloan (gas included) or −$2 to −$3 rotation cost if aborting before final tx.

## 3. Private mempool / front-running

- Polygon PoS has a public mempool; **no verified Flashbots/MEV-Blocker-style private relay for Polygon** was established. bloXroute Protect Polygon endpoints were not reachable/verified from this environment (UNVERIFIED). Submission should use a direct/own node or a trusted private RPC if available; never publish a key-bearing URL.
- The 125 rotation swaps are tiny ($1-2 notional each) and low-value individually. The final pump+mint+reverse transaction is **atomic** under a Balancer flashloan, so a searcher cannot partially sandwich it for profit: any copycat either replaces the whole tx (must reproduce rotation state + pay the ~$219 loss) or causes our tx to revert (lose gas only). Because the exploit is net-negative, rational MEV/copycat incentive is zero; worst-case if copied is our gas/rotation spend (~$3), not loss of principal beyond the ~$219 already spent on the trade.
- Rotation transactions across 125 blocks can be observed; a competing attacker could rotate too, but there is no exclusive victim or reward to steal and minting DCX destroys value. Mitigation: use one private/direct endpoint for the sequence, avoid public mempool for the final tx, and abort if observation state is already rotated/surprising.

## 4. Flashloan feasibility

**Exact live lender checks at block 99624301 (`evidence/liquidity_market_logs.json`, `evidence/calculations.json`):**

| Hypothesis | Provider / interface | Asset, amount, fee, repayment | Result |
|---|---|---|---|
| Atomic flashloan of required asset (final pump/mint/reverse tx) | Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, `flashLoan` | WMATIC (POL) `0x0d50…1270`; live vault WMATIC balance **870,233.277607 WMATIC**; fee **0%** (`getFlashLoanFeePercentage()=0`); borrow 300,000 WMATIC, repay 300,000 WMATIC after reverse | **Feasible for final tx and fork-tested**: `test_full_rotation_balancer_flashloan` PASS at block 99624301 — 125-block rotation, then Balancer loan 300,000 WMATIC, pump/mint 1,000,000 DCX, reverse, repay; total own WMATIC deposited 4,000, final 99.702217 WMATIC, net loss **3,900.297783 WMATIC ($218.48)** |
| Atomic flashloan alternative | Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` | aWMATIC `0x6d80113e533a2c0fe82eabd35f1875dcea89ea97` holds **28,307,492.511797 WMATIC**; reserve active, not frozen, flashloan enabled; `FLASHLOAN_PREMIUM_TOTAL=5` bps → **150 WMATIC ($8.40)** on 300k | **Feasible but more expensive**; fork test `test_aave_flashloan_300k` PASS with premium 150 WMATIC. Balancer 0% is superior. |
| Acquisition-only flashloan | Balancer / Aave | Borrow WMATIC/DIMO only to acquire inventory/rotation | **Impossible atomically**: 125 rotation swaps require 125 distinct block timestamps (≥125 blocks ≈4.2 min on Polygon), so the loan cannot be repaid in the same tx. Also the final pump's ~3,900 WMATIC loss and 382.8 DIMO payment must be funded by own capital. |
| LP / receipt / PT token flashloan | DIMO/WMATIC V3 LP position / DCX | DCX is non-transferable and cannot be collateralized; no receipt token exists for the oracle/rotation state | Not applicable / no help. |
| Flashloan + collateralized loop | Aave/Balancer + any staking-token loop? | No lending market for DCX; no loop can create cash exit; flashloaning WMATIC does not erase the 3,900 WMATIC loss | Not profitable; exact loss math above. |
| Cross-chain / non-atomic variant | None | Attack is entirely on Polygon; DCX cannot bridge; no alternative sink | Not applicable; atomic final tx + non-atomic rotation is the only path. |

**Final determination:** `flashloan_feasible=true` only for the final pump transaction via Balancer V2 (0% fee, 300,000 WMATIC, tested); the full attack is **non-atomic** because of the 125-block rotation and requires **~3,900.30 WMATIC (~$218.48) own loss capital** plus gas (~$0.35). If capital is dust, flashloan does not make it profitable because the borrowed principal is fully repaid while the swap loss remains.

## 5. Minimum capital and loopability

- **With Balancer flashloan:** rotation needs 2,000 WMATIC staked/deposited (1,000 WMATIC buys the DIMO inventory; leftover WMATIC) plus ~1,900.3 WMATIC top-up before `finalize` to cover the flashloan repayment shortfall; total own capital = **3,900.297783 WMATIC + gas ≈ $218.83** (fits **$500** budget: headroom ~$281). Without flashloan, pump needs ~302,000 WMATIC ≈ **$16,917** (does not fit $500).
- **Even though capital fits $500, net profit is −$218.83** because DCX realization is $0. Minimum capital for a break-even/lossless path does not exist absent a DCX buyer. To break even at the DIMO filing reference of $0.0001/DCX, 1M DCX face $100 is below $218.83; you would need ≥2,188,300 DCX (cost rises with DCX amount: ~10M DCX costs $254.48; at $0.0001 10M = $1,000 face, nominally +$745 but buyer is UNVERIFIED). At the contract's $0.001/DCX accounting rate 1M DCX = $1,000 face (+$781.17 nominal), 10M = $10,000 face (+$9,745 nominal), **but there is no observable market or redemption**. Those are not realizable cash and are excluded from the verdict.
- **Loopability:** rotation + mint cycle can be repeated every ~26 min after the oldest observation ages past 1800s (or re-rotated in ~4 min), and unlimited DCX can be minted in one pumped state. Each loop still costs ~$219 and produces unsellable DCX; looping only increases loss. Binding constraint = no cash exit; stop condition = never execute for profit.

## 6. Maximum profit and siblings

- **Realizable maximum profit: $0.00.** The on-chain face value at `dimoCreditRate` is an accounting rate, not a redemption right. No DEX pair exists (token cannot transfer); `approve`/`transferFrom` revert; `transfer` is role-gated; `burn` is role-gated; no protocol redemption exists. Under the Wave 2 rule ("no observable exit → realizable value $0"), max_profit_usd=0 and expected_profit_now_usd=−218.83 for executing the 1M DCX path.
- **Optimized size against live liquidity:** pool DIMO balance 822,089.40 DIMO, WMATIC balance 163,868.81 WMATIC at fresh pin; 300,000 WMATIC pump is > pool reserve but executes through ticks; 1M DCX charge 382.80 DIMO; 10M DCX charge 3,828.00 DIMO; 100M DCX would require ~38,280 DIMO, far more than the pump produces from 300k WMATIC and forces buying DIMO on-market (raising cost linearly ~$0.01037/DIMO while oracle wrongly credits $2.612/DIMO). All sizes remain unsellable DCX; realizable profit 0 at every size.

**Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| DIMO `DimoCredit` + TwapV3 DIMO/WMATIC | Polygon | DCX `0x7186…4322`; pool `0x41e6…3045`; TwapV3 `0x9F69…8c01` | Pool 163,869 WMATIC + 822,089 DIMO (~$17.7k combined) | $0 realizable (DCX non-transferable/no exit) | LIVE, fork-proven fresh block 99624301 |
| Same TwapV3 fallback on other `NormalizedPriceProvider` consumers | Polygon | provider `0x5d6C…E22c` has only one oracle source (`_oracleSources` length 1 = TwapV3) and DimoCredit is the primary consumer | — | $0 | Checked live; no other priced consumer path found |
| DIMO token/staking/vesting contracts on Polygon/Ethereum/Base | multi | per dossier line 97 (Staking proxy `0xB453…`, 6 legacy vestings, Stake `0xaa32…`, Safes) | 14.47M DIMO staked + ~4.39M vesting + 300k legacy | $0 via this bug | Unrelated value holders, role/beneficiary gated; no DCX/oracle path |
| DIMO/WMATIC pools on other chains | Ethereum/Base | DIMO token exists, but no DimoCredit/TwapV3 deployment or DIMO/WMATIC pool path verified | 0 | $0 | No sibling path found; no duplicate EX dossier |

No duplicate/overlap: `pocs/INDEX.csv` has only EX-191 for DIMO; no prior EX-01…EX-83 report covers DIMO/DimoCredit; no other extractables folder mentions this path (grep confirmed).

## 7. Timing, locks and maturity

- No >24h lock or privileged gate. Timing is only: **125 distinct Polygon blocks** of tick-moving swaps (Polygon ~2s/block → ~4-5 min), then final atomic flashloan tx within the fallback window. At fresh fork, oldest overwritten observation is ~248s old when rotation ends; `observe([1800,0])` stays reverted for ~1,552s (~25.9 min) until that oldest observation reaches 1800s age (unless further swaps write more recent observations). So T0 rotate → T0+4.2 min rotate ends → finalize immediately; abort if >~25 min passes and re-check observe.
- Dated calendar: T0 (now) wrap WMATIC/deposit and start 125 swaps; T0+4-5 min rotation complete, verify `observe([1800,0])` reverts; T0+5 min atomic Balancer 300k WMATIC flashloan pump/mint 1,000,000 DCX to chosen `to`, reverse, repay; T0+5 min end: ~99.7 WMATIC dust left, ~$219 lost, DCX unsellable. No maturity date; `maturity_days=0`, `maturity_date=""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: TwapV3/pool fixed or pool cardinality changed; observe no longer reverts or fallback removed | L | H | Re-check codehash `0xaf5decf7…`, cardinality 125/125 and `observe(1800)` at execution pin; abort if changed | Low |
| Smart contract: Oracle observation ring refills before finalize / rotation tx misses tick change | M | M | Verify each rotation step advances observationIndex; finalize within ~25.9 min window; abort/re-rotate on any failure | Low |
| Smart contract: DimoCredit upgraded/paused/receiver changed | L | M | Read ERC1967 implementation slot, dimoCreditRate, receiver, provider before tx; `mint` unprivileged verified | Low |
| Market: DIMO/WMATIC pool liquidity/price changes; pump cost higher than $219 | M | M | Re-simulate full flashloan tx on fresh fork; cap own loss budget; monitor pool balances; cost is deterministic from pool state | Medium |
| Execution: gas spike/RPC failure/partial rotation | M | L | Use Polygon gas price check (280 gwei → ~$0.35), private/direct RPC, idempotent rotation loop, halt if gas >$5 | Low |
| MEV/front-running: copycat takes flashloan tx or causes revert | L | L | Atomic flashloan tx; no profitable edge to steal; private endpoint; worst case gas loss | Low |
| Bridge/funding: ETH→Polygon CEX/bridge delay or fee; ERC20Predicate address changed | M | L | Use verified RootChainManager/ChildChainManagerProxy or CEX; verify current predicate; fund only ~$225 | Low |
| Regulatory/legal: DCX credits/off-chain sale may be regulated/restricted/not a security; no KYC on-chain | M | M | No sale attempted; treat DCX as $0; no securities/market activity | Medium |
| Counterparty/admin: DimoCredit/TwapV3 admin upgrades or changes rate/provider; receiver Safe | L | M | Monitor implementation/roles; attack requires only current unprivileged mint call; time-box <30 min | Low |
| Token behavior: DCX non-transferable and no redemption/market | **H** | **H** | **Cannot be mitigated** — decisive NO-GO blocker; no cash exit exists | **Fatal** |

**Worst-case loss:** executing the 1M DCX path loses **~$218.83** (3,900.30 WMATIC + ~6.16 POL gas at 280 gwei; if price moves or rotation abort after swaps, still ~$2-3 rotation swap cost plus gas, and ~$112 of the 4,000 WMATIC pre-fund is recoverable as 999 WMATIC + 5,240 DIMO if aborting before finalize). With no flashloan, worst case is the locked/swapped DIMO/WMATIC inventory ~$16.9k exposure (not advised). There is no upside cash.

## 9. Execution package

- `broadcast/BroadcastDimo.s.sol` — `DimoAttackHelper` (fundAndStart, rotateStep, fundBuffer, finalize via Balancer flashLoan) + `BroadcastDimo` script. Default run is a full local-fork dry-run at block 99624301 with a cheat-funded actor and no key.
- `broadcast/submit.sh` / `run.sh` — guard launcher: default `--dry-run`; live broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env, `RPC_URL` env (chain id must be 137), and the script intentionally requires `NO_GO_ACK=YES` because verdict is NO-GO.
- `broadcast/unsigned_txs.json` — chain id 137, addresses, helper deployment/fund/125 rotation/finalize calldata templates, expected outputs, abort conditions.
- `broadcast/README.md` — exact commands, env var names only, abort/preflight, private-mempool notes, rollback/exit (sweep helper; DCX has no exit).
- **Preflight:** `cast chain-id` = 137; verify codehashes above; `pool.slot0()` cardinality 125/125; `provider.getPrimaryOracleSource()` = TwapV3; `dcx.provider()/receiver()/dimoCreditRate()` match; `observe([1800,0])` succeeds before starting; after rotation verify it reverts before finalize. **Abort** if any codehash/state differs, if rotation does not move observationIndex per block, or if `observe` still succeeds before finalize.
- **Expected output:** dry-run logs `observe(1800) reverted; fallback spot USD/DIMO 10427529533350132`, `DCX minted 1000000000000000000000000`, `DIMO paid to receiver 382800465032442964065`, dust `99702216767072051289`. `evidence/broadcast_dryrun.log` contains the actual output.
- **Private mempool:** none verified for Polygon; run rotation via direct/own node and submit final tx atomically (Balancer flashloan); see §3.
- **Rollback/exit:** if rotation aborts, stop and sweep helper WMATIC/DIMO back to owner (`sweep`); if final tx reverts, flashloan is atomic so only gas is lost; if it succeeds, you hold unsellable DCX and ~99.7 WMATIC dust; no DCX exit.

## 10. Verdict and reasoning

**NO-GO.** The vulnerability is live and the fork reproduces the dossier's oracle fallback and 250x price manipulation, but the output asset **DCX is non-transferable with no redemption, no DEX, and no observable bid/market**. Wave 2 mandates realizable value $0 when no exit exists: the attack costs **$218.83** all-in and returns **$0**, for a net of **−$218.83**. Face-value marks of $1,000/$10,000 at the contract's accounting rate are not cash. Minimum capital fits the $500 budget only with a Balancer flashloan ($219 own loss capital), so the blocker is not capital size but the absence of any monetizable exit. **What would flip the verdict:** an observable, liquid buyer or on-chain redemption/sink paying ≥$0.00022/DCX net of transfer/exit costs (1M DCX at $0.001 would net +$781; 10M at $0.0001 would net +$745), plus verification of that buyer's ability to pay; none exists now.

## 11. Evidence index

- `evidence/live_state_raw.json` — 130 raw `eth_call`/`eth_getCode`/block reads at dossier block 99584868 and fresh block 99624301 (all contract state, code hashes, observe success, roles/reverts).
- `evidence/liquidity_market_logs.json` — Aave V3/aWMATIC liquidity/config, Balancer V2 vault WMATIC liquidity, flashloan fees, pool slot0/liquidity, WMATIC/USDC price derivation, gasPrice, DCX transfer logs (20 logs all amount 0).
- `evidence/bridge_routes.json` — verified bridge/root contract existence at pins (RootChainManager, ChildChainManagerProxy, POL, Across Ethereum; legacy ERC20Predicate and Polygon Across address had zero code → marked unused/UNVERIFIED).
- `evidence/fork_fresh_rotation_mint.log` — fresh fork test output (125-block rotation, observe revert, 1M and 10M DCX scenarios, negative control in source).
- `evidence/fork_full_rotation_balancer_flashloan.log` — full 125-block rotation + Balancer 300k WMATIC flashloan repayment test.
- `evidence/fork_aave_balancer_flashloan.log` — Aave 5 bps and Balancer 0% 300k flashloan tests.
- `evidence/fork_tests/*.sol` — reproduced Foundry tests (`FreshDimo.t.sol`, `FlashDimo.t.sol`, `FullFlashDimo.t.sol`).
- `evidence/calculations.json` — exact prices, losses, gas, flashloan math, realizable value.
- `evidence/source_review.md` — Etherscan-verified source review and bytecode/codehash evidence.
- `evidence/broadcast_dryrun.log` — output of `forge script BroadcastDimo`.
- **UNVERIFIED:** off-chain DCX demand/price paid by any buyer (none found on-chain; no market exists); live bridge fee quote API returned HTTP 400 (native bridge and CEX fee are gas/account-dependent); current Polygon ERC20Predicate deployment beyond verified RootChainManager/ChildChainManagerProxy.
