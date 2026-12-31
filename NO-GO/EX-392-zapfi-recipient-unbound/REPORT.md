# EX-392 — Zapfi — Arbitrum One (plus Base/Optimism/Ethereum patched siblings)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:47:31Z / Arbitrum 537948818, Base 77078364, Optimism 161503637, Ethereum 26741062
**Dossier:** `extractables/conditional/EX-392-zapfi-recipient-unbound.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The v1 code bug is **real** and was re-proven on a fork at the dossier block: a valid historical
  `withdrawWithChange` proof on Arbitrum v1 USDT `0xB3bE…15d1` pays `4.995 USDT` to whoever is put
  in `_recipient` (2/2 tests pass at block 370824330; attacker +4,995,000 units, victim 0, pool
  −5,000,000).
- **Live value now = $0.** Every Zapfi pool across Arbitrum, Base, Optimism and Ethereum has zero
  token/ETH balance; the only vulnerable deployments are the two Arbitrum v1 pools. v1 USDT is
  `isEmergencyMode=true` (withdrawals blocked, historical nullifier spent); v1 ETH is enabled but
  `nextIndex=0` (never funded).
- **Decisive blocker — victim-gated trigger, not permissionless.** The proof is a Groth16 witness
  over a depositor's note secret. No unspent live note exists and the trigger (a victim
  broadcasting valid withdrawal calldata) cannot be manufactured; depositing our own note only
  returns our own funds minus the 0.1% fee. There is no flashloan/LP/collateral loop that supplies
  a witness.
- Historical 5 USDT extraction is worth `$4.995` at most, and is no longer possible (pool empty,
  nullifier spent, emergency mode). If a future v1 pool receives funds, the minimum victim
  withdrawal for ≥$5 net after ~$0.13 gas is ≈5.14 USDT/ETH, but this is a competitive front-run,
  not a present asset.
- **Dossier error found:** the dossier said Ethereum had no code / deployer nonce 0. Live
  Ethereum has deployer nonce **9** and two **patched** pools at the same addresses
  (`0x12A9…`, `0xB3bE…`) with `recipientPublic` in the 5-signal verifier, plus a `RelayReceiver`;
  all balances/nextIndex are 0, so they add no extractable value. **NO-GO**.

## 1. Dossier re-derivation against live state

- **Pins (raw headers in `evidence/live_state_probe.json`, `evidence/rpc_raw_key_calls.json`):**
  - Arbitrum One (42161) block **537948818**, hash `0x8cf6d5756d990a2a7a14f51b69c78b5fb3350f9b2d7c8fdc526cbc6488129300`, ts 1798606036 = 2026-12-30T04:47:16Z.
  - Base (8453) block **77078364**, hash `0x8e0ab55ffb10baf6aa4f5d152994a7f8a69608e7eac52da4ee50eff0ef7a7d47`, ts 1798606048 = 04:47:28Z.
  - Optimism (10) block **161503637**, hash `0x50e3d2653a09ac723ecf35b64c99ca26cf59ddef7f9aeb23f6a3e100a5265fff`, ts 1798606051 = 04:47:31Z.
  - Ethereum (1) block **26741062**, hash `0x6e8c8934d508fb37d54a41f16f85064c16ae6a6efea9200f72113bf48a977040`, ts 1798608851 = 2026-12-30T05:34:11Z.
- **Deployed code / branch identity (live `eth_getCode`):**
  - Arbitrum v1 ETH `0x12A9C918008686b5dA394D127d57eC188729BA82`: 12,666 B, keccak
    `0x906e20c68a8abb82ef874db2bafcb9c2ef8162c7ee4114d7ef3bdd4382ef33f1` (matches dossier/2-RPC check). `verifier()` = `0x23b197bca11798d0ab51caa87d567c85e4229a37` (1,622 B, `Groth16Verifier(uint[4])`, 4 public signals).
  - Arbitrum v1 USDT `0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1`: 13,794 B, keccak
    `0x9a8e292fc4b2b80a2cd4debc2db440353c45e68430d66da79b2629551e63d726`; token =
    Arbitrum USDT `0xfd086bc7cd5c481dcc9c85ebe478a1c0b69fcbb9`; `verifier()` = `0xb4a0…9ade16a` (4 signals).
  - Branch/immutables of the vulnerable pools match the verified v1 source in `research/.../zapfi/recon/zapfi_ethpool_source.sol` and `zapfi_usdtpool_source.sol`: `withdraw`/`withdrawWithChange` build
    `uint256[4] publicInputs = [nullifierHash, outCommit1, outCommit2, root]`; `_recipient` is not a public input (source count summary in `evidence/source_v1_vs_patched.txt`).
  - Patched siblings: Arbitrum v2 `0xcc09…`/`0x0bde…` (12,962/13,976 B, verifier 1,750 B),
    Base `0x911d…`/`0xb3be…`, Optimism `0x12a9…`/`0xb3be…`, and **Ethereum** `0x12A9…`/`0xB3bE…`
    all have verified/dossier 5-signal source with `recipientPublic` and 1,748–1,750 B verifiers.
- **Live state read (at pins):**

| Chain / contract | `nextIndex` | `isEmergencyMode` | deposits / withdrawals | balance |
|---|---:|---|---|---|
| Arb v1 ETH `0x12A9…` | 0 | false | enabled / enabled | 0 wei |
| Arb v1 USDT `0xB3bE…` | 4 | **true** | enabled / enabled (blocked by emergency) | 0 USDT |
| Arb v2 ETH `0xcc09…` | 0 | false | enabled / enabled | 0 wei |
| Arb v2 USDT `0x0bde…` | 0 | false | enabled / enabled | 0 USDT |
| Base ETH `0x911d…` / ERC20 `0xb3be…` | 0 / 0 | false / false | enabled | 0 wei / 0 USDT |
| Optimism ETH `0x12a9…` / ERC20 `0xb3be…` | 0 / 0 | false / false | enabled | 0 wei / 0 USD0 |
| Ethereum ETH `0x12A9…` / USDT `0xB3bE…` | 0 / 0 | false / false | enabled | 0 wei / 0 USDT |

- **Historical proof replay (fork, block 370824330):** `forge test` on the dossier harness passes
  2/2: `test_original_victim_withdraw_pays_victim` (gas 3,795,025) and
  `test_frontrun_same_proof_changed_recipient_steals_usdt` (gas 4,284,331). The archived victim tx
  `0xee80c63725286d963fd22574cf0eda23f2b21e3a82f79f37449a9de0e954504e` at block 370824331 from
  `0xEbA48b…Db4A` to `0xB3bE…` is confirmed on-chain (`evidence/historical_victim_tx.json`, 1,034 hex chars calldata).
- **Still present?** Code-level bug yes on Arbitrum v1 only; path to live funds **no** (zero
  balances / no notes). Patched on Base, Optimism, Arbitrum v2 and Ethereum. Historical nullifier
  `0x04f0…9b04` is spent and `commitmentOwners(0x17bd…215e)` = victim `0xEbA4…` at fresh block.

### Difference table (dossier vs live)

| Item | Dossier claim | Fresh live observation | Difference / note |
|---|---|---|---|
| Ethereum deployment | "BSC nonce 0; no code for known addresses on BSC/Ethereum" | Ethereum deployer nonce **9**; pools `0x12A9…`/`0xB3bE…` exist, **patched** 5-signal (12,962/13,242 B), nextIndex 0, balances 0; plus `RelayReceiver 0xa5f565…` (0 ETH) | Dossier missed Ethereum; no value, not vulnerable |
| Arbitrum v1 USDT | emergency, closed, swept | emergencyMode=true, nextIndex=4, balance 0, historical nullifier spent | matches |
| Arbitrum v1 ETH | enabled, nextIndex=0, balance 0 | same at block 537948818 | matches |
| Base/Optimism pools | patched, empty | patched, nextIndex=0, balances 0 | matches |
| Arbitrum/Base/Optimism deployer nonce | 33 / 7 / 7 | 33 / 7 / 7 | unchanged, no new deployments |
| Fork replay | 2/2 tests at 370824330 | reproduced 2/2 at same block via archive RPC | verified |
| Live extractable | conditional on future deposit+withdraw | $0 now; trigger victim proof not manufacturable | same conclusion, stronger blocker |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** canonical Arbitrum One bridge (Delayed Inbox
  `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` / L1 Gateway Router
  `0x72Ce9c846789fdB6fC1f34aC4AD25Dd9ef7031ef`); deposit native ETH, ~10 min to L2, cost is L1 gas
  only, no meaningful minimum (send ~0.001 ETH ≈ $1.54 as gas buffer). Fallbacks: instant bridge via
  Across / Relay / LiFi (seconds, small fixed/percentage fee; live quote **UNVERIFIED**), or CEX
  withdrawal of ETH to Arbitrum.
- **Arbitrum → ETH:** if a future withdrawal pays ETH, bridge via canonical Outbox (7-day challenge
  plus L1 finalize gas) or instant relay; if it pays USDT, swap USDT→ETH via Uniswap V3/Curve on
  Arbitrum then bridge, or redeem USDT directly. Live bridge quotes **UNVERIFIED** (API unreachable);
  for a ~$5 profit fixed relay/L1 costs are a material fraction, and at current live value there is
  nothing to repatriate.
- **Gas-token acquisition:** Arbitrum gas is native ETH; bridge ETH from treasury as above (or use
  a gas station/relay). Current front-run gas cost is ~0.000086 ETH ≈ $0.13.
- **Net repatriated value now: $0.**

## 3. Private mempool / front-running

- Arbitrum One uses a centralized FCFS sequencer; there is **no canonical permissionless
  Flashbots-Protect/MEV-Blocker style private mempool** on Arbitrum. Submission options: direct to
  the sequencer RPC (`https://arb1.arbitrum.io/rpc`), your own node/endpoint, or a commercial
  private RPC (e.g. bloXroute Protect if your account supports Arbitrum) via `PRIVATE_RPC_URL`.
  Flashbots Protect/Titan/Merkle are Ethereum-mainnet builders, not Arbitrum.
