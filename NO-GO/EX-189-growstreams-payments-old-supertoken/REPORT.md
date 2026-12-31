# EX-189 — GrowStreams Payments — Vara Network

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T22:42:50Z (fresh Vara finalized block `38793810`, hash `0x600b748726dadd9e61254ad9c3de9457fcfba724ff55e60ed84a8f39b1d0d8cc`, timestamp `2026-12-24T21:52:12Z`)
**Dossier:** `extractables/executable_now/EX-189-growstreams-payments-old-supertoken.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The old GrowStreams StreamCore (`0xfbd6…`) still maps `wVARA` to the old gVARA SuperToken (`0x71de…`), whose legacy unbounded net-flow accounting lets any attacker create a permissionless stream to a fresh receiver and unwrap the contract's **75 VARA** spendable balance (76 free − 1 frozen ED). Fresh finalized-state simulation confirms `CreateStream` returns stream id 4, controller `UpdateFlow` returns `00`, and `UnwrapNative(75 VARA)` from the already-inflated admin account returns `00`; the zero-balance control fails `InsufficientBalance`. At the fresh pin 75 VARA gross less ~0.285 VARA for two messages nets **~74.715 VARA = $0.02474** at fresh VARA `$0.00033112`. Minimum capital from scratch is **2.2847 VARA = $0.00076** (two account EDs + fees), far below $500. No flashloan is needed or available on Vara (capital is dust; no lending/flashloan protocol); the exploit is one-shot and not loopable. Official VARA→Ethereum bridge fee is ~2250 VARA (>30× gross), so repatriation to the ETH treasury is uneconomic. **NO-GO because net $0.0247 is ~200× below the $5 GO threshold and cannot be repatriated economically.**

## 1. Dossier re-derivation against live state

- **Programs / code_ids (fresh `GearProgram.ProgramStorage` at block 38793810):**
  - Old gVARA SuperToken `0x71de1ef1f4dec1a4fe862aa6c92747c8499bbf1af128625749027392709f4a72`: code_id `0xd275fb3d1c64c7dcbe50fd33dcc12f1aea318c1f190a4f80d5b60635755a26e0` (matches dossier), state Initialized, expiration 33901738.
  - Old StreamCore `0xfbd656f8082749bc4d8949718d539b5affd76f3004857f889d73fba61013cfe4`: code_id `0xd65c7f3d3ca8320d426c8de0fe75aed9102227bc31bfaa70df6aa1bc2155875a` (matches dossier), state Initialized.
  - wVARA token passed to old StreamCore: `0xf5e9cb1d1e46b0cda6578dd1684b30f281a45dfaa390e4945b7bfc8ab3e27f3d`, code_id `0xb7780e50e655269359f3caa956f49a9abcfba434c88b07936de5cca3657bb6ba` (matches).
- **Live state at fresh pin** (`evidence/fresh_state.json`; raw `gear_calculateReplyForHandle` responses and `System.Account` reads):
  - `0x71de…`: free `76.000000 VARA`, frozen `1.000000 VARA`, reserved 0 → **spendable 75.000000 VARA**; `IsPaused = 00` (not paused).
  - `GetMeta`: name `GrowStreams VARA`, symbol `gVARA`, decimals 12, `is_native_wrapper=true`, admin `0x868111…e7410`, `total_supply = 75.000000 VARA`, `flow_controller_count=1`.
  - `IsFlowController(old StreamCore) = 01`; `IsFlowController(attacker A) = 00`; `GetSuperToken(wVARA)` on old StreamCore = `0x71de…`; `TotalStreams=3`.
  - Admin account `0x8681…` `BalanceOf` = **130,364.936 gVARA** despite `total_supply = 75 VARA` — live unbacked accrual visible (`GetAccountState`: static 848.648, net flow +0.008 VARA/s, updated 1781959596; `848.648 + 0.008*(1798149132−1781959596) = 130,364.936` exactly).
- **Fresh simulations** (source actor IDs; no transaction signed/broadcast):
  - `CreateStream(B, wVARA, flow_rate=1e15, initial_deposit=3.6e18)` from zero-balance A → `0400000000000000` (stream id 4) while TotalStreams=3.
  - Control `initial_deposit = rate*3600 − 1` → `UserspacePanic: Initial deposit must cover minimum buffer`.
  - `UpdateFlow(A,B,1e15,true)` with source = old StreamCore → `00` (Ok); same call with source A → `01 30 … Unauthorized`.
  - `UnwrapNative(75 VARA)` from inflated admin `0x8681…` → `00` (Ok); `76 VARA` → `NativeTransferFailed`; `75 VARA` from zero-balance A → `InsufficientBalance`; sibling non-native pure gVARA unwrap → `NotNativeWrapper`.
- **Dossier difference table:**

| Dossier claim (block 38774271) | Fresh live observation (block 38793810) | Difference |
|---|---|---|
| Admin `BalanceOf` 129,868.232 gVARA | 130,364.936 gVARA | +496.704 VARA dynamic accrual at 0.008 VARA/s; same live unbacked inflation, not a conflict |
| free 76 / frozen 1 (spendable 75) VARA | free 76 / frozen 1 (spendable 75) VARA | none |
| code_ids `0xd275…` / `0xd65c…` | identical code_ids | none |
| TotalStreams=3, next id 4 | TotalStreams=3; sim returns id 4 | none |
| IsPaused=false, controller old StreamCore | `00`, `01` | none |

The bug path is unchanged and reachable; no upgrade, pause or guard appeared. Raw evidence: `evidence/fresh_state.json`, `evidence/negative_controls.md`, `evidence/probe.py`.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Vara:** official Vara Network Bridge (`https://bridge.vara.network`, Vara↔Ethereum BEEFY light client; ETH is the Ethereum-side gas). ETH→VARA exact live quote/fee/minimum was not machine-extractable from the JS UI at this pin: **UNVERIFIED exact fee/time/minimum**, but the economic blocker is decisive because the target gross is $0.025. Fallbacks: (a) Crypto.com VARA withdrawal min 2.1 VARA fee 1.05 VARA; (b) Gate min 31.15 VARA fee ~149.34 VARA; (c) MEXC min 100 VARA fee 30 VARA, but deposit disabled per Cexorer/last records (CEX live status UNVERIFIED). Gas-token acquisition: VARA is native; any CEX/bridge fixed fee (≥$0.00033–$1) exceeds the entire gross; operational dust only if the wallet already holds VARA.
- **Vara → ETH treasury:** official bridge VARA→WVARA on Ethereum quoted in live UI: expected fee **2250 VARA** (~$0.745 at fresh $0.00033112), ~20 min automatic delivery, minimum/fee scale such that 2250 VARA is **30× the 75 VARA gross**. CEX fallback cannot help: Gate deposit enabled but withdraw fee/min exceeds position; MEXC deposit disabled and min 100 VARA > 75; Crypto.com withdrawal min 2.1 VARA fee 1.05 VARA plus deposit/sell spread/ETH withdrawal fixed cost exceeds $0.025. Net repatriated value to ETH treasury is **≤$0** (negative after any fixed cost). Source: `evidence/bridge_routes.json`, `evidence/UNVERIFIED.md`.

