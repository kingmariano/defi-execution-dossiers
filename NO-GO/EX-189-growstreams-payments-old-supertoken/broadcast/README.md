# EX-189 broadcast package — GrowStreams Payments old gVARA SuperToken (Vara Network)

**Verdict: NO-GO** · Category `no_go` · Expected on-chain net ~74.715 VARA (~$0.025) · min capital ~$0.00076 · one-shot, not loopable.

This package is a guarded, auditable execution kit for a **below-threshold** finding ($0.025 << $5). Default mode is read-only `--dry-run`; broadcast requires explicit env confirmations and keys from env only.

## Files
- `exploit.py` — preflight + `gear_calculateReplyForHandle` simulations; optional two-message broadcast path (requires `substrate-interface`).
- `payloads.json` — static program ids, payload spec, expected replies, economics.
- `run.sh` — default `--dry-run`; `--broadcast` enforces gates.
- `submit.sh` — explicit broadcast wrapper calling `run.sh --broadcast`.

## Addresses (Vara ActorId / code_id at pinned block)
| Role | ActorId | code_id |
|---|---|---|
| Old StreamCore (public `CreateStream`) | `0xfbd656f8082749bc4d8949718d539b5affd76f3004857f889d73fba61013cfe4` | `0xd65c7f3d3ca8320d426c8de0fe75aed9102227bc31bfaa70df6aa1bc2155875a` |
| Old gVARA SuperToken (holds 76 free / 1 frozen = 75 VARA spendable) | `0x71de1ef1f4dec1a4fe862aa6c92747c8499bbf1af128625749027392709f4a72` | `0xd275fb3d1c64c7dcbe50fd33dcc12f1aea318c1f190a4f80d5b60635755a26e0` |
| wVARA token passed to StreamCore | `0xf5e9cb1d1e46b0cda6578dd1684b30f281a45dfaa390e4945b7bfc8ab3e27f3d` | `0xb7780e50e655269359f3caa956f49a9abcfba434c88b07936de5cca3657bb6ba` |
| Inflated admin account (reference control) | `0x868111d85b4c429dbf5f2d54111c580cd9bc12a53ac377760d89bfe2813e7410` | account |

Explorer: `https://subscan.io/vara/` (search ActorId/program or extrinsic hash; `https://explorer.vara.network/` fallback). Do not paste key-bearing RPC URLs anywhere.

## Dry-run (default, no keys)
```bash
cd execution-campaign/reports/EX-189-growstreams-payments-old-supertoken/broadcast
./run.sh --dry-run
# or: python3 exploit.py --dry-run
```
Optional env: `VARA_RPC_URL` (default public `https://rpc.vara.network`; no keys in URL). Requires Python 3 + `pip install substrate-interface`.

Expected output (fresh pin example):
```
EX-189 preflight: finalized_block=... head=0x...
  code ids match dossier for old SuperToken and old StreamCore
  supertoken free=76.000000 VARA frozen=1.000000 spendable=75.000000 VARA
  IsPaused=00
  GetSuperToken(wVARA)=0171de1ef1f4dec1a4fe862aa6c92747c8499bbf1af128625749027392709f4a72
  IsFlowController(old StreamCore)=01
  sim CreateStream(A->B): 0400000000000000
  sim UpdateFlow(from controller): 00
  sim UnwrapNative(75 VARA) from inflated admin: 00
  control UnwrapNative from zero-balance A: 014c...InsufficientBalance
DRY-RUN OK ... verdict NO-GO.
```
No transaction is signed or broadcast in dry-run.

## Broadcast (only if user explicitly overrides the NO-GO)
```bash
export CONFIRM_BROADCAST=I_UNDERSTAND_SEND_VARA_TX
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5_USD
export PRIVATE_KEY=<sender A 32-byte hex seed>           # env only; never on CLI/history
export RECEIVER_PRIVATE_KEY=<receiver B 32-byte hex seed> # env only
export VARA_RPC_URL=wss://rpc.vara.network               # optional secure endpoint
./submit.sh
```
Key handling: keys are read only from `PRIVATE_KEY` / `RECEIVER_PRIVATE_KEY`; they are never printed, logged or written. Both accounts need existential deposit (1 VARA each) plus ~0.285 VARA combined fee; A sends `Gear.send_message(CreateStream)`, then after ≥1 s/next block B sends `Gear.send_message(UnwrapNative(75 VARA))`. Recommended funding is native VARA on each account (no bridge needed on Vara); if funding from ETH treasury, fixed bridge/CEX costs exceed the $0.025 gross.

## Abort / preflight conditions (script enforces)
- Chain/block unexpected, or RPC unavailable → revert.
- Old SuperToken/StreamCore `code_id` changed or `IsPaused != 00` → abort.
- Old SuperToken free-frozen spendable `< 75 VARA` (already drained) or `frozen != 1 VARA` → abort.
- `GetSuperToken(wVARA)` not `0x71de...`, or old StreamCore not flow controller → abort.
- `CreateStream` / `UpdateFlow` / `UnwrapNative` simulation not expected success, or zero-balance control succeeds → abort.
- In broadcast: missing `CONFIRM_BROADCAST` / `ACKNOWLEDGE_NO_GO` / either key → abort before sending.
- Between steps: if program spendable drops below 75 VARA, do not send step 2.

## Ordering / private mempool
Vara has no Flashbots-style private relay; extrinsics enter the public Substrate transaction pool (validators order by fee/weight). Mitigation: value is $0.025 and gas ~0.285 VARA (~$0.000095); submit direct via a normal/own RPC right after a block and accept negligible front-run risk. Worst case loss if A's CreateStream lands but B's Unwrap is front-run: ~0.285 VARA gas (~$0.000095) plus 2 VARA ED remains in attacker accounts (recoverable/usable). Never submit with a key-bearing public RPC URL.

## Rollback / exit
- If step 1 succeeds and step 2 is delayed, flow keeps accruing to B (unbounded); anyone can race `UnwrapNative`, but only ~75 VARA is present. No approval or collateral to revoke.
- If broadcast path reverts, accounts retain their VARA ED and unspent balance (minus fee); no contracts are deployed.

## Why NO-GO despite live exploit
Gross 75 VARA = ~$0.025 at fresh VARA $0.0003336. Net on-chain after 2 messages ~$0.0249. Official Vara bridge VARA→Ethereum quote fee is ~2250 VARA (>30× gross); CEX withdrawal minimum/fee also exceeds the position. Result is far below the $5 GO threshold and cannot be economically repatriated to the ETH treasury. The bug is real and permissionless; what would flip the verdict is a >200× VARA price or a near-zero bridge/exit route plus >$5 contract balance.
