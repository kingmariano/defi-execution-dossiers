# EX-325 — Racoon.Bet — Osmosis

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:16:22Z (Osmosis block 79,510,403)
**Dossier:** `extractables/executable_now/EX-325-racoon.bet-predictable-rng.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Racoon.Bet's Osmosis contracts (router 809, reserve 802, snapshot 803, price querier 804,
coin-flip game 801) are still live, unhalted and unchanged (deployed wasm SHA-256 matches the
local dossier artifacts for codes 801/802/803/809). The Reserve holds the same balances as at
the dossier pin: 52,071,508.126532 GRAC (raw 52,071,508,126,532), 100.086916 OSMO, 20,000,000
raw udec and 5,000,000 raw loki. But the **realizable** value at pin is only **$2.185989**
(100.086916 OSMO × $0.02183161 = $2.185059 + $0.000504 udec + $0.000426 loki); GRAC has **zero
observable exit** (0 of 3,750 Osmosis pools; price-querier pool id 0; IBC origin Migaloo
endpoints 404/525/DNS-dead). That is $2.814011 below the $5 floor and cross-chain bridge fees
exceed the gross. Additionally the dossier's `poc_contract` always reverts: its same-block
reply queries `get_job`, which deployed wasm returns with `game_output=null`, so amount_won=0
and it returns `Err`. **Expected net now: $0. Max gross reserve ceiling: $2.185989 (<$5).**

## 1. Dossier re-derivation against live state

**Deployment (Osmosis `osmosis-1`, pin height 79,510,403, block hash
`ATE69ahMeXormRbo3zkiZtiHJPd3gpgfECq42wFdW/Y=`, time 2026-12-30T03:16:22.508120703Z):**

| Contract | Address | Code ID | Live config/balances |
|---|---|---|---|
| Router `rb-r` | `osmo1j5fk4rqda4476jsj0z3tcjrzjpcakk9j00jrtjqdv3cwwkclamaqeck7se` | 809 | halted=false; accepted uosmo + GRAC; reserve/snapshot/price addresses as below; balances 143,575,251.77398 GRAC + 7 uosmo |
| Reserve `rb-r` | `osmo1gj90qp4yk75n45e4g86fvy3yfs9lwew6dvgx2mmfhsrkj7uyxv4qsveen3` | 802 | halted=false; balances 52,071,508.126532 GRAC, 100.086916 OSMO, 20 raw-M udec, 5 raw-M loki |
| Snapshot `rb-ss` | `osmo1zcj8wvs4aw5r7khpnrjc7vw4wfysjrcatlgxy4fpl7cjdnsukzrswvxtqw` | 803 | router_addr set; snapshot_list = reserve, 3 prices (uosmo/ATOM/IBC), 3 balances; balance 7 uosmo |
| Price querier `rb-pq` | `osmo1ar4tuancmkserdmv6a2mptjtge4zmqgpgwy2m733pfkyqm7m3pys2dhmxr` | 804 | live `get_price(uosmo)=0.021831611377725556`; `get_pool_id(GRAC)=0` |
| Coin-flip game `rb-g` | `osmo1s6ktn5asdxevnysv9aax7m9hx5lkqj5qk8jgppgg65tyq78ppyfqqd0dn5` | 801 | halted=false; `game=coin_flip`; balance 7 uosmo |

Raw reads: `evidence/live_state_raw.json`; deployed wasm hash comparison:
`evidence/deployed_wasm_hash_check.json` (801 local SHA-256 `BAA25FCB...` = live data_hash;
802 `CD9C388B...`; 803 `CF1B0066...`; 809 `219DA1AB...`; code 804 live hash recorded, local
wasm absent). Contract_info creator/admin is `osmo1eqntnl6tzcj9h86psg4y4h6hh05g2h9nhgr9xr`.

**Bug path / mechanism re-derivation**

- `router.play { game, specific }` accepts arbitrary senders including contracts and forwards
  the stake to the game; the game calls `snapshot {}` then stores a `Job` keyed by
  `(player, block)` with `game_output=null`, `time = env.block.time`, `play_coin`, and
  `game_input` (see VM harness and live simulation `evidence/live_router_play_simulate.txt`).
- `get_job` / `reveal_job` at the job's own block do not compute/expose the output; at a
  later height they call `router.get_config` and `snapshot.get_snapshot { block }` and compute
  from public `time` + `snapshot.vec_uint` using SHA-256→ChaCha20 (`rng.rs`).
- Sensitivity proof (`evidence/dossier_sensitivity_output.txt`): flipping `job.time` or
  `vec_uint[0]/[1]/[2]/[4]` flips outcome tail↔head and amount_won 0↔3,800,000; changing
  `side` only changes matching; changing stake amount does not change outcome.
- `claim` pays Reserve `claimable` to the player; second claim pays 0 (dossier simulation).
- Live `router.play` simulation from `osmo1rycp8...` with 1 OSMO succeeds (gas ~1.69M,
  router→game→snapshot→reserve transfers). Live `snapshot {}` simulation directly from an EOA
  reverts `InvalidGame` (`evidence/snapshot_execute_gate_probe.json`), so snapshot creation is
  gated to registered games.

**Critical dossier/PoC error**

The dossier's `poc_contract` does **not** compute RNG before play. Its `instantiate` sends
`router.play` in a submessage and its `reply` queries `game.get_job` for `pending.block`
(the same block). Deployed wasm 801 returns the raw job with `game_output: null` at the same
height (`evidence/dossier_vm_harness_output.txt`, Test 1 first query), so `amount_won` is 0
and the reply returns `Err("LOSE_REVERT")`, reverting the entire transaction on every attempt.
No working selective-revert contract is supplied or tested. A real exploit would need a new
contract that pre-computes the exact SHA-256/ChaCha20 outcome from `env.block.time` and public
snapshot inputs before calling `play` (since `snapshot {}` is gated). Even if built, the
realizable ceiling is $2.185989 (<$5). Details: `evidence/poc_contract_flaw_analysis.md`.

**Dossier difference table**

| Dossier claim (pin 79349092) | Live observation (pin 79510403) | Difference |
|---|---|---|
| Block 79,349,092, time 2026-12-28T12:25:39Z | Block 79,510,403, time 2026-12-30T03:16:22Z | +161,311 blocks (~1.6 days) |
| Reserve GRAC 52,071,508.126532; OSMO 100.086916; IBC 20,000,000 & 5,000,000 raw | Identical exactly | No balance change |
| Code IDs 801/802/803/804/809 | Identical; deployed wasm hashes match local 801/802/803/809 | Code unchanged |
| "repeating drains Reserve (52M+ GRAC, 100 OSMO...)" implying large USD value | GRAC = $0 (0/3750 Osmosis pools; price pool id 0; Migaloo dead); total liquid realizable $2.185989 | Dossier never valued GRAC/liquidity; < $5 floor |
| "attacker contract computes ... and reverts losers" | Supplied `poc_contract` always reverts (same-block get_job null); no RNG-precompute contract exists | Dossier exploit PoC is nonfunctional |
| "Executable_now, confidence HIGH" | No valid PoC + economics < $5 + bridge fees exceed gross | Verdict flips to NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Osmosis:** Squid Router (Axelar) or IBC Eureka / axlUSDC route from Ethereum to
  Osmosis, then swap to OSMO (gas and stake). Fixed relayer fee + source gas is typically
  ~$0.50–$2 (live quote UNVERIFIED); fallback CEX withdrawal (KYC/minimums) costs more.
- **Osmosis → ETH:** swap OSMO → USDC via pool 1464 (small size ~$2 has negligible impact)
  then Squid Router/Axelar to Ethereum. Fixed bridge/relay fees exceed the entire $2.185989
  gross reserve, so **net repatriable value is < $0**. Fallback CEX deposit/withdraw also has
  fixed minimums/fees exceeding the gross.
- **Gas-token acquisition:** OSMO can be bought on Osmosis with bridged USDC/ETH; gas for a
  1.69M-gas play at ~0.0025–0.03 uosmo/gas is ~0.005–0.05 OSMO (~$0.0001–$0.0011), negligible
  relative to the bridge fee. GRAC cannot be sold or bridged economically (no Osmosis pool;
  Migaloo endpoints dead), so it contributes $0 to repatriation.

## 3. Private mempool / front-running

- **Osmosis (Cosmos SDK/CometBFT):** there is no private mempool/relay. Transactions enter
  the validator peer mempool and are ordered by validators. Mitigation: submit through your
  own/trusted RPC, use a single atomic tx, modest fees, and timing (selective revert must
  occur inside one tx; no secret key/entropy is at risk). A copycat observing a pending play
  cannot steal the same outcome because outcome depends on `env.block.time` and snapshot
  state at inclusion; inclusion in another block/order changes the inputs. For a direct
  play, mempool observation is normal; the theoretical exploit's revert branch never commits
  state, so nothing of value is exposed publicly.

## 4. Flashloan feasibility

Tested hypotheses with exact live numbers:

1. **Atomic flashloan of required asset (OSMO):** not needed/not available as an EVM
   flashloan; Osmosis is CosmWasm/Cosmos. Max play stake for uosmo is 1,668,115 uosmo =
   1.668115 OSMO = **$0.03642** at $0.0218316/OSMO (game `get_max_play_input`). A minimal
   stake (1 uosmo) + gas is dust; no flashloan venue is relevant. No fee incurred ($0).
2. **Acquisition-only flashloan:** unnecessary; stake is $0.0364 (or less) and 500× below the
   $500 budget. Even if a flashloan were constructed, it cannot cross the one-block reveal
   gate or create value above the $2.185989 reserve.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token is needed; the
   Reserve has no shares. There is no Cosmos flashloan provider for these contracts.
4. **Flashloan + collateralized loop:** no lending/loop venue; attacker only needs the OSMO
   stake. No flashloan dependency.
5. **Cross-chain / non-atomic variant:** one-block reveal/claim and CosmWasm tx boundaries
   mean any play+claim spans blocks; bridging ETH→Osmosis is non-atomic and fixed bridge
   fees exceed the $2.185989 gross.
6. **Final determination:** **flashloan unnecessary (capital is dust)**. `flashloan_feasible
   = false`, `flashloan_fee_usd = 0`, provider empty. Capital is not the blocker; the
   realizable reserve ceiling (<$5) and broken PoC are.

## 5. Minimum capital and loopability

- **Minimum capital:** on-chain direct-play capital can be as low as 1 uosmo stake (~$0.00002)
  plus fee (~0.005–0.05 OSMO, ~$0.0001–$0.0011); to use max stake 1.668115 OSMO costs
  **$0.03642** + gas (~$0.001) ≈ **$0.037–$0.04** on-chain, well under $500. All-in from ETH
  adds a fixed bridge cost ~$0.50–$2 (UNVERIFIED live quote); still <$500 but exceeds any
  possible gain. `min_capital_usd = 0.04` (on-chain; bridge adds >$1).
- **Loopability:** mechanically the selective-revert play is repeatable: each win yields
  `amount_won` from Reserve; losing attempts revert (gas only). But the **entire extractable
  pool is capped at $2.185989 of liquid assets** (OSMO + udec + loki; GRAC=$0). With max
  1.668115 OSMO stake, a win pays 1.9× = 3.1694185 OSMO gross (net +1.5013035 OSMO ≈
  $0.0328 per win relative to stake; but stake is returned+profit in payout). Draining 100.086916
  OSMO gross would take roughly 100.086916 / (1.9 × 1.668115) ≈ **31.6 wins** (31 full wins
  payout 98.25 OSMO, leaving ~1.83 OSMO); cumulative gross ≈ $2.185989, never reaches $5.
  There is no decay/reinvestment growth beyond the finite Reserve; stop condition is Reserve
  depletion. Even at infinite loops, cumulative realizable net < $5, and bridge costs make
  net negative. `loopable=true` mechanically, but `maturity_days=0`, no maturity schedule,
  and not `maturity_gated` because cumulative net never reaches $5.

## 6. Maximum profit and siblings

- **Optimized extraction:** hardware ceiling = all Reserve liquid value = **$2.185989**
  (100.086916 OSMO × $0.021831611 = $2.185059; 20,000,000 raw udec / 39,663,789,407.6 raw/U$
  = $0.000504; 5,000,000 raw loki × 0.0038995 uosmo/raw /1e6 × $0.0218316 = $0.000426).
  GRAC 52,071,508.126532 = $0 because there is no exit; router's 143,575,251.77398 GRAC = $0
  for the same reason. Net after on-chain gas ~$2.1849; net after ETH bridge funds < $0.
- **Sibling table**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Racoon.Bet Reserve | Osmosis | `osmo1gj90...veen3` | $2.185989 liquid (GRAC $0) | $2.185989 gross ceiling | live bug class, capped <$5 | `live_state_raw.json`, `reserve_valuation_calc.json` |
| Router | Osmosis | `osmo1j5fk...ek7se` | 143.6M GRAC ($0) + 7 uosmo | $0 | no sweep; GRAC no pool | `live_state_raw.json` |
| 10 sibling games (code 801/810/811) | Osmosis | coin_flip, dice, double_dice, hundred_sided_dice, plinko, rocket, rocket_airdrop, roulette, slot, wheel_of_fortune, treasure_hunt | share same Reserve only | $0 incremental | same Reserve liability, no new funds | `live_state_raw.json` + dossier address map |
| Legacy Juno / Chihuahua / Migaloo | Juno/Chihuahua/Migaloo | archived creator contracts (239/162) | dead/archived; Migaloo endpoints 404/525/DNS fail | $0 | no live value | dossier lineage + Migaloo probes |
| Dossier `poc_contract` | Osmosis | — | — | $0 | nonfunctional (same-block get_job null) | `poc_contract_flaw_analysis.md`, VM harness |

- **Duplicate/overlap check:** EX-325 is the only Racoon.Bet / predictable-RNG entry for
  Osmosis in all 416 `pocs/INDEX.csv` dossiers; no prior EX-01..EX-323 report targets Racoon.Bet.
  Bug-class overlaps (not duplicate targets): EX-160 CroVegas (Cronos roulette predictable RNG),
  EX-410 Revoluzion (BSC lottery predictable RNG), EX-153 p2pflip (BNB selective revert) —
  all distinct protocols/chains; no duplicate GO. Other Osmosis findings (EX-83 ION DAO,
  EX-118 CALC) are unrelated protocols/contracts.

## 7. Timing, locks and maturity

- **Gate:** no external oracle/epoch gate; a play commits in the current block and outcome is
  computed after one block. A correct exploit would be atomic per block (compute outcome inside
  the contract before calling play; revert losers) and then reveal/claim in a later block.
- **Locks:** none beyond one block (~5s) for reveal/claim; no >24h lock. Attacker funds not
  locked. Bridge funding is slow/fee-heavy but non-locking.
- **Maturity:** not `maturity_gated`: even a perfect infinite loop cannot exceed $2.185989
  realizable (<$5); exact cumulative ceiling reached only by draining Reserve, and ETH
  bridge fees turn net negative. No maturity date (`maturity_days=0`).
- **Calendar:** T0 = 2026-12-30T03:16Z live pin → compute RNG (would need new contract) →
  play win (same tx) → next block reveal/claim → drain ≤100.086916 OSMO → swap to USDC →
  bridge to ETH (fees > gross) → net < $0. No profitable schedule.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: game/reserve admin can halt/upgrade/change config; code 801/803 deterministic RNG | M | M | Verified halted=false/config/code hashes at pin; admin is centralized creator | M |
| Market: GRAC has zero Osmosis pool / no exit; OSMO price $0.02183 | H | H | Valued only realizable OSMO/udec/loki; GRAC marked $0; checked all 3,750 pools | H |
| Execution: PoC contract always reverts; new RNG precompute contract not built/tested | H | H | Exploit requires new contract; no working PoC; preflight dry-run aborts | H |
| MEV/front-running: Cosmos validator ordering; copycats | M | M | No private mempool; own/trusted RPC; atomic tx; public state no secret | M |
| Bridge: ETH→Osmosis/Squid fees and time exceed gross | H | H | No bridge path is profitable at $2.19; documented fallbacks | H |
| Regulatory/legal: gambling eligibility/jurisdiction; token rules | L | M | Legal review; no KYC on contract but jurisdiction matters | L |
| Counterparty: centralized admin `osmo1eqn...`; reserve solvency only its balance | M | M | On-chain balance read; admin can halt/withdraw; no off-chain counterparty needed to drain | M |
| Token behavior: GRAC illiquid/non-redeemable; udec/loki dust | H | M | Treated GRAC as $0; exact raw balances used | H |

- **Worst-case loss:** direct play at max stake loses 1.668115 OSMO (~$0.0364) + gas
  (~$0.001) if it loses; a bridge to fund Osmosis loses fixed fee ~$0.50–$2 plus possible
  slippage; contract upload/instantiate gas ~0.01–0.05 OSMO. Even a forced broadcast loses
  at most the dust stake + gas + bridge fees (<$3), and no principal is locked. The larger
  "worst case" is wasting engineering/contract audit effort for a $2.19 ceiling.

## 9. Execution package

- `broadcast/README.md` — commands, addresses, abort conditions, no-private-mempool note,
  cross-chain route, rollback plan.
- `broadcast/osmosis_guard.py` — stdlib preflight reads live block/configs/balances/pools,
  recomputes realizable USD (<$5 → NO-GO guard), simulates `router.play` read-only via
  `/cosmos/tx/v1beta1/simulate`, and has a guarded `--broadcast` path using `cosmpy` that
  reads `OSMOSIS_MNEMONIC` from env and requires `CONFIRM_BROADCAST=YES` and
  `ALLOW_NO_GO_OVERRIDE=YES`.
- `broadcast/run.sh` — dry-run simulation (no key, no signing).
- `broadcast/submit.sh` — guarded broadcast wrapper (aborts by default).
- `broadcast/tx_play_unsigned_example.json` — unsigned tx template with base64-encoded
  `specific` (the format required by router; verified via simulation).

Exact dry-run command:

```bash
cd execution-campaign/reports/EX-325-racoon.bet-predictable-rng/broadcast
export OSMOSIS_LCD_URL="https://osmosis-rest.publicnode.com"
./run.sh
```

Expected output (saved in `evidence/dry_run_guard.log`): `total_realizable_usd` ≈
$2.188624 at the later read (pinned calc $2.185989), `grac_realizable_usd` 0.0,
`price_querier_grac_pool_id` 0, `simulate_ok: true` with gas ~1.69M, and
`ECONOMIC_GUARD: realizable reserve $... < $5 ... NO-GO.` No transaction is signed or broadcast.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers:

1. **Economics decisively below $5:** live realizable Reserve = **$2.185989** at Osmosis pin
   79,510,403; shortfall to $5 = **$2.814011**. GRAC 52,071,508.126532 has no observable exit
   (0/3,750 Osmosis pools; price querier pool id 0; Migaloo endpoints dead) and is valued $0.
   Every loop is capped by this finite Reserve; cumulative net can never reach $5.
2. **PoC nonfunctional:** the supplied `poc_contract` queries `get_job` in the same-block
   reply and deployed wasm returns `game_output=null`, so it always reverts. `snapshot {}` is
   gated (`InvalidGame` from EOA). A new contract pre-computing SHA-256/ChaCha20 outcome from
   public time/snapshot values is required and not provided/tested; even if built, value
   < $5.
3. **Cross-chain cost:** ETH→Osmosis→ETH fixed bridge/relay fees (~$0.50–$2+) exceed the
   $2.19 gross, making net negative; canonical Cosmos/ETH route requires Squid/Axelar or CEX
   fallback.

What would flip the verdict: GRAC acquiring a real Osmosis DEX exit with sizable liquidity
(pushing realizable Reserve ≥ $5 after costs), or the Reserve/other Racoon addresses gaining
additional liquid assets, plus a working precompute contract (or a fix to the supplied one).
As the contracts currently stand, the finding is real in mechanism but economically NO-GO
and the supplied PoC is broken. Confidence HIGH for the NO-GO economics/state.

## 11. Evidence index

- `evidence/live_state_raw.json` — pin 79,510,403 raw block header/contract info/config/
  balances/queries for router, reserve, snapshot, game, price; code hashes.
- `evidence/pools_and_prices_raw.json` — pool 1464 spot, pools 644/645/741/777/2372,
  CoinGecko OSMO/ETH prices, IBC denom traces.
- `evidence/reserve_valuation_calc.json` — exact valuation arithmetic ($2.185989; GRAC $0;
  shortfall $2.814011).
- `evidence/deployed_wasm_hash_check.json` — local wasm SHA-256 == live data_hash for
  801/802/803/809; live 804 hash noted.
- `evidence/snapshot_execute_gate_probe.json` — live simulation `snapshot {}` from EOA reverts
  `InvalidGame`.
- `evidence/live_router_play_simulate.txt` — current live `router.play` simulation output.
- `evidence/dossier_vm_harness_output.txt`, `dossier_sensitivity_output.txt`,
  `dossier_router_play_sim_output.txt`, `dossier_snapshot_59356229_query.json`,
  `dossier_poc_contract_lib.rs` — dossier VM/sensitivity artifacts copied for audit.
- `evidence/poc_contract_flaw_analysis.md` — source/VM proof that `poc_contract` always
  reverts.
- `evidence/dry_run_guard.log` — guarded dry-run preflight/simulation output.
- **UNVERIFIED:** exact live Squid/Axelar bridge quote ETH→Osmosis and Osmosis→ETH (public
  docs suggest ≥$0.50–$2, and it is not needed for the verdict since gross < $5); code 804
  local wasm not present in dossier artifacts (live data_hash recorded 323C9DB5...); no
  working selective-revert contract was available to run end-to-end (theoretical precompute
  path unproven; verdict does not depend on it because realizable ceiling < $5).
