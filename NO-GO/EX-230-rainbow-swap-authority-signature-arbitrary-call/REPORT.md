# EX-230 — Rainbow Swap (Rainbow routing wallet authority-signature arbitrary call) — TON

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:02:36Z / TON masterchain seqno **115083759**
**Dossier:** `extractables/conditional/EX-230-rainbow-swap-authority-signature-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The authorization bug is **real and re-derived live**: Rainbow routing wallets share code hash
  **`da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd`** (unchanged at fresh pin
  **seqno 115083759**, gen_utime 1798596156 = 2026-12-30T02:02:36Z); `contract.fc` accepts a forged
  `jetton_transfer_notification` (`0x7362d09c`) whose `jetton_sender` equals stored owner when a
  signature over `(rainbow_wallet, jetton_wallet)` verifies under the embedded pubkey
  `0xff69…1e43`. The signature is not bound to query_id/destination/body/effect, and the public
  unauthenticated `GET https://api.rainbow.ag/api/best-route` still issues valid signatures for
  victim-owned wallets (R1/R2 USDT and R1 non-whitelist DACIK verified live).
- **Local sandbox at fresh pin (exact live code/data BOC + live API signatures)** reproduced the
  arbitrary call: USDT and DACIK exploit tx exit code **0**, outbound message body forwarded verbatim;
  random signature and wrong-source controls exit **8802**. So the bug is not fixed.
- **But there is no extractable value at current state.** Both sampled active Rainbow wallets hold
  **zero jettons at rest**: R1 16 jetton wallets all balance 0; R2 4 all balance 0. Native TON
  balances are only **0.004563585 TON ($0.0031)** and **0.004061089 TON ($0.0027)** and are **not
  spendable** by the arbitrary call (message value 0 + mode 64 carries inbound remainder only; contract
  balance untouched). Jettons held *in flight* during a victim multi-hop swap could be drained, but
  that requires victim activity plus winning TON asynchronous ordering; the largest observed recent
  swap output in R1's last 20 events is **12.1 USD₮ (~$12.09)** and R1's last activity was
  2026-12-26T04:55:32Z (3.88 days before the pin); R2 last active 2026-12-12T11:28:38Z.
- **Expected net now $0.00; max realizable now $0.00; minimum setup capital ~1.5 TON = $1.01**
  (fits $500 budget easily, but setup spend is unrecoverable against zero balances). No atomic
  flashloan primitive exists on TON (asynchronous actor model) and capital is dust, so flashloan is
  unnecessary/inapplicable. No permissionless trigger for external value; no loop/time-accruing
  stream, no lock/maturity. **NO-GO** due victim-dependent conditional + no at-rest value; the core
  signer/contract bug should be fixed for ecosystem safety, but it is not a live-profit execution.

## 1. Dossier re-derivation against live state

**Pins.** Dossier pin: TON masterchain seqno **114626300** (evidence
`account_state_pinned_seqno_114626300.json`, `tonapi_status.json` last_known_masterchain_seqno
114626300). Fresh pin: **115083759**, root_hash `zjJFsaClPyCnwZL35wXWp572c0ZGEGzy04RiqX2UGbc=`,
file_hash `2ETHWp5d9PEsKZLaVowOIugVIIg8LhfathzwSp8F0=`, gen_utime **1798596156**
(2026-12-30T02:02:36Z) (`evidence/masterchainInfo.json`). Delta 457,459 masterchain seqnos.

**Deployed code/data re-read at fresh pin (`account_R1_115083759.json`, `account_R2_115083759.json`).**
- R1: `EQC_p3VVDYEHfCUTu9wKiWZCA3IOx4xYdmGxjSEsBSIeoDJ4` /
  `0:bfa775550d81077c2513bbdc0a89664203720ec78c587661b18d212c05221ea0`, owner
  `0:bf3a5635006135917f701a5a31efc5791b0f61225d63313bc84cde1200efdfd6`, status active,
  balance **4,563,585 nanoTON = 0.004563585 TON**, code BOC cell hash
  **`da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd`** (835-byte BOC),
  data BOC cell hash `4453af0a9dbda38f035a65af8963bf360bc333c34992d676d19cec1b07b2801b`
  (same as dossier data hash `RFOvCp29…`), last tx lt 125623672000032.
