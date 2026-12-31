# EX-287 — Palm Economy — Cardano

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:10Z / Cardano tip block **14394512** (slot 207,033,256, hash `ae7184954aa54b06e35200f03d2068e6abc1244d0be30b783036016839b641cc`, epoch 676 Conway); dry-run recheck block 14394729
**Dossier:** `extractables/conditional/EX-287-palm-economy-decimal-collision.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The immutable PlutusV3 staking validator `b9a405b0…9187d` at
`addr1wxu6gpdsy6xv5c5r9s9t3ngyh0svvn8lqgfajwgxpry3slg86ahe3` has the decimal-concatenation
Merkle-leaf collision described in the dossier; the real on-chain exploit tx `90177baf…db4a`
(block 14384875) was accepted and drained 2,547,464,439.519408 PALM. At the fresh tip block
**14394512**, the staking UTxO still holds **147,023,327.969614 PALM** (5 ADA + singleton),
but datum field8 (guard credential) is **`Script(0000…0000)`** from the admin 2-of-5 multisig
tx `e1fdaa…14a5` (block 14386104). That emergency freeze makes all normal user guard actions
(stake/unstake/claim/exploit) fail the validator guard check and **cannot be manufactured
permissionlessly** (zero script hash has no preimage; existing guard UTxOs are at the real
guard credential and reject; admin C6 needs 2-of-5 signatures). Live DEX exit exists (Minswap
V2 PALM/ADA pool, ~160.31M PALM / ~21,770 ADA, live price $0.00001676/PALM); if the admin
unfroze, dumping the 147.02M staking PALM would gross ~10,398 ADA (~$1,266) and net
**~$1,264** after 1.5 ADA fee + ~$2 off-ramp, not the dossier's $17,815 mark. **Current
expected net now = $0; max if unfrozen = ~$1,264; min capital ≈ $10 all-in (under $500).**
**NO-GO (`no_go`)** because the path is admin-gated (privileged action we cannot perform)
and Aiken mutation control 06 confirms field8-zero user txs revert.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Palm Economy staking/reward/emissions on Cardano mainnet (PlutusV3
  Conway UTxO). DefiLlama counts the staking address only.
- **Pinned live state:** Koios `/tip` block **14394512** / slot 207,033,256 / timestamp
  1798599547 / hash `ae71849…b641cc`; dry-run recheck block 14394729. Dossier pin was block
  14386449/14386449 with latest state change block 14386104; the staking UTxO has not moved
  since block 14386104, ~8,408 blocks later.
- **Scripts and addresses (all script bytes verified live):**
  - Staking validator `b9a405b0268cca62832c0ab8cd04bbe0c64cff0213d9390608c9187d` (PlutusV3,
    script_info `bytes` 29,048 hex chars = 14,524 bytes; exact match to dossier `.cbor`).
    Address `addr1wxu6gpdsy6xv5c5r9s9t3ngyh0svvn8lqgfajwgxpry3slg86ahe3`.
  - Guard validator `219ad85cb7cb300f3d315e5b8469de05ae79e8135c318d1d0d0de690` (3,856 bytes,
    match); address `addr1wyse4kzukl9nqreax909hprfmcz6u70gzdwrrrgap5x7dyqsep6cs`, 282 UTxOs
    with 282 `palm_staking_proxy_guard_token` + **5,013,897.874395 PALM**.
  - Reward validator `d257f3eb0a3b2e9226e0eb0f4d57afb058da47741bfa340eab996b3f` (5,783 bytes,
    match); address `addr1w8f90ultpgajay3xur4s7n2h47c93kj8wsdl5dqw4wvkk0c2uqhqv`; live UTxO
    `92aebf…:0` holds 2 ADA + singleton + **296,499,619 PALM** (dossier had 222,045,657).
  - Emissions validator `5145396c6f376e8e25f409744beac0fd44740023cd8a658c522fbc7c` (8,109
    bytes); address `addr1w9g52wtvdumkar397syhgjl2cr75gaqqy0xc5evv2ghmclqftcazn`; live UTxO
    `92aebf…:1` holds 2.17655 ADA + singleton + **17,246,358,173 PALM** (dossier had
    17,320,812,135). The 74,453,962 PALM difference matches the reward increase exactly —
    normal reward-release movement after dossier pin, not an exploit.
  - Multisig `88633994f6f716f4a4a8e1f4ab91a6888b1b4c414ac4b6e9910efc67` (2,763 bytes, match);
    address `addr1wxyxxwv57mm3da9y4rslf2u356ygkx6vg99vfdhfjy80cecmjrp7k`; 6 UTxOs,
    149.863010 ADA, 2-of-5 owners.
  - Policies: staking singleton `3e8580…fed7e`, emissions singleton `9a6a8e…5e065`, PALM
    native policy `b7c5cd…8eaf4d` (total supply 50,000,000,000 PALM; live asset info).
- **Bug path verified from deployed script + historical accepted tx:**
  Staking datum field5 is the Merkle state root. User state leaf serialization concatenates
  decimal digits of `(stake_amount, reward_debt)` without delimiter. Real user state
  `(254746443, 95194083)` → `"25474644395194083"`; forged `(2547464439519408, 3)` →
  identical string, so the same Merkle proof/root (`04cb8a44…5013`) was accepted in tx
  `90177baf…db4a`, which paid 2,547,464,439.519408 PALM to the attacker and left negative
  datum f0. The dossier's Aiken UPLC simulation logs (all 8 read) show: real exploit accepted
  (01), 1e6× split accepted (02), 10× split accepted (03), original accepted (04),
  non-collision rejected (05), **field8-zero mutation rejected (06)**, admin C6 baseline
  accepted (07), bogus required signers rejected (08).
- **Live state check (fresh)**: staking UTxO `e1fdaa…:0` (from block 14386104) = 5,000,000
  lovelace + staking singleton + 147,023,327,969,614 PALM units (= 147,023,327.969614 PALM);
  datum hash `0b7c16…528`, root `cd96fce4…4ea1`, f0 `46792992084879`, field8
  `Constr 1 [bytes 28 zero]` = **freeze active**. Guard/reward/emissions/multisig addresses
  all live; reward/emissions released normally; no change to staking freeze.
- **Dossier reconciliation:**

| Item | Dossier | Live (block 14394512 / dry-run 14394729) | Difference |
|---|---|---|---|
| Tip block | 14386449 | 14394512 | +8,063 blocks; staking UTxO unchanged |
| Staking UTxO | `e1fdaa…:0`, 147,023,327.969614 PALM | same UTxO/tx/hash, same PALM | unchanged; frozen |
| field8 guard | `Script(0x00…00)` after e1fdaa | 28 zero bytes confirmed by CBOR decode | unchanged freeze |
| Reward vault | 222,045,657 PALM (f8835d…:0) | 296,499,619 PALM (92aebf…:0) | +74,453,962 PALM normal release |
| Emissions vault | 17,320,812,135 PALM | 17,246,358,173 PALM | -74,453,962 PALM normal release |
| Guard vault | 282 UTxOs, 5,013,897.874395 PALM | same 282 UTxOs, same PALM | unchanged |
| Multisig | 6 UTxOs 149.863010 ADA | same 6 UTxOs 149.863010 ADA | unchanged |
| Economics | historical withdrawal $17,815 at $6.993e-6/PALM | live DEX $0.00001676; full pool dump ~10,398 ADA gross / ~$1,266; net ~$1,264 | dossier mark was not live exit depth; realizable max differs |
| Current unlock | admin unfreeze required | admin freeze still active; explorer/portal maintenance noted by dossier | dossier correct on freeze; confirmed live |
| Script hashes | b9a405/d257f3eb/88633994/219ad85 | exact byte match live script_info | unchanged |

- Dossier claims found **wrong/outdated**: (1) reward/emissions balances changed by the
  normal 74.45M PALM release after pin (not material to exploit); (2) the $17,815 economic
  headline uses a TVL-implied mark and historical 2.547B withdrawal, not live DEX depth — at
  live Minswap reserves the entire 147.02M PALM pool exits for ~10,398 ADA (~$1,266);
  (3) dossier says "latest pinned after admin pause" staking pool 147,023,327.969614 PALM —
  accurate; freeze confirmed. No wrong addresses/hashes.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cardano (gas/ADA + capital):** Primary practical route is CEX: sell ETH → withdraw
  ADA to a Cardano wallet (Kraken/Coinbase/Binance; KYC; ~5–30 min; withdrawal fee/minimum
  **UNVERIFIED** at quote time). Fallback: a Cardano bridge or NEAR Intents/other bridge
  route (contract/fee/quote **UNVERIFIED**; no bridge transaction attempted). Gas token is
  native ADA; ~11.5 ADA (~$1.40 at $0.121776) covers guard UTxO (~6 ADA), attacker UTxO
  (~2 ADA), stake deposit (~2 ADA) and tx fee (~1.5 ADA), with 5 ADA collateral returned.
- **Cardano → ETH (repatriate profit):** sell PALM → ADA on Minswap V2 pool (single live
  pool, pair `f5808c…16b6`; swap fee ~0.3%, live quote below), then CEX ADA→ETH withdrawal
  (fixed fee ~$0.3–2, time minutes–hours, KYC; exact fee **UNVERIFIED**) or bridge
  ADA→Ethereum asset (bridge contract/fee **UNVERIFIED**). Fallback: swap PALM→ADA then
  ADA→USDC via CEX/bridge and off-ramp; no other PALM DEX depth observed (BSC PALM
  `0x502a…` is a separate market/asset, not this Cardano policy; not relied on).
- **Live exit quote (on-chain + Dexscreener):** Minswap V2 pool address
  `addr1z84q0…e2a` holds **160,311,301.640656 PALM** (Koios `/asset_addresses`, all 3,110
  holders scanned); Dexscreener pair `f5808c2c…16b6` at 2026-12-30 shows **21,770 ADA** quote,
  priceNative 0.0001368 ADA/PALM, priceUsd $0.00001676, liquidity $5,352.14, 24h volume
  ~$3,106. Using constant-product with 0.3% fee on 147,023,327.969614 PALM:
  `21770 * (147023327.969614*0.997) / (160311301.640656 + 147023327.969614*0.997) =
  10,398.05 ADA` gross ($1,266.24 at ADA $0.121776), 47.92% price impact, average
  0.00007072 ADA/PALM. Net after 1.5 ADA tx fee and ~$2 bridge/off-ramp = ~**$1,264.05**.
- **Current net repatriated value: $0** because the exploit is frozen; if unfrozen, max
  ~$1,264 net.

## 3. Private mempool / front-running

- Cardano has **no EVM-style public mempool/MEV relay (no Flashbots/MEV Blocker)**;
  transactions are propagated through the Cardano P2P/ledger mempool to stake pools/relays
  and are public before inclusion. There is no private submission endpoint in this package.
- **Copycat/front-run analysis:** the exploit tx spends the attacker's own guard UTxO and
  own Merkle leaf state and is signed by the attacker's key, so another account cannot steal
  or replay the tx outputs without the same inputs/signature. However once submitted, the
  method is visible and the admin/owners can re-freeze, and competing attackers can exploit
  their own leaves against the same pool during an unfreeze window. Mitigation: own relay/
  block-producer connection, prebuild and simulate tx, minimal latency from unfreeze to
  submission, single atomic tx, no split broadcasts. Because the gate is administered
  off-chain, an attacker cannot be first unless the admin unfreezes; racing is speculative.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Not applicable/unnecessary. Cardano's extended
   UTxO/Plutus model has no EVM-style atomic flashloan of arbitrary ADA/PALM in one tx
   (transactions cannot borrow and repay across a callback within the same ledger step
   without a lender protocol; no Aave/Balancer/Euler on Cardano). Moreover the exploit
   needs only the attacker's own guard UTxO + fee/collateral: ~11.5 ADA (~$1.40) on-chain,
   plus ~$2–8 CEX/bridge funding = ~$10 all-in, well under the $500 budget. No flashloan
   math needed; `flashloan_fee_usd=0`.
2. **Acquisition-only flashloan:** N/A — no token/position acquisition beyond tiny ADA/PALM
   stake setup; $1–10 capital.
3. **LP/receipt/PT token flashloan:** N/A — no relevant LP/receipt/PT token is borrowed;
   the Minswap LP token is not needed to exploit the staking validator.
4. **Flashloan + collateralized loop:** N/A — no leverage/collateral loop; Cardano lending
   (Liqwid/Aada) is non-atomic and unnecessary at $10 capital.
5. **Cross-chain / non-atomic substitute:** The freeze requires an admin 2-of-5 multisig
   action; no amount of borrowed capital can manufacture it. If unfrozen, funding is a CEX
   ADA top-up (non-atomic, minutes); the exploit itself is single-tx atomic on Cardano.
6. **Final determination:** `flashloan_feasible=false`, provider "none — Cardano has no
   atomic flashloan market and capital is dust (~$10 all-in, under $500); unnecessary";
   fee $0.

## 5. Minimum capital and loopability

- **All-in minimum:** on-chain ~11.5 ADA (guard UTxO ~6 ADA + attacker UTxO ~2 ADA + stake
  deposit ~2 ADA + fee ~1.5 ADA; 5 ADA collateral returned) = **$1.40** at ADA $0.121776,
  plus ~$2–8 CEX/bridge/funding buffer = **$10.00** conservative all-in. Well under **$500**.
  No flashloan fee, no lock beyond normal tx finality (~20 s/block, finality minutes).
- **Loopability:** `loopable=false`, `loops=0`. After an admin unfreeze, the exploit is a
  one-shot drain of the frozen staking pool (up to 147,023,327.969614 PALM) into the Minswap
  pool; there is no repeatable epoch/weekly stream. Further PALM could be extracted only if
  the pool were replenished (unlikely while frozen) or rewards released (privileged). The
  binding constraint is the **admin 2-of-5 freeze gate**, then the finite staking balance and
  DEX depth (~21,770 ADA quote). No compounding loop; cumulative profit is one-time ~$1,264
  if unfrozen, $0 now.
- **Worst-case loss:** ~$2–10 CEX/funding fees + ~$1.40 on-chain fee/UTxO dust if the gate
  stays frozen or returns; no principal flashloan/lock. Executing while frozen just burns a
  1.5 ADA fee? Actually the 06 simulation rejects tx; submitting a failing Plutus tx would
  still cost fee ~1.5 ADA (~$0.18), so current worst-case is ~$0.18 if attempted; do not.

## 6. Maximum profit and siblings

- **Optimized size / max extractable:** current state frozen -> **$0**. If admin restores
  guard credential (or redeploys unfrozen validator), withdraw nearly all 147,023,327.969614
  PALM and sell into the single Minswap V2 PALM/ADA pool: gross 10,398.05 ADA (~$1,266.24),
  net **~$1,264.05** after 1.5 ADA fee and ~$2 off-ramp. Selling less does not increase total
  proceeds (monotonic in amount), but smaller sizes have less price impact: e.g. 1M PALM ->
  134.55 ADA ($16.39), 5M -> 656.54 ADA ($79.95), 10M -> 1,274.64 ADA ($155.22), 25M ->
  2,929.32 ADA ($356.72), 50M -> 5,163.82 ADA ($628.83), 100M -> 8,347.59 ADA ($1,016.54);
  see `evidence/calculations.json`. Pool depth caps total at ~10,398 ADA regardless of the
  147M PALM withdrawn.
- **Dossier $17,815 figure:** historical withdrawal 2,547,464,439.519408 PALM × implied
  $6.993e-6 = $17,815.41. That is not realizable: the current Minswap pool only holds
  ~21,770 ADA and PALM live price is $0.00001676; selling 2.5B PALM would exceed the pool
  and return at most ~21,770 ADA (~$2,651) before fees, and the current frozen pool is only
  147M PALM yielding ~10,398 ADA. Correct live max ~$1,264.
- **Sibling table:**

| Target | Chain | Address / script hash | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| Staking validator b9a405 (primary) | Cardano | `addr1wxu6…ahe3` / `b9a405…9187d` | 5 ADA + 147,023,327.969614 PALM | $0 now; ~$1,264 max if unfrozen | immutable vulnerable PlutusV3; field8 zero freeze verified; NO-GO; `evidence/live_state_fresh.json` |
| Reward release validator d257f3eb | Cardano | `addr1w8f9…hqv` / `d257f3eb…b3f` | 2 ADA + 296,499,619 PALM | $0 | live vault; no unprivileged payout path found; requires paired reward+emissions exact outputs + admin C4 2-of-5; excluded |
| Emissions vault 5145396c | Cardano | `addr1w9g5…azn` / `5145396c…c7c` | 2.17655 ADA + 17,246,358,173 PALM | $0 | no unprivileged direct withdrawal found; excluded |
| Guard validator 219ad85 + multisig 88633994 | Cardano | `addr1wyse…6cs` / `addr1wxyx…7k` | 282 guard tokens + 5,013,897.874395 PALM; 149.863010 ADA | $0 | guard authority disabled by field8 zero; multisig 2-of-5; no unprivileged path |
| NPALM legacy token | Cardano | policy `b5a51cf4…ae6c22` | 0 protocol custody | $0 | unrelated legacy token, not referenced by validators |
| Other chains / same validator | — | none | — | $0 | Cardano-only protocol; BSC PALM `0x502a…` is separate market/asset, not this Plutus code; no sibling deployment |

- **Overlap/durability checks:** `pocs/INDEX.csv` matches only EX-287 for Palm Economy; no
  EX-01…EX-223 report mentions Palm Economy/PALM; no duplicate dossier or duplicate GO. No
  sibling worthy of a separate EX at current freeze.

## 7. Timing, locks and maturity

- **Gate:** admin 2-of-5 multisig action `C6` to change staking datum field8 back from
  `Script(00…00)` to `Script(219ad85c…d0de690)`, or redeploy an unfrozen validator. The
  freeze became active at block 14386104 (tx `e1fdaa…14a5`) and is still active at block
  14394512/14394729; no scheduled epoch/timestamp for unfreeze. The gate **cannot be
  manufactured permissionlessly**: zero script hash has no preimage/script, existing 282
  guard UTxOs are at the real guard hash and fail field8 match (simulation 06), guard tokens
  are policy 219ad85…, and multisig C6 requires 2 of 5 owners (simulation 08 rejects bogus
  signers). Portal `portal.palmeconomy.io` was reported under maintenance by dossier
  (not re-fetched here; on-chain freeze is decisive).
- **Locks >24 h / maturity:** not a time lock; it is an indefinite privileged gate.
  `maturity_days=0`, `maturity_date=""` (unknown admin action; cannot estimate calendar).
- **Dated calendar (if admin unfreezes):** T0 = admin tx restoring field8 / redeploy
  (unknown date; monitor staking datum field8 at every block) → within 20 s block time build/
  submit exploit tx using attacker guard UTxO + decimal-collision leaf and proof (Aiken
  simulation first; ~minutes) → finality ~2–5 min → swap PALM→ADA on Minswap V2 (single tx,
  ~20 s) → CEX ADA→ETH withdrawal / bridge (minutes–hours; KYC) → ETH treasury. Total ~1–2 h
  after gate. No way to shorten the admin gate; watching mempool/chain for the admin tx could
  give a head start once unfreeze occurs, but the admin controls timing.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Gate/admin: field8 zero freeze remains; admin never unfreezes; portal maintenance | H | H | Verified live freeze; cannot manufacture; package refuses broadcast; monitor field8 each block; do not fund | Indefinite freeze; no permissionless bypass found; admin could also withdraw/abandon |
| Smart contract: Plutus validator has other hidden bug/guard bypass | L | H | Script bytes match dossier; field8-zero mutation rejected in Aiken simulation 06; guard/multisig logic tested 07/08 | Exhaustive source audit of 3 other validators not performed (UNVERIFIED) but no evidence of path |
| Smart contract: stale datum/root after freeze; Merkle proof mismatch on new state | M | M | Live field8/root/f0 read; exploit must reconstruct current Merkle map leaf; historical tx/collision simulations accepted | If a new stake/unstake occurs, root/proof must be rebuilt; frozen state stable |
| Market/exit: PALM price/exit depth; 0.3% swap fee; 48% price impact; pool balance drift | M | M | Live on-chain pool PALM + Dexscreener quote; max ~10,398 ADA gross / ~$1,264 net; sell small sizes if risk-averse; single pool concentration | Pool could be drained/price move; slippage worse than quoted; no second deep venue |
| Execution: tx build/fee/collateral/UTxO selection; cardano-cli/key handling | M | M | python wrapper validates gate; requires env-only key; `cardano-cli` sign+submit wrapper; dry-run/unsigned intent; temp key 0600 deleted; CONFIRM_BROADCAST gate | Tx construction requires external proof/tx-body generation after unfreeze (not runnable now); failure loses ~1.5 ADA fee |
| MEV/copycat: public Cardano mempool; admin re-freezes after seeing exploit | M | M | Attacker-signed inputs not stealable; single atomic tx; own relay; minimal latency | Admin/competitor race; no private inclusion guarantee |
| Bridge/exit: ETH↔Cardano route, CEX KYC/fee, bridge risk | M | L | CEX ADA/ETH fallback; small fixed costs relative to $1,264 max if unfrozen; no bridge used now | KYC/regional block, bridge custody risk, withdrawal delay |
| Regulatory/legal: unauthorized validator exploit, KYC/sanctions, stolen PALM provenance | M | M | Read-only analysis, no broadcast/sign; user decides jurisdiction; expected net now $0; do not execute against frozen protocol | Legal/regulatory risk if executed; CEX may freeze proceeds |
| Counterparty/admin: multisig owners, reward/emissions admin, protocol abandon | M | M | Multisig 2-of-5 verified; freeze confirmed; no admin keys used | Admin controls gate and could change code/keys; no guarantee of unfreeze |
| Worst-case loss including gas/bridge | M | M | ~$10 all-in funding/fee max; ~$0.18 fee if a tx attempted while frozen; no principal/flashloan/lock | Do not execute; bounded loss |

- **Worst-case loss:** ~$2–10 CEX/bridge/funding fees plus ~$0.18–$1.40 ADA tx fee if an
  attempt is made; no collateral beyond 5 ADA returned; no flashloan. Current expected net $0.
- **Confidence:** HIGH for the dossier's decimal-collision path being blocked by the verified
  live admin freeze and inability to manufacture the gate. Residual UNVERIFIED: exhaustive
  audit of reward/emissions validators for an unrelated bug (no path found in dossier
  mutations; not claimed); exact CEX/bridge fees.

## 9. Execution package

- `broadcast/palm_guard.py` — self-contained Python (stdlib only): Koios read-only preflight,
  CBOR datum decoder, extracts staking UTxO/PALM/f0/root/field8, prints vault balances and
  `FROZEN`/`UNFROZEN_GUARD_MATCH`; `--write-intent` emits `unsigned_tx_intent.json`;
  `--broadcast` requires `CONFIRM_BROADCAST=YES_EX287`, unfrozen guard credential,
  `CARDANO_TX_BODY_FILE`, key env (`CARDANO_SIGNING_KEY` or `CARDANO_SIGNING_KEY_FILE`), and
  `cardano-cli` sign/submit wrapper. Key never printed; temp key 0600 deleted.
- `broadcast/run.sh` — default dry-run preflight.
- `broadcast/submit.sh` — guarded wrapper; refuses while frozen.
- `broadcast/README.md` — addresses, exact commands, abort conditions, exploit sequence,
  private-mempool note, exit route.
- `broadcast/unsigned_tx_intent.json` — generated unsigned intent (`exploit_enabled=false`).
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-287-palm-economy-decimal-collision/broadcast
  ./run.sh                                  # read-only preflight, writes unsigned intent
  python3 palm_guard.py --dry-run
  python3 palm_guard.py --write-intent
  # broadcast only after admin unfreeze and after building a tx body:
  CONFIRM_BROADCAST=YES_EX287 CARDANO_TX_BODY_FILE=/path/body.cbor \
    CARDANO_SIGNING_KEY_FILE=/path/payment.skey ./submit.sh
  ```
