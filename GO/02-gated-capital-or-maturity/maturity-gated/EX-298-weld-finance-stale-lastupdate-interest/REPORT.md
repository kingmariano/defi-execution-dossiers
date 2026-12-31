# EX-298 — Weld Finance (Kava MasterChef stale `lastUpdateTime`) — Kava EVM

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:28:35Z / Kava block 24,177,607
**Dossier:** `extractables/conditional/EX-298-weld-finance-stale-lastupdate-interest.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

MasterChef `0xAbF3edbDf79dAfBBd9AaDBe2efEC078E557762D7` still has the coupled-state bug:
`deposit(30,0)`/`emergencyWithdraw` leaves `lastUpdateTime` stale; after the 31-day
`harvestInterval`, a fresh deposit inherits it and withdraw pays back-dated interest from
the pool's principal. Pool 30's balance is **391,915,353 micro-units** of token
`0xfA9343…` (called USDC, but live it is **Multichain-bridged USDC, AnyswapV6ERC20, DEX
price ~$0.0185**, not $1). On a fresh fork the full drain works via **two sequential
Equilibre flash swaps** (`hook()` callback, 4 bps fee, pair holds 71,616.612243 units), with
no upfront principal. **Dossier overvalued the pool by ~59×** ($391.92 vs live realizable
value): at 31 days net profit is **$6.54** after exit bridge/funding/gas (exit 6.702106
axlUSDC → Ethereum USDC). Minimum capital is ~$0.54; maturity is **31 days** after T0
(exact pin maturity **2027-01-30T01:28:35Z**). GO (maturity_gated), confidence MEDIUM
because of the 31-day state/competition externality and bridge delivery dependency.

## 1. Dossier re-derivation against live state

- Target MasterChef `0xAbF3edbDf79dAfBBd9AaDBe2efEC078E557762D7`: code size **14,741**
  bytes, codehash `0xd539468d32e65f9abdf0e0180a75c13adc6a58c3bf8faef0fe9bd9dbeb32f0d3`
  (matches dossier); live calls at block 24,177,607: `poolLength=33`,
  `tokenPerBlock=0`, `totalAllocPoint=3300`, owner `0x2AaC362fFdb9BbA5cb836DF194D592F96462D979`,
  `startBlock=2,178,314`. Pool 30 staked token `0xfA93...`; `allocPoint=100`,
  `harvestInterval=2,678,400` (31 days), `depositFeeBP=0`; pool 24 kBRISE, pool 32 USDk.
- Victim `0x07B8F3e3D3fCf5b6D8cf1a49B92047008EE991E8` pool 30 `userInfo` =
  `amount 401,000,026`, `lastUpdateTime 1,690,358,405`, `nextHarvestUntil 1,693,036,805`;
  `pendingToken` at pin = `50,205,203`. MasterChef token balance =
  **391,915,353** micro-units (already insolvent by 9,084,673 vs recorded principal).
  Latest-state recheck at block 24,179,062 was identical (balance 391,915,353; victim
  userInfo unchanged).
- Bug path in deployed code (verified by fork + 1,000 fuzz in dossier; re-derived in our
  harness): `pending = amount * floor((now - lastUpdateTime)/86400) / 10000` (0.01%/day).
  `deposit(pid,0)` sets `lastUpdateTime=t0` and `nextHarvestUntil=t0+2,678,400` with zero
  principal. `deposit(pid,X)` runs `payOrLockupPendingToken` before adding principal; on a
  zero-amount account pending=0 so `lastUpdateTime` is NOT refreshed. After 31 days,
  `withdraw(pid,X)` sees `canHarvest`, pays `floor(X*days/10000)` from the contract's
  staked-token balance, then returns X. `emergencyWithdraw` also leaves `lastUpdateTime`
  stale (dossier PoC variant). Not paused, no role needed, owner inactive.
- **Flashliquidity discovery (new vs dossier):** Equilibre Solidly stable pair
  `0xB65D7381686A7829dC238AbF785BB2dEE313fB20` (token0 MAI `0xb84D…`, token1 MultiUSDC)
  holds **71,616,612,243 micro-units** (71,616.612243 tokens). Its `swap(amount0Out,
  amount1Out,to,bytes)` calls `hook(address sender,uint256 amount0,uint256 amount1,bytes
  data)` on `to` (selector `0x9a7bff79`). A fork fee probe proves 4 bps is sufficient:
  ratios 0/1/2/3 bps fail; **ratio 4 bps succeeds** (repay `X + X*4/10000 + 1`). Canonical
  flash lenders are absent on Kava: `eth_getCode` for Aave V3 registry/pool, Balancer V2
  Vault, Uniswap V3 factory, Morpho Blue, Maker DssFlash = 0 bytes.
- Live exit: token `0xfA93...` is **Multichain Bridged USDC (Kava)** (`AnyswapV6ERC20`;
  Gecko token name "USD Coin", symbol "USDC", price **$0.0185177** at pin; total supply
  5.27M tokens; Multichain bridge compromised/dead, no $1 redemption). All Kava DEX pools
  price it around $0.0185 (Equilibre WKAVA/USDC pool reserves 2,135.19 WKAVA vs 3,090.72
  USDC; Curve old-asset tricrypto, etc.). Realizable exit route: `341.345628` tokens →
  **6.702106 axlUSDC** via Equilibre axlUSDC/USDC pool `0x7a08…` (live quote at pin:
  `getAmountOut(341345628, USDC) = 6,702,106`). axlUSDC is Axelar-issued USDC, DefiLlama
  price $0.99974, redeemable 1:1 to Ethereum USDC via SquidRouter/Axelar.

### Dossier-vs-live difference table

| Item | Dossier (block 24,150,125) | Live (block 24,177,607) | Difference |
|---|---|---|---|
| MasterChef code/state | codehash d539…, 391,915,353 balance | identical codehash; balance 391,915,353; victim userInfo unchanged | state unchanged |
| USDC valuation | `391.915352 USDC ≈ $391.92` at $1.00 | token is Multichain bridged USDC, DEX price **~$0.01852**; exit quote = 6.702106 axlUSDC ≈ **$6.70** | **Dossier overstated realizable value by ~58×**; it ignored token depeg/no $1 redemption |
| Flashloan | claimed capital `X=126,424.307419 USDC` with hypothetical 0.05% ($63.21) fee; no lender identified | Real lender found: Equilibre pair 0xb65d hook flash swap, 71,616.61 tokens, **4 bps** fee; 2 loops of 63,212 tokens; total fee 50.570 tokens (~$0.94) | New live flash path; no upfront principal (min capital ~$0.54) |
| Profit at 31 days | 391.915352 tokens (~$391.92) | net tokens 341.345628 → exit 6.702106 axlUSDC; bridge fee 4 KAVA ($0.107); funding/gas $0.04; **net $6.54** | corrected all-in realizable |
| Pool 24/32 tokens | 14.7B kBRISE + 229.997 USDk | live balances confirmed; no DEX market price (Gecko null) | realizable $0, not counted |
| Maturity | 31-day harvest interval | same 2,678,400 s; exact next maturity from pin = 2027-01-30T01:28:35Z | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kava (gas + seed):** buy/hold **0.5 USDC** on Ethereum; approve SquidRouter
  `0xce16F69375520ab01377ce7B88f5BA8C48F8D666` and call `bridgeCall("USDC", 500000,
  "kava", "0xce16F69375520ab01377ce7B88f5BA8C48F8D666",
  abi.encode(recipient,bytes32(0)), recipient, false)` with msg.value = Axelar gas fee.
  Live Axelarscan quote Ethereum→Kava USDC: source_base_fee 3.7053e-6 ETH + confirm
  3.6964e-6 ETH = **0.0000074017 ETH ≈ $0.0114**; destination execution included; time
  ~2–5 min; minimum effectively none (0.5 USDC tested on fork at block 26,739,852 with
  success, `evidence/squid_funding_test.log`). Receive ~0.5 axlUSDC on Kava (SquidRouter
  payload length 64 sends directly to recipient).
- **Gas-token acquisition on Kava:** swap 0.15 axlUSDC → 0.135763 official USDt via
  Equilibre `0x4a18f16b6a4f695639b0d1390263def2e91fc60f`; swap USDt → **5.037438 KAVA**
  via Equilibre `0xbe87f2e81aa16238445651fabf62ae097498c200`; unwrap WKAVA → KAVA. Live
  quotes at pin saved in `evidence/weld_exit_and_bridge.json`. 4 KAVA pays the exit bridge
  gas service; 1.037 KAVA remains (~$0.028) for Kava gas (1 gwei; execute gas 571,901 +
  lifecycle <3M gas ≈ $0.00008).
- **Kava → ETH (profit repatriation):** after drain, swap profit `341.345628` MultiUSDC →
  **6.702106 axlUSDC** via Equilibre `0x7a08708E06A118F2B22C9000A990155bdEdC31d1`
  (`getAmountOut` live; swap tested on fork: exact 6,702,106 received). Then call
  SquidRouter Kava `bridgeCall("axlUSDC", amount, "Ethereum", "0xce16F...", payload=
  abi.encode(recipient,bytes32(0)), recipient, false)` with msg.value = **4 KAVA**; source
  Axelar quote at pin: base 3.331 KAVA + confirm 0.213 KAVA = 3.544 KAVA ≈ $0.093; send
  4 KAVA (excess not refunded by gas service, cost $0.107 conservative). Fork test
  `bridge_ok:1`, axlUSDC after bridge 0. Destination SquidRouter `executeWithToken` sees a
  64-byte payload and transfers native USDC to `recipient`. Time ~2–10 min; failure modes:
  Axelar relayer delay, Squid pause (live `paused()=false`), destination gas; fallback:
  swap axlUSDC→USDt via `0x4a18…` (quote at pin 6.7 axl → 5.78 USDt) then Stargate V2 Kava
  USDT pool `0x41A5b0470D96656Fb3e8f68A218b39AdBca3420b` (live quoteSend to Ethereum =
  112.65 KAVA ≈ $3.02 — uneconomic at this size; Kava→Base EID 30184 fee 9.38 KAVA ≈ $0.25
  then Base→Ethereum bridge), or sell KAVA/USDT via a CEX (Kava/USDT listed; KYC fallback).
- **Net repatriated value at 31 days:** end value = Ethereum USDC `7.052106` (0.35
  unswapped axlUSDC + 6.702106 profit axlUSDC, 1:1) + leftover 1.037 KAVA ($0.02786) =
  $7.07997; start cost = 0.5 USDC + $0.01140 funding fee + $0.02545 Ethereum gas = $0.53685;
  Kava gas ≈ $0.00008; **net $6.543** (calculation JSON).

## 3. Private mempool / front-running

- **Kava EVM has no private mempool/Flashbots relay.** Transactions are public in the Kava
  RPC/Tendermint mempool. Exact submission is direct to the Kava EVM RPC (`https://evm.kava-rpc.com`);
  mitigation: (1) the drain transaction is atomic (both flash loops and repayment happen in
  one tx; a copycat cannot interleave), (2) keep pre-aged accounts/scripts private until
  submission, (3) submit at/just after maturity with standard 1 gwei fee and direct RPC,
  (4) use a dedicated own node/RPC if available to reduce propagation leak.
