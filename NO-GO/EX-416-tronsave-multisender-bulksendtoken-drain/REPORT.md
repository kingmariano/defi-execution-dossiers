# EX-416 — TRONSAVE — Tron

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:19:33Z / block 89310946 (re-confirmed at dry-run blocks 89311711 and 89311945)
**Dossier:** `extractables/executable_now/EX-416-tronsave-multisender-bulksendtoken-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live: `MultiSender.bulksendToken` on Tron mainnet (`TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC`)
pulls only `_values[0]` from the caller and pays `_values[1..]` from the contract's own USDT balance; with
`_values = [0, 3_000_000]` and a fresh `bytes32`, any Tron account can take the contract's entire **3.0 USDT**
balance (`balanceOf` = `3,000,000` raw at fresh pin block 89310946; code sha256 unchanged `2c118dab...`).
**Maximum gross value is $2.997** (3.0 USDT × $0.999) — below the $5 GO floor even with zero gas, zero energy,
zero bridge and zero exit cost. At live costs the operation is negative: **gross $2.997 − live TronSave energy
11.562525 TRX ($3.3036) − exit USDT transfer 4.178525 TRX ($1.1939) = −$1.500** before any CEX/bridge fee;
burning TRX for the exploit energy alone costs $5.082. One-shot (drain leaves balance 0), raceable, no loop/stream.
**Verdict NO-GO (`no_go`).** Expected net now **−$1.50**; max possible gross $2.997.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** TRONSAVE (DefiLlama id 5864, category Services, chains `["Tron"]`), Tron mainnet
  chain id `728126428` (`eth_chainId = 0x2b6653dc`). Target `MultiSender`:
  `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` (hex `0x41db5a534f8a2b07b0de1ba969d3c33edcbefd72d9`).
  Token: USDT `TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t`.
- **Fresh pin:** block **89310946**, timestamp `1798607973000` ms = **2026-12-30T05:19:33Z**, blockID
  `000000000552c6e2dad96fd45ea561d19fb8f32dc3afbcce197571f2e5b662c0` (`evidence/pin_block_raw.json`).
  Re-checked by scripted dry-run at blocks 89311711 (05:57Z) and 89311945 (06:09Z, saved in
  `evidence/broadcast_dry_run_output.json`) with identical code hash, balance and simulation.
- **Deployed code:** `eth_getCode` at latest returns 3,481 bytes, sha256
  `2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd`, exactly matching the dossier and its
  saved runtime hash. Contract created at block 54050963 by `TQho1NdotF85oRUjTSyQrgZMGvzMQpMpT1`; no proxy, no
  upgrade, no admin/withdraw/owner function in the ABI (`_fwd` constructor arg only; `isTrustedForwarder=false`).
- **Bug path in deployed code (decompiled `MS_bulksendToken.txt` and live simulation):**
  1. `bulksendToken(_token, _to, _values, _uniqueId)` records `txRecord[msg.sender][_uniqueId]` (replay guard) and
     requires `_to.length == _values.length > 0`.
  2. `IERC20(_token).transferFrom(msg.sender, address(this), _values[0])` — only the first amount is pulled.
  3. `for (i = 1; i < _to.length; i++) IERC20(_token).transfer(_to[i], _values[i])` — later values are paid
     **from the contract's own balance**; no check that `sum(_values[1:]) <= _values[0]`.
  4. With `_values[0] = 0`, step 2 is a zero-value `transferFrom` (needs no balance/allowance); `_values[1] =
     3,000,000` transfers 3 USDT of contract balance to the attacker. `bulksendTokenSimple` instead calls
     `transferFrom(caller, to[i], value[i])` and is not vulnerable (fresh control confirms no contract Transfer).
- **Live state reads at pin:** `getaccount(MultiSender)` -> native **448 sun**, name `MultiSender`, 13 `assetV2`
  TRC10 entries (spam, below); `balanceOf(MultiSender)` -> **3,000,000** raw; `balanceOf(attacker)` -> 0;
  `getaccount(T9y...attacker)` -> `{}` (unactivated). Tronscan `token_asset_overview` ->
  `totalAssetInUsd = 2.99698`, only USDT (3.0) + TRX (0.000448) valued; `totalTokenCount=12` includes unvalued
  spam TRC10 assets. Recent incoming TRC20 history shows active legitimate bulk sends whose residual leaves 3 USDT
  in the contract.
- **Fresh simulation (`evidence/poc_simulation_fresh.json`, raw in `poc_simulation_fresh_raw.json`):**
  `triggerconstantcontract` with `bulksendToken(USDT,[attacker,attacker],[0,3_000_000], fresh bytes32)`,
  `call_value=0`, at block 89310946 returns `result.result=true`, `energy_used=177,885` (`energy_penalty=118,391`
  included; base 59,494), logs `Transfer(attacker -> MultiSender, 0)` and
  `Transfer(MultiSender -> attacker, 3,000,000)`, txID `93aca982...` (unsigned, no broadcast).
- **Path reachable?** Yes: no pause, no role/whitelist/signature gate, no token allowance or attacker balance needed,
  `msg.sender` arbitrary. Only gate is the **finite 3 USDT balance** that anyone (including the team using the same
  function) can sweep first.
- **Dossier differences (full table in `evidence/dossier_reconciliation.md`):**
  - Dossier pin block 89303487 (2026-12-29T23:05Z) vs fresh pin 89310946 (+7,459 blocks, ~6h14m): balance, code,
    TRX dust and simulation identical.
  - Dossier says “observed external market 15–18 SUN/energy” with no URL/evidence; **not reproduced**. Live
    TronSave quote is **65 SUN/energy** (11.562525 TRX = $3.3036) and a JustLend reference is ~55 SUN/day. Even at
    the dossier's 18 SUN, exploit net is $2.082 and after exit transfer <$1.76 — still <$5.
  - Dossier economics stops at exploit energy “before bandwidth/tx fee” and omits the mandatory exit USDT transfer
    energy (64,285–130,285 energy) and all bridge/CEX fees; all-in target-chain net is **−$1.500**.
  - Dossier omits that the example attacker is unactivated and omits the 13 valueless TRC10 balances; its
    `pinned_block` assignment field is `?`. Saved simulation JSON timestamp (`1798585590000`) differs from prose
    (`1798585536000`) by 54 s — inconsequential.
  - Core bug and gross $2.997 are **confirmed correct**.

## 2. Cross-chain funding and repatriation (ETH treasury)

Full route detail and raw page extracts: `evidence/bridge_routes.md`, `evidence/bridge_route_pages_fresh.json`,
`evidence/bttc_bridge_discontinued_evidence.json`.

- **ETH → Tron funding/gas token:** primary route is a compliant CEX (Binance/OKX/Bitget/Kraken) ETH/USDT ->
  withdraw native **TRX** on TRON to a `T...` address (~5–30 min, KYC; live fee/min UNVERIFIED, typical ~1 TRX fee
  and ~10 TRX min). Fallback: ETH -> USDT ERC20 on Ethereum -> bridge USDT to Tron via NEAR Intents / Layerswap /
  SimpleSwap / Symbiosis / SunX -> swap USDT->TRX on SunSwap V2 pair `TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ` (router
  `TKzxdSv2FZKQrEqkKVgp5DcwEXBEKMg2Ax`, 0.3%). **BTTC Bridge is discontinued**: live JS bundle of
  `app.bt.io/static/js/main.2079dd6f.js` carries “The BTTC Bridge service has been officially discontinued… New
  bridge transfers can no longer be initiated from this page” (saved raw). Fixed Tron-side gas/fees for any
  bridge route are ≥ ~$1.9 (plain transfer 64,285–130,285 energy = 6.4285–13.0285 TRX burn, or 4.1785–8.4685 TRX at
  65 SUN), already > the $2.997 gross. Live small-amount bridge/CEX quote UNVERIFIED (auth/minimum); route pages
  quote $100/$1,000 sizes only.
- **Tron → ETH repatriation:** (a) swap 3 USDT -> WTRX on SunSwap V2: live `getAmountsOut(3_000_000,
  [USDT,WTRX])` = `10,460,192` raw = **10.460192 TRX = $2.9886** at $0.285714 (pair reserves 152,268,440 WTRX /
  43,539,816 USDT; 0.3% fee, negligible impact), then bridge/CEX TRX->ETH with fixed cost ≥ ~$1–3.8; (b) direct
  3 USDT TRC20 transfer to a CEX deposit (energy 64,285 if deposit holds USDT = 4.178525 TRX/$1.194 at 65 SUN, or
  130,285 if empty = 8.468525 TRX/$2.420; CEX withdrawal minimum/fee UNVERIFIED, likely >$1 and possibly min ≥10
  USDT); (c) contract bridges (Symbiosis/NEAR Intents/Legacy Mesh USDT0): approve + call energy ~300k–350k =
  36–42 TRX ($10–12) + 0.03–0.15% fee, not economic at $3; routecompare live $1,000 quotes (2026-12-30): Across
  0.01% $0.13/10 s, Symbiosis 0.15% $1.46/49 s. **BTTC closed.**
- **Gas-token acquisition:** native TRX via CEX withdrawal or SunSwap V2 USDT->WTRX->TRX; required float is
  ~11.56 TRX + bandwidth/activation buffer (~$3.48 on-chain), fits the $500 budget, but any funding fixed cost
  makes an already-negative trade worse.
- **Net repatriated value:** at best (zero energy opportunity cost) ≤ **$2.9886** before any bridge/CEX fee; with
  live energy + exit transfer it is **−$1.50** before CEX/bridge fees. Not economically repatriable at $3.

## 3. Private mempool / front-running

- **Tron has no private mempool or Flashbots-style private relay.** Submit the single atomic `TriggerSmartContract`
  transaction directly to a trusted full node / SR HTTP endpoint (e.g., own node or an SR endpoint), with a fresh
  reference block and tight expiration, after re-running preflight immediately. No public-mempool bundle exists.
- **What a copycat sees:** calldata names the target, USDT and amounts; anyone can copy the call with a *different*
  fresh `bytes32 uniqueId` and take the 3 USDT first. The tx is atomic; if a copycat wins, our call reverts in the
  USDT transfer (insufficient contract balance) after the zero-value `transferFrom`, paying only the energy for the
  reverted call (control `over_balance_3000001` measured `energy_used=120,733`, ≈7.85 TRX rental/$2.24 or 12.07 TRX
  burn/$3.45). No principal is at risk. Prize is tiny (3 USDT), which limits competition but does not remove the
  race. Worst-case loss is bounded by gas/funding (see §8).

## 4. Flashloan feasibility

Raw evidence: `evidence/flashloan_hypotheses.json`; live pair read in `evidence/exit_liquidity_sunswap_fresh.json`.

1. **Atomic flashloan of the required asset (USDT):** Required *principal* is **0 raw USDT** — the exploit calls
   `transferFrom(attacker, MultiSender, 0)` and `call_value=0`; USDT balance/allowance of attacker is 0. On Tron,
   Aave V3 / Morpho Blue / Euler / Balancer V2 have no TVM deployments (EVM bytecode/TVM mismatch; no verified
   deployment addresses exist). The only verified TRON flash venue relevant is SunSwap V2 pair
   `TFGDbUyP8xez44C76fin3bn3Ss6jugoUwJ` (code 8,865 B, contains `swap` selector `0x022c0d9f` and callback
   `0x10d1e85c`, live reserves 152,268,440 WTRX / 43,539,816 USDT). Hypothetical borrow 3 USDT raw:
   repay `ceil(3,000,000×1000/997) = 3,009,028` raw, fee **9,028 raw = 0.009028 USDT ≈ $0.0090**, plus extra
   contract-call energy; strictly worse than zero-principal call. **Not required.**
2. **Acquisition-only flashloan:** Nothing to acquire — attacker needs no USDT and no token position; the exploit
   pays the attacker. Only TRX/energy is needed, and TRX/energy is not atomically flash-loanable here: TronSave
   energy rental is an upfront non-atomic purchase (live quote 11.562525 TRX for 177,885 energy / 900 s); burn is
   17.7885 TRX. No verified TRX flashloan provider on Tron. **Not applicable / unnecessary.**
3. **LP/receipt/PT token flashloan:** No LP, receipt or PT token is involved; exploit touches only MultiSender and
   USDT. **Not applicable.**
4. **Flashloan + collateralized loop:** No collateral or loop; contract balance is finite 3 USDT and goes to 0
   after one call. Borrowing/collateral would add debt/fee and cannot increase the balance. **Not applicable.**
5. **Cross-chain / non-atomic variant:** The exploit itself is one atomic Tron tx; no lock/epoch/victim/multi-block
   condition. Only pre-funding the gas float (TRX) is non-atomic (CEX/bridge minutes); cross-chain flashloan is not
   needed and cannot improve economics.
6. **Final determination:** **unnecessary** (capital is dust: principal $0; only on-chain gas/energy/bandwidth
   float ≈$3.48, all-in with funding ~$4.48, under $500 budget; any flashloan fee reduces net).
   `flashloan_feasible=false`, `flashloan_provider="none (unnecessary: principal 0 USDT; only ~11.56 TRX energy
   rental + bandwidth/activation buffer; TRON TVM has no Aave/Morpho/Balancer; SunSwap V2 pair can flash-swap but
   adds 0.3% fee and no benefit)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal $0 + flashloan $0 + token acquisition $0 + energy:
  - TronSave live rental 177,885 energy / 900 s = 11.562525 TRX = **$3.3036** (`getEnergyFee` burn alternative
    17.7885 TRX = $5.0824);
  - bandwidth buffer 0.532 TRX ($0.152; signed tx ≈532 B < 600 free daily bandwidth, so 0 if free, worst-case
    0.532 TRX if exhausted);
  - account activation buffer 0.1 TRX ($0.0286) if a fresh address is used;
  - on-chain min existing account 12.094525 TRX = **$3.4556**; new account 12.194525 TRX = **$3.4841**;
  - cross-chain funding fixed fee estimate ≥ ~$1.00 (live quote UNVERIFIED) -> **all-in min ≈ $4.48**.
  **Fits the $500 budget** (shortfall $0), but the trade is loss-making; lower bound on gross is $2.997.
