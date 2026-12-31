# EX-166 — PumpXY v1 bonding-curve wedge — Zircuit

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:03Z (Zircuit block 39102854, hash `0x1e5a9eafe7654ec64d653c769e4e1948cb024d7aa08261928014cb7d34941a06`)
**Dossier:** `extractables/conditional/EX-166-pumpxy-curve-wedge.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The PumpXY v1 bonding-curve non-inverse `power` wedge is real: at the fresh pin 39102854 the
formula returns `inv(99,526e18) = 33,933,290,744 wei`, exactly equal to the live ETH balance of
`0xdFe9Ce0Ce67ABE5e3bA158591345F49AbCCE53b2` (`0.000000033933 ETH`). A 0.1 ETH third-party buy
creates a wedge that a pre-existing 1-wei token holder can capture for **0.080376243581130657 ETH
gross / 0.080351338431130657 ETH ($123.50) after attacker gas** (0.080376 ETH before gas). But the
wedge is **zero now** on all three value-bearing v1 coins, zero logs/trades occurred on any v1 coin
between dossier pin 39064903 and fresh pin 39102854 (~21h, 37,951 blocks), and a self-funded
setup+buy+sell round-trip **loses 0.0059100591 ETH ($9.08)**. No permissionless trigger exists: the
trigger is a third-party victim buy that is not present. **Expected net now = $0.00.** Conditional
ceiling (modeled 9.278 ETH future victim, not live) = $12,848.60 after gas; modeled 0.1 ETH victim
= $123.50. Minimum capital (setup + arm + two exit txs) ≈ **$0.0398** (dust; cycle; arm-only
$0.0143), far under $500. Flashloan is **unnecessary** (principal is dust and a flashloan cannot
create the missing victim). Decisive blockers: victim-dependent trigger not manufacturable +
live wedge zero + no third-party buyer orderflow.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** PumpXY v1 launchpad bonding-curve memecoins on Zircuit mainnet (chain ID
  **48900**, native gas ETH). Fresh pin **39,102,854**, hash
  `0x1e5a9eafe7654ec64d653c769e4e1948cb024d7aa08261928014cb7d34941a06`, timestamp `1798141923`
  (2026-12-24T19:52:03Z), baseFee **50,000,000 wei (0.05 gwei)**, gasLimit 30,000,000.
  Dossier pin 39,064,903 had hash `0xa0265188a00893251c2707b434bf2038b6421d7cc7bf8cb8984bbee5a148691e`.
- **Deployed code at fresh pin** (`evidence/codehashes.json`, raw code reads):
  - v1 coin `0xdFe9...E53b2` runtime **8,381 bytes**, keccak
    `0xbd58341df9847272...`; v1 coin `0x802D...dd2F1` 8,381 bytes `0x82da7d51dbfed9e5...`;
    `0xa07a...C3A` 8,381 bytes `0xe04591b4eb4370b6...`.
  - v1 formula `0x9223016B9688681c383BF65784A4a9c95fF544Bb` **10,772 bytes**,
    `0x9f9a33c5933e8d11...`; v1 factory `0x2FB9FbFF266CED68FCfEEC850e3ce9c58BB68Ec3` 21,339 bytes;
    v1 listing `0xD2e47c02B8AaB3A80B056d548FD3914e7Da261C3` 2,283 bytes.
  - v2 factory `0x081B...a5A7` 15,281 bytes; v2 curve `0xd7e6...5E65` 1,126 bytes; v2 coin
    `0xAB0C...B934` 7,950 bytes. All unchanged vs dossier.
- **Bug path in deployed code:** v1 coin `sell(q)` computes
  `payout = address(this).balance - (20/55)*power(totalSupply - q, 1e18, 11, 5)` (minus 3% treasury
  fee to `0x7337f7DcB89F26ce0a169F1Fd84608E458309C4A`), while `buy()` mints
  `targetSupply = 1e18*power(55*balance,...,5,11)`. Because `power` is not an exact inverse for
  (5/11) vs (11/5) at these bases, after any buy `balance > inv(totalSupply)`. A holder of just
  1 raw token wei can sell 1 wei first and receive the whole wedge. `power` returns `(mantissa,
  shift)`; live raw call `power(supply,1e18,11,5)` at fresh pin returned `(210130188885619727414311469, 51)`;
  `(mantissa >> 51) = 93,316,549,547`; `*20/55 = 33,933,290,744` = live balance exactly.
- **Live state at fresh pin 39102854** (`evidence/zircuit_live_39102854.json`):
  - `0xdFe9...`: ETH balance **33,933,290,744 wei**, `totalSupply() = 99,526,000,000,000,000,000,000`,
    `cap() = 9,000,000,000,000,000,000`, `invReserve = 33,933,290,744`, **wedge = 0**,
    `calculateSaleReturn(1) = 0`.
  - `0x802D...`: balance **10,894,493,538,870,711 wei** (0.010894 ETH), supply
    `71,019,080,000,000,000,000,000`, `invReserve = 10,894,493,538,870,711`, **wedge = 0**.
  - `0xa07a...`: balance **2,379,040,221,845,685 wei** (0.002379 ETH), supply
    `29,262,690,000,000,000,000,000`, `invReserve = 2,379,040,221,845,685`, **wedge = 0**.
  - Other 6 v1 coins (`0x082e`, `0x6f05`, `0x1350`, `0x8a3b`, `0x4d39`, `0x962b`): balance 0 and
    supply 0. v2 coins hold 1,994,057,655,576,249 / 1,683,000,000,000,000 / 1,980,000,000,000,000 /
    990,000,000,000,000 / 0 / 132,914,829,463,477 wei; v2 curve is inverse-exact and not part of
    this finding.
  - **Activity since pin:** `eth_getLogs` over 39,064,903..39,102,854 for all 9 v1 coins returned
    **0 Transfer logs / 0 logs** (`evidence/zircuit_activity_since_pin.json`); sampled blocks
    39102850..39102854 each had 1 tx (chain ≈0.5 tx/s).
- **Fork verification at fresh pin** (`broadcast/test/PumpXYWedge.t.sol`,
  `evidence/fork_test_fresh_39102854.log`, 4/4 PASS):
  - `test_live_state_no_wedge_and_reconciles_pin`: asserts exact live balances/supply/invReserve,
    wedge 0, `calcSaleReturn(1)=0` on `0xdFe9`, and zero wedge on `0x802D`/`0xa07a`.
  - `test_self_funded_roundtrip_is_negative`: setup 1e12 wei + own 0.1 ETH buy + sell 1 wei + sell
    rest costs **0.100001 ETH** and loses **0.0059100591 ETH ($9.08)** (3% buy + 3% sell fees).
  - `test_wedge_victim_0_1ETH_at_fresh_pin`: setup 1e12 -> 352,347,000,000,000,000,000,000 raw
    tokens; modeled victim buys 0.1 ETH -> 82,856,866,000,000,000,000,000 raw tokens; attacker
    `sell(1)` gets `80,279,745,633,185,441 wei`, `sell(rest)` gets `97,497,947,945,216 wei`;
    gross receipts **80,377,243,581,130,657 wei**, net after 1e12 setup cost
    **80,376,243,581,130,657 wei** (0.080376243581130657 ETH). Victim's `calculateSaleReturn` for
    all tokens is `14,137,832,287,494,169 wei` before 3% fee; after fee victim receives
    `13,713,697,318,869,344 wei`, losing **0.08628630268113066 ETH ($132.60)** vs paid 0.1 ETH.
  - `test_victim_size_sweep`: exact attacker net for victim sizes 0.001, 0.01, 0.1, 0.5, 1, 2, 5,
    8, 9, 9.2, 9.25, 9.27, 9.278 ETH = 0.0006070, 0.0071485, 0.0803762, 0.4246315, 0.8648286,
    1.7564078, 4.4643297, 7.1935607, 8.1059895, 8.2886016, 8.3342608, 8.3525251, **8.3598310 ETH**;
    9.279 ETH reverted (cap/listing boundary; cap = 9 ETH).

### Difference table (dossier vs live)

| Item | Dossier (pin 39064903) | Live (pin 39102854) | Difference |
|---|---:|---:|---|
| `0xdFe9` balance / supply / cap | 33,933,290,744 / 99,526e18 / 9 ETH | identical | unchanged over 37,951 blocks (~21h) |
| `inv(totalSupply)` vs balance | equal (wedge 0) | equal (wedge 0) | confirmed; **no live wedge** |
| v1 Transfer logs since dossier pin | not reported | **0 logs** | no victim/trades at all |
| `0.1 ETH` victim attacker net | 80,376,243,581,130,657 wei | **identical** (fork) | dossier corrected; PoC log's "net profit" double-subtracts 1e12 |
| attacker gas for wedge path | "gas <0.0005 ETH" | arm call 144,747 gas + exit calls 143,828 + 146,528 = 435,103 call gas (498,103 incl 3×21k intrinsic) = 0.0000249 ETH ($0.0383) | much lower than bound; $0.038 total |
| Dossier classification | EXTRACTABLE (conditional HIGH) | victim-dependent with no victim, expected net now $0 | **NO-GO** for live execution |

No dossier numbers were materially wrong on the wedge math; the key correction is the
classification/economics: the dossier's own caveat says a third-party buy must occur and none is
pending. Its `0.1 ETH` example is a modeled victim, not live orderflow.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Zircuit:** Zircuit is an OP Stack rollup settling on Ethereum; gas token is ETH, so no
  gas-token swap is needed. Live canonical bridge state at Ethereum block **26702887**
  (2026-12-24T21:09?Z; `evidence/eth_live_bridge_state.json`):
  - `OptimismPortalProxy` `0x17bfAfA932d2e23Bd9B909Fd5B4D2e2a27043fb1`:
    `superchainConfig()` = `0x097f99768A0a4a0A81bAbbCB1ea18193bA9D53cC`;
    `disputeGameFactory()` = `0x6b9e81504e961a9CDf81A06e916720fb4c273e90`;
    `ethLockbox()` = `0xE8D6969FfC224cCb695b7108CCE3A0b2d1c9070E`;
    `proofMaturityDelaySeconds()` = **604,800 s (7 days)**;
    `disputeGameFinalityDelaySeconds()` = **302,400 s (3.5 days)**; `respectedGameType()` = 1;
    `paused()` = false.
  - `SuperchainConfig` live `0x097f...`: `paused()` = false, guardian `0x4a4962275DF8C60a80d3a25faEc5AA7De116A746`.
  - `ETHLockbox` `0xE8D6...` holds **746,304,301,730,983,027,205 wei = 746.3043 ETH** (Portal and
    L1StandardBridge ETH balances are 0 after the Dec-2026 upgrade). `L1StandardBridgeProxy`
    `0x386B76D9cA5F5Fb150B6BFB35CF5379B22B26dd8` points `otherBridge()` = L2 predeploy
    `0x4200000000000000000000000000000000000010`; L2 bridge predeploys have code at 39102854.
  - Deposit route: send ETH via `L1StandardBridge.bridgeETHTo`/`bridgeETH` or Portal deposit;
    bridge fee = 0 (only L1 gas). At Ethereum baseFee 0.342 gwei (block 26702590) and current low
    gas prices (0.12–0.74 gwei observed), L1 gas ≈ **$0.03–$0.08** for ~60–100k gas; deposits
    execute on Zircuit in seconds–minutes. Fallbacks: Relay (`relay.link`), Orbiter, Rhino (docs
    list ETH support) or CEX ZRC/ETH withdrawal; live quote APIs for third-party bridges were
    rate-limited/key-gated, so their exact fees are **UNVERIFIED**.
- **Zircuit → ETH (repatriation):** canonical withdrawal via L2StandardBridge then L1
  prove/finalize; live `proofMaturityDelaySeconds` = **604,800 s (7 days)** plus dispute-game
  finality delay 302,400 s (3.5 days) and L1 gas (≈$0.03–$0.10). Docs' old "5 hours" and legacy
  L2OutputOracle are outdated; live Portal uses dispute games. Fallbacks: Relay/Orbiter/Rhino
  (instant-ish, fee quote **UNVERIFIED**), CEX withdrawal (KYC/fee). Profit asset is native ETH on
  Zircuit, so no DEX/asset swap is needed before bridging; canonical round-trip fee is only L1 gas
  (~$0.06–$0.18) + 7-day exit delay.
- **Net repatriated value after all costs:** gross conditional 0.1 ETH victim profit 0.080376 ETH
  ($123.53) minus attacker gas $0.038 = **$123.50** single-chain; if bridging from ETH treasury,
  subtract ~$0.03–$0.08 L1 deposit gas and ~$0.03–$0.10 L1 withdrawal gas plus 7-day wait
  (≈$0.06–$0.18, immaterial vs $123.50, but the victim is absent so live net = $0). Current live
  zero-wedge self-funded loss is 0.005910 ETH ($9.08); ETH bridge minimum for canonical is gas-only,
  so no fixed bridge minimum blocks small capital, but the canonical exit has 7-day finality risk.
- **Gas-token acquisition:** ETH is the Zircuit gas token; no swap/CEX acquisition needed beyond
  bridging ETH. Third-party bridge or CEX fallback only if canonical portal is paused/upgraded.

## 3. Private mempool / front-running

- **Zircuit:** OP Stack rollup with centralized **Conduit** sequencer (2 s blocks, ~0.5 tx/s
  observed). There is **no Flashbots Protect, MEV Blocker, bloXroute, Merkle or Titan private relay
  for Zircuit** at pin; transactions submit only via `RPC_URL` (`https://mainnet.zircuit.com` or
  `https://rpc-zircuit-mainnet.t.conduit.xyz`). Ordering is sequencer-controlled; no standard
  private bundle route exists.
