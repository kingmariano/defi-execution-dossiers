# EX-163 — MOKEE (`MokeeProtocol` V3 legacy vaults) — Base (primary), BSC, Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:07:44Z (fresh pins; §1)
**Dossier:** `extractables/conditional/EX-163-mokee-inheritance-repeat-claim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`MokeeProtocol` V3 `claimInheritance()` pays an heir its share of `plan.nativeBalance` but **never decrements `plan.nativeBalance`**; `registerInheritance()` on an existing plan has no `triggered` guard and resets `triggered=false` and heir `hasClaimed=false` while preserving `nativeBalance` and the original `lastCheckIn`. Two cycles of trigger (61s threshold) + 120s challenge claim pay `2×0.99D` against deposit `D`, extracting the vault's **pre-existing** custody B0 (profit = B0 exactly when `D = floor(B0*100/98)`). Fresh fork tests drain Base `0xCeA2…0089`, BSC `0xcFFFe0…de73`, and Ethereum `0x2b34…9695` to **0 wei**. Gross attacker value is **$5.180** (0.0005943 ETH + 0.0066062 BNB + 0.0008 ETH). After fresh-chain gas **$0.1608**, local net is **$5.019**; after realistic ETH-treasury bridge funding/repatriation (**$0.1228** spreads), all-in net is **$4.897**, below the $5 GO floor. Minimum capital for all three chains is **$5.61** (well under $500), the lock is intraday (~4 min, not >24h), and the path is non-atomic. **NO-GO** on economics (sub-$5 all-in, tiny absolute profit, bridge/gas risk, copycat race).

## 1. Dossier re-derivation against live state

- **Targets/code unchanged.** Three value-bearing V3 vaults have 14,188-byte runtime code, verified Etherscan sources identical in logic (`evidence/…/base_v3_cea2.sol` in dossier workdir; live `eth_getCode`/keccak in `evidence/mokee_live_state.json`):
  - Base `0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089` at block **74760730** (hash `0x54515bf3943eeb86bbf1cc97ed30963072bab92a475915b63f58db95d4dbd7cf`, ts 1798142521), keccak `0x618ac7ad3f486cab707d3f504499018fdc9571a73f71567a22fdd2f7609c67b0` (matches dossier), sha256 `3f89bf91…`; `getStats()=(7,12210000000000,594300000000000)`, `protocolFeeBps=100`, `minThreshold=60`, `challengePeriod=120`, `paused=false`.
  - BSC `0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73` at block **141277100** (hash `0x2b5e38adee96f41ed6bea58025f3260f66f0160a357e57455d1f36f0f1ecb441`), keccak `0x024555cf…`; `getStats()=(18,0,6606200000000000)`, same fee/threshold/challenge/paused=false.
  - Ethereum `0x2B343FE5d93B92939Ebf26EDBe7f248f5E029695` at block **26702475** (hash `0x901cdf35…`), keccak `0x37ebbdcd…`; `getStats()=(1,8000000000000,800000000000000)`, same config/paused=false.
- **Bug path in deployed code (fresh source read).** `claimInheritance` loops heirs, checks `!hasClaimed`, computes `share=(plan.nativeBalance*sharePercent)/10000`, sets `hasClaimed=true`, transfers native, **no `plan.nativeBalance -= share`**. `registerInheritance` on existing plan does `delete plan.heirs; plan.triggered=false; plan.triggeredAt=0; plan.planVersion++`, preserves `savedNative=plan.nativeBalance` and (because `isNew==false`) does not update `lastCheckIn`; re-adds heirs with `hasClaimed=false`. `triggerInheritance` is permissionless once `block.timestamp >= lastCheckIn + inactivityThreshold`; `claimInheritance` requires `block.timestamp >= triggeredAt + challengePeriod` (120s). V11 `0x0f3d945d…` (19,641 bytes) on all six chains fixes this with `plan.nativeBalance -= share` and snapshot/claim guards; live V11 balances (e.g., Base 0.0116264 ETH, BSC 0.008492 BNB, Ethereum 0.0021209 ETH, Polygon 12.62 POL) are not reachable by this bug and are excluded.
- **Accounting break confirmed.** Enumerating every `planOwners(i)`/`getPlan(owner)` at pin: Base recorded plan liabilities sum **2,268,990,000,000,000 wei = 3.82× contract balance 594,300,000,000,000**; BSC sum **27,940,700,000,000,000 wei = 4.23× 6,606,200,000,000,000**; Ethereum 1 plan liability 792,000,000,000,000 vs balance 800,000,000,000,000. The excess claims are paid from other plans' custody. All plan records are in `evidence/mokee_live_state.json` (`plans` arrays with raw `getPlan` results).
- **Fresh fork proof (all three chains, deployed bytecode, no mocks):**
  - Base block 74760730 (`evidence/fork_base_optimized.log`): `B0=594300000000000`, computed `D=606428571428570`, `net=600364285714285`, two payouts `1200728571428570`, exact `2*net == B0+D`, final contract balance 0, attacker net (payout−D) = B0. Negative control (`evidence/fork_base_optimized.log` same run): without re-register, second claim reverts `MOKEE: Already claimed`. Original dossier-style test also passes at pin (`fork_base_original.log`: D=600e12, profit 588e12 after 6.3e12 dust).
  - BSC block 141277100 (`fork_bsc_optimized.log`): B0 `6606200000000000`, D `6741020408163264`, payouts `13347220408163264`, drain to 0.
  - Ethereum block 26702475 (`fork_eth_optimized.log`): B0 `800000000000000`, D `816326530612244`, payouts `1616326530612244`, drain to 0.
- **Dossier reconciliation table**

| Item | Dossier said | Fresh live observation | Difference |
|---|---|---|---|
| Base B0 / fee / times | 0.0005943 ETH, 7 plans, fee 100, min 60s, challenge 120s @74320000 | identical @74760730 (hash pinned) | unchanged |
| BSC B0 / plans | 0.0066062 BNB, 18 plans @141080000 | identical @141277100 | unchanged |
| ETH B0 / plans | 0.0008 ETH, 1 plan @26694000 | identical @26702475 | unchanged |
| Dossier deposit D | 0.0006 ETH / 0.0067 BNB / 0.0008 ETH | leaves dust; optimal D = floor(B0*100/98) = 606428571428570 / 6741020408163264 / 816326530612244 | dossier under-claims dust; our optimized D captures 100% of B0 |
| Gross profit | 0.000588 ETH + 0.006566 BNB + 0.000784 ETH | 0.0005943 ETH + 0.0066062 BNB + 0.0008 ETH (**$5.180**) | +$0.03 from exact rounding |
| Gas units | 729,055 total gas | 674,157 Base / 691,278 BSC / 673,873 ETH (fork tests) + 147,000 intrinsic (7 tx × 21k) = 821,157 / 838,278 / 820,873 | dossier omitted intrinsic tx overhead; gas still small |
| Profit verdict | "EXTRACTABLE; +$4.89 combined" | local net **$5.019**, all-in ETH treasury **$4.897** after bridge | dossier omitted bridge/repatriation costs; below $5 GO floor |
| Sibling V4 BSC `0x7312478D…` | 0 balance latent | 0 balance, 0 plans, code hash `0x25d03a…` | confirmed latent |
| V11 fixed | yes | `0x0f3d945d…` on six chains, not exploitable by this path | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

Prices snapshot 2026-12-24T21:07:44Z (`evidence/prices.json`): ETH $1543.04, BNB $458.436, POL $0.056439. Quotes raw in `evidence/bridge_quotes.json`; exact cashflows in `evidence/calculations.json`.

- **ETH → Base (fund Base D + gas):** Across SpokePool L1 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, quote `0.00063 ETH` → `0.000628069048252842 ETH` (fee `0.000001930951747158 ETH`, ~2 s, min deposit 0.000324 ETH, `isAmountTooLow=false`). Fallback: Relay quote `0.0007 ETH` → `0.000686355014250703 ETH` (~$0.033–0.034 total spread) or official Base bridge deposit (slow). Gas token ETH is native; unwrap not needed if Relay; Across output is WETH on Base and must be unwrapped (WETH9 `withdraw`) to ETH for this exploit.
- **Base → Ethereum (repatriate):** Across Base SpokePool → L1, quote `0.00123 ETH` → `0.001215928371043640 ETH` (fee `0.000014071628956360 ETH`, ~6 s). Relay fallback `0.0012 ETH` → `0.001180407 ETH`. Actual Base end balance before return at pin = `0.001217411106252842 ETH`; return output `0.001203483498631263 ETH` (fee 0.00001407 ETH proportional); all-in Base net **$0.8849** (local $0.9094).
- **ETH → BSC (fund BSC D + gas as native BNB):** Relay ETH-side deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31` → BSC, quote `0.0021 ETH` → `0.006981034037031092 BNB` (~1–4 s, min 0.006798 BNB, output min 6798130945260877). Fallback: Across ETH→BSC only outputs **WETH on BSC** (`0x2170Ed0880ac9A755fd29B2688956BD959F933F8`), not native BNB; would need WETH→WBNB→BNB on PancakeSwap (extra 0.25% + slippage) and is worse. Gas token BNB is delivered natively; buy/swap fallback via PancakeSwap V3 WBNB/USDT 0.05% pool `0x36696169c63e42cd08ce11f5deebbcebae652050` (11,200 WBNB).
- **BSC → Ethereum:** Relay BSC deposit → L1 ETH, quote `0.0135 BNB` → `0.003973354409068697 ETH` (~4–5 s, min 0.003893887 ETH). Actual end BNB before return `0.013545320137031092 BNB` → `0.003986693147312555 ETH`. Fallback: Binance BNB withdrawal (min/withdraw fee >$0.25 and KYC, worse at ~$6); Stargate/other bridge (unverified quote).
- **Ethereum mainnet:** same-chain; no bridge. Deposit `D=0.000816326530612244 ETH` + gas; return `0.001616326530612244 ETH` payout; net `0.000713189108631577 ETH` after gas.
- **All-in net:** gross **$5.1800** − gas **$0.1608** (Base $0.0076, BSC $0.0192, ETH $0.1340) − bridge spreads **$0.1228** (Base $0.0247, BSC $0.0981) = **$4.8966**. Local-only (already holding ETH/BNB on each chain) = **$5.0192**. Both include exact 1% deposit fee inside D; neither reaches a safe $5+ all-in return.