- R2: `0:0df2215ce7a2cc0a898e08def81f9fd794785e4b990b77d3b9d315ddc864890b`, owner
  `0:0db94d02bdb7fa9e329aaaf86433aeed67c919082475d4d741455bfb28145acb`, status active,
  balance **4,061,089 nanoTON = 0.004061089 TON**, same code hash `da0a9b…79cd`, data hash
  `c13daf5628d6834560371a9222579a9a0ccdd88ba52f8dc99454e92e4154dcfc`; no effects dict.
- R1 storage parsed: shard_offset 0, owner = O1, effects_dict non-empty cell (23 bits) — no at-rest
  jettons; R2 storage: shard_offset 0, owner = O2, effects_dict null.
- No factory/proxy/admin/upgrade function in the routing wallet per dossier and deployed code; each
  instance is a per-owner contract. No upgrade/pause guard found.

**Bug path in deployed code (from `contract.fc` + handler sources at repo commit `e2a9de4`; exact
deployed code hash matches dossier compile verify).**
- `recv_internal`: for non-owner sender with `op == 0x7362d09c` (`jetton_transfer_notification`),
  loads `jetton_received_amount`, `jetton_sender`; if `jetton_sender == owner_address` calls
  `handle_owner_jetton_transfer_notification(query_id, msg_sender_address, in_msg_body)`.
- That handler loads `forward_payload` from `in_msg_body`, loads a 64-byte `signature` ref, calls
  `verify_jetton_wallet_signature(msg_sender_address, signature)`, which checks
  `check_data_signature(workchain+R.hash || workchain+jw.hash, signature, embedded_pubkey)` — binds
  only `(rainbow_wallet, jetton_wallet)`.
- It then trusts payload fields: stores arbitrary `effects_dict` at key
  `(listen_wallet, listen_sender, query_id)` (can overwrite pending effect) and sends arbitrary
  `destination` with arbitrary `body` via `send_raw_message(message, 64)` (message value 0, mode 64;
  carries remaining inbound value). Thus arbitrary call **as the Rainbow Wallet**, including sending a
  TEP-74 `0xf8a7ea5` transfer to its own jetton wallet to move jettons to attacker, or overwriting an
  in-flight effect key.

**Live API signer behavior (`evidence/api_verification.json`, raw responses `api_R1_usdt.json`,
`api_R1_dacik.json`, `api_R2_usdt.json`, derivation RPC `derivation_rpc.json`).**
- `GET https://api.rainbow.ag/api/best-route` with **no auth headers/cookies/API key** and
  `senderAddress` set to the victim owner returns `swapMessages` containing a valid 64-byte signature
  under the embedded pubkey:
  - R1 owner + USDT 10,000 (amount `10000000000`, disabled DexTypes Ston/Ston_v2): signature verifies
    for `(R1, R1 USDT jetton wallet 0:a81dde6ce205ab7ba88a5e2aa4f86457e10c0a71cdea1eb87cc5497bc8c15f52)` —
    **true**; signature `59f87827…a807`.
  - R1 owner + non-whitelist DACIK `EQDnx…DEEKB` (amount `1000000000`): verifies for
    `(R1, 0:f5c8b1b77304c39ce9f19a5cf0144dc195eb1eff115984b6796098f2bbd85593)` — **true**; signature
    `2f4d1015…810a` (same deterministic signature as dossier).
  - R2 owner + USDT 10,000: verifies for
    `(R2, 0:61e351216eb7a934a2b410ff19dd65f415ea665adf7674c83a03496299835ae2)` — **true**; signature
    `2255dff4…3503`.
- Token master `get_wallet_address` RPC results (`derivation_rpc.json`): USDT master
  `EQCxE6m…sDs` returns `0:a81dde…` for R1 and `0:61e351…` for R2; DACIK master `EQDnx…DEEKB` returns
  `0:f5c8b1…` for R1 — confirming the API signs the token-master-resolved jetton wallet. For an
  attacker-created token master, `get_wallet_address(victim_rainbow)` is attacker-controlled, so the
  API would sign `(victim_rainbow, attacker_spoof_contract)` and `spoof_wallet.fc` can send the forged
  notification from that address. **UNVERIFIED** live: we did not deploy a brand-new attacker token
  master + DEX pool to test signer acceptance of a brand-new token route; DACIK (non-whitelist) is the
  live proxy proof that non-whitelisted tokens are signed.