- **Copycat analysis:** if a victim broadcasts a valid withdrawal to the public sequencer feed/RPC,
  any watcher can copy the 516-byte calldata, substitute its own `_recipient`, and race with a
  higher priority fee; the proof still verifies. There is no way to hide the calldata from the
  sequencer, and the victim's own tx will revert after the nullifier is spent. Operators (if any)
  are `onlyOperator` relayers and would also see the calldata; no operator status was verified live
  (`UNVERIFIED`, no capital at risk). Worst-case loss if outbid: gas only (~$0.13).

## 4. Flashloan feasibility

Mandate: test every hypothesis with numbers.

1. **Atomic flashloan of required asset:** Not needed / non-applicable: the attacker supplies
   **zero principal**. The payout comes from the pool balance; transaction cost is Arbitrum gas
   `4,284,331 × 20,000,000 wei = 85,686,620,000,000 wei = 0.00008568662 ETH ≈ $0.132`. Borrowing
   any asset would add a fee to fund a cost that is already 0 principal; gas cannot be repaid from
   a flashloan anyway.
2. **Acquisition-only flashloan:** No acquisition is possible: the required item is a valid victim
   Groth16 proof/witness (note secret), not an on-chain token; USDT is not needed. Flashloaning
   USDT cannot create a witness.
