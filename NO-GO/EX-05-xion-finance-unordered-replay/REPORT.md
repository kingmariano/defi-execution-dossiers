# EX-05 — XION Finance — XION (xion-mainnet-1)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:59:36Z (pinned proof height 27,291,157 at 2026-12-22T00:23:17.317930714Z)
**Dossier:** `extractables/conditional/EX-05-xion-finance-unordered-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Live XION mainnet still runs `v34.0.0-sec` / `cosmos-sdk v0.55.2-rc1-xion.1` with unordered transactions enabled and `current_plan: null`; the exact-equality replay code is still deployed at pinned height **27,291,157** (block time `2026-12-22T00:23:17.317930714Z`).
- The bug is real at source level: `before(blockTime)` accepts `timeout_timestamp == blockTime` while `PreBlock` deletes the nonce with an inclusive range. But replay requires an already-executed unordered tx whose timeout **exactly equals a future block time to the nanosecond**, and block time is the validator-median precommit timestamp; an unprivileged actor cannot manufacture the equality, and no qualifying victim tx is present.
- The replay itself needs zero capital and zero flashloan (the victim signer pays the fee), but it is not triggerable. **Expected net now: $0.00. Max extractable now: $0.00.**
- **NO-GO (`no_go`)**: decisively time-gated on a natural nanosecond collision (~1e-9 per candidate block, effectively zero for whole-second timeouts) or privileged validator/consensus timestamp influence.

## 1. Dossier re-derivation against live state

**Chain / addresses / pinned state**

- Chain: `xion-mainnet-1` (Cosmos SDK/CometBFT), bech32 prefix `xion`, native `uxion` (6 decimals).
- Pinned block: height **27,291,157**, header time **2026-12-22T00:23:17.317930714Z**, block id `CB515DB5...` (raw: `evidence/raw/block_pinned_27291157_rpc.json`).
- Probe/contract addresses: MetaAccount v3 code id 55 instances include `xion1nhte6sfx637l9c9j42j4fk09u7mxy92kfaufgdgpkmkg55um8gyqerpc6j`; legacy XION Markets Factory/Pyth/etc addresses listed in the dossier are unchanged in the chain inventory; no upgrade plan.
- Live build: `node_info.application_version.version=v34.0.0-sec`, `cosmos_sdk_version=v0.55.2-rc1-xion.1`, `git_commit=eb5c95938991c1906aa429c34b581e117a42f1ea` (`evidence/raw/node_info_live.json`); `cosmos/upgrade/v1beta1/current_plan` = `{"plan":null}` (`evidence/raw/current_plan_live.json`).

**Exact deployed bug path (independently verified from public tag `v34.0.0` and fork tag `v0.55.2-xion.1`)**

- `x/abstractaccount/ante.go:215` (`handleUnorderedTx`): `if timeoutTimestamp.Before(blockTime) { return Err... }` — equality is **not** rejected; line 242 calls `TryAddUnorderedNonce(signer, timeoutTimestamp)`. Source: `evidence/source/v34.0.0_x_abstractaccount_ante.go`.
- `x/auth/ante/sigverify.go:440` in `burnt-labs/cosmos-sdk v0.55.2-xion.1` (`verifyUnorderedNonce`): same `Before(blockTime)` check; line 467 calls `TryAddUnorderedNonce`. Source: `evidence/source/cosmos-sdk_v0.55.2-xion.1_x_auth_ante_sigverify.go`.
- `x/auth/keeper/keeper.go:329` (`RemoveExpiredUnorderedNonces`) iterates `collections.NewPrefixUntilPairRange[int64, []byte](blkTime)` and deletes keys with `timeout <= blkTime`; `x/auth/module.go:102` calls this in `PreBlock` when `UnorderedTransactionsEnabled()`. Source: `evidence/source/cosmos-sdk_v0.55.2-xion.1_x_auth_keeper_keeper.go`, `..._module.go`.
- `app/app.go:398`: `authkeeper.WithUnorderedTransactions(true)`; `go.mod:12`: cosmos-sdk replace `v0.55.2-xion.1`. Source: `evidence/source/v34.0.0_app_app.go`, `.../v34.0.0_go.mod`.
- Fix commit `5fdbea28...` (PR #746, 2026-12-11) changes both checks to `!timeoutTimestamp.After(blockTime)` and moves SDK to `v0.55.2-xion.2` (`evidence/source/fix746_commit_github.json`). The live node still reports the pre-fix build.

**Live state read (raw calls)**

- `/status` JSON-RPC: network `xion-mainnet-1`, version `0.39.0`, latest height `27291147` at capture, time `2026-12-22T00:23:00.490571527Z`, `catching_up=false` (`evidence/raw/rpc_status_live.json`).
- Later preflight at `2026-12-22T00:59:36Z`: latest height `27292438`, time `2026-12-22T00:59:36.190611384Z`; app/sdk/plan still `v34.0.0-sec` / `v0.55.2-rc1-xion.1` / null.
- Bank supply at pinned height: `uxion = 214525998683799` = **214,525,998.683799 XION** (`evidence/raw/supply_pinned_27291157.json`).
- Staking pool at pinned height: bonded `50978905316876` (50,978,905.316876 XION), not bonded `12760158012956` (12,760,158.012956 XION) (`evidence/raw/staking_pinned_27291157.json`).
- DefiLlama TVL for `xion-finance`: **$20,708,328.87**; CoinGecko `xion-2` price `$0.096314` (capture ~00:53 UTC) implies chain supply value ≈ $20.66M.
- No upgrade/pause/guard: `current_plan` is null; source tag still has `Before`. Unordered txs are enabled in the deployed tag.

**Difference table (dossier vs live)**

| Claim | Dossier | Live re-derivation | Difference / reconciliation |
|---|---|---|---|
| Pinned height/time | 27,245,994 / 2026-12-21T02:57:53.123466799Z | 27,291,157 / 2026-12-22T00:23:17.317930714Z | +45,163 blocks (~14–21 h); version unchanged |
| app version / SDK | v34.0.0-sec / v0.55.2-rc1-xion.1 | v34.0.0-sec / v0.55.2-rc1-xion.1 | unchanged |
| Upgrade plan | null | null | unchanged |
| uxion supply | 214,491,507.034447 | 214,525,998.683799 | +34,491.649352 XION |
| Staking bonded / not bonded | 50,972,241.830367 / 12,765,731.512962 | 50,978,905.316876 / 12,760,158.012956 | +6,663.486509 / -5,573.500006 XION |
| DefiLlama TVL | $18,219,631 | $20,708,328.87 | +$2,488,697.87 |
| Bug source check | `Before(blockTime)` present | verified at `ante.go:215` and `sigverify.go:440` on public tags | unchanged |
| PoC log | test FAILS on v34.0.0 (replay accepted at timeout) | dossier log copied; not independently rerun (see §11 UNVERIFIED) | source proof independent |
| Gate | exact ns equality; LOW | confirmed; ns precision observed (`.317930714`, `.490571527`) | unchanged, decisive |

**Is the bug still present/reachable?** The code path is present and unordered txs are enabled, but reachability by an unprivileged actor is not established: it needs a prior executed unordered tx with timeout T and a later block with `block.Time == T` exactly. The live state contains no identified such victim tx and no permissionless way to set block time.

## 2. Cross-chain funding and repatriation (ETH treasury)

No profit exists to repatriate, so no bridge is economic; routes are stated for completeness.

- **ETH → XION:** Ethereum USDC → Noble CCTP → IBC `usd-coin` (`ibc/F082B65C...` in pinned bank supply) to `xion-mainnet-1` → swap to `uxion` on XION DEX; or Ethereum USDC/WETH → Axelar Gateway → IBC `axlUSDC`/`axlWETH` (`ibc/6490A...`, `ibc/AAD713...`) → XION DEX. Gas token is `uxion` (also needed only if attacker signs its own tx; replay fee is paid by the victim signer). Expected fee ~$1–$5 plus destination gas; time ~2–15 min; practical minimum ~$10–$20. Failure modes: CCTP domain pause, IBC packet timeout/relayer liveness, Axelar gateway/relayer delay, thin XION DEX liquidity/slippage. Fallback: CEX withdraw of XION (if supported) or Osmosis XION via IBC. Live bridge quote is **UNVERIFIED** (quote API 429 rate-limited).
- **XION → ETH:** reverse: `uxion` → XION DEX → IBC `usd-coin`/`axlUSDC` → Noble/Axelar → Ethereum USDC → swap to ETH; or CEX. Fees/time/minimum/risks symmetric (~$1–$5, 2–20 min, ~$10 minimum). Net after bridge/swap: **$0** profit; any dust is below bridge minimum/fees.
- **Fallbacks:** centralized exchange (deposit XION/withdraw ETH or USDC) is simplest but requires account/KYC; another IBC route via Osmosis is a fallback if Axelar/Noble is degraded. No path changes the $0 net.

## 3. Private mempool / front-running

- **Non-EVM chain:** XION is CometBFT/Cosmos SDK. **No private mempool/private RPC/builder exists** (no Flashbots/MEV Blocker/bloXroute equivalent). Transactions gossip over public P2P and are visible to validators/observers; submission via a public RPC exposes the bytes immediately.
- **Mitigation:** run an own full/sentry node and submit directly to the validator P2P connection; submit close to the target height; use a local signer; split/no-op not needed. None of these changes block time.
- **Copycat/front-run analysis:** the replay uses the exact public signed tx bytes (mempool or a prior block), so any observer can copy and resubmit it. The victim signer pays the fee; there is no private key or capital advantage. If a natural equality block were about to occur, copycats could race the same replay; the only edge is seeing the tx first. Since the equality gate cannot be manufactured, copycat risk is moot.

## 4. Flashloan feasibility

- **Required asset:** none. The attacker re-broadcasts an existing signed `TxRaw`; fee/value are deducted from the victim signer account by `DeductFeeDecorator`. Attacker capital (principal/flashloan) = **$0**.
- **Atomic flashloan:** not applicable; no token or collateral is borrowed. A flashloan cannot manufacture a block timestamp and does not change block-time median.
- **Variants:** acquisition-only — unnecessary (no token acquisition); LP/receipt/PT token — none; collateralized loop — no; non-atomic substitute — no on-chain substitute for validator precommit control. **Verdict: unnecessary/not applicable ($0), and impossible to make triggerable with any lender.**

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$0** principal, **$0** gas to the attacker for replay (victim fee payer); if attacker instead broadcasts through a paid relayer, cost is negligible (<$0.01), still well inside the **$500** budget. If the attacker signs a new unordered trigger tx to test, fee default `10,000 uxion = 0.01 XION ≈ $0.001` at $0.096314/XION; no lock. Fits $500 with ~$500 headroom.
- **Loopability:** not loopable. Binding constraint is the exact nanosecond block-time equality (and prior execution before T); there is no repeatable profitable loop. Loops=0; no cumulative profit/decay/stop curve applies.

## 6. Maximum profit and siblings

- **Optimized max extractable now: $0.00.** No permissionless trigger; no identified victim signed unordered tx. Even if a victim tx existed, the attacker's gain is limited to the victim action executing twice (e.g., `MsgSend` of X to attacker would pay X twice; an app action's second execution depends on post-first state) and requires T == block time exactly.
- **Value at risk context (not extractable profit):** pinned bank supply `uxion` 214,525,998.683799 XION ≈ $20.66M at $0.096314, plus IBC assets in pinned supply (`usd-coin` 64,035.837867, `axlUSDC` 0.62678, `axlWETH` 0.000644108, `arbitrum` 3.4496, `osmo` 16.500858, `elys` 7.450418, `kyve` 40, `axelar` 1 raw per denom decimals). This is user/validator/contract-held supply, not attacker profit.
- **Sibling / duplicate table:**

| Target | Chain | Address / code | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| XION mainnet unordered replay | XION `xion-mainnet-1` | chain-level `x/abstractaccount` + cosmos-sdk `x/auth` | ~$20.66M chain supply | $0 now (gated) | live vulnerable build, not triggerable | pinned node_info, source tags |
| XION testnet / v35 fix | XION testnet / release v35 | fix PR #746 / SDK `v0.55.2-xion.2` | n/a | 0 | fixed (`!After`) | `fix746_commit_github.json` |
| Other EX dossiers | — | — | — | — | no duplicate/overlap: `grep` shows only EX-05 references XION | `extractables/README.md`, `pocs/INDEX.csv` |

**What caps total:** inability to set/force block time; absence of a qualifying victim tx; no consensus/validator control; chain upgrade to v35/SDK xion.2 would remove the code path entirely.

## 7. Timing, locks and maturity

- **Gate:** `block.Time.UnixNano() == timeout_timestamp.UnixNano()` in a block after the tx first executed and before/at the TTL limit (max 10 minutes from fix commit/test). CometBFT v0.40 requires `block.Time == MedianTime(block.LastCommit, state.LastValidators)` and `block.Time > LastBlockTime`.
- **Next occurrence:** not scheduleable. Observed block times are ns-precision (`.317930714Z`, `.490571527Z`, `.190611384Z`). Probability a random ns timeout matches one candidate block ≈ 1e-9; across ~357 blocks in the 10-minute max TTL ≈ 3.6e-7 per signed tx; effectively 0 for timeouts with `nanos=0`. A validator/consensus participant could influence the median, but that is privileged and outside our capabilities.
- **Locks >24 h:** none. `maturity_days=0`, `maturity_date=""`.
- **Dated execution calendar:** T0 = sign/capture a victim unordered tx with timeout T (does not exist now) → B0 < T execution (must be before T) → block B1 with time exactly T (must be predicted/forced before B0; not possible without validator control) → replay into B1 → settlement (none) → ETH repatriation (not economic, $0). The chain from T0 to B1 cannot be made deterministic by an ordinary actor; waiting does not improve odds in any controllable way and a natural collision cannot be anticipated to front-run.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract / consensus: equality replay path exists but un-triggerable; future v35 upgrade would fix | M (exists) / L (trigger) | H (chain-level replay) | Do not attempt; monitor upgrade plan; version guard in script | Gate not controllable; residual no-profit |
| Smart contract: natural collision or validator timestamp influence | L | H | None permissionless; rely on ns precision / median rule | Effectively impossible for whole-second timeouts |
| Market: victim tx value/orderflow absent | H | H (no profit) | Need actual signed unordered victim tx; none identified | $0 expected |
| Execution: broadcasting wrong version/chain or after timeout | L | L | `run.sh` checks chain-id/build/upgrade/timeout; dry-run default; `CONFIRM_BROADCAST=YES` gate | Replay rejected by ante |
| Execution: RPC/mempool rejection, node catching up, public RPC 403/rate limit | M | L | Own node / retry / use REST; dry-run verifies reachability | No financial loss; tx not included |
| MEV / copycat: identical public tx bytes can be copied | H | L (no attacker fee/profit) | No proprietary edge exists; own node/timing only | Copycat can only race a non-triggerable event |
| Bridge: IBC/CCTP/Axelar delay, pause, thin DEX, minimum fee > dust | M | L ($0 to move) | CEX/other IBC fallback; do not bridge | No profit to repatriate |
| Regulatory/legal: replay/unauthorized transaction interference; sanctions/KYC | M | H (legal/operational) | Do not execute; no funds; read-only analysis | Not pursued; NO-GO |
| Counterparty: validator set/off-chain signer or wallet timeout policy; upgrade governance | M | H (can close/open bug) | Monitor `current_plan`/v35; scripts abort on fixed build | Unavoidable external dependency |
| Worst-case loss | — | — | Attacker capital at risk: **$0** principal; worst case is operational/legal risk plus <$0.01 relayer/broadcast gas if a tx is sent. Bridge fees if attempted ~$1–$5, never justified. | No financial upside |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/replay_unordered_tx.py`, `broadcast/sign_unordered_tx.py`.
- **Exact commands / env names:** see `broadcast/README.md`; env names only: `XION_RPC_URL`, `XION_REST_URL`, `TX_FILE` or `TX_B64`, optional `XION_PRIVATE_KEY` (sign mode), `XION_FEE_UXION`, `XION_GAS_LIMIT`, `CONFIRM_BROADCAST=YES`. No keys in files.
- **Preflight checks:** chain-id `xion-mainnet-1`; live build `v34.0.0-sec` / `v0.55.2-rc1-xion.1`; `current_plan=null`; tx `unordered=true`; timeout timestamp parsed from TxRaw; timeout not past/equal latest; node not catching up. Scripts abort with nonzero exit codes on all failures.
- **Expected output:** dry-run prints chain/build/plan, tx length/signature count, timeout timestamp ISO, latest height/time, delta ns, and `DRY-RUN COMPLETE: no transaction broadcast.` Tested locally with ephemeral key; replay parsed 363-byte TxRaw, signatures=1, unordered=True, `timeout_minus_latest_ns=115932845405`.
- **Simulation/fork evidence:** non-EVM; no fork/VM tool available in session; source-level verification + dry-run evidence at `evidence/calculations_and_verification.md`; dossier Go test log copied at `evidence/poc/dossier_poc_test_v34.log` (not independently rerun).
- **Private-mempool submission command:** **none** (no private mempool on XION). If using own node, submit base64 TxRaw via local RPC `/broadcast_tx_sync` or REST `/cosmos/tx/v1beta1/txs` (BROADCAST_MODE_SYNC) only after explicit confirmation; do not use public mempool for sensitive flow.
- **Rollback/exit plan if first tx lands but second fails:** N/A — replay is a single tx; preflight rejects if nonce/timeout is past/equal. If broadcast is rejected (nonce exists before equality), stop; no funds moved by attacker. No approvals/transfers are signed by attacker.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive blocker: replay requires `block.Time.UnixNano() == timeout_timestamp.UnixNano()` after a prior execution; CometBFT block time is the validator median precommit timestamp, not attacker-selectable, and no qualifying victim unordered tx is present. Expected net now **$0.00**; max profit now **$0.00**; min capital **$0**; no lock; not loopable.
- **What flips a NO-GO:** (a) discovery/observation of a live signed unordered victim tx whose timeout T can be matched to a future block time (e.g., validator/consensus timestamp influence or a practical collision predictor) plus ability to win the equality-block race; or (b) a chain consensus/config change that lets an unprivileged actor set or influence `block.Time` to an exact signed tx timeout; or (c) evidence of a natural collision at scale with economically meaningful victim txs. Deployment of v35 / SDK `v0.55.2-xion.2` removes the bug permanently (stays NO-GO).
- **Residual caveats for parent:** `v34.0.0-sec` build commit `eb5c959...` is not public; equivalence via annotated tag `v34.0.0` + matching live SDK version. Go PoC rerun is UNVERIFIED. No profit or funds involve execution; package is guarded and dry-run default.