- **Copycat/front-run analysis:** the bug is public and MasterChef state/pre-aging is
  observable; any actor who pre-aged an account at T0 can race the maturity block and drain
  the pool before us. A copycat who sees our pending tx can front-run with their own
  pre-aged account; our tx then reverts at withdraw (balance 1 micro) and we lose only Kava
  gas (~$0.00004). Worst-case loss bounded by gas/bridge fee (~$0.54 total incl. funding).
  No private-mempool ordering guarantee exists on Kava.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **feasible** on Kava via Equilibre stable pair
   `0xB65D7381686A7829dC238AbF785BB2dEE313fB20` (MAI/MultiUSDC):
   - provider: Equilibre Solidly pair; callback `hook(address,uint256,uint256,bytes)`
     (`0x9a7bff79`); asset MultiUSDC `0xfA93…`; live pair balance 71,616,612,243 units.
   - fee: **4 bps (0.04%)** — fork probe `evidence/forge_kava_fee_probe.log`: ratios 0/1/2/3
     bps fail (invariant), 4 bps succeeds (repay `X + X*4/10000 + 1`).
   - exact schedule at 31 days: `B=391,915,353`, `totalP=floor((B-1)*10000/31)=126,424,307,096`;
     `X1=totalP/2=63,212,153,548`; pending1=195,957,675; `B1=195,957,678`;
     `X2=ceil((B1-1)*10000/31)=63,212,153,871`; pending2=195,957,677; fees
     25,284,862 + 25,284,862 = 50,569,724 units; net tokens 341,345,628; MasterChef left 1
     micro-unit. Fork test: both swaps succeed (`gas_execute=571,901`; total test gas 2,973,306).
   - repayment path: pair sends X → hook deposits X to MasterChef, withdraws X+pending,
     repays `X + 4bps` to pair from the same returned X+pending; no external principal.