- **Copycat analysis:** A watcher who already holds 1 raw token wei can call `sell(1,0)` right
  after any victim buy and take the wedge before our exit; the earliest/dominant existing holder
  wins. Because there is no public pending-tx mempool, a normal user cannot reliably see a
  third-party buy in time to backrun it; the sequencer/insiders could. Atomicity cannot protect a
  multi-block trap: the victim buy is a separate tx. This is an additional reason the victim-
  dependent path is not live-executable.
- **Mitigation:** none for reliable backrun; do not broadcast setup expecting to sandwich on
  Zircuit. For direct arm/exit, submit via the sequencer RPC only after confirming a victim tx is
  already included in the same block (not observable at pin).

## 4. Flashloan feasibility

| Hypothesis | Test / numbers | Result |
|---|---|---|
| Atomic flashloan of required asset (ETH) | Required setup 1e12 wei = **0.000001 ETH ($0.00154)**; arm gas 165,747 gas × 0.05 gwei = 8.287e-6 ETH ($0.01274). Zircuit has Morpho Blue/ZeroLend/Avalon/Elara per DefiLlama, but canonical Morpho Blue `0xBBBB...FFCb` has **0 code** at pin (size 0), WETH predeploy `0x4200...0006` has code but Morpho holds 0 WETH. Any lender fee ≥0 only increases cost; no core lender address verified as needed. | **Unnecessary / not useful**: principal dust; a zero-fee flashloan of 1e12 wei does not create the missing third-party victim. |
| Acquisition-only flashloan (borrow setup ETH, repay from victim wedge) | Repayment source only exists if a third-party buyer pays the wedge; with victim, setup 1e12 is $0.00154, trivially self-funded. Without victim, exit returns 94.09% of 0.1 ETH deposited (loss 0.005910 ETH) so cannot repay a loan profitably. | Not needed even in conditional case; cannot manufacture trigger. |
| LP/receipt/PT token flashloan | PumpXY v1 coins have no DEX pair/LP token (token `transfer` blocks Uniswap V2 pool address); no receipt/PT token. | Not applicable (no such market exists). |
| Flashloan + collateralized loop | No lending market accepts PumpXY v1 memecoin as collateral (no oracle/market); no loop. | Not applicable; loopable=false. |
| Cross-chain / non-atomic substitute | ETH treasury → Zircuit canonical deposit (seconds–minutes, L1 gas ~$0.03–$0.08), withdrawal 7 days (`proofMaturityDelaySeconds=604800`); setup wait for victim buy is unbounded. | Non-atomic/victim-gated; no atomic flashloan can bridge the victim gate. |
| **Final determination** | **unnecessary** — capital is dust (arm capital $0.0143, cycle $0.0398; <$500), and self-funded round-trip is negative; flashloan cannot supply the external buyer. `flashloan_feasible=false`, `flashloan_fee_usd=0`. | |

