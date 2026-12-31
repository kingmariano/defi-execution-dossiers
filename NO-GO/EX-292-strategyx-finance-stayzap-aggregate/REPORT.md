# EX-292 — StrategyX Finance (StayZap) — Fantom Opera

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:28:31Z / Fantom block 124560387
**Dossier:** `extractables/executable_now/EX-292-strategyx-finance-stayzap-aggregate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The public `StayZap.aggregate(Call[])` arbitrary-call bug is still live at a fresh Fantom pin
(block 124560387): owner `0x8d775D8a...` still has an unlimited STAY allowance to the proxy and
holds 794,807,205.232244 STAY; the proxy still holds 0.012145 USDC and 0.005813989 BOO dust. A
fresh fork test reproduces the full sweep and swap to **1,576,062 raw USDC** (1,563,917 from the
STAY dump + 12,145 dust).

But this is NOT worth $1.576: the Fantom USDC at `0x04068DA6...` is **multichain-bridged USDC**
(CoinGecko id `multichain-bridged-usdc-fantom`), live price **$0.04325744** (GeckoTerminal
$0.06763; DefiLlama does not price it). Total realizable value including the BOO dust (swapped to
~2,891 raw USDC) is **$0.06831 gross**, **$0.06830 net** after ~0.000461 FTM gas. Even at
face-value $1/USDC the gross is only **$1.579 < $5**, and the single STAY/USDC pair caps the
one-shot extraction. There is no verified ETH↔Fantom bridge route and no verified ETH route for
the depegged USDC. **Expected net now: $0.0683. Verdict NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain/addresses (Fantom Opera, chain id 250):** StayZap proxy `0x6D44b4391a814b1F7cB285667e6a2DEba6c4a66d`
  (2,525 B, codehash `0xab87078d050068e5a4bee5c51d14c88767c8e9c0e9e12ca1d4f658a1cc3e0651`, unchanged),
  EIP-1967 impl slot still `0x7ca9a3bD5bEFEC115B10C3CF18Cd4afF53683fb3`
  (20,170 B, codehash `0x0e80c6cf9ded647fe7dc94cbbb9ed7eb2d7f70ff0a6729c09e3a5aa958170f63`,
  unchanged); owner `0x8d775D8a6cDcC6318e1771bF9d6881eBCa2a88D0`; STAY
  `0xA5365f2E77bCe1cb2D42F5c808012C01b1548d3C`; USDC `0x04068DA6C83AFCFA0e13ba15A6696662335D5B75`;
  BOO `0x841FAD6EAe12c286d1Fd18d1d525DFfA75C7EFFE`; pair
  `0x1EE8C2B1388DaEbF1fD7808FCc3c12C8bBf16f51` (token0 USDC, token1 STAY).
- **Code:** Sourcify API v2 source for chain 250 impl `0x7ca9...` retrieved and saved
  (`evidence/StayZap_impl_source.sol`); `aggregate(Call[])` at source line 1384 loops
  `calls[i].target.call(calls[i].callData)` as the proxy with no access control (also
  `tryAggregate`, `blockAndAggregate`, `tryBlockAndAggregate`). `owner()` and proxy admin unchanged;
  no pause.
- **Live state at fresh pin 124560387 (timestamp 1798594111 = 2026-12-30T01:28:31Z):**
  - `STAY.balanceOf(owner) = 794,807,205,232,244,334,485,654,710` wei (794,807,205.232244 STAY);
  - `STAY.allowance(owner, ZAP) = 2^256-1`; WFTM allowance is `2^256-1 - 1e21` (still ~max);
    USDC/fUSDT allowances max; owner balances of WFTM/fUSDT/USDC/BOO/DAI/TOMB are 0.
  - `USDC.balanceOf(ZAP) = 12,145`; `BOO.balanceOf(ZAP) = 5,813,989,164,039,028`.
  - Pair reserves: `1,564,312` raw USDC / `199,478,793,645,410,587,766,640` wei STAY; pair LP totalSupply `556,179,236,281,380`.
  - Older StayZap proxies `0x1ddb...`, `0x28e1...`, `0x528b...` have zero STAY/USDC/WFTM balances
    and zero owner allowances.
- **Bug still present and reachable?** Yes. Fresh-pin fork test
  (`evidence/FreshPin.t.sol`, log `evidence/fork_fresh_pin.log`) reproduces exactly:
  `usdc_swap_out 1563917`, `usdc_after 1576062`, `boo_stolen 5813989164039028`,
  inner gas `394,776` (test total 447,095 gas). No role/key required.
- **Dossier reconciliation table:**

| Claim | Dossier (block 124,541,357) | Live (block 124,560,387) | Difference / correction |
|---|---|---|---|
| Owner STAY / allowance | 794,807,205.232244 STAY / max | identical | none |
| Zap USDC / BOO dust | 12,145 / 5,813,989,164,039,028 | identical | none |
| STAY/USDC pair reserves | 1,564,312 USDC / 199,478,793.645 STAY | identical | none |
| PoC USDC output | 1,576,062 raw (1,563,917 + 12,145) | identical | confirmed |
| USD value of 1.576 USDC | "≈ $1.576" (assumed $1/USDC) | CoinGecko `multichain-bridged-usdc-fantom` **$0.04325744**; GeckoTerminal $0.06763; DefiLlama $0 | **Dossier error:** USDC is multichain-bridged and depegged; realizable ≈ **$0.0683**, not $1.576 |
| BOO value | "unpriced/dust" | BOO $0.0216 (DefiLlama); BOO→USDC swap yields 2,891 raw (0.002891) USDC | valued; adds ~$0.00013 |
| FTM price | $0.01671 | CoinGecko `fantom` $0.01861498; WFTM $0.02475011 | minor gas estimate difference; gas still ~$0.00001 |
| Other victims/approvers | not checked | Full-chain Approval scan topic2=StayZap: only 8 token-owner pairs. Second approver `0x9651406C...` (STAY max allowance) has **0 STAY**; owner LP_STAY/LP13 (`0xec7178...` WFTM/BOO LP)/LP15 (`0x5965...` fUSDT/WFTM LP) balances are all 0; Zap balances of those LP are 0 | no additional value |

- Other DEX factories: SpookySwap factory `getPair(STAY, ...)` is zero for BOO/DAI/fUSDT/MIM/SPIRIT/TOMB/WETH/WFTM; only STAY/USDC exists. SpiritSwap factory `getPair(STAY, USDC/WFTM)` is zero. GeckoTerminal lists only this STAY/USDC pool (total reserve ~$0.16–0.64 depending oracle).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Fantom:** **UNVERIFIED / no active route.** Live checks saved in
  `evidence/bridge_routes_fantom.json`: LiFi `/v1/chains` returns 64 chains and excludes chain 250;
  Relay `/chains` returns 59 chains and excludes 250; Across `/api/available-routes` (954 routes)
  has no destination or origin 250; deBridge `/supported-chains-info` (18 chains) excludes 250;
  Binance `FTMUSDT` exchangeInfo status is **`BREAK`** (delisted/halted). No live quote for
  asset/fee/time/minimum. Fallback (CEX/other bridge) not verified; Fantom-native bridge route is
  **UNVERIFIED**.
- **Fantom → ETH:** same provider exclusions. Profit asset is multichain-bridged Fantom USDC
  (`0x04068...`), which has no verified bridge/redemption to Ethereum and trades at $0.043–$0.068
  ($0 on DefiLlama), not $1. DEX exit to WFTM gives ~2.75 WFTM (~$0.068 at live prices). Any fixed
  bridge/CEX fee would exceed the gross. **Realizable value to ETH treasury: ~$0 if no route;
  at most ~$0.068 on-Fantom.**
- **Gas-token acquisition:** a wallet already holding FTM needs 0.000461 FTM (~$0.00001) for
  450k gas at 1.025007 gwei. Funding a fresh wallet from ETH is blocked by the same missing route.
- **Net repatriated value after all costs:** on-Fantom gross $0.06831 − gas $0.0000086 = **$0.06830**;
  after any unverified bridge/CEX costs, ≤$0 (negative for fixed fees).

## 3. Private mempool / front-running

- **Fantom Opera (chain 250): no private mempool/MEV relay found** (no confirmed Flashbots Protect,
  MEV Blocker, bloXroute, or sequencer private endpoint). Transactions gossip publicly.
- **Mitigation:** submit a single atomic helper-contract transaction (aggregate drain + STAY
  transfer + pair swap in one tx) via your own node or a trusted validator RPC, not a public RPC.
  Even then a validator/observer could copy it. Copycat analysis: once the aggregate call is seen,
  any searcher can copy the same three calls with higher priority; the owner allowance and dust are
  public. Front-running risk is **HIGH**; worst-case loss is gas only (~$0.00001) because the
  exploit needs no principal.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** No asset is required as principal. The path pulls
   STAY via the owner's existing allowance and sweeps pre-existing proxy dust; only Fantom gas is
   needed (429k–447k gas = 0.000440–0.000458 FTM ≈ **$0.000008–$0.000011**). Flashloan unnecessary.
2. **Acquisition-only flashloan:** Not applicable — no token acquisition/purchase; STAY is obtained
   from the owner allowance, BOO/USDC dust is already in the proxy.
3. **LP/receipt/PT token flashloan:** Not applicable — no receipt/PT/LP is staked or borrowed; the
   STAY/USDC LP is only a swap pair, not collateral.
4. **Flashloan + collateralized loop:** Not applicable — no collateral, debt, or loop; single
   permissionless call drains the allowance and exits through the sole pair.
5. **Cross-chain/non-atomic variant:** No cross-chain component; path is atomic in one helper tx
   (or two EOA txs if not atomic; only front-running risk). No flashloan.
6. **Final determination:** **unnecessary** — capital is dust ($0.00001 gas); no principal, no
   flashloan fee, exact numbers above.

## 5. Minimum capital and loopability

- **All-in minimum:** principal $0; gas 450,000 × 1.025007 gwei = 0.000461 FTM × $0.018615 =
  **$0.0000086** (round $0.00001); no bridge in the on-Fantom case (no bridge route verified from
  ETH); token acquisition $0; slippage embedded in swap output. Fits $500 easily on Fantom, but a
  fresh ETH-treasury wallet cannot be funded through a verified route.
- **Loopability:** **not loopable (one-shot).** Binding constraint is the STAY/USDC pair reserve
  (1,564,312 raw USDC). After the swap the pair retains ~395 raw USDC; a second call captures ~0.
  There is no time-accruing emission, epoch, or repeatable reward stream; the owner STAY is fully
  transferred on the first call, and the allowance is consumed/balance becomes 0. `loops = 0`.

## 6. Maximum profit and siblings

- **Optimized size / max extractable at current state:** fixed by the allowance/balances. STAY
  amount 794,807,205.232244 → `out = 1,564,312*997*amount/(199,478,793.645e18*1000+amount*997)`
  = 1,563,918 raw; subtract 1 for safety = **1,563,917 raw USDC**. Add Zap dust 12,145 = 1,576,062
  raw USDC. BOO dust 5,813,989,164,039,028 → 2,891 raw USDC via BOO/USDC pair
  (`0xf8Cb...`, reserves 13,426.060 USDC / 26,924.82 BOO). Total = **1,578,953 raw ≈ 1.578953 USDC**.
  Value at CoinGecko multichain-USDC $0.04325744 = **$0.06831 gross**; gas $0.0000086 → **$0.06830
  net**. Cross-check via USDC→WFTM pair `0x2b4C...` (1.021M USDC / 1.7915M WFTM): 2.749878 WFTM ×
  WFTM $0.02475 = $0.0681, consistent. Upper range if using GeckoTerminal USDC $0.06763 = $0.1068;
  still <$5. Face-value counterfactual $1/USDC = $1.579 <$5.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| StayZap v4 current | Fantom | `0x6D44...a66d` / impl `0x7ca9...3fb3` | owner 794.8M STAY; pair 1.56 USDC; dust 12,145 USDC + 0.0058 BOO | **$0.0683** (face $1.579) | LIVE bug; one-shot; NO-GO | `evidence/live_state_fantom.json`, `evidence/fork_fresh_pin.log` |
| StayZap v1/v2/v3 proxies | Fantom | `0x1ddb...0013`, `0x28e1...ac4e`, `0x528b...92c4` | 0 balances; 0 owner allowances | $0 | empty/no allowance | `evidence/live_state_fantom.json` |
| Owner other approved tokens | Fantom | WFTM/fUSDT/USDC/BOO/DAI/TOMB; LP_STAY `0x1ee8...`; LP13 `0xec71...`; LP15 `0x5965...` | owner balances all 0; Zap balances all 0 | $0 | no value | `evidence/all_approvals_to_stayzap.json`, `live_state_fantom.json` |
| Second approver `0x9651406C...` | Fantom | STAY max allowance to Zap | STAY balance 0 | $0 | no value | `live_state_fantom.json`, `fork_fresh_pin.log` |
| DAO / vesting locks | Fantom | `0x3F3b...2dFb`, `0x97c4/0x79ce/0x403e` | 118.08M STAY / 80.3M STAY locked | $0 | no unprivileged path (owner/beneficiary gated) | dossier lineage + fresh reads |
| Old STAY / STAYC | Fantom | `0x84f4...`, `0x0ae0...` | no DEX pairs | $0 | no exit | `evidence/prices_liquidity_raw.json`, factory checks |
| Other chains / factories | — | — | single Fantom deployment | $0 | no cross-chain sibling | addresses lineage |

- **What caps total:** STAY/USDC pair reserve (1.56 USDC) and lack of any other STAY market.
- **Duplicate/overlap check:** `pocs/INDEX.csv` and all 239 prior `execution-campaign/reports/EX-*`
  folders contain only EX-292 for StrategyX/StayZap; no other report or EX targets
  `0x6d44b439...` or StayZap. No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** none. `aggregate` is permissionless immediately; owner allowance and balances exist at
  block 124560387. Permissionless trigger/manufacture is not needed.
- **Best execution window:** immediately while the allowance/impl/balances remain (owner could
  revoke/upgrade via ProxyAdmin `0x9732...`; owner EOA is active). There is no oracle/epoch/keeper.
- **Locks >24h:** none. `maturity_days = 0`, `maturity_date = ""`.
- **Dated calendar:** T0 = 2026-12-30T01:28:31Z preflight/fork; T0+minutes = broadcast single tx
  (aggregate + STAY transfer + swap); T0+minutes = optional USDC→WFTM unwrap; repatriation
  → blocked/unverified (no ETH route).
- **What closes the finding:** owner revokes STAY/WFTM/fUSDT/USDC allowances, ProxyAdmin upgrades
  `0x6D44` to an implementation without `aggregate`, or pair reserves/STAY balance are removed.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgraded/owner revokes allowance between pin and execution; `aggregate` reverts | M | H | Preflight reads proxy/impl codehashes, EIP-1967 slot, `owner()`, allowance ≥ balance, dust > 0, pair reserves > 0; abort on mismatch | low after preflight; state can change between sim and broadcast |
| Market/exit: STAY/USDC pair only 1.56 USDC; USDC is multichain-bridged and depegged; price impact/slippage empties reserve | H | H | Exact reserve reads and AMM formula; one-shot sweep; value at $0.043–$0.068; accepted NO-GO | high; realized value ~$0.068 |
| Execution: Fantom gas/RPC failure; non-atomic EOA sequence partially lands | M | L | Atomic helper contract or simulate at fresh pin; gas-only loss ~$0.00001; check RPC chain id 250 | low financial, high operational |
| MEV/front-running: public Fantom gossip; permissionless `aggregate` visible to copycats | H | M | Own/trusted validator RPC; single tx; low value; abort if pair already drained | high; copycat can take the $0.068 |
| Bridge: no verified ETH↔Fantom route; Binance FTMUSDT BREAK; no USDC redemption | H | H | Do not fund from ETH treasury; if FTM already held, execute gas-only; treat unavailable | high; ETH repatriation unverified/$0 |
| Regulatory/legal: exploiting a live dead protocol; sanctions/KYC/disclosure | L | M | Authorized research, permitted jurisdiction, coordinate disclosure; value <$5 | low/medium |
| Counterparty/admin: owner EOA/ProxyAdmin can upgrade/revoke; no protocol cooperation | L | H | Preflight bytecode/slot/allowance each run; immed execution; no admin dependency | low |
| Token behavior: non-standard ERC20/transfer fee/blacklist could revert or reduce output | L | L | STAY/USDC/BOO verified standard balances/decimals; exact transfer/swap on fork PASS | low |

- **Worst-case loss:** gas only ~$0.00001 per attempt (or ~$0.0001 at 10× gas) plus any optional
  USDC→WFTM exit gas; no principal, no locked collateral, no bridge principal if not funded. If a
  user first bridges funds into a new Fantom wallet, bridge loss/counterparty risk is separate and
  would dwarf the ~$0.068 gross.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/script/Exploit.s.sol`, `broadcast/unsigned_txs.json`,
  vendored `broadcast/lib/forge-std/`.
