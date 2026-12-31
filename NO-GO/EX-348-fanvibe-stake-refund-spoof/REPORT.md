# EX-348 — FanVibe — X Layer

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:51:35Z (X Layer block 79833659)
**Dossier:** `extractables/conditional/EX-348-fanvibe-stake-refund-spoof.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The dossier's off-chain source bug is real: unauthenticated `POST /stake/report` calls
`reportStakeTx()`, which never verifies `tx.to == referee` or receipt status, and an unknown
fixture routes a self-transfer to `refundRejectedStake()` which sends `tx.value` native OKB
from the backend referee wallet to `tx.from`. But at the fresh pin (X Layer block
**79833659**, hash `0x41f0...aad3`) the production Railway backend
`https://xcup-fanvibe-production.up.railway.app` returns **HTTP 404 Application not found**
on `/health`, `/state`, `/fixtures` and `/`, and the referee fallback EOA
`0x789e6fcb4f3061b918991f670b9906c9c8e0723a` holds only **0.000646976577595878 OKB
($0.0564 at $87.15/OKB)**. Even if the backend were live, the refund is an asynchronous
off-chain transaction (no atomic flashloan), and the entire drainable balance is **< $0.06**,
far below the $5 threshold and below any ETH→X Layer funding cost. **Expected net now = $0;
max theoretical = $0.0563. NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** X Layer mainnet chain ID **196**; fresh pin block **79833659** (hash
  `0x41f0613cb78a7ea899b4536bac9e78c007d7f9b824a0d660963dc7cc2a85aad3`, timestamp
  `1798602695` = 2026-12-30T03:51:35Z, baseFee `20,000,000` wei = 0.02 gwei). Dossier pin
  was 79704146; live head advanced ~129,513 blocks. Raw block/reads in
  `evidence/xlayer_block_79833659.json`, `evidence/fanvibe_state_79833659.json`,
  `evidence/fanvibe_rpc_raw_79833659.json`.
- **Deployed code/balances verified live:**
  - Referee fallback EOA `0x789e...0723a`: no code, nonce **102**, balance
    **646,976,577,595,878 wei = 0.000646976577595878 OKB** (identical to dossier pin).
  - FVB token `0x35a676Ca9347499f97819813a38ED14e6a7C5e3F`: code 2,228 bytes, codehash
    `0x6b9380e2...825f6`; name `FanVibe World Cup`, symbol `FVB`, 18 decimals, totalSupply
    `16,140,555.645886903616451094`. Hook and proof router hold **0 FVB / 0 OKB**.
  - FanVibe MatchdayHook `0x4B6612ca209f07db44f8A651E4217A75106C4080`: codehash
    `0x10d09868...adc6`; owner `0x3183d8AE...c26d`, poolManager `0x360E...FB32`, phase 1,
    currentFee 500; no OKB/FVB. ProofRouter `0x1e95...9720`: codehash `0xa2dce9a0...a213`;
    owner deployer; no OKB/FVB.
  - Eulr factory/hook/router proxies live with codehashes matching dossier's `state_pin.json`;
    FVB hook owner `0xa063...3eD5`; no unprivileged token mint/burn path (mint/burn only hook).
- **Bug path (verified from dossier source excerpts + PoC):**
  1. `POST /stake/report` (`src/server.ts:2554-2588`) accepts unauthenticated `txHash`.
  2. `engine.reportStakeTx()` (`src/engine/referee.ts:1065-1077`) fetches the tx and calls
     `processStakeTx(tx, block.timestamp)` without checking `tx.to == referee` or
     `receipt.status == 1` or that OKB reached the referee.
  3. `processStakeTx` decodes `abi.encode(bytes32 fixtureId, uint8 outcome)`; unknown fixture
     enters `refundRejectedStake` (`referee.ts:1177-1214`) and queues
     `walletClient.sendTransaction({to: tx.from, value: tx.value})` from the backend referee
     account. A self-transfer (`to = attacker`, `value = X`) therefore produces a refund of
     `X` from the referee EOA to the attacker.
  4. `rejectedStakeRefunds` is keyed by `tx.hash`, so each fresh self-transfer hash is a new
     loop; total drain is bounded by the referee balance.
- **Liveness check (fresh 2026-12-30):** GET `/health`, `/state`, `/fixtures`, `/` all return
  HTTP 404 body `{"status":"error","code":404,"message":"Application not found"}`. Frontend
  `https://www.fanvibe.xyz` is HTTP 200 static Vite bundle `index-CoWpAxMJ.js` whose only
  backend host is the same Railway URL (11 occurrences; `wss://` twin also present) and the
  only referee fallback is `0x789e...` (`evidence/backend_liveness_2026-12-30.json`,
  `evidence/fanvibe_frontend_bundle_excerpts.json`).