3. **LP / receipt / PT token flashloan:** No LP/receipt/PT token exists for Zapfi; commitments are
   secret notes, not transferable receipts. Pool balances are zero. Not applicable.
4. **Flashloan + collateralized loop:** No lending market accepts Zapfi notes and pool TVL is 0;
   there is no collateral/loop path. Not applicable.
5. **Cross-chain / non-atomic variant:** Trigger is a single victim transaction visible in the
   mempool; the attack is already atomic within one Arbitrum tx. A flashloan cannot span blocks and
   does not help manufacture the victim proof. Best non-atomic substitute is funding only the
   ~0.000086 ETH gas (and optional buffer) from the ETH treasury.
- **Final determination:** **impossible to manufacture victim trigger; principal is zero/dust so
  flashloan is unnecessary** (`flashloan_feasible=false`, `flashloan_provider` not applicable,
  `flashloan_fee_usd=0`).

## 5. Minimum capital and loopability

- **All-in minimum:** zero principal + gas 0.00008568662 ETH ≈ **$0.13** (using Arbitrum gas price
  20,000,000 wei and ETH ≈$1,541). Fits $500 easily; bridge/funding buffer if moving from Ethereum
  ~0.001 ETH ($1.54) plus bridge cost, still far below $500.
- **Current expected return:** $0 because there is no live note/balance. Historical single-note
  payout was 4.995 USDT; threshold for $5 net at 99.9% share is ≈5.14 USDT/ETH (5.14×0.999−0.13 ≈ 5.0).
- **Loopability:** not loopable; `loops=0`. Each nullifier can be spent once, pools are empty, and
  the trigger is discrete victim activity. There is no time-accruing reward/stream to compound.
  If a victim withdrawal appeared, the loop is one-shot per note. Binding constraint = victim
  witness + pool balance (currently 0).

## 6. Maximum profit and siblings