- **Preflight abort conditions:** field8 must equal `219ad85c…d0de690` (it does not; zero
  hash -> FROZEN); broadcast exits 2 if confirmation/key/txbody missing or gate frozen.
- **Expected output:** `evidence/dry_run_preflight.json` at block 14394729 shows tip, staking
  UTxO 147,023,327.969614 PALM, field8 28 zero bytes, status FROZEN, vault balances; broadcast
  gate refusal logs in `evidence/broadcast_gate_without_confirm.log` and
  `evidence/broadcast_refused_frozen.log` (exit 2).
- **Simulation/fork evidence:** dossier Aiken UPLC simulation logs 01–08 under
  `research/config` evidence path (all read, including 06 field8-zero REJECT and 08 bogus
  signers REJECT); live script byte matches; historical exploit tx CBOR saved in
  `evidence/historical_tx_cbor.json`.
- **Rollback/exit plan:** if unfrozen and exploit tx fails, resubmit/replace only with fresh
  UTxO; if PALM received, swap to ADA on Minswap in one tx (limit slippage), then off-ramp
  CEX/bridge to ETH. Do not hold PALM. While frozen, do not submit: a failing Plutus tx
  burns fee with zero payout.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The decimal-concatenation collision is a real, proved bug in the
immutable PlutusV3 staking validator (historical exploit tx `90177baf…` and Aiken simulations
01–05), and the staking UTxO still holds 147,023,327.969614 PALM (~$2,464 marked at live DEX
price). But at fresh tip block **14394512** datum field8 is **`Script(00…00)`** from the
admin 2-of-5 multisig freeze `e1fdaa…` (block 14386104). That makes every normal user guard
action — including exploit — revert (simulation 06). The gate is privileged and cannot be
manufactured: zero script hash has no preimage, existing guard UTxOs at 219ad85… mismatch,
guard tokens belong to policy 219ad85…, and C6 requires 2-of-5 owner signatures (simulation
08). **Expected net now = $0**; max if the admin unfreezes and we dump the pool = **~$1,264**
net after live Minswap V2 exit math (10,398.05 ADA gross at 21,770 ADA quote / 160.31M PALM
on-chain reserve, 0.3% fee; -1.5 ADA fee -$2 off-ramp), not the dossier's $17,815; minimum
all-in capital ≈ **$10** (under $500 budget). **What would flip the verdict:** admin tx
restoring field8 to `219ad85c…d0de690` or redeploying an unfrozen validator with the same
decimal-concatenation bug (then `triggerable_conditional`/GO-like; monitor field8 each block
and prebuild tx); or an unprivileged path in reward/emissions found by a separate audit
(not claimed here; none found). **Residual caveats for parent:** auth/owners could re-freeze
or withdraw; current max exit is limited by single ~$5.3k-liquidity Minswap pool; exact
CEX/bridge fees UNVERIFIED; no broadcast/sign/submit/transfer was performed by this package.

