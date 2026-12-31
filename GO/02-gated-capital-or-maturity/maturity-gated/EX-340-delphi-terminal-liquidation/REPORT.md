# EX-340 — Delphi — Gensyn

**Verdict:** **GO** · **Category:** `maturity_gated`
**Confidence:** MEDIUM · **State checked at:** block 19,943,033 (2026-12-30 03:43:45 UTC, hash `0xef26070a917fc2181776429849271899c691ffbc68f8aaa5bc2106938f9e8bb9`)
**Dossier:** `extractables/conditional/EX-340-delphi-terminal-liquidation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug still live and path reachable.** LMSR `LmsrMarket.liquidate()` pays every share at the
  frozen final marginal price for `FAILED`/`EXPIRED` markets (TOB-GEN-LMSR-1). The deployed
  LMSR gateway/impl/factory code hashes are byte-identical to the dossier at the fresh pin.
- **Target:** "Will the Kansas City Chiefs win Super Bowl LXI?" market
  `0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac` is still `OPEN` with USDC balance **37.143645**,
  `pool=36.316891`, `tradingFees=0.540754`, `b=14.167265301529621e18`, `tradingFee=2%`.
  `tradingDeadline=1802592000` (2027-02-14 08:00 UTC), `earliestResolveTime=1802620800`
  (2027-02-14 16:00 UTC), `settlementDeadline=1803225600` (2027-02-21 16:00 UTC). The on-chain
  metadata resolution window runs to 2027-02-16 08:00 UTC, so at `earliestResolveTime` the
  Super Bowl LXI winner does not exist and the oracle cannot settle; the live keeper/relayer
  pattern fails such markets promptly (59→60 failed markets observed across pins).
- **Exact live economics (optimized, 121 outcome-0 shares):** pay **86.445129 USDC**, receive
  **120.717505 USDC** on `liquidate` after failure = **+34.272376 USDC on-chain** (+39.6%
  return), leaving 0.315612 USDC headroom in the pool. After Relay ETH↔Gensyn funding and
  Gensyn→Ethereum repatriation plus gas, all-in **expected net ≈ $33.47** (on-chain max
  $34.272376; bridge/swap cost ~$0.80-1.02). Minimum all-in capital **$86.88** (fits $500;
  wallet funding 0.062 ETH ≈ $95.46 leaves ~$5.59 USDC + ~$3 ETH residual).
- **Gate / maturity:** buy now locks capital until **2027-02-14 16:00 UTC** (~46.5 days);
  permissionless `resolveMarket` then triggers the off-chain failure. It is not loopable and
  the oracle failure is an off-chain dependency (hence confidence MEDIUM, not HIGH). If the
  oracle instead settles normally, the position is an outcome bet and worst-case loss is
  the full 86.45 USDC principal + gas/bridge (~$87).
- **Verdict:** **GO (`maturity_gated`)**, 46.5-day lock, expected net **$33.47**, max **$33.47**
  all-in ($34.27 on-chain), min capital **$86.88** (< $500), flashloan impossible/not needed.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Delphi prediction markets on Gensyn Mainnet (chain ID 685689, OP Stack
  L2, native gas ETH; USDC.e `0x5b32c997211621d55a89Cc5abAF1cC21F3A6ddF5`, 6 decimals,
  "Bridged USDC (Stargate)").
- **Deployed code re-checked at block 19,943,033** (`evidence/delphi_fresh_target_state.json`):

| Contract | Address | Codesize | Keccak-256 | Matches dossier |
|---|---|---:|---|---|
| LMSR gateway | `0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747` | 15,630 | `0x68d56b2bf0771cc0ca32b69cc6973f8c2dcca44f1495002c9ab9c62820cc71a3` | yes |
| LMSR market impl | `0x7EA7B3E9598c5b61b582F64531cfd5ce8499bD3B` | 18,522 | `0xa6f86d896917f352478be62a9119d03088991e346da8ce33a415b7cd677dfa7b` | yes |
| LMSR factory | `0x1819a2aeEb96DA9BA1C5262A5c82B6F9c347f99c` | 3,032 | `0xa63cc981368e6af5461294e35cc8f643b89de0d4ebd04e223dad86932e80ab70` | yes |
| Oracle relayer proxy | `0x2c21571036426aB6e333a1f4abD4aa986e855ac2` | 163 | `0xeab07daea32bb7315fcaa6f3d1ac295997bf33ae43fb422e9cbed018cfcdc58c` | yes |
| Target market clone | `0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac` | 45 | `0x007e496c47cc195a433cb495fcb48ebe9256623e5a2871842c7f632f863937d7` | yes |
| DPM-auto impl/gateway | `0x28Eff...` / `0x982a...` | 15,572 / — | `0xa9471259...` / — | yes (dossier lineage) |
| Legacy impl | `0x2fc709DF2fb31D362355D1be3F81EEAB8d238C5f` | 14,034 | `0x365e076e8bc4377d8f256720fb913d6f65e4660a54dc2fc98b33948fe6a47d00` | yes |

- **Exact bug path:** `LmsrGateway.liquidate(market,[outcome])` → `LmsrMarket.liquidate()` permits
  only status `EXPIRED` or `FAILED`, freezes the final marginal price and pays
  `liquidatorTotalReward = numeratorSum36 / (currentExpSum * tokenDecimalScaler)` =
  `shares * outcomeNewExp / newExpSum / 1e12` USDC micro. A buy charges the LMSR integral
  cost (below final marginal price for every share except the last), so buying a cheap
  outcome before `tradingDeadline`, pushing its marginal price toward 1, then liquidating in
  the terminal state pays more than cost out of the pool (creator subsidy + other holders).
  `resolveMarket(market)` is permissionless at/after `earliestResolveTime`; keeper fee is 0;
  the off-chain relayer calls `failMarket` when evidence is unavailable (observed 60 failed
  markets at fresh pin; relayer nonce 736 vs 731 at dossier pin, keeper nonce 1275 vs 1233,
  both active).
- **Live state read** (raw in `evidence/delphi_fresh_target_state.json`):
  `marketStatus()=0`; `balanceOf(market)=37143645`; `getMarket()` =
  `(outcomeCount=2, b=14167265301529621000, tradingFee=20000000000000000,
  tradingDeadline=1802592000, earliestResolveTime=1802620800, settlementDeadline=1803225600,
  pool=36316891, tradingFees=540754, …, winningOutcomeIdx=max)`; `spotPrice(0)=77039`,
  `spotPrice(1)=922960` (1e6 scale); `quoteBuyExactOut(market,0,121e18) =
  (86445129, 5119517958876393589415, 5131498310068875114381)`; `oracleRelayer()=0x2c215...`;
  `settlementLocked(market)=false`.
- **Fork re-execution at fresh pin** (`evidence/delphi_fork_fresh.log`, `delphi_fork_opt.log`,
  `delphi_fork_hist.log`): deployed-code fork test reproduces the dossier's 75-share path
  bit-for-bit (`tokensIn=40317204`, `payout=70743550`, net `30426346`) and optimizes to 121
  shares (`tokensIn=86445129`, `payout=120717505`, net `34272376`, poolAfter=121033117,
  headroom=315612). A **no-mock historical replay** at block 19,847,669 on real failed market
  `0xB0e4b81341AaE56f63Ce086ccA53731e74dBEe76` reproduces `payout=19,140,472` micro USDC for
  buyer `0x80e4...` (profit vs 9.547521 USDC = +9.592951 USDC) without any oracle mock.
- **Upgrade/pause/guard:** LMSR gateway/relayer owners are 3-day TimelockControllers
  (`0xe7d8...`, `0x9F0E...`, `0x6292...`); no privileged role is needed for buy/resolve/
  liquidate. Factory/market code unchanged; no pause observed.

### Difference table (dossier vs fresh live state)

| Item | Dossier at block 19,878,811 (2026-12-28) | Fresh at block 19,943,033 (2026-12-30 03:43 UTC) | Difference |
|---|---|---|---|
| LMSR markets | 856 | **923** | +67 new LMSR markets created since dossier |
| LMSR open / balance | 85 / 4,449.57 USDC | **109 / 5,785.86 USDC** | +24 open, +1,336.29 USDC |
| LMSR awaiting / balance | 8 / 601.94 | **9 / 752.84** | +1 awaiting |
| LMSR failed | 21 (11.70 USDC) | **22 (11.70 USDC)** | +1 failed market, same residue |
| DPM-auto open/failed | 5 (234.49) / 38 (1,959.70) | **5 (234.49) / 38 (1,959.70)** | unchanged |
| Legacy open | 16 (5,806.04) | **16 (5,806.04)** | unchanged |
| LMSR v1 (4 markets) | listed 4, excluded from total** | **4 all EXPIRED, 1,008.13 USDC** | dossier row sum 346+479+856+4=1,685 but total printed 1,681 (omitted 4 v1); fresh total 1,752 |
| Open+awaiting USDC | 11,092.03 | **12,579.23** (LMSR 6,538.70 + DPM-auto 234.49 + legacy 5,806.04) | +1,487.20 |
| Target Super Bowl market | OPEN, USDC 37.143645, pool 36.316891, b=14.1672653e18, fees 540754 | **identical** at 19,943,033 | deployed market state unchanged |
| Target 75-share quote/payout/net | 40.317204 / 70.743550 / 30.426346 | **40.317204 / 70.743550 / 30.426346** | exact match |
| Optimized size | dossier did not optimize (75 sh) | **121 shares -> +34.272376 on-chain** | dossier understated max by 3.84603 USDC |
| Keeper/relayer activity | 1,233 / 731 nonces | **1,275 / 736 nonces** | both still active |
| Resolver metadata | window ends 2027-02-16 08:00 UTC | **same (hash d1ec7d7e…)** | unchanged; still misaligned with 16:00 UTC 2027-02-14 |

## 2. Cross-chain funding and repatriation (ETH treasury)

Gensyn is an OP Stack L2 settling on Ethereum; native gas token is ETH. Live Relay quotes
captured 2026-12-30 (`evidence/relay_quotes_raw.json`, `bridge_summary.json`; ETH ≈ $1,534):

| Route | Protocol/contract | Asset | Amount / fee / time | Failure modes / fallback |
|---|---|---|---|---|
| ETH → Gensyn USDC | Relay (`api.relay.link`, depository `0x4cd00e...bc31`) | ETH→USDC.e | **0.06 ETH ($92.381) → 92.035856 USDC** (min 90.195139), impact -0.39%, ~2 s; fees $0.345 + L1 gas $0.0056 | solver/relayer counterparty, quote/price impact, destination slippage 2% slider; fallback Stargate V2 (LayerZero) native Ethereum USDC→Gensyn USDC.e; canonical L1StandardBridge for ETH |
| ETH → Gensyn gas ETH | Relay | ETH→ETH | **0.002 ETH ($3.079) → 0.001960805 ETH** (min 0.00190786), impact -1.96%, ~2 s (fee ~$0.060) | fixed fee is large % of small bridge; fallback canonical L1StandardBridge `0x611718beda147c549bdfddf7b92d74da4407d63f` `depositETH` (~minutes, L1 gas; withdrawal has 7-day challenge) |
| Gensyn → ETH | Relay | USDC.e→ETH | **120 USDC → 0.077696226 ETH ($119.628)** (min 0.0761423 ETH), impact -0.29%, ~4 s; 50 USDC → 0.032364193 ETH ($49.831); fees $0.216 + L2 gas ~$0.117 (conservative maxFee; actual L2 gas at 250 wei base fee is <$0.001) | relayer/LP counterparty, route liquidity, fixed fee at small sizes; fallbacks: Relay USDC.e→Base/Arbitrum/Ethereum USDC, Stargate V2 USDC→Ethereum USDC then swap, or CEX (KYC) |
| Gas token acquisition | same ETH↔Gensyn route | ETH native | 0.002 ETH delivered as native ETH; sufficient for approve+buy+resolve+liquidate (L2 gas ~1,000,250 wei gas price, GasPriceOracle L1 fee for 32 bytes = 317,326,698 wei) | L2 congestion/sequencer outage; fallback canonical bridge |

**Net repatriated arithmetic (all-in):** wallet funds 0.062 ETH = **$95.460719** → receives
92.035856 USDC + 0.001960805 ETH ($3.019030). Buy 121 shares costs 86.445129 USDC, leaving
5.590727 USDC. Liquidation pays 120.717505 USDC → 126.308232 USDC; exit at quoted ratio
0.9969002 USD/USDC = **$125.91670**; remaining ETH after ≤0.000003 ETH gas = 0.001957805 ETH
= **$3.01441**. Final value **$128.93112**; funding cost $0.42396 + exit cost $0.39153 +
gas ~$0.01 → **all-in net $33.4704** (vs $34.272376 on-chain; bridge/swap/Gas drag ≈ $0.80).
**Minimum capital:** principal $86.445129 + funding cost + gas ≈ **$86.879**; fits $500.
Fallback routes are worse for yield only if Relay is unavailable; canonical ETH deposit is
safe but slow; Stargate V2 is the canonical USDC bridge per Gensyn docs.

## 3. Private mempool / front-running

- Gensyn is an OP Stack L2 hosted by Conduit with sequencer
  `0x4200000000000000000000000000000000000011`. No Flashbots Protect, MEV Blocker, bloXroute,
  Merkle, Titan or chain-native private mempool is documented/available on chain 685689; the
  Conduit public RPC has no MEV-protected endpoint (`evidence/delphi_fresh_target_state.json`
  gas/chain probes; Gensyn docs `docs.gensyn.network/network-information`).
- **Submission command** (with `PRIVATE_KEY` exported in shell, never in files):
  `RPC_URL=<gensyn-rpc> CONFIRM_BROADCAST=YES ACTION=buy ./run.sh` or `cast send --rpc-url
  "$RPC_URL" --private-key "$PRIVATE_KEY" <to> <calldata>` from `unsigned_txs.json`.
  Use a dedicated/keyed Conduit RPC or direct node; do not use a public mempool if avoidable.
- **Copycat/front-run analysis:** buy is an atomic call to `buyExactOut` with exact shares
  and `maxTokensIn` 0.5% above quote; a copycat seeing the pending tx could only buy the
  same outcome ahead and move price up, bounded by the slippage cap (at 121 shares max cost
  is 86,877,354 micro USDC, only 422,225 micro = $0.4322 more than quote). Position is held
  as ERC-6909 balance in the buyer's address; `liquidate` is callable only by the shareholder
  (shares pulled from `msg.sender`), so a copycat cannot steal the exit. No bundle/private
  relay exists; mitigate by atomic single-tx buy, small size, and not announcing the target.
  Risk is bounded to ≤ $0.43 extra entry slippage plus gas/bridge.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDC.e):** **impossible for the exploit** — the
   position must be held from the buy across the 2027-02-14 16:00 UTC resolution/failure
   gate; a flashloan must be repaid in the same transaction/block, and there is no atomic
   path to force `FAILED` before `tradingDeadline`/`earliestResolveTime`. There is also no
   verified Gensyn flashloan provider: canonical addresses probed at pin have **0 code**
   (Aave V3 Pool `0x87870B...`, Balancer Vault `0xBA1222...`, Uniswap V3 Factory
   `0x1F9843...`, Morpho Blue `0xBBBBBB...`); no Gensyn-native lending market was found.
2. **Acquisition-only flashloan:** cannot bridge the multi-block lock; even if USDC were
   borrowed atomically, it must be repaid in the same tx while shares cannot be liquidated
   until the failure gate. No.
3. **LP/receipt/PT token flashloan:** no lender or receipt market for Delphi ERC-6909 outcome
   shares; outcome shares themselves are not flashloanable (no AMM/lender). Not applicable.
4. **Flashloan + collateralized loop:** no lending/collateral market for Delphi outcome
   positions on Gensyn; no loop. Not applicable.
5. **Cross-chain / non-atomic substitute:** own capital 86.45 USDC (under $500), funded via
   Relay ETH→USDC as above; no flashloan needed. Holding period 46.5 days is the decisive
   reason atomic lending cannot work.
6. **Final determination:** **flashloan impossible (multi-block lock, no lender) and
   unnecessary (principal $86.45 < $500 budget).** `verdict.json`: `flashloan_feasible=false`,
   `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal 86.445129 USDC + Relay funding cost (~$0.424 on 0.062
  ETH package) + Gensyn L2/L1 gas (~$0.01) = **$86.879** (`evidence/calculations.json`);
  wallet funding of 0.06 ETH + 0.002 ETH = 0.062 ETH ($95.4607) leaves residual 5.59 USDC +
  ~$3.01 ETH in wallet. **Fits $500**, shortfall $0, uses 17.4% of budget.
