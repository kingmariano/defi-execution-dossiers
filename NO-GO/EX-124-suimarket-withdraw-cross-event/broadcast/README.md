# EX-124 SuiMarket — broadcast package (NO-GO, guarded)

**STOP: this finding is NO-GO for a permissionless operator.** `withdraw_win_event` is missing an
Event↔EventMarket binding, but the caller must already own a winning `ShareBalance` dynamic field
keyed to its own address. There is no purchase/transfer/mint path for such a share after all events
ended (latest end_date 2025-08-28) and creation/resolution is admin/resolver-gated.

Files:
- `submit.py` — read-only **default dry-run**: reads live objects from Sui GraphQL and runs
  `simulateTransaction` for the exact call. No keys, no signing, no sending.
- `run.sh` — wrapper; `./run.sh` = dry-run, `./run.sh broadcast` refuses unless explicitly confirmed.
- `tx.json` — unsigned Sui ProgrammableTransaction JSON template for the presidential-Event /
  $2.75-market call (sender must be replaced with the real winner address who owns shares).

## Exact commands (env var names only)

Dry-run reproducing the third-party winner (positive audit proof, **not our key**):
```bash
SUI_SENDER=0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08 \
  ./run.sh dry-run presidential
```
Expected: status `SUCCESS`, SUI balance change `+59,398,910,672 MIST` (59.398910672 SUI; 60 shares × 1 SUI × 99% after 1% fee, less gas), `ShareBalanceChanged yes_balance=0`.

Negative control — a holder of a *different* market (not this one):
```bash
SUI_SENDER=0x5928323e5d32fcbe3202ca315d47d56d601129603750d8094ba36b68d4605c0e \
  ./run.sh dry-run presidential
```
Expected: `FAILURE` from `0x2::dynamic_field::borrow_child_object_mut` abort code 1.

Own-zero-event control (same market, zero-pool event 0x2ae3…):
```bash
SUI_SENDER=0x84c4a2afc88699542db49756413d3e5aca88b547d8d67b64f4f80735c53d3b08 \
  python3 submit.py --preset own_zero --sender "$SUI_SENDER"
```
Expected: `FAILURE` from `0x2::balance::split` abort code 2.

## Broadcast guard

`--broadcast` requires `CONFIRM_BROADCAST=YES` and `SUI_PRIVATE_KEY` in env and deliberately aborts
with instructions because this package is NO-GO. To submit manually with a Sui CLI wallet that
controls the winner address:
```bash
sui client call \
  --package 0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3 \
  --module suimarket --function withdraw_win_event --type-args 0x2::sui::SUI \
  --args 0xab29c18b0aedff95ba2f1b59ca32e3d43df8b2275d97331cf8b65fe843cede14 \
         0xec83e443c4925fc378edf125d5b5109e3558cfe29ae791150a7c9b07f38ace7b \
         0x61aaac810a554817fa944f24c310a232a5f6e6a5643c837a814a4a1909b6a2aa \
         0x6 --gas-budget 500000000
```
No private key or key-bearing URL is stored in this package. Sui has no private mempool in the EVM
sense; submit directly through your own full node or the gRPC endpoint and keep one atomic PTB.
Explorer: `https://suiscan.xyz/mainnet/object/0xc40b481d4c65afa956fb92655bab1875af0b4eb2da1a426b1b487711291ce5a3`
Abort conditions: pool version != 2, market `is_yes` null, sender not owning winning ShareBalance,
`periodFinish`/state change, or any simulation failure.
Rollback/exit: none needed; no funds are locked. Gas at risk only ~0.0011 SUI.