## 3. Private mempool / front-running

- **Base:** Base is a single sequencer (`https://mainnet.base.org`); no public mempool in the Ethereum sense and no public Flashbots relay. Use the sequencer/private RPC as `RPC_URL`; copycats can still observe confirmed state and race the shared vault balance; `claim` must land before a rival drains B0. Copycat can also set their own plan and claim against the same B0; if they drain it first your `claimInheritance` transfers revert (plan `nativeBalance` is still recorded but contract balance is insufficient) — your D is at risk. Keep the sequence low-profile and submit each claim as a single transaction.
- **BSC:** Public mempool exists; use a private RPC (bloXroute BSC private RPC or validator/48Club endpoint) as `RPC_URL`; never submit the claims publicly. Exact command: `CONFIRM_BROADCAST=YES PRIVATE_KEY=$PRIVATE_KEY HEIR_ADDRESS=$HEIR_ADDRESS RPC_URL=$PRIVATE_RPC_URL ./run.sh stage1 --broadcast` (and analogous trigger/claim/reset). `run.sh` reads `RPC_URL` from env only; set it to your protected endpoint.
- **Ethereum mainnet:** Use Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` as `RPC_URL`; command is the same `./run.sh <stage> --broadcast`. Never use the public mempool for claims; copycats can preempt the same B0.
- **Atomicity/MEV analysis:** The exploit requires two 120s challenge waits (plus 61s inactivity), so no atomic bundle protects the whole sequence. Copycat can only steal the *shared contract B0*, not redirect your plan payout; bounded loss is your deposit D + gas plus forfeited profit B0. Worst-case loss per funded chain = D + gas (Base ~$0.94, BSC ~$3.10, ETH ~$1.26; all three ~$5.61 if racing all at once). Private submission reduces pending-tx visibility but cannot eliminate on-chain race between claim blocks.

## 4. Flashloan feasibility

Fresh provider liquidity at pin/head (`evidence/mokee_lender_liquidity.json`, summary `evidence/lender_liquidity_summary.json`); Aave V3 `FLASHLOAN_PREMIUM_TOTAL()=5` bps on all three; Balancer V2 Vault exists on all three (0% fee).

1. **Atomic flashloan of required native asset — impossible (non-atomic 120s challenge), though liquidity is ample.** Base: Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`, aWETH `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7` holds **18,702.0852 WETH**; Balancer Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **21.2546 WETH**; Uniswap V3 WETH/USDC 0.05% pool `0xd0b53d9277642d899df5c87a3966a349a798f224` holds **2,456.3259 WETH**. Borrowing `D=606,428,571,428,570 wei` would cost 5 bps = `303,214,285,714 wei` (0.0000003032 ETH = $0.000468), repay `606,731,785,714,284 wei` — but `claimInheritance` requires `block.timestamp >= triggeredAt + 120` and two full cycles, so repayment cannot occur in the same tx. BSC: Aave V3 Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB`, aWBNB `0x9b00a09492a626678e5a3009982191586c444df9` holds **124,832.187 WBNB**; Balancer Vault native BNB **6.33794** (and 0.000435 WBNB); Pancake V3 WBNB/USDT 0.05% pool `0x36696169c63e42cd08ce11f5deebbcebae652050` holds **11,200.039 WBNB**. Borrowing `D=6,741,020,408,163,264 wei` fee 5 bps = `3,370,510,204,081 wei` (0.00000337 BNB = $0.00155), repay `6,744,390,918,367,345 wei`; still cannot repay atomically because of 120s challenge. Ethereum: Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2`, aWETH `0x4d5f47fa6a74757f35c14fd3a6ef8e3c9bc514e8` holds **372,880.0646 WETH**; Balancer Vault **1,230.7345 WETH**; Uniswap V3 WETH/USDC 0.05% pool `0x88e6a0c2ddd26feeb64f039a2c41296fcb3f5640` holds **31,377.4371 WETH**. Borrowing D `816,326,530,612,244 wei` fee 5 bps `408,163,265,306 wei` ($0.00063), repay `816,734,693,877,550 wei`; timelock same.
2. **Acquisition-only flashloan — impossible atomic.** Borrowing D to register/deposit still leaves funds locked until the 120s challenge expires; the borrow cannot be repaid in the same transaction, and the first claim only pays `0.99D` after 120s+, not the required `D+fee`. No multi-block free flashloan exists.
3. **LP/receipt/PT token flashloan — not applicable.** A MOKEE plan is an internal `mapping(address => InheritancePlan)` with no ERC-20/ERC-721 receipt, no LP token and no transferable claim; there is no receipt/PT market to borrow. Contract holds no ERC-20 deposits (plans are native-only).
4. **Flashloan + collateralized loop — none.** No lender accepts the plan/shares as collateral, and `withdraw` only allows the owner to reduce `nativeBalance`; no leveraged loop exists.
5. **Cross-chain/non-atomic variant.** Best funding is own capital D (dust): Base $0.94, BSC $3.10, ETH $1.26; total $5.61 under $500. No flashloan venue can bridge a 120-second hold. Non-atomic bridge funding is covered in §2; if you already hold gas tokens on each chain, the capital is ~$5.36 (D + gas) and no bridge is needed, but local net is still only $5.02.
6. **Final determination: impossible atomically (challenge period), unnecessary in capital terms (dust under $500).** `flashloan_feasible=false`, `flashloan_fee_usd=0`; provider string records the live tested venues and the 5 bps / 0 bps fees.