- **Loopability:** **not loopable** (`loopable=false`, `loops=1`). One-shot per LMSR market:
  `liquidate` consumes the position and the market ends `FAILED`/`EXPIRED`; no repeat inside
  the same market. The target is the only open LMSR market with a deterministic
  resolution-window/`settlement_starts` misalignment among 109 open LMSR markets (101 with
  parseable ISO dates: only this market has criteria end > settlement_starts; gap 40h).
  Other open markets settle normally at their settlement start (evidence could be available);
  legacy markets require creator inaction (creator 0x14c003 has 78 settled / 0 expired; not a
  permissionless gate); DPM-auto open markets also have settlement_starts after event windows.
  Cumulative profit = single execution **$33.47**; no decay curve beyond one shot. Stop
  condition: if market resolves normally (`status=2`) instead of `FAILED`, stop; do not add.

## 6. Maximum profit and siblings

- **Optimized size (live pool 36.316891, b=14.167265301529621e18, USDC balance 37.143645):**
  search 100–160 shares on deployed quote; max at **121 shares**: pay 86.445129, payout
  120.717505, on-chain net **34.272376 USDC** (pool after buy 121.033117, payout headroom
  0.315612). 120 sh = 34.272212; 122 sh = 34.271302; 150 sh = 33.947145; 75 sh = 30.426346
  (dossier value). Beyond ~121 shares marginal payout grows slower than cost because final
  price is already ~0.995; pool solvency caps payout. Optimized max extractable on-chain =
  **$34.272376**; all-in net after bridges = **$33.4704**; `expected_profit_now_usd=33.47`,
  `max_profit_usd=33.47` (on-chain max $34.27 shown for transparency).
