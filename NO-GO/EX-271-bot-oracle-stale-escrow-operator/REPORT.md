# EX-271 — BOT Oracle — BOT Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:20:42Z (BOT Chain pin 35483527)
**Dossier:** `extractables/conditional/EX-271-bot-oracle-stale-escrow-operator.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

At fresh BOT Chain pin **35483527** (2026-12-30T02:20:42Z), the coordinator proxy still holds 0.1606 BOT
= 0.0706 accrued fees + exactly **5 stale Pending requests 101–105 × 0.018 BOT = 0.09 BOT escrow**;
`nextRequestId` is still 147 and `OperatorRegistry` still allows anyone to register a 0.1 BOT stake.
Fork tests confirm an unprivileged EOA can register, fulfill all five with forged output, receive 90% =
**0.081 BOT** ($0.2740 at live BOTScan BOT $3.38283), request unstake and recover the 0.1 BOT stake after
3600s; all-in EOA gas 8 tx ≈1,106,250 × 20 gwei = 0.022125 BOT ($0.0748) leaves **~0.058875 BOT
($0.199 local net; BDEX exit nets ~$0.207)**. Official BOT Chain bridge requires outbound **>10 USDT**
with min **1 USDT** fee, so **ETH-treasury realizable value is $0**. Finite 5-request one-shot escrow,
`nextRequestId` unchanged for 2.08 days; far below the $5 floor. **NO-GO — `no_go`.**

## 1. Dossier re-derivation against live state

- **Chain:** BOT Chain mainnet, chain id **677**, native BOT 18 decimals, gas price 20 gwei (base fee 0).
- **Addresses/code (live at pin 35483527):**
  - `OracleCoordinator` proxy `0x9A39fc7A9385F820CC9820E291519762DA0720a3`, ERC-1967 impl
    `0x3B088943AD69B6fCf518F2159e274564B77aE879`, impl 8,964 B sha256
    `60c7700c579ffbbb36f250f37c2d0ed68d6d491229dd2ada2572af4c7a59adad` — exact match to dossier.
  - `OperatorRegistry` proxy `0xfC059C84744843B1651bfa414D5500c0dF8Ca9D1`, impl
    `0x8301DDD175ABfEaD18a3a3755debFB5D52Cc05d2`, impl 5,702 B sha256
    `361a8add99d2e0a515cd0c2eb4da0e0f539fc1877895840436c081dd899dd34f` — exact match.
  - Proxy runtime 163 B sha256 `d2e05898e145bbe886c70d190e352bea85c3ece2858a593a6b56b1effc536311`.
  - Owner/deployer EOA `0xb8a5B87fbE0130717cE57d8C0fD7cD479227Dd03` (nonce 423, balance 0.169936044 BOT,
    coordinator nonce 1); treasury `0xaf59B12ea11914A0373ffbb13FF8b03F8537C599` (balance 0).
- **Bug path in deployed verified source (matches live code):**
  1. `OperatorRegistry.register(string)` requires only `msg.value >= minStake` (0.1 BOT) and
     `op.stake == 0`; no allowlist/admission role. `isActiveOperator` = `stake >= minStake &&
     unstakeRequestedAt == 0`.
  2. `OracleCoordinator.fulfill(id, output)` checks only `operators.isActiveOperator(msg.sender)` and
     `r.status == Pending`; **no `block.timestamp <= createdAt + requestTimeout` check** and no output
     verification. Pays `fee - fee*protocolFeeBps/10000` to operator (90%), accrues 10%.
  3. `OperatorRegistry.withdrawStake()` only checks `unbondingPeriod = 3600s`, not pending disputes or
     24h `challengeWindow`; once stake withdrawn, `slash` caps at 0 (no-op).
- **Live state (raw in `evidence/raw_rpc_reads.json`):** `nextRequestId=147`; `protocolFeeBps=1000`;
  `requestTimeout=3600`; `challengeWindow=86400`; `challengeBond=0.01 BOT`; `minCallbackGas=50k`;
  `maxCallbackGas=1M`; `accruedProtocolFees=70,600,000,000,000,000 wei` (0.0706 BOT); coordinator
  balance `160,600,000,000,000,000 wei` (0.1606 BOT) exactly = accrued + 5 × 0.018 escrow;
  registry balance 0.1 BOT; `minStake=0.1 BOT`; `unbondingPeriod=3600`; `slasher=Coordinator`;
  `operatorCount=1`; `operatorList(0)=owner`, owner active; requests 101–105 status Pending (0),
  fee 0.018 BOT, callbackContract 0, createdAt `1791666992, 1791667417, 1791667610, 1791667661,
  1791667697` (~80.3 days stale at pin timestamp `1798597242`).
- **Requests scan:** of ids 1..146, 141 Fulfilled (status 1), 5 Pending (101–105); id 0 is default
  zero mapping (fee 0). No requests with id ≥147 at fresh pin; no new requests since dossier pin
  35244394 (delta 239,133 blocks, 179,354 s = 2.08 days).
- **Fork tests (pin 35483527) — 4 PASS:** `test_pinned_state_and_stale_requests`,
  `test_fresh_exploit_permissionless_operator_steals_stale_escrow`,
  `test_negative_control_non_operator_cannot_fulfill_and_refund_races`,
  `test_challenge_escape_after_unbonding`. Measured internal gas 918,250, `stolen_fees_wei = 81000000000000000`,
  coordinator outflow 0.081 BOT, accrued +0.009 BOT, stake recovered after warp 3600, requester refund 0
  when resolving after withdrawal.

### Difference table (dossier vs live)

| Item | Dossier said (pin 35244394) | Live observation (pin 35483527) | Difference / significance |
|---|---|---|---|
| Code/impl hashes/pins | Coordinator 8,964 B `60c7…`; Registry 5,702 B `361a…` | identical code sizes/sha256; proxy impl slots identical | unchanged |
| `nextRequestId` / escrow | 147; 5 pending 101–105 × 0.018 = 0.09 BOT; accrued 0.0706; balance 0.1606 | exact same at fresh pin 35483527 (2.08 days later) | no new requests; static one-shot state |
| Gas/net | Fork gas 921,212 → net 0.06257576 BOT (~$0.21 at $3.45/BOT) | Fork internal gas 918,250; strict 8 EOA tx all-in 1,106,250 gas × 20 gwei = 0.022125 BOT → net 0.058875 BOT ($0.199 at $3.38283); local BDEX exit net ~$0.207 | dossier omitted 168k intrinsic + calldata; still ~$0.20 either way |
| BOT price | implied $3.45/BOT from $0.90 TVL | BOTScan `coin_price=3.38283`, gas price 20 gwei; DefiLlama TVL 0.9133/0.2606 = $3.5046; BDEX V2 reserves price $3.4947 | live price slightly lower; gross $0.274 |
| Owner activity | owner inactive ~15–16 days | owner nonce 423, coordinator nonce 1, owner balance 0.169936 BOT; no new coordinator tx | confirms inactivity; 5 requests stale ~80 days |
| Loop/repeatability | conditional, 1h unbonding; not called loopable | nextRequestId still 147 over 2.08 days; no new requests; finite 5 one-shot | not loopable; no maturity_gated stream |
| Bridge/repatriation | not costed in dossier | Official BOT Chain bridge minAmount 10 USD, minFee 1 USDT, bridge unpaused; outbound USDT >10 USDT; 0.081 BOT ≈0.282 USDT cannot bridge | **dossier omitted treasury route: ETH treasury net $0** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain (BOT Chain 677):** Official BOT Chain Bridge; asset **USDT**. Use Ethereum
  BridgeGateway `0x2945d3aF6f012e49f7421252b5fB57D1bb7E6Edd` → BOT `BridgeRouter
  0xef8DC669ECa13E612b67Ff09478352E85bD6CC53` (`deposit` or `depositWithBotGas` for BOT gas), USDT
  (`0xdAC17F958D2ee523a2206206994597C13D831ec7` Ethereum → `0xaBabc7Ddc03e501d190C676BF3d92ef0e6e87a3C`
  BOT, 6 decimals, resourceId `0xac58…cd1d`). Bridge-in fee **0 USDT** per docs; live contract
  `getMinAmountUsd()=10`, `getMaxAmountUsd()=30150`, `getBridgePause()=false`,
  `getTokenPauseByResourceId=false`; expected time minutes (L1 bridge relayer; exact time UNVERIFIED).
  Minimum practical funding 10 USDT (retained mostly as USDT) + Ethereum gas; `depositWithBotGas`
  converts part to native BOT gas; fallback: CEX/on-ramp or swap USDT→BOT on BDEX V2 after bridging USDT.
- **Target chain → ETH treasury (profit):** Native BOT → wrap WBOT `0xD5452816194a3784dBa983426cCe7c122F4abd30`
  → BDEX V2 router `0x1414eD29FdFD322c3c0a830330ed982E2D629e76` swap via pair
  `0xdc7547f3cea82c6af7fd420656ce532c6da9b98d` (USDT/WBOT; reserves 465.584639 USDT / 133.223155 WBOT)
  `getAmountsOut(0.081 WBOT)` = **282,056 raw USDT = $0.282056** → BOT BridgeRouter `0xef8D…7953`
  bridge-out USDT to Ethereum BridgeGateway `0x2945…6Edd`. Bridge-out fee 0.1% min **1 USDT**, and
  transfer must be **>10 USDT** (live `getMinAmountUsd()=10`). 0.282 USDT is **35× below minimum**;
  fee min 1 USDT is >3.5× gross. Cannot repatriate; accumulating 10+ USDT would require ~36× larger
  profit or external funds. Fallback CEX deposit/withdraw fees/min >$0.28; **net to ETH treasury $0.00**.
- **Gas-token acquisition:** from ETH treasury, bridge USDT with `depositWithBotGas` to receive BOT gas;
  locally swap USDT→BOT on BDEX V2; local requirement only 0.122 BOT (~$0.41).

## 3. Private mempool / front-running

- **No native EVM private relay is documented for BOT Chain (chain 677):** public Geth-compatible
  mempool, ~0.75 s blocks (base fee 0), no official Flashbots Protect / MEV Blocker / bloXroute /
  Merkle / Titan endpoint verified. Mitigation: use a dedicated/own RPC or direct-to-validator endpoint
  if available; keep phase 1 as a compact sequence; state has been static ~80 days; preflight all 5
  requests immediately before send. Exact guarded command (NO-GO; do not broadcast):
  `RPC_URL=https://rpc.botchain.ai PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271 PHASE=phase1 ./submit.sh --send`.