## 5. Minimum capital and loopability

- **All-in minimum capital** (fresh ETH treasury, all three chains): Base bridge 0.00063 ETH ($0.972) + BSC bridge 0.0021 ETH ($3.240) + Ethereum D+gas 0.000903137 ETH ($1.393) = **$5.606** (0.003633 ETH). Shortfall vs $500: none (under by ~$494). Per-chain: Base $0.97, BSC $3.24, Ethereum $1.39. If already funded on-chain, capital = D per chain: $0.936 + $3.094 + $1.260 = ~$5.29 plus gas; still under $500.
- **Binding constraint:** economics/GO threshold ($4.896 all-in vs $5; even local $5.019 barely over and no slack for gas/bridge variance) and copycat race/4-minute non-atomic sequence; not wallet budget.
- **Loopability:** each vault drains to 0 in one two-claim cycle; there is no second pool to loop. New D cannot extract more because contract balance is 0; re-depositing just returns your own deposit minus 1% fee. Multiple plans/chains are independent one-shot executions, not loops (`loopable=false`, `loops=0`). If a vault receives fresh deposits later, the same 2-claim cycle can be repeated then (new state, new B0), but no such inflow is guaranteed. Profit per cycle = B0 exactly before gas; cumulative across 3 chains $5.180 gross; decay/stop = vault balance 0 / gas exceeds remaining dust.