- **Loopability / time-accruing mechanisms:** **Not loopable.** The target holds a finite 3.0 USDT residual; one
  successful `bulksendToken([0,3_000_000])` moves the balance to 0. Replaying the same `uniqueId` is skipped by
  `txRecord[msg.sender][uniqueId]`; a new `uniqueId` on balance 0 reverts at the USDT transfer (control
  `over_balance_3000001`, `energy_used=120,733`). There is no staking/miner/epoch/weekly/referral/compound/vesting
  mechanism and no way to accrue more over time. Cumulative curve: loop 1 (only loop) = $2.997 gross max, then $0
  forever or until someone sends more USDT accidentally (not a stream we control). **Loopable=false, loops=0,
  maturity_days=0, maturity_date=""**. The earliest time cumulative net reaches $5: **never** (max gross $2.997).

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** balance caps extraction at 3,000,000 raw USDT = 3.0 USDT; there is no
  way to extract more than contract balance. Live USDT price $0.999 -> **max gross $2.997**. Exit depth is ample
  (SunSwap V2 pair 152.3M WTRX / 43.5M USDT -> 3 USDT swaps to 10.460192 WTRX = $2.9886, 0.3% fee; price impact
  negligible), so liquidity does not raise the cap; it can only reduce the $2.997 by fee (~$0.0084) and
  gas/bridge costs. Net after live TronSave energy + exit transfer = **−$1.500** before CEX/bridge fees.