- **Copycat analysis:** if phase 1 is visible in public mempool, a copycat can register first (still
  must stake 0.1 BOT), fulfill one or more requests with forged output, or any EOA can call
  `refundIfTimedOut` (status Pending → Refunded) before our tx lands. Each lost request reduces gross
  by 0.0162 BOT; if all lost, our `fulfill` reverts; worst-case loss is gas (~0.008–0.012 BOT ≈$0.03–0.04),
  and the 0.1 BOT stake remains recoverable after 1h via `withdrawStake`. No private key/approval exposed.

## 4. Flashloan feasibility

All hypotheses tested (`evidence/flashloan_checks.json`):

1. **Atomic flashloan of required asset — impossible for staked/native BOT; unnecessary (capital dust).**
   Required working asset is native BOT: 0.1 BOT stake + ~0.022 BOT gas. No native BOT flashloan
   provider. At pin 35483527, canonical lender addresses on BOT Chain have **0 code bytes**:
   Aave V3 Pool `0x87870B…`, Aave V2 LendingPool `0x7d2768…`, Aave AddressesProvider `0x2f39…`,
   Balancer V2 Vault `0xBA12…F2C8`, Morpho Blue `0xBBBB…FFCb`, Euler v1 `0x2718…25d3`, Uniswap V3
   Factory `0x1F98…F984`, Uniswap V2 Router `0x7a25…48D8`. BDEX V2 WBOT/USDT pair `0xdc754…b98d`
   holds **133.223154675 WBOT** and supports `swap(...,bytes)` (`0x022c0d9f`) flash swaps at standard
   0.3% fee (borrow 0.1 WBOT requires repay ~0.1003 WBOT); WBOT has `withdraw(uint256)` (`0x2e1a7d4d`).
   BDEX V3 pools exist for USDT/WBOT (fee 500 pool `0x050a…70a` liquidity `3,215,051,297`; fee 3000/10000
   pools liquidity 0). However, 0.1 BOT stake is locked in `OperatorRegistry` for `unbondingPeriod=3600s`
   and same-tx fee income is only 0.081 BOT < 0.1003 WBOT repayment; native BOT gas cannot be flashloaned.
   Atomic flashloan **impossible**; own capital dust makes it **unnecessary**.
