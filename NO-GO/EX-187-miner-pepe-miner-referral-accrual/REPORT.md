# EX-187 — Miner PEPE — BNB Smart Chain (chain 56)

**Verdict: NO-GO · Category: no_go**
**Expected net now: $0 (not atomic; requires 86400s accrual). 7-day dossier path net: ~$0.40; best 30-day scan net: ~$0.62 (< $5 threshold). Hard cap: pool balance 0.001902993553181139 BNB (~$0.87).**

This package is a guarded, dry-run-default execution/audit kit. It never stores keys or secrets.
Broadcast is double-gated and **NOT RECOMMENDED** (NO-GO).

## 0. What the path is

`PepeMiner` `0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F` (BSC) pays 100%/day perpetual accrual
(`ovenryMiners` not reduced by sells) and a 20% self-referral credit to a second controlled address.
Dossier path: deposit `floor(pool/2)=951,496,776,590,569 wei` via `buyPepes(R)`, R immediately calls
`sellPepes()`, A calls `sellPepes()` once per 86,400s day for 7 days. Fork at fresh pin `141282937`
reproduces the dossier exactly: gross +0.000929467160388638 BNB; after gas net ~$0.40.

**Why NO-GO:** even the best 30-day scan (50% pool deposit) yields 0.001520183104881411 BNB gross
(~$0.6957) minus ~$0.073 gas ≈ $0.62, still <$5. Theoretical max is the entire pool balance
0.001902993553 BNB ≈ $0.87 — cannot reach $5 at any deposit size. 7-day lock >24 h. Dossier is also
overstated relative to a truthful "net now": no atomic immediate profit exists (immediate referral-only
50% deposit loses -0.000794534868673107 BNB because A has zero elapsed accrual).

## 1. Addresses and live state (pinned block 141282937, ts 1798145142, hash 0xb3b239dd...ee8821)

| Role | Address | Live pin |
|---|---|---|
| Native BNB PepeMiner | `0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F` | balance `1,902,993,553,181,139 wei` = 0.001902993553 BNB (~$0.87); codehash `0x909962f8...6a98` |
| PepeMinerToken MPEPE staking | `0x26e6B07013748a1C9C12ff17A51A95e40456689C` | 2,089,166,923.46 MPEPE (~$0.02); same codehash as CAKE miner |
| PepeMinerToken CAKE miner | `0x18951EEe359A98fFC22b7F22641Db6E7f8571A5A` | 0.020122503289 CAKE (~$0.029) |
| InGamePepeReward proxy/impl | `0x0E7F2229F4741a2Df3EC47c341D3605e2a984F7d` / `0x9A159EC1783AbB05Bb55D4231e0951f1b8518Fb5` | holds 90,648,551,713.758 MPEPE (~$0.86); claimReward requires validator signature/owner EOA `0x700945...` |
| MPEPE/WBNB Pancake V2 pair | `0xd60f323965eD3D6b90e66eA676414A31D53A0b98` | 35,868,866,094.73 MPEPE / 0.000751159666 WBNB (~$0.69) |
| WBNB/USDT pair (price) | `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE` | 6,201,082.49 USDT / 13,549.280 WBNB → BNB $457.671559 |

Owner `0x700945DA7E3FBb37af4CAb42DCeEbbDfcA341Bf5`; no withdraw function; `seedMarket` already used.
Dossier BNB price $453.18 vs fresh $457.67; pool and token balances unchanged (exact wei) since dossier
pin 141129000. Re-reading the dossier pin via public archive failed (`missing trie node` / archive token
required); contradiction with dossier log: none — fresh pin equals dossier log values exactly.

## 2. Cross-chain funding & repatriation (ETH treasury)

- **ETH → BSC:** bridge WETH/USDT/USDC via third-party bridge (Stargate/LayerZero, Axelar, cBridge) or
  CEX withdraw BNB to BSC; fixed bridge/withdrawal fees (~$0.5-$2, quote UNVERIFIED due aggregator
  rate-limit) and ETH gas exceed the $0.40-$0.62 expected profit. Swap to BNB on PancakeSwap V2
  (`0x10ED43C718714eb63d5aA57B78B54704E256024E`) if bridged stablecoin; keep ~0.00005 BNB extra for gas.
- **BSC → ETH:** swap claimed BNB/BNB dust back to USDT/USDC on PancakeSwap and bridge via same route,
  or CEX deposit/withdraw. Round-trip fixed costs > profit; net repatriated value is negative vs
  treasury (hence NO-GO even ignoring the $5 threshold).
- **Gas token:** BNB is native and the profit asset itself; ~$0.02 gas for 9 txs at 50,000,000 wei.
- **Fallback:** CEX (Binance supports BEP-20 BNB) or keep BNB locally; local BSC funding avoids bridge
  but still yields <$1.

