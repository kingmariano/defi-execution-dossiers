# SuiMarket — `withdraw_win_event` pays any resolved market's winning balance out of an arbitrary Event pool (missing Event↔EventMarket binding)

- Campaign target: `suimarket` (wave 20, agent 25, queue rank 1000, audit rank 1000)
- Track/category: `prediction-launchpad` / `Prediction Market`
- Chain: Sui mainnet; checkpoint **359137438** (2026-12-23T15:49:43Z); package v1 published 2024-10-07, upgraded v2 2024-11-04
- Verdict: **EXTRACTABLE** (confidence **HIGH**)
- Dossier path: `extractables/suimarket-withdraw-cross-event.md`
- PoC / evidence: `research/campaigns/remaining-defi-categories/waves/wave_20/work/suimarket/`
  (`dev_inspect_holder_84c4_presidential_event.txt`, `dev_inspect_holder_84c4_own_event_control.txt`,
  `dev_inspect_holder_5928_league_event.txt`, `suimarket_v2.dis`, `resolved_shares.json`)
- Address set: `research/campaigns/remaining-defi-categories/addresses/suimarket.json`

## 1. Protocol and address discovery

SuiMarket is a Sui binary prediction market with an on-chain CLOB. The DefiLlama adapter reads every
`Event<COIN>` shared object of package `0xb61e324fa43746f5c24b2db3362afb382b644b32bce39a53f1f796a0109828e0::suimarket`
and sums `total_base_coin`.

Discovered by mainnet trace (no prefetch existed):
- Publisher/deployer EOA: `0xa4b98171021e70f50bb6265c1991560500b9889379a6df0232e837bc33930ff9`
  (also `SuiMarket.admin` and `SuiMarket.resolver`; `UpgradeCap` owner).
- Package v1 `0xb61e324fa43746f5c24b2db3362afb382b644b32bce39a53f1f796a0109828e0` created in
  tx `CizFdjpssV3vps9qgQHDouav8dNd9zaKpesrUmgQWvt2` (2024-10-07T16:42:32Z); modules `critbit`,
  `suimarket`.
- Package v2 `0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3` created by
  upgrade tx `7uwoxU87i7STwhjTt4CRHf9acUib6kz3Lz26Jrb9SzGA` (2024-11-04T16:03:55Z); adds
  `SuiMarket.version=2` gating and `Clock` end-date checks on order placement; `migrate` was called
  (SuiMarket.version=2).
- UpgradeCap `0xbbbc25e72862507cdbe868fc7ec03a8b8a71fa9faa24bc3e1898c2ea320de1a3`, owner
  AddressOwner `0xa4b9...`, policy 0 (compatible).
- Core shared `SuiMarket` object `0xab29c18b0aedff95ba2f1b59ca32e3d43df8b2275d97331cf8b65fe843cede14`
  (admin=resolver=`0xa4b9...`, withdraw_fee=100 bps, market_fee=50 bps, version=2).
- 37 `Event<0x2::sui::SUI>` shared objects (all `EventCreated` events, all base asset SUI) and 77
  `EventMarket<SUI>` shared objects. Current `total_base_coin` across all 37 Events = **425.793 SUI**,
  fees = 8.4027 SUI; 16 Events non-zero, 16 EventMarkets resolved (`is_yes` set), 61 unresolved.
  No factory/family besides this package; token `0x19b68...::suimarket::SUIMARKET` (publisher
  `0x38c0...`) is a separate token not used by adapter/protocol accounting.

## 2. Bug

`suimarket::withdraw_win_event<Ty0>` (v2 package, function index 20) accepts both a mutable `Event<Ty0>`
and a mutable `EventMarket<Ty0>` but **never verifies they belong to each other**, and never checks
`Event.event_market_win` / `Event.is_yes`:

Disassembly (module `suimarket` v2, `withdraw_win_event`):
1. checks `SuiMarket.version == 2`;
2. checks only `Option::is_some(EventMarket.is_yes)` on `Arg2` (the EventMarket);
3. reads `yes_balance` or `no_balance` of `tx_context::sender` from dynamic field
   `dynamic_field::borrow_mut(Arg2.id, sender)`;
4. reads `Arg1.token_per_share` and takes `balance = winning_balance * token_per_share` from
   **`Arg1.total_base_coin`**;
5. splits 100 bps into `Arg1.fee`, transfers the rest to sender, and decrements sender's winning
   balance in `Arg2`.

There is **no `EventMarket.event_id == object::id(Event)` check** and no check that `Arg1` is the
ended event resolved to that market. `Event` and `EventMarket` are independent shared objects; any
caller can pass an Event from a different event (same coin type `Ty0`) and be paid at the passed
Event's `token_per_share` from that other Event's `total_base_coin`.

This violates the coupled-state invariant `Event.total_base_coin(E) >= Σ outstanding winning
claims across EventMarket(s) whose event_id == E`. All 37 events use `token_per_share = 1e9`, so 1
winning share redeems 1 SUI (minus 1% withdraw fee) from whichever Event is passed.

## 3. Live state: zero-pool winners can drain funded Event pools

The 37 Events are in `work/suimarket/events_37.json`; every Event has `event_market_win = null` and
`is_yes = null` (the resolver never called `end_event` on any Event). 16 EventMarkets nevertheless
have `is_yes` set via `end_event_market`.