- **Dossier errors / omissions:**
  - Dossier says referee wallet holds 0.000647 OKB and implies `X = B` sweep; the referee
    must also pay gas for its own refund tx out of B, so `X = B` would fail. Max refund is
    `B - refund_gas` (~$0.0563 at live basefee; ~$0.0527 at conservative 1 gwei).
  - Dossier omitted that the referee EOA also holds **54,555.579483114855893149 FVB**
    (`balanceOf` live). `refundRejectedStake` sends only native OKB, not ERC-20, so this
    token balance is **not reachable** through the described bug; Dexscreener returned no
    pairs and Eulr API was unreachable (value UNVERIFIED, not counted).
  - Local Node sim (`evidence/spoof_simulation_repro.json`) uses 1 gwei gas and 22,024 gas;
    live basefee is 0.02 gwei and exact self-transfer intrinsic gas is 21,472. Both give
    attacker net < $0.06.
- **Dossier vs live difference table:**

| Claim | Dossier @ block 79704146 | Live @ block 79833659 | Difference |
|---|---|---|---|
| Referee OKB | 646,976,577,595,878 wei | same | unchanged |
| Referee nonce | 102 | 102 | unchanged |
| Backend liveness | 404 | 404 (`/health`, `/state`, `/fixtures`, `/`) | still offline |
| Referee FVB | not mentioned | 54,555.579483 FVB | dossier omission; not usable via refund |
| Max refundable X | assumed X=B=all OKB | B − referee refund gas | dossier ignored refund gas |
| Hook/router balances | 0 OKB / 0 FVB | 0 OKB / 0 FVB | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → X Layer:** canonical X Layer bridge `ZkEVMBridge` at
  `0x2a3DD3EB832aF982ec71669E178424b10Dca2EDe` on both Ethereum (L1 code 2,583 bytes) and
  X Layer (L2 code 2,515 bytes); Global Exit Root L1 `0x580bda1e...3CFb`, L2
  `0xa40d5f56...b8fa`. L1→L2 deposit waits ~64 L1 confirmations (~15 min), fee is L1 gas
  only (no protocol fee); native gas token is OKB. L1 OKB was retired; canonical OKB
  funding is OKX exchange withdrawal to X Layer (flat network fee, ~1-5 min), or a
  third-party LI.FI/Stargate route ETH→OKB (~$0.37-$0.40 fee on $100, ~15-49 s in Dec 2026
  public quotes; exact live LI.FI quote rate-limited HTTP 429, UNVERIFIED).
- **X Layer → ETH:** canonical bridge withdrawal requires L2 burn → AggLayer/ZK proof →
  L1 claim; OP Stack/optimistic exit ~7-day window with gas only; fast exit via OKX
  withdrawal or third-party bridge (LI.FI/Stargate) with a fixed/min fee. Fallback: OKX CEX.
- **Funding gas token:** OKB required on X Layer; acquire via OKX withdrawal or bridge
  route above. For this exploit, any funding/withdrawal cost (~$0.05-$0.40+) exceeds the
  entire **$0.0564** drainable balance; net repatriated value is **negative**. Exact route
  metadata in `evidence/bridge_routes.json`, `evidence/price_sources.json`.

## 3. Private mempool / front-running

- X Layer is an OP Stack L2 with a trusted OKX sequencer and **no public mempool**; there is
  no documented Flashbots Protect / MEV Blocker / bloXroute private endpoint for X Layer.
  Submit directly to the X Layer sequencer (`https://rpc.xlayer.tech` or own node), never to
  a public relay. No crypto payment or signature is needed for the exploit's first leg.
- The actionable race is off-chain HTTP, not mempool: `POST /stake/report` is
  unauthenticated. A copycat seeing the self-transfer can call the endpoint first, but the
  refund is keyed by `tx.hash` and sent to `tx.from`; the copycat cannot redirect funds, only
  trigger the same refund to the attacker. Current backend is 404 so no HTTP path exists.
- Mitigation if backend reappears: fresh self-transfer hash per call, direct low-latency
  HTTP, avoid announcing; worst-case attacker loss is the self-transfer gas
  (~21,472 gas ≈ $0.00004 at 0.02 gwei) plus any funding fee.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (OKB):** The refund is issued by an off-chain
   backend signing a separate transaction after an HTTP request, so it cannot be repaid
   atomically in the same transaction. Moreover required principal is dust: `X` max is
   `0.00064698 OKB ≈ $0.0564` (self-transfer returns X to attacker; no leverage). No
   X Layer DeFi lender is needed or helpful; exact atomic repayment path does not exist
   because value arrives asynchronously from `REFEREE_PRIVATE_KEY`.