2. **Acquisition-only flashloan:** not needed; flash supplies full principal; the AMM
   callback itself is the lender. If acquiring the token externally, own capital for 126,424
   tokens at ~$0.0185 would need ~$2,340 (>$500), so flash is the only budget-fit path.
3. **LP/receipt/PT token flashloan:** not applicable — no receipt/PT token exists for Weld
   pool 30; Equilibre pair flash swap already supplies the required token.
4. **Flashloan + collateralized loop:** not applicable/needed; no collateral loop; the
   atomic flash swap is self-repaying from the deposit/withdraw flow.
5. **Cross-chain / non-atomic variant:** an atomic cross-chain flashloan is impossible
   (flash must repay same chain/block). Best non-atomic route is own-capital deposit after
   31 days: requires X1+X2=126,424 tokens (~$2,340) upfront but fully recovered; exceeds
   $500. Waiting longer reduces principal (T=365 days needs ~10,737 tokens ≈ $199, actually
   under $500 in token market value! Wait own-capital route at T=365 days would need 10,737
   tokens ≈ $199 < $500, but locks $199 for 365 days and has more state/competition risk;
   flash at 31 days is superior and feasible). Non-atomic substitute can also pre-age many
   accounts; flash remains the recommended route.
6. **Final determination:** **feasible** — Equilibre pair, asset MultiUSDC, X1/X2 above,
   fee 4 bps = 50.569724 tokens total (~$0.94 at exit value), repayment atomic, net after
   fee 341.345628 tokens. `flashloan_feasible=true`; `flashloan_fee_usd ≈ 0.95`.