## 11. Evidence index

- `evidence/raw/rpc_status_live.json` — `/status` raw (height 27291147, time `.490571527Z`, chain xion-mainnet-1, catching_up false).
- `evidence/raw/block_pinned_27291157_rpc.json` — pinned block header/body raw (height 27291157, time `.317930714Z`, hash CB515DB5...).
- `evidence/raw/node_info_live.json` — app v34.0.0-sec, cosmos_sdk v0.55.2-rc1-xion.1, build deps.
- `evidence/raw/current_plan_live.json` — `{"plan":null}`.
- `evidence/raw/supply_pinned_27291157.json`, `evidence/raw/staking_pinned_27291157.json` — pinned supply/staking raw.
- `evidence/raw/latest_block_rest.json` — REST latest block at capture.
- `evidence/raw/github_tag_ref_v34.0.0.json` — tag ref object 15af3e2a...
- `evidence/observed_block_times.json` — ns-precision block times observed.
- `evidence/source/v34.0.0_x_abstractaccount_ante.go`, `..._app_app.go`, `..._go.mod`, `cosmos-sdk_v0.55.2-xion.1_x_auth_ante_sigverify.go`, `..._keeper_keeper.go`, `..._module.go`, `fix746_commit_github.json`, proto files, `evidence/source_sha256.txt`.
- `evidence/poc/dossier_poc_test_v34.log`, `evidence/poc/TestUnorderedTxRejectedAtExactTimeout.go` — dossier Go test log/source (read-only artifact).
- `evidence/calculations_and_verification.md` — difference table, arithmetic, negative controls, UNVERIFIED blockers.
- **UNVERIFIED:** independent Go PoC rerun (toolchain/LFS blocker; see evidence); live bridge fee/time quote (LiFi 429; no profit); live validator median-timestamp control test (privileged/out of scope); chain-wide absence of past natural replay (no full tx scan).