## 11. Evidence index

- `evidence/live_state_fresh.json` — Koios `/tip`, `/address_info` (staking, guard, reward,
  emissions, multisig), `/address_utxos` extended, `/tx_info` (exploit `90177baf…` and
  admin freeze `e1fdaa…`), `/script_info` all scripts, `/asset_info` PALM, first 1000
  PALM holders.
- `evidence/palm_holders_live.json`, `evidence/palm_all_holders_script_addrs_live.json` —
  all 3,110 PALM holders; Minswap V2 pool address holds 160,311,301.640656 PALM.
- `evidence/dexscreener_palm_pair_live.json` — live Minswap V2 pair quote (21,770 ADA,
  $0.00001676/PALM, liquidity $5,352.14).
- `evidence/prices_live.json` — DefiLlama ADA $0.121776249.
- `evidence/historical_tx_cbor.json` — raw CBOR for exploit tx and admin freeze tx.
- `evidence/dry_run_preflight.json`, `broadcast/unsigned_tx_intent.json` — live preflight
  and unsigned intent at block 14394729, field8 zero FROZEN.
- `evidence/broadcast_gate_without_confirm.log`,
  `evidence/broadcast_refused_frozen.log` — refusal exit 2 without confirm and while frozen.
- `evidence/calculations.json` — exact exit math, sizes, min capital, reconciliation.
- `evidence/siblings_overlap.json`, `evidence/external_reads_notes.md` — siblings, duplicate
  checks, dossier evidence logs 01–08 all read, negative controls.
- Read-only source evidence: dossier `extractables/conditional/EX-287-palm-economy-decimal-collision.md`,
  `research/campaigns/remaining-defi-categories/addresses/palm-economy.json`,
  `waves/wave_39/work/palm-economy/discovery/` (script CBOR, script_info, tx history),
  `waves/wave_39/work/palm-economy/evidence/01…08*.log` (all 8 read).
- `UNVERIFIED`: exact CEX/bridge ADA/ETH fees and minimums; exhaustive independent source
  audit of reward/emissions validators (no unprivileged path found in dossier mutations; not
  claimed); portal maintenance page not re-fetched (on-chain freeze decisive); PALM holder
  list is first 3,110 addresses from Koios asset_addresses (all pages; no truncation beyond
  3,110 total).