## 5. Minimum capital and loopability

- **All-in minimum capital at 31 days:** **$0.54** = 0.5 USDC funding bridge principal
  (returns as axlUSDC, minus 0.15 swapped to KAVA) + Ethereum gas $0.0254 + Axelar funding
  fee $0.0114; Kava gas <$0.0001. Way under $500. (If the user already holds KAVA, only
  Kava gas ~$0.0001 is required; if they hold axlUSDC already, even less.)
- **Fits $500:** yes. Budget shortfall: none. Flash removes the 126k-token principal gate.
- **Loopability:** false in the repeated-farm sense: one 31-day pre-age drains the pool
  once (MasterChef balance → 1 micro-unit); no repeat until new deposits arrive. Within the
  single maturity tx there are **2 flash loops** (X1, X2) because pair liquidity 71.6k
  tokens < total principal 126.4k tokens. Binding constraint: pair MultiUSDC liquidity
  (71,616.61 tokens) and harvest interval 31 days. Stop condition: block.timestamp ≥
  nextHarvestUntil; execute first eligible block for earliest maturity (or wait longer to
  reduce flash fee).
- **Time-accruing curve (flash fee decays as 1/T):**

| Wait days T | Net profit tokens (units) | axlUSDC out | Net USD after all costs |
|---:|---:|---:|---:|
| 31 | 341,345,628 | 6.702106 | **$6.54** |
| 45 | 357,078,430 | 6.997969 | $6.84 |
| 60 | 365,787,660 | 7.161275 | $7.00 |
| 90 | 374,496,890 | 7.324242 | $7.17 |
| 180 | 383,206,120 | 7.486872 | $7.33 |
| 365 | 387,620,388 | 7.569172 | $7.41 |
| 730 | 389,767,870 | 7.609179 | $7.45 |
| 1000 | 390,347,690 | 7.619977 | $7.46 |
| asymptote | 391,915,352 | 7.649165 | $7.49 |

  Net is positive as soon as days > 4 (interest 1 bp/day vs 4 bps one-time flash fee), but
  the contract's harvest interval gates payout at ≥31 days. Earliest cumulative net ≥$5 is
  **T=31 days** ($6.54); no daily compounding loop beyond one drain. Decay/competition:
  longer T reduces flash fee slightly but increases 31–1000 day state/owner/competitor risk;
  execute at T=31. Stop/re-evaluate if MasterChef balance changes or pair liquidity drops.

## 6. Maximum profit and siblings