- **Sibling table** (fresh pin 19,943,033; all amounts USDC):

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / gate | Evidence |
|---|---|---|---:|---:|---|---|
| Super Bowl LXI LMSR (THIS) | Gensyn | `0xd8AE...36ac` | bal 37.14; pool 36.32; b 14.17 | **$34.27 on-chain / $33.47 all-in** | GO maturity 2027-02-14 16:00 UTC; deterministic window misalignment | fresh state, fork, metadata |
| Other 108 open LMSR markets | Gensyn | e.g. `0x317d...6ac` etc. | 5,748.72 USDC total (5785.86-37.14) | $0 deterministic; stochastic only if oracle fails | settlement_starts ≥ criteria end for 101 parseable; not deterministic | `delphi_fresh_lmsr_open_metadata.json` |
| 22 FAILED LMSR markets | Gensyn | list in scan | 11.70 USDC balance | $0 to outsider (no shares; holders claim) | FAILED, trading closed | `delphi_fresh_scan_raw.json` |
| 9 AWAITING LMSR | Gensyn | list in scan | 752.84 | $0 (cannot buy after deadline) | AWAITING | same |
| DPM-auto 5 open | Gensyn | `0x0215...`, `0x85fb...`, etc. | 234.49 | $0 deterministic | oracle automated; settlement after evidence; 4 long-dated (2026-12-31 to 2027-08) | `delphi_fresh_dpm_legacy_open.json` |
| DPM-auto 38 FAILED | Gensyn | list in scan | 1,959.70 | $0 outsider | FAILED, holders only | scan |
| Legacy 16 open | Gensyn | incl. `0x8cc9...` (2,056), `0x7e34...` (1,100), `0x9cf3...` (1,132), `0xd73f...` (1,054) | 5,806.04 | $0 deterministic (creator gate) | `submitWinner` only creator; creator 0x14c003 78 settled/0 expired; requires victim inaction | `delphi_legacy_creator_status.json` |
| Legacy 73 expired / 257 settled | Gensyn | scan | 189.02 / 1,417.88 | $0 outsider (settled or expired holders) | no shares | scan |
| LMSR v1 (4) | Gensyn | scan | 1,008.13 | $0 outsider (3 expired, 1 other) | old factory | scan |