## 3. Private mempool / front-running (BSC)

BSC has a public mempool and no free Flashbots-style relay. Options: bloXroute BSC Protection RPC
(API key required), NodeReal/MegaNode private tx endpoints, or direct own-node submission. Since the
value is <$1 and atomic flashloan path is loss-making, copycat/sandwich risk is economically irrelevant
(no ordering profit). Mitigation if ever broadcasting: direct/private RPC, split txs, low value, abandon
if pool balance falls below deposit. `run.sh` uses your `RPC_URL` and does not submit to a public
explorer endpoint.

## 4. Flashloan feasibility

1. **Atomic flashloan of BNB:** DEX flash swap possible on Pancake V2 WBNB/USDT pair
   `0x16b9a828...` (reserve 13,549.28 WBNB ≈ $6.2M) with 0.25% fee; 0.0009515 BNB repay ≈ 0.0009539 BNB.
   But `ovenPepes` credits A accrual only via `min(86400, block.timestamp-lastOven)*miners`; in a single
   tx elapsed time = 0, and only R can sell 20% referral immediately. Fork immediate path returns
   `0.000156961 BNB` against `0.000951497 BNB` deposit → net **-0.000794535 BNB** (plus flash fee), so
   flashloan cannot be repaid. Atomic flashloan impossible economically.
2. **Acquisition-only flashloan:** not applicable; no token/position acquisition; value is a BNB deposit
   into the contract; multi-block accrual cannot be atomic.
3. **LP/receipt/PT token flashloan:** no receipt/LP token is minted by PepeMiner; token-miner balances
   are dust (~$0.02/$0.03); no lending market for them. Not applicable.
4. **Flashloan + collateralized loop:** no lender accepts the miner credit as collateral; BNB dust
   capital is <$1, well below $500 so no loop/leverage needed.
5. **Cross-chain / non-atomic:** only feasible funding is pre-funded BNB on BSC; 7-day accrual lock.
   No atomic substitute exists.
- **Final determination:** impossible as an atomic flashloan (multi-block 86,400s accrual); capital is
  dust (<$1, under budget) so flashloan unnecessary; no flashloan used (`flashloan_feasible=false`).

## 5. Minimum capital & loopability

- Principal `0.000951496776590569 BNB` = $0.4354; 7-day gas (9 tx, conservative 902,531 gas @ 0.05 gwei)
  = 0.00004512655 BNB = $0.0207 → **min capital ~$0.456** (≈$1+ if funding from ETH treasury including
  bridge/CEX fees). Fits $500 trivially but profit also <$1.
- Loopability: each deposit credits miner rate; repeat deposits add miners, but pool BNB balance is finite
  and shrinks as claims pay out. Loop gains diminish; stop when pool balance <= remaining claim / when
  marginal BNB out < gas. Maximum loops are bounded by pool drain; cumulative profit cannot exceed
  ~$0.87 (hard cap) regardless of loops. Not loopable to $5.

## 6. Maximum profit and siblings

- Dossier 7-day 50% deposit fork pin: gross `0.000929467160388638 BNB` ($0.4254), gas ~$0.0207,
  **net ~$0.4047**; pool residual `0.000886807347113987 BNB`.
- Our scan over 0.5%-500% pool deposit x 1-30 days: best 30-day at 50% deposit = gross
  `0.001520183104881411 BNB` ($0.6957), gas ~$0.073 → **net ~$0.62**; still <$5. Hard cap = pool
  `0.001902993553 BNB` = $0.8709.
- Token miners dust: MPEPE staking 2.089B MPEPE (~$0.02), CAKE miner 0.0201 CAKE (~$0.03), same
  template/quote bug; reward proxy 90.65B MPEPE (~$0.86) inaccessible (zero ClaimReward events,
  validator signature required, fork claim reverts).
- Sibling table: see `evidence/siblings.json` (MPEPE/CAKE token miners dust, reward proxy
  privileged, Mpepe/WBNB market ~$0.69, no other Chains/deployments).
- Duplicate/overlap: only EX-187 in `pocs/INDEX.csv`, extractables, prior reports; template overlaps
  other miner ponzi bug class but target is unique.

## 7. Timing, lock and maturity

- Gate: first accrual requires `block.timestamp - lastOven >= 86400` seconds per claim; no role/oracle/
  keeper. Permissionless but wall-clock locked 7 days for dossier path (30 days for best scan).
- Dated calendar from fresh pin 2026-12-24T20:45:42Z: T0 deposit+ref sell → T0+24h day1 sell …
  → T0+7d (2026-12-31T20:45:42Z) final 7d sell; 30-day best path matures 2027-01-23T20:45:42Z.
