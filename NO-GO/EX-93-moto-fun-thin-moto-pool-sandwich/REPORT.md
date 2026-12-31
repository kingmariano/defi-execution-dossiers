# EX-93 — moto.fun — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:15:59Z / Ethereum block 26702554
**Dossier:** `extractables/conditional/EX-93-moto-fun-thin-moto-pool-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The graduation sandwich bug is **real** (deployed `LaunchpadCurve` 400 bps `_motoFloor`
  checked against the 1.86 WETH MOTO/WETH pool) and fork-reproduced at fresh pin **26702554**;
  but at current state there are **0 Frozen tokens** (70 Trading / 6 Graduated / 76 total),
  unchanged from the dossier block, and no new launches/trades since.
- **The trigger requires another actor:** a third party must buy a curve token to its floor
  (`status=Frozen`). Forcing the floor yourself requires **~4.0486 ETH (~$6,194, >$500)** and
  loses at least **0.6436 ETH (~$985)** in the sweep (best of 54 scenarios across top 3 tokens;
  +0.015 ETH keeper bounty included). So it is neither permissionless nor within budget.
- **Conditional upside if a floor buy occurs:** fork-proven max at x=0.0522 WETH front-run
  gives **+0.168139967806585468 ETH** (includes 0.015 keeper bounty) = **$257.26 gross**;
  gas 2,213,738 at 0.247 gwei + 1 gwei tip = 0.002761 ETH ($4.22) → **net ≈$253.03**; min
  capital 0.0522 ETH + gas ≈ **$84.09** (under $500). Dossier's x=0.03/+0.09074 ETH is not the
  max; its claim that x=0.05 reverts is **wrong** (x=0.05 succeeds; max accepted is ~0.0522).
- **The trigger cannot be manufactured profitably; current expected net = $0.** **NO-GO**
  (decided by victim-gate + negative-EV forced trigger), not a false positive.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet chain id **1**. Dossier block **26692000**
  (`0x1c2a61764b6b9888c4bc4cafad4a6512eb5bba6d6296a7d48f710391c4bf5687`, ts 1798015691).
  Fresh pin **26702554** (`0x1b1dc01c98b4408d9c286bbe9ca49f0c9ccfabe2fef39dae3489f9a5539e9561`,
  ts 1798143359 = 2026-12-24T20:15:59Z), +10,554 blocks / +127,668 s. Supplemental reads at
  26702579/26702585 identical.
- **Contracts / runtime hashes:** `LaunchpadCurve` proxy
  `0xb65b67e986d7B097652920d72202F2c78319BC2C` 141 B keccak
  `0x71131682db44515d01a428f2cab13c0e7a03b9ed31a77eebb3e134e28c6376f3`; EIP-1967 impl
  `0xbd0b76c22cb7e918a826d59a80faf366552b0a2c` 24,144 B keccak
  `0x390f270a27bca54bd8c81633a36a7dcba960a8849ab035423f85a81e965249f8`; `MOTO` 17,443 B
  keccak `0xc5c0cfce2b79e44fa182fde9b4c0971481bef79c07c47081159c3510bcd7a00b`; pair
  `0x302C53B6176F750e5547D775645dc8778524fCc1` 82 B keccak
  `0x14044459af17bc4f0f5aa2f658cb692add77d1302c29fe2aebab005eea9d1162`; `FeeRouter` proxy
  `0x9f846ef584FD44D075B5E8dF00dDB4416da61a80` (EIP-1967/target `0x181aff…`). All hashes are
  **identical at dossier block 26692000 and fresh 26702554**.
- **Verified source (Etherscan V2, solc 0.8.26) bug path:** `graduate(token)` is permissionless
  and only requires `curves[token].status == Frozen`; `_graduate` calls
  `MotoFloorMath.graduationSplit` (bounty 0.015, `wethAmt=pot-bounty`, `motoLegWeth=wethAmt/2`,
  `wethLp=wethAmt-motoLegWeth`, token legs from curve price), then `_motoFloor(motoLegWeth)`
  computes 3-minute TWAP Q112 `(cumulative-refCum)/elapsed`, reconstructs reserves
  `rW'=sqrt(k<<112/twap)`, `rM'=k/rW'`, computes `expectedOut` net of live
  `feeRouter.protocolFeeBps()=70` and `motoFactory.swapFeeBps()=30`, and sets
  `minMotoOut = expectedOut*(10000-maxTwapDeviationBps)/10000` with live
  `maxTwapDeviationBps=400`; `GraduationSeeder.seed` swaps `motoLegWeth` WETH→MOTO on
  `FeeRouter` [WETH,MOTO] into the 1.86 WETH pair and enforces `motoOut >= minMotoOut`.
  `pokePriceCheckpoint()` is permissionless and rate-limits only if last checkpoint <180 s old.