- **What caps total:** the single misaligned market's pool balance (37.14 USDC) + creator
  subsidy; liquidation consumes pool; no repeat. Max outside this market is $0 deterministic.
  **Duplicate/overlap check:** `pocs/INDEX.csv` contains only EX-340 for Delphi; no prior
  `execution-campaign/reports/EX-*` file mentions Delphi/Gensyn; no prior campaign sibling.
  No duplicate.

## 7. Timing, locks and maturity

- **Gate:** market must reach `FAILED` (or `EXPIRED`). The buyer must be in before
  `tradingDeadline=1802592000` (2027-02-14 08:00 UTC). `resolveMarket` is permissionless at/after
  `earliestResolveTime=1802620800` (2027-02-14 16:00 UTC), before `settlementDeadline=1803225600`
  (2027-02-21 16:00 UTC). On-chain metadata hash `d1ec7d7e…` says Super Bowl LXI is scheduled
  for 2027-02-14 and its resolution criteria window runs to **2027-02-16T08:00:00Z**; at
  16:00 UTC on Feb 14 the game is not concluded/winner does not exist. The off-chain relayer
  has historically failed markets seconds after earliest resolution when evidence is missing
  (e.g., block 19,847,670 fail tx from relayer `0xdde...` via watchtower `0x9131...` for
  historical market `0xB0e4...`; keepers/relayers active, nonces increased).
