# EX-05 evidence notes, arithmetic, negative controls, UNVERIFIED blockers

## Pinned/live reads

- Pinned height `27291157`, time `2026-12-22T00:23:17.317930714Z`, block id
  `CB515DB5FB327E9CDFCC89CEACA07D9CD9FF46A9008F5929FA098B8ECCAA9550`
  (`raw/block_pinned_27291157_rpc.json`).
- Live status at first capture: height `27291147`, time
  `2026-12-22T00:23:00.490571527Z` (`raw/rpc_status_live.json`).
- Later live check for script preflight: latest height `27292438`, time
  `2026-12-22T00:59:36.190611384Z`; node still app `v34.0.0-sec`,
  cosmos-sdk `v0.55.2-rc1-xion.1`, `current_plan: null`.
- Pinned bank supply `uxion = 214,525,998.683799 XION` (`raw/supply_pinned_27291157.json`).
- Pinned staking pool: bonded `50,978,905.316876 XION`, not bonded
  `12,760,158.012956 XION` (`raw/staking_pinned_27291157.json`).
- DefiLlama `xion-finance` TVL at check: `$20,708,328.87`; CoinGecko `xion-2`
  price `$0.096314` (capture 2026-12-22 ~00:53 UTC). `214,525,998.68 * 0.096314 =
  $20,661,728` (chain supply value, same order as dashboard).

## Difference vs dossier

| Item | Dossier | Live | Difference |
|---|---|---|---|
| Height | 27,245,994 | pin 27,291,157 | +45,163 blocks (~14–21 h) |
| app_version | v34.0.0-sec | v34.0.0-sec | unchanged |
| cosmos_sdk_version | v0.55.2-rc1-xion.1 | v0.55.2-rc1-xion.1 | unchanged |
| upgrade plan | null | null | unchanged |
| uxion supply | 214,491,507.034447 | 214,525,998.683799 | +34,491.649352 XION |
| bonded | 50,972,241.830367 | 50,978,905.316876 | +6,663.486509 XION |
| not bonded | 12,765,731.512962 | 12,760,158.012956 | -5,573.500006 XION |
| DefiLlama TVL | $18,219,631 | $20,708,328.87 | +$2,488,697.87 |
| `timeoutTimestamp.Before(blockTime)` in public v34.0.0 | present | present (`ante.go:215`; cosmos-sdk `sigverify.go:440`) | unchanged |
| `RemoveExpiredUnorderedNonces` inclusive range | present | present (`keeper.go:329`, `NewPrefixUntilPairRange(blkTime)`) | unchanged |

## Source-level proof

Fetched from public GitHub at tag `v34.0.0` (tag object `15af3e2a908f40ac517e90cebb39e6a83496a1d8`)
and `burnt-labs/cosmos-sdk` tag `v0.55.2-xion.1`:

- `x/abstractaccount/ante.go:215`: `if timeoutTimestamp.Before(blockTime) { ... }`
  (equality is accepted), then `TryAddUnorderedNonce` at line 242.
- `x/auth/ante/sigverify.go:440` in cosmos-sdk fork: identical `Before(blockTime)` check.
- `x/auth/keeper/keeper.go:329`: `RemoveExpiredUnorderedNonces` iterates
  `NewPrefixUntilPairRange[int64, []byte](blkTime)`, which includes key `timeout == blkTime`.
- `x/auth/module.go:102`: PreBlock calls `RemoveExpiredUnorderedNonces` when unordered enabled.
- `app/app.go:398`: `authkeeper.WithUnorderedTransactions(true)`.
- `go.mod:12`: `github.com/cosmos/cosmos-sdk => github.com/burnt-labs/cosmos-sdk v0.55.2-xion.1`.
- Fix commit `5fdbea28ca711963ffb11c10cdc575295ac014b4` (PR #746, 2026-12-11) changes
  the check to strict (`!timeoutTimestamp.After(blockTime)`) and moves the SDK replace
  to `v0.55.2-xion.2`; live chain still reports the pre-fix versions.

## Arithmetic / probability

- Timeout TTL max 10 minutes (fix commit message / source `DefaultMaxUnorderedTTL`).
- Observed block times have true ns precision (`...17.317930714Z`, `...00.490571527Z`,
  `...36.190611384Z`), not rounded to ms/s.
- For a random future timeout T, a given block matches only if its median precommit
  timestamp equals T to the nanosecond. Treating the ns field as uniform over 1e9,
  P ≈ 1e-9 per candidate block; ~357 blocks in the 10-minute max TTL → ~3.6e-7 per
  signed tx (higher only if a timeout has low-entropy trailing nanos). A timeout with
  `nanos=0` matches with probability ~0 because observed block times have nonzero nanos.
- CometBFT v0.40 validates block time as `MedianTime(block.LastCommit, state.LastValidators)`,
  with `block.Time > LastBlockTime`. An ordinary account cannot set validator precommit
  timestamps or influence the median; no permissionless on-chain action changes it.
- Economic value at risk (context only, not attacker profit): bank supply TVL ~$20.66M
  at $0.096314/XION. No identified signed unordered victim tx currently exists in
  evidence; no profit can be claimed without one.

## Independent negative controls

- Live preflight in `broadcast/replay_unordered_tx.py` aborts on wrong chain/build,
  non-unordered tx, expired or already-equal timeout, and missing `CONFIRM_BROADCAST=YES`.
- Dry-run test with an ephemeral key (not stored): sign produced 363-byte TxRaw with
  `unordered=True`, timeout `1797901292.123456789`; replay dry-run printed
  `timeout_minus_latest_ns=115932845405` and exited without broadcast.
- No natural equality event / replay tx observed in this session's live reads; absence
  of past replay is not proof of absence (chain-wide tx scan not performed).

## UNVERIFIED blockers

- The Go `TestUnorderedTxRejectedAtExactTimeout` PoC was **not independently rerun**
  in this session (blocker: building `v34.0.0` requires libc++ and the 96 MB
  `barretenberg-go` LFS static archive / Go toolchain; dossier log is copied at
  `poc/dossier_poc_test_v34.log`). Source-level verification above is independent and
  sufficient for the code path; the verdict does not depend on rerunning it.
- Live `v34.0.0-sec` build commit `eb5c959...` is not in the public repo; equivalence
  rests on GitHub annotated tag `v34.0.0` text ("public build of v34.0.0-sec
  (xion-mainnet-1)") plus matching live `cosmos_sdk_version` and `node_info` build deps.
- Bridge fee/time/minimum quotes not confirmed live (LiFi API returned 429 rate limit);
  no profit exists to repatriate regardless.
- Validator set / median-timestamp influence was not tested by attempting validator
  operations (privileged and out of scope).