- **Sibling table** (full details in `evidence/duplicate_overlap_check.md`,
  `evidence/sibling_scan_named_multisender.json`):

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| TRONSAVE MultiSender (primary) | Tron | `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` | 3.0 USDT + 448 sun + 13 unvalued TRC10 | $2.997 gross (net −$1.50) | **live bug**, NO-GO on economics |
| Other 11 TRONSAVE deployer contracts | Tron | `TFsHUj...`, `THKmzy...`, `TYLUEy...`, `TEbcq...`, `TNMdt...`, `TXNWK...`, `TYyaz...`, `TTGS...`, `TXEte...`, `TSbK9...`, `TGVxu...` | 0 USDT / 0 TRX each | $0 | no value; all 12 code hashes and balances fresh |
| 178 other Tronscan contracts named MultiSender/Multisender/etc. | Tron | full list in `evidence/sibling_scan_named_multisender.json` | different bytecode; some hold native TRX (e.g. `TDk3...` 3,580 TRX, `TLCjZ...` 998 TRX) | not proven extractable by this bug | `eth_getCode` all 179; only TVy3 matches target bytecode |
| TRONSAVE other chains | — | — | DefiLlama chains only Tron; GitHub org has docs/sdk/mcp/node only | $0 | no cross-chain sibling |
| TRC10 spam assets on target | Tron | 13 asset IDs 1004990–1005207 | no price/exit ($0) | $0 | `evidence/multisender_trc10_balances.json` |

