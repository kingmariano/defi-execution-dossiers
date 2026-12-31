# EX-96 — Pumper Launchpad — Stable

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (bug live, economics decisively below GO floor) · **State checked at:** 2026-12-24T20:45:37Z / Stable block `51825229` (`0xffa454177c3603768d82b2692ede40feeb8e466e3afc852881ca42e474d9ac0a`)
**Dossier:** `extractables/executable_now/EX-96-pumper-launchpad-self-transfer-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The legacy `PumperProtocolToken` `_transfer` bug is real and still live on Stable: self-transfer overwrites the same balance slot with `old + value` after computing `from = old - value` and `to = old + value`, doubling a holder's balance every call while supply is unchanged.
- Fresh pinned reads at block `51825229` match the dossier pin `51657011` exactly: 54 legacy tokens hold **`4.382870827282748332 WgUSDT`** total (`4.090726753466746389` in pools + `0.292144073816001943` in reward pots), worth **$4.38** at $1.00/WgUSDT.
- Fork tests at block `51822901` re-confirm the exploit (`TATER` pool drained `1.023331365563160605 WgUSDT`; `V8` reward claim `118219490218475520` wei; fixed-token negative control unchanged).
- **Decisive blocker:** maximum gross custody is **$4.38 < $5 GO floor**, and the exact live outbound LayerZero USDT0 quote Stable→Ethereum (EID 30101) is **`1.594217324596406049 USDT0`**. After Stable gas (~$0.08) and Ethereum funding gas (~$0.62), max net is **~$2.09**. No size or loop can exceed the live $4.38 gross cap.

## 1. Dossier re-derivation against live state

- **Chain / protocol:** Stable mainnet (chain id 988), Pumper Launchpad legacy `PumperProtocolLaunchpad` family (8 launchpads, 54 legacy tokens). Wrapped native gas token `WgUSDT` = `0x817997Ca8394E26CCE3dE3A076a4889b27DbF9dE` (18 decimals; native USDT0 has 18-decimal native interface and 6-decimal ERC-20 at `0x779Ded0c9e1022225f8E0630b35a9b54bE713736`).
- **Exact bug in deployed code:** `PumperProtocolToken._transfer` (source variant at `research/campaigns/remaining-defi-categories/waves/wave_17/work/pumper-launchpad/src/PumperProtocolLaunchpad/src/PumperProtocolToken.sol`, lines 188–227):
  - caches `fromBalOld = _balances[from]` and `toBalOld = _balances[to]`,
  - computes `fromBalNew = fromBalOld - value`, `toBalNew = toBalOld + value`,
  - writes `_balances[from] = fromBalNew; _balances[to] = toBalNew;` with no `from == to` guard.
  - When `from == to`, the second write stores `old + value`; totalSupply unchanged; for an ineligible contract holder (`extcodesize > 0`) `eligibleSupply` is unchanged, so inflated tokens can be sold through `PumperProtocolLaunchpad.sell` without underflow.
- **Live state read (fresh pin `51825229`, timestamp `1798145137` = 2026-12-24T20:45:37Z):**
  - Raw batch `eth_call balanceOf` on `WgUSDT` for all 54 pool and token addresses, `eth_getCode` sizes/hashes on every token, saved in `evidence/live_state_51825229.json`.
  - Sums: pools `4,090,726,753,466,746,389` wei; token reward pots `292,144,073,816,001,943` wei; total `4,382,870,827,282,748,332` wei.
  - All 54 token code sizes match dossier variants (7787/7897/8065/8127/8130/8450 bytes); all row balances and code sizes unchanged vs dossier pin (`evidence/dossier_reconciliation.json`).
  - Target pool `0xa0364141418527E606e2C4DCD3405B2044A73C84` live `fee()` = `10000` (1%), `liquidity()` = `2653273206105615082452244`, token0 = WgUSDT, token1 = TATER (`evidence/live_state_51825229.json`).
  - Provider code checks at pin: canonical Ethereum Aave V3 Pool `0x87870B...`, Balancer V2 Vault `0xBA1222...`, Morpho Blue `0xBBBB...`, Uniswap V3 factory/router `0x1F9843...`/`0xE59242...` all have **zero code** on Stable. Uniswap V3-style target pools themselves DO exist and expose flash (pool fee 1%).
- **Still reachable?** Yes, permissionless; buy dust + self-transfer + sell works; fork re-test passed at block `51822901` (`evidence/fork_test_pinned_51822901.log`).
- **Difference table (dossier vs live):**

| Claim | Dossier value | Live fresh pin `51825229` | Difference |
|---|---:|---:|---|
| Aggregate 54 legacy pools | 4,090,726,753,466,746,389 wei | 4,090,726,753,466,746,389 wei | identical |
| Aggregate 54 reward pots | 292,144,073,816,001,943 wei | 292,144,073,816,001,943 wei | identical |
| Total custody | 4.382870827282748332 WgUSDT (~$4.38) | same | identical |
| Token code sizes | 6 variants / 54 tokens | same 54 sizes | identical |
| "Net positive" / economics | claimed positive; PoC net 1.1415 WgUSDT from 2 contracts | positive on-chain, but max net after bridge/gas ~ **$2.09** (<$5 GO floor) | dossier omitted mandatory cross-chain repatriation fee (1.594217 USDT0) and funding gas |
| Outbound bridge cost | not costed | `quoteSend` EID 30101 = 1.594217324596406049 USDT0 (block 51825312) | material omission |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Asset:** proceeds are native USDT0 on Stable (the chain's native gas token; `WgUSDT` unwraps 1:1 to native USDT0). 1 USDT0 ≈ $1.00 (LI.FI token list at pin `$0.999525`; Stable docs peg native gas to USDT0; WgUSDT market table $1.00).
- **ETH → Stable (funding):** Ethereum USDT (`0xdAC17F958D2ee523a2206206994597C13D831ec7`) → Legacy Mesh OFT adapter `0x6C96dE32CEa08842dcc4058c14d3aaAD7Fa41dee` (LayerZero EID 30101) → mint USDT0 on Stable (`0x779Ded...`, OApp `0xedaba024be4d87974d5aB11C6Dd586963CcCB027`). Mechanism: lock USDT on Ethereum / burn-mint; fee **0.03% + source Ethereum gas**; time ~minutes (3/3 DVN: LayerZero Labs, Canary, Horizen); minimum ~ bridge dust; failure modes: DVN delay, Ethereum congestion, OFT pause. Fallback: Stable Hub / LI.FI Diamond (`0x026F252016A7C47CDEf1F05a3Fc9E20C92a49C37`) or CEX deposit/withdraw USDT0. For a ~$5 funding envelope, estimate **~$0.62** total (Ethereum swap/approve/send gas + 0.03%).
- **Stable → ETH (repatriation):** USDT0 OFT OApp `0xedaba024be4d87974d5aB11C6Dd586963CcCB027` `send()` to EID 30101. Live `quoteSend` at block `51825312` returned `(nativeFee=1.594217324596406049 USDT0, lzTokenFee=0)` for a 4.4 USDT0 transfer (`evidence/layerzero_bridge_quote_51825312.json`); fee is fixed for this route/options. Route burns USDT0 on Stable and unlocks native USDT on Ethereum to recipient; executor delivers destination tx; time ~minutes; failure: message timeout/retry, destination gas/executor failure, OFT/DVN risk. Fallbacks: Stable Hub, CEX withdraw, or leave as USDT0 on Stable (not ETH). **10.3% fee on $4.38 headline value; 36% of gross value.**
- **Gas token acquisition:** native gas IS USDT0; no separate gas token acquisition needed on Stable. Bridging USDT to Stable delivers spendable native USDT0 directly; if using Legacy Mesh with destination converter, no unwrap needed.
- **Net repatriated value:** gross $4.38 − Stable gas $0.08 − LayerZero outbound $1.5942 − Ethereum funding ~$0.62 = **~$2.09** (see `evidence/calculations.json`).

## 3. Private mempool / front-running

- Stable is an EVM L1 with a public mempool, single-slot deterministic finality (~0.7 s blocks), and per docs a base-fee-only fee model where priority tips do not order transactions; no public Flashbots Protect/MEV Blocker/bloXroute relay is documented for Stable (`evidence/UNVERIFIED.md`).
- Submission: use an own/dedicated RPC or direct validator channel; `submit.sh` requires `PRIVATE_RPC_URL` (env name only) for any broadcast. If Enterprise Guaranteed Blockspace is available on the user's account, that is the closest private/priority route; otherwise do not submit through a shared public RPC.
- **Copycat/front-run analysis:** pool drain is a single contract transaction (`PumperDrainer` deploy + `drainPool` + `sweep`, or one deployed contract call). A copycat must observe the pending tx and land first in the same or next ~0.7 s slot; if it lands first it drains the pool and the victim's tx reverts/sells into empty pool. Reward path is a sequence of EOA txs (buy, 50 self-transfers, deposit, claim); a copycat can race the claim after seeing the buy/deposit. Mitigation: pool path atomic; reward path can be done only for the 3 material pots with small value and check state before each tx. Worst-case loss on copycat is gas only (~0.002 USDT0); principal is dust.
- Overall exposure small (<$5), so front-running is not the deciding issue; economics is.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Canonical Aave V3, Balancer V2, Morpho Blue, Euler, and Uniswap V3 factory/router have **no code** on Stable at pin. Uniswap V3-style target pools exist and expose `flash()` at pool `fee()` = **10000 (1%)** with live WgUSDT balance `1.023331365563160609 WgUSDT` for TATER pool `0xa036...` (and `0.256966981341937702 WgUSDT` for V8 pool `0x01E8...`). The required working asset per target is only `1e13` wei WgUSDT ($0.00001) buy dust; borrowing that from a pool at 1% costs `1e11` wei ($0.0000001), plus gas must be paid in native USDT0 from the attacker. Feasible in principle but completely unnecessary and would add fee.
2. **Acquisition-only flashloan:** borrow 1e13 WgUSDT per target, repay 1.01e13 from pool proceeds in same tx. **Unnecessary:** dust capital = $0.00001/target (47 targets = $0.00047) plus ~$0.08 gas, far below $500 budget; flash fee would reduce net.
3. **LP/receipt/PT token flashloan:** No relevant LP/receipt/PT token is required. The exploit holds the underlying legacy ERC-20; Uniswap V3 LP positions are NFTs not needed. **Not applicable.**
4. **Flashloan + collateralized loop:** No Aave/Balancer/Morpho/Euler market found on Stable at pin (`eth_getCode` zero at canonical addresses); even if a lender existed, required capital is $0.00047 and max gross is $4.38, so any flash premium or collateral loop lowers net. **Not applicable / unnecessary.**
5. **Cross-chain / non-atomic variant:** Exploit is single-chain atomic; no multi-block lock. Cross-chain is only funding/repatriation and costs $1.59 fixed outbound; non-atomic funding cannot improve the $4.38 cap. Atomic cross-chain flash is impossible.
6. **Final determination: unnecessary (capital is dust).** `flashloan_feasible: false` in verdict because no flashloan is needed/used; provider field documents Uniswap V3 1% availability and evidence. `flashloan_fee_usd: 0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** dust buys `47 × 1e13 = 4.7e14` wei WgUSDT (~$0.00047) + 3 reward-path dust deposits (`~105 wei + dust`) + Stable gas ~`68.0M gas × 1.125 gwei = 0.0766 USDT0` + outbound LayerZero `1.5942 USDT0` + Ethereum funding gas/swap ~`$0.62` = **~$2.29** (`verdict.min_capital_usd = 2.29`). This is far under the **$500 wallet budget**; budget is not the constraint.
- **Loopability:** one-shot per token; after a pool is drained it cannot be drained again. No per-loop compounding path (self-transfer only inflates the token, capped by pool WgUSDT liquidity and one-time drain). `loopable: false`, `loops: 0`; the only "loop" is iterating the 47 independent pools/3 reward pots once.
- **Binding constraint:** supply-side custody (`$4.38` gross) and fixed cross-chain fee (`$1.5942` outbound + ~$0.62 inbound) vs the $5 GO floor. Shortfall to GO floor ~$2.91 after costs.

