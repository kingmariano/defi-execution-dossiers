# EX-58 — Rujira Liquidations (`rujira-ghost-credit`) — THORChain (`thorchain-1`, CosmWasm)

**Verdict:** **NO-GO** · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:16:41Z / pinned THORChain height **29,200,458**
**Dossier:** `extractables/conditional/EX-58-rujira-liquidations-preference-dos.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real on the exact deployed wasm** (`code_id 211`, SHA-256
  `aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14`). `AccountMsg::SetPreferenceMsgs`
  is owner-only but stores arbitrary `LiquidateMsg::Repay(denom)` without validation; once the
  account is liquidatable (`adjusted_ltv >= 1`), `DoLiquidate` executes the borrower preference
  synchronously and returns `ZeroDebtTokens` (registered denom with zero balance) or `NotFound`
  (unknown denom), reverting the entire liquidation instead of skipping the error. Fresh
  `cargo test` passes both audit PoCs and the control `invalid_preference_does_not_block_liquidation`.
- **But it is not a positive-net attacker extraction.** `SetPreferenceMsgs` is **owner-only**;
  `ExecuteMsg::Account` ends with `CheckAccount` requiring `adjusted_ltv < 0.9`, so already-liquidatable
  accounts (live: 3) **cannot be armed**. The attacker can only arm their own overcollateralized
  account; borrowing is capped at ~63% of collateral (ratio 0.7 × adjustment 0.9), and at the
  liquidation threshold collateral is still ~1.43× debt. Abandoning the account loses collateral
  (~0.37C net loss on max-LTV borrow) and forgoes liquidation residual equity; the only effect is a
  lender/liquidator DoS, not value transfer to the borrower. No third party can set or clear another
  user's preference.
- **Live pinned state (height 29,200,458):** 505 accounts, **180 non-empty**, **3 liquidatable**
  (dossier said 23; 20 fell below LTV 1 / one emptied), **0 accounts with any liquidation
  preferences**. Aggregate debt $384,666.64 / collateral $775,682.39; 2 raw-underwater accounts
  with $0.21 shortfall. Code hashes 69/211/216/220 unchanged; 30 ghost vaults.
- **Expected profit now = $0; max attacker profit = $0; minimum capital ~$1.04 from scratch (or
  gas-only ~$0.009 if already owning an account); no flashloan, no loop, no maturity lock (event-gated
  indefinite).** NO-GO: key blocker is no attacker profit / owner-only self-DoS / no permissionless
  trigger, not capital or a temporary gate. Complete guarded broadcast package is included.

## 1. Dossier re-derivation against live state

**Chain / pin / liveness:** THORChain mainnet `thorchain-1` (Cosmos SDK, native `rune` 8dp).
Pinned height **29,200,458** (`block_id.hash = wB4qXjwEQRa5F5IoQHQeH/alO7R35ZsN5GVFAB7PiGs=`,
time `2026-12-22T01:16:41.734389991Z`); live head ~29,200,619 during packaging
(`evidence/block_29200458.json`, `evidence/liveness.json`).

**Addresses / code (all live at pin; `evidence/rpc_reads.json`, `fresh_state_29200458.json`):**
- `rujira-ghost-credit`: `thor1ekkt8wfls055t7f7yznj07j0s4mtndkq546swutzv2de7sfcxptq27duyt`
  (`ContractInfo.code_id=211`, creator `thor1e0lmk5juawc46jwjwd0xfz587njej7ay5fh6cd`, admin
  `thor1hmfsqvr4cyh02z6le3wej0v4y7l605zlxjw022`, label `rujira-ghost-credit`).
- Code ID 211 wasm SHA-256 = `aeeee4ce...11d14`, size 708,235 bytes (unchanged; matches commit
  `8a15301` `rujira_ghost_credit.wasm` checksum); code 69 = `88f40039...d1d328`; code 216 =
  `e1d03e99...81ff`; code 220 = `878453a0...9404` (all unchanged).
- Config: `code_id=69`, 14 collateral ratios (13 at 0.7, `gaia-atom` 0), `fee_liquidation=0.01`,
  `fee_liquidator=0.005`, `liquidation_max_slip=0.3`, `liquidation_threshold=1`,
  `adjustment_threshold=0.9`, `full_liquidation_threshold=500000`, fee address
  `thor1jduxxzpyyvrgzx7zcnl7e5cdj34tnq5jxy00a4wp86szye25dndq575c0y`.
- Deployment families at pin: 1 ghost-credit, 30 ghost-vaults, 505 rujira-accounts, 69 rujira-fin.

**Exact bug path in deployed source (`evidence/source/contract.rs`, `account.rs`, `interface.rs`):**
- `interface.rs`: `ExecuteMsg::Account { addr, msgs: Vec<AccountMsg> }`; `AccountMsg::SetPreferenceMsgs(Vec<LiquidateMsg>)`;
  `LiquidateMsg::Repay(String)`.
- `contract.rs:357-364`: `AccountMsg::SetPreferenceMsgs(msgs)` only checks `msgs.len() <= 10` and stores
  them; no denom/vault/balance validation.
- `contract.rs:224-235`: `ExecuteMsg::Account` enforces `account.owner == info.sender`, reverses the
  queue, executes it, and finally calls `CheckAccount { addr }` → `account.check_safe(&config.adjustment_threshold)`
  → requires `adjusted_ltv < 0.9`. Thus arming is only possible while safe.
- `contract.rs:168-176` (`Liquidate`) builds queue of liquidator messages followed by account
  preferences; `DoLiquidate` (`contract.rs:139-170`) checks safety; for each queue step it calls
  `execute_liquidate`. Only `Err(InvalidCollateral { .. }) if is_preference` is skipped; any other
  synchronous error returns `Err(err)` and reverts the whole tx.
- `execute_liquidate` for `LiquidateMsg::Repay(denom)` (`contract.rs:~370-382`) does
  `BORROW.load(deps.storage, denom)?` (NotFound for unknown denom) then `query_balance(account, denom)`
  and returns `ContractError::ZeroDebtTokens` if zero balance.
- `reply()` (`contract.rs:510-518`) only skips errors from **submessages** (`REPLY_ID_PREFERENCE`);
  synchronous validation errors never become submessages, so every preference of `Repay` with
  unknown denom or zero account balance permanently reverts all liquidations until the owner
  clears/replaces it. The code intends preferences to be best-effort (existing control
  `invalid_preference_does_not_block_liquidation` uses an `Execute` preference routed through a
  submessage).

**Fresh local reproduction (source equals deployed code hash):**
- `cargo test -p rujira-ghost-credit --lib audit_preference` at commit `8a15301` (with patch):
  **2 passed** — `audit_preference_repay_zero_balance_blocks_liquidation` (error contains
  `ZeroDebtTokens`/zero, account state unchanged, ltv>1) and
  `audit_preference_repay_unknown_denom_blocks_liquidation` (`NotFound`/not found, state unchanged).
  Log: `evidence/cargo_poc_tests.log`.
- Independent negative/control: `invalid_preference_does_not_block_liquidation` **passed**
  (`evidence/cargo_negative_control.log`); upstream full suite had 24/24 passed in research artifact
  (`waves/.../full_suite.log`).
- On-chain behavior not broadcast (no keys); read-only source/ABCI/net checks match exact wasm hash.

**Live state read (raw in `evidence/rpc_reads.json`, `fresh_state_29200458.json`):**
- `all_accounts` pagination: **505** total; **180** non-empty (dossier 181); **3** with
  `adjusted_ltv >= 1` (dossier 23); **0** with `liquidation_preferences.messages` or order map
  (dossier 0). The 3 liquidatable accounts are the same 3 overlapping the dossier's 23; 20 of the
  old 23 are now below 1.0 and one account became empty.
- Aggregate non-empty debt value **38,466,663,644,771.6** raw 8dp = **$384,666.64** (dossier
  $389,842.58, −1.33%); full collateral value **77,568,239,158,950.77** raw = **$775,682.39**
  (dossier $779,334.97, −0.47%).
- 3 liquidatable accounts: debt **$68.4650**, full collateral **$69.1284**, owners 3, all prefs
  empty; LTVs **1.5751, 1.5473, 1.4099** (all above 0.9, so cannot be armed now; none owned by
  attacker).
- 2 raw-underwater accounts: debt **$2.3605** vs collateral **$2.1495** → shortfall **$0.2110**.
- 30 ghost-vaults: aggregate deposit pool size 69,670,115,943,518 raw units across denoms; aggregate
  debt pool 38,493,713,709,169 raw units; code 216 unchanged.

**Bug still present / path reachable?** Contract bug yes: exact wasm hash and code paths unchanged.
Path **owner-only** and requires a safe account (`ltv < 0.9`); live liquidatable accounts cannot be
armed, 0/505 accounts have preferences, and no third-party path exists. No live exploit state.

**Difference table — dossier vs live pinned state:**

| Claim / item | Dossier (height 29,195,820) | Live (height 29,200,458) | Difference |
|---|---|---|---|
| Ghost-credit code 211 SHA-256 | `aeeee4ce...11d14` | `aeeee4ce...11d14` (708,235 B) | unchanged |
| Code 69/216/220 hashes | `88f40039...` / `e1d03e99...` / `878453a0...` | same | unchanged |
| Registry counts | 505 accounts, 181 non-empty, 23 liquidatable | 505 accounts, **180** non-empty, **3** liquidatable | 20 old liquidatable now <1.0; 1 emptied |
| Accounts with preferences | 0 / 505 | **0 / 505** | none armed |
| Aggregate debt / collateral value | $389,842.58 / $779,334.97 | **$384,666.64 / $775,682.39** | −1.33% / −0.47% |
| Liquidatable accounts debt / coll | ~$7,478.33 / ~$8,849.46 (23 accts) | **$68.4650 / $69.1284 (3 accts)** | 20 moved below 1; same 3 overlap |
| Raw-underwater accounts | 2, ≈$0.21 shortfall | 2, **$0.21098 shortfall** | unchanged |
| Bug tests | 2 audit pass + 22 upstream | **2 audit pass + control pass fresh** | matches |
| Dossier economic claim | borrower net gain = debt shortfall / lost recovery; positive-net conditional | **no positive net**: owner-only; max borrow 0.63C, threshold collateral 0.9C > debt; abandoning loses ~0.37C; no third party; 3 liq accounts can't be armed | dossier economics **wrong**; this is a lender/liquidator DoS, not attacker extraction |
| Gate | conditional on future ~10% collateral drop/interest | still event-gated; **0 prefs armed**, 3 liquidatable not attacker-owned; oracle enshrined, not permissionlessly manufacturable | no trigger now |

**Where the dossier is wrong:** (1) it frames the bug as an "attacker/borrower unprivileged
extraction" with "borrower net gain equals the debt shortfall/lost recovery"; in fact the only actor
who can set the preference is the account owner, who must remain overcollateralized (`ltv < 0.9`);
at liquidation threshold full collateral is still ~1.43× debt, so abandoning the account realizes a
loss (~0.37C vs initial C) and forfeits residual equity; the DoS harms lenders/liquidators, not a
third-party attacker. (2) Its pinned 23 liquidatable accounts was a transient oracle/value snapshot:
live has 3, all with empty preferences and already unsafe (cannot be armed). (3) It says "0/505
preferences" but treats conditional availability as extractable; under the execution-campaign
GO test there is no positive net value now or deterministically later without an adverse market
event and the attacker's own collateral loss.

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → THORChain (to obtain native RUNE gas / collateral):**
- Primary non-custodial: THORChain native swap. Send ETH on Ethereum to live THORChain ETH inbound
  router `0xD37BbE5744D730a1d98d8DC97c42F0Ca46aD7146` / vault `0xefe6e355bb28a53668fd3a835f82a7b4ce3bc205`
  (`/thorchain/inbound_addresses` at pin: `halted=false`, `global_trading_paused=false`,
  `chain_trading_paused=false`, `observed_fee_rate=10`, `gas_rate=15 gwei`, `outbound_tx_size=100000`,
  `outbound_fee=16910`) with memo `=:THOR.RUNE:<thor1destination>`. Output native RUNE on THORChain.
- Fees/time/min: network `native_tx_fee_rune=2000000` (0.02 RUNE) and
  `native_outbound_fee_rune=2000000` (0.02 RUNE), `outbound_fee_multiplier=100`; `ETH.ETH` pool
  Available (`balance_rune=651,584,384,704,822`, `balance_asset=198,161,036,789`). Exact liquidity
  fee/slippage and minimum swap not quoted in this pass (`UNVERIFIED`); typical confirmation/swap
  ~20–40 min (Ethereum finality + THORChain). Failure modes: inbound halted, chain halt, bad memo,
  ETH gas spike, pool slippage.
- Fallback: CEX (Binance/OKX) ETH→RUNE, withdraw RUNE on THORChain network (KYC/regional, exchange
  withdrawal fee/min not verified — `UNVERIFIED`). Gas-token acquisition: RUNE is native gas; same
  swap/withdrawal supplies it. Observed a wasm execute tx in block 29,200,458 with fee `0 rune`,
  gas_limit 100,000; protocol `native_tx_fee_rune` is 0.02 RUNE/tx, so budget ~0.02–0.1 RUNE
  ($0.009–$0.045 at RUNE $0.4462) for setup transactions.

**THORChain → ETH (only if there were proceeds; none positive here):**
- Native RUNE MsgDeposit/cross-chain swap with memo `=:ETH.ETH:<eth_address>` to THORChain native
  vault, or CEX RUNE→ETH withdrawal. Fees: 0.02 RUNE native tx/outbound + ETH outbound gas/fee
  (`gas_rate=15 gwei`, outbound_tx_size=100000; exact ETH fee `UNVERIFIED`) + pool fee; time
  ~20–60 min. Fallback CEX; Ethereum withdrawal minimum/fee exchange-dependent (`UNVERIFIED`).
- **Net repatriated value:** none — no positive extraction exists; routes documented for
  completeness. Minimum capital from ETH for a dust position ~$1 collateral + ~0.08–0.1 RUNE gas
  (~$0.04–0.05) ≈ **$1.04–1.05**; if an owned account already exists, arming preference costs only
  gas (~0.02 RUNE ≈ $0.0089). Worst-case loss = gas + collateral in a default (~$0.37 on a $1
  dust position) — see `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **Non-EVM: no private mempool exists on THORChain.** Cosmos SDK transactions gossip through
  validator mempools; there is no Flashbots-style private relay/bundle. `THOR_RPC_URL`/`THOR_API_URL`
  are node/LCD submission routes only; `ex58_preference.py` submits via Cosmos REST `/cosmos/tx/v1beta1/txs`
  (signed locally).