2. **Acquisition-only flashloan:** Borrowing ~$0.056 of OKB and repaying from refund in the
   same tx is impossible for the same asynchronous reason; if repaid in a later tx it is
   not a flashloan (non-atomic, requires lender credit). Capital is below $0.06 so it is
   simpler to use own OKB gas.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT position exists;
   the exploit targets an off-chain wallet balance via HTTP, and refund is native OKB.
4. **Flashloan + collateralized loop:** Not applicable — no on-chain collateralized
   position or loop; no protocol oracle/lending market for the off-chain ledger.
5. **Cross-chain / non-atomic variant:** The only funding route is bridge/CEX ETH→X Layer,
   which is non-atomic and costs more than the $0.056 ceiling; not useful.
6. **Final determination:** **impossible** for atomic flashloan (off-chain async refund)
   and **unnecessary** by capital size (max $0.056 << $500). `flashloan_feasible=false`,
   no provider/fee.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal max `0.00064698 OKB` (~$0.0564) + attacker
  self-transfer gas `21,472 * 20,000,000 wei = 0.00000042944 OKB` (~$0.000037); if starting
  from ETH treasury, add bridge/CEX funding cost (>$0.05; official bridge L1 gas/withdrawal
  or OKX fee). Capital requirement is far below the **$500** budget (min ~$0.06 locally).
- **Loopability:** one self-transfer hash per refund; maximum cumulative drain is the
  referee's entire OKB balance minus refund gas = **<= $0.0563** (1 loop if
  `X = B - gas`). There is no repeatable yield stream: after the single refund the wallet is
  empty; backend liveness is the binding gate and cannot be manufactured. Not loopable
  (`loopable=false`, `loops=0` as no enforceable loop).
- **Stop condition:** stop immediately if backend `/health` != 200, referee balance <
  value + 21,000 gwei gas, or chain id != 196.

## 6. Maximum profit and siblings

- **Optimized at current state:** **$0** realizable (backend 404). Theoretical upper bound
  if backend resurrected at pinned state and referee pays refund gas:
  `0.000646976577595878 OKB − (21,472 + 21,000) gas * 0.02 gwei = 0.000646127137595878 OKB
  = $0.05631` at OKX $87.15; at conservative 1 gwei: `0.000604504577595878 OKB = $0.05268`.
  Arithmetic in `evidence/economics_calc.json`.
- **Sibling table:**

| Target | Chain | Address | Balance/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| FanVibe referee backend | X Layer / off-chain | `0x789e...0723a` + Railway URL | 0.00064698 OKB ($0.056); backend 404 | $0 now; $0.056 max if live | NO-GO liveness/dust | `fanvibe_state_79833659.json`, `backend_liveness_2026-12-30.json` |
| FVB token | X Layer | `0x35a676...5e3F` | 16.14M total; referee 54,555.58 FVB; hook/router 0 | $0 | hook/owner-gated mint/burn; no unprivileged path; no DEX pairs found | `fanvibe_state_79833659.json`, `siblings_overlap.json` |
| FanVibe MatchdayHook | X Layer | `0x4B6612...4080` | 0 OKB / 0 FVB | $0 | owner-gated; no balance | `negative_controls.json` |
| FanVibe V4ProofRouter | X Layer | `0x1e950c...9720` | 0 OKB / 0 FVB | $0 | owner-gated; no balance | `negative_controls.json` |

- **Caps:** referee OKB balance caps at $0.056; FVB referee balance is inaccessible via
  refund (native-only send); no other chain deployment found in bundle. Overlap check:
  `pocs/INDEX.csv` has only EX-348 for FanVibe; no prior execution report mentions FanVibe
  (`evidence/siblings_overlap.json`).

## 7. Timing, locks and maturity

- **Gate:** backend liveness (`https://xcup-fanvibe-production.up.railway.app` returning
  HTTP 200 and a configured `REFEREE_PRIVATE_KEY`). Currently impossible for an attacker to
  manufacture; the backend is an off-chain Railway service (404).
- No lock/maturity; refund is immediate off-chain once backend live. Dated calendar:
  T0 (now, 2026-12-30) backend 404 → cannot submit; T0+∞ until operator redeploys; if
  redeployed, fund X Layer OKB (ETH→X Layer ~15 min or OKX withdrawal ~1-5 min) → self-transfer
  (seconds) → POST `/stake/report` → refund seconds → exit via bridge/CEX (7-day canonical
  or minutes third-party). Not economically viable under current state.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: backend source defect exists but off-chain code not deployed | H (offline) | H | Do not rely on live path; verify `/health` 200 and backend source; NO-GO | H |