2. **Acquisition-only flashloan — impossible atomically.** Borrow WBOT/USDT → unwrap/swap to BOT →
   register + 5 fulfill → `requestUnstake` still locks 0.1 BOT for 3600s; cannot repay in same tx
   (same-tx income 0.081 BOT; repayment ≥0.1003 WBOT). Non-atomic own 0.1 BOT is optimal.
3. **LP/receipt/PT token flashloan — not applicable.** BDEX V2 LP token exists but does not represent
   the escrow/stake; no receipt or PT token is needed to fulfill requests.
4. **Flashloan + collateralized loop — not applicable.** No lending/collateral market code on BOT Chain
   at canonical addresses; no debt loop exists; profit capped by fixed 0.09 BOT escrow.
5. **Cross-chain / non-atomic variant:** official bridge USDT deposit with `depositWithBotGas` or
   BDEX swap funds own 0.1 BOT; exploit requires 3600s unbonding for stake recovery but fees 0.081 BOT
   arrive in phase 1. No atomic cross-chain path; bridge min 10 USDT and time minutes.
- **Final determination:** **unnecessary (capital is dust) and atomic flashloan impossible** for the
  3600s-locked stake/native gas. `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** local operating capital = 0.1 BOT stake (recoverable after 3600s) + 0.022125 BOT
  gas = 0.122125 BOT = **$0.4131** (stake 0.3383 + gas 0.0748). From ETH treasury, official bridge
  `getMinAmountUsd=10` requires at least **10 USDT** bridged (mostly retained as USDT) plus Ethereum
  gas; wallet capital ~**$10.05**, far below $500. No flashloan fee.
- **Loopability: NOT loopable (loops = 0).** Binding constraint: exactly 5 stale Pending requests
  (0.09 BOT escrow); after fulfilling all five, no Pending request remains and no new request has
  arrived (`nextRequestId=147` unchanged for 239,133 blocks / 2.08 days). Profit per pass = 0.081 BOT
  gross (0.0589 BOT net); cumulative max = 0.0589 BOT; decay = 100% after one batch; stop condition
  any request refunded/fulfilled by competitor or nextRequestId changes. No epoch/reward stream, no
  >24h lock (stake unlocks after 1h); not `maturity_gated`.

## 6. Maximum profit and siblings

- **Optimized size/current-state cap:** fixed 5 × 0.018 = 0.09 BOT escrow; attacker 90% = **0.081 BOT
  = $0.27401 gross**. All-in gas 1,106,250 × 20 gwei = 0.022125 BOT = $0.07485 → net 0.058875 BOT
  = **$0.1992** local BOT value; BDEX exit quote 0.081 WBOT → 0.282056 USDT, minus gas $0.07485
  = **$0.2072 local max**. ETH-treasury realizable = **$0**. No way to increase escrow; any new requests
  would need to be created and time out (60 min) and none exist.
- **Sibling table (`evidence/siblings_scan.json`):**

| Target | Chain | Address | Live balance/TVL | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| OracleCoordinator v3 (target) | BOT Chain | `0x9A39fc7A…20a3` | 0.1606 BOT = 0.0706 accrued + 0.09 escrow | $0.207 local max; $0 ETH treasury | **Live, fork-proven; NO-GO** |
| OperatorRegistry v3 | BOT Chain | `0xfC059C…a9D1` | 0.1 BOT owner stake | 0 (attacker must add 0.1 and recover) | live, `operatorCount=1` |
| OracleCoordinator v1 | BOT Chain | `0x8f487264…B07E` | balance 0; nextRequestId 9; accrued 0 | $0 | inert |
| OperatorRegistry v1 | BOT Chain | `0x6bbf22FD…64D8` | balance 0 | $0 | inert |
| ModelRegistry v1 / Sentinel v1 | BOT Chain | `0x1C86…5B62` / `0x2ca8…5023` | balance 0; code 1,946/4,007 B | $0 | inert |
| ModelRegistry v3 / Sentinel v3 | BOT Chain | `0x2e0b…CfCd` / `0xBBDB…213E` | balance 0; 163 B proxies | $0 | no value |
| Other chains | — | — | DefiLlama lists chain only BOT Chain | $0 | no sibling chains found |
| Duplicate/overlap | 416 INDEX + EX-01..269 | — | Only EX-271 matches BOT Oracle/addresses | none | no duplicate report |

- What caps total: fixed 0.09 BOT escrow, 10 USDT bridge minimum, 1 USDT min fee, 20 gwei gas,
  no other value contracts on chain.

## 7. Timing, locks and maturity

- **Gate:** `fulfill` requires only active operator status; requestTimeout check is missing, so stale
  Pending requests are immediately fulfillable. Registration is permissionless now. No oracle/keeper/
  victim action required; `refundIfTimedOut` is the competing permissionless path anyone can call.
- **Next event:** none; state static since `createdAt` ~80.3 days ago. Owner inactive (nonce 423).
- **Lock:** phase 1 receives 0.081 BOT immediately; 0.1 BOT stake unlockable exactly 3600s after
  `requestUnstake` (`unbondingPeriod=3600`). Not >24h; `maturity_days=0`, `maturity_date=""`.
  Cannot shorten unbonding except owner upgrade (privileged, unavailable); no secondary market for
  stake. Only way to reduce wait is smaller stake? must stake ≥0.1 BOT.
- **Dated calendar (UTC):** T0 = 2026-12-30T02:20:42Z pin / execution T0' → phase 1 tx: register
  (0.1 BOT) + 5 fulfill (fees 0.081 BOT received) + requestUnstake (same block or 2–3 blocks, <3s) →
  T0'+3600s (~1h) withdrawStake returns 0.1 BOT → sell 0.081 BOT for ~0.282056 USDT on BDEX (optional)
  → cannot bridge (<10 USDT min); retain local USDT or hold BOT. No ETH repatriation.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner upgrades proxy to block fulfill/change state | L | H | Preflight impl slot/code hash; execute promptly; owner inactive 2+ days; fork test; abort on change | Owner could upgrade before tx; 0.1 BOT stake locked ≤1h; max loss 0.122 BOT (~$0.41) |
| Market/liquidity: BOT price or BDEX WBOT/USDT reserves change | M | L | Live reserves 465.58 USDT /133.22 WBOT; quote 0.081 BOT → 0.282 USDT; small size | Exit value ~$0.20–0.21 local; <$5 regardless |
| Execution: gas estimate/intrinsic, RPC failure, nonce, phase2 before 3600s | M | L | 20 gwei fixed; all-in 1.106M gas; script checks unbonding elapsed; separate PHASE=withdraw | Gas loss ~$0.03–0.05; phase2 revert retryable after wait |
| MEV/front-run: copycat registers/fulfills or calls refundIfTimedOut on public mempool | M | M | Dedicated/own RPC or private endpoint if available; fast submission; preflight state; abort if request status !=0 | Competitor takes 0.0162 BOT/request; worst-case gas only ~$0.03; stake recoverable |
| Bridge: official bridge min 10 USDT + min 1 USDT fee; bridge out paused or slow | H | M | Live reads `minAmount=10`, `minFee=1`, `bridge_out_paused=false`, token unpaused; do not bridge dust; fallback hold USDT on BOT or CEX (fees > value) | ETH treasury net **$0**; cannot repatriate $0.28 |
| Regulatory/legal: unprivileged exploit / forged oracle output / sanctions | L | L | Self-custody small value, no KYC/allowlist in contracts, lawful jurisdiction; no CEX on local path | Off-ramp/CEX refusals; local only |
| Counterparty/admin: owner `0xb8a5…` controls slasher/treasury/upgrades; challenge requires owner resolve | L | M | Owner inactive 80 days; 1h escape window; fork-verified slash capped at 0 after withdrawal; no owner role needed | If owner returns within 1h and slashes, challenger bond 0.01 BOT + owner resolution could recover fee from stake; profit lost, gas only |
| Token behavior: native BOT (18d) only; no ERC20 transfer weirdness; WBOT wrap/unwrap standard | L | L | Use WBOT only for BDEX quote; native msg.value staking; fork tested | None material |
| Worst-case loss (no bridge funds; on-chain capital) | M | L | Stake recoverable after 1h; cap gas; do not bridge 10 USDT just for this NO-GO | Max local loss 0.122 BOT ≈**$0.41** (gas+stake if frozen); if bridging 10 USDT, max bridge exposure $10, not recommended |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/Ex271Exploit.s.sol`, `broadcast/test/Ex271Fork.t.sol`, `broadcast/unsigned_txs.json`.
- **Env names only:** `RPC_URL` (BOT Chain), `PRIVATE_KEY` (broadcast only), `CONFIRM_BROADCAST`
  (must equal `YES_I_UNDERSTAND_EX271`), `PHASE` (`phase1` default / `withdraw`).
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-271-bot-oracle-stale-escrow-operator/broadcast
  RPC_URL=https://rpc.botchain.ai ./run.sh                 # dry-run: preflight + 4 fork tests
  RPC_URL=https://rpc.botchain.ai PRIVATE_KEY="$PRIVATE_KEY" \
    CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271 PHASE=phase1 ./submit.sh --send   # NO-GO; do not broadcast
  # after logged withdraw_available_at (+3600s):
  RPC_URL=https://rpc.botchain.ai PRIVATE_KEY="$PRIVATE_KEY" \
    CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271 PHASE=withdraw ./submit.sh --send
  ```
- **Preflight checks:** chain 677; `nextRequestId=147`; `minStake=0.1 BOT`; `unbondingPeriod=3600`;
  `accruedProtocolFees=0.0706 BOT`; coordinator balance ≥0.1606 BOT; registry balance ≥0.1 BOT;
  impl slots match; requests 101–105 all Pending; broadcast sentinel + PRIVATE_KEY; script requires
  attacker not active/staked, sender ≥0.13 BOT, and on withdraw checks 3600s elapsed.
- **Expected output:** 4 fork tests PASS; logs `stolen_fees_wei: 81000000000000000`,
  `exec_gas_used: 918250`, `gas_cost_wei_at_20gwei: 18365000000000000`,
  `net_profit_wei_before_usd: 62635000000000000`; coordinator 0.0796 BOT; accrued 0.0796 BOT.
  See `evidence/dryrun.log` / `evidence/fork_tests.log`.
- **Rollback/exit plan:** phase 1 revert before register = gas only; after register if fulfill partial/
  revert, fulfill remaining or requestUnstake then withdrawStake after 1h recovers 0.1 BOT stake;
  deposit all 5 fulfilled requests; unfilled remain refundable by anyone. Do not bridge dust; keep USDT
  local. Worst case stake locked 1h then recovered.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. Gross is fixed **0.081 BOT = $0.2740**; strict all-in local net after 8-tx gas (1,106,250 × 20 gwei
     = 0.022125 BOT = $0.0748) is **0.058875 BOT = $0.1992** (BDEX exit net $0.2072) — ~24× below
     the $5 threshold. Finite 5 stale Pending requests; `nextRequestId=147` unchanged 2.08 days,
     no recurring requests; not `maturity_gated`/loopable.
  2. **ETH treasury net $0.00:** official BOT Chain bridge live `getMinAmountUsd()=10`,
     `getMinFee()=1` USDT, outbound requires >10 USDT and min 1 USDT fee; 0.081 BOT ≈ $0.282 USDT,
     ~35× below minimum. Local DEX exit only yields ~$0.207 on BOT Chain; no economic CEX/bridge.
  3. Flashloan impossible atomically (stake locked 3600s; 0.081 fee < 0.1003 repayment; no native
     BOT lender; all canonical lender addresses 0 code); capital dust 0.122 BOT ($0.41) needs no
     leverage. Dossier's $0.21 local estimate matches only if ignoring intrinsic gas and treasury route.
- **What would change the verdict:** stale escrow reaching ~**1.67 BOT** (18.5× current 0.09 BOT) so
  90% fee net ≥$5 at $3.383/BOT (net requirement 1.4781 BOT + 0.0221 gas = 1.5002 gross /0.9 = 1.667 BOT),
  or BOT price ≥ ~$63/BOT with current 0.081 BOT gross; or bridge min/fee removed and BOT worth enough
  to make >$5 treasury; or observable new request stream where requests go stale and owner stays
  inactive. A boring view: another 90+ stale requests of 0.018 BOT (need ~93 pending) would flip local
  net above $5, still bridge-min-gated.
- **Residual caveats:** gas per EOA tx estimated from fork internal gas + intrinsic; architecture
  owner-upgrade risk exists; exact bridge transit time UNVERIFIED (docs say minutes). No broadcast/
  sign/transfer performed; challenge-escape test uses owner prank only in local fork.

## 11. Evidence index

- `evidence/block_pin.json` — raw BOT Chain block 35483527 header/hash/timestamp.
- `evidence/raw_rpc_reads.json` — full coordinator/registry state, impl slots/hashes, all 147 requests,
  balances, owner operator info.
- `evidence/bridge_params.json` — live bridge config (sanitized), min/max/fee/pause reads, routes/docs.
- `evidence/token_prices.json` — BOTScan stats/price/gas, DefiLlama protocol TVL/implied price, BDEX price.
- `evidence/dex_liquidity.json` — BDEX V2 pair reserves and getAmountsOut quotes; V3 pools.
- `evidence/flashloan_checks.json` — 0-code lender checks, BDEX pair/V3 data, five hypotheses.
- `evidence/siblings_scan.json` — v1/V3 sibling balances/state, DefiLlama chain coverage, duplicate check.
- `evidence/calculations.json`, `evidence/calculations.md` — exact arithmetic.
- `evidence/dryrun.log`, `evidence/fork_tests.log` — guarded dry-run + 4 fork tests at pin 35483527.
- `evidence/negative_controls.txt` — non-operator revert, permissionless refund race, slash-zero after
  withdraw, no flash lenders.
- `evidence/unverified.json` — per-tx gas estimate, deposit min enforcement, BOT quote variance,
  future-request scenario.