- **What caps the total:** finite 3 USDT contract balance, priced $2.997 gross, below $5 floor; fixed energy and
  exit/bridge fees make net negative. No size optimization can exceed the contract balance.
- **Duplicate/overlap:** `pocs/INDEX.csv` only has EX-416 for TRONSAVE/TVy3; no prior EX report overlaps.
  EX-400/401 vs EX-51 (Fan/HyperEVM Keys) and EX-371 vs EX-150 (Poolz/BSC) are unrelated families; not duplicates.
  Sibling gap: Tronscan cannot search by bytecode hash, so same-bytecode clones under unrelated names are not
  exhaustively excluded (UNVERIFIED residual).

## 7. Timing, locks and maturity

- **Best execution window:** no epoch/oracle/keeper/lock; the only gate is the live 3 USDT contract balance, which
  can be swept by anyone at any block and can change with TRONSAVE's bulk-send usage. Execute immediately only if
  economics ever become viable (e.g., balance grows ≥ ~9.5 USDT) and after fresh preflight.
- **Can the gate be manufactured permissionlessly?** The trigger is already live; no privileged action needed.
  But we cannot force the contract to hold more USDT; deliberately sending USDT to it to raise balance would cost
  us more than we extract (e.g., sending $6+ to reach $9.5 gross costs $6 input to get $9.5 back minus $4.5 energy
  and bridge fees -> still negative; and `transfer` to contract is a gift). So the gate cannot be profitably
  manufactured.