Critical live instance:
- Event `What price will SUI hit in November?` = `0x2ae32ea9e15cf45e3520048d285f525253938c176113c907a05c4f0dd387baed`
  has **`total_base_coin = 0`**, `fee = 187,000,000` (0.187 SUI), but four resolved markets carry
  **140 winning shares**:
  - `$2.5` market `0x97f5f5624f9ee29bc022a498076f417ba3ac4367f9be390a9a93a339a0c9431d` (`is_yes=true`):
    70 winning YES shares — holders `0x38c0...` 40, `0x2d7d...` 20, `0x0836...` 10.
  - `$2.75` market `0x61aaac810a554817fa944f24c310a232a5f6e6a5643c837a814a4a1909b6a2aa` (`is_yes=true`):
    **60 winning YES shares** held by `0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08`.
  - `$3.5` market `0xa1455c32fa29250ef1098b54ff344323f34b1aae5159007fd7bddbf896815f64` (`is_yes=true`):
    5 winning YES shares (1 holder).
  - `$4` market `0xac837842c2f175a08775212feb12740845c1537f50a580bad6a3356010ab7237` (`is_yes=false`):
    5 winning NO shares (1 holder).
  Total obligations to these winners = 140 SUI; own event pool = 0, so own-event withdrawal reverts
  with `balance::split` abort 2.

Funded victim Events include:
- `Presidential Election Winner 2024` `0xec83e443c4925fc378edf125d5b5109e3558cfe29ae791150a7c9b07f38ace7b`:
  `total_base_coin = 342,263,000,000` (342.263 SUI)
- `League of Legends: Worlds Winner 2024` `0x1f59bd05e8678555414f73c0bf7a7c59a732588e41d076d8a1f5787d2e0c856f`:
  40.8 SUI
- `The Price of SUI > $2.8 in October` `0xe114f3965c69f6a14ca3b238dc9664ee2aeea8a0bec1d916f9113e09f16c373a`:
  26.221 SUI
- `Ronaldo to score...` `0x66565e7dbbd1d24b16169157797c908578132b962a1ebd9461f7457f752dd43e`:
  4.3 SUI

## 4. Mainnet proof (read-only dev-inspect)

The Sui CLI 1.85.2 dev-inspect runs the deployed v2 bytecode against current mainnet state without
broadcast/signature.

Positive (zero-pool event winner, `0x84c4...`, 60 winning $2.75 shares):
```bash
sui client call --dev-inspect \
  --sender 0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08 \
  --package 0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3 \
  --module suimarket --function withdraw_win_event --type-args 0x2::sui::SUI \
  --args 0xab29c18b0aedff95ba2f1b59ca32e3d43df8b2275d97331cf8b65fe843cede14 \
         0xec83e443c4925fc378edf125d5b5109e3558cfe29ae791150a7c9b07f38ace7b \
         0x61aaac810a554817fa944f24c310a232a5f6e6a5643c837a814a4a1909b6a2aa \
         0x0000000000000000000000000000000000000000000000000000000000000006
```
Result: **success**; BalanceChange **+59,397,922,672 MIST = 59.398 SUI** to `0x84c4...`; emitted
`ShareBalanceChanged` with `yes_balance` decremented 60 → 0; victim Presidential Event pool
decremented by 60 SUI (1% fee 0.6 SUI to `Event.fee`).

Control (same sender, same market, own Event `0x2ae3...` with 0 pool):
- **failure** MoveAbort in `0x2::balance::split` instruction 10, abort code 2 — proves the payout came
  from the unrelated victim Event, not the sender's own event.

Second positive (different event, different market):
- sender `0x5928...` (10 winning YES shares on Trump market `0xc535...`, event Presidential) with
  League of Legends Event `0x1f59...` succeeds, **+9,897,922,663 MIST = 9.898 SUI**. Confirms the
  missing binding across any resolved market/event pair.

## 5. Economics and preconditions

- Per winning share: 1 SUI (`token_per_share = 1e9`) minus 1% withdraw fee = 0.99 SUI; gas on Sui is
  sub-cent. The zero-pool event has 140 winning shares → up to **138.6 SUI** (~$80 at SUI ~$0.58)
  directly drainable from the 425.793 SUI Event pools; e.g. the `0x84c4...` holder alone extracts
  59.4 SUI from the 342.263 SUI Presidential pool. Remaining Event pools remain exposed to other
  resolved-market winners.
- Precondition: the caller must already hold a winning balance on a resolved EventMarket. This is
  not purchasable at the pinned checkpoint because all Events have `end_date` in 2024–2025 and
  v2 `place_*` require `end_date > Clock.timestamp_ms` (and v1 package is blocked by
  `SuiMarket.version == 2`). The affected holders are ordinary unprivileged accounts who traded
  these markets; their own event claim is worthless/zero (or paid by another arbitrary pool), so
  cross-pool withdrawal is strictly profitable relative to the legitimate own-event payout. Because
  all 37 Events have `event_market_win = null`, even holders in funded events can redirect; the
  zero-pool holders are pure beneficiaries at victims' expense.
- Confidence HIGH: exact deployed Move bytecode examined, live mainnet dev-inspect success with
  numeric balance deltas plus own-event revert control; no admin role or off-chain metadata used.

## 6. Fix

Bind the payout to the event that owns the market and require resolution on that Event:
```move
assert!(option::is_some(&event.event_market_win), E_EVENT_NOT_ENDED);
assert!(*option::borrow(&event.event_market_win) == object::id(market), E_MARKET_MISMATCH);
assert!(market.event_id == object::id(event), E_EVENT_MISMATCH);
```
(or derive the Event reference from `event_market_win`, and use the event's recorded `is_yes`).
The v2 package already checks `EventMarket.event_id == Event.id` in `end_event_market`; the same
check was omitted from `withdraw_win_event`.