- **Exact commands (copy-paste):**
  ```bash
  cd execution-campaign/reports/EX-292-strategyx-finance-stayzap-aggregate/broadcast
  export RPC_URL=https://rpcapi.fantom.network   # or your Fantom RPC (env only)
  ./run.sh --dry-run 124560387                   # no key; simulates from SIMULATOR
  # Broadcast (guarded NO-GO override; NOT recommended):
  export CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES PRIVATE_KEY=...  # env only
  ./run.sh --broadcast
  ```
- **Env vars (names only):** `RPC_URL`, `SIMULATOR`, `BENEFICIARY`, `CONFIRM_BROADCAST`,
  `CONFIRM_NO_GO_OVERRIDE`, `PRIVATE_KEY`.
- **Expected dry-run output:** `Expected USDC out (before dust) 1563917`, `STAY_SWEPT 794807205232244334485654710`,
  `USDC_SWAP_OUT 1563917`, `USDC_DUST_SWEPT 12145`, `BOO_DUST_SWEPT 5813989164039028`,
  `BENEFICIARY_USDC 1576062` (see `evidence/broadcast_dryrun.log`).
- **Preflight / abort conditions:** wrong chain id; proxy/impl codehash or EIP-1967 slot changed;
  owner/allowance changed/revoked; zero dust; pair token order changed or reserves empty; computed
  output <=1; broadcast without `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, or
  `PRIVATE_KEY`. Guard abort is logged in `evidence/broadcast_guard_abort.log`.
- **Simulation/fork evidence:** `evidence/fork_fresh_pin.log`, `evidence/FreshPin.t.sol`,
  `evidence/broadcast_dryrun.log`.
- **Private-mempool submission command:** none exists on Fantom; use own/trusted validator RPC
  with `./run.sh --broadcast` (single tx from helper contract recommended); never public RPC.
- **Rollback/exit plan:** if aggregate succeeds but swap fails, STAY sits with sender; retry
  transfer+swap or abort. If front-run, pair USDC is gone; stop. If tx reverts, only gas lost.

## 10. Verdict and reasoning

- **NO-GO.** Decisive verified blockers:
  1. **Profit < $5:** live realizable gross is **$0.06831** (net **$0.06830** after gas), because
     the Fantom USDC is multichain-bridged and depegged (CoinGecko $0.04326, GeckoTerminal $0.06763,
     DefiLlama $0), and even at face-value $1/USDC the one-shot gross is only **$1.579** — below $5.
  2. **No repeatable/loopable stream:** single pair reserve 1,564,312 raw USDC caps the one-shot;
     second call yields ~0; no epoch/time accrual.
  3. **Cross-chain funding/repatriation unverified or uneconomic:** LiFi/Relay/Across/deBridge
     exclude chain 250; Binance FTMUSDT BREAK; no verified USDC redemption; fixed costs exceed gross.
- **What would change the verdict:** (a) a live verified ETH↔Fantom route with low fixed fees AND a
  new/deep STAY exit market returning ≥$5 net; or (b) multichain USDC regains $1 parity AND another
  STAY market with >$5 liquidity appears; or (c) additional holders with ≥$5 balances approve
  StayZap (none beyond owner and zero-balance `0x965...` at pin). The bug itself is genuine and
  still live.
- **Residual caveats for parent:** dossier overstated USD value by assuming bridged USDC = $1 and
  did not enumerate all-scale Approval logs; we did (only owner + zero-balance second approver).

## 11. Evidence index

- `evidence/block_fantom_raw.json` — raw block header/body at pinned block 124560387 (hash
  `0x000574fe...982f`, ts 1798594111).
- `evidence/live_state_fantom.json` — raw RPC calls and decoded reads: codehashes, EIP-1967 slot,
  owner, allowances/balances, pair reserves, old proxy balances, Spooky pairs.
- `evidence/StayZap_impl_source.sol` — Sourcify v2 source of implementation `0x7ca9...` showing
  public `aggregate(Call[])`.
- `evidence/all_approvals_to_stayzap.json` — full chain 0→latest chunked `eth_getLogs` scan of all
  ERC20 Approval events with spender=StayZap (13 logs, 8 unique token-owner pairs; only owner and
  zero-balance `0x965...`; none other).
- `evidence/prices_liquidity_raw.json` — raw pair reserves (USDC/WFTM, BOO/USDC) and CoinGecko /
  DefiLlama / GeckoTerminal price responses (multichain USDC $0.04325744, WFTM $0.02475011, BOO).
- `evidence/calculations.json` — all arithmetic (swap formula, dust, valuation, gas, net, bridge).
- `evidence/FreshPin.t.sol` + `evidence/fork_fresh_pin.log` — fresh-pin Foundry fork test PASS
  (usdc_after 1576062, inner gas 394776) and negative control (direct transferFrom reverts).
- `evidence/bridge_routes_fantom.json` — live LiFi/Relay/Across/deBridge/Binance response checks
  (all exclude/break chain 250).
- `evidence/broadcast_dryrun.log` + `evidence/broadcast_guard_abort.log` — package simulation and
  guard abort outputs.
- **UNVERIFIED:** live ETH↔Fantom bridge quote/route (all providers exclude 250/BREAK); exact
  Fantom validator private-submission endpoint; multichain USDC redemption to canonical USDC (no
  verified bridge; price source CoinGecko/GeckoTerminal only, DefiLlama returns 0).