## 3. Private mempool / front-running

- Vara is a Substrate-based decentralized Gear chain; no Flashbots/Mev-Blocker-type private relay is known or identified. Extrinsics enter the public Substrate transaction pool and validators order by fee/weight. Mitigation: submit via a normal/own RPC immediately after a block with the exact two-message sequence; the total value is $0.025, so the copycat/front-run incentive is negligible; worst-case loss if front-run is gas (~0.285 VARA, ~$0.000094) plus 2 VARA ED remains recoverable in attacker accounts.
- Copycat analysis: a searcher observing A's `CreateStream` can only race with its own receiver/message; it cannot steal B's accrued gVARA balance, but could create its own stream and call `UnwrapNative` before B's second extrinsic, taking the 75 VARA. Atomicity is not possible across the two GEAR messages; mitigation is submitting B's Unwrap in the very next block (≥1 s accrual, ~6 s Vara block) and accepting the dust risk.
- `private_mempool` verdict field: no private relay on Vara; direct RPC/own node, immediate two-step sequence, tiny value.

## 4. Flashloan feasibility

| Hypothesis | Live test / numbers | Result |
|---|---|---|
| 1. Atomic flashloan of required asset (VARA/native or gVARA) | Vara has no Aave/Balancer/Morpho/Euler/Uniswap-style flash lender; DefiLlama Vara protocols are only RivrDEX (DEX, TVL $3,851.66), Vara Bridge (bridge), GrowStreams Payments (TVL $0.0062). VARA is native and not flashloanable; no contract can borrow native VARA inside one Substrate message. Required own capital is only 2.2847 VARA = $0.000756. | Impossible/none on Vara; unnecessary (capital dust). |
| 2. Acquisition-only flashloan | Only acquisition needed is ~2.285 VARA for two fresh accounts (ED + ~0.285 VARA gas). No Vara lender exists; CEX/bridge fixed funding cost > gross; existing funded accounts need only ~0.285 VARA ($0.000094). | Not applicable/unnecessary. |
| 3. LP / receipt / PT token flashloan | No LP/receipt/PT market or flash source on Vara; position is not a transferable LP token. | Not applicable. |
| 4. Flashloan + collateralized loop | No lending/collateral market on Vara; exploit is a direct program-call sequence with no principal/collateral. | Not applicable. |
| 5. Cross-chain / non-atomic substitute | Exploit needs two extrinsics (A CreateStream, then B UnwrapNative after ≥1 s/next block); no atomic flashloan can span blocks. Best funding is 2.285 VARA own capital or 0.285 VARA if accounts already exist; no flash substitute. | Non-atomic by construction; funding is own dust. |
| 6. Final determination | **Unnecessary** (required capital is dust $0.00076 << $500) and no atomic flashloan lender exists on Vara; gross 75 VARA = $0.025, net $0.02474. | `flashloan_feasible=false`, provider none, fee $0. |