- **Live state at pin 26702554:** all 76 dossier tokens still exist (no `TokenCreated` since
  dossier on BlockPi); status counts **70 Trading (1), 6 Graduated (3), 0 Frozen (2)**;
  `sum(realEth)=1,185,069,808,273,550,473 wei` = contract ETH balance exactly; top Trading
  token `0x95F920…` `realEth=114,478,983,747,741,540`, `tokenReserve=915,658,324,911,934,952,303,197,824`,
  params `(virtualEth 1.333333333333333333 ETH, floor 200,000,000e18, virtualTokens
  66,666,667e18)`. `maxTwapDeviationBps=400`, `protocolFeeBps=70`, `creatorFeeBps=50`,
  `graduationBounty=0.015 ETH`, `launchesPaused=false`, `allBuysPaused=false`,
  `nextParamsId=0`, `raiseBand=(0,0)`. Curve checkpoints stale:
  `motoPriceTimestampLast=1795494347`, `Prev=1795494083` (vs pin ts 1798143359; 2.65M s old),
  `twapRef()` = `(false,0,0)`.
- **MOTO/WETH pair:** reserves at both dossier and fresh blocks are identical:
  MOTO `125,575,251.700622499582398916`, WETH `1.864879247473568532`,
  `blockTimestampLast=1798010999`, totalSupply `15,164,529.346103733686918`; factory
  swapFeeBps=30, factory has 22 pairs; FeeRouter protocolFeeBps=70. Pair has had no swap since
  before the dossier.
- **Fork proof at block 26702554 (deployed code, no state overrides, only attack EOA/keeper
  funding and permissionless warps/pokes; `evidence/MotoLiveFresh.t.sol`):**
  - Warm TWAP: `twapRef()` false before; `pokePriceCheckpoint()` → warp 181 s → poke → warp
    12 s → `twapRef()` true.
  - Current-state victim-trigger sweep (victim buys token 0x95F9 with 6 ETH to floor, keeper
    graduates, attacker front+back-runs MOTO; PnL excludes keeper bounty): x=0.005 → +0.015670
    ETH; 0.01 → +0.031115; 0.02 → +0.061350; 0.03 → +0.090740 (dossier value); 0.035 →
    +0.105130; 0.04 → +0.119321; **0.05 → +0.147124 (succeeds!)**; 0.08 → graduate reverts;
    fine sweep: 0.0522 → **+0.153140**, 0.0525 → reverts `MotoOutBelowFloor`-class floor check;
    atomic post-freeze one-tx test at 0.05 = +0.162124 incl. 0.015 bounty; at 0.0522 =
    **+0.168139967806585468 ETH incl. bounty**, gas 2,213,738.
  - Forced self-trigger sweep (54 scenarios: top 3 tokens × front x 0/0.01/0.03/0.05/0.1/0.2
    ETH × token-sale 0/50/100% to WETH pool vs MOTO pool; attacker buys 6 ETH to floor and
    self-graduates incl. 0.015 bounty): best **-0.643586893228438302 ETH** (token 0x95F9,
    front 0.05, 50% split), other top tokens −0.650719 / −0.653851 ETH; x≥0.1 graduate reverts.
    This exactly matches dossier's −0.658586893 ETH + 0.015 bounty = −0.643586893 ETH.
  - Unauthorized controls from dossier verified live (code hashes + prepared functions; no
    admin/role path changed).