## 6. Maximum profit and siblings

- **Optimized size:** sell the entire pool's WgUSDT reserve by inflating enough to cross all liquidity; fork test on TATER recovered `1.023331265563160605 WgUSDT` of `1.023331365563160609` gross pool balance (leaving `100,000,000,004` wei dust due to V3 tick/liquidity floor) at `1,147,670` gas for the drain path. Reward claim on V8 recovered `118,219,490,218,475,520` wei against a `119,000,000,000,000,002` wei pot with a `105` wei deposit.
- **Live-liquidity-capped maximum (net of all costs):**
  - Material targets: 47 pools `4.090726753466746389 WgUSDT` + 3 reward pots `0.29214014578408415 WgUSDT` = `4.382866899250830539 WgUSDT` gross; dust below threshold `0.000003928` skipped.
  - Costs: Stable gas `0.07655 USDT0` (68,044,641 gas estimate), outbound LayerZero quote `1.594217324596406049 USDT0`, Ethereum funding `$0.62`; total costs `2.29077`.
  - **Max net = $2.0921** (`evidence/calculations.json`; `verdict.max_profit_usd = 2.09`).
- **Sibling table:**

| Target | Chain | Address | Live custody / liquidity | Est. extractable gross | Status | Evidence |
|---|---|---|---:|---:|---|---|
| 47 legacy pools (6 variants) | Stable | pools listed in `broadcast/src/PumperTargets.sol` | `4.090726753466746389 WgUSDT` | $4.09 | LIVE, fork-verified on TATER; all code sizes match legacy variants | `evidence/live_state_51825229.json`, `evidence/fork_test_pinned_51822901.log` |
| 3 legacy reward pots (V8, 0x4158, 0x38cbd) | Stable | tokens `0x6655...e115`, `0x4158...0c8c`, `0x38cb...7ab` | `0.29214014578408415 WgUSDT` | $0.292 | LIVE, V8 fork-verified; 0x4158 token has no pool balance but reward pot payable via launchpad 0x3d9e...; 0x38cbd same | `evidence/live_state_51825229.json` |
| 4 dust legacy tokens (<0.0005 WgUSDT each; 0.000003928 total) | Stable | rows in `evidence/live_state_51825229.json` | `0.000003928 WgUSDT` | ~$0.000004 | dust below gas | same |
| Later Pumper families: `PumperLaunchpad` (5/28 tokens), `V4` (3/11), `V4Multi` (1/1), `V4Multi4` (1/3), `LockLaunchpad` (3/4), registry 101 tokens | Stable | registry `0x7Cd190e5Ba34C1Ec8FE07F78EddB026719940492` | fixed standard `PumperToken` (OZ sequential ERC20) | $0 | fixed per dossier; not vulnerable to self-transfer write; no further siblings found | `addresses/pumper-launchpad.json`, dossier §1 |
| Other chains | — | none | — | $0 | Pumper deployments only on Stable; no cross-chain token balance affected by Stable balance bug | `addresses/pumper-launchpad.json` |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-96 for Pumper/Stable; no EX-01…EX-83 report references Pumper; no overlap with any other EX dossier. No sibling value changes the $4.38 gross cap.
- **Arithmetic:** $4.382867 gross − $0.07655 gas − $1.594217 LayerZero − $0.62 Ethereum funding = **$2.0921**; even with zero funding cost, $2.71 < $5.