- **Optimized max now at state:** full pool drain quote = 7.649165 axlUSDC (all 391,915,352
  units) → after 4 KAVA exit fee/conversion/funding/gas = **$7.49** asymptotic max (requires
  waiting ~2+ years; at T=365 days net $7.41; at earliest maturity T=31 days net $6.54).
  Optimized exit uses Equilibre MultiUSDC→axlUSDC (6.702106 at T=31; live pool reserves
  112.06 axlUSDC / 16,422.81 MultiUSDC; 341.3 tokens is ~2% of USDC side); other exits
  checked: WKAVA/USDC Surfswap quote 211.79 WKAVA (≈$5.75), Curve old-asset tricrypto
  USDC→old USDT 4,425 old-USDT (≈$6.13 at $0.00138), ETH/USDC pool 0.5335 Multichain-ETH
  at $13.58 (≈$7.24 but Multichain ETH is dead/unbridgeable), so axlUSDC→Axelar is the only
  clean bridgeable realizable route.
- **Caps:** token exit liquidity (Equilibre axlUSDC reserve 112.06; pool price impact
  already accounted in getAmountOut), flash liquidity 71.6k tokens, and the 31-day gate.

| Sibling target | Chain / address | TVL / live balance | Est. extractable | Status | Evidence |
|---|---|---:|---:|---|---|
| Weld MasterChef pool 30 (target) | Kava `0xAbF3…62D7` | 391,915,353 MultiUSDC units | $6.54 at 31d / $7.49 max | **GO maturity_gated** | `evidence/kava_live_state.json` |
| Weld pool 24 kBRISE | Kava `0xEA61…` / same MasterChef | 14,703,213,629.047445 kBRISE | $0 | no DEX market (Gecko null); mintable KnitToken | `evidence/kava_live_state.json` |
| Weld pool 32 USDk | Kava `0x4724…` / same MasterChef | 229.997 USDk | $0 | no DEX market (Gecko null); mintable KnitToken | `evidence/kava_live_state.json` |
| Weld sibling MasterChef code clusters | Kava `0x9782…,0x3d15…,0xe7bb…,0x5a40…,0x6ce8…,0x7b3e…` | 20/10/10 kBRISE dust or 0 | $0 | dust/unbacked; per dossier lineage | `evidence/siblings_overlap.json` |
| Verified Credits MasterChef (EX-297) | Kava | separate residual USDC pool | handled by EX-297 | same-family sibling, distinct target; same MultiUSDC depeg caveat | `pocs/INDEX.csv` |
| CatsApes / Rising Undead (EX-304/EX-326) | Kava | separate MasterChefs | handled separately | same formula family; distinct contracts | `pocs/INDEX.csv` |
| KnitToken mint family (EX-138/EX-205) | Kava | mintable tokens | n/a | separate token bug; not counted in this $6.54 | `pocs/INDEX.csv` |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has EX-298 as the only Weld Finance row;
  EX-297/304/326 are same-family but distinct MasterChef contracts (not duplicates). No
  EX-01…EX-223 report targets Weld Finance. No duplicate GO on the same target.

## 7. Timing, locks and maturity