**Fresh sandbox exploit at pin (`evidence/fresh_verify.js`, `fresh_harness.log`,
`fresh_harness_result.json`).** Uses exact live R1 code/data BOC from `account_R1_115083759.json` and
the fresh live API signatures above. Results:
`usdt_dest_equals_R1=true`, `usdt_sig_verifies=true`, `dacik_dest_equals_R1=true`,
`dacik_sig_verifies=true`; USDT exploit tx `aborted=false`, `exitCode=0`, outbound to attacker found
and body equals a crafted TEP-74 `transfer` body exactly; DACIK exploit exit 0 and outbound body
matches; random-signature control aborted exit **8802**; wrong-source control aborted exit **8802**.
This matches the dossier's `harness_result.json` (which also passed XAUt0 + second owner + controls).

**Value-at-risk state (`evidence/exposure_summary.json`, `R1_jettons.json`, `R2_jettons.json`,
`R1_eventslimit.json`, `R2_eventslimit.json`).**
- R1: 16 jetton wallets, **non-zero count 0**; native 0.004563585 TON = **$0.00308** at TON $0.674204853.
- R2: 4 jetton wallets, **non-zero count 0**; native 0.004061089 TON = **$0.00274**.
- R1 last 20 events span ts 1794822614..1798260932 (latest 2026-12-26T04:55:32Z); 20 JettonSwap
  actions of small size: inputs 2.26–16 TON ($1.52–$10.79), outputs e.g. 12.1 USD₮,
  53.3 XROCK, 614,078 DICH, 799,795 DICH, 67,158 TRIBE, 769,195 TRUMP, 4.85 jUSDT, etc.; max observed
  stable output **12.1 USD₮ (~$12.09)**; last activity 3.88 days before pin.
- R2 has 4 events, latest ts 1797074918 = 2026-12-12T11:28:38Z; tiny tokens ROTGAR/stGRAM/CTIDAO.
- Dossier sampled 7 active instances; only R1/R2 addresses were preserved and re-read here. The
  other 5 sampled instances' addresses are not in the preserved evidence, so their live state is
  **UNVERIFIED**; dossier states all 7 shared code hash and sampled at-rest value 0.

### Difference table (dossier vs live)

| Item | Dossier claim (pin 114626300) | Live at pin 115083759 | Difference / assessment |
|---|---|---|---|
| Masterchain pin | 114626300 | **115083759**, gen_utime 1798596156 (2026-12-30T02:02:36Z) | fresh pin; 457,459 seqnos later |
| R1 code/data hash | `da0a9b…79cd` / data hash `RFOv…` | `da0a9b…79cd` / `4453af0a…` | unchanged; R1 no activity since Dec 26 |
| R2 code | same code hash | `da0a9b…79cd`, owner O2, active | unchanged |
| R1/R2 native balances | ~0.004–0.005 TON each; not drainable | R1 4,563,585 nanoTON; R2 4,061,089 nanoTON; not drainable via mode 64 | matches |
| At-rest jettons | PINDEX note "at-rest sampled value 0" | R1 16 wallets all 0; R2 4 all 0 | **confirmed zero** |
| API signer | unauthenticated GET signs (R,W) for USDT/XAUt0/DACIK, multiple owners | live still signs R1/R2 USDT + R1 DACIK; verified under pubkey; deterministic signatures for R1 | still live |
| Attacker-token path | non-whitelist token accepted; attacker master+pool can get signature | DACIK non-whitelist accepted; master `get_wallet_address` resolved; brand-new attacker master+pool **not deployed/tested** | core supported by DACIK; new-token route **UNVERIFIED** |
| Exploit harness | USDT/XAUt0/second owner PASS; controls 8800/8802 | fresh exact-BOC sandbox USDT+DACIK exit 0; controls 8802 PASS | matches |
| Economics | "cost fractions of a TON"; value = in-flight jettons; no concrete profit | setup ≈1.5 TON = **$1.01**; at-rest $0; max observed in-flight output 12.1 USD₮ (~$12.09) but no victim now; expected now **$0** | dossier under-quantified; no at-rest value; victim-dependent |
| 7 sampled instances | all same code hash, active | only R1/R2 re-read (2 of 7) | 5 others **UNVERIFIED** (addresses not preserved) |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → TON (gas token TON + setup capital):**
- Official TON Bridge (`https://ton.org/bridge`, `https://bridge-v3.ton.org/`) is **closing/closed**:
  the bridge-v3 app bundle contains the notice **"The bridge is scheduled to close. Please withdraw
  all funds"**; search result reports final shutdown 2026-09-01. Not usable 2026-12-30
  (`evidence/bridge_routes_probe.json`).
