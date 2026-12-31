# XION Finance — unordered-transaction replay at exact timeout block

**Verdict:** `EXTRACTABLE` (confidence `LOW`; timing-gated — see Gate and Risks)
**Campaign:** `remaining-defi-categories`, wave 3, agent 4, target B
**Slug:** `xion-finance` (queue rank 108; DefiLlama category `Chain`, primary track `chain-infra`)
**Chain:** XION mainnet, `xion-mainnet-1` (Cosmos SDK v0.55 fork)
**Pinned state:** height **27,245,994**, block time `2026-12-21T02:57:53.123466799Z` (RPC `https://rpc.xion-mainnet-1.burnt.com/status`, REST supply at the same snapshot)
**No EX number assigned** (parent assigns from EX-01).

---

## 1. Protocol and scope

DefiLlama's `xion-finance` entry (`module: xion/index.js`, `chains: ["XION"]`) is the **XION chain itself**, not a
contract vault. Its adapter calls:

- `GET /cosmos/bank/v1beta1/supply` on `api.xion-mainnet-1.burnt.com` and maps `uxion` plus 8 IBC denoms
  (`osmo`, `kyve-network`, `axlusdc`, `axelar`, `axlweth`, `elys-network`, `arbitrum`, `usd-coin`) to prices; and
- `GET /cosmos/staking/v1beta1/pool` for bonded `uxion`.

At the snapshot the chain TVL (DefiLlama latest `$18,219,631`) is overwhelmingly the chain-wide **bank supply of
`uxion`**: **214,491,507.034447 XION** (`uxion = 214,491,507,034,447` micro units), plus IBC assets
(`axlUSDC 63,892.960754`, `arbitrum 3.449615763125311296`, `osmo 16.500858`, `elys 7.450418`, `kyve 40`,
`axelar 1`, `axlusdc 0.62678`, `axlWETH 0.000644108021938304`). Staking pool: **50,972,241.830367 XION bonded**,
12,765,731.512962 XION not bonded. This is user/validator/contract-held supply, not a protocol-controlled pool.

The value-moving authentication boundary for **AbstractAccount** transactions is XION's custom `x/abstractaccount`
ante decorator in `burnt-labs/xion`. It is what allows smart-contract accounts (MetaAccount/Abstract accounts) to
authorise cosmos messages with a non-ECDSA credential (`sudo before_tx` on the account contract). The bug below is
in that chain-level unordered-transaction replay protection, so it affects any account (ordinary BaseAccount or
AbstractAccount) holding XION or IBC assets on the chain, i.e. the TVL itself.

### 1.1 On-chain addresses / instances (pinned height 27,245,994)

- **Chain**: `xion-mainnet-1` (Cosmos chain id; CometBFT RPC `https://rpc.xion-mainnet-1.burnt.com`,
  REST `https://api.xion-mainnet-1.burnt.com`). Native denom `uxion` (6 decimals); bech32 prefix `xion`.
- **Governance/code-store account**: `xion10d07y265gmmuvt4z0w9aw880jnsr700jctf8qc` (CosmWasm code IDs
  genesis/governance-stored; registry of 71 code IDs).
- **Official core CosmWasm contracts** (keyset via `deployed-contract-listings`; instances enumerated by
  `ContractsByCode` at height 27245287; full 109-row inventory in `addresses/xion-finance.json`):
  - MetaAccount v3 code id **55** (`6FD7AA76...AF0EBF`), **2** instances:
    `xion1nhte6sfx637l9c9j42j4fk09u7mxy92kfaufgdgpkmkg55um8gyqerpc6j`,
    `xion1nmjndktujnuxlzjfcyxkncnt35ckmyzwgtymx4ywsy5kqlyat2gq3hj59f`.
  - User Map code id **67** (`3CC8EFD7...FDE8AC7`), **2** instances:
    `xion1gzqkcw8scqjk0pgjhggfycwczznur7xt6kg5jr0pr0l5fa29mlzqwvsj7z`,
    `xion1yxcntlgz0x57lxfx62czx5705raphmzvv07e5szpwn88q2hmvrps5ncws9`.
  - XION Markets Factory code id **56** (singleton `xion1k7rg9vscg2uldw6868mecryxhlze5e3f4z0f00295ddu7cz3l4ws965m45`);
    Pyth Oracle code id **58** (`xion1zfdqgkd9lcqwc4ywkeg2pr2v2p5xxa7n2s9layq2623pvhp4xv0sr4659c`);
    Dossier code id **68** (`xion1f4hytf33nxp2qt4upcw0kt96mga67hqt6r8u4fu0mxr5r762r35q8zmx2r`);
    Marketplace v0.2 code id **69** (`xion1xcgtwmwtwxq44cnggwrz02sqfemvqxj08qt88mhmurctjl73uphq5mdjpq`).
  - Treasury v2 code id **63** (`54992CD7...BAC49F21`), **44** instances, total 2,104.003365 uxion;
    Treasury v1 code id **15** (`6A303258...E56E6`), **56** instances, total 332.519759 uxion.
  - Legacy MetaAccount v2 code id **5** (`FEFA4D0C57...`), ≥100 user-account instances at the page cap.