- **Exact gate:** `block.timestamp >= lastUpdateTime + 2,678,400` (`harvestInterval`, 31
  days). `lastUpdateTime` is set to `t0` by `deposit(30,0)`; it cannot be set to a past
  timestamp permissionlessly (no setter; owner does not expose a useful function). The
  earliest payout is therefore **T0 + 31 days**. There is no way to shorten except calling
  with T<31 days and waiting for `nextHarvestUntil` anyway (same 31 days), or acquiring a
  pre-aged account from another party (not available; victim's state is not ours).
- **Exact maturity from pin:** Kava block 24,177,607 timestamp `1798594115` =
  **2026-12-30T01:28:35Z**; maturity `1798594115 + 2,678,400 = 1801272515` =
  **2027-01-30T01:28:35Z** (block timestamp must be ≥; Kava produces blocks ~1s).
- **Dated calendar:** T0 (now) — preAge tx on Kava (pre-fund 0.5 USDC via Squid from ETH) →
  wait 31 days (monitor owner/victim/competitor; victim claim unbacked and owner inactive
  since 2024) → **2027-01-30T01:28:35Z** executeAtMaturity (atomic 2 flash loops,
  571,901 gas) → exitToAxlUSDC (same day) → SquidRouter bridgeToEthereum with 4 KAVA fee
  (same day) → USDC arrives on Ethereum in ~2–10 minutes → optional USDC→ETH.
- **Optional longer wait:** net rises to $7.00 at 60d, $7.17 at 90d, $7.41 at 365d, max
  $7.49; not recommended because state/competition risk grows for +$0.5–0.9.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: MasterChef/Equilibre code or state changed before maturity | M | H | Re-check codehash, balances/pair liquidity at maturity; abort if balance/pair insufficient; fork simulation immediately before broadcast | 31-day state risk |
| Flash lender liquidity/fee: pair 0xb65d USDC falls below X1/X2 or fee changes | L | M | Live balance check at maturity (needs 63.2k tokens; pin 71.6k); fee 4 bps fork-proven; split loops if needed | low-medium |
| Market/token: MultiUSDC depeg worsens or axlUSDC exit pool quote falls | M | H | Exit quote checked at maturity; need axlOut > ~$5.2 to keep net ≥$5; current $6.70; fallback WKAVA/Curve exits lower | medium |
| Execution/ordering: competitor pre-ages and drains first; Kava no private mempool | M | H | Pre-age early/privately; atomic drain; monitor pool; if front-run only gas lost (~$0.0001) | competition risk remains |
| MEV: copycat/front-run at maturity block | M | M | Atomic tx; direct low-latency RPC; no public advance notice; worst-case gas loss | medium |
| Bridge: Axelar/Squid delay or pause; destination delivery | L | M | `paused()=false`; source call fork-tested; fallback swap to USDt + Stargate/CEX; amount small | bridge delivery dependency |
| Bridge/funding: Ethereum→Kava Squid route fee/limit | L | L | Live fee $0.0114; 0.5 USDC fork test passes; fallback bridge more USDC or CEX KAVA | low |
| Regulatory/legal: permissionless exploit, Kava/US jurisdiction | L | L | Permissionless contract; no KYC; user's jurisdiction responsibility | low |
| Counterparty/admin: owner changes harvestInterval/withdraws or victim acts | L | H | Owner inactive; monitor owner/balance/timestamps daily; abort if pool emptied | low-medium |
| Token behavior: MultiUSDC is Multichain asset (blacklist/unbacked); WKAVA unwrap standard | M | M | Exit immediately at maturity via axlUSDC bridge; never hold MultiUSDC longer than tx | medium |
| KAVA gas/fee volatility; Axelar fee quote changes | L | L | 4 KAVA budget with $0.027 KAVA; check live quote at maturity | low |

- **Worst-case loss:** upfront cost 0.5 USDC + ~$0.037 ETH gas/fees = **~$0.54**, plus
  Kava gas (~$0.0001). If the pre-age tx already landed, that is spent; if state changes or
  a competitor drains before our maturity tx, we lose the $0.54 funding and gas, but no
  flash principal is at risk because the flash swap is atomic and only repays from the
  same-tx withdraw (revert = no fee). Worst-case loss ≈ **$0.55**, not counting opportunity
  cost of the 31-day wait. No 126k principal is ever supplied.

## 9. Execution package

- `broadcast/README.md` — exact addresses, env vars, commands, abort conditions, fallback.
- `broadcast/src/WeldDrainer.sol` — owner-gated two-phase contract: `preAge()`,
  `executeAtMaturity()` (dynamic 2-loop flash schedule with 4 bps repay, leaves 1 micro),
  `exitToAxlUSDC()` (Equilibre MultiUSDC→axlUSDC), `bridgeToEthereum(recipient,fee)`
  (SquidRouter/Axelar; payload 64 bytes).
- `broadcast/script/PreAge.s.sol` — deploys `WeldDrainer` and calls `preAge()`.
- `broadcast/script/Execute.s.sol` — runs execute/exit/bridge with `STEP` env for recovery;
  reads `PRIVATE_KEY`, `DRAINER_ADDRESS`, `RECIPIENT`, `BRIDGE_FEE_WEI` from env.
- `broadcast/test/WeldDrainer.t.sol` — full fork lifecycle at Kava block 24,177,607
  (preAge → warp 31d → execute → exit → Squid bridgeCall success).
- `broadcast/tx_unsigned.json` — unsigned phase-1/phase-2 transaction templates
  (chainId 2222, creation bytecode, calldata, 4 KAVA bridge value note).
- `broadcast/run.sh`, `broadcast/submit.sh` — dry-run default; broadcast requires
  `CONFIRM_BROADCAST=YES` and env-only keys.
- Exact commands: dry-run `bash run.sh --dry-run`; preage `CONFIRM_BROADCAST=YES bash submit.sh preage`;
  maturity `CONFIRM_BROADCAST=YES DRAINER_ADDRESS=... RECIPIENT=... bash submit.sh execute`.
  Preflight reads: pool 30 balance, victim/userInfo, pair USDC balance, Squid `paused()`,
  execution quote; abort if any changed unfavourably. Simulation evidence:
  `evidence/forge_weld_final.log`, `evidence/forge_kava_fee_probe.log`,
  `evidence/squid_funding_test.log`.
- Rollback/exit: if `executeAtMaturity` reverts nothing persists (retry at next block); if
  drain succeeds but exit/bridge fails, tokens remain owner-only in `WeldDrainer`; use
  `STEP=exit`, `STEP=bridge`, or fallback swap/bridge manually. Set `DRAINER_ADDRESS` and
  re-run. Owner-only functions prevent others taking contract-held tokens.

## 10. Verdict and reasoning

**GO — maturity_gated.** Decisive numbers at fresh pin (24,177,607): bug live; MasterChef
pool 30 balance 391,915,353 MultiUSDC units; Equilibre pair flash swap feasible (71,616.61
tokens, 4 bps); 31-day pre-age gate; net tokens 341.345628 → 6.702106 axlUSDC; all-in net at
earliest maturity **$6.54** after 4 KAVA exit bridge, funding, gas; minimum capital
**$0.54**; max/eventual **$7.49**; maturity **2027-01-30T01:28:35Z** (31 days from pin).
Dossier's $391.92 headline is wrong because Kava MultiUSDC is depegged Multichain USDC; the
corrected live realizable value still clears $5. What would flip to NO-GO: MultiUSDC/axlUSDC
exit quote falling so axlUSDC out < ~$5.17 (≈-23% from current), pool balance < ~$300
tokens' worth, pair liquidity below 63.2k tokens at maturity, owner/victim draining the pool
during the 31-day wait, or a competitor taking it first. Residual caveats: 31-day state/
competition risk and Axelar/Squid destination delivery (source call fork-proven; confidence
MEDIUM per brief because a live bridge/destination externality and 31-day state remain).

## 11. Evidence index

- `evidence/pins.json` — raw block header/chainId/gasPrice for Kava block 24,177,607
  (`0x27573be3d2e1c499a334cda33849e076e23a741ffc5883b990f6f8f4b484cbaf`, timestamp
  1798594115) and Ethereum block 26,739,852.
- `evidence/kava_live_state.json` — raw eth_getCode/eth_call at pin: MasterChef code/hash,
  poolLength/tokenPerBlock/totalAllocPoint/owner/startBlock, poolInfo 24/30/32, victim
  userInfo/pendingToken, token balances, pair code/token0/token1/reserves/stable/balances,
  canonical lender code=0 checks.
- `evidence/weld_exit_and_bridge.json` — raw getAmountOut quotes for MultiUSDC→axlUSDC
  (341,345,628 and full 391,915,352), axlUSDC→USDt, USDt→WKAVA, pair reserves, Squid paused/
  gateway state.
- `evidence/axelar_fees.json` — live Axelarscan fee quotes Kava→Ethereum and Ethereum→Kava.
- `evidence/kava_usdc_market.json` — DefiLlama prices (KAVA/axlUSDC/USDt) and Gecko token
  record showing MultiUSDC price $0.0185177.
- `evidence/forge_weld_final.log` — final full-lifecycle fork test PASS (gas_execute 571,901;
  usdc_after_drain 341,345,628; chef_after_drain 1; axl_quote/after 6,702,106; bridge_ok 1).
- `evidence/forge_kava_fee_probe.log` — flash fee probe: 0/1/2/3 bps fail, 4 bps succeeds.
- `evidence/squid_funding_test.log` — Ethereum→Kava SquidRouter 0.5 USDC funding test PASS.
- `evidence/calculations.json` — all arithmetic, funding/exit/bridge costs, cumulative curve,
  net and max/min capital.
- `evidence/siblings_overlap.json` — sibling targets, valuation, duplicates.
- `evidence/WeldDrainer.t.sol`, `evidence/KavaFeeProbe.t.sol` — harness sources.
- **UNVERIFIED:** Axelar/Squid destination-side delivery not observed live end-to-end
  (source-side `bridgeCall` fork-tested and Axelarscan route/fee live; recent Kava→Ethereum
  Squid transfers observed via Axelarscan). Pool 24/32 token market prices returned null on
  Gecko (no observable exit → valued $0). All raw reads are at the pinned blocks; no
  broadcast/sign/transfer was performed in this work.
