# EX-252 — OGX (Organix) — EOS mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:00:09Z / EOS head block `538558395` (LIB `538558393`, id `2019bfb94915df70029fd8f7d7bdb45885ea066ce9b88cd5022ef6edf533ca6f`)
**Dossier:** `extractables/conditional/EX-252-ogx-transferstle-collateral-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`core.ogx::transferstle` really does bypass the OGX collateral lock enforced by `transfer`: on exact-mainnet-WASM local Leap v5.0.3, normal `transfer(90,000 OGX)` from an indebted account reverts `cannot transfer staked or escrowed OGX`, while `transferstle` succeeds and a fresh recipient can mint another 16.7814 OUSD against the same 90,000 OGX collateral (3 hops → 68.9902 OUSD; post-bypass `issuesynths` reverts `Amount too large`). **However mainnet issuance is dead-gated by stale admin-only oracle rates:** pinned live `currrundrate` still has OGX timestamp `1705494099` (2024-01-17), OUSD `1606288382` (2020-11-25), latest row `1722129992` (2024-07-28), while `rate_stale_period = 604800 s`; at head time 2026-12-30 latest age is **76,467,647 s** (~126 stale periods). Local exact-WASM with those stale timestamps reverts `issurmsynths` with **`A synth or OGX rate is stale`**. Only `core.ogx` active authority (threshold-1 key `EOS5Fv...` + `core.ogx@eosio.code` + `pools.ogx@eosio.code`) can call `setrate`/`uptratelist`; there is no permissionless refresh. **Live expected value now = $0.00.** Even if rates were refreshed, live DEX exit is worth far less than the dossier's `$42.03`: OUSD trades at ~$0.000328 USDT on Defiswap 637 (42.03 USDT / 128,155 OUSD), 1,000 OUSD exits for only 0.3245 USDT or ~24.9 EOS (~$1.32) via OGX/EOS, and each collateral-reuse hop requires a fresh EOS account costing **1.018 EOS (~$0.054)** RAM versus ~**0.440 EOS (~$0.023)** exit value per 16.78 OUSD hop → every hop loses ~$0.030 before CPU/NET. **NO-GO: admin-only gate + negative conditional loop economics.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** EOS mainnet `aca376f206b8fc25a6ed44dbdc66547c36c6c33e3a119ffbeaef943642f0e906`, head block `538558395` (`2026-12-30T02:00:09Z`, block id `2019bfbbc66234a89556e469ec3fdec0e6f8cb4830041bdd1c841f2dbf2242bb`), LIB block `538558393` (`2026-12-30T02:00:08Z`, id `2019bfb94915df70029fd8f7d7bdb45885ea066ce9b88cd5022ef6edf533ca6f`). Dossier pin was `538208029` (`2026-12-28T01:20:26Z`). Raw: `evidence/fresh_chain_info.json`.
- **Deployed code (live `get_code_hash`, unchanged from dossier):**
  `core.ogx` `8056c9df22aad6e91cd65caa78281cd22983e9b022387d8e1e6ffbb9dabda0c7`; `log.ogx` `0dfaa58e...29bd6`; `pools.ogx` `9a202618...9220`; `organixtoken` `f6a29390...3623`; `switch.ogx` `3ecf74ec...375`. Raw: `evidence/eos_code_hashes_fresh.json`. ABI (48 actions, includes `transferstle`, `issurmsynths`, `issuesynths`, `transfer`, `setrate`, `uptratelist`): `evidence/core_ogx_abi_fresh.json`.
- **Exact bug path in deployed code:** `transferstle(from,to,quantity,memo)` requires `auth(from)` and routes to the generic transfer helper without the `transfer` locked/escrowed OGX guard (decompiled handler `f_ef→f_hl→f_gl` vs `transfer` `f_uh→f_gl` rejecting `cannot transfer staked or escrowed OGX`). It mutates `accounts[from/to].OGX` without updating `issuancedata/debtledger`; recipient can `issurmsynths` against the same OGX collateral.
- **Live state at pin (raw `evidence/core_ogx_live_state_fresh.json`, `eos_authorities_fresh.json`):**
  - Value accounts unchanged: `synth.ogx` 23,626,391.03701771 OGX; `reward.ogx` 20,226,760.35696347 OGX; `pools.ogx` 5,823,070.80622297 OGX; `switch.ogx` 456,377.81352716 OGX; `admin.ogx` 12,590,671.20857113 OGX; `fee.ogx` 50,949.22971106 OUSD; `organixtoken` 4.44440000 OUSD.
  - Supplies / config: OGX 213,905,593.80134227; OUSD 1,293,762.75962781; OBTC 2.30920625; OEOS 171,664.55399769; `issuancecfg.issuance_ratio=12500000` (12.5%).
  - Oracle rates at pin: `currrundrate` has 22 rows, **latest timestamp `1722129992` (2024-07-28)**; `8,OGX rate=149168 ts=1705494099`; `8,OUSD rate=100000000 ts=1606288382`; `exratecfg.rate_stale_period=604800`, `oracle_future_limit=360`. Head time minus latest rate timestamp = **76,467,647 s** (~126.4 stale periods) — unchanged from dossier.
  - Authority: `core.ogx@active` threshold 1 key `EOS5FvkeUWSrJ1nj8AqNkpcUrKJtpnTG7RRnfh9jNAqLWec32wi1G` + accounts `core.ogx@eosio.code`, `pools.ogx@eosio.code`; owner same key. No public permission; no permissionless action updates `currrundrate` (`setrate`/`uptratelist`/`delrate`/`freezerate` are core contract authority actions).
  - Protocol global status=1 active; code unchanged; path exists but issuance blocked by rates.
- **Fresh exact-WASM reproduction:** copied the 5 mainnet WASM/ABI into `broadcast/wasm/`; `./broadcast/local_poc.sh` re-verified SHA-256 hashes equal live `get_code_hash` on all 5 contracts and reproduced the full 3-hop exploit: attacker 100,000 OGX → 18.64600000 OUSD; normal `transfer` 90,000 OGX reverts lock; `transferstle` succeeds; user1/user2 user3 each mint 16.78140000 OUSD against the same 90,000 OGX; final OUSD supply 68.99020000; attacker additional `issuesynths` 1 OUSD reverts `Amount too large`. Log: `evidence/local_exact_wasm_poc_fresh.log`.
- **Fresh stale-rate negative control:** on the same exact WASM, setting `8,OGX` timestamp `1705494099`, `8,OUSD` `1606288382`, `8,OBTC` `1705494099` makes first `issurmsynths` **fail with `A synth or OGX rate is stale`**. Log: `evidence/local_exact_wasm_stale_rate_control.log`.

### Dossier vs live difference table

| Item | Dossier claim (block 538208029) | Live observation (pin 538558395) | Difference |
|---|---|---|---|
| Code hashes | 5 exact hashes | identical 5 hashes | none |
| Value balances / supplies | as listed | identical | none |
| Oracle rates | stale since 2024-07-28; OGX ts 1705494099 | identical; latest 1722129992; age 76,467,647 s | none (staleness only older) |
| `transferstle` behavior | bypasses lock; local exact-WASM | verified again fresh local exact-WASM | none |
| DEX reserves (Defiswap 637/663/636, Defibox 878/887/885) | 42.0324 USDT/128,155 OUSD etc. | identical reserves at pin | none |
| `net_usd` | 42.03 "conservative immediate stable exit" from draining OUSD/USDT pool | **wrong**: 42.03 USDT is the pool's entire USDT reserve; requires near-infinite OUSD; 1,000 OUSD → 0.3245 USDT or ~$1.32 via OGX/EOS; OUSD spot ~$0.000328 | Dossier overstated realizable value by orders of magnitude |
| Loop cost | "EOS CPU/NET/RAM costs are negligible" | live RAM 0.00033979 EOS/byte × 2,996 B = **1.018 EOS (~$0.0537) per fresh account**, > 0.440 EOS (~$0.0232) exit value per hop | Dossier wrong; loop net negative |
| Gate | admin/refresh | admin-only confirmed; no public permission; no schedule | unchanged, decisive |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → EOS:** No major trustless native ETH↔EOS bridge is verified for this campaign. Primary practical route: swap ETH→USDT on Ethereum (Uniswap V3/Curve, ~$1-3), send USDT to a CEX supporting EOS (e.g., Binance/OKX/Bybit), withdraw EOS to the attacker EOS account (fixed withdrawal fee usually <$1, time ~10-60 min, minimum ~$10-20). Fallback: cross-chain DEX aggregator/bridge that supports EOS (live quote required), or CEX fiat/card purchase of EOS. **Live CEX/bridge quote UNVERIFIED — no route transaction executed; fixed cost alone exceeds any realistic gross from this finding.** Raw planning only; no key-bearing URLs in files.
- **EOS → ETH (repatriation):** sell synthetic/OUSD to OGX on Defiswap 663, sell OGX→EOS on Defiswap 636 / Defibox 878 (or any OUSD/USDT market 637), sell EOS on CEX for USDT, withdraw USDT to Ethereum, swap USDT→ETH. Fixed CEX/withdrawal costs (~$1-5) + AMM fee/slippage make any small extraction uneconomic.
- **Gas token acquisition:** EOS is the native CPU/NET/RAM token; acquire EOS via the CEX route or DEX swap (e.g., ETH→USDT→EOS). New EOS account RAM: live `eosio/rammarket` base 74,918,553,338 RAM / quote 25,456,611.1790 EOS → 0.00033979 EOS/byte (0.34795 EOS/KB); account RAM usage 2,996 bytes (`organixadmin`) → 1.018 EOS/account; CPU/NET stake additional.
- **Net repatriated value now:** **$0.00** (no issuance possible at stale rates). Conditional on fresh rates, single 100k-OGX issuance yields ~18.646 OUSD → ~$0.0258 through the best exit; loop per-hop value ~$0.0232 vs $0.0537 RAM alone → negative. Funding bridge/CEX fixed cost further dominates. No bridge is executed for this NO-GO.

## 3. Private mempool / front-running

- **EOS has no private mempool, Flashbots-style bundle, or MEV relay.** Mitigation: submit via your own node/trusted API, keep the sequence explicit/back-to-back in as few blocks as possible, avoid publishing unsigned transactions, use minimal slippage/size, and monitor mempool-less block producer ordering. EOS block producers may include transactions in a block; `auth(from)` on `transferstle` prevents a copycat from moving your OGX. The only gate is the admin-only oracle refresh; on live state no transaction is broadcastable at all.
- Copycat analysis: a third party who holds OGX could run the same exploit if rates were fresh, but they cannot steal your collateral (`transferstle` requires your account auth) and profit is negative after account RAM; front-running incentive negligible.

## 4. Flashloan feasibility

Tested every hypothesis; final determination = **impossible atomically on EOS; non-atomic funding only; economics negative.**

1. **Atomic flashloan of required asset (OGX or OUSD):** EOS Antelope has no Aave V3/Balancer V2/Morpho/Euler/DEX-pair flash primitive and no verified EOS flash-lending contract exists for OGX/OUSD; `core.ogx` is WASM on EOS, not EVM, so no EVM flash loan can execute `core.ogx::transferstle` in a callback. **Impossible** (no lender/interface exists; exact on-chain search in dossier and no EOS lending market observed).
2. **Acquisition-only flashloan (borrow EOS/OGX to acquire collateral, repay from OUSD sale):** No EOS flash lender for EOS/OGX; brightness/account resources (RAM/CPU/NET) cannot be flash-borrowed from any verified contract. **Impossible.**
3. **LP/receipt/PT token flashloan:** `pools.ogx`/`organixtoken` LP/staking tokens exist but no flash lender or callback primitive; not applicable. **Impossible.**
4. **Flashloan + collateralized loop:** No lending market accepts OGX/OUSD as collateral with flash leverage; no verified borrow source. **Impossible.**
5. **Cross-chain / non-atomic substitute (best funding):** acquire OGX on EOS DEX with own capital. Live buy of 100,000 OGX across Defiswap 636 (3,440.8962 EOS / 1,715,562.356 OGX) and Defibox 878 (4,150.8529 EOS / 2,070,691.944 OGX) at 0.3% assumed fee costs **206.5672 EOS ≈ $10.905**; selling 100,000 OGX back returns **205.3623 EOS ≈ $10.841** → round-trip loss **1.2050 EOS ≈ $0.0636** before tx CPU/NET (`evidence/eos_ogx_roundtrip.json`). This is within the $500 budget ($10.91 + RAM), but the admin stale-rate gate blocks issuance; even with fresh rates, the single issuance exits for ~$0.0258 (below the $0.0636 round-trip loss) and each additional hop loses ~$0.0305 on RAM alone. **Non-atomic, not flashloanable, net negative.**
6. **Final:** `flashloan_feasible=false`, provider `none (EOS Antelope has no atomic flashloan venue; non-atomic DEX purchase ~206.57 EOS for 100k OGX is best funding)`, `flashloan_fee_usd=0`. **Impossible**, not unnecessary (live issuance is blocked; conditional non-atomic route loses money).

## 5. Minimum capital and loopability

- **Current live minimum capital to extract:** effectively **$0 executable / no path** (issuance reverts stale-rate; `transferstle` alone only moves one's own collateral, no external value). Conditional non-atomic minimum capital (if an admin refreshed rates): **~$10.91** for 100,000 OGX (206.5672 EOS) + ~$0.054 RAM per fresh hop account + CPU/NET; under $500 budget, but expected net negative.
- **Loopability:** **not economically loopable.** Binding constraints: (a) admin stale gate blocks even loop 1; (b) each collateral-reuse hop requires a fresh debt-free EOS account (debt persists on prior accounts; cannot reuse an account), costing 1.018 EOS RAM (~$0.0537) + CPU/NET; (c) each hop mints 16.7814 OUSD whose best live exit is 0.4404 EOS (~$0.0232); (d) DEX depth/slippage further reduces marginal exit.
- **Cumulative curve (conditional on fresh rates, live reserves, 0.3% AMM fee assumption):**
  - 1 hop (16.7814 OUSD): gross exit 0.4404 EOS ($0.0232); RAM cost 1.018 EOS ($0.0537) → **-$0.0305** before CPU/NET (plus initial buy/sell round-trip loss $0.0636).
  - 60 hops (1,000 OUSD): gross exit 24.92 EOS ($1.315); RAM cost 60.66 EOS ($3.203) → **-$1.888**.
  - 119 hops (2,000 OUSD): gross exit 47.39 EOS ($2.502); RAM cost 121.33 EOS ($6.405) → **-$3.903**.
  - 238 hops (4,000 OUSD): gross exit 86.34 EOS ($4.558); RAM cost 242.65 EOS ($12.81) → **-$8.252**.
  - 596 hops (10,000 OUSD): gross exit 170.33 EOS ($8.992); RAM cost 606.63 EOS ($32.03) → **-$23.03**.
  - Break-even is never reached (marginal loss linear in RAM cost; asymptotic USDT pool max $41.99 requires ~infinite OUSD; asymptotic OGX/OUSD→EOS max $25.58 requires infinite OUSD and millions of accounts). Stop condition: do not start; loss grows with each hop. If OUSD re-pegs above ~$0.0032 per OUSD (2.3× current $0.001385 exit) and RAM stays, per-hop becomes positive; none of this is live because of the stale gate. Full arithmetic: `evidence/eos_exit_economics.json`, `eos_ogx_roundtrip.json`.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** **$0** (stale admin gate blocks `issurmsynths`/`issuesynths`/`exchange`). Dossier's `net_usd=42.03` is not reachable: it equals the entire USDT side of Defiswap 637; input 10,000 OUSD (596 hops, ~$32 RAM cost) yields only 3.034 USDT. Best exit route for 1,000 OUSD is ~24.9 EOS = ~$1.315. Conditional max realistic net is ≤$0 and the loop loses money.
- **Protocol-held value not reachable:** `synth.ogx` 23,626,391 OGX, `reward.ogx` 20,226,760 OGX, `pools.ogx` 5,823,070 OGX, `admin.ogx` 12,590,671 OGX, `switch.ogx` 456,377 OGX are auth-gated; `transferstle` requires `auth(from)` so cannot move them.
- **Sibling table (live checks):**

| Target | Chain | Address/account | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| `core.ogx` (bug contract) | EOS | `core.ogx` code hash `8056c9df...` | protocol OGX ~62.8M; OUSD supply 1.29M | $0 now (gate); conditional negative | NO-GO stale admin gate | `eos_code_hashes_fresh.json`, `core_ogx_live_state_fresh.json` |
| `pools.ogx`/`switch.ogx`/`organixtoken` | EOS | code hashes unchanged | `pools.ogx` 5.82M OGX; `switch.ogx` 456k OGX | $0 (auth-gated; no transferstle) | sibling code family checked, no companion bug | `eos_code_hashes_fresh.json`, dossier classes |
| BSC OGX ERC20 + Pancake pair | BSC | token `0xe74D730C3DDeadA91Eadd74E0EF49dC6F9b56603`; pair `0x28E11051fCfA33722B7f6514cAbBf1494f6E08B7` | totalSupply 168,255,702.114086; reserves 12.0553 WBNB / 12,207,598.6175 OGX at BSC block 142,285,509 (owner `0x0d8650...`, code size 3,715) | $0 (no issuance/lock logic, no bridge to core.ogx) | separate token family | `bsc_family_fresh.json` |
| Defiswap/Defibox exit pools | EOS | markets 636/637/663; pairs 878/885/887 | OUSD/USDT 42.03 USDT/128,155 OUSD; OGX/OUSD 258,900.8 OGX/19,645.2 OUSD; EOS/OGX 3,440.9/1,715,562 and 4,150.9/2,070,692 | $0 live; conditional gross limited/negative | exit venues verified live | `eos_dex_liquidity_fresh.json` |
- **Duplicate/overlap check:** searched all 416 `pocs/INDEX.csv` rows and existing `execution-campaign/reports/`; only EX-252 targets OGX/Organix; no other EX covers EOS core.ogx. BSC OGX is not a duplicate path. No prior EX report GO overlaps.

## 7. Timing, locks and maturity

- **Gate:** admin-only oracle refresh. `setrate`/`uptratelist` require `core.ogx` active permission; not callable by unprivileged actor; no permissionless trigger exists (per action map and local exact-WASM check). The stale state has persisted since 2024-07-28 (~76.5M s) across dossier and fresh pin; no scheduled refresh known.
- **Maturity / locks:** no lock maturity; `maturity_days=0`, `maturity_date=""` because no executable live position and no scheduled unlock. `transferstle` itself is instant and permissionless with `auth(from)` but yields no external value at stale rates.
- **How to be first / manufacture:** cannot manufacture; no oracle updater contract/callback. If the admin ever refreshes rates, a watcher could react, but expected net is negative (see §5), so no date to wait for. **What would flip:** (1) admin refreshes all synth/OGX rates to fresh timestamps, **and** (2) OUSD exit value rises >~$0.0032/OUSD (2.3× current) or RAM/account cost drops enough to make hops positive, **and** (3) capital/size below $500 still reaches ≥$5 net after tx/CPU/NET/CEX costs. None holds today.
- **Dated calendar:** T0 (live 2026-12-30) = stale gate blocks issuance, no action; no T_gate known (admin discretion); no maturity; exit/repatriation not applicable ($0).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `transferstle` lock bypass path fixed/changed or core.ogx upgraded/paused | L | H | Live code hashes verified at pin; local exact WASM reproduces; re-check hash before any run | L |
| Oracle/admin gate: rates stay stale or are refreshed only by admin; no permissionless trigger | H | H | Verified live stale; local stale control; do not attempt; monitor `currrundrate` | H (blocking) |
| Market: OUSD depegged/exit liquidity far below face value; DEX price impact | H | H | Live reserves/spot + exact curve arithmetic; do not count face value; max exit $1.32/1,000 OUSD | H (blocking) |
| Execution/EOS resources: RAM price ~1.018 EOS/account; CPU/NET; account creation; tx failure | H | M | Live RAM market read; compute per-hop negative; no tx signed/broadcast | H |
| MEV/front-running: no EOS private mempool; copycats could race if fresh rates | L | M | Own node/trusted API; `auth(from)` prevents collateral theft; no tx on live state | L |
| Bridge/repatriation: no verified trustless ETH↔EOS bridge; CEX KYC/fee/time/counterparty | M | M | CEX route documented; fixed costs > profit; no bridge executed; UNVERIFIED live quote | M |
| Regulatory/legal: jurisdiction/sanctions/KYC/token classification of OUSD/OGX | L | M | Read-only research only; no broadcast; consult counsel if state changes | L |
| Counterparty/admin: core.ogx key/authority controls rates and code; protocol accounts inaccessible | H | H | Authority map verified; `transferstle` auth(from); treat protocol funds as out of reach | H |

- **Worst-case loss:** $0 live (no transaction possible/none signed). If a user forced local reproduction, only local nodeos resources (no mainnet funds). Conditional if rates refreshed and someone trades: worst case loses full 100,000 OGX purchase (~$10.91) + 1.018 EOS RAM per hop + CPU/NET + CEX funding/repatriation fees (~$1-5), with no legal/ethical claim on protocol accounts; no profit.

## 9. Execution package

- **Files:** `broadcast/run.sh` (guarded wrapper, default dry-run read-only live preflight; broadcast requires env keys + confirmations and still aborts on stale rates), `broadcast/ogx_attack.sh` (chain-native `cleos` signed-action script reading `EOS_PRIVATE_KEY`/`ATTACKER_ACCOUNT` from env only; preflight checks chain id/code hash/stale rates), `broadcast/local_poc.sh` (exact-mainnet-WASM Leap v5.0.3 reproduction using bundled `wasm/`), `broadcast/local_stale_control.sh` (exact-WASM stale-rate negative control), `broadcast/unsigned_actions.json` (placeholder unsigned action skeleton), `broadcast/wasm/` (5 exact WASM + 5 ABI), `broadcast/README.md`. Evidence in `evidence/`.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-252-ogx-transferstle-collateral-bypass/broadcast
  ./run.sh --dry-run            # read-only live preflight; prints STALE gate, expected NO-GO, exit 0
  ./local_poc.sh                # exact-WASM local exploit with fresh-rate model (needs nodeos+cleos)
  ./local_stale_control.sh      # expected nonzero exit: A synth or OGX rate is stale
  # guarded broadcast (NO-GO; aborts on live stale rates):
  # export EOS_PRIVATE_KEY=... (env only), ATTACKER_ACCOUNT=..., CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES
  # ./run.sh --broadcast
  ```