### Difference table (dossier vs live)

| Item | Dossier claim | Fresh live observation | Difference / note |
|---|---|---|---|
| Pin block | 26692000 | 26702554 (+10,554 blocks) | State unchanged |
| Token counts | 70 Trading / 6 Graduated / 0 Frozen | same 76; 0 Frozen | No new launches/graduations |
| Curve/impl/pair code | hashes listed | identical at both pins | no upgrade/redeploy |
| MOTO/WETH reserves | 125,575,251.70 MOTO / 1.864879247 WETH | identical | no swap since dossier |
| Max sandwich x | x=0.03 → +0.090740 ETH; "x=0.05 reverts floor check" | **x=0.05 succeeds +0.147124 ex-bounty; max x≈0.0522 → +0.153140 ex-bounty / +0.168140 incl. 0.015 bounty**; x=0.0525 reverts | Dossier understated max by ~1.7× ex-bounty (1.85× incl. bounty) and x=0.05 revert claim is WRONG |
| Gas / net | 10 gwei, 765,425 gas for two trade txs, net ~+0.0831 ETH (~$126 at $1525) | Atomic one-tx gas **2,213,738** at live basefee 0.247 gwei + 1 gwei tip = 0.002761 ETH ($4.22); net **$253.03** incl bounty; basefee-only net $256.42 | Dossier omitted keeper bounty and used 10 gwei; live gas far lower, conditional net higher |
| Forced attack | best −0.658586893 ETH ex-bounty | −0.643586893 ETH incl. 0.015 bounty; requires 4.0486 ETH ($6,194) | Exact match after bounty; negative EV confirmed |
| Trigger | conditional on floor-hitting buy by another actor | confirmed 0 Frozen; forced trigger loses ~$985 and needs $6,194 | NO-GO remains |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** target chain **is Ethereum mainnet (chain id 1)**, the treasury chain.
  No bridge, no wrapped-asset conversion beyond WETH wrap/unwrap at
  `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` (1:1, gas only; WETH.deposit + approve inside
  the atomic tx). Gas token is native ETH. If treasury is elsewhere, fund via canonical
  CEX/bridge into ETH on mainnet; not required here.
- **Target chain → ETH:** profit is native ETH on Ethereum; executor unwraps all WETH and sends
  ETH to the sender in the same transaction. No bridge/repayment/repatriation leg, no
  minimum, no bridge time, no bridge counterparty risk. Only Ethereum gas cost: 2,213,738 gas
  at basefee 247,361,724 wei (0.247 gwei) = 0.0005476 ETH ($0.84); with 1 gwei priority =
  0.0027613 ETH ($4.22); at 5 gwei tip = 0.011616 ETH ($17.77); at 10 gwei = 0.022685 ETH
  ($34.70).
- **Fallback:** none needed; ETH is the native asset. If L1 congestion spikes, wait or use
  lower-priority private bundle; profit margin survives up to ~10 gwei (net still ~$222 at
  10 gwei tip) once trigger exists, but no trigger now.

## 3. Private mempool / front-running

- **Private route (mandatory):** Ethereum mainnet **Flashbots Protect** `REDACTED`
  or **MEV Blocker** `https://rpc.mevblocker.io` (fallbacks: bloXroute, Merkle, Titan builder
  RPC). Exact command: `PRIVATE_RPC_URL=REDACTED CONFIRM_BROADCAST=YES
  ./submit.sh --broadcast` (equivalently `forge script BroadcastSandwich.s.sol --rpc-url
  "$PRIVATE_RPC_URL" --broadcast -vvvv`). Never submit the exploit to the public mempool.