- Live aggregator probes: Symbiosis chain list includes TON id 85918 with `providers=[]` (no route);
  LiFi quote API returned HTTP rate limit (code 1005); Rango basic chains returned HTTP 401 (auth).
  No live on-chain ETH→TON quote verified — **UNVERIFIED**.
- **Recommended route/fallback:** ETH treasury → CEX (Binance/OKX) sell ETH to USDT → withdraw TON on
  TON network to attacker TON wallet, or buy TON directly with fiat/USDT. CEX withdraw fee/minimum
  and timing **UNVERIFIED** (exchange APIs require auth); risks: KYC/account, withdrawal suspension,
  network memo/tag mistakes. Alternative fallback: cross-chain aggregator once (if any) supports TON
  (e.g. Rango/Symbiosis with auth) — not verified. Gas token TON is native; setup needs ~1.5 TON
  ($1.01), but if using CEX minimum withdrawals often exceed this (e.g. exchange minimums).
- **TON → ETH (repatriation of any drained value):** drained jettons would be swapped to TON or USDT
  on TON DEX (Ston.fi/DeDust/Tonco) then sent to CEX for withdrawal as ETH/USDT; live slippage/fee and
  CEX minimum **UNVERIFIED**. Official bridge closed. For at-rest $0 there is **no exit to value**;
  realizable value is **$0**. Fallback CEX only; any non-zero potential in-flight drain would face
  TON DEX price impact/liquidity for random tokens and fixed CEX withdrawal costs, likely exceeding
  the ~$12 single-event gross value.

## 3. Private mempool / front-running

- **TON has no public pending-transaction mempool and no Flashbots-style private relay.** Messages are
  processed asynchronously by validators; external messages enter via validator API and internal
  messages are ordered by validators per account/lt. Mitigations: submit via your own TON node/direct
  API, batch the external message, time around victim message, keep the operation short and verify
  balances immediately before. No private bundle/order protection exists; state this explicitly.
- **Copycat/front-run analysis:** the authority signature for `(victim_rainbow, jetton_wallet)` is
  public and reproducible for anyone via the unauthenticated API; any attacker can copy the same
  crafted notification and race to have the victim's Rainbow wallet send its jetton transfer first.
  Because the arbitrary call is a message from the Rainbow wallet to a jetton wallet, the first
  successful execution transfers the victim's jetton balance; competitors see only when it lands or
  if they monitor pending messages; the victim's own multi-hop notification also competes. Value is
  tiny/sparse; worst-case loss for attacker is setup/gas (~1.5 TON ≈ $1.01) + any TON sent in the
  trigger message (~0.15 TON ≈ $0.10), not a victim principal. There is no way to guarantee first
  ordering; this race is an additional reason expected net is ~$0.

## 4. Flashloan feasibility

**Hypothesis 1 — atomic flashloan of required asset: IMPOSSIBLE (no same-transaction flashloan
primitive on TON) and UNNECESSARY (capital is dust).**
- TON is an asynchronous actor model: each message is processed in its own transaction/block step;
  there is no EVM-style atomic same-transaction flashloan where a contract can borrow, execute, and
  repay within one call frame. No Aave/Balancer/Uniswap-style on-chain flashloan provider exists on
  TON that we could verify; TON lending (collateralized, non-atomic) requires over-collateralization
  and cannot be flash-repaid atomically.
- The required asset for the exploit is not borrowed capital: the attack sends one internal message
  and triggers a jetton transfer from the victim's jetton wallet. Attacker needs only ~1.5 TON setup
  + message gas = **$1.01**, far below $500. No lender/interface/fee to quote; no provider verified.
- Even if a non-atomic TON loan existed, borrowing to fund setup would cost interest/fees against an
  expected $0 current return (and ~$12 maximum only if a victim happens to swap at that moment);
  not viable.

**Hypothesis 2 — acquisition-only flashloan:** **not applicable**. Attacker does not need to acquire
the victim's jettons or any traded token; attacker deploys its own token master/wallet (or spoof
contract) and the API signs the pair. Acquiring TON gas (~$1.01) is dust and self-funded; no flashloan.