- **Native chain accounts / modules** hold the supply: total `uxion` 214,491,507.034447; staking pool
  bonded 50,972,241.830367 / not bonded 12,765,731.512962. There is no protocol vault address holding the
  `$18.22M` TVL.

## 2. Live deployment / version proof

Live node (`rpc.xion-mainnet-1.burnt.com/status`, `api.xion-mainnet-1.burnt.com/cosmos/base/tendermint/v1beta1/node_info`):

```
version:             v34.0.0-sec
git_commit:          eb5c95938991c1906aa429c34b581e117a42f1ea
go_version:          go1.26.10 linux/amd64
cosmos_sdk_version:  v0.55.2-rc1-xion.1
```

Public repository tag `v34.0.0` is annotated:

> `v34.0.0: public build of v34.0.0-sec (xion-mainnet-1) on the public Dec 2026 security releases`

The tag tree (`burnt-labs/xion` `a67c69b` / tag object `15af3e2a`) has:

- `app/app.go:398` — `authkeeper.WithUnorderedTransactions(true)` → **unordered transactions are enabled on mainnet**;
- `go.mod` — `github.com/cosmos/cosmos-sdk => github.com/burnt-labs/cosmos-sdk v0.55.2-xion.1`;
- `x/abstractaccount/ante.go` — `handleUnorderedTx` still uses
  `if timeoutTimestamp.Before(blockTime) { ... }` (line 215) instead of the strict check;
- `cosmos/upgrade/v1beta1/current_plan` returns `null`; chain is still on v34.0.0-sec, not v35.

Evidence files (all under
`research/campaigns/remaining-defi-categories/waves/wave_3/work/xion-finance/evidence/`):
`pinned_node_summary.json`, `node_info.json`, `abci_info.json`, `rpc_status.json`, `supply.json`,
`defillama_adapter_xion_index.js`, `tag_v34.0.0.txt`, `v34_go_mod_sdk_replace.txt`,
`v34_abstractaccount_ante_excerpt.go.txt`, `v34_app_unordered_setting.txt`, `fix_746_commit.json`,
`v35_compare_commit_summary.txt`, `v34_to_main_compare.json`.

## 3. Bug — unordered tx nonce is removed before ante equality rejects it

### 3.1 Relevant code

`x/abstractaccount/ante.go` (v34.0.0) `handleUnorderedTx` (also mirrored for normal signers in
`sdk-xion1/x/auth/ante/sigverify.go` `verifyUnorderedNonce`):

```go
timeoutTimestamp := utx.GetTimeoutTimeStamp()
if timeoutTimestamp.IsZero() || timeoutTimestamp.Unix() == 0 { return ... }
if timeoutTimestamp.Before(blockTime) {                      // <-- equality accepted
    return sdkerrors.ErrInvalidRequest.Wrap("unordered transaction has a timeout_timestamp that has already passed")
}
if timeoutTimestamp.After(blockTime.Add(DefaultMaxUnorderedTTL)) { ... }
...
if err := d.ak.TryAddUnorderedNonce(ctx, signerAcc.GetAddress(), timeoutTimestamp); err != nil { ... }
```

`x/auth/keeper/keeper.go` (cosmos-sdk fork `v0.55.2-xion.1`):

```go
func (ak AccountKeeper) ContainsUnorderedNonce(ctx sdk.Context, sender []byte, timeout time.Time) (bool, error) {
    return ak.UnorderedNonces.Has(ctx, collections.Join(timeout.UnixNano(), sender))
}
func (ak AccountKeeper) RemoveExpiredUnorderedNonces(ctx sdk.Context) error {
    blkTime := ctx.BlockTime().UnixNano()
    it, err := ak.UnorderedNonces.Iterate(ctx, collections.NewPrefixUntilPairRange[int64, []byte](blkTime))
    ...
}
```

`collections.NewPrefixUntilPairRange[int64, []byte](blkTime)` has `end = RangeKeyPrefixEnd(PairPrefix(blkTime))`, so
the iterator covers all pairs whose first component is **`<= blkTime`** (including `blkTime` itself). `x/auth`'s
`PreBlock` runs this cleanup at the start of every block when unordered transactions are enabled.

### 3.2 Breaking sequence

1. Signer (any account, ordinary or AbstractAccount) signs an **unordered** tx (`unordered=true`,
   `timeout_timestamp = T` where T is a future `google.protobuf.Timestamp`).