- **Mitigation:** sign offline; submit directly to your own/trusted validator RPC (not a public
  LCD); keep the tx and mnemonic private; preflight chain-id/codehash/owner/LTV/prefs immediately
  before broadcast; use a dedicated low-risk account; fee 0/0.02 RUNE and gas limit 400k to avoid
  inclusion delay.
- **Copycat/front-run analysis:** `SetPreferenceMsgs` is owner-only and changes only your own
  account's preference; another account cannot replay or alter it, and no liquidation solver can
  profit from your armed account (their `Liquidate` reverts while preference is active). There is
  no atomic-profit to steal via public mempool; the only meaningful public exposure is privacy of
  your account/position, not theft. No MEV sandwich of Cosmos tx ordering beyond validator ordering.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Result / math |
|---|---|---|
| Atomic flashloan of collateral/debt | THORChain is CosmWasm/Cosmos, no EVM Aave/Balancer/Morpho flashloan; no native atomic flashloan for rust assets; external flashloan would require bridge + repay same tx (impossible) | **Impossible:** preference is persistent storage; trigger `adjusted_ltv >= 1` needs future market move/interest accrual across blocks; collateral locked in account; no atomic repayment path. Fee not applicable ($0). |
| Acquisition-only flashloan | Borrow USDC/ETH on another chain, bridge to THORChain, deposit as collateral | **Unnecessary/worse:** setup capital is dust (~$1 collateral + gas ~$0.05); bridging fee/time > any value; no positive net anyway. Non-atomic. |
| LP/receipt token flashloan | Ghost-vault deposit shares or rujira-account receipt | **Not applicable:** ghost-credit collateral denoms are native chain assets per `collateral_ratios`, not vault shares; borrowing vault shares does not satisfy collateral; no verified flash lender. |
| Collateralized loop | Deposit borrowed asset as collateral recursively (borrowed denom with ratio 0.7 counts as collateral if held in account; max debt identity D = 0.9×0.7×(C+D) → D ≈ 1.703C for all-0.7 assets if no funds sent out) | **No profit / not atomic:** only ~0.63C can be sent out while remaining safe; at threshold collateral = debt/0.7 > debt; recursive debt still requires collateral and cannot be atomically escaped; leverage increases loss risk, not positive net; no flashloan. |
| Non-atomic substitute | Own capital (ETH→RUNE→USDC/ETH collateral), deposit/borrow/send out/arm preference while LTV<0.9 | **Feasible mechanically but economically negative/zero:** needs future ~10% adverse move/interest; borrower loses collateral on abandonment; no third-party victim; worst-case loss ~$0.37 per $1 collateral + gas. |