- **Max extractable at live state: $0** (all pools 0 balance; historical note spent and pool
  emergency). Historical replay maximum was 4.995 USDT = $4.995; future exposure is unbounded only
  if a victim deposits and later broadcasts a withdrawal, which is not a present asset or
  permissionless trigger.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Zapfi v1 ETH pool | Arbitrum | `0x12A9C918008686b5dA394D127d57eC188729BA82` | 0 ETH, nextIndex 0 | $0 | **vulnerable code**, enabled, empty | `evidence/live_state_probe.json` |
| Zapfi v1 USDT pool | Arbitrum | `0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1` | 0 USDT, nextIndex 4 | $0 (historical 4.995 USDT replayable only pre-sweep) | **vulnerable code**, emergencyMode=true, closed | fork test + state |
| Zapfi v2 ETH/USDT | Arbitrum | `0xcc09…` / `0x0bde…` | 0 / 0 | $0 | patched 5-signal | code sizes 12962/13976, verifier 1750 B |
| Zapfi ETH/ERC20 pools | Base | `0x911d…` / `0xb3be…` | 0 / 0 | $0 | patched 5-signal | source/verifier |
| Zapfi ETH/ERC20 pools | Optimism | `0x12a9…` / `0xb3be…` | 0 / 0 | $0 | patched 5-signal | source/verifier |
| Zapfi ETH/USDT pools | Ethereum | `0x12A9…` / `0xB3bE…` | 0 / 0 | $0 | patched 5-signal verified source | Etherscan source + state |
| RelayReceiver | Ethereum | `0xa5f565650890fba1824ee0f21ebbbf660a179934` | 0 ETH | $0 | forwards ETH to immutable solver; `makeCalls` solver-only | live code/state |
| Other chains | BSC/Polygon/Avalanche/Gnosis | known addresses | no code, deployer nonce 0 | $0 | no sibling | `evidence/live_state_probe.json` |

- **Cap:** liquidity (0) and missing victim witness. Nothing can be exited because there is nothing
  held. Duplicate/overlap check: `pocs/INDEX.csv` has only EX-392 for Zapfi; no prior EX-01..EX-223
  report references Zapfi or these addresses; not related to EX-400/401 (Keys) or EX-371.

## 7. Timing, locks and maturity

- **Gate:** victim must (a) deposit into a vulnerable pool and (b) broadcast a valid
  `withdraw`/`withdrawWithChange` calldata into the public mempool/sequencer feed. No oracle,
  epoch, keeper or permissionless trigger exists; cannot be manufactured.
- **Current timeline:** no live event; waiting is indefinite and there is no TVL to earn a carry.
  Not a time-accruing stream; `maturity_days=0`, `maturity_date=""`.
- **If a victim appears:** T0 observe calldata → T0 (same block/next slot) patch `_recipient` and
  submit directly to sequencer with priority fee → receive payout atomically; no lock; repatriate
  via relay/canonical bridge if desired. Competitive race risk is high.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: governance pauses/toggles or upgrades (no proxy on pools, but governance can setEmergencyMode/toggleWithdrawals) | M | H | Preflight reads `isEmergencyMode`, `isWithdrawalsEnabled`, balance; abort on change | M |
| Market: no live pool liquidity / victim never appears | H | H | Check live balances/nextIndex; do not send; treat as NO-GO | H |
| Execution: wrong chain/RPC, nonce/gas failure, stale calldata | M | L | Script checks chainId 42161, calldata length 516 B, nullifier unspent, balance ≥ amount; env-only key | L |
| MEV/front-run: copycat observes victim proof and races with own recipient | H | M | Private/commercial RPC if available; direct FCFS submission with priority fee; atomic single tx; cap loss at gas | H |
| Bridge/funding: bridge delay/fee or RPC outage when funding gas | L | L | Keep ~0.001 ETH on Arbitrum; fallback relay/CEX; do not bridge for zero profit | L |
| Regulatory/legal: privacy pool theft / USDT sanctions/kyc; jurisdiction | M | M | Do not execute without legal review; USDT can be frozen; no victim consent | M |
| Counterparty/admin: deployer governance `0x7299…` can sweep/close pools; operator relayer trust | L | H | No privileged path used; pools empty; operator state UNVERIFIED | L |
| Token behavior: USDT blacklist/fee; ETH transfer to contract recipient | L | L | Use EOA recipient; USDT standard; preflight balance | L |
| Victim behavior: victim uses private operator relay (calldata hidden) or exits via another path | M | H | Cannot observe; finding depends on public broadcast; no mitigation | H |