## 5. Minimum capital and loopability

- **All-in minimum capital (on Zircuit, fresh pin):**
  - Setup principal: 1e12 wei = **0.000001 ETH ($0.00154)**.
  - Arm tx gas: 144,747 call gas + 21,000 intrinsic = 165,747 gas × 0.05 gwei =
    8.28735e-6 ETH = **$0.01274**.
  - Exit txs gas (only if a victim buy creates wedge): (143,828+21,000) + (146,528+21,000) =
    332,356 gas = 1.66178e-5 ETH = **$0.02554**.
  - Full cycle minimum capital: **$0.03981** (0.000025905 ETH); arm-only capital **$0.01427**.
    Fits the **$500** budget with ~12,500× headroom. Even with cross-chain L1 gas ~$0.03–$0.18,
    all-in < **$0.25**.
- **Loopability:** **No** (`loopable=false`, `loops=0`). The wedge is one-shot per third-party buy;
  after a victim buy and attacker exit, supply/balance reset to a new zero-wedge invariant state
  (subject to 3% fees on attacker's own trade). Re-arming another 1e12-wei trap is possible but
  each loop needs a new external victim; without a victim expected profit is $0 and self-funded
  loops lose 5.91% per cycle. Binding constraint: external buyer demand (none in 37,951 blocks),
  not capital or approval.

## 6. Maximum profit and siblings

- **Expected net now:** **$0.00** (no live wedge; zero buyer logs since dossier pin). Max
  extractable at current state = $0.
- **Conditional economics (if a third-party buy occurs after setup):**
  - Modeled 0.1 ETH victim (`test_wedge_victim_0_1ETH_at_fresh_pin`): attacker gross
    **0.080377243581130657 ETH**, net after setup **0.080376243581130657 ETH = $123.53** before
    attacker gas; after 498,103 gas cycle ($0.03828) = **0.080351338431130657 ETH = $123.50**.
    Victim loses 0.0862863 ETH ($132.60) after 3% exit fee.
  - Modeled max in sweep (`test_victim_size_sweep`): victim **9.278 ETH** yields attacker net
    **8.359830985926910954 ETH = $12,848.64** before gas / **$12,848.60** after attacker gas; 9.279 ETH
    reverts at the 9 ETH cap/listing boundary. This is a conditional ceiling, not realizable now.
- **Sibling table (all live at fresh pin 39102854 unless noted; Zircuit only):**

| Target | Chain / address | TVL / balance | Estimated extractable | Status / evidence |
|---|---|---:|---:|---|
| PumpXY v1 `0xdFe9` (target) | Zircuit `0xdFe9...E53b2` | 0.0000000339 ETH | $0 now; $123.50 if 0.1 ETH victim / $12,848.60 max conditional | live zero wedge; fork proof |
| PumpXY v1 `0x802D` | Zircuit `0x802D...dd2F1` | 0.010894 ETH ($16.74) | $0 now (no wedge); future-victim wedge same bug | live zero wedge; `invReserve=10,894,493,538,870,711 == balance` |
| PumpXY v1 `0xa07a` | Zircuit `0xa07a...C3A` | 0.002379 ETH ($3.66) | $0 now (no wedge) | live zero wedge |
| PumpXY v1 six empty coins | Zircuit `0x082e`, `0x6f05`, `0x1350`, `0x8a3b`, `0x4d39`, `0x962b` | 0 ETH | $0 | balance/supply 0 |
| PumpXY v2 family (6 coins) | Zircuit factory `0x081B...`, curve `0xd7e6...` (`0xAB0C...` etc.) | 0.006780 ETH ($10.42) across 5 funded v2 coins at fresh pin | $0 | exact inverse (dossier test: 1e15 in -> 0.9801e15 out), reentrancy guard; not vulnerable |
| Unused clone family / WETH9 clones | Zircuit `0xb1D6...`/`0xA088...`/`0xf2E0...`; `0x20CE...`/`0x2641...` | 0 ETH | $0 | 0 coins / zero balances |
| Cross-chain PumpXY | none found | — | — | DefiLlama/GitHub sweep shows Zircuit only (dossier; no duplicate in any EX report) |

- **What caps total:** demand for PumpXY v1 memecoins (zero logs since pin; ~0.5 tx/s chain), coin
  cap 9 ETH per curve, and 3% buy/sell fees. Without an external buyer, extractable value is $0.
- **Duplicate check:** `pocs/INDEX.csv` EX-166 only; no execution-campaign report or other dossier
  overlaps. `evidence/prior_overlap_check.txt`.

## 7. Timing, locks and maturity

- **Gate:** a third-party `buy()` transaction on the armed v1 coin must land after the attacker's
  1e12-wei setup position exists. No oracle/epoch/keeper/admin gate; no lock on the setup position
  (it can be held indefinitely until a buyer appears, but the minimum setup can be exited anytime
  at a ~5.91% round-trip loss).
- **Next gate date:** **unknown / no observable pending victim**. Zero Transfer logs on all 9 v1
  coins from block 39,064,903 to 39,102,854; no public pending-tx pool on Zircuit. Chain activity
  at fresh pin is ~1 tx per 2s block, so organic buyer flow is not present.
- **Maturity:** position itself has `maturity_days=0` (can exit immediately); the conditional
  profit only realizes at an external victim buy, not on a schedule. Canonical bridge withdrawal
  back to ETH has a 7-day (`604800 s`) proof maturity once withdrawal is initiated.
- **Dated calendar:** T0 now (block 39102854) → optional arm `buy(0)` with 1e12 wei (cost $0.0143)
  → monitor for third-party buy (no scheduled date; zero observed) → if victim buy lands in same
  block, `sell(1,0)` then `sell(rest,0)` → bridge ETH back via canonical portal (withdraw tx,
  wait 7 days, prove/finalize L1) or third-party fast bridge (quote unverified). Since the gate is
  unscheduled and not present, waiting is uneconomic/speculative; NO-GO.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: v1 coin/formula bug is real, no pause/upgrade on coins (immutable 8,381-byte code); v2 differs | L | L | Verified deployed bytecode/size at fresh pin; fork tests pass | Low; setup at risk only 0.000001 ETH |
| Market: no victim buy / zero demand; v1 coins illiquid and dead launchpad | H | H | Expected net now $0; do not arm unless a verified buyer tx exists | **Decisive blocker**; conditional max speculative |
| Execution: gas/RPC failure, setup tx succeeds but exit/revert; Zircuit chain best-effort availability and Conduit migration | M | L | Direct RPC, verify state before exit; small capital; aborts in script | Loss limited to ~$0.014–$0.04 |
| MEV/front-running: another holder/sequencer sees victim and sells 1 wei first; no private relay on Zircuit | H (if victim appears) | H | No reliable private bundle; use only if sequencer ordering controllable; not live | Victim wedge can be stolen by earlier holder |
| Bridge: canonical withdrawal 7-day proof maturity; Portal/Lockbox upgradeable by Conduit multisig with no delay; third-party quotes unverified | M | L (for dust) | Keep profit small; use canonical verified portal; 7d wait only after profit | 7-day lock on any profit; bridge upgrade risk |
| Regulatory/legal: memecoin launchpad, no KYC; Zircuit/Conduit operator could restrict RPC; no securities claim | L | L | Permissionless contracts; small amount; no sanction nexus identified | Low |
| Counterparty/admin: treasury fee EOA `0x7337f7...`, factory/listing owner `0x733743...`; coins have no admin mint/withdraw; chain sequencer can delay txs | M | L | No admin action needed for coin path; size dust; monitor sequencer liveness | Low for setup; chain liveness risk |
| Token behavior: coin `transfer` blocks Uniswap V2 pool, no DEX exit; only bonding-curve exit; 3% fee each way; reentrancy guard state | L | M | Exit via coin `sell` only; fork-tested; avoid self-funded round-trip (loses 5.91%) | No external DEX exit; exit depends on curve balance |

- **Worst-case loss:** with no victim, if you arm and later exit with no wedge, setup 0.000001 ETH +
  gas 0.000008287 ETH + exit gas 0.000016618 ETH = **~$0.0398** on Zircuit; including ETH bridge
  L1 gas ~$0.03–$0.18, total < **$0.25**. If self-funding a 0.1 ETH fake victim buy, loss is
  **0.005910 ETH ($9.08)**; no scenario risks the $500 budget.

## 9. Execution package

- `broadcast/README.md` — commands, addresses, expected output, abort conditions, private-mempool
  route (none on Zircuit), rollback/exit plan.
- `broadcast/script/PumpXYWedge.s.sol` — `simulate()` (default dry-run fork simulation, no key,
  models 0.1 ETH victim and exits); guarded `run()` requiring `CONFIRM_BROADCAST=YES`,
  `PRIVATE_KEY` env and `ACTION=arm|exit`.
- `broadcast/test/PumpXYWedge.t.sol` — 4 fork tests at fresh pin 39102854 (state/null wedge,
  self-funded negative control, 0.1 ETH victim exact fork, 9.278 ETH max sweep).
- `broadcast/run.sh`, `broadcast/submit.sh` — guarded wrappers; default refuses broadcast without
  explicit env confirmation. `broadcast/unsigned_tx.json` — arm/exit calldata templates.
  `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/` (not listed in verdict files).
- Commands (from `broadcast/`):

```bash
RPC_URL="https://mainnet.zircuit.com" ./run.sh --dry-run
RPC_URL="https://mainnet.zircuit.com" forge test -vv
# broadcast (NO-GO; audit only): CONFIRM_BROADCAST=YES ACTION=arm PRIVATE_KEY=... RPC_URL=... ./run.sh --broadcast
```

- Preflight/expected output: `simulate()` logs `coin_balance_wei 33933290744`,
  `setup_paid_wei 1000000000000`, `attacker_gross_receipts_wei 80377243581130657`,
  `attacker_net_profit_conditional_wei 80376243581130657`. Guard refusal evidence:
  `evidence/broadcast_guard_refusal.log`.
- Private-mempool submission: none available on Zircuit; direct sequencer RPC only.
- Rollback/exit plan: if `ACTION=arm` lands, exit via `ACTION=exit` (`sell(1,0)` then
  `sell(rest,0)`); no helper custody/allowance; a failed exit can be retried with `sell(balance,0)`
  but with no wedge it returns reserve minus 3% fee (loss ~5.91% of deposits).

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** The v1 wedge math is verified live and fork-proven, but the
  finding is **purely victim-dependent**: live wedge is exactly zero on all value-bearing v1 coins
  at fresh pin 39102854, zero v1 Transfer logs occurred over the 37,951 blocks since dossier pin,
  and no permissionless action can manufacture a third-party buyer. A self-funded round-trip loses
  0.005910 ETH ($9.08). **Expected net now = $0.00**, max extractable now = $0.00; conditional
  0.1 ETH-victim net $123.50 (not present), conditional 9.278 ETH ceiling $12,848.60 (not
  realizable). Minimum capital $0.0398 (dust), no lock, not loopable, flashloan unnecessary.
- **Decisive blockers:** (1) no victim/trigger at pin; (2) live wedge 0 and `calcSaleReturn(1)=0`;
  (3) no private mempool/backrun route on Zircuit; (4) conditional max requires a future buyer that
  is absent.
- **What would flip NO-GO → GO (`triggerable_conditional` if permissionless or `executable_within_budget`
  if an observable pending victim exists):** a verified pending/in-block third-party PumpXY v1
  `buy()` on a coin where you already hold a setup position (or a permissionless way to force a
  buy) that yields ≥$5 net after gas; live state and logs show none. Even then sandwiching on
  Zircuit is sequencer-order dependent.

## 11. Evidence index

- `evidence/zircuit_live_39102854.json` — raw RPC reads at fresh pin for all 15 coins (balances,
  supply, cap, code sizes, formula power results, sale/purchase quotes), block info.
- `evidence/zircuit_block_39102854.json`, `zircuit_block_39064903.json` — raw block headers.
- `evidence/zircuit_activity_since_pin.json` — `eth_getLogs` 0 logs on all 9 v1 coins over
  39,064,903..39,102,854 + sampled tx counts.
- `evidence/eth_bridge_state.json`, `evidence/eth_live_bridge_state.json` — Ethereum bridge reads
  (live Portal/SuperchainConfig/ETHLockbox/DisputeGameFactory; legacy L2OutputOracle).
- `evidence/codehashes.json` — live runtime sizes + keccak hashes.
- `evidence/defillama_prices.json` — ETH $1536.95, fetched 2026-12-24.
- `evidence/fork_test_fresh_39102854.log` — 4/4 passing fork tests at fresh pin.
- `evidence/broadcast_dryrun_simulate.log`, `evidence/broadcast_guard_refusal.log`.
- `evidence/calculations.json` — all-in economics arithmetic.
- `evidence/mempool_and_bridge_notes.md`, `evidence/prior_overlap_check.txt`.
- `verdict.json`, `REPORT.md`; authored broadcast files listed in `verdict.json.files`.
- **UNVERIFIED:** live quotes for third-party Zircuit bridges (Relay/Orbiter/Rhino rate-limited or
  key-gated); Zircuit sequencer private ordering guarantees (none documented); exact broader
  lender liquidity for flashloans not enumerated because principal is dust and flashloan is
  unnecessary.