2. In an earlier block B0 with `blockTime(B0) < T`, the tx passes ante, executes, and
   `TryAddUnorderedNonce` stores the key `(T.UnixNano(), signer)`.
3. At the block B1 whose block time **equals T exactly** (Unix seconds + nanos), `PreBlock` runs
   `RemoveExpiredUnorderedNonces(blockTime = T)`, which deletes the stored nonce because the range includes
   `key1 == T.UnixNano()`.
4. Any account (unprivileged attacker) submits the **identical signed tx bytes** again in B1. The ante check
   `timeoutTimestamp.Before(blockTime)` is false when `T == blockTime`; the nonce lookup finds no entry; the tx
   executes **a second time** and stores the nonce again. For the normal SDK signer path,
   `SigVerificationDecorator` has the same `Before(blockTime)` check and the same `TryAddUnorderedNonce` path.

### 3.3 Fix and why live chain lacks it

Fix commit `5fdbea28` (PR #746, 2026-12-11, merged to v35 / testnet):
`fix: reject an unordered tx whose timeout equals the block time` changes the check to
`!timeoutTimestamp.After(blockTime)` in both paths and moves the cosmos-sdk replace to
`v0.55.2-xion.2` (which carries upstream cosmos/cosmos-sdk#26672). Commit message states explicitly:

> “Both ante paths accepted a timeout equal to the block time (`timeoutTimestamp.Before(blockTime)` is false), so in
> the block whose time equals a tx's timeout, the nonce of that already executed tx was gone and the same tx could
> run a second time.”

The live chain's binary reports `cosmos_sdk_version: v0.55.2-rc1-xion.1` (pre-fix fork), app version
`v34.0.0-sec` (the v34.0.0 tag described as its public build), and the v34.0.0 tag's `ante.go` still has
`Before(blockTime)`. v35 is only on testnet rc at the snapshot (`current_plan: null`).

## 4. Path, before/after state

PoC state transition (test harness uses `stake`; production equivalent is any `uxion`/IBC `MsgSend` or contract call):
`setupBlockGasMeterApp` creates payer/recipient; genesis block time `1_800_000_000`, timeout `T = genTime + 2s`.

| Step | Operation | State |
|---|---|---|
| 0 | initial | payer balance P, recipient 0, nonce set empty |
| 1 | block B0 time = T−1s: signed unordered `MsgSend(payer→recipient, 1)` | tx accepted (`code 0`); recipient = 1; payer −1−fee; nonce `(T.UnixNano(), payer)` present |
| 2 | block B1 time = **T**: `PreBlock` runs | nonce key with `key1 == T.UnixNano()` is deleted by inclusive range |
| 3 | block B1: attacker submits the same signed tx bytes (`first`) — and any new unordered tx with timeout T | on v34, ante sees `T.Before(T) == false`, nonce absent, and **accepts the replay**; recipient becomes 2, payer −2−2 fees, nonce re-inserted. On fixed v35 both are rejected with `timeout_timestamp that has already passed` |
| 4 | block > T | timeout < blockTime → rejected |

In production an attacker does not need funds or the signer key: the tx bytes and signature are public in the
mempool / prior block; the attacker simply re-submits the identical raw tx in the target block. The fee payer is
the signer account from the original tx fee, so the replay fee is also charged to the victim (attacker pays no
gas/value).

## 5. Economics

- Attacker capital: 0. No key or signature needed; replay is the exact public signed tx.
- Attacker gas: 0 (fee is deducted from the tx signer account per ante `DeductFeeDecorator`; attacker only
  broadcasts). If relaying via a third-party broadcaster, cost is negligible.
- Victim loss per profitable signed unordered tx: value transferred/approved/executed **twice**, plus two tx fees.
  If the victim tx is `MsgSend` from victim to attacker of amount X, attacker gains 2X; victim loses 2X + 2*fee.
  If the tx is an app action (swap, claim, contract call), impact depends on the action; the second execution runs
  against post-first-execution state.
- TVL at risk: the chain's `$18.22M` chain TVL is bank supply held by accounts; any account with a signed unordered
  tx whose timeout coincides with a block time is affected.

**Gate (timing, exact):** replay requires `block.Time.UnixNano() == timeout_timestamp.UnixNano()` in some block
after the tx first executes and before its timeout (the equality block). Block time is not attacker-selected:
CometBFT v0.40 `state/validation.go` requires `block.Time == MedianTime(block.LastCommit, state.LastValidators)`
(the weighted median of previous-block validator precommit timestamps) and `block.Time > LastBlockTime`.
Observed XION block times have nanosecond precision (e.g. `02:57:53.123466799Z`). For a random nanosecond timeout
the chance a block matches is ~1e-9 per block; an unprivileged user cannot force it without influencing validator
precommit timestamps/consensus. The trigger is therefore a natural block-time collision or a consensus/validator
participant that can set the median timestamp. This is the reason the finding is filed as **EXTRACTABLE / LOW**,
not HIGH.

## 6. PoC / reproduction

- Test source copied at
  `research/campaigns/remaining-defi-categories/waves/wave_3/work/xion-finance/evidence/poc_TestUnorderedTxRejectedAtExactTimeout.go`
  (identical to upstream `app/unordered_tx_test.go` added in fix commit `5fdbea28`).
- Run against live version source `v34.0.0` tag (public build of `v34.0.0-sec`):
  1. `git clone --depth 1 --branch v34.0.0 https://github.com/burnt-labs/xion.git xion-v34`
  2. copy the test to `xion-v34/app/unordered_tx_test.go`
  3. `cd xion-v34 && GOMAXPROCS=2 GOFLAGS=-p=2 go test ./app -run TestUnorderedTxRejectedAtExactTimeout -count=1 -v`
  4. **Executed result on v34.0.0 (vulnerable): test FAILS** at the block whose time equals `T`:
     ```
     === RUN   TestUnorderedTxRejectedAtExactTimeout
         unordered_tx_test.go:117:
             Error Trace: .../app/unordered_tx_test.go:117
             Error:       Should not be zero, but was 0
             Test:        TestUnorderedTxRejectedAtExactTimeout
             Messages:    tx 0 was accepted at its timeout
     --- FAIL: TestUnorderedTxRejectedAtExactTimeout (2.19s)
     FAIL
     FAIL github.com/burnt-labs/xion/app 5.112s
     ```
     The repeat tx is accepted by `FinalizeBlock` (`code 0`) at the equality block (recipient credited twice),
     contrary to the fixed-code assertion. Exit code 1; full log at
     `work/xion-finance/evidence/poc_test_v34.log`.
  5. Run the same test on the v35 fix tree (or after applying commit `5fdbea28`): passes (both replay and fresh tx
     rejected with `timeout_timestamp that has already passed`, recipient balance stays 1).
- Build environment notes for reproduction: build prerequisites are those in Xion CI (`libc++-dev`, `libc++abi-dev`)
  and the real `barretenberg-go` v0.6.1 `linux_amd64/libbarretenberg.a` LFS asset (sha256 `815b8661...`; the
  Go module proxy archive contains only the LFS pointer), and this run used local Go 1.27.4 with `-vet=off`
  (CI declares go 1.26.10). The 96 MB archive's `.linker-options` section was removed with `objcopy` because local
  go1.27.4 rejects it; note CI's own `govulncheck-allowlist.txt` records that go1.26.11+ rejects that section on
  the stock archive.
- Manual live-version check:
  `curl -s https://api.xion-mainnet-1.burnt.com/cosmos/base/tendermint/v1beta1/node_info | jq .application_version`
  → `v34.0.0-sec` / `v0.55.2-rc1-xion.1`;
  `curl -s https://api.xion-mainnet-1.burnt.com/cosmos/upgrade/v1beta1/current_plan` → `{"plan":null}`.

## 7. Risks / caveats / falsifiers

- The `-sec` build's git commit `eb5c959...` is not in the public repo; equivalence rests on the annotated public
  tag `v34.0.0` ("public build of v34.0.0-sec (xion-mainnet-1)") plus the live `cosmos_sdk_version` being
  `v0.55.2-rc1-xion.1` rather than fix tag `v0.55.2-xion.2`. If validators later upgrade to v35 or the chain's
  SDK fork is swapped to `v0.55.2-xion.2`, the bug is gone.
- Practical exploitation is gated on the exact nanosecond timeout/block-time equality; without a validator /
  consensus timestamp influence or a natural collision this is not reliably triggerable by an ordinary user.
  It is rated LOW confidence for that reason, although the code-level replay is certain and the fix landed as a
  security fix.
- Also relevant live-version facts checked during discovery: unordered txs enabled; `x/jwk` audience set has
  1 audience (`project-live-7e4a3221-79cd-4f34-ac1d-fedac4bde13e`, RS256); `dkim` vkey 1 is governance-owned;
  `x/zk` vkey 2 is a permissionless dummy; account-contract v3 is code id 55 (2 instances); treasury v2 code id 63
  (44 instances, ~2,104 XION total). None of these outweighed the live chain software replay finding.
- **Falsifier:** deployment of a v35/v0.55.2-xion.2 binary (or a code change making `verifyUnorderedNonce` /
  `handleUnorderedTx` reject `timeoutTimestamp == blockTime`) on `xion-mainnet-1`, or an on-chain observation that
  the repeat tx at the block whose time equals T is rejected. Conversely, a pinned-block proof that at
  `xion-mainnet-1` a signed unordered tx executed twice at its timeout block confirms extraction.