## 6. Maximum profit and siblings

- **Maximum extractable at pinned state** = sum of the three contracts' pre-existing native balances (cannot exceed contract balances; attacker can capture 100% with optimal D): `594,300,000,000,000 wei ETH + 6,606,200,000,000,000 wei BNB + 800,000,000,000,000 wei ETH` = **$5.17998 gross**, **$5.01916 local net after gas**, **$4.89664 all-in after bridge** (prices snapshot + quotes in §2). Arithmetic for Base: `D=606428571428570`, fee 1% `6064285714285`, `net=600364285714285`, two payouts `1200728571428570`, `profit=594300000000000`; BSC and ETH equations in `evidence/calculations.json`.
- **Sibling / duplicate table**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| MOKEE V3 primary | Base | `0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089` | 0.0005943 ETH; 7 plan entries | $0.9170 gross / $0.9094 local / $0.8849 all-in | LIVE, fork-proven @74760730 |
| MOKEE V3 | BSC | `0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73` | 0.0066062 BNB; 18 plans | $3.0285 gross / $3.0093 local / $2.9112 all-in | LIVE, fork-proven @141277100 |
| MOKEE V3 | Ethereum | `0x2B343FE5d93B92939Ebf26EDBe7f248f5E029695` | 0.0008 ETH; 1 plan | $1.2344 gross / $1.1005 local & all-in | LIVE, fork-proven @26702475 |
| MOKEE V4 | BSC | `0x7312478D09e4a8a824408eCa24710615aA2f865B` | 0 ETH, 0 plans | 0 (latent; same missing-decrement bug) | live, zero balance; not extractable |
| MOKEE V3 early variants | Base/Polygon/BSC/Optimism | `0x51fb44…` (Base/Arb/Opt), `0xc041f3…` (Base/BSC) | 0 ETH; early 18,205/14,196-byte variants | 0 | live balances 0 at pins |
| MOKEE V11 (fixed) | all six chains | `0x0f3d945d…` deployments | Base 0.0116264 ETH, BSC 0.008492 BNB, ETH 0.0021209 ETH, Polygon 12.62 POL, Arb 0.000061 ETH, OP 0.00001 ETH | 0 by this bug (decrements `nativeBalance`, snapshot guarded) | verified live; excluded |
| Newer MokeeProtocol deployments / new chains | six chains | deployer `0xc6aa4245…` nonces match scan (Base 40, BSC 63, ETH 13, Polygon 14, Arbitrum 9, Optimism 7) | no new contracts found vs dossier scan | 0 | live nonce check in `mokee_live_state.json` |
| Other EX dossiers | — | grep of `extractables/*`, `execution-campaign/reports`, `pocs/INDEX.csv` | only EX-163 mentions MOKEE/claimInheritance | no duplicate/overlap | checked |