**Hypothesis 3 — LP/receipt/PT token flashloan:** **not applicable**. There is no LP/receipt/PT token
in this path; the target is the victim Rainbow wallet's jetton balances and the authority signature is
not a transferable receipt token. Wrapping/holding a receipt doesn't grant the arbitrary-call
capability.

**Hypothesis 4 — flashloan + collateralized loop:** **not applicable**. There is no yield, rebate, or
loop; the exploit is a one-shot drain per victim balance. A collateralized loop on TON (e.g. supply
collateral, borrow TON) adds interest/liquidation risk and cannot create value from zero at-rest
balances; no repeatable stream.

**Hypothesis 5 — cross-chain / non-atomic variant:** the exploit path is inherently **non-atomic**
(asynchronous TON messages: spoof notification → Rainbow Wallet arbitrary call → jetton wallet
transfer → attacker jetton wallet). No flashloan is needed; best funding is self-funded TON dust
from CEX/bridge (~$1.01). Cross-chain bridge route is CEX-only/unverified as in §2; no atomic
cross-chain substitute. Contract-level evidence: fresh sandbox uses direct internal message with
balance 0.2 TON; real chain would need spoof contract funded for messages, dust.

**Final determination:** atomic flashloan **impossible** (no TON same-tx primitive) and **unnecessary**
(setup capital dust ~$1.01 << $500; no borrowed victim asset). `flashloan_feasible=false`,
`flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** ~**1.5 TON = $1.01** (at TON $0.674204853) estimated breakdown:
  ~0.3 TON contract/wallet deploy + message fees, ~0.5 TON minimal DEX pool liquidity (to have an
  attacker-token route/quote; exact DEX pool creation fee/liquidity **UNVERIFIED**), ~0.1 TON inbound
  notification forwarding, ~0.6 TON buffer for multiple messages/gas. Fits **$500** budget with huge
  margin. Attacker also needs an initial TON wallet funded via CEX/bridge; if CEX minimum withdrawal
  is e.g. 1–10 TON, actual funding minimum may be higher (UNVERIFIED).
- **Loopability:** **false**. One-shot per victim jetton balance; once drained, victim has 0 until next
  swap. No epoch/staking/miner/farm/weekly distribution/referral/compound/reinvest/vesting/streaming
  mechanism. No cumulative profit curve; no decay or break-even schedule; no maturity. Binding
  constraint: victim must perform a multi-hop swap holding jettons in flight; cannot manufacture with
  external value; no loop; profits only when victim activity happens and attacker wins ordering.
  `loopable=false`, `loops=0`, `maturity_days=0`, `maturity_date=""`.

## 6. Maximum profit and siblings

- **Optimized size / max extractable at current state:** **$0.00**. At-rest jetton balances zero for
  R1/R2; native TON balances $0.0031/$0.0027 not spendable. Conditional in-flight per-event ceiling
  observed in R1's last 20 events is **12.1 USD₮ ≈ $12.09 gross**; after estimated setup ~$1.01,
  net ~$11.08 if a victim swap of that size were intercepted and won — but no victim event is
  currently pending, frequency is sparse (R1 last activity 3.88 days before pin; R2 ~17.6 days),
  and the attacker cannot force victim action. Larger/other Rainbow wallets could hold larger
  in-flight or stuck jettons, but global enumeration not done; dossier's 7 samples all code hash
  (5 not re-read). No exit exists for zero current value; realizable value $0.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Rainbow routing wallet R1 | TON | `0:bfa775550d81077c2513bbdc0a89664203720ec78c587661b18d212c05221ea0` | 0.004563585 TON; 16 jetton wallets all 0 | $0 now | active; code hash `da0a…79cd`; last activity 2026-12-26 | `account_R1_*`, `R1_jettons.json` |
| Rainbow routing wallet R2 | TON | `0:0df2215ce7a2cc0a898e08def81f9fd794785e4b990b77d3b9d315ddc864890b` | 0.004061089 TON; 4 jetton wallets all 0 | $0 now | active; code hash `da0a…79cd`; last activity 2026-12-12 | `account_R2_*`, `R2_jettons.json` |
| 5 other dossier-sampled active instances | TON | addresses not preserved in dossier evidence | dossier says active, same code hash, at-rest value 0 | $0 (UNVERIFIED) | same code family; not re-read | dossier only; addresses UNVERIFIED |
| All other per-owner Rainbow routing wallets (no factory; permissionless state_init) | TON | each derived per owner | unknown; no enumeration by code hash completed | unknown; total capped by at-rest/in-flight jettons | same code hash family; no admin/pause; at-rest samples 0 | `contract.fc` no factory; dossier |
| Rainbow Token Launchpad | Base | EX-373 contract (not TON) | different protocol | $0 for EX-230 | name-only overlap; unrelated | `pocs/INDEX.csv` EX-373 |
| Other TON aggregators/wallets | TON | — | not same code hash/bug | — | no sibling found | dossier/repo search |

- **Total cap:** at-rest jetton balances (0 at pin) + in-flight jettons during victim multi-hop swaps
  (observed ≤$12/event); no protocol/contract treasury; native TON excluded; exit via TON DEX/CEX
  fees and random-token liquidity would erode any small gain.
- **Duplicate/overlap checks:** `pocs/INDEX.csv` contains EX-230 (Rainbow Swap TON) and EX-373
  (Rainbow Token Launchpad Base, unrelated protocol; name overlap only). Search of existing
  `execution-campaign/reports/` (EX-01..EX-223) found no Rainbow Swap/Rainbow routing wallet report
  (only incidental `rainbow` string in EX-88 evidence for a different protocol). No duplicate GO.
  Sibling of EX-373 is Base Token Launchpad not same target. No other EX shares the code hash.

## 7. Timing, locks and maturity

- **Gate:** (1) live authority API signer continuing to issue valid `(victim_rainbow, jetton_wallet)`
  signatures — verified live at pin and permissionless; (2) victim performing a multi-hop swap that
  temporarily holds jettons in the Rainbow wallet/jetton wallet or has a pending effect key — **not
  permissionlessly manufacturable** with external value; victim must act, and attacker must win TON
  ordering. The API signer can be used at any time; no epoch/report/oracle/NAV gate.
- **Locks:** none; no >24h lock, no vesting/streaming/epoch; exploit is one-shot. `maturity_days=0`;
  `maturity_date=""`. Ways to shorten/bypass: not applicable; no token lock. No repeatable time
  stream to accumulate profit; if victim swaps sporadically, cumulative expected value depends on
  unknown future victim flow and is not a contractible schedule.
- **Dated calendar:** T0 (any time, permissionless) deploy attacker token master + spoof contract +
  minimal DEX pool (~1.5 TON) and fetch API signature; T0+~1–5 min monitor R1/R2 or other Rainbow
  wallets for pending multi-hop notifications / jetton balances; T1 send trigger from spoof contract
  (~0.15 TON) when balance >0; T1+~5–10 s TON validators process notification → Rainbow Wallet
  arbitrary call → victim jetton transfer to attacker; T2 exit drained jettons via TON DEX to
  TON/USDT and CEX to ETH (unverified live quote). If no victim balance appears, stop; no maturity.
- Since current at-rest value is 0 and no victim event is pending, there is no recommended timed
  execution now.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| **Conditional victim dependency / no at-rest value — expected profit $0** | H | H | Do not execute; treat as conditional bug for ecosystem fix; only act if victim in-flight value observed and > costs | H — cannot force victim action |
| **Smart contract — arbitrary call works only if TON message sequence/effects align; bounce/failed jetton wallet** | M | M | Fresh sandbox exact-BOC test; verify victim jetton wallet balance and code before trigger; handle bounces | M |
| **MEV/ordering — TON no private mempool; competitors can copy public signature and race** | H | M | Own node/direct API, minimal latency, monitor; no private relay exists; expected value tiny | H/M |
| **Signer/API — Rainbow authority may change behavior, patch/refuse new token route, or go offline** | M | H | Check live API at T0; DACIK non-whitelist live proof; no on-chain admin to change wallet code but off-chain signer can refuse; attacker-token route UNVERIFIED | M/H |
| **Token/deployment — attacker token master/pool/spoof deploy complexity; DEX pool fees/liquidity** | M | M | Use dust ~1.5 TON; verify master `get_wallet_address` returns spoof; preflight dry-run; exact pool cost UNVERIFIED | M |
| **Market/exit — drained random jettons have thin DEX liquidity; swap/slippage/CEX min costs** | M | M | Only target liquid jettons (USDT/jUSDT); quote TON DEX; small size; at-rest 0 now | M |
| **Bridge/funding — official TON bridge closed; CEX/aggregator route live quote UNVERIFIED; KYC/custody** | M | M | Use reputable CEX; keep funding minimal; verify withdrawal network; fallback CEX only | M |
| **Execution — wrong seqno/key handling/RPC failure; TON API rate limits** | L | M | Dry-run default; env-only mnemonic; own RPC/node; preflight code hash/owner checks | L |
| **Regulatory/legal — TON/CEX jurisdiction, sanctions, KYC/AML** | L | M | Comply with CEX KYC; no victim funds at current state; do not target sanctioned entities | L |
| **Counterparty/admin — no admin/pause in routing code, but off-chain authority signer is centralized** | M | M | Verify code hash unchanged; monitor API signatures; cannot patch deployed wallet except signer behavior | M |

- **Worst-case loss:** with no broadcast **$0**. If a user proceeded on the conditional path: setup +
  trigger + pool liquidity ~**1.5 TON ≈ $1.01** (plus any TON pre-funded to spoof contract, e.g.
  0.15 TON ≈ $0.10), potentially all setup spend if no victim swap occurs or race is lost; if attacker
  seeds a larger pool, loss could equal seeded pool liquidity (not recommended; no principal at risk
  beyond dust). No funds are taken from attacker's other accounts by the contract; key compromise is
  the main tail risk for any broadcast wallet. Upside conditional max ~$11.08 net if ~$12.1 swap
  intercepted, non-repeatable/victim-dependent.

## 9. Execution package

- `broadcast/README.md` — addresses, env var names, exact dry-run/broadcast commands, expected output,
  abort conditions, explorer links, TON private-mempool reality, rollback/exit plan, prerequisite
  attacker token master/spoof contract workflow.
- `broadcast/exploit.js` — Node chain-native builder using `@ton/core`, `@ton/crypto`, `@ton/ton`:
  preflight `getContractState` code hash + stored owner; calls unauthenticated Rainbow API; extracts
  and verifies signature under embedded pubkey; builds TEP-74 drain body + forged notification +
  spoof trigger BOC; **default `--dry-run` never reads a key, never signs/sends**. Broadcast branch
  requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX230`, `SPOOF_CONTRACT_ADDRESS`, `ATTACKER_MNEMONIC`
  from env, then uses `WalletContractV4` to send trigger internal message to spoof contract;
  never prints mnemonic/key.