- **Locks >24h:** buying at T0 locks funds until **2027-02-14 16:00 UTC** = **46.5 days**
  (`maturity_days=46.5`, `maturity_date=2027-02-14`) if entering at current state. Profit at
  maturity = $33.47 all-in on $86.88. Ways to shorten: buy just before the 2027-02-14 08:00
  deadline (then only ~8 h to earliest resolve) — same structural misalignment, but the
  live pool/price state may change over 46 days and the 121-share quote is only valid at the
  current pin; no early-exit/secondary market for ERC-6909 shares; cannot transfer to shorten
  lock (position held by attacker anyway).
- **Dated calendar (UTC):** T0 2026-12-30 03:43 (pin) → fund ETH→Gensyn via Relay (0.06
  ETH→USDC + 0.002 ETH gas, ~2 s each) → approve+buy 121 shares before **2027-02-14 08:00**
  (best: buy near deadline only if re-quoting; otherwise T0) → lock until **2027-02-14
  16:00** → call `resolveMarket` (permissionless) → relayer sets `FAILED` (seconds; monitor
  `marketStatus()==4`) → call `liquidate(market,[0])` → receive 120.717505 USDC (+ residual)
  → Relay USDC→ETH (~4 s, 0.29%) → Ethereum treasury. If `FAILED` does not occur before
  `settlementDeadline` 2027-02-21 16:00 UTC, market expires (`status=3`) and the same
  `liquidate` path applies; monitor and abort if `status=2 SETTLED`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: gateway/market upgrade, pause, liquidation guard, pool insolvency | L | H | Preflight code hashes at pin; 3-day timelock on owners; fork-tested payout ≤ pool after buy; abort if hashes/state change | Timelock upgrade could change behavior during 46-day lock |
