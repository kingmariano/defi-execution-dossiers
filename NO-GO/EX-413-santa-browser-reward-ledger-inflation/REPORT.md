# EX-413 — Santa Browser reward ledger inflation — Aptos

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T05:02:27Z / Aptos ledger version 8707924571, block height 1288987122
**Dossier:** `extractables/conditional/EX-413-santa-browser-reward-ledger-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed `rewards_system` Move package at `0xa9bb...` still lets any unprivileged account self-register (`account_setup::santa_register`) and credit itself arbitrary points via `event_store::santa_points` or public setters (`reward_account::set_points_balance`, `set_cash_balance`, `account_common::add_points`, `add_cash`, repeatable `reward_management::award_verification_bonus`). Fresh local Move tests reproduce this (6/6 PASS), and the on-chain source/ABI is unchanged (`source_digest` and all 32 module bytecode SHA-256 match the audited version).

But **the inflated ledger is not value**: every coin-moving path (`claim_rewards`, `convert`, `direct_admin_transfer_coins`, `transfer_coins`) requires an admin signer (primary admin or `PERMISSION_REWARDS` delegate), the protocol's on-chain balances are only **31,607,180 octas APT = 0.3160718 APT ≈ $0.1046** with **0 USDT / 0 USDC**, `ConversionConfig.supported_coins == []`, `total_coins_distributed == 0`, `transfer_processed_events == 0`, and on-chain cash activity stopped **2026-03-20**. Off-chain BFF/payout settlement is UNVERIFIED and no permissionless conversion exists. Realizable value now = **$0**; even full admin cooperation would cap attacker payout at **~$0.098** (< $5). **NO-GO.**

## 1. Dossier re-derivation against live state

- **Dossier pin:** Aptos mainnet ledger version `8702729562`, block height `1287998706` (2026-12-29), package `rewards_system` at `0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266`, upgrade_number 6, source_digest `1F919A7E8D1FEFF8A4B6D3B2EE2F9BA5BA61208AE92EB71D58519A448001E628`.
- **Fresh pin:** ledger version **8707924571**, block height **1288987122**, timestamp **2026-12-30T05:02:27.796621Z** (`evidence/aptos_fresh_ledger.json`); differential +5,195,009 ledger versions / +990,416 block height.
- **Fresh state read (raw files in `evidence/`):**
  - Package account `sequence_number` = **40591**, auth key = package address; PackageRegistry has `rewards_system` upgrade_number **6**, 32 modules, same `source_digest`; 32 module bytecode SHA-256 list matches old snapshot with **0 changed** (`aptos_fresh_modules_summary.json`). PackageRegistry full source saved in `aptos_fresh_resources.json`.
  - `RewardManagement`: admin/treasury = `0xa9bb...`, `paused=false`, `total_points_distributed=0`, `total_cash_distributed=0`, `total_coins_distributed=0`, `transfer_processed_events.counter=0`; system config conversion_rates=100, min/max transfers unchanged.
  - `ConversionConfig`: `supported_coins=[]`, `global_pause=false`, `emergency_admins=[]`.
  - `EventStore`: cash_events **86,112**, points_events **6,016,924**, **conversion_events=0**, system_events 347, cash_unique_users 27,979, last cash event `1774013052858679` µs = **2026-03-20T13:24:12Z**, last points event `1765366746070` µs.
  - `AdminRegistry`: `total_admins=10`; table items 10, all `is_active=true`, permissions `0x0102030405`, max_daily_rewards 1,000,000, max_batch_size 1000, failover_enabled true, heartbeat_timeout 60s (`aptos_fresh_admins.json`).
  - Balances (indexer current_fungible_asset_balances): primary admin **29,707,180 octas APT**; 10 delegates **100,000 × 9 + 1,000,000 = 1,900,000 octas**; total **31,607,180 octas = 0.3160718 APT**; **0 USDT, 0 USDC** across all 11 accounts. At live APT $0.330766 (CoinGecko simple; DefiLlama $0.325772) total = **$0.10455** ($0.10297).
  - `VerificationBonus.bonus_points = 1000`; primary `RewardAccount` exists with 0 balances.
- **Code re-derivation from canonical on-chain PackageRegistry source (`evidence/sources/*.move` in dossier, same digest/modules):**
  - `event_store.move:2093` `public entry fun santa_points(user, points: vector<u64>, ...)` — only checks account exists, batch lengths, and rate limiter; applies tier multiplier `(point_amount * points_multiplier)/100`, then `account_common::add_points` and updates `RewardAccount.points_balance`; no cap, no attestation, no admin check. Comment explicitly says "allows users to record their own points events without admin signature".
  - `account_setup.move:163` `santa_register(user, display_name)` — public entry self-initializes profile/account/reward account (`activate_self_registered_account`).
  - `reward_account.move:1007` `public fun set_points_balance(user_addr, points)` and `:1027` `set_cash_balance` — public, no auth, no signer; callable by any published Move module (all 32 modules have `friends=[]`). `account_common.move` public `add_points/add_cash/subtract_points/subtract_cash` similarly unguarded. `reward_management.move:672` `public fun award_verification_bonus(account)` — no caller check, repeatable (+1000 points).
  - **Admin-gated coin paths:** `reward_account.move:647` `claim_rewards<CoinType>` calls `admin_delegation::verify_permission(admin_addr, PERMISSION_REWARDS)`, checks points >= points_to_claim, then `reward_management::transfer_coins` (`reward_management.move:553`) which requires `RewardManagement` at admin (only primary admin holds it) and withdraws coins from admin signer. `reward_tracking.move:305` `convert(admin, ...)` and `:1015` `direct_admin_transfer_coins` require admin permission and primary-admin assertions (`verification_account::deduct_points/cash` asserts signer==@admin). `direct_claim_coins` is an empty no-op.
  - No unprivileged role escalation found (delegate_admin requires @admin; admin_delegation helpers only alter queues/counters of existing admins).
- **Dynamic reproduction:** copied `aptos_poc` to `/tmp` and reran `aptos move test --skip-fetch-latest-git-deps`: **6/6 PASS** (`evidence/aptos_move_test.log`): user self-register + `santa_points` credits 1,000,000,000 points; attacker module calls public setters (999,999,999 cash / 888,888,888 points etc.); 3× `award_verification_bonus` = 3000 points; 100-event randomized batch credited; 1000 randomized cash setter values applied; control `claim_rewards` aborts `permission_denied(1)` = `0x50001` (327681).
- **Reconciliation table:**

| Dossier claim | Fresh live observation | Difference |
|---|---|---|
| Pin ledger 8702729562 / block 1287998706 | Pin ledger 8707924571 / block 1288987122, 2026-12-30T05:02:27Z | +5.195M ledger versions; state unchanged |
| Package v4.3.0, upgrade 6, 32 modules, digest 1F919A... | Same upgrade 6, 32 modules, same digest; 32/32 module sha256 unchanged | none |
| EventStore 86,112 cash / 6,016,924 points / 0 conversion, last cash 2026-03-20 | Same exact counters and last cash timestamp | none |
| Primary admin 0.2970718 APT; delegates 0.019 APT; 0 USDT/USDC | Same octas (29,707,180 + 1,900,000) and 0 stablecoins; total $0.1022 at dossier $0.3233 → $0.1046 at live $0.330766 | price-only delta |
| `supported_coins=[]`, transfer_processed_events=0, total_coins=0 | Same | none |
| Payout conditional on admin/off-chain claim | Same; admin gate live; BFF still off-chain/unverified; no on-chain activity since 2026-03-20 | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Aptos:** Routes checked: **LayerZero/Aptos Bridge** legacy Stargate Aptos Bridge (Ethereum contract `0x50002CdFe7CCb0C41F519c6Eb0653158d11cd907`, Aptos chain id 108, constructor endpoint `0x66A71Dcef29A0fFBDBE3c6a460a3B5BC225Cd675`), **LayerZero V2** Aptos EndpointV2 `0xe60045e20fc2c99e869c1c34a65b9291c020cd12a0d37a00a53ac1348af4f43c` (EID 30108); **Wormhole Token Bridge** (Aptos core bridge `0x5bc11445584a763c1fa7ed39081f1b920954da14e04b32440cba863d03e19625`); **Celer cBridge** (USDC/USDT/WETH etc on Aptos); **Circle CCTP USDC via Wormhole**; CEX fallback. Gas token APT is acquired by swapping bridged USDC/ETH on Aptos DEXes (Liquidswap/PancakeSwap Aptos/Thala) or CEX withdrawal.
- **Fees/time/minimum:** ~$0.10–$1 per bridge (estimate; **UNVERIFIED live quote** — LI.FI `/chains` lists only EVM chains and returns no Aptos, so no live union quote; LayerZero/Stargate seconds–minutes, Wormhole minutes, CCTP ~15s–19min). **All fixed bridge fees exceed the entire protocol on-chain balance ($0.105).**
- **Aptos → ETH:** Same routes reversed / CEX deposit-sell-withdraw. Bridge fixed fees + minimums exceed the $0.105 on-chain total; no economic repatriation.
- **Net repatriated value:** $0 (no extractable amount; bridge fees exceed any hypothetical on-chain payout).

## 3. Private mempool / front-running

- **Aptos has no public pending-transaction mempool or Flashbots-style MEV relay.** It is a leader-based BFT chain: transactions are submitted via REST to a fullnode, which forwards to the validator mempool/leader. Name the route: submit through your own fullnode or a direct validator REST endpoint; use nonce replay protection (or sequence number); single/few transactions; verify via simulation (`aptos move simulate` / local Move test).
- **Copycat analysis:** A copycat can also call `santa_points`/public setters (the exploit is permissionless), but there is nothing to steal on-chain — balances are just ledger numbers, coin transfers require admin. If the off-chain BFF ever honored forged points, a copycat could race the same ledger write; however no BFF linkage is verified and on-chain program is dormant. Worst-case loss is gas only (~$0.003–$0.007).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **Not applicable / unnecessary.** The attack requires **no token principal**; only APT gas (~0.02–0.03 APT ≈ $0.0066–$0.01). There is no ERC-20/Move asset to borrow; no Aave/Balancer/Uniswap flashloan exists on Aptos Move, and Move lending protocols (Aries/Echelon) cannot flash-borrow APT for an arbitrary callback in a single permissionless entry in the way this bug requires. Even if gas were flash-funded, it does not create a coin payout path.
2. **Acquisition-only flashloan:** Not applicable; attacker acquires no token/position. Only APT gas, obtained from existing funds / bridge/CEX; no flashloan needed.
3. **LP/receipt/PT token flashloan:** Not applicable; the inflated asset is a non-transferable ledger number in `RewardAccount.points_balance`/`cash_balance` and `AccountData`, not an LP/receipt/PT token. There is no token to flash-borrow or collateralize.
4. **Flashloan + collateralized loop:** No collateral/lending loop exists; points/cash cannot be deposited as collateral on-chain (no conversion market; `supported_coins=[]`). Repeating `award_verification_bonus` or `santa_points` loops points only and does not create coins or yield; admin-gated payout bounds any hypothetical coins to admin balance.
5. **Cross-chain / non-atomic substitute:** Not needed; attack is 1–2 Aptos transactions (register then points call). Funding from ETH via bridge is non-atomic and costs more than any possible on-chain gain; the only "value" is conditional off-chain/admin settlement, which cannot be forced.

**Final determination:** flashloan **unnecessary / not applicable** (no principal; capital is gas dust ~$0.01). `flashloan_feasible=false`, `flashloan_provider="none (no principal/flash venue on Aptos; gas dust only)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Minimum capital:** on-chain attempt requires a funded Aptos account: ~0.02 APT for two entry txs (10,000 gas units × 100 octas/gas × 2 = 2,000,000 octas = 0.02 APT) + ~0.01 APT account/storage = **~0.03 APT ≈ $0.01** (under $500). All-in from ETH includes bridge fixed fee/minimum ≥$0.10–1 (UNVERIFIED) — still under $500 but pure loss because payout is $0. No token acquisition, no slippage, no flash fee, no lock.
- **Loopability:** **false**, `loops=0`. The wallet write (`santa_points`/setters/`award_verification_bonus`) is repeatable in principle (e.g., `award_verification_bonus` +1000 per call; 100 events/day rate limit on `santa_points`), but **none of it is convertible to coins** without admin signature. Cumulative value curve is flat at **$0** for any number of loops; there is no break-even and no time-accruing payout. Even if one assumed admin cooperation once, max is ~$0.098 (primary admin APT) — still < $5. No maturity date; not `maturity_gated`.

## 6. Maximum profit and siblings

- **Optimized size:** The forged balance can be set to any `u64` (up to 2^64−1) or 10^18+ cash, but on-chain payout is capped by the admin's coin balance and admin consent. Fresh primary admin APT = 0.2970718 APT ≈ **$0.09826**; delegates 0.019 APT ≈ $0.00628 (no RewardManagement); 0 USDT/USDC. Thus max theoretical payout even with admin signing = **~$0.098** (before gas); max **realizable unprivileged = $0**. Off-chain BFF pool size is not observable on-chain; if it existed and honored forged points, payout caps are off-chain and **UNVERIFIED**.
- **Sibling table:**

| Target | Chain | Address / scope | Live balance / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| Santa Browser `rewards_system` package (primary) | Aptos | `0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266` | 0.3160718 APT total ($0.1046), 0 USDT/USDC | $0 (max $0.098 with admin signature) | LIVE fresh read; ledger inflation proven 6/6; admin gate live |
| Other packages at same account | Aptos | 32 modules only, PackageRegistry has only `rewards_system` | n/a | $0 | Fresh modules/resources read; 32 modules all rewards_system |
| Other Santa packages | Aptos/other | None found in dossier discovery (only package 0xa9bb; GitHub no source; DefiLlama adapter same address) | n/a | $0 | Dossier lineage; no new package discovered |
| `SANTA` token on Polygon/Base | Polygon/Base | ERC-20 token (not Santa Browser rewards package) | Guave router dust EX-220 ~$0.041 | $0 | Unrelated token/contract; distinct from this target |

- **Overlap/duplicate check:** `pocs/INDEX.csv` has only EX-413 for Santa Browser/Aptos reward ledger; no other Aptos finding (grep shows EX-220's SANTA token is an unrelated ERC-20 dust sweep on Polygon/Base). No EX-01..EX-223 report targets Santa Browser or `0xa9bb...` (`grep` empty). No overlap/duplicate GO.
- **Caps:** admin-signer gate, zero USDT/USDC, 0.316 APT treasury, dormant on-chain conversion (`supported_coins=[]`, last event 2026-03-20), unverified off-chain BFF.

## 7. Timing, locks and maturity

- **Gate:** No oracle/epoch/timing gate for ledger inflation (permissionless now). The value gate is the **admin signer / off-chain BFF settlement** — a privileged actor who will not act; cannot be manufactured permissionlessly (control test aborts `permission_denied`). No victim action can force it (no user-triggered coin transfer; `claim_rewards` needs admin as signer).
- **Locks > 24h:** none; `maturity_days=0`, `maturity_date=""`. No token/position acquired, no cooldown/vesting.
- **Dated calendar:** T0 now register + inflate points (cost ~$0.01) → no on-chain payout event exists → no exit/repatriation. Waiting does not change the admin gate; on-chain activity has been dormant since 2026-03-20 (~9.5 months). Not `maturity_gated`; no future date creates a permissionless payout.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: public setter/points path fixed or restricted by upgrade | L | H | Fresh module SHA-256 matches audited 32 modules; package upgrade_number 6; local tests 6/6 | Owner (single admin) can upgrade anytime; re-check digest before any action |
| Market: no market/exit for points; ledger not redeemable | H | H | Confirmed `supported_coins=[]`, `total_coins_distributed=0`, conversion_events=0, 0 USDT/USDC | Realizable value $0 |
| Execution: tx fails/out of gas or account not registered | L | L | Preflight via REST + `santa_register` first; gas ~0.003–0.007; simulate locally | Gas loss only (~$0.01) |
| MEV/front-run: copycat calls same permissionless setter | M | L | No value to steal on-chain; copycat only wastes gas; no private mempool on Aptos | Zero value loss; if off-chain BFF existed, race possible (UNVERIFIED) |
| Bridge: ETH→Aptos funding and return costs/minimums | H | H | Bridge fees/minimums > entire $0.105 protocol balance; do not bridge; use existing Aptos account if any | Net negative if bridging from ETH |
| Regulatory/legal: claiming rewards via forged ledger could be fraud if off-chain payout honored | M | H | No off-chain claim attempted; bug is protocol authorization flaw; do not interact with BFF | Legal/fraud exposure if off-chain payout pursued |
| Counterparty/admin: single admin controls upgrade, pause, payout; admin dormant and won't co-sign | H | H | Admin gate verified live; no permissionless bypass found; `paused=false` but irrelevant to payout | No forced payout; program dormant |
| Token behavior: no token; AptosCoin/USDT/USDC transfers admin-only | L | L | Balances verified 0 USDT/USDC; APT only ~$0.105 | No token appreciation path |

- **Worst-case loss:** gas only ~0.03 APT ($0.01) on Aptos; if funding from ETH via bridge, fixed bridge fee/minimum ($0.10–$1+, UNVERIFIED) is lost; total worst-case **~$0.01–$1.01**, no collateral/lock/principal. No upside.

## 9. Execution package

- `broadcast/README.md` — full commands, env var names, addresses, entry functions, expected output, abort conditions, explorer links, private-mempool note, rollback/exit.
- `broadcast/preflight.py` — read-only REST preflight: reads ledger version, package resources, asserts exact `source_digest`, `supported_coins=[]`, `total_coins_distributed=0`, prints admin count; exits non-zero on state change.
- `broadcast/run.sh` — dry-run default (runs preflight, prints no-payout warning); optional `SIMULATE=YES` invokes `aptos move simulate` (requires Aptos CLI profile); never broadcasts on dry-run.
- `broadcast/submit.sh` — guarded chain-native Aptos CLI (`aptos move run`) signed-tx script reading `APTOS_PRIVATE_KEY`/`APTOS_ACCOUNT_ADDRESS`/`APTOS_REST_URL` from env only; double confirmation `CONFIRM_BROADCAST=YES` and `I_UNDERSTAND_NO_PAYOUT=YES`; runs preflight first.
- `broadcast/tx_plan.json` — exact entry function signatures/args/effects and alternative public setters; notes admin-gated payout paths.
- **Exact commands:** see README (`./run.sh` preflight/dry-run; `./submit.sh` guarded broadcast).
- **Expected output:** preflight prints `package_upgrade_number=6`, `supported_coins=[]`, `total_coins_distributed=0`, `transfer_processed_events=0`, `total_admins=10`, then dry-run message; local Move test log 6/6 PASS.
- **Abort conditions:** digest/upgrade changed; supported_coins non-empty; total_coins_distributed or transfer counter non-zero; account lacks gas.
- **Rollback/exit plan:** no position/token/lock; simply stop. Residual APT stays in account; do not bridge dust back.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

Decisive verified blockers:
1. **No permissionless value realization:** all coin-moving functions (`claim_rewards`, `convert`, `direct_admin_transfer_coins`, `transfer_coins`) require an admin signer (primary admin or delegated permission); control test proves attacker `claim_rewards` aborts `permission_denied(1)` = 0x50001. The bug only writes ledger numbers.
2. **On-chain treasury < $5 and zero stablecoins:** fresh balances total **0.3160718 APT ≈ $0.1046** (primary admin 0.2970718 APT ≈ $0.0983; delegates 0.019 APT) and **0 USDT / 0 USDC**; `supported_coins=[]`, `total_coins_distributed=0`, `transfer_processed_events=0`, conversion events 0, last cash event 2026-03-20. Best-case full admin-cooperative payout ~$0.098, still far below $5.
3. **Off-chain BFF settlement UNVERIFIED and dormant:** client/website uses off-chain BFF (`api.santabrowser.com/quests/bff/v1`) not proven to read on-chain `RewardAccount`; program has had no on-chain claims/transfers since 2026-03-20; cannot be triggered or verified on-chain.
4. **Not loopable/time-accruing:** points/cash inflation loops yield $0; no conversion, no maturity date, no permissionless payout stream.
5. **Bridge economics:** ETH↔Aptos bridge fixed fees/minimums exceed the entire on-chain balance; no economic funding/repatriation.

What would flip the verdict: a live, permissionless or admin-signed claim route that honors the forged on-chain ledger and pays **> $5** net after gas/bridge, or on-chain admin balances/funded `ConversionConfig.supported_coins` with an unprivileged trigger; none exists at the pin.

**Residual caveats for parent:** off-chain Santa BFF/website payout rails and browser client were not audited (UNVERIFIED); our live Aptos bridge quote is UNVERIFIED (LI.FI has no Aptos; fixed fees estimated); local Move tests run on copied canonical source, not bytecode-level replay; no broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/aptos_fresh_ledger.json` — live ledger info (version 8707924571, block 1288987122, timestamp 2026-12-30T05:02:27Z).
- `evidence/aptos_fresh_account.json` — package account sequence 40591 / auth key.
- `evidence/aptos_fresh_resources.json` — full raw resources (PackageRegistry source, RewardManagement, ConversionConfig, EventStore, AdminRegistry, VerificationBonus), 2.58 MB.
- `evidence/aptos_fresh_state.json` — parsed live state + indexer primary balance + recent tx check + sample user.
- `evidence/aptos_fresh_modules_summary.json` / `aptos_fresh_modules_raw.json` — 32 modules, sha256 list, 0 changed vs audited.
- `evidence/aptos_fresh_admins.json` — AdminRegistry table items and delegate balances (9×100k +1×1M octas).
- `evidence/aptos_move_test.log` — fresh `aptos move test` 6/6 PASS, including admin-permission control.
- `evidence/economics.json` — prices, balances, gas estimates, realizable vs theoretical value arithmetic.
- `evidence/bridges.json` — ETH↔Aptos route addresses, fee/time notes, live gas price, private mempool note.
- **UNVERIFIED:** off-chain BFF payout honoring forged on-chain ledger; live Aptos bridge fee quote; browser client/payout rails; no funded broadcast performed.