- **Locks/maturity >24h:** none. **Dated calendar:** T0 = block 89310946 (2026-12-30T05:19:33Z) preflight; T0 +
  one atomic tx (~3 s finality) drains 3 USDT; exit swap/transfer (<1 min on Tron) then CEX/bridge (~1 min–30 min)
  to ETH — but value is below costs at every step, so no execution calendar is recommended. Maturity date none
  (`maturity_days=0`, `maturity_date=""`). If ever viable, no lock; maturity 0 days.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hidden guard/upgrade changes code or blocks path | L | H | Fresh `eth_getCode` hash/len (3481 B, `2c118dab...`) checked; no proxy/admin in ABI; constant-call simulation; broadcast script aborts on any code change | L |
| Market/exit: USDT depeg/slippage; 3 USDT below bridge/CEX minima; fixed exit cost > value | H | M | Live SunSwap V2 reserves 152.3M WTRX/43.5M USDT and `getAmountsOut` 10.460192 WTRX; price $0.999; still net negative — do not execute | H (economic blocker already decisive) |
| Execution: energy/dynamic penalty higher than measured; burn cost; bandwidth exhaustion; fee_limit | M | M | Live `triggerconstantcontract` `energy_used=177,885` incl. penalty 118,391; TronSave quote 11.562525 TRX; fee_limit 30 TRX covers protocol max; preflight aborts if energy/fee changes | M |
| MEV/front-running: no private mempool on Tron; copycat races with fresh uniqueId and drains 3 USDT | H | M | Single atomic tx; direct trusted full node/SR; fresh preflight; copycat win costs us only reverted-call energy (~120,733 energy ≈$2.2–3.4), no principal | H |
| Bridge/funding: BTTC discontinued; CEX/bridge delay, freeze, minimum/fee; live small-amount quote unavailable | H | M | Use CEX TRX withdrawal or NEAR Intents/Layerswap/SimpleSwap/Symbiosis; verify live quote; keep float small; fallback another CEX — but fixed costs already kill $3 trade | M |
| Regulatory/legal: CEX KYC/AML/sanctions/region block; token classification | L | M | Use compliant KYC venue, screen address, document on-chain tx; small amount; no securities claim | L |
| Counterparty/admin: TRONSAVE/team or any user sweeps the 3 USDT via same bug; contract balance can change | M | H | No admin withdraw function but anyone can call `bulksendToken`; preflight requires exact balance 3,000,000 raw; execute promptly or abort if changed; state currently stable ~6h | M |
| Token/exit: USDT TRC20 behavior / return value / blacklist; contract ignores `transfer` return | L | L | USDT is standard and reverts on insufficient balance (simulation `over_balance_3000001` reverts); constant simulation confirms Transfer log; USDT not malicious | L |