## 7. Timing, locks and maturity

- No lock, epoch, oracle or privileged gate. Exploit is permissionless and atomic per target; all state is already live at pin `51825229`.
- **Best execution window:** now (same block), but verdict is NO-GO; executing earlier than a competing copycat is the only timing factor.
- **Locks >24h:** none. `maturity_days: 0`, `maturity_date: ""`.
- **Dated calendar:** T0 = current block → deploy/buy/self-transfer/sell in one tx per pool → sweep native USDT0 → outbound LayerZero ~minutes → Ethereum USDT. No gate or maturity. If pools are drained by another actor, state changes; preflight balance check aborts.
- **Can the gate be manufactured?** No gate exists to manufacture.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: token variants differ (7787 variant lacks `eligibleSupply`; reward path differences); launchpad paused/not live for a token | M | M | Preflight code size/`launches(token).live`; target only live pools; fork simulation; skip reverting targets | Low; partial drains only |
| Market: WgUSDT depeg / USDT0 peg, thin pools; 1% Uniswap V3 fee and tick dust | M | M | WgUSDT/USDT0 stable at $1.00; dust left is <$0.01; price impact limited by pool size; quote all outputs | Low |
| Execution: gas spike, RPC failure, nonce/ordering, key handling | M | L | Dedicated RPC, fixed gas limit, single atomic contract tx for pool path; key only from env; dry-run preflight | Low |
| MEV/front-running: copycat sees self-transfer/buy and races pool drain or reward claim; no public private relay on Stable | M | M | Pool path atomic in one contract tx; reward path small value and check state; dedicated/enterprise blockspace where available; worst-case loss gas only | Medium |
| Bridge: LayerZero OFT DVN delay/failure, executor failure, USDT0 OApp pause, Ethereum congestion; fixed fee $1.5942 | M | M | Verify quoteSend before send; fallback Stable Hub/CEX; keep amount small; do not rely on profit | High relative to $4.38 gross; fee alone kills margin |
| Regulatory/legal: stablecoin/launchpad jurisdiction, sanctions, tax | L | M | Self-custody unprivileged EOA, no KYC/allowlist; record basis; avoid sanctioned addresses | Low |
| Counterparty/admin: launchpad/registry owner `0xa79f...` can pause/retire launches; token metadata admin only; launchpad `sell` uses owner-controlled router? | M | M | Check `live`, router and pool state at execution; atomic tx; owner can stop future launches only unless launchpad is upgradeable/paused (not found) | Medium |
| Token behavior: legacy tokens have reward accumulator/eligibility; contract holder ineligible so `eligibleSupply` untouched; EOA reward path requires exact deposit math and rounding | M | M | Use contract holder for pool path; use exact deposit formula for EOA reward path; fork test negative control with fixed token | Low |