## 5. Minimum capital and loopability

- **All-in minimum capital from scratch:** two fresh accounts A and B need 2×1 VARA ED = 2 VARA, plus two-message fees `142,370,155,000 + 142,364,485,300 planck = 0.2847346403 VARA` → **2.2847346403 VARA = $0.0007565** at $0.00033112. With already-funded accounts: **0.2847346403 VARA = $0.0000942**. Fits the $500 budget with >$499.99 headroom.
- **Loopability:** **not loopable, 0 loops.** The old SuperToken holds 76 VARA free with 1 VARA frozen; after one `UnwrapNative(75 VARA)` the program retains only the 1 VARA frozen ED (spendable 0). There is no refill mechanism and the bug only redirects this fixed balance. Per-loop profit = one-shot 74.715 VARA; no cumulative loop curve.

## 6. Maximum profit and siblings

- **Optimized target extraction:** capped by live `free − frozen = 76 − 1 = 75 VARA`; choosing any larger amount fails `NativeTransferFailed` (76 VARA control). Gross $0.02484; net after two-message fees 74.715265 VARA = **$0.02474**; max = $0.02474.
- **Sibling table:**

| Target | Chain / address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|
| Old gVARA SuperToken (target) | Vara `0x71de1ef1…f4a72` | 76 free / 1 frozen = 75 VARA ($0.0248) | 75 VARA ($0.02474 net) | LIVE; code_id matches; sims `fresh_state.json` |
| Pure gVARA 0x4b67 (same old code, non-native) | Vara `0x4b672cb2…0eacb` | 31 free / 1 frozen = 30 VARA | $0 proven | `UnwrapNative` reverts `NotNativeWrapper`; `total_supply=0`; no native exit |
| GROW wrapper 0x4a97 (old code, non-native) | Vara `0x4a9718de…bf347` | 1 free / 1 frozen = 0 spendable | $0 | non-native, total_supply 0 |
| Buffer-aware gVARA 0x1edc | Vara `0x1edcac51…91af7` | 109 free / 1 frozen = 108 VARA | $0 via this bug | newer code `0xdcd9b3…`, `is_native_wrapper=true`, total_supply 108, 2 controllers, buffer-aware (not legacy unbounded flow) |
| Old StreamCore 0xfbd6 | Vara `0xfbd656…3cfe4` | 1 free / 1 frozen = 0 spendable | $0 | controller; cannot drain native ED |
| v3 StreamCore | Vara `0x8298c2ee…` | maps wVARA to newer gVARA `0x0431…` | $0 | not old vulnerable token |
| Duplicate/sibling check | All 223 dossiers / EX-01..EX-83 | — | — | Only EX-189 covers GrowStreams/Vara; no duplicate or overlap with EX-190 |