- **Env names only:** `EOS_RPC_URL`, `EOS_PRIVATE_KEY`, `ATTACKER_ACCOUNT`, `RECIPIENT_ACCOUNT`, `OGX_AMOUNT`, `CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE`. No keys/secrets in files or logs; local PoC uses only the public nodeos dev key and local `/tmp` chain.
- **Preflight / expected output / abort:** chain id exact; 5 code hashes exact; `currrundrate` latest timestamp age > 604800 s → prints `GATE: STALE`; local stale control exits 19 with `A synth or OGX rate is stale`; local PoC prints 5× `code_hash_ok`, balances, 68.99 OUSD, `=== POC COMPLETE ===`. Abort on any code hash/chain mismatch, stale rates in broadcast, missing accounts/keys, or action failure.
- **Private mempool:** none on EOS; mitigation documented in §3. Do not use public EOS APIs for signed transactions; use own node/trusted API and minimal exposure. No broadcast occurred.
- **Rollback/exit plan:** live state nothing signed/broadcast; no funds at risk. If the admin gate ever flipped and one hop executed: 10,000 OGX + minted OUSD remain on attacker, 90,000 OGX on recipient; original account retains debt and is liquidatable after 60 s; burn/abandon OUSD, retrieve OGX from recipient if accessible; worst-case loss = 90,000 OGX + RAM + fees. No bridge lock.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — confidence HIGH.** Decisive verified blockers:
1. **Admin-only stale oracle gate:** live `currrundrate` unchanged at pin (`latest 1722129992`, age 76,467,647 s > 604800 s); `issurmsynths`/`issuesynths`/`exchange` revert `A synth or OGX rate is stale` (proved on exact mainnet WASM locally); `setrate`/`uptratelist` require `core.ogx@active` threshold-1 key + eosio.code accounts, with no public permission and no permissionless trigger. We cannot manufacture the gate.
2. **Dossier economics wrong / conditional loop negative:** `net_usd=42.03` is the USDT reserve, not realizable output; live OUSD spot ~$0.000328 USDT; best OUSD→OGX→EOS exit yields ~$1.315 per 1,000 OUSD (~$0.001385/OUSD). Each collateral-reuse hop needs a fresh EOS account (1.018 EOS ≈ $0.0537 RAM) and mints 16.7814 OUSD worth 0.4404 EOS (~$0.0232) → **-$0.0305/hop** before CPU/NET; initial 100k-OGX buy/sell round-trip loses ~$0.0636 vs ~$0.0258 OUSD exit. No capital/loop reaches $5 net under $500; expected live net = **$0.00**.
3. **Protocol funds not reachable:** `transferstle` requires `auth(from)`; 62.8M OGX in protocol accounts cannot be moved by attacker; BSC OGX ERC20 is a separate family with no bridge to `core.ogx`.