- Shorten/bypass: no early withdrawal, no secondary market for miner credit, no borrow; smaller slice
  reduces capital but not time lock; atomic paths lose money.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pool emptied/other miners sell first; payout capped by balance | M | H | deposit small/split/check balance; accept hard cap $0.87 | H |
| Market: BNB price moves vs tiny $0.40 profit | M | M | value is BNB native; small notional | M |
| Execution: gas spikes > profit; tx revert | L | M | gas ~$0.02 at 0.05 gwei; abort if gas high | L |
| MEV/front-run: copycat claims first | L | M | direct/private RPC; low value | L |
| Bridge/funding: fixed fees > profit | H | H | avoid bridging for <$1 profit; NO-GO | H |
| Counterparty/admin: owner already seeded; no withdraw; token owner can tax MPEPE | L | L | native BNB path avoids token admin | L |
| Regulatory/legal: ponzi scheme, possible sanctioned/illegal promo | M | H | do not execute/promote; NO-GO | H |
| Token behavior: MPEPE/CAKE token miners dust/quote bug | H | L | not used in primary path | L |

Worst-case loss: full deposit `0.0009515 BNB` (~$0.44) + gas (~$0.02) + bridge/CEX fees (~$1+) ≈
**~$1.50** if pool drained and bridged from ETH; local BSC worst loss ~$0.46.

## 9. Execution package

- `run.sh`, `submit.sh` — guarded launcher (default dry-run fork test; broadcast requires `PHASE`,
  `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`).
- `script/EX187Phases.s.sol` — Foundry `vm.startBroadcast` per-phase script (`PHASE=plan|buy|refSell|sell`
  reads `PRIVATE_KEY`/`REF_PRIVATE_KEY`/`RPC_URL` from env only).
- `test/EX187Fork.t.sol` — live fork reproduction at block 141282937 (pin state, 7d path, 30d scan,
  immediate-only loss, reward proxy revert).
- `unsigned_tx.json` — unsigned calldata/value templates.
- `src/` (empty placeholder), `foundry.toml`, `lib/forge-std/` (vendored).

Dry-run:
```bash
cd execution-campaign/reports/EX-187-miner-pepe-miner-referral-accrual/broadcast
export RPC_URL=https://bsc-dataseed.binance.org
./run.sh --dry-run
```
Expected output: 6 PASS tests; 7d gross 929467160388638 wei; immediate net -794534868673107 wei;
30d best 1520183104881411 wei; proxy claim reverts. Recorded in `evidence/live_state_fork_test.log`.

Broadcast (NOT RECOMMENDED, NO-GO), e.g. buy phase:
```bash
export RPC_URL=... PRIVATE_KEY=... REF_ADDRESS=0x... PHASE=buy
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX187 ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO
./run.sh --broadcast
```
Then `PHASE=refSell` with `REF_PRIVATE_KEY` in env, and `PHASE=sell` from A after 86400s intervals.
Preflight abort conditions: chain id !=56, codehash mismatch, pool balance ==0, missing ack/env.
Unwind/rollback: none — deposits cannot be withdrawn early; only sellPepes claims over time.
Explorer: https://bscscan.com/address/0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F

## 10. Verdict and reasoning

**NO-GO.** Decisive blocker: even the hard cap of the entire miner pool is ~$0.87 and realistic
dossier/optimized paths net ~$0.40 (7d) / ~$0.62 (30d), all <$5; 7-day lock >24h; no atomic/instant
profit (immediate referral-only path loses ~0.0007945 BNB); bridge/repatriation fixed costs exceed
output. What would flip verdict: a new large deposit into the miner pool (pool balance >> $5-equivalent
with the same 100%/day + self-referral bug) or a change allowing instant/atomic realization; re-evaluate
if pool balance grows above ~$20 (for $5 net after costs) — currently $0.87.

## 11. Evidence index

- `evidence/live_reads_pinned_141282937.json` — raw RPC reads, codehashes, balances at fresh pin.
- `evidence/dossier_pin_reads_141129000.json` — dossier-pin re-read attempt (archive errors noted) and
  comparison; UNVERIFIED archive re-read due public archive restrictions; fresh pin matches dossier log.
- `evidence/calculations.json` — exact BNB price, profit/gas arithmetic, min capital, caps.
- `evidence/live_state_fork_test.log` — full forge fork test output at fresh pin.
- `evidence/siblings.json`, `evidence/negative_controls.json`, `evidence/prices_snapshot.json`.
- `evidence/UNVERIFIED.md` — explicit blockers and labels.

Authored files are listed in `verdict.json.files` (vendored `broadcast/lib/forge-std/` is not listed).