- **Worst-case loss:** gas for one failed attempt ~0.000086 ETH ≈ **$0.13** (plus optional gas
  bridge/buffer ~$1.54 if moving funds from Ethereum; no principal at risk because 0 capital and
  no flashloan). Worst-case if a copycat wins: same gas loss; victim loses their withdrawal.

## 9. Execution package

- Files: `broadcast/FrontRunWithdraw.s.sol` (preflight + guarded patch/call),
  `broadcast/run.sh` (dry-run default; broadcast only `CONFIRM_BROADCAST=1`), `broadcast/submit.sh`
  (private RPC submission guard), `broadcast/unsigned_tx.json` (historical patched fixture, stale),
  `broadcast/calldata_fixture_patched.txt`, `broadcast/foundry.toml`, `broadcast/README.md`.
- Dry-run command (no key):
  ```bash
  export RPC_URL="https://arb1.arbitrum.io/rpc"
  export RECIPIENT="0x000000000000000000000000000000000000dEaD"
  export VICTIM_CALLDATA="$(cat broadcast/calldata_fixture_patched.txt)"
  export CONFIRM_BROADCAST=0
  ./broadcast/run.sh
  ```
  Expected: `ABORT: pool emergencyMode=true` (default USDT pool) or `ABORT: pool has zero
  extractable balance` (POOL=v1 ETH). Captured in `evidence/preflight_abort.log`.
- Broadcast (only with live victim calldata): set `PRIVATE_KEY`, `VICTIM_CALLDATA`, `POOL`,
  `CONFIRM_BROADCAST=1`, then `./broadcast/run.sh` (never put keys on CLI/files). Preflight aborts
  on chain mismatch, missing code, emergency, withdrawals disabled, zero balance, spent nullifier,
  short calldata. Simulation/fork evidence: `evidence/historical_fork_test.log`.
- Private-mempool route: no canonical Arbitrum private mempool; use direct sequencer RPC or
  commercial protected RPC via `PRIVATE_RPC_URL` in `submit.sh`; acknowledge copycat race.
- Rollback/exit: call is atomic; revert loses only gas. No funds are locked; no second leg to fail.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The recipient-unbound bug is confirmed in Arbitrum v1 code and historically
exploitable (4.995 USDT replay reproduced at block 370824330), but at the fresh pins **all Zapfi
pools hold zero funds and zero unspent notes**. The only trigger is a victim's valid Groth16
withdrawal proof, which cannot be manufactured permissionlessly; the exploit has zero principal and
needs ~$0.13 gas, so flashloans cannot help. Live expected net = **$0**; max live = **$0**.
- **What would change the verdict:** a deposit + public withdrawal calldata on Arbitrum v1 ETH
  (or governance re-enabling/re-funding v1 USDT) with withdrawal amount ≥~5.14 USDT/ETH, observed
  before inclusion; then the package's preflight would pass and payout would be 99.9% of the
  withdrawal minus gas, subject to competitive front-run risk.
- Residual caveats: operator mapping / live bridge quotes are UNVERIFIED; Ethereum pools were
  verified from Etherscan source + live code/state and are patched/empty.

## 11. Evidence index

- `evidence/live_state_probe.json` — all pools/contracts state at pins for Arbitrum, Base,
  Optimism, Ethereum; deployer nonces; historical nullifier state; ETH/USD.
- `evidence/rpc_raw_key_calls.json` — 23 raw JSON-RPC request/response pairs (headers, code,
  balances, calls, historical tx).
- `evidence/historical_fork_test.log` — 2/2 fork tests at Arbitrum block 370824330 (gas 4,284,331
  and 3,795,025).
- `evidence/historical_victim_tx.json` — raw tx/receipt `0xee80…504e` at block 370824331.
- `evidence/source_v1_vs_patched.txt` — source counts: v1 4-signal vs patched 5-signal
  (`recipientPublic`), Ethereum verified source check.
- `evidence/economics.json` — gas math, historical 4.995 USDT, live extractable $0.
- `evidence/negative_controls.json` — pool states, emergency/nullifier, Ethereum patch, no-BSC code, RelayReceiver.
- `evidence/preflight_abort.log` — dry-run preflight failures at current state.
- **UNVERIFIED:** live Across/Relay bridge quotes (APIs unreachable); operator mapping for v1 pools
  (no operator role used); exact fresh timestamp of Ethereum pin (raw ts 1798608851 used).