- **Worst-case loss:** principal dust (~$0.0005) + Stable gas (~$0.08) + inbound bridge/funding toll (~$0.62) = **~$0.70** if aborted; if funds are bridged then exploit fails/copycat wins and value is repatriated, loss is round-trip fees (~$2.3); no collateral or lock.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/PumperDrainer.sol`, `broadcast/src/PumperTargets.sol`, `broadcast/script/PumperDrain.s.sol`, `broadcast/script/PumperRewardDrain.s.sol`, `broadcast/test/PumperSim.t.sol`, `broadcast/unsigned_tx.json`; vendored `broadcast/lib/` (not listed in verdict files).
- **Commands:** `PRIVATE_KEY=... RPC_URL=https://rpc.stable.xyz TARGET_LIMIT=2 ./run.sh` (pool dry-run); add `--reward` for reward path; broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL` (not recommended, NO-GO).
- **Preflight / expected output / abort conditions:** see `broadcast/README.md`. Dry-run logs 47 targets, live sums, drained pool before/after; aborts on wrong chain, code-bearing owner, missing env, broadcast missing confirm/private RPC, or no inflation. Expected dry-run pool logs `1023331365563160609 → 100000000004` (TATER) and second pool `397422307616461402 → 200000100000000003`; reward dry-run `pot_before 119000000000000002 → claimed 118219490218475520 → pot_after 780509781524587`.
- **Simulation/fork evidence:** `evidence/fork_test_pinned_51822901.log` (forge test all 3 pass, control unchanged); dry-run script logs captured in `evidence/UNVERIFIED.md`/README.
- **Private-mempool submission command:** `PRIVATE_RPC_URL=<dedicated-988-rpc> CONFIRM_BROADCAST=YES ./submit.sh --broadcast` (no public Flashbots relay on Stable; documented in README).
- **Rollback/exit plan:** pool time drainer sweeps native USDT0 to owner at end; if partial, `sweep(owner)` recovers contract balance; reward path EOA retains bought token if claim fails; outbound bridge via OApp `0xedaba...` or fallback Stable Hub/CEX.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The bug is live, permissionless and fork-confirmed, but maximum live custody is **$4.382870827282748332 WgUSDT (~$4.38)**, which is below the $5 GO ceiling even before costs. The mandatory outbound LayerZero quote is **1.594217324596406049 USDT0**, plus Stable gas ~$0.08 and Ethereum funding ~$0.62, leaving **~$2.09 max net**; shortfall to the $5 floor is ~$2.91. Minimum capital is ~$2.29 and within budget, but capital is not the issue.