- `broadcast/run.sh` — default dry-run; broadcast only with exact confirmation env + mnemonic +
  spoof address + TON_RPC_URL; no keys in files. `broadcast/package.json` pins deps; user runs
  `npm install --no-audit --no-fund` locally (no `node_modules` left in package).
- `broadcast/spoof_wallet.fc` — attacker-controlled FunC spoof sender source (deploy at signed
  address; forwards notification body to victim with mode 64).
- `broadcast/unsigned_notification.json` — unsigned template BOCs generated by dry-run (no key).
- Verified dry-run command: `TON_RPC_URL=https://toncenter.com/api/v2/jsonRPC bash ./run.sh` →
  exit 0; logs victim code hash OK, API signature verifies for `0:a81dde…`, prints notification and
  trigger BOC base64, "EX230 DRY RUN: no key read, no transaction built for signing, no broadcast."
  (`evidence/broadcast_dryrun.log`). Note run.sh requires local `node_modules` (npm install).
- Broadcast command (do NOT run for NO-GO): with env above `bash ./run.sh`; abort conditions:
  code hash/owner mismatch, API error/no signed route/destination mismatch, signature fail, missing
  confirmation/spoof/mnemonic/RPC. Preflight checks are in exploit.js; no secret printed.
- Simulation evidence: `evidence/fresh_harness.log`/`fresh_harness_result.json` (exact live BOC at pin,
  exploit exit 0, controls 8802), `evidence/fresh_verify.js`, `evidence/broadcast_dryrun.log`.
  No broadcast/sign/transfer/move funds was performed.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The authority-signature arbitrary call is real and live; the code hash and