No off-chain/OTC market for plan claims; `claimToken` has no tokens to extract (zero ERC20 custody; source scan). Dossier's BSC/Ethereum/dust figures are superseded by our live optimal D and all-in bridge math.

## 7. Timing, locks and maturity

- **Gate:** `minThreshold=60s` after the first `registerInheritance` (`lastCheckIn=t0`); `triggerInheritance` sets `triggeredAt`; `claimInheritance` waits `challengePeriod=120s`; `registerInheritance` preserves `lastCheckIn=t0`, so the second `trigger` is immediate after re-register; second `claim` waits another 120s. Total minimum elapsed from T0 = 61s + 121s + 121s ≈ **303s (~5 min)** (fork test uses t0+61, t0+182, t0+303). Not >24h, so `maturity_days=0`; no lock beyond ~5 min.
- **Permissionless gate manufacture:** all steps are self-served: attacker is plan owner, chooses a controlled heir, triggers are permissionless, and `registerInheritance` can immediately reset while triggered in V3. No keeper/oracle/victim action required. Challenge window gives owner-only `cancelTransfer` a 120s option, but attacker is owner and will not cancel; a copycat cannot cancel the attacker's plan (only owner can), but can drain the shared vault with their own plan.
- **Dated calendar (T0 = 2026-12-24T21:10Z):** T0: bridge funds + `stage1` (register+deposit) on each chain; T0+61s: `trigger`; T0+182s: first `claim` (payout 0.99D; vault now B0+fee); T0+183s: reset+trigger; T0+303s: second `claim` (vault 0); T0+~10min: bridge proceeds back to ETH treasury (Base ~2–6s, BSC ~4–5s; Ethereum already there). Exact maturities listed in report/evidence; per-chain execution can be sequential or parallel. If gas spikes, delay; timelock is only minimum, no expiry.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: contract paused or parameters changed before claims | L | H | Fresh reads of `paused`, `protocolFeeBps`, `minThreshold`, `challengePeriod` in every script; abort on mismatch | Owner can pause; D stuck but can withdraw if plan untriggered (minus 1% fee) |
| Smart contract: V11/upgrade replaces V3 code (CREATE2/proxy) | L | H | Verify code keccak at preflight; V3 addresses are immutable legacy deployments with no proxy | Low; legacy stays but could be drained by others |
| Smart contract: claim transfer failure / gas stipend / reverting heir | L | L | Heir is controlled EOA; use fresh EOA; test on fork; call succeeds (fork evidence) | Reproof at execution |
| Market: ETH/BNB price moves before bridge/sale; bridge fixed costs eat $5 profit | H | M | Optimize D, use Across/Relay live quotes; execute all legs promptly; accept sub-$5 modeled result | All-in net $4.90; price move ±2% swings ~$0.10; NO-GO |
| Execution: 7 transactions × 3 chains, nonce collusion/order, RPC failure, partial sequence | M | M | `--slow`, separate owner/heir keys, dry-run, per-stage preflight, retry idempotently; allow 61/120s waits | Failed stage can leave D in plan; recover via cancel+withdraw if not triggered |
| MEV/front-running/copycat: rival sees public claim and drains same B0 first | M | H | Private RPC (bloXroute/validator) on BSC, Flashbots Protect/MEV Blocker on ETH, sequencer RPC on Base; submit claims directly, minimize latency | Cannot eliminate cross-block race; loss bounded to D+gas (~$5.61 max if all chains) |
| Bridge: Relay/Across outage/refund, destination token mismatch (Base/Arb WETH vs ETH; Across BSC WETH), min deposit | M | M | Use quoted route; unwrap WETH; verify output/min before signing; fallback official bridge/CEX or hold and retry; only fund D+gas | Bridge delays could leave funds on source/dest chain; fees ~$0.12 |
| Regulatory/legal: token/protocol legal characterization, sanctions, tax on inheritance claims | L | L | Self-custody small amounts, no KYC route; consult counsel if scaling; not legal advice | Negligible at <$5; compliance review needed for repeated use |
| Counterparty/admin: owner could pause or `feeRecipient` could change; deployer controls V11 not V3 path | L | M | Verify owner/paused live; V3 has no upgrade; use private submission and immediate execution | Admin can pause before claim; then withdraw/cancel possible |
| Oracle/self-report: no oracle needed; all gate math is on-chain timestamps | L | L | N/A — no oracle dependency | None |
| Token behavior: native ETH/BNB transfer via `_safeTransferNative` | L | L | Fork tests confirm native transfers to heir; no ERC20 | None |
| Worst-case loss: D+gas on all three chains if copycat drains before claims | M | M | Do not broadcast; if attempted, one chain at a time and private RPC; bound capital ~$5.61; recover untriggered deposit minus 1% | Up to ~$5.61 loss + bridge; expected net +$4.90 |