**Verdict:** flashloan **impossible** (non-atomic persistent state/multi-block gate, no THORChain
flash lender) and **unnecessary** (capital ~$1.04). Flashloan fee = **$0**.

## 5. Minimum capital and loopability

- **All-in minimum:** from an already-owned ghost-credit account, arming preference costs only tx
  gas (~0.02 RUNE ≈ **$0.0089** at RUNE $0.4462; Cosmos fee can be 0 rune as observed). From scratch:
  create account + fund ~$1 dust collateral + borrow/send + arm preference ≈ 0.08–0.1 RUNE gas
  (~$0.036–0.045) + ~$1 collateral = **~$1.04–1.05**. **Fits $500 budget** easily (shortfall none),
  but expected net = **$0** (worst-case loss ~$0.37 + gas per $1). Capital is not the binding
  constraint.
- **Binding constraint:** owner-only action + no positive-net value transfer + future adverse
  collateral move/interest accrual (not permissionlessly manufacturable); live 0/505 preferences
  and 3 liquidatable accounts cannot be armed (LTV ≥ 0.9).
- **Loopability:** **no (0 loops)**. Each account can only arm/clear its own preference; no
  extraction; repeating accounts only multiplies gas and collateral loss. Cumulative profit is ≤0
  by construction; stop condition: never profitable at current state.