handler logic are unchanged, the unauthenticated API still signs victim wallets (R1/R2 USDT, R1
non-whitelist DACIK verified under embedded pubkey), and exact-BOC sandbox reproduction succeeds
(exit 0; controls 8802). **But at the pinned live state there is no extractable value:** R1 and R2
hold **0 jettons** across all 20 jetton wallets (16 + 4), native TON 0.00456/0.00406 TON cannot be
spent by the mode-64 arbitrary call, and no victim swap is pending. Exploitation requires a victim
multi-hop swap with in-flight jettons and winning TON ordering; the victim cannot be forced
permissionlessly (self-swap only moves attacker's own funds), the observed per-event ceiling is
~12.1 USD₮ and sporadic (R1 last active 3.88 days before pin), and cumulative expected now is $0.
- **Dossier errors/gaps:** dossier had no concrete profit/exit accounting; its "fractions of a TON"
  cost is under-specified (we estimate ~1.5 TON ≈ $1.01 with pool liquidity); dossier's 7 sampled
  instances cannot be re-read for 5 addresses (UNVERIFIED); official TON bridge is closing/closed
  and no live ETH→TON on-chain quote was verified (CEX fallback UNVERIFIED).
- **Decisive blockers:** (1) zero at-rest jetton balances on sampled active Rainbow wallets R1/R2
  at pin 115083759 and native TON not spendable; (2) path requires unforceable victim multi-hop
  swap + race; no permissionless trigger for external value; (3) no atomic flashloan primitive on
  TON and capital dust, no repeatable/time stream; (4) exit from random jettons through TON DEX/CEX
  unverified and uneconomic vs ~$12 event.
- **What would flip the verdict:** live observation of a Rainbow routing wallet holding ≥$5+ net
  drainable jettons at rest or a reliably triggerable/predictable large in-flight flow, plus live
  verified attacker-token route/signer acceptance and a priced TON exit; or evidence of stuck/
  refundable jettons in many wallets. None exists at pin; confidence MEDIUM due unverified
  brand-new attacker-token route, 5 unre-read sample instances, and CEX/non-onchain bridge quotes.
  Residual caveat for parent: the signer/contract bug is valid and potentially exploitable by an
  opportunistic attacker monitoring TON swaps; verdict NO-GO is economic/current-state, not a
  claim the bug is fixed.

## 11. Evidence index

- `evidence/masterchainInfo.json` — fresh pin masterchain seqno 115083759, root/file hash, gen_utime
  1798596156.
- `evidence/account_R1_115083759.json`, `evidence/account_R2_115083759.json` — raw TON API account
  states (code BOC, data BOC, balance, status, code/data hashes, last tx lt).
- `evidence/R1_jettons.json`, `evidence/R2_jettons.json` — all jetton wallet balances (R1 16, R2 4,
  all zero).
- `evidence/R1_eventslimit.json`, `evidence/R2_eventslimit.json` — recent events/swaps with values
  and timestamps; `evidence/exposure_summary.json` — parsed exposure, max observed 12.1 USD₮, dates.
- `evidence/api_R1_usdt.json`, `api_R1_dacik.json`, `api_R2_usdt.json` — raw unauthenticated API
  responses; `evidence/api_verification.json` — request URLs, signature hex, signed wallet
  derivation, pubkey verification true; `evidence/derivation_rpc.json` — token master
  `get_wallet_address` raw RPC responses.
- `evidence/fresh_verify.js`, `fresh_harness.log`, `fresh_harness_result.json` — local `@ton/sandbox`
  exact-BOC reproduction + negative controls (8802).
- `evidence/bridge_routes_probe.json` — official bridge shutdown notice, Symbiosis/LiFi/Rango probe
  results, CEX fallback and exit route notes; `evidence/prices.json` — TON/USDT/ETH/BNB price read.
- `evidence/economics.json` — setup cost, at-rest $0, conditional per-event ~$12, min capital $1.01,
  expected/max $0, flashloan/loop determination.
- `evidence/broadcast_dryrun.log` — live dry-run of `run.sh` (no key read).
- **UNVERIFIED:** (1) brand-new attacker token master+DEX pool signature/route acceptance (DACIK
  non-whitelist live proxy only); (2) live state of 5 other dossier-sampled Rainbow instances (addresses
  not preserved); (3) live ETH↔TON CEX/aggregator quotes/fees/minimums (official bridge closed;
  aggregators rate-limited/401/no providers); (4) exact DEX pool creation/liquidity cost (estimated
  ~0.5 TON within 1.5 TON total); (5) global enumeration of all Rainbow wallet instances by code hash.
  None changes expected net now $0 / NO-GO.