| Market: referee balance dust ($0.056) | H | H | Skip; max upside below gas/funding threshold | H |
| Execution: refund async and may fail if referee lacks gas (`X=B`) | H | M | Reserve gas in value; test small; abort on non-200 | M |
| MEV/front-run: copycat triggers same refund to tx.from | L | L | Refund keyed by txHash, pays tx.from; no theft; unique hashes | L |
| Bridge: X Layer bridge/CEX exit delay/fee | M | H | Small amount uneconomic; official bridge code verified; fallback OKX | M |
| Regulatory/legal: unauthorized backend exploit / ToS | M | M | Read-only audit; no broadcast; not worth legal exposure | M |
| Counterparty: referee/admin key offline, backend deleted | H | H | Cannot manufacture; only operator redeploy changes state | H |
| Token behavior: FVB referee balance stuck/illiquid | H | L | Excluded from extraction; native refund only; Dexscreener no pairs | L |

- **Worst-case loss:** if a broadcast self-transfer is sent to a live/partially live
  backend and refund fails: self-transfer principal stays with attacker, loss = gas
  (~$0.00004) + funding bridge/CEX costs (~$0.05-$0.40); no approval/transfer authority
  leaked. Do not pursue given <$0.06 ceiling.

## 9. Execution package

- `broadcast/script/EX348SelfTransfer.s.sol`: no-dependency Foundry script building
  `abi.encode(bytes32("not-a-real-fixture"), uint8(0))`; `DRY_RUN=1` default, simulates on
  fork without PRIVATE_KEY; broadcast uses `vm.startBroadcast(pk)` only with key env.
- `broadcast/run.sh`: chain id 196 check, referee code/nonce/balance, backend `/health`
  check, dry-run default, `--broadcast` requires PRIVATE_KEY, `CONFIRM_BROADCAST`,
  `ACKNOWLEDGE_NO_GO`, HTTP 200 and balance leaving 21,000 gwei gas; `submit.sh` wraps
  `--broadcast`.
- `broadcast/tx.json`: unsigned self-transfer tx (chain 196, value 0.0006 OKB, 64-byte
  calldata).
- `broadcast/README.md`: commands, expected dry-run output, abort conditions, private
  mempool route, rollback/exit.
- **Exact commands:** `export RPC_URL=<xlayer-rpc>; ./run.sh --dry-run` (default); broadcast
  documented but gated and NOT recommended.
- **Sim evidence:** dry-run passed on fork at live pin (`forge script ...` succeeded; see
  README expected output). Local Node simulation repro in `evidence/spoof_simulation_repro.json`.
- **Rollback/exit:** self-transfer retains principal; no on-chain approvals or tokens to
  revoke; reuse no treasury key.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers: (1) production backend returns HTTP 404 on every
endpoint on 2026-12-30, so `POST /stake/report` cannot be delivered and attacker cannot
manufacture Railway liveness; (2) referee OKB balance is only 0.000646976577595878 OKB
(~$0.056), below the $5 GO threshold and below any X Layer bridge/CEX funding cost;
(3) refund is asynchronous off-chain (no atomic flashloan) and the referee must pay its own
refund gas, making the dossier's `X = B` sweep infeasible. What would change the verdict:
backend redeployed and funded with >$5 OKB (with referee gas reserve) and an economic
funding/repatriation route; then re-derive live state and re-run fork/backend check.
Residual caveat: referee EOA also holds 54,555.58 FVB not mentioned by dossier; no token
transfer path via refund, so not extractable, but parent should note the omission.

## 11. Evidence index

- `evidence/xlayer_block_79833659.json` — raw block header (hash timestamp baseFee).
- `evidence/fanvibe_state_79833659.json` + `evidence/fanvibe_rpc_raw_79833659.json` — all
  live balances/code/getters and raw JSON-RPC.
- `evidence/backend_liveness_2026-12-30.json` — fresh HTTP 404 checks.
- `evidence/fanvibe_frontend_bundle_excerpts.json` — bundle host/referee extraction.
- `evidence/bridge_routes.json` — X Layer bridge code checks and route metadata.
- `evidence/price_sources.json` — OKX/CoinGecko OKB prices.
- `evidence/economics_calc.json` — exact net/max/min arithmetic.
- `evidence/spoof_simulation_repro.json` — rerun of local Node simulation.
- `evidence/negative_controls.json`, `evidence/siblings_overlap.json`, `evidence/UNVERIFIED.md`.
- **UNVERIFIED:** full backend repository/live `REFEREE_PRIVATE_KEY` account (backend down);
  other undiscovered Railway deployments; FVB referee token exit liquidity/value (no indexer
  pair; not reachable via refund); exact live LI.FI X Layer quote (HTTP 429 at test time;
  official bridge docs/code verified).