| Oracle/off-chain relayer: resolves normally instead of failing at earliest; evidence becomes available | M | H | Target has deterministic 40h window/`settlement_starts` misalignment; historical pattern 60 failed + relayer active; call resolve at earliest+1; monitor `marketStatus`; abort if game concluded before resolve | Relayer could wait for evidence or game timing changes; then position is an outcome bet, worst-case loss 86.45 USDC |
| Market: price/pool/other traders change target before buy; slippage; USDC.e depeg | M | M | Atomic buy with `maxTokensIn` 0.5% bound; re-quote immediately before broadcast; abort if expected net < $5 or state changed; USDC.e Stargate canonical, redeem via Relay | Other users could trade/move price over 46 days; USDC.e bridge/depeg |
| Execution: wrong chain/RPC, gas spike, nonce/ordering, key handling, failed tx | L | M | Chain ID 685689 check; public/dedicated RPC; env-only key never in files; dry-run `run.sh` + `forge script` simulation; abort conditions | RPC outage/reorg; key compromise; failed tx costs gas only |
| MEV/front-running: copycat buys ahead, sandwich, sequencer ordering, no private relay | M | L | Atomic buy; 50 bps maxTokensIn cap; small size; dedicated RPC; liquidate only by shareholder (shares in your address) | Sequencer/MEV extracts up to $0.43 extra price impact plus gas; copycat cannot steal position |
| Bridge: Relay/Stargate counterparty, quote/solver failure, wrapped asset, delay | L | M | Small amount; capture/verify live quotes; fallbacks canonical OP Stack L1StandardBridge + Stargate V2 + CEX; split funding | Relayer insolvency/route change; canonical withdrawal 7-day challenge |
| Regulatory/legal: prediction market restrictions/geoblock (Delphi geoblocks US and others), securities/tax | M | M | Check jurisdiction/eligibility; on-chain permissionless path; tiny size; no KYC-required venue in primary route | Geoblock/regulatory action could restrict access; US persons barred per Delphi docs |
| Counterparty/admin: timelock owners, oracle operator/relayer admin, creator subsidy/behavior | L | H | Verify timelocks/code; monitor relayer/keeper; no reliance on privileged action for buy/resolve/liquidate; target market creator cannot block liquidation after failure | 3-day timelock upgrades, relayer policy change, creator can't settle but oracle behavior controls gate |