## 6. Maximum profit and siblings

- **Optimized max profit = $0.** Arithmetic: deposit C; max safe borrow B ≤ 0.9 × 0.7 × C = 0.63C
  (for debt/collateral both 0.7; lower if collateral ratio lower). Liquidation threshold
  `adjusted_ltv = debt / (0.7 × full_collateral) >= 1` requires full collateral ≤ debt/0.7 = 0.9C.
  At threshold with debt 0.63C, full collateral 0.9C > debt 0.63C by 0.27C. If borrower abandons,
  they keep borrowed 0.63C and lose 0.9C collateral → final wealth 0.63C vs initial C = **−0.37C**;
  normal liquidation would return residual ~0.27C minus 1%/0.5% fees to borrower (borrower total
  0.63C + 0.27C = 0.90C); DoS costs the borrower that residual if they abandon. Even if collateral
  later falls below debt, borrower's final wealth is borrowed B < initial C, still a loss. The only
  possible value is an unpriced option on eventual recovery while blocking lenders — not an
  extractable now and not positive deterministically. A third party cannot set the preference.
- **Upper bound / what caps total:** own collateral at risk; 3 currently liquidatable accounts have
  total debt $68.465 and total collateral $69.128 (all prefs empty, owners not attacker); no live
  armed account; no path to seize others' accounts. `liquidation_threshold`/oracle enshrined.