**What would flip the verdict:** if legacy pool/reward balances increased above ~$7.5–$8 gross (so net after the fixed $1.59 outbound fee + ~$0.70 gas/funding exceeds $5), and a single atomic pool path can be run before copycats. A lower/zero outbound bridge cost, or a same-chain (Stable) payout option without ETH repatriation, would lower the threshold to ~$5.70 but still requires >$5 gross custody.

**Residual caveats for parent:** dossier's "net positive" statement is technically true on-chain but misleading; it omitted the mandatory 1.5942 USDT0 outbound LayerZero fee and funding gas. The dossier's 54-token/6-variant discovery and pinned balances are correct. No broadcast/sign/transfer was performed; tests ran on local fork only.

## 11. Evidence index

| File | Content |
|---|---|
| `evidence/live_state_51825229.json` | Fresh raw batch JSON-RPC reads at pin `51825229`: block header/hash/timestamp, all 54 token/pool WgUSDT balances, code sizes/hashes, provider code checks, Uniswap V3 pool `fee()=10000`, token0/token1, liquidity, decimals. |
| `evidence/dossier_reconciliation.json` | Dossier pin `51657011` vs fresh pin row-by-row comparison; all 54 rows unchanged; totals equal. |
| `evidence/layerzero_bridge_quote_51825312.json` | Raw `quoteSend` eth_call to Stable USDT0 OApp `0xedaba...` for EID 30101; nativeFee `1.594217324596406049 USDT0`, lzTokenFee 0. |
| `evidence/fork_test_pinned_51822901.log` | Forge fork test at block `51822901`: `test_poolDrain_contract` (gas 1,147,670 drain), `test_rewardDrain_eoa` (claimed 118,219,490,218,475,520), `test_control_newToken_noInflation` (unchanged). |
| `evidence/calculations.json` | Live totals, material targets, gas/bridge/funding model, max net $2.0921, min capital $2.2908, dossier reconciliation. |
| `evidence/UNVERIFIED.md` | Exact items not directly quoted: Ethereum funding gas estimate, full-sweep gas extrapolation, absence of public private relay, source recompilation. |
| `broadcast/` | Guarded dry-run-by-default Foundry package, target list, tests, unsigned deployment template, README. |

**UNVERIFIED blockers:** none material to the NO-GO. Ethereum inbound gas ($0.62) is an estimate; even at $0 the max net is $2.71 < $5. Full-sweep gas is extrapolated from fork measurements; a 2× error still leaves max net < $5. Outbound LayerZero fee is exact at pin block `51825312` for the stated `quoteSend` parameters.