- **Worst-case loss:** full purchase cost 86.445129 USDC + bridge funding cost (~$0.42) +
  exit/gas (~$0.40) ≈ **$87.27** (or wallet 0.062 ETH = $95.46 if considering gross funding,
  with ~$8 residual recoverable) if the oracle settles normally and outcome 0 loses; the
  position pays 0 in that case. Transaction-only failure before buy loses just gas (<$0.01).

## 9. Execution package

- Files: `broadcast/README.md` (commands, addresses, abort list, private-mempool route,
  rollback), `broadcast/run.sh` (dry-run default; explicit `CONFIRM_BROADCAST=YES` for
  broadcast; exports `SIMULATE`), `broadcast/submit.sh` (guarded wrapper), `broadcast/script/
  Broadcast.s.sol` (Foundry `vm.startBroadcast` buy leg reading `RPC_URL`/`PRIVATE_KEY` from
  env; simulation via `SIMULATE=true`), `broadcast/script/Settle.s.sol` (resolve/liquidate
  leg), `broadcast/unsigned_txs.json` (exact calldata), `broadcast/foundry.toml`,
  `broadcast/remappings.txt`, and vendored `broadcast/lib/forge-std/` (unlisted).
- Exact commands (env names only; no keys in files):
  `cd broadcast; export RPC_URL=<gensyn-rpc>; ./run.sh` (dry-run buy);
  `ACTION=liquidate ./run.sh` (dry-run full lifecycle); `export PRIVATE_KEY`; then
  `CONFIRM_BROADCAST=YES ACTION=buy ./run.sh`; after 2027-02-14 16:00 UTC
  `CONFIRM_BROADCAST=YES ACTION=resolve ./run.sh`; after `marketStatus()==4`,
  `CONFIRM_BROADCAST=YES ACTION=liquidate ./run.sh`.
- Preflight/expected output/abort conditions: see `broadcast/README.md` and simulation logs
  `evidence/run_buy.log` (`quotedIn=86445129`, `maxTokensIn=86877354`, `sharesHeld=121e18`),
  `evidence/run_resolve.log`, `evidence/run_liquidate.log` (`payout_micro_USDC=120717505`),
  `evidence/delphi_fork_opt.log`, `evidence/delphi_fork_hist.log`. `submit.sh` refused without
  env guards (`evidence/submit_refuse.log`). Simulation/fork evidence: `evidence/
  delphi_fork_fresh.log`, `delphi_fork_hist.log`, `delphi_fork_opt.log`.
- Rollback/exit plan: if buy lands and resolve reverts, retry after earliest; if market
  settles normally (status 2), there is no liquidation exit — outcome 0 pays only on Chiefs
  win; worst-case loss 86.45 USDC; if liquidate reverts, stop and inspect codehash/status.