Residual risk: deterministic live bug, tiny profit, non-atomic 4-minute execution across three chains, copycat/B0 race, and bridge fixed friction. Risk-adjusted expected value cannot justify execution inside the $500 budget.

## 9. Execution package

- `broadcast/README.md` — exact addresses, env names, commands, expected output, wait times, abort conditions, explorer links, private-mempool routes, bridge routes, rollback.
- `broadcast/script/Stage1RegisterDeposit.s.sol` — selects vault by chain id (or `VAULT_ADDRESS`); preflight `!paused`, no active plan, `B0>0`, reads fee and computes maximal D via `while (2*(D-fee(D)) > B0+D) D--`; sends `registerInheritance([HEIR],[10000],1,0)` + `deposit{value:D}()`.
- `broadcast/script/Trigger.s.sol` — preflight active/not-triggered/not-frozen and `block.timestamp >= lastCheckIn + threshold`; sends `triggerInheritance(owner)`.
- `broadcast/script/Claim.s.sol` — preflight triggered / challenge expired / `nativeBalance>0`; uses `HEIR_PRIVATE_KEY` + `OWNER_ADDRESS`; sends `claimInheritance(owner)`.
- `broadcast/script/ResetAndTrigger.s.sol` — preflight triggered and threshold still satisfied; sends `registerInheritance` then `triggerInheritance` in one broadcast script (register resets `triggered`, preserves `lastCheckIn`/`nativeBalance`).
- `broadcast/run.sh` — dry-run default, `--broadcast` requires `CONFIRM_BROADCAST=YES`, `RPC_URL`, per-stage key env; optional `FORK_BLOCK`, `VAULT_ADDRESS`, `HEIR_ADDRESS`, `OWNER_ADDRESS`; `submit.sh` wrapper requires confirmation.
- `broadcast/unsigned_txs.json` — 7-step unsigned calldata for Base/BSC/Ethereum with placeholders and wait annotations; `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/`.
- Fresh dry-run simulation evidence: `evidence/script_stage1_dryrun.log` (Base block 74760730, no key, exit 0): `B0=594300000000000`, `feeBps=100`, `D=606428571428570`, `net per claim=600364285714285`, `payout two claims=1200728571428570`, expected profit `594300000000000`; no broadcast.
- Expected on-chain logs: `NativeDeposited(owner, net, fee)`, `Triggered`, `NativeClaimed` twice; after second claim vault balance 0. Abort conditions are enforced in scripts: wrong chain/vault, paused, existing active plan, plan frozen/not triggered, threshold/challenge too early, fee abnormal, balance <D, missing keys/addresses. Full fork evidence in `evidence/fork_*_optimized.log`.
- Rollback/exit: after deposit but before trigger, owner can `withdraw(net)` (1% fee lost). If triggered and within 120s, owner can `cancelTransfer()` (sets lastCheckIn=now) then withdraw. If first claim succeeded, profit already realized; if later step fails, retry. If a copycat drains the shared balance, claims revert and D is unrecoverable through claims unless contract receives new funds; stop and report. Bridge failure: Relay/Across quotes refund/resolve to depositor per order policy; never reuse the same owner across chains if you need isolated recovery.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The deployed-code bug is real and fork-proven at fresh pins on all three value-bearing V3 vaults; all state matches the dossier, and our optimized D captures 100% of B0. The decisive blocker is **economic**, not a false positive:

1. Gross maximum is only **$5.180** across Base/BSC/Ethereum; after gas **$5.019** local and after realistic ETH-treasury bridges **$4.897** all-in — below the $5 GO floor, with the bridge gas/price variance alone larger than the modeled margin.
2. The exploit is non-atomic (~5 min, 7 transactions × 3 chains), cannot use an atomic flashloan (120s challenge), requires cross-chain funding/repatriation for a <$5 return, and is copycat-prone against shared B0 balances. Capital ($5.61 all-in) is under $500 and not binding.
3. Siblings are zero-value old variants and fixed V11; no other chain/new deployment has value; no duplicate dossier.
**What would flip the verdict:** a new vulnerable V3/V4 vault receiving meaningful native deposits (B0 such that 3-chain all-in net >$5 after gas/bridge; roughly B0 > ~$5.3 total after costs) or a substantial price/gas change; absent fresh deposits, NO-GO. Parent caveats: prices are a 21:07Z snapshot; bridge quotes are live quotes not execution; Base L1 fee estimate 31e9 wei is tiny; exact broadcast gas can vary; no broadcast/sign/transfer occurred.

## 11. Evidence index

- `evidence/pinned_headers.json` — raw headers for all chains at fresh pins (Base 74760730, BSC 141277100, Ethereum 26702475, plus Polygon/Arbitrum/Optimism/Avalanche).
- `evidence/mokee_live_state.json` — raw `eth_getCode`/`eth_getBalance`/`eth_call` for all 15 Mokee vaults (V3/V4/V11/legacy), config, deployer nonce/balance, gas prices, and full plan enumeration for the three vulnerable vaults.
- `evidence/mokee_lender_liquidity.json`, `evidence/lender_liquidity_summary.json` — Aave V3/Balancer V2/Uniswap/Pancake balances and 5 bps premium at head/pins.
- `evidence/fork_base_original.log`, `fork_base_optimized.log`, `fork_bsc_optimized.log`, `fork_eth_optimized.log` — deployed-bytecode fork tests, exact 2-claim drains to 0, and negative control `MOKEE: Already claimed` without reset.
- `evidence/mokee_optimized_test.sol` — source of the optimized/control fork test used for fresh pins.
- `evidence/bridge_quotes.json` — raw Across (Base/Arb/ETH) and Relay (BSC/Polygon) quotes; `evidence/prices.json` raw DefiLlama snapshot; `evidence/calculations.json` exact arithmetic/all-in numbers.
- `evidence/script_stage1_dryrun.log` — guarded stage-1 dry-run at Base pin (exit 0, no key/broadcast).
- `evidence/unverified.md` — UNVERIFIED items (bridge quotes indicative; gas can vary; ERC20 custody not re-scanned line-by-line beyond source/known-empty assertion; other Mokee wallets beyond deployer nonce scan presumed none).
