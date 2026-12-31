# EX-124 — SuiMarket — Sui mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:57:00Z / Sui checkpoint 359550000
**Dossier:** `extractables/conditional/EX-124-suimarket-withdraw-cross-event.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The code bug is real: package v2 `withdraw_win_event<Ty0>` pays a caller's winning balance from an
arbitrary `Event<Ty0>` without checking `EventMarket.event_id == Event.id` or that the Event was
resolved. At checkpoint 359550000 the 37 Event pools still hold 425.793 SUI and 16 resolved markets
carry 416 winning shares, including 140 shares whose own Event pool is 0. A fresh GraphQL
`simulateTransaction` from the actual winner `0x84c4…` pays **+59.398910672 SUI** out of the
342.263-SUI Presidential Event, while the same call fails against the winner's own zero-pool Event
(`balance::split` abort 2) and fails for a non-holder (`dynamic_field` abort 1). **However the
caller must already own a winning ShareBalance keyed to its own address on a resolved EventMarket.**
All 37 Events ended by 2025-08-28, v2 `place_*` rejects expired Events, and
`create_event`/`create_event_market`/`end_event_market` are admin/resolver-gated. The winning
ShareBalance is an internal dynamic field with no transfer/purchase function or market. A
permissionless operator starting from the ETH treasury therefore **cannot execute this**; expected
net now is **$0**, and the dossier's own precondition confirms it. **NO-GO — requires a third-party
winner's key/cooperation.**

## 1. Dossier re-derivation against live state

- Chain: Sui mainnet. Fresh pin: checkpoint **359550000**, digest
  `5jTb9wUCJV8YHDidrgLG3N8Q4GZTXSrSCX6wkCyx49d9`, timestamp `2026-12-24T19:57:00.992Z`.
  Dossier pin was checkpoint `359137438` (`2026-12-23T15:49:43Z`).
- Package original id `0xb61e324fa43746f5c24b2db3362afb382b644b32bce39a53f1f796a0109828e0`,
  latest version at pin **v2** `0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3`
  (package digest `2Du8MKTk54paTdAXD6XfLNF1Z8bjEDABynKWJdt3R2Zq`). The live `suimarket` module
  disassembly is byte-for-byte equal to the dossier's `suimarket_v2.dis` (84,276 chars, sha256
  `e044626e010d315783beb9fd0d8e0abb45fa736a14322957e5aa73f57733122a`); no v3 upgrade exists.
- Core shared `SuiMarket` `0xab29c18b0aedff95ba2f1b59ca32e3d43df8b2275d97331cf8b65fe843cede14` at
  pin: `version=2`, `withdraw_fee=100`, `market_fee=50`, admin=resolver=`0xa4b9…0ff9`.
  `UpgradeCap` `0xbbbc25e7…de1a3` version 2, policy 0.
- Deployed bug path (disassembly lines 2694-2827): checks `SuiMarket.version==2`, checks only
  `Option::is_some(EventMarket.is_yes)`, borrows `dynamic_field::borrow_mut(market.id, sender)` to
  read the sender's `yes_balance`/`no_balance`, then multiplies by `Arg1.token_per_share` and
  `coin::take`s from `Arg1.total_base_coin`. There is no `event_id`/`object::id` binding and no
  `event_market_win` check on `Arg1`.
- Live value reads at pin (raw in `evidence/events_at_pin.json`, `markets_at_pin.json`): all **37**
  Event objects still present; total `total_base_coin` **425.793 SUI**, total `fee` 8.4027 SUI,
  16 Events nonzero; **16** resolved EventMarkets (`is_yes` set); every Event still has
  `event_market_win=null`. No pool changed since the dossier snapshot (0 changed events).
- Zero-pool Event `0x2ae32ea9…` ("What price will SUI hit in November?") still has
  `total_base_coin=0`, `fee=0.187 SUI`, four resolved markets carrying 140 winning shares
  (`0x61aa…` 60 YES shares held by `0x84c4…`; `0x97f5…` 70 YES; `0xa145…` 5 YES; `0xac83…` 5 NO).
  Victim pools remain: Presidential `0xec83…` 342.263 SUI; League `0x1f59…` 40.8 SUI;
  `0xe114…` 26.221 SUI; others total 16.509 SUI.
- Fresh simulations (saved raw):
  - Positive `0x84c4…` / Presidential Event / `$2.75` market: **SUCCESS**, balance change
    `+59,398,910,672 MIST` = **59.398910672 SUI** (60 winning shares → 60 SUI less 1% fee 0.6 SUI
    less gas), `ShareBalanceChanged` 60→0. At SUI $0.572571 (CoinGecko, 2026-12-24) = **$34.01**.
  - Own-zero Event control (`0x2ae3…`): **FAILURE** `0x2::balance::split` instruction 10, abort
    code 2 — proves the payout came from the unrelated victim Event.
  - Second positive `0x5928…` / League Event / Trump market `0xc535…`: **SUCCESS**, +9.898910564 SUI.
  - Negative control `0x5928…` (holder on a different market) / Presidential Event / `0x61aa…`
    market: **FAILURE** `0x2::dynamic_field::borrow_child_object_mut` abort code 1 — a non-holder
    of that market cannot claim.
- Path reachability gates at pin: all 37 `end_date` values are in the past; max `end_date` is
  `1756405380000` = **2025-08-28T18:23:00Z**. v2 `place_*` disassembly checks
  `Clock.timestamp_ms <= Event.end_date` and aborts (code 2) otherwise. `create_event` and
  `create_event_market` abort (code 0) unless `sender == SuiMarket.admin`; `end_event_market`
  aborts (code 0) unless `sender == Event.resolver`. No function transfers a ShareBalance to
  another address.

### Dossier difference table

| Dossier claim | Live at checkpoint 359550000 | Difference |
|---|---|---|
| Pin 359137438; total pools 425.793 SUI | Pin 359550000; total pools 425.793 SUI | No state change (37/37 Events identical) |
| Package v2; v2 disassembly | Same package/module; disassembly sha256 identical; no v3 | Confirmed |
| Positive dev-inspect +59,397,922,672 MIST | GraphQL simulateTransaction +59,398,910,672 MIST | Gas/refund accounting differs (~0.000988 SUI); payout same 59.4 SUI |
| Positive 0x5928 +9,897,922,663 MIST | +9,898,910,564 MIST | Same gas-accounting difference |
| "upgradable policy 0 / admin owner" | Confirmed UpgradeCap v2 policy 0; latest package v2 | Confirmed |
| Precondition: caller must already hold winning ShareBalance; not purchasable | Confirmed and enforced: non-holder simulation reverts at dynamic_field; all events ended; creation/resolution admin-gated; no transfer function | Confirmed decisive blocker |

## 2. Cross-chain funding and repatriation (ETH treasury)

Not applicable to profit because no permissionless extraction exists. For completeness if the
winner cooperated: **ETH → Sui** gas funding via Bridge (Wormhole Portal EVM→Sui wrapped ETH/SUI,
or a CEX withdrawal of SUI to the Sui address), ~$1–3 fixed cost and 1–15 min; fallback CEX
(Binance/OKX SUI withdrawal) or Sui bridge aggregator. **Sui → ETH** profit repatriation: sale of
SUI reward is unnecessary — the payout is native SUI; swap SUI→USDC/USDT on Cetus/DeepBook, bridge
via Wormhole Portal to Ethereum, or deposit to CEX and withdraw ETH/USDT; fixed cost ($2–10) and
10–30 min, far exceeding the small per-holder payouts if considered per claim. Exact bridge
contract/quote is **UNVERIFIED** because it is non-blocking for a NO-GO; CEX route is the concrete
fallback. Gas-token acquisition: send SUI native or bridge ETH and swap to SUI; ~0.001 SUI suffices
for one call (observed simulated gas ~0.0011 SUI).

## 3. Private mempool / front-running

Sui has **no EVM-style public mempool**; user transactions go to validators/consensus with owned
and shared-object ordering. There is no private RPC equivalent needed for this call; mitigation is
direct submission through your own Sui full node/gRPC and a single atomic PTB. A copycat cannot
steal the payout: the balance lookup is keyed by `tx_context::sender`, and only the winner's
address can borrow its own dynamic field (non-holder simulation aborts before payout). Once a
holder submits, front-running another holder does not redirect that holder's claim. The only race
is between the zero-pool event holders and the victim Event's own holders for the same victim pool
or admin actions; both require pre-existing shares, which we do not have.

## 4. Flashloan feasibility

No Sui lending protocol or Move flashloan entry point exists in this path, and the required
"asset" is not a token: it is a `ShareBalance` dynamic field inside an `EventMarket`, keyed by the
holder address. Tested hypotheses:

1. **Atomic flashloan of required asset** — impossible. A flashloan of SUI/USDC cannot grant a
   winning ShareBalance. The winning balance is stored as
   `dynamic_field<address, ShareBalance>` under `EventMarket.id`; `withdraw_win_event` does
   `dynamic_field::borrow_mut(market.id, sender)`. There is no Sui lending market listing this
   dynamic-field claim, and no transfer/borrow function in the module. Simulation from non-holder
   `0x5928…` on `0x61aa…` fails at `dynamic_field::borrow_child_object_mut` abort 1 (evidence
   `sim_negative_5928_no_share_mk275.json`).
2. **Acquisition-only flashloan** — impossible. No EventMarket is open (`end_date` max
   2025-08-28; v2 `place_*` abort after `end_date`); `create_event`/`create_event_market` require
   admin (`0xa4b9…`) and `end_event_market` requires resolver (`0xa4b9…`); shares cannot be
   bought or transferred. No secondary market exists.
3. **LP/receipt/PT token flashloan** — not applicable; no receipt or token representing a
   winning share exists.
4. **Flashloan + collateralized loop** — not applicable; no collateralization or loan market for
   share balances exists on Sui.
5. **Cross-chain / non-atomic variant** — no other chain has this package/state; ownership is tied
   to the Sui sender address, so a cross-chain actor would still need the original address key.

**Final determination: impossible.** Required asset is non-transferable per-address state, not
flashloanable. No `flashloan_fee_usd` applies (0). The only theoretical value belongs to existing
winners: 140 zero-pool shares × 0.99 SUI × $0.572571 = **$79.36** (or 416 total winning shares ×
0.99 × $0.572571 = $235.81 against 425.793 SUI pools), inaccessible to our operator.

## 5. Minimum capital and loopability

- Permissionless operator minimum capital: **$0** (no executable path; simulation from any
  non-holder reverts). Attempting the call from a funded Sui address costs only gas (~0.0011 SUI ≈
  $0.0006) and necessarily aborts.
- $500 wallet budget: irrelevant; no amount of capital purchases a winning ShareBalance. If one
  could coerce a holder, the practical per-holder extraction is 59.4 SUI (~$34) from the
  Presidential Event, well inside $500, but requires the holder's key (third-party dependency).
- Loopability: **not loopable**. The winning balance is decremented to 0 after withdrawal
  (`yes_balance` 60→0 in simulation); each share pays once; no way to reacquire shares after all
  events ended. Siblings: 16 resolved EventMarkets / 37 Events share the same missing binding, but
  each requires its own pre-existing winner address.

## 6. Maximum profit and siblings

Optimized maximum at current state for our operator = **$0**. Theoretical (existing winners only):
each winning share redeems 1 SUI minus 1% fee = 0.99 SUI; the zero-pool event's 140 shares can
extract at most 138.6 SUI ($79.36) from the 425.793 SUI pools; all 16 resolved markets' 416 winning
shares represent 411.84 SUI gross obligations ($235.81) capped by pools. Liquidity is pointless
because the claim itself is not for sale; exit of SUI is deep (native asset), but irrelevant.

Sibling table:

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| SuiMarket v2 pred. market `$2.75` vs Presidential Event | Sui | `0x61aa…a2aa` / `0xec83…7b` | 342.263 SUI Event | 60 shares → 59.4 SUI for existing holder `0x84c4…` | Bug live; non-holder blocked | `sim_positive_84c4_presidential.json`, `sim_negative_5928_…json` |
| Zero-pool event `$2.5`, `$3.5`, `$4` markets | Sui | `0x97f5…`, `0xa145…`, `0xac83…` | own Event pool 0 | 70+5+5 shares → ≤79.2 SUI for existing holders | Same precondition; no acquisition | `resolved_shares` + `events_at_pin` |
| Other resolved markets vs League/other Events | Sui | 16 resolved EventMarkets | 40.8 / 26.221 / etc SUI | e.g. `0x5928…` 10 shares → 9.9 SUI | Existing holders only | `sim_positive_5928_league.json` |
| Package v1 `0xb61e…` | Sui | original package | same objects | 0 | Blocked by `SuiMarket.version==2` | `package_check.json` |
| Same protocol on other chains | — | none | — | 0 | No deployment found in dossier/mainnet scan | Dossier address map |

Duplicate/overlap: `pocs/INDEX.csv` lists only EX-124 for this target; no EX-01…EX-83 report
overlaps SuiMarket (`grep` clean).

## 7. Timing, locks and maturity

No lock and no oracle/epoch gate: any block can call once a resolved EventMarket with a winning
ShareBalance exists. However **no permissionless gate can be manufactured** — opening/creating or
resolving an Event requires admin/resolver `0xa4b9…` (disassembly abort gates shown above), and
all events are closed. Maturity: none for the theoretical holder; our operator cannot start.
Dated calendar (T0 = now): T0 attempt from non-holder → simulation abort at dynamic_field; no T1
execution exists without the existing winner's key. Waiting does not create shares; the only
change would be admin creating a new Event (privileged) or an upgrade (UpgradeCap owner admin).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: missing Event↔Market binding is real but only pays msg.sender's own balance | H (bug present) | L (for us) | Do not attempt without owning shares; code verified against live module | Bug remains for winners |
| Market/liquidity: winning share non-transferable/no market | H | H | No mitigation; no acquisition route | Decisive blocker |
| Execution: non-holder tx aborts at `dynamic_field` | H | L | Preflight simulation; abort before submit | Gas only (~$0.0006) |
| MEV/front-running: copycat cannot claim another sender's balance; holder race for victim pool | M | L | Atomic PTB; own node; no public mempool on Sui | Other winners may drain pool first |
| Bridge: funding SUI from ETH incurs fixed fee | M | L | CEX fallback; not needed for NO-GO | ~$1–3 |
| Regulatory/legal: using a third-party winner's key without authorization is unauthorized access | M | H | Do not use third-party keys; only permissionless paths | Blocking policy/legal issue |
| Counterparty/admin: `0xa4b9…` can upgrade (policy 0 compatible) or pause via version gate | M | M | Re-check package digest at execution; no admin action found | Upgrade could fix or change bug |
| Token behavior: SUI native, standard; no fee-on-transfer observed | L | L | Use exact balance deltas from simulation | None |
| Hidden guard/role: `SuiMarket.version==2`, admin/resolver gates | H | M | Verified disassembly and simulations | Blocks new shares/markets |

Worst-case loss for our operator: gas of an aborted call ~0.0011 SUI ≈ **$0.0006**; no principal
is locked or transferred. If a third-party key were misused, legal/operational risk dominates and
is unacceptable; no funds are approved on Sui.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, positive/negative controls, abort conditions,
  explorer link.
- `broadcast/submit.py` — read-only dry-run by default; builds exact Sui ProgrammableTransaction,
  checks live pool version/market resolution, runs GraphQL `simulateTransaction`; broadcast path is
  explicitly guarded and refuses without `CONFIRM_BROADCAST=YES` + `SUI_PRIVATE_KEY` (and still
  aborts for NO-GO).
- `broadcast/tx.json` — unsigned Sui PTB JSON template (sender must be replaced with a real
  winning address).
- `broadcast/run.sh` — wrapper (`./run.sh` dry-run; `./run.sh broadcast` guarded).
- Exact dry-run command:
  `SUI_SENDER=<address> ./broadcast/run.sh dry-run presidential` (env var names only).
- Preflight checks: pool `version==2`; market `is_yes` non-null; simulation status SUCCESS;
  expected balance change positive; abort otherwise. Expected output for the audited winner
  `0x84c4…`: `+59,398,910,672 MIST` and `ShareBalanceChanged yes_balance=0`; for non-holder:
  `dynamic_field` abort 1.
- Simulation evidence: `evidence/sim_*.json`; fork/state pin evidence in `evidence/*.json`.
- Private mempool: none on Sui; submit via own full node/gRPC; atomic single PTB.
- Rollback/exit: no state lock; if an authorized holder calls and gets SUI, exit is native SUI;
  no second tx required except optional SUI→ETH sale via CEX/Wormhole (not needed for NO-GO).

## 10. Verdict and reasoning

**NO-GO / no_go.** The missing Event↔Market binding is confirmed live on byte-for-byte matching
v2 bytecode, and fresh simulation proves a real winner can redirect 59.4 SUI from the Presidential
Event. But the single decisive blocker is the **mandatory pre-existing winning ShareBalance keyed
to the caller's address** on a resolved EventMarket. All 37 Events ended by 2025-08-28; v2
`place_*` rejects expired Events; creation and resolution are admin/resolver-gated; the share is
an internal dynamic field with no transfer/purchase/market path; and non-holder simulation reverts
at `dynamic_field`. Thus a permissionless operator with the $500 ETH treasury cannot execute;
expected net now = **$0**, max for operator = **$0**, min capital = **$0** (gas-only abort). What
would flip the verdict: a permissionless new Event/Market creation or share-transfer path (none),
a holder-authorized claim agreement (third-party key dependency, not permissionless and legal risk
dominates), or control of an existing winner key (not available).

## 11. Evidence index

- `evidence/package_check.json` — package versions (v1/v2 only), v2 digest, live disassembly,
  UpgradeCap; confirms dossier disassembly identical.
- `evidence/events_at_pin.json` — all 37 Event objects at checkpoint 359550000 via GraphQL
  `multiGetObjects` with `atCheckpoint`.
- `evidence/markets_at_pin.json` — all 16 resolved EventMarket objects at checkpoint 359550000.
- `evidence/pool.json` — core SuiMarket object at pin.
- `evidence/sim_positive_84c4_presidential.json` — fresh positive simulation.
- `evidence/sim_control_84c4_own_zero.json` — own zero-pool Event failure control.
- `evidence/sim_positive_5928_league.json` — second positive simulation.
- `evidence/sim_negative_5928_no_share_mk275.json` — non-holder negative control.
- `evidence/prices.json` — CoinGecko SUI/ETH/BTC at state check time.
- `evidence/calculations.json` — all arithmetic and reconciliation numbers.
- `evidence/README.md` — commands/pin mapping.
- **UNVERIFIED (non-blocking):** exact Wormhole/CEX bridge contract addresses and live quote for
  SUI↔ETH repatriation; not needed because no permissionless extraction exists. No API keys or
  key-bearing URLs are stored.