## 10. Verdict and reasoning

**GO (`maturity_gated`, confidence MEDIUM).** Decisive live facts: (1) LMSR gateway/impl/
factory bytecode hashes match the audited deployment; (2) Super Bowl market is `OPEN` at pin
19,943,033 with unchanged pool/balance/quote and exact fork-verified payout; (3) optimized
121-share trade yields **+34.272376 USDC on-chain / +$33.47 all-in** on **$86.879 minimum
capital**, fitting the $500 budget; (4) the resolution window (to 2027-02-16 08:00 UTC)
extends 40h beyond `settlement_starts` (2027-02-14 16:00 UTC) while the game is scheduled
for 2027-02-14, and the active keeper/relayer historically fails such markets quickly
(60 failed markets, historical no-mock replay reproduces +9.59 USDC profit); (5) capital
must be locked until **2027-02-14 16:00 UTC** (46.5 days), so category `maturity_gated`, and
the off-chain relayer response is not atomically forceable (MEDIUM confidence).
**What would flip / risks:** if the relayer delays resolution until evidence exists or the
oracle settles normally, the position becomes a 7.7%-implied-probability outcome bet with
worst-case loss ~$87.27 (86.45 USDC principal). Do not broadcast after the game has started
or if the market is no longer OPEN/quote changed; re-run preflight and verify `marketStatus`,
`earliestResolveTime`, and code hashes before each leg. Residual caveats for parent: historical
relayer failure behavior is off-chain and modeled via mock on the live market (no-mock only on
historical failed market); Gensyn has no private mempool; USDC.e liquidity exits via Relay.
`flashloan_feasible=false` (multi-block lock prevents repayment; no lender); `loopable=false`
(one market, one shot).

## 11. Evidence index

- `evidence/delphi_fresh_target_state.json` — raw calls at block 19,943,033: block header,
  `marketStatus`, `getMarket`, `getMarketMetadata`, `spotPrice`, `balanceOf`, `quoteBuy*`,
  gateway `oracleRelayer`/`settlementLocked`, code sizes/keccak, GasPriceOracle `l1BaseFee`/
  `getL1Fee`, relayer/keeper nonces, canonical lender code probes (0 bytes each).
- `evidence/delphi_fresh_scan_raw.json` — fresh full inventory of 1,752 market proxies across
  4 factories (status + USDC balance + LMSR/LMSR-v1 `getMarket` raw).
- `evidence/delphi_fresh_lmsr_open.json` — 109 open LMSR markets decoded.
- `evidence/delphi_fresh_lmsr_open_metadata.json` — on-chain metadata URLs + JSON for all 109
  open LMSR markets (parsed resolution windows; only Super Bowl has criteria end > settlement
  starts, gap 40.00h).
- `evidence/delphi_fresh_dpm_legacy_open.json` — 5 DPM-auto + 16 legacy open markets,
  deadlines/metadata; `evidence/delphi_legacy_creator_status.json` — creator status counts.
- `evidence/historical_fail_tx.json` — block 19,847,670 relayer/watchtower fail tx + receipt.
- `evidence/delphi_fork_fresh.log`, `delphi_fork_opt.log`, `delphi_fork_hist.log` — Foundry
  fork runs at pin 19,943,033 and historical 19,847,669 (75-share replay, 121-share optimum,
  no-mock historical payout 19,140,472).
- `evidence/relay_quotes_raw.json`, `bridge_summary.json`, `calculations.json` — live Relay
  ETH↔Gensyn quotes, exact arithmetic, capital, loopability, flashloan proof, reconciliation
  numbers.
- `evidence/run_buy.log`, `run_resolve.log`, `run_liquidate.log`, `submit_refuse.log` —
  guarded broadcast package dry-run outputs and refusal test.
- `UNVERIFIED`: exact off-chain relayer behavior on 2027-02-14 (cannot be forced on-chain and
  is modeled by `vm.mockCall` on the live market; historical no-mock replay and 60 failed
  markets support it, but the relayer policy on future markets is off-chain). No other
  blocker; live state, code hashes, fork economics, bridge quotes verified.