- **Sibling / duplicate table (`evidence/fresh_state_29200458.json`, `fresh_vaults_29200458.json`,
  `difference_table.json`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| `rujira-ghost-credit` (this bug) | THORChain | `thor1ekkt...duyt` (code 211) | 180 non-empty accounts; debt $384,666.64; collateral $775,682.39; 30 vaults debt pool 38.49e12 raw | $0 (no positive net) | exact wasm live, 0 prefs, 3 liquidatable not attacker-owned | fresh state + cargo tests |
| 3 live liquidatable accounts | THORChain | owners `thor1ha4...`, `thor1md8...`, `thor1fm2...`; accts `thor18v35...`, `thor1y5t...`, `thor19yw7...` | debt $68.4650, collateral $69.1284, LTV 1.41–1.58 | $0 via bug (cannot arm; max normal liquidator fee 0.5% ~$0.34 gross, not exploit) | prefs empty; unsafe cannot `SetPreferenceMsgs` | fresh state/difference table |
| 30 ghost-vaults | THORChain | registry list (`fresh_vaults_29200458.json`) | deposit pools 69.67e12 raw; debt pools 38.49e12 raw | $0 via preference bug | code 216 unchanged; lending deposits at risk only if borrower DoS default (no attacker gain) | fresh vaults |
| Other Rujira families (69 FIN, accounts 505, etc.) | THORChain | registry `/thorchain/contracts` | 505 rujira-accounts; 69 rujira-fin | $0 via this bug | only one ghost-credit contract; no sibling code 211 deployment | registry counts + lineage |
| Other chains / duplicate EX | — | EX-01..EX-83 | — | none | only EX-58 covers Rujira Liquidations/ghost-credit | grep extractables/reports |

**What caps total:** attacker's own overcollateralized capital and owner-only restriction; no
victim action or third-party access; no live preference state; no oracle manipulation path.

## 7. Timing, locks and maturity

- **Gate:** account `adjusted_ltv >= liquidation_threshold = 1`. From max safe LTV (<0.9 adjusted,
  debt 0.63C), collateral must decline ~10% (to 0.9C) or interest accrue until debt ≥0.7C; account
  must be armed **before** crossing 0.9 (live 3 liquidatable accounts are already past and cannot
  arm). Oracle is THORChain-native enshrined (not attacker-manipulable); interest rates from vault
  config/status (e.g., stablecoin vault base rates ~0–0.5%, utilization low) — exact time to
  threshold `UNVERIFIED` and not permissionlessly controllable. Live 3 accounts already liquidatable
  show ordinary market movement reaches threshold, but no attacker-owned account is near/armed and
  0/505 accounts have preferences.
- **Locks >24 h:** no fixed maturity/epoch lock in the contract for arming; the wait to liquidation
  is event-gated and indefinite (not a deterministic maturity). `maturity_days=0`,
  `maturity_date=""`. Ways to shorten/bypass: clear preference or add collateral/repay yourself
  (owner action); no way to force liquidation threshold or profit without market movement.
- **Dated execution calendar (hypothetical, NO-GO):**
  - `T0` (now, 2026-12-22T01:16Z): if acting as borrower, fund ETH→RUNE (~20–40 min) or hold
    existing RUNE; create own ghost-credit account, deposit collateral, borrow ≤0.63C, send borrowed
    tokens out, call `SetPreferenceMsgs([Repay("not-a-vault-denom")])` while LTV<0.9 (script).
  - `T0 + indefinite`: wait for collateral price decline ~10% / interest to `adjusted_ltv>=1`
    (not controllable; could be days/months or never). Then all `Liquidate` calls revert
    (`NotFound`/`ZeroDebtTokens`); lender recovery frozen; borrower still loses collateral if
    abandoned and gains nothing.
  - `T_exit` (hypothetical): none profitable; owner can clear preference/add collateral/repay to
    recover residual; no positive PnL. Stop/abort: LTV≥0.9 before arming (preflight abort), no
    market move, or economic loss recognized.
- **Next event/keeper:** no permissionless keeper/liquidation trigger can manufacture profit from
  this bug; only adverse oracle move/interest.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: preference logic error/other guards; code upgrade/migration | L | H (if real fault) | exact code_id 211 SHA-256 pinned + fresh cargo PoC/control; preflight code hash; admin can migrate/sudo only privileged | admin `thor1hmf...` can upgrade/migrate/modify config; non-privileged path fixed only by admin |
| Smart contract: arming fails because account LTV≥0.9 (`CheckAccount`) or preference already set | H (live 3 liq accts are unsafe) | L | preflight checks `ltv<0.9` and empty prefs; abort; cannot arm others | 3 live liquidatable accounts cannot be armed; 0/505 prefs |
| Market: collateral price moves up (never crosses LTV 1) or recovers after arming | H | L (no profit) | no capital-at-risk beyond dust; test with $1; abort if no adverse move; cannot force oracle | indefinite wait; opportunity cost; collateral loss if default |
| Execution: gas/RPC/nonce/key handling; fee/gas limit | L | L | dry-run default; chain-id/codehash/owner/LTV checks; fee 0/0.02 RUNE gas 400k; key env only; self-contained signer decoded by node | tx failure only costs gas; mnemonic handling user responsibility |
| MEV/front-running: no private mempool on THORChain | L | L | owner-only preference cannot be copied to steal; sign offline/trusted node; do not leak mnemonic; no profitable MEV | validator ordering/censorship only; no theft vector |
| Bridge/THORChain: native swap failure, pause, bad memo, CEX KYC/fee, RUNE depeg | M | L/M | small dust capital; test with ~$1; fallback CEX or hold RUNE; verify inbound `halted=false`; exact fees UNVERIFIED | bridge/CEX dependence could lose/delay dust; no profit anyway |
| Regulatory/legal: DoS/griefing characterization, sanctions/KYC, unauthorized interference with lender recovery | L | M | do not broadcast for material gain; public bug but intentional bad-debt/lender freeze could be hostile; jurisdiction may treat as interference; use lawful venue; not legal advice | legal/operational risk dominates any griefing benefit (which is negative) |
| Counterparty: admin `thor1hmf...` sudo/migrate/clear preferences; ghost-vault lenders/oracle | L | M | code/config preflight; no privileged path used; admin could clear preferences but not needed for attacker profit | admin intervention could unblock liquidation (no attacker upside) |
| Token/oracle: collateral denom/depeg, enshrined oracle price prints, interest accrual | M | M | only dust collateral; live state values captured; no oracle manipulation; event gate is the blocker | oracle/price move not controllable; down move harms borrower collateral |

**Worst-case loss:** if an attacker tries the path with a dust $1 account, loss = gas ~$0.04 +
collateral minus borrowed funds retained (on max-LTV default at C=$1, ~$0.37 net) ≈ **~$0.41** per
$1 dust position; if they add collateral/repay, loss is market move on collateral + gas. No
third-party funds are at risk from the attacker's own account; protocol/lenders bear tail bad-debt
risk only if a borrower arms and defaults. No upside; NO-GO.

## 9. Execution package

Files under `broadcast/`:
- `ex58_preference.py` — chain-native Python 3 stdlib script: ABCI/REST preflight (chain id, code
  211 hash, contract info/config, account ownership, empty prefs, LTV<0.9, denom path), builds
  `MsgExecuteContract` JSON, pure Python BIP39/BIP32 m/44'/931'/0'/0/0 + secp256k1 ECDSA RFC6979 +
  Cosmos protobuf SignMode DIRECT signing; read-only default; broadcast only with gate/key.
- `run.sh` — wrapper default `--dry-run`; `preflight|plan|--dry-run|simulate`; `--broadcast` requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and `THOR_MNEMONIC`/`THOR_PRIVATE_KEY`.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `messages.json` — exact execute JSON with placeholder account + alternative zero-balance Repay.
- No keys/secrets; no node_modules; Python stdlib only.

Exact commands (from `broadcast/`):
```bash
export THOR_ADDRESS="<your-thor-address>"
export THOR_ACCOUNT_ADDR="<your-ghost-credit-account-address>"  # optional: script auto-selects owner account
./run.sh preflight
./run.sh --dry-run          # read-only plan, no signing
./run.sh simulate           # attempts read-only mode; gateway lacks /simulate, prints plan
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export THOR_MNEMONIC="<mnemonic-from-env>"
./run.sh --broadcast        # guarded; NO-GO warning; sends only SetPreferenceMsgs for own account
```
Preflight/expected output: `evidence/broadcast_preflight_safe_account.log` (chain `thorchain-1`,
code hash `aeeee4ce...`, account owner match, LTV 7e-9 safe, empty prefs, message JSON);
`evidence/broadcast_plan.log`, `evidence/run_sh_dry_run.log`; abort on liquidatable account:
`evidence/preflight_abort_liquidatable_account.log` (`adjusted_ltv=1.5779 >= 0.9`); broadcast gate
abort: `evidence/broadcast_abort_gate.log`; tx decode validation: `evidence/tx_decode_validation.json`.
Simulation/fork: no local CosmWasm VM run in this verification pass beyond fresh cargo tests
(`evidence/cargo_poc_tests.log`, `cargo_negative_control.log`); TX protobuf decode + real signature
SignDoc verification passed; public gateway `/cosmos/tx/v1beta1/simulate` unavailable (HTTP 501/400,
documented `UNVERIFIED` in simulate output).
Private-mempool submission command: non-EVM none; submit directly via `./run.sh --broadcast` using
`THOR_RPC_URL`/`THOR_API_URL` pointed at your own/trusted node/LCD if desired (no key in files).
Rollback/exit plan: broadcast fails/reverts → state unchanged, gas only; preference persists until
owner clears/replaces it; to recover if account later becomes unsafe, owner must include repayment
or add collateral while clearing preference because `Account` requires `CheckAccount < 0.9`; do not
arm an account you may need to liquidate/close; no third-party recovery path. Worst-case loss as
above.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive numbers/facts:
- Exact deployed bug live (`code_id 211`, hash `aeeee4ce...`); fresh PoC tests pass (2/2) and
  negative control passes; but **owner-only** preference and `Account` CheckAccount `<0.9` means
  only own safe account can be armed.
- Live height 29,200,458: **505 accounts, 180 non-empty, 3 liquidatable, 0 preferences**; 3
  liquidatable accounts are unsafe (LTV 1.41–1.58) so cannot be armed and are not attacker-owned;
  aggregate debt $384,666.64, collateral $775,682.39; 2 raw-underwater accounts $0.21 shortfall.
- **Expected attacker profit now = $0; max = $0**; min capital ~$1.04 from scratch (or ~$0.009 gas
  if account exists); no flashloan; no loop; no fixed maturity (event-gated indefinite).
- **Decisive blocker:** this is a lender/liquidator DoS with **no positive-net unprivileged value
  transfer**. The dossier's positive-net "borrower keeps borrowed funds / lender shortfall" framing
  ignores that the borrower must own overcollateralized collateral (max borrow 0.63C; at LTV 1
  collateral remains ~1.43× debt), loses collateral on default (~−0.37C vs initial C), and cannot
  arm another user's account or an already-unsafe account (3 live accounts). No permissionless
  trigger exists (enshrined oracle; future ~10% move/interest) and 0/505 accounts armed.

**What flips the verdict to GO:** (1) discovery of a live, externally controllable/stealable path
to profit from the preference or from an already-armed account (none; 0 prefs; owner-only), or a
permissionless way to manufacture the liquidation threshold that yields net positive value after
collateral cost; (2) a live account owned/controlled by attacker already near liquidation with
preference set and a positive exit (would still require attacker collateral, not protocol theft);
or (3) a protocol change (admin sudo/migration) making preferences non-owner-only or enabling
attacker solvency extraction. Absent that, NO-GO. This is **not** a false negative: the bug exists
and is verified, but its realization harms lenders/liquidators without an attacker payoff.

**Residual caveats for parent:** no keys/secrets used; all evidence read-only (ABCI/REST/cargo
tests/unsigned decode); fresh cargo compile took ~6m13s in /tmp and target cleaned; public gateway
`/simulate` unavailable; exact ETH<->THORChain swap fees/min not quoted; no mnemonic/key stored in
output. Dossier is wrong on economic direction and transient liquidatable count, not on code
existence.

## 11. Evidence index

| File | Contents / height |
|---|---|
| `evidence/block_29200458.json`, `evidence/liveness.json` | pinned THORChain block 29,200,458 header/time/hash + live head |
| `evidence/fresh_state_29200458.json`, `evidence/rpc_reads.json` | ghost-credit config/code211/contract info, counts (505/180/3/0), aggregate values, top liquidatable, 3 account details |
| `evidence/fresh_vaults_29200458.json` | 30 ghost-vault configs/status/balances and code hashes 69/211/216/220 |
| `evidence/difference_table.json` | dossier vs live differences and recomputed old 23 liq sums |
| `evidence/calculations.md` | no-positive-net math, min capital, trigger threshold, loops |
| `evidence/cargo_poc_tests.log` | fresh `cargo test ... audit_preference` at commit 8a15301: 2 passed |
| `evidence/cargo_negative_control.log` | fresh `invalid_preference_does_not_block_liquidation`: 1 passed |
| `evidence/source/contract.rs`, `account.rs`, `interface.rs`, `README.md` | source equivalence to code 211 hash |
| `evidence/tx_decode_validation.json` | node `/cosmos/tx/v1beta1/decode` accepted our MsgExecuteContract tx; SignDoc verified against real tx sig |
| `evidence/broadcast_preflight_safe_account.log`, `broadcast_plan.log`, `broadcast_simulate.log`, `run_sh_dry_run.log`, `preflight_abort_liquidatable_account.log`, `broadcast_abort_gate.log` | guarded package preflight/dry-run/abort outputs |
| `evidence/routes_prices_fees.json`, `funding_exit_routes.md` | THORChain inbound/network/pool params, prices, ETH<->THORChain routes/fees/caveats |
| `evidence/UNVERIFIED.md` | oracle/event timing, simulate endpoint, swap fees/min, source compile, economic proof |

**UNVERIFIED blockers:** (1) oracle/interest timing to threshold and absence of permissionless
trigger (no simulate/price-path endpoint); (2) public gateway `/cosmos/tx/v1beta1/simulate` not
implemented (preflight/plan + decode validation instead); (3) exact ETH<->THORChain native swap
fees/minimum + CEX fallback fees not retrieved; (4) independent compile of deployed wasm not re-run
(code hash + fresh source tests match commit); (5) economic no-profit conclusion is analytical from
deployed rules/live state + fresh PoC, not a failed PoC.