**What would change the verdict:** an admin oracle refresh with fresh timestamps, plus OUSD exit re-pegging above ~$0.0032/OUSD (or much cheaper EOS account resources), plus a profitable size/loop that clears ≥$5 net after CEX/bridge/CPU/NET costs. Until then the path is an invariant break with no realizable live value. Residual caveat for parent: dossier confidence MEDIUM should be recorded as NO-GO HIGH with the stale admin gate and corrected exit economics; CEX/bridge live quote is UNVERIFIED.

## 11. Evidence index

- `evidence/fresh_chain_info.json` — pinned EOS head `538558395` (`2026-12-30T02:00:09Z`), LIB `538558393` id/timestamp/producer.
- `evidence/eos_code_hashes_fresh.json` — live `get_code_hash` for 5 contracts.
- `evidence/core_ogx_abi_fresh.json` — live `core.ogx` ABI (48 actions, 28 tables incl. `currrundrate`, `transferstle`).
- `evidence/eos_authorities_fresh.json` — `core.ogx@active/owner`, `organixtoken`, pools/switch/synth/reward/fee/log authorities.
- `evidence/core_ogx_live_state_fresh.json` — live `global`, `currrundrate`, `issuancecfg`, `exratecfg`, `stat`, `balances` at pin.
- `evidence/eos_dex_liquidity_fresh.json` — live Defiswap markets 636/637/663, Defibox pairs 878/885/887 reserves.
- `evidence/defiswap_sample_swap_tx.json` — sample live Defiswap swap action trace (transfer-to-contract memo swap, `defislogsone swaplog`).
- `evidence/eos_ram_fresh.json` — live RAM market (`74,918,553,338 RAM` / `25,456,611.1790 EOS`).
- `evidence/eos_prices_fresh.json` — DefiLlama EOS $0.05279167, USDT $0.99904.
- `evidence/eos_exit_economics.json` — full exit curve, RAM cost, break-even arithmetic.
- `evidence/eos_ogx_roundtrip.json` — 100k OGX buy/sell round-trip cost/proceeds/loss.
- `evidence/bsc_family_fresh.json` — BSC token/pair live check at block 142,285,509.
- `evidence/local_exact_wasm_poc_fresh.log` — fresh exact-WASM exploit reproduction (5 code hashes + 68.99 OUSD).
- `evidence/local_exact_wasm_stale_rate_control.log` — fresh exact-WASM stale timestamps → `A synth or OGX rate is stale`.
- `evidence/broadcast_dry_run.log` — `./run.sh --dry-run` preflight output (GATE: STALE, NO-GO).
- **UNVERIFIED:** live CEX/bridge ETH↔EOS quote/fee/time (blocker: no trustless bridge/CEX API access in campaign; fixed-cost estimate only; irrelevant to NO-GO since expected value $0). Defiswap/Defibox AMM fee exact value: used conservative 0.3% assumption; sample swap behavior is consistent with ~0.2%, so conclusions are conservative. EOS CPU/NET per new account not quantified separately — RAM alone already makes each hop negative. New EOS `currrundrate`/admin refresh not observed (none exists; live state unchanged).