- **Post-freeze atomic path (implemented):** once a token is Frozen, one tx wraps WETH, buys
  MOTO, calls permissionless `graduate`, sells MOTO back, unwraps and returns ETH. Atomicity
  means no interleaving; a copycat racing the same Frozen token cannot steal the leg, and the
  first included tx wins (others revert or find graduate already done / no Frozen token).
- **Pre-freeze variant (if victim's floor-hitting buy is visible in public mempool):** submit a
  Flashbots bundle `[attacker WETH→MOTO buy tx, victim floor-buy tx, attacker
  graduate+backrun helper tx]` via `eth_sendBundle` (or bloXroute/Titan/Merkle bundle endpoint).
  If the victim uses a private RPC, you cannot see/order the victim tx; only the post-freeze
  atomic path remains after inclusion. Copycats/MEV bots monitor graduation calls; expect
  competition for any newly Frozen token. Worst-case loss if a standalone front-run lands but
  the graduate/backrun does not: up to the 0.0522 WETH (~$80) + gas forced-unwind cost.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required asset is **WETH** for the post-freeze
   atomic path (0.0522 WETH). Verified live lenders at pin 26702554/26702585:
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: WETH balance
     **1,231.4222 WETH**; `getProtocolFeesCollector().getFlashLoanFeePercentage() == 0`
     (0 bps). Flashloan interface `flashLoan(IFlashLoanRecipient, IERC20[] tokens, uint256[]
     amounts, bytes)`, repay same tx; feasible for 0.0522 WETH (fee $0; need repay 0.0522 WETH,
     but trade sells back to WETH in same tx and can repay; note executor would need to receive
     WETH loan and return it, not implemented because unnecessary).
   - **Aave V3** Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2`, aWETH
     `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` holds **372,885.8674 WETH**;
     `FLASHLOAN_PREMIUM_TOTAL=5` = 5 bps; fee on 0.0522 WETH = 0.0000261 WETH ($0.040).
   - Uniswap V3 WETH/USDC 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` holds
     31,448.443 WETH, fee 500 = 0.05% ($0.04). MOTO/WETH pair holds only 1.8649 WETH.
   **Feasible technically, but unnecessary:** own capital 0.0522 WETH = **$79.87** is well
   under the $500 budget; a flashloan saves at most $0.04 and adds gas/complexity, and cannot
   solve the trigger gate. For the pre-trigger victim variant, a flashloan cannot span the
   victim's separate transaction (non-atomic), so atomic flashloan is impossible there.
2. **Acquisition-only flashloan:** no token acquisition is needed; the executor buys MOTO with
   WETH and sells it back in the same tx; TOKEN is only used by the victim's floor buy.
   Borrowing WETH/ETH to acquire tokens is unnecessary/impossible for the victim leg.
3. **LP/receipt/PT token flashloan:** no receipt/PT token exists for the bonding curve; the
   MOTO/WETH pair LP token does not help (and pair only has 1.8649 WETH, insufficient anyway
   for a 4 ETH forced trigger). **Not applicable.**
4. **Flashloan + collateralized loop:** no lender accepts curve/token positions as collateral
   for this flow; no loop. **Not applicable.**
5. **Cross-chain / non-atomic variant:** trigger is a separate victim buy in another tx (or
   unknown future block); cannot be atomically flashed. Forced self-trigger via a ~4.05 ETH
   flashloan from Balancer/Aave is technically fundable (balances exceed 4.05 ETH) but the
   strategy loses 0.6436 ETH + gas, so repayment fails / negative EV. Best non-atomic funding
   is 0.0522 WETH of own capital (dust, under $500).
6. **Final determination: unnecessary** (capital is dust $79.87 < $500; max flashloan saving
   $0.04; cannot flashloan the trigger). `flashloan_feasible=false` (not needed; no usable
   atomic flashloan for the victim-gated path), provider string records Balancer/Aave/Uni
   balances/fees, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Conditional path (once a token is Frozen):** front-run capital **0.0522 WETH** =
  **$79.87** at ETH $1,530.03; gas at basefee+1 gwei tip 2,213,738 × 1.247 gwei =
  0.0027613 ETH = **$4.22**; all-in minimum **≈$84.09** (fits $500 by ~$416). At basefee-only
  gas $0.84 total $80.71. WETH acquisition = wrap native ETH 1:1, no DEX slippage.
- **Forced trigger path (current state, no victim):** must buy ~**4.0486 ETH** to floor
  (`netNeeded` to reach maxOut; at pin top token 0x95F9 floor requires pot 3.999999995 ETH
  after 1.2% curve fees -> gross 4.048583 ETH) = **$6,194** plus gas, much greater than $500
  budget (shortfall ~$5,700+) and loses **0.6436 ETH ≈ $985** (best of 54 tested) plus gas.
  So not viable even with more capital; `capital_gated` would be misleading because EV < 0.
- **Loopability:** no. Each token can graduate once; after graduation the MOTO/WETH pool
  receives ~1.99 WETH (reserve grows from 1.86 to ~3.8 WETH), shrinking future sandwich profit
  per graduation (dossier historical 96 WETH depth yielded only ~0.0102 ETH at 0.5 WETH
  front-run). At current state loops=0 (no Frozen token); if a trigger occurs, **one** atomic
  loop yields max $253.03 net; cumulative across 70 potential future graduations would decay
  sharply and requires 70 victim floor buys (~4 ETH each) over time; stop condition: any
  `graduate` succeeds / token status becomes Graduated, or MOTO/WETH depth rises so floor
  profit < gas+risk. Binding constraint: victim floor buy (not capital).

## 6. Maximum profit and siblings

- **Optimized size & max at current state:** current state has **0 Frozen**, so max extractable
  now = **$0**. Conditional on a victim floor buy, optimize x against the live 1.86 WETH pool:
  x=0.0522 WETH accepted (x=0.0525 reverts floor check); ex-bounty PnL 0.153139967806585468
  ETH, plus 0.015 ETH keeper bounty (attacker self-graduates) = **0.168139967806585468 ETH** =
  **$257.26 gross** at ETH $1,530.03; net after gas at basefee+1 gwei = **$253.03**. Basefee
  only = $256.42. Dossier's $126 (x=0.03 ex-bounty, 10 gwei) is understated/imprecise; live
  max is ~2.0× that.
- **Worst-case forced attack:** −0.643586893228438302 ETH ≈ **−$985** (plus gas), requiring
  ~$6,194 capital; cannot be recovered by size tuning because two pools can return at most
  ~all 1.99 WETH + discounted MOTO leg while curve spends ~3.885 net ETH.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| LaunchpadCurve all 76 tokens (same code) | Ethereum | `0xb65b67e986d7B097652920d72202F2c78319BC2C` | 1.1851 ETH curve TVL; top token 0x95F9 realEth 0.11448 ETH; pair 1.8649 WETH | $0 now (0 Frozen); ~$253 conditional per graduation | LIVE, victim-gated | `live_state_probe.json`, fork logs |
| Token 0x247950858729C6E57c79187c0e39b41133F743d2 | Ethereum | curve token | realEth 0.100575 ETH | same conditional; forced best loss −0.6507 ETH | Trading | `live_state_probe.json`, `poc_forced_attack.log` |
| Token 0xc716bc9D4607345F7ba492C763C92F66Ed3ae274 | Ethereum | curve token | realEth 0.094477 ETH | same conditional; forced best loss −0.6539 ETH | Trading | same |
| 6 Graduated tokens (e.g. 0x18162f…, 0x0e38DC… historical) | Ethereum | curve tokens | curves zeroed / graduated | $0 (already graduated; MOTO leg spent) | Graduated | `live_state_probe.json` |
| Other chains / MOTO pools | — | — | — | $0 | `addresses/moto.fun.json` chains_covered = ethereum; MotoSwap factory 22 pairs, single MOTO/WETH pair; DefiLlama protocol only Ethereum | addresses/DefiLlama dossiers |

- **Overlap/duplicates:** `pocs/INDEX.csv` only EX-93; no other EX report or prior campaign
  mentions moto.fun/MOTO sandwich; no overlap with EX-01…EX-83. Other 70 Trading tokens are
  same-code siblings but all require ~3.9 ETH buyer and none is Frozen.

## 7. Timing, locks and maturity

- **Gate:** victim's floor-hitting buy (`buy{value}` where `tokensOut >= tokenReserve -
  floorSupply` sets `status=Frozen`) plus `graduate` readiness. There is **no fixed epoch/
  oracle/report**: `graduate` is permissionless, `pokePriceCheckpoint` permissionless.
  Current state 0 Frozen; no pending launch transaction observable now.
- **Can attacker manufacture?** Only by spending ~4.05 ETH themselves and losing ~0.64 ETH;
  no profitable manufacture; no privileged role bypass. **No maturity/lock >24h**: if a
  trigger occurs, attack is same-block atomic; otherwise wait indefinitely for a future launch/
  floor buy (product flow historically 6 graduations at blocks 26075681–26098195, but none in
  the last ~10k blocks).
- **TWAP timing:** checkpoints stale at pin. Warm by `pokePriceCheckpoint()` → wait ≥181 s →
  `pokePriceCheckpoint()`; valid reference window is 180–540 s after the older slot. A
  floor-buy's internal poke at end can refresh a stale checkpoint; if no valid window exists,
  wait 180 s then poke to create one. `graduate` fails cheaply if window invalid; after
  15 min (`SELL_REOPEN_DELAY`) a Frozen token can be sold back to Trading, closing the window.
- **Calendar:** T0 (pre-warm now: poke → +181 s → poke; window valid 180–540 s; repeat cheaply)
  → T1 (monitor public pending buys; when victim floor-buy is seen or token becomes Frozen) →
  T2 same block/next seconds: atomic tx front 0.0522 WETH → graduate → back-run (private
  bundle/RPC) → profit native ETH immediately; no lock, no repatriation delay. If miss/
  graduate reruns, wait next trigger; if token Frozen and TWAP window closed, 180 s re-poke;
  if >15 min without graduation, sells re-open and opportunity decays.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade / pause / fee change (maxTwapDeviationBps, feeRouter/factory bps) | L | H | Preflight EIP-1967 impl hash + live fee reads (70/30/400) + status==2; abort on change | L |
| Gate: no Frozen token; requires third-party floor buy | H (current state 0) | H (blocks) | Monitor launches/Frozen events; pre-warm TWAP; cannot force profitably (forced loses $985) | H (decisive) |
| Smart contract: floor check reverts if x too large / TWAP invalid / pair depth changed | M | M | Use x=0.0522 (max accepted at pin); simulate dry-run; atomic executor reverts whole tx; adjust x lower if depth grows | M |
| Market: MOTO price moved by honest trading or other graduations; pool depth increases | M | M | Recompute live quote/TWAP before attack; profit decays as WETH reserve grows; skip if net < gas | M |
| MEV / front-running: searcher/keeper races to graduate Frozen token first, or copies pre-freeze bundle | H (once Frozen) | M | Private Flashbots/MEV Blocker bundle/atomic tx; first included wins; pre-freeze use bundle with victim tx; standalone front-run loss capped ~0.0522 WETH + gas | M-H |
| Execution: RPC failure, nonce/gas, public mempool leak, wrong token | M | M | Chain-id/status/impl preflight; private RPC; abort conditions; 0.0522 WETH cap; simulate on fork | L-M |
| Execution: victim uses private mempool (unseen) so pre-freeze bundle impossible | M | L | Post-freeze atomic path still works once token Frozen; race with keeper; may lose opportunity | M |
| Counterparty/admin: owner `0x9438…` pauses buys/launches or upgrades curve; pool factory governance retunes fees | L | H | Monitor owner/impl/fees; status gate; current not paused/upgraded | L |
| Market/oracle: stale TWAP / checkpoint manipulation / `MotoRefTooFresh` reverts | M | L | Permissionless warm poke; check `twapRef()`; graduate simulates first; retry after 180 s | L |
| Regulatory/legal: MEV sandwich regulatory/legal risk, tax on ETH profit | L | M | Legal review; self-custody; report income; no securities/KYC on-chain path | L |
| Worst-case capital at risk | — | — | Conditional: 0.0522 WETH + 2.21M gas (~$84) if atomic tx reverts (gas only; WETH returned in revert); forced self-trigger: ~$6,194 capital at risk, proven ~$985 loss | — |

## 9. Execution package

- `broadcast/BroadcastSandwich.s.sol` — `SandwichExecutor` contract (atomic WETH wrap → swap
  WETH→MOTO → `graduate(token)` (bounty to executor) → swap MOTO→WETH → unwrap → ETH to
  caller) plus `BroadcastSandwich` script reading `PRIVATE_KEY`, `TARGET_TOKEN`, `FRONT_WETH`
  (default 0.0522 ETH), `DRY_RUN`. Preflight: chain id 1, EIP-1967 impl ==
  `0xbd0b76…`, `curves(token).status == 2` Frozen, `protocolFeeBps==70`, `swapFeeBps==30`,
  `FRONT_WETH` in (0,0.2] ETH, sender balance. Current state: **aborts** `target token not
  Frozen (status!=2)` before broadcast (see `evidence/preflight_abort.log`).
- `broadcast/submit.sh` / `run.sh` — default **dry-run**; broadcast requires
  `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL` (Flashbots Protect/MEV Blocker) + chain-id 1;
  shell preflight reads `curves(TARGET_TOKEN)` status and aborts if !=2; never prints keys.
  `broadcast/unsigned_tx.json` — unsigned calldata template for `execute(address,uint256)` on
  deployed executor (value 0.0522 ETH) + `graduate(address)` template; `foundry.toml`,
  `remappings.txt`, vendored `lib/forge-std/`.
- **Exact commands:** see `broadcast/README.md`. Dry-run:
  `PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL TARGET_TOKEN=0x95F9... FRONT_WETH=0.0522ether
  ./submit.sh --dry-run` → expected abort `not Frozen (status=1; expected 2)`. After a victim
  floor buy and TWAP warm: `PRIVATE_RPC_URL=REDACTED CONFIRM_BROADCAST=YES
  ./submit.sh --broadcast`.
- **Expected output (when Frozen):** logs token status 2, deploys executor, executes 0.0522
  ETH front/sell + graduate + back; dry-run PnL +0.16814 ETH; live broadcasts two txs (deploy
  executor, then atomic execute) through private RPC; tx hash links etherscan
  `https://etherscan.io/tx/<hash>`. Abort conditions: wrong chain, implementation changed,
  status !=2, fee bps changed, sender underfunded, `graduate` floor revert (whole tx reverts).
- **Private mempool:** FLASHBOTS Protect / MEV Blocker as above; `PRIVATE_RPC_URL` mandatory
  for broadcast. **Rollback/exit:** atomic executor reverts all state on failure (only gas
  lost); no leftover tokens after success (all MOTO sold, WETH unwrapped, ETH sent); if a
  prior standalone front-run tx landed and graduate failed, immediately sell MOTO→WETH on
  FeeRouter and eat bounded loss (~0.0522 WETH max + gas). Profit is native ETH, no bridge.

## 10. Verdict and reasoning

- **NO-GO (`no_go`), confidence HIGH.** The bug is real (deployed code + fresh fork proof)
  but current state has **0 Frozen tokens** and the trigger is a third-party floor-hitting buy.
  Manufacturing it requires ~**4.0486 ETH ($6,194)** and loses **0.6436 ETH (~$985)** even in
  the best tested strategy. Expected net now for us is **$0**.
- Conditional on a victim floor buy, optimized atomic post-freeze sandwich at x=0.0522 WETH
  yields **+0.16814 ETH gross / ≈$253 net** (gas 2.21M at 0.247 gwei + 1 gwei tip), min capital
  ≈$84.09 (<$500); but this is not executable at current state and cannot be forced profitably.
- **Decisive blockers (in `verdict.json`):** (1) zero Frozen tokens / trigger requires an
  external buyer; (2) forced trigger needs ~$6,194 (>$500) and loses ~$985; (3) no fixed
  maturity/gate we can permissionlessly manufacture; (4) competition/private-mempool race once
  Frozen + TWAP warm requirement; (5) dossier's x=0.05 revert claim and profit sizing are
  wrong (corrected upward conditional; current expected remains $0). **What would flip:** a
  pending public floor-hitting buy observed in mempool (Flashbots bundle) or any token entering
  Frozen state while TWAP warm → atomic post-freeze attack at x=0.0522, category could become
  triggerable_conditional/executable-within-budget for that block; still one-shot and
  competitive.
- **Residual caveats for parent:** fork test used `vm.warp`/`pokePriceCheckpoint` permissionless
  steps and funded victim/keeper addresses; deployed code/state untouched; no state overrides.
  Fork block 26702554; pair unchanged since dossier. No other chain deployment or overlapping
  EX dossier.

## 11. Evidence index

- `evidence/live_state_probe.json` — pin 26702554 raw reads: block header, code hashes
  (proxy/impl/MOTO/pair/router/feeRouter), EIP-1967 slot, config values (400/70/50/0.015 ETH,
  not paused), twap timestamps, all 76 curves with status/realEth/tokenReserve, sum vs balance,
  token95 curves/paramsOf, ETH price snapshots.
- `evidence/live_state_extra.json` — pin 26702585: factory swapFeeBps=30, allPairsLength=22,
  feeRouter protocolFeeBps=70, code hashes at dossier/fresh blocks, pair reserves identical at
  26692000 and fresh, lender balances (Aave aWETH 372,885.867, Balancer Vault 1,231.422,
  Uni V3 31,448.443 WETH), Balancer fee 0%, Aave premium 5 bps, Uni V3 fee 500.
- `evidence/poc_current_sandwich_sweep.log`, `poc_boundary_coarse.log`, `poc_boundary_fine.log`,
  `poc_postfreeze_atomic.log`, `poc_gas_0522.log`, `poc_forced_attack.log` — fresh fork logs at
  block 26702554 with exact outputs and commands in `fork_commands.txt`.
- `evidence/MotoLiveFresh.t.sol` — authored fork test source (no state overrides);
  `evidence/source_excerpts.md` — verified deployed source behavior/hash summary.
- `evidence/calculations.json` — all arithmetic, gas/USD sensitivity, max/forced PnL, min
  capital, dossier reconciliation; `evidence/broadcast_build.log`,
  `evidence/preflight_abort.log` — compile success and status=1 abort guard.
- `broadcast/` — `BroadcastSandwich.s.sol`, `submit.sh`, `run.sh`, `README.md`,
  `foundry.toml`, `remappings.txt`, `unsigned_tx.json`, vendored `lib/forge-std/` (unlisted).
- **UNVERIFIED:** exact historical TokenCreated/FloorReached logs via dRPC (eth_getLogs returns
  400; state enumeration of all 76 tokens and status counts/code hashes proves no Frozen/new
  token state change); exact live priority-fee tier for execution (modeled at basefee and
  1/5/10 gwei); optimal token-sale split finer than 0/50/100% in forced attack (best still
  strongly negative; requires only 4.05 ETH and loses >$985).
