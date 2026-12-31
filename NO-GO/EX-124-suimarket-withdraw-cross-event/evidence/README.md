# EX-124 evidence index and reproduction

- **Fresh pin used for every live read:** Sui checkpoint **359550000** (timestamp
  `2026-12-24T19:57:00.992Z`, digest `5jTb9wUCJV8YHDidrgLG3N8Q4GZTXSrSCX6wkCyx49d9`).
  Dossier pin for comparison: checkpoint 359137438 (`2026-12-23T15:49:43Z`).
- `package_check.json` — GraphQL `packageVersions`/`package(atCheckpoint)` shows only v1 and v2, v2
  digest, live module bytecode/disassembly, UpgradeCap; SHA-256 of live `suimarket` disassembly
  matches dossier `suimarket_v2.dis` (84,276 chars).
- `events_at_pin.json` — 37 Event objects via GraphQL `multiGetObjects` keys with
  `atCheckpoint: 359550000`; total pools 425.793 SUI; all 37 unchanged vs dossier.
- `markets_at_pin.json` — 16 resolved EventMarket objects at same checkpoint.
- `pool.json` — core SuiMarket object at checkpoint 359550000 (version=2, fees 100/50 bps).
- `sim_positive_84c4_presidential.json` — GraphQL `simulateTransaction` with sender
  `0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08`, Presidential Event, market
  `0x61aa…`; SUCCESS, +59,398,910,672 MIST, ShareBalanceChanged yes_balance 60→0.
- `sim_control_84c4_own_zero.json` — same sender/market against zero-pool own Event; FAILURE
  `balance::split` abort 2.
- `sim_positive_5928_league.json` — sender `0x5928…`, League Event, Trump market; SUCCESS
  +9,898,910,564 MIST.
- `sim_negative_5928_no_share_mk275.json` — sender `0x5928…` (holds shares only on another market)
  against `0x61aa…`; FAILURE `dynamic_field::borrow_child_object_mut` abort 1.
- `prices.json` — CoinGecko simple price response at check time (SUI $0.572571, ETH $1541.85,
  BTC $48399).
- `calculations.json` — exact arithmetic, thresholds, reconciliation numbers.

Reproduce from repo root (public GraphQL, no secrets):
```bash
SUI_SENDER=0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08 \
  python3 execution-campaign/reports/EX-124-suimarket-withdraw-cross-event/broadcast/submit.py --preset presidential --dry-run
SUI_SENDER=0x5928323e5d32fcbe3202ca315d47d56d601129603750d8094ba36b68d4605c0e \
  python3 execution-campaign/reports/EX-124-suimarket-withdraw-cross-event/broadcast/submit.py --preset presidential --dry-run
```
No private keys or key-bearing URLs are present. No transaction was signed or broadcast.
