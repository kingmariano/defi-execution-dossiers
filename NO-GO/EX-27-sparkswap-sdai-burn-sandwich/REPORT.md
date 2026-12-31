# EX-27 — Sparkswap — PulseChain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:55:00Z / PulseChain block **28367912** (0x1b0dc28, hash `0x8a6aca5bd836a9bd75d9c42367b4c46063e851dabb9b149eb2c469cbc58456d3`, timestamp 2026-12-22T00:24:35Z)
**Dossier:** `extractables/executable_now/EX-27-sparkswap-sdai-burn-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The unguarded public `0x99af...` SDAI minter/burner trigger is **live and still exploitable** at live block 28367912: `0xe1423962()` mints 1,000 sDAI, burns 723.091429452209598195 sDAI held by the sDAI/SPARK pair, syncs, and market-sells 404,151.77 SPARK to WPLS with `amountOutMin=0` to fixed treasury `0x3CD924...`. The dossier's claimed `26.7008 DAI` profit is wrong by ~45×: it is 26.7008 **sDAI**, and the live sDAI/DAI pool prices sDAI at **0.02229123 DAI**, so the dossier-size profit is **14,923.673504 SPARK = $0.60 gross / $0.57 exit-net** (not $26.70). Even with *free* external SPARK inventory at the theoretical optimum size (36,065,269.43 SPARK, ~$1,418), gross profit is only **80,717.575431 SPARK = $3.25 ($3.11 exit-net)**, still **<$5**. Buying 2.02M SPARK on-market from the same pool and running the full cycle **loses 332,179.24 WPLS (~$1.59)**. Verdict: **NO-GO** (`no_go`) — the bug is real and permissionless, but profit is below the $5 floor at every live-liquidity-feasible size and the trigger is one-shot.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Sparkswap, PulseChain mainnet, chain ID 369. Dossier pin 28363000; live pin **28367912** (query-time latest was 28367951; all evidence reads pinned to 28367912).
- **Target:** `0x99Af6805aE3facA9aEc1987b4ba75868291D0Dcf` (SDAI minter/burner). Runtime **4,289 bytes**; sha256 of 0x-prefixed runtime hex = `52366ab65d5290e8344de992929b2d19dfc00bf986a75d8de6adac4f9ed97950` (matches dossier) and sha256 of raw bytes = `8cfa2f34c223b7f6acc38e0caafc9baaff45b1790c1b7a74aafec4bdebbc6d79`. Code unchanged.
- **Supporting contracts/live state at pin** (`evidence/rpc_reads.json`, `evidence/pinned_block.json`):
  - SPARK/WPLS pair `0x33208439e1B28B1d6fCfbB6334e9950027Ee3B52`: `getReserves()` = **44,322,655.445592306579002479 SPARK / 365,029,453.095159824212528836 WPLS** (fee=50 → 0.5%; identical to dossier pin).
  - sDAI/SPARK pair `0x9095D464A29Abd1B840C1C5205FB602ae5b011FF`: `getReserves()` = **723.091429452209598196 sDAI / 404,151.769779602760178365 SPARK** (fee=50; identical to dossier pin; not yet triggered).
  - sDAI `0x30FCB23A906493371b1721C8feb8815804808D74`: `totalSupply` 700,795.078373755147069842; minters `[0x7c84…, 0xbb3941…, 0xdB131a…, 0x99Af68…]`; burners `[0x17d131…, 0xbb3941…, 0xdB131a…, 0x99Af68…]`; owner `0x7c84F47216233b20e1c3e24C2Fb5EB75Ba401703`. No pause on 0x99af/SPARK (`paused=false`), no caller check/role storage in 0x99af.
  - sDAI/DAI pair `0xf32B9398a7277609772F328Fc2005D7DA5420E77`: `getReserves()` = **4,327.008657505009358889 sDAI / 96.454349853077776522 DAI** (`0xefD766…`, "Dai Stablecoin from Ethereum"). This gives **1 sDAI = 0.02229123107618051068 DAI**, not ~$1.
  - WPLS/DAI PulseX V2 pair `0xE56043671df55dE5CDf8459710433C10324DE0aE`: reserves **64,684,707,213.68 WPLS / 308,721.79 DAI** → WPLS ≈ $4.773e-6; SPARK/WPLS spot ≈ 8.2363 WPLS/SPARK ≈ **$0.0000393 DAI/SPARK** (DexScreener SPARK $0.00004028 on 2026-12-22).
  - Treasury `0x3CD924A1b850ecdB093D77B682150E29bE75C21e`: no code; WPLS balance 0 at pin (it receives per call).
- **Bug path in deployed code:** `cast call --from 0x...bEEF 0x99af 0xe1423962 --trace` at pin `evidence/traces/trigger_e1423962.txt` succeeds with no caller restriction:
  1. `sDAI.mint(0x99af…, 1000e18)`
  2. `sDAI.burn(pair9095, 723091429452209598195)` (leaves 1 wei)
  3. `pair9095.sync()` → reserves (1 wei sDAI, 404,151.769779602760178365 SPARK)
  4. `router 0x76C088… swapExactTokensForTokens(1000e18 sDAI, 0, [sDAI,SPARK,WPLS], treasury, deadline=now+150)` → 404,151.769779602760177958 SPARK swapped to 3,282,065.150502914086864986 WPLS sent to treasury.
  Router caller gate is satisfied by EOA (`msg.sender == tx.origin`) or whitelisted contracts; the trigger contract is whitelisted, the router is a whitelisted periphery. The searcher must call the router from the same EOA (`attacker`) for tx1/tx3.
- **Live fork reproduction** (`evidence/fork_tests/Ex27Live.t.sol`, `live_dossier_fullcycle.log`): at pinned block, EOA sandwich with A=2,020,758.8488980138 SPARK reproduces exactly: front-sell 15,840,618.920577677033080428 WPLS; trigger sends treasury 3,003,915.303049307677860299 WPLS (vs 3,282,065.150502914086868262 without sandwich); buy-back yields **2,035,682.522402014002684977 SPARK**, profit **14,923.673504000202684977 SPARK**; negative control (trigger only) succeeds and sends 3,282,065.15 WPLS to treasury.
- **Guards/upgrades/pause:** 0x99af has no owner/upgrade/pause; sDAI owner could remove minter/burner roles (privileged). Trigger is one-shot: after call pair 9095 holds 1 wei sDAI / 407 wei SPARK and cannot be repeated until reseeded.
- **What changed since dossier:** pair reserves/state unchanged; block time advanced ~14.3 h and SPARK/WPLS/DAI prices moved slightly; USD valuation was never $0.0018/SPARK on a $1 sDAI basis — the dossier's economics assumed sDAI=$1. The dossier's own MasterChef address string also has a 41-hex typo (actual 40-hex `0x63c2a0083861F8C496A0A29BD8BA223E1180664e`; test capital only).

### Difference table (dossier vs live)

| Item | Dossier claim (pin 28363000) | Live observation (pin 28367912) | Difference |
|---|---:|---:|---|
| 0x99af runtime/hash | 4,289 B sha256 `52366a…` | 4,289 B sha256 `52366a…` (hex-string) | match; code unchanged |
| sDAI/SPARK pair reserves | 723.091429452209598196 / 404,151.769779602760178365 | same | unchanged; not triggered |
| sDAI value | implicitly 1 DAI | 0.022291231 DAI (sDAI/DAI pool) | **~44.86× overvaluation in dossier** |
| Dossier profit | 14,923.673504 "DAI" = 26.7008 DAI | 14,923.673504 SPARK = 26.7008 sDAI = **0.59519 DAI** (exit-net 0.5722 DAI via WPLS/DAI; $0.60 gross at DexScreener) | **$26.70 → ~$0.60; ~45× smaller** |
| Max free-inventory profit | not optimized | A=36,065,269.43 SPARK → 80,717.575431 SPARK = **$3.25 gross / $3.11 exit-net** | still <$5 |
| Capital at dossier size | ~3,616 DAI | 2,020,758.85 SPARK ≈ **$79.4** (plus gas/bridge) | fits $500, but edge tiny |
| On-market acquisition | "assumes outside pool / no flash loan" | full-cycle buy+sandwich+sell loses **$-1.59** at 2.02M; **$-0.39** at 500k | not profitable from DEX |
| Capital at optimal max | n/a | 36.07M SPARK ≈ **$1,418 > $500** (shortfall ~$918) | capital-gated at max size, moot <$5 |

## 2. Cross-chain funding and repatriation (ETH treasury)

(Full detail: `evidence/cross_chain_routes.md`; addresses in `broadcast/addresses.json`.)

- **ETH → PulseChain:** Official PulseChain Bridge (OmniBridge + AMB, 5-of-8 validators). Ethereum token mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D`, PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`; PLS mediators `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF` → `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996`. Assets: DAI (`0x6B17…` → `0xefD766…`), USDC, ETH→PLS/WPLS. Fee **0% inbound** (public measurement 2026-10-17/19; live fee-function call not callable — UNVERIFIED), min **0.018 token** (on-chain `minPerTx(0x0)=1.8e16` verified), time 65 ETH blocks (~13 min) + signatures, usual **13.7–18.9 min**, long tail up to ~8–9 h on gas spikes. LiFi and Relay did not support chain 369 at check; no second verified bridge; CEX fallback UNVERIFIED.
- **Gas token acquisition:** bridge ≥0.018 ETH ($26.70) via PLS mediator for native PLS, or bridge DAI/USDC (min 0.018) then swap a small amount to WPLS/PLS on PulseX, or ≥50,000 WPLS via WPLS route. Gas at pin: 627,653–701,397 gwei; 730,751 gas ≈ 459–513 PLS ≈ **$0.0022–0.0025**.
- **PulseChain → ETH:** profit SPARK → WPLS on pair `0x3320…` (0.5%) → DAI/USDC on PulseX pair `0xE560…` (~0.25% assumed, UNVERIFIED), then bridge DAI/USDC back via PulseChain token mediator `0x4fD0…` → Ethereum claim tx. Fee **0.30% outbound** (public measurement; UNVERIFIED live call), min 0.018 token (50,000 WPLS for WPLS), 65 PulseChain blocks (~11 min) + signatures, **12–16 min** typical, plus Ethereum claim gas (at 0.08 gwei, gas is cents).
- **Fallbacks:** none verified for 369 (LiFi/Relay omitted 369); native OmniBridge is canonical; if bridge delays, hold DAI/USDC on PulseChain and retry. All-in capital from ETH at dossier size (~$80) requires inbound capital bridge + outbound claim and approvals; bridge/swap fees and gas consume a material share of the $0.57–$3.11 gross edge.
- **Net repatriated value after all bridge/swap costs:** dossier-size gross exit net **~$0.57**; after inbound/outbound bridge/swap/gas (~$0.3–$0.8) estimated **~$0.0–$0.3**; max free-inventory exit-net **$3.11** before bridge, **~$2.5–$2.9** after; either way **<$5** and negative for any on-market SPARK acquisition.

## 3. Private mempool / front-running

- PulseChain 369 is EVM. No Flashbots Protect, MEV Blocker, bloXroute, Merkle, Titan, or documented sequencer private endpoint for chain 369 was found. The package therefore submits the 2 approvals + 3 exploit calls via the configured direct RPC using `forge script … --broadcast` (`broadcast/run.sh`); to minimize exposure send all 3 same-EOA nonce-ordered calls together against a reliable validator/RPC near the same block with tight min-outs/deadline.
- A public mempool exposes tx1 (front-sell); a searcher seeing it could copy the sandwich if they have SPARK inventory (they would need ~2M SPARK / external inventory, same constraint as us). Copying requires capital and has the same sub-$5 ceiling, so copycat risk is economically unattractive; griefing via the public trigger (anyone calling `0xe1423962`) permanently destroys the pair and any future edge. Worst-case ordering risk: our tx1 lands, trigger is front-run/consumed by someone else → we are left holding WPLS; unwind WPLS→SPARK at a loss (~1% round trip + slippage).
- For a profitless-but-observable call, a searcher could also just call the trigger themselves; that ends the opportunity but gives them/tressury proceeds, not attacker profit. No private-mempool guarantee can be claimed on PulseChain; flag as UNVERIFIED.

## 4. Flashloan feasibility

All hypotheses tested/re-derived; **flashloan impossible/irrelevant** because the maximum edge with **free** external SPARK inventory is already **<$5**:

| Hypothesis | Provider/asset/fee | Math / result | Feasibility |
|---|---|---|---|
| Atomic flashloan of required asset SPARK | No SPARK money market/lender identified in protocol/DeFiLlama; no verified provider | Even at **0 fee**, arbitrary A SPARK inventory max profit 80,717.575 SPARK = **$3.25 gross / $3.11 net** (A=36.07M SPARK); at dossier A=2.02M profit $0.60/$0.57 | **Not useful** (<$5 bound; any positive fee only reduces) |
| Acquisition-only flashloan (WPLS/DAI → buy SPARK on-market) | Any WPLS/DAI lender; fee ≥0 | Full-cycle buy+sell SPARK from same pool is negative: **-332,179.24 WPLS (-$1.59)** at A=2.02M; **-82,162.16 WPLS (-$0.39)** at A=500k; repayment impossible profitably | **Not feasible** |
| LP/receipt token flashloan | SPARK/WPLS LP token; no lending market/receipt collateral found | LP token does not provide SPARK inventory without impermanent exposure; no verified lender | **Not feasible** |
| Flashloan + collateralized loop | No SPARK collateral market/lending pool identified | No borrow/loop path; max free-inventory profit <$5 | **Not feasible** |
| Non-atomic substitute | Own capital | Dossier size capital ~$79.4 SPARK + ~$5 gas/bridge = ~$85 fits $500; profit $0.57 net (<$5); optimal max size ~$1,418 capital, profit $3.11 | **Economically useless** |

Fork proof: `evidence/fork_tests/live_dossier_fullcycle.log` (dossier-size sandwich exact numbers; full-cycle negative); `max_profit.log` (max free-inventory A=36,065,269.428826...e18 → profit 80,717.575430890196557733 SPARK).

## 5. Minimum capital and loopability

- **All-in minimum at dossier size:** A=2,020,758.8488980138 SPARK at on-chain spot (8.2363 WPLS/SPARK × $4.773e-6) ≈ **$79.43**; plus gas ~$0.0025, approvals, inbound bridge/capital friction ~$5 → **~$85** all-in. **Fits $500** (no capital shortfall at dossier size). At max-profit size A=36,065,269.43 SPARK ≈ **$1,418**, exceeding $500 by **~$918**, but max profit is only $3.11 so capital gate is moot.
- **Minimum for >$5 profit:** impossible at any A with live reserves; gross max is $3.25. No loop size clears $5.
- **Loopability:** **0 loops / not loopable.** Trigger `0xe1423962` permanently drains pair 9095 (sDAI to 1 wei, SPARK to 407 wei); one-shot per pair state. Other selectors (`0x13ef2625`, `0x4615cbbd`) each affect separate pairs and are also one-shot; none exceeds $5. No cumulative/decay schedule; stop condition is immediate (don't execute).

## 6. Maximum profit and siblings

- **Optimized size against live reserves** (`evidence/calculations.py/.txt`): maximize profit(A)=s(A)−A over A∈(0, X):
  - `A_opt = 36,065,269.42882625356 SPARK`; profit **80,717.5754308902 SPARK** = **$3.2513** at DexScreener $0.00004028, or **$3.1120** after SPARK→WPLS→DAI exit (0.25% PulseX fee assumed). This is the live-liquidity-capped free-inventory maximum; still **<$5**.
  - Dossier size A=2,020,758.8488980138 SPARK: profit **14,923.673504 SPARK** = **$0.6011** gross; exit **120,190.697 WPLS → 0.5722 DAI (~$0.57)**; the dossier's `0.5952 DAI` value is actually sDAI/DAI conversion of 26.7008 sDAI.
  - Full-cycle acquisition from SPARK/WPLS pair (start WPLS, buy A, sandwich, sell all SPARK) is negative: A=500k → -82,162.16 WPLS (-$0.39); A=2.02M → -332,179.24 WPLS (-$1.59).
- **What caps total:** SPARK/WPLS pool depth (~$3.57k total per DexScreener; 44.3M SPARK/365M WPLS), victim sale fixed at 404,152 SPARK (~$16.3), 0.5% round-trip fee, and one-shot pair destruction. There is no way to repeat or scale beyond the pool.

### Sibling table (live at pin; full JSON `evidence/siblings.json`)

| Target / selector | Chain | Address | Value / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| 0x99af `0xe1423962` sDAI/SPARK | PulseChain | `0x9095D464…` / `0x99Af6805…` | 404,151.77 SPARK + 723.09 sDAI ≈ $32 pool value; victim 404k SPARK ≈ $16.3 | **$3.11–$3.25 max** (free inventory); $0.57–$0.60 dossier size | LIVE unguarded; **<$5** | traces/trigger_e1423962, calculations |
| 0x99af `0x13ef2625` sDAI/DAI→USDC | PulseChain | `0xf32B9398…` | 4,327 sDAI + 96.45 DAI; forced ~96.45 DAI into ~$102.7k DAI/USDC pool | **≤$0** (best sandwich -0.83 USDC due fee>impact) | LIVE unguarded; not profitable | traces/trigger_13ef2625, calculations |
| 0x99af `0x4615cbbd` bSpark/WPLS | PulseChain | `0x8B951EB2…` | 4,913,937.5 WPLS (~$23.4) + 899,448,484,077,228.5 bSpark; forced 2,583,352.9 WPLS to treasury | **$1.77 max** using *all* outside-pair bSpark supply for free (unattainable); full-cycle negative (-10,383 WPLS at all outside supply); arbitrary-A $8.05 needs 89.8% total supply inventory | LIVE unguarded; no bSpark DEX pairs; not executable | traces/trigger_4615cbbd, calculations |
| 0x99af `0xdef1b4aa(address)` | PulseChain | `0x99Af6805…` | pulls SPARK via transferFrom(arg0) if allowance | n/a | Requires victim standing allowance; no known allowance; UNVERIFIED | c-decompiled.yul |
| Other SDAI minters/burners | PulseChain | `0xbb3941…` paused, `0x17d131…` paused, `0xdB131a…` active | n/a | n/a | 0xbb/0x17 paused; 0xdB131a has 44 selectors, none matching public triggers; not fully audited | rpc_reads, UNVERIFIED |
| SPARK other DEX pools | PulseChain | PulseX pairs `0x1B04…` ($51.6), `0xEEA3…` ($44.5), `0x0778…` ($0.47); SparkSwap SPARK/DAI `0x75c4…` ($4.06) | <$60 each | dust | too thin | DexScreener 2026-12-22 |

**Duplicate/overlap check:** only EX-27 targets Sparkswap/PulseChain in `extractables/`; no prior report overlap; no other EX on PulseChain. Metropolis/others unrelated.

## 7. Timing, locks and maturity

- No oracle/epoch/lock gate: trigger is permissionless now (`eth_call`/fork succeeds at pin); best window is immediate, before anyone else calls the public trigger (anyone can consume it).
- **Maturity:** 0 days; no funds locked >24 h. One-shot decay after trigger: pair destroyed; no future rounds.
- **Dated calendar:** T0 2026-12-22 00:55 UTC preflight/fund (ETH→PulseChain ~14–19 min + PLS gas); T1 approvals + tx1/tx2/tx3 same block; T2 exit SPARK→WPLS/DAI + bridge back ~12–16 min + Ethereum claim; expected edge $0.57 gross → ~$0 after costs. Because edge <$5, do not execute.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: trigger reverts if sDAI owner removes minter/burner roles; router/periphery gate; pair already drained by copycat | L | H | Preflight code hash, roles, reserves; dry-run; act before public trigger consumed | H if state changes; low likelihood short-term |
| Market: SPARK/DAI thin (~$3.57k liquidity), 45× valuation error in dossier, exit slippage/fee | H | H | Re-derive at live price; cap size; **NO-GO <$5** | H (edge is structurally tiny) |
| Execution: 3 txs split across blocks, nonce/gas/RPC failure, partial fill leaves WPLS/SPARK | M | M | Send 3 same-EOA nonce-ordered txs together via direct RPC; nonzero min-outs; rollback sell WPLS→SPARK | M (round-trip ~1% loss) |
| MEV/front-running/copycat: public trigger and thin pool; searcher can observe front-sell/copy trigger | M | M | Direct RPC, atomic-ish same-block ordering, tight deadline; edge <$5 so copycat uneconomic | M (grief/front-run consumes one-shot) |
| Bridge: OmniBridge upgradeable proxies, 5-of-8 validators, relay delays during gas spikes, 0.3% outbound + ETH claim | M | H | Bridge only small gas/capital; verify bridge UI; allow time/fallback hold on PulseChain | M; fee small but claim/delay risk |
| Regulatory/legal: PulseChain obscure jurisdiction, privacy/bridge tokens, securities/sanctions/KYC | M | H | Use clean funds/own wallet; no mixer; legal review; small size | M (policy/legal could forbid) |
| Counterparty: SparkSwap owner `0x7c84…` can pause SPARK, remove roles, upgrade/withdraw feeTo; fixed treasury EOA | L | H | Preflight live state; small exposure; accept | M (admin could disable anytime) |
| Token behavior: sDAI/SPARK standard ERC20 (no fee-on-transfer/blacklist found); decimals 18; treasury fixed | L | L | Verify balances/decimals in preflight | L |

- **Worst-case loss including gas/bridge:** dossier size capital **~$85** (SPARK ~$79.4 + bridge/gas ~$5); if SPARK price collapses or tx2 is consumed, loss up to ~$20–80 (SPARK/WPLS liquidity thin; round-trip fee ~$0.8 + gas). At max size capital ~$1,418 at risk. Never risk more than $500 budget; outcome still NO-GO.

## 9. Execution package

- **Files:** `broadcast/README.md` (exact commands/env/addresses/expected output/abort conditions/explorer/bridge/private mempool); `broadcast/run.sh` (preflight + dry-run default + chain-id 369 + code-hash + profit gate + `CONFIRM_BROADCAST=YES` gate); `broadcast/Ex27Sandwich.s.sol` (standalone `vm.startBroadcast(PRIVATE_KEY)` script, no forge-std; approvals + front-sell + trigger `0xe1423962` + back-buy); `broadcast/unsigned_txs.json` (unsigned calldata templates); `broadcast/addresses.json`; `broadcast/foundry.toml`.
- **Commands / env names:** see `broadcast/README.md`; env: `RPC_URL`, `PRIVATE_KEY`, `EXPLOIT_AMOUNT_SPARK`, `MIN_OUT_FRONT_WPLS`, `MIN_OUT_BACK_SPARK`, `DEADLINE_SECONDS`, `MIN_PROFIT_USD`, `CONFIRM_BROADCAST`. No keys/secrets/RPC keys in any file.
- **Preflight / dry-run:** default `./run.sh` checks chain-id, code hash, pair not drained, sender SPARK balance, expected profit; at live state it aborts at `MIN_PROFIT_USD=5`; override `MIN_PROFIT_USD=0.01` to run forge simulation (still needs funded SPARK; `forge script` without `--broadcast`).
- **Simulation/fork evidence:** `evidence/fork_tests/Ex27Live.t.sol` + `live_dossier_fullcycle.log`, `max_profit.log`; pinned block 28367912. Scripts compiled successfully with `forge build` in scratch (no artifacts left in output).
- **Private-mempool submission command:** no private builder endpoint on PulseChain; guarded broadcast command is `CONFIRM_BROADCAST=YES MIN_OUT_FRONT_WPLS=… MIN_OUT_BACK_SPARK=… ./run.sh` (invokes `forge script … --broadcast` via configured `RPC_URL`); prefer direct validator/RPC and same-block nonce ordering.
- **Rollback/exit plan:** if tx1 lands and tx2/3 fail, swap WPLS→SPARK (or SPARK→WPLS) on `0x3320…` to restore target asset; if tx2 lands but tx3 fails, attacker holds WPLS—swap WPLS→SPARK/DAI; costs are pool fees/slippage (~1%) + gas (~$0.003). No funds are locked in a contract.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

- Decisive numbers: dossier-size gross profit **14,923.673504 SPARK = $0.60** (exit-net **$0.57** via 0.25%-fee DAI route); theoretical free-inventory maximum **80,717.575431 SPARK = $3.25 gross / $3.11 net**; on-market acquisition full cycle **-$1.59** at 2.02M SPARK; trigger one-shot. Everything is **<$5**, failing the campaign economic floor.
- Exact blocker: **profit below $5 at every live-liquidity feasible size** (and dossier miscalculated sDAI as $1 instead of $0.02229; its 26.7008 "DAI" is 26.7008 sDAI = 0.5952 DAI). Not a false positive: the bug and permissionless trigger are live, code hash matches, and fork test reproduces exact dossier SPARK numbers.
- What flips to GO: (a) SPARK/USD re-rates above ~$0.000062 (1.54× current and >$5/80,717.575; requiring no inventory cap/exit slippage) or the victim SPARK amount/pair liquidity grows such that the forced-sale value and max extraction exceed $5 net after costs; (b) a free external SPARK inventory/borrow source with zero fee appears making the max still >$5 only if price/liquidity changes; (c) combined multi-trigger extraction >$5 after verifying external bSpark supply/holders (currently impossible: all outside bSpark inventory free yields $1.77) — none is true today.
- Residual caveats for parent: PulseChain bridge fee live call UNVERIFIED (published 0/0.30%); PulseX exit fee assumed 0.25%; no private mempool endpoint; MasterChef address typo in dossier; all listed in `evidence/UNVERIFIED.md`.

## 11. Evidence index

- **Pinned oracle:** `evidence/pinned_block.json` (block 28367912 hash `0x8a6aca…`, timestamp 1797899075 / 2026-12-22T00:24:35Z); `evidence/rpc_reads.json` (54 raw RPC reads, exact calls/results; public RPC `https://rpc.pulsechain.com`).
- **Code/source:** `evidence/code_hashes.txt`; read-only dossier/wave refs in `evidence/source_refs.md`; trigger traces `evidence/traces/trigger_e1423962.txt`, `trigger_13ef2625.txt`, `trigger_4615cbbd.txt`.
- **Fork/VM proof:** `evidence/fork_tests/Ex27Live.t.sol`; `live_dossier_fullcycle.log` (PASS: dossier sandwich + full-cycle loss), `max_profit.log` (PASS: A=36,065,269.43 → 80,717.575430890196557733 SPARK).
- **Arithmetic/siblings:** `evidence/calculations.py`, `evidence/calculations.txt`, `evidence/siblings.json`.
- **Bridge/gas routes:** `evidence/cross_chain_routes.md`.
- **UNVERIFIED (exact blockers):** `evidence/UNVERIFIED.md` — live PulseChain bridge fee function reverted (published 0%/0.30% used; minPerTx verified on-chain); PulseX WPLS/DAI fee assumed 0.25%; no private mempool/builder endpoint for 369; no SPARK flashloan lender identified/exhaustive scan not performed (moot: free-inventory max $3.25); 0xdef1b4aa allowance holders not exhaustively scanned; 0xdb131a sibling minter selectors checked only; dossier MasterChef address 41-hex typo.