- **Worst-case loss:** out-of-pocket loss if attacker funds a Tron account and the tx reverts/is front-run is the
  energy + bandwidth + activation + any funding fee: on-chain **$3.46–$5.08** (TronSave rental vs burn; + bandwidth
  ≤$0.15) plus funding fixed cost ≥~$1 -> **≈$4.5–$6.2**; no principal is at risk. Opportunity cost if a copycat
  wins is the lost $2.997 gross, so total economic downside ≈$7.5–$9.2 versus best upside $2.997. Never profitable.
- **Verdict risks in `verdict.json`** mirror the categories above with `H/M/L` keys.

## 9. Execution package

Files under `broadcast/` (all listed in `verdict.json`):
- `README.md` — exact commands, addresses, expected output, abort conditions, explorer links, private-mempool
  note, rollback/exit plan.
- `tronsave_drain.py` — read-only preflight (chain id, code hash, balance exact 3,000,000 raw, simulation drain
  log, txID hash, economics, receiver account/energy), dry-run default; broadcast only with `--broadcast` +
  explicit env confirmations and env-only key; signs locally via `eth_keys` and refuses key printing.
- `run.sh` — default `--dry-run`; `--broadcast` passes through only to guarded script.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST`, `ACK_NO_GO`, and `TRON_PRIVATE_KEY` are set in env.
- `unsigned_tx.json` — unsigned transaction preview from pinned simulation (`raw_data` 463 B, txID
  `93aca982...`); stale preview, not for broadcast — script rebuilds fresh tx with `fee_limit` via
  `/wallet/triggersmartcontract`.

Commands (env names only; no keys in files/commands):
```bash
cd execution-campaign/reports/EX-416-tronsave-multisender-bulksendtoken-drain/broadcast
chmod +x run.sh submit.sh
TRON_RPC_URL="https://tron-rpc.publicnode.com" ./run.sh --dry-run
# Not recommended (NO-GO):
export TRON_PRIVATE_KEY="<your-key-in-env-only>"
export CONFIRM_BROADCAST="I_UNDERSTAND_SEND_TRON_TX"
export ACK_NO_GO="I_ACCEPT_SUB_5_DRAIN"
./run.sh --broadcast
unset TRON_PRIVATE_KEY CONFIRM_BROADCAST ACK_NO_GO
```
Preflight/abort conditions: wrong chain id; bytecode len/hash changed; balance != 3,000,000 raw; simulation
result false or missing expected Transfer log; txID != sha256(raw_data_hex); broadcast missing any confirmation,
key, activated account, insufficient energy/TRX; broadcast response `result != true`. Expected dry-run output at
block 89311711: `simulation_result.result=true`, `energy_used=177885`, `gross_usd=2.997015`,
`net_tronsave_usd=-0.307328`, `economic_gate_pass_ge_5usd=false`, `broadcast=false`.
Simulation/fork evidence: Tron has no local TVM fork used; proof is live `triggerconstantcontract` against
deployed runtime plus negative controls; raw in `evidence/poc_simulation_fresh_raw.json`,
`evidence/negative_controls_fresh.json`.
Private-mempool submission: none on Tron; submit atomic tx directly to trusted full node/SR after fresh preflight
(no public-mempool bundle route). Rollback/exit: if tx reverts/front-run, only gas lost, no principal; if it lands,
3 USDT is at the receiver, exit via SunSwap V2 `TFGDbUy...` or CEX deposit (fixed fees make net negative); do not
reuse stale `unsigned_tx.json`.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers:
1. **Maximum gross extraction is $2.997** (`MultiSender` USDT balance `3,000,000` raw = 3.0 USDT × live $0.999 at
   block 89310946; immutable code hash `2c118dab...`; simulation confirmed). This is **below the $5 GO floor even
   with zero energy, zero bandwidth, zero bridge and zero exit cost**.
2. **Live energy alone exceeds gross:** TronSave live quote for the simulated 177,885 energy / 900 s is
   11.562525 TRX = **$3.3036**; burning TRX at `getEnergyFee=100` SUN/energy costs 17.7885 TRX = **$5.0824**;
   net after live TronSave exploit energy is **−$0.307**, and after the mandatory exit USDT transfer (64,285
   energy = 4.178525 TRX = $1.194) **−$1.500** before CEX/bridge fees.
3. **One-shot, finite balance, not a loopable/time-accruing stream:** drain sets balance 0; replay guard and
   insufficient-balance revert prevent repeats; loops=0, maturity=0. Cumulative net never reaches $5.
4. **No economic exit/repatriation:** BTTC Bridge discontinued (official live notice); SunSwap exit gives $2.9886
   before fixed bridge/CEX costs; NEAR Intents/Layerswap/SimpleSwap/CEX fixed costs (≥~$1–3.8, live small-amount
   quote UNVERIFIED) dominate; contract bridge source gas $10–12. Token itself is acquirable/liquid, but value is
   not realizable economically at $3.
5. **Race/ordering:** no private mempool on Tron; permissionless and raceable; copycat can take the 3 USDT first
   and we lose only reverted-call energy (~$2.2–3.4). Dossier's 15–18 SUN market claim is unverified/likely wrong.

**What would change the verdict:** contract USDT balance rising to **≥ ~9.51 USDT** (gross ≥$9.50) to net $5 after
live TronSave exploit + exit-transfer energy, or **≥ ~10.5–11.4 USDT** including ≥$1–1.9 CEX/bridge fixed fees
(and code/state otherwise unchanged), plus a verified low-cost exit/repatriation. Or verified energy at ≤~43 SUN
with balance ≥ ~6.4 USDT (net $5 after exit transfer). At current 3.0 USDT / 65 SUN it is not close.

Residual caveats for parent: live small-amount bridge/CEX quotes and the dossier's 15–18 SUN source are UNVERIFIED
(non-decisive); Tronscan bytecode-hash sibling search not possible; example attacker unactivated; energy penalty
dynamic factor can move against us.

## 11. Evidence index

- `evidence/live_checks.py` — reproducible read-only script (fresh `wrote` files below).
- `evidence/pin_block_raw.json` — fresh block 89310946 header/hash/timestamp 2026-12-30T05:19:33Z.
- `evidence/live_checks_meta.json` — endpoints, pin, read-only note.
- `evidence/code_hash_fresh.json` — runtime len 3,481 / sha256 `2c118dab...`, raw `eth_getCode`.
- `evidence/accounts_fresh.json` — MultiSender account (448 sun, 13 TRC10) and empty attacker account.
- `evidence/usdt_balances_fresh.json` — MultiSender 3,000,000 raw; attacker 0; raw calls.
- `evidence/tronscan_token_overview.json` — total asset $2.99698 (USDT+TRX only).
- `evidence/multisender_trc10_balances.json` — 13 spam TRC10 details/balances (realizable $0).
- `evidence/poc_simulation_fresh_raw.json` / `poc_simulation_fresh.json` — live `triggerconstantcontract`
  simulation, logs, `energy_used=177,885`, penalty 118,391, txID.
- `evidence/negative_controls_fresh.json` — `bulksendTokenSimple` no debit; from-caller sends revert;
  over-balance revert energy 120,733; zero-zero; drain 1; `checkTxExist=false`.
- `evidence/chain_parameters_fresh.json` — `getEnergyFee=100`, `getTransactionFee=1000`, free net 600, dynamic
  energy params.
- `evidence/prices_fresh.json` — TRX $0.285714, USDT $0.999 (DefiLlama/CoinGecko 2026-12-30).
- `evidence/tronsave_energy_quote_fresh.json` — 65 SUN/energy, 11,562,525 sun estimate for 177,885/900 s.
- `evidence/economics_calc.json` — exact gross, burn/TronSave/claimed-market, exit, scenarios A–D, break-evens,
  min capital, flip thresholds.
- `evidence/exit_liquidity_sunswap_fresh.json` — SunSwap V2 pair `TFGDbUy...` tokens/reserves/
  `getAmountsOut(3e6)=10.460192 WTRX`.
- `evidence/plain_usdt_transfer_energy_fresh.json` — 64,285 energy (recipient holds USDT) vs 130,285 (empty).
- `evidence/flashloan_hypotheses.json` — all 6 flashloan hypotheses; SunSwap flash fee math if borrowed 3 USDT
  (repay 3,009,028 raw, fee 9,028 raw/$0.0090); unnecessary determination.
- `evidence/all_deployer_contract_balances_fresh.json` — 12 deployer contracts native/USDT = only target 3 USDT.
- `evidence/deployer_contracts_codehash_fresh.json` — fresh code hashes of 12 deployer contracts.
- `evidence/sibling_scan_named_multisender.json` — 179 named MultiSender contracts + code hash comparison (only
  TVy3 matches).
- `evidence/recent_incoming_trc20_history.json` — recent TRC20 activity to target (active bulk-send usage).
- `evidence/bttc_bridge_discontinued_evidence.json` — live app.bt.io JS discontinuation strings.
- `evidence/bridge_route_pages_fresh.json` — live step.exchange/tronorb/usdt0/routecompare page extracts.
- `evidence/bridge_routes.md` — ETH->Tron and Tron->ETH routes, fees/time/min/fallbacks.
- `evidence/dossier_reconciliation.md` — dossier-vs-live differences/errors.
- `evidence/duplicate_overlap_check.md` — duplicate/overlap and sibling table.
- `evidence/UNVERIFIED.md` — exact UNVERIFIED blockers (CEX fees/min, small bridge quote, 15–18 SUN claim,
  dynamic energy, attacker activation, sibling bytecode gap, TRC10 value, timestamp mismatch).
- `broadcast/` — README, run.sh, submit.sh, tronsave_drain.py, unsigned_tx.json (all listed in `verdict.json`).