Even counting all GrowStreams-related balances (75 target + 30 stuck non-native + 108 buffer-aware TVL), only ~$0.07 theoretical and only 75 VARA is proven extractable.

## 7. Timing, locks and maturity

- No lock, epoch, oracle, report, keeper or victim action: the gate is **permissionless now**. `CreateStream` simulation succeeds from a zero-balance fresh A; the only timing requirement is ≥1 s of accrual between the CreateStream message and B's `UnwrapNative`, i.e. wait for the next Vara block (~6 s block interval observed).
- **Dated calendar:** T0 (immediate, any finalized block) A sends `CreateStream(receiver=B, token=wVARA, rate=1e15, deposit=3.6e18)`; T0 + ~6 s (next block, ≥1 s) B sends `UnwrapNative(75 VARA)`; T0 + ~12 s verify B balance +75 VARA minus fee; exit/repatriate economically impossible (bridge fee 2250 VARA). Maturity: none; `maturity_days=0`, `maturity_date=""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: admin pauses/upgrades old SuperToken or code_id state changes | L | H | Preflight checks code_ids, IsPaused=00, GetSuperToken(wVARA)=0x71de, controller=01; abort on change | Admin EOA `0x8681…` holds pause/admin power; could pause before tx |
| Smart contract: hidden guard/extra check at execution | L | M | Fresh `gear_calculateReplyForHandle` sims of CreateStream/UpdateFlow/Unwrap + negative controls at block 38793810 | Simulated reply path confirmed; real extrinsic encoding could differ if wrong service/route |
| Market/price: VARA price falls below ~$0.000067 needed for $5 or moves | H | H | Price sampled fresh from DefiLlama/CoinGecko (~$0.000331); $0.0247 is ~200× below $5, so price cannot realistically flip verdict | Even 10× price rise leaves <$0.25 |
| Execution: gas/RPC failure, block timing between two messages | M | L | Preflight and seq; wait one block; fees ~0.285 VARA total; abort if spendable <75 | Wasted gas ~0.285 VARA ($0.000094) |
| MEV/first-mover: another actor drains 75 VARA before B's Unwrap | M | M | Immediate next-block Unwrap; tiny value; no private relay on Vara | Loss limited to gas; 75 VARA taken by competitor |
| Bridge: ETH→Vara funding/repatriation fixed fee/minimum | H | H | Do not bridge for $0.0247; use existing VARA if any; official bridge quote 2250 VARA > gross; CEX fallbacks evaluated | Repatriation negative; verdict already NO-GO |
| Regulatory/legal: none specific (permissionless public program, no securities/KYC) | L | L | No custody/off-chain component; small native transfer | Normal jurisdictional compliance applies |
| Counterparty/admin: admin EOA can pause or alter flow controller/state | M | M | Verify `IsPaused=00`, controller list and program code_id immediately before sending; abort if changed | Centralized admin can stop exploit at any time |
| Token behavior: native wrapper `UnwrapNative` sends native VARA to receiver; POCO/SS58 address correctness | L | M | Preflight code ids, `is_native_wrapper=true`, zero-balance control fails; use fresh receiver B and verified ActorId | Wrong receiver/key loses 75 VARA (~$0.025) |

**Worst-case loss:** if the user funds two fresh accounts and the path fails/front-runs, loss is two-message fee ~0.285 VARA (~$0.000094) plus the 2 VARA ED remains in the user's accounts (recoverable/usable), and any bridge/CEX funding fixed fee if the user unnecessarily funded from ETH (~$0.75–$1+). No principal lock or contract loss beyond that.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/exploit.py` (read-only preflight + `gear_calculateReplyForHandle` sims + optional gated broadcast), `broadcast/run.sh` (dry-run default), `broadcast/submit.sh`, `broadcast/payloads.json`; evidence in `evidence/`.
- Exact dry-run command: `cd execution-campaign/reports/EX-189-growstreams-payments-old-supertoken/broadcast && ./run.sh --dry-run` (no keys; public HTTP RPC default `VARA_RPC_URL`; requires `pip install substrate-interface`).
- Preflight/abort checks enforced by script: chain finalized block/read, both code_ids match, spendable ≥75 VARA, frozen==1 VARA, `IsPaused=00`, `GetSuperToken(wVARA)=0x71de…`, `IsFlowController(old StreamCore)=01`, simulations `CreateStream=0400000000000000`, `UpdateFlow=00`, admin `UnwrapNative=00`, zero-balance control != `00`, and in broadcast mode explicit `CONFIRM_BROADCAST=I_UNDERSTAND_SEND_VARA_TX`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5_USD`, `PRIVATE_KEY`, `RECEIVER_PRIVATE_KEY` env gates.
- Expected dry-run output: `spendable=75.000000 VARA`, all checks pass, `DRY-RUN OK ... verdict NO-GO`; log saved `evidence/dry_run_ex189.log`.
- Private mempool: none on Vara (public Substrate tx pool); submit direct via normal/own RPC right after block; no seed/key in files.
- Rollback/exit plan: if step 1 lands, step 2 can be sent next block (flow keeps accruing; B's balance unbounded); if step 2 reverts, retry while program spendable ≥75 VARA; if competitor drains first, abort; accounts retain ED. No approvals/collateral to revoke.
- **No broadcast/sign/transfer was performed in this campaign**; all evidence was read-only simulations.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The bug is live and permissionless, but the decisive verified economics fail the GO bar: maximum extractable is **75 VARA spendable = 74.715 VARA net after fees = $0.02474** at fresh VARA $0.00033112 (fresh block 38793810), which is **~200× below the $5 GO threshold**. Minimum capital is dust ($0.00076; fits $500) and no flashloan is needed, but there is no economic ETH-treasury route: official bridge fee ~2250 VARA is >30× gross and CEX fixed costs also exceed the position. Not loopable (0 loops). What would change the verdict: a >200× VARA price re-rating (low likelihood), a near-zero-cost bridge/CEX repatriation, or a new/old GrowStreams program holding >~$5 extractable native VARA through the same legacy path (none currently). Residual caveat for parent: VARA price is highly volatile and tiny, so exact USD depends on quote time; all conclusions hold for any plausible VARA price.

## 11. Evidence index

- `evidence/fresh_state.json` — fresh pinned finalized block `38793810`, hash `0x600b…d8cc`, timestamp `2026-12-24T21:52:12Z`; raw System.Account, ProgramStorage, GetMeta/BalanceOf/GetAccountState, IsPaused/IsFlowController/GetSuperToken, Gear simulations and controls.
- `evidence/fresh_prices.json` / `evidence/prices.json` — DefiLlama/CoinGecko price snapshots.
- `evidence/calculations.json` — fresh arithmetic: gross $0.02484, fee 0.2847346403 VARA, net $0.02473979, min capital $0.00075652, bridge 2250 VARA, sibling checks.
- `evidence/negative_controls.md`, `evidence/probe.py` — reproduction script and negative controls; `evidence/fee_payment_info.json` — live measured partialFee for CreateStream/UnwrapNative; `evidence/bridge_routes.json`, `evidence/vara_protocols.json`, `evidence/UNVERIFIED.md`.
- `evidence/dry_run_ex189.log` — guarded dry-run output.
- UNVERIFIED blockers: exact ETH→VARA bridge UI fee/min live quote and manual-claim lower fee; live CEX VARA deposit/status and USDT/ETH withdrawal minimum for a $0.025 position; exact RivrDEX reserves. These cannot change the verdict because quoted/known fixed costs already exceed gross by orders of magnitude and even zero repatriation cost leaves $0.02474 < $5.
