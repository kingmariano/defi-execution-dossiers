# EX-156 — Bagel Finance V2 — TON

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM (mechanism + live state HIGH; negligible-margin economics / CEX funding MEDIUM) · **State checked at:** 2026-12-24T20:56:34Z / masterchain seqno 113972725
**Dossier:** `extractables/executable_now/EX-156-bagel-finance-v2-escrow-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Bagel's TON escrow masters implement `REGISTER_DEPOSIT 0x3a8f7c12` and `WITHDRAW_JETTON 0x1f045490`
  with only record/lock/owner checks; the lock preimage is the public constant `cell("ton")` and the
  withdrawal pays caller-chosen basket amounts to caller-chosen destinations without binding to the
  1-unit deposit or the main vault. Any wallet can register 1 unit and drain all baskets of an escrow.
- Fresh live state at masterchain seqno **113972725** (2026-12-24T20:56:34Z) is unchanged from the
  dossier pin: all 22 escrow/vault/basket-wallet accounts have identical code and data hashes and
  balances. Fresh sandbox execution drains **TDI_Es** STON+DUST, hidden **Escrow-001** DUST and
  **Escrow-002** STON+DUST end-to-end; the four library-code jetton wallets (STORM/NOT/DOGS/PX) have
  an on-chain library cell (`ba2918…`) and prior successful mainnet `transfer#0f8a7ea5` transactions.
- Optimal live basket set: **TDI_Es (3) + Escrow-001 (1) + Escrow-002 (2)**; skip TOI_Es's 5 dust
  baskets (~$0.072 total; swap gas ~$0.22 > value) and empty TONP_Es. Real DEX exit quotes:
  STON 3.950242651 TON + DUST 2.631744473 TON (DeDust) + STORM 1.130216667 TON = **7.712203791 TON**.
- After live-cost execution (0.576602 TON: exploit ~0.3366 + swap gas 0.22 + misc 0.02), 1Click
  TON→ETH quote for 7.8356 TON gives **$5.6482 expected** (min $5.5917 at 1% slippage), minus
  ~$0.517 initial 0.7 TON funding ≈ **$5.13 expected net now** (max ~$5.18; at 1% bridge min ~$5.07).
- Minimum all-in capital is **~$0.52** (0.7 TON funding; fits $500). No lock/gate/role. Flashloan is
  unnecessary (capital dust; TON TVM has no atomic flashloan wrapper). **GO only if CEX funding
  (OKX/Binance account) or an existing TON balance is available**; the permissionless Symbiosis/
  Changelly route has a 0.05 ETH minimum (~$77) and roundtrip cost ~$2.7, which would turn net < $5.

## 1. Dossier re-derivation against live state

- **Chain/identity:** TON mainnet (workchain -1 masterchain). Fresh head before reads:
  `seqno=113972725`, `root_hash=a621528cb89ee5f4bbf605f204555d374590bccab226bf1030c42fbcef79ed4a`,
  `gen_utime=1798145794` (2026-12-24T20:56:34Z); head after reads `seqno=113972781`,
  `root_hash=9b6e8dc9bb052af2c991c5795b0f93a03875ba6539e444664517bdb6b3968705`. Raw reads:
  `evidence/fresh_head_before.json`, `evidence/fresh_head_after.json`, `evidence/fresh_states.json`.
- **Code/data unchanged:** all 22 accounts in `evidence/fresh_vs_dossier.json` have
  `same_code=true`, `same_data=true`, `balance_delta=0`, `status=active`:
  TDI_MAIN `0:2711…afc`, TDI_ESC `0:5106…4ab`, TOI_MAIN `0:5814…c04`, TOI_ESC `0:8c1a…cb1`,
  TONP_MAIN `0:fe2b…55b`, TONP_ESC `0:9f9e…771`, TDI_STON/DUST/STORM wallets `0:4d06…`, `0:51fc…`,
  `0:540d…`, TOI REDO/CATS/NOT/DOGS/PX wallets, TDI main wallets, ESC001 `0:0a9d…c9e`,
  ESC002 `0:265d…773`, ESC001_DUST `0:cecb…`, ESC002_STON `0:1f6b…`, ESC002_DUST `0:0f87…`.
- **Bug path confirmed in pinned code (hashes above):** `REGISTER_DEPOSIT` stores
  `(lockHash, msg.sender, amount=1, msg_value_credit, ts)` without receiving/verifying any jetton;
  `WITHDRAW_JETTON` requires `hash(lockPreimage)==stored lockHash` (preimage `"ton"`),
  `msg.sender==stored owner` (error 411/413), then for each `(basketIndex uint8, payoutAmount coins)`
  sends a raw TEP-74 `transfer#0f8a7ea5` from the escrow's basket wallet to caller-supplied
  destination/response addresses. No destination allowlist, no payout ≤ deposit binding, no actual
  swap/main-vault accounting. Main vaults correctly apply proportional mint/redeem formulas; the
  exploitable boundary is the escrow.
- **Fresh dynamic proof (`evidence/sandbox_fresh.js`, `sandbox_fresh_result.json`, `.log`):**
  exact fresh code/data cells loaded at `now=1798146000`:
  - `TDI_Es` full entries i0 STON `8519551749`, i1 DUST `4260690925`, i2 STORM `413370137867`:
    registration exit 0; escrow sends 3 TEP-74 transfers; STON/DUST complete with notifications
    (`8519551749`/`4260690925`); STORM library leg hits sandbox TVM `NIP` insupport (exit 6), not a
    chain failure; mainnet last transaction of the STORM wallet is a successful `0x0f8a7ea5`
    transfer (exit_code 0, `evidence/library_wallet_last_tx.json`).
  - `Escrow-001` full DUST `1495987495`: exits all 0, full transfer + notification.
  - `Escrow-002` STON `1291191642` + DUST `859162717`: exits all 0, both transfers + notifications.
  - `TOI_Es` corrected mapping i0 NOT, i1 PX, i2 REDO `1273683400`, i3 DOGS, i4 CATS `591526619719`:
    standard REDO/CATS transfers succeed (exits 0); NOT/PX/DOGS are library-code legs whose last
    mainnet `0x0f8a7ea5` txs all exited 0 (`library_wallet_last_tx.json`).
  - Negative controls: wrong secret → exit 411; different caller → exit 413; no registration → no
    transfer (2 wallet/escrow txs, exit 0); registration value probe: 0.005/0.008 TON fail/bounce
    (exit -14 / aborted), 0.009 and 0.02 TON succeed.
- **Difference table:**

| Dossier claim | Live observation (pin seqno 113972725 / block) | Difference / impact |
|---|---|---|
| TDI/TOI/Escrow001/002 total gross **$5.778** at 2026-12-23 DefiLlama prices | Fresh oracle gross **$5.673569** for all four escrows (optimal 3-escrow set ~$5.60 oracle; real DEX exit **7.712204 TON = $5.6438** at live TON $0.731795) | Prices moved (STON $0.2931, DUST $0.2874, STORM $0.001993, PX $0.006027, TON $0.7318); gross ~$0.13 lower |
| TOI_Es entries `(2,CATS 591526619719)`, `(4,REDO 1273683400)` (§4) | Basket index 2 = REDO wallet `0:51d75aac…`, index 4 = CATS wallet `0:3369247e…`; dossier entries fail (exit 706 insufficient balance) | **Dossier mapping bug**; corrected entries in §1; TOI skipped economically anyway |
| Registration cost **0.005 TON** | 0.005 and 0.008 TON fail/bounce at fresh state; 0.009 TON first success; package uses 0.02 TON (excess refunded) | Dossier understated minimum; no net effect when all baskets processed |
| STORM/TOI legs static only | Library cell `ba2918…` exists on mainnet; 4 wallet last txs `0x0f8a7ea5` success exit 0 (STORM source TDI_ESC) | Confirms mainnet resolvability; still `UNVERIFIED` in sandbox due emulator NIP |
| Net **$5.1–5.4** after 0.4–0.6 TON gas, no exit/funding costs | All-in **$5.13** after exploit 0.3366 + swap gas 0.22 + misc 0.02 + 1Click 1.56% + CEX funding ~$0.007 | At lower end of dossier range; thin margin, must include exit/funding to stay >$5 |
| 4 escrows total ~$5.78 | 3-escrow optimal DEX exit $5.6438; TOI dust skipped because swap gas > value | Cost optimization improves net vs draining all 4 blindly |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → TON (gas token):**
  - **Primary (needed for >$5 net): CEX route** — send native ETH on Ethereum to an OKX (or Binance)
    account (Ethereum gas ~$0.003 at 0.1019 gwei / ETH $1546), sell ETH→USDT/TON (OKX spot ~0.1%),
    withdraw **0.7 TON (GRAM)** on TON network: OKX withdrawal fee **0.0013 TON**, minimum **0.01 TON**
    (`evidence/cex_funding_fee_notes.json`, 2026-12-24 snapshot; Binance fallback fee 0.02 TON, min
    0.06 TON). Arrives ~1–5 min. All-in funding cost for 0.7 TON: **$0.5123 market + $0.00464 trade
    + $0.00095 withdrawal + $0.0033 L1 deposit gas = $0.5212** (see `economics.json`). Requires a KYC
    exchange account; failure modes: withdrawal suspension, memo/address format error, taker spread.
  - **Fallback (permissionless, economically insufficient at this size):** Symbiosis/Changelly
    `POST https://api.symbiosis.finance/crosschain/v2/quote`, ETH chainId 1 → GRAM TON chainId 85918:
    amounts 0.005/0.01 ETH rejected (`Amount is below the minimum` + direct TON bridge temporarily
    unavailable); 0.05 ETH works: input $77.22 → output **103.757980620 TON** ($75.80), fee/spread
    **$1.42**; roundtrip with 1Click cost would add ~$1.24, ~$2.66 total → net falls to ~$2.45 < $5.
    Official TON Bridge is permanently shut down (2026-09-01); do not use.
  - Gas-token acquisition: 0.7 TON is enough to pre-deploy/run all 3 escrows and 3 jetton swaps
    (sandbox cash-flow test with 0.7 TON starting balance passed all 3 escrows; after exploit main
    balance 0.355 TON ≥ 0.22 TON swap gas + 0.02 misc).
- **TON → ETH (repatriation):** **NEAR Intents 1Click** (`POST
  https://1click.chaindefuser.com/v0/quote`, `originAsset=nep245:v2_1.omni.hot.tg:1117_` GRAM,
  `destinationAsset=nep141:eth.omft.near` ETH, `depositType=INTENTS`, `recipientType=DESTINATION_CHAIN`,
  `refundType=ORIGIN_CHAIN`, `deadline` +1h, fee included):
  - live quote for **7.835625791 TON** → **0.003656346352596904 ETH**, `amountOutUsd=5.648214155101`,
    `minAmountOut` $5.591715 at 1% slippage, `timeEstimate=19s`, refundFee 0.04 TON / withdrawFee
    0.000035 ETH included (`evidence/near_intents_exit_quote_7836.json`). Fee/spread ≈ **1.56%**.
  - Fallbacks: OKX/Binance TON sale→ETH withdrawal (0.1–0.6% trade + withdraw fee, minutes-hours);
    TON→USDT on STON.fi/DeDust then **USDT0** TON→Ethereum USDT 0.03%+LayerZero gas (USDT only, est.
    ~1 day per USDT0 docs). Failure modes: intent solver pause/quote expiry, CEX freeze, L1 gas spike.
- **Net repatriated value:** gross DEX 7.712203791 TON − exploit 0.336578 − swap gas 0.22 − misc 0.02
  = **7.135625791 TON net gain**; bridge 0.7 + 7.135625791 = 7.835625791 TON → **$5.6482** expected
  output; minus initial funding **$0.5170** = **$5.1312 expected net now** (1% bridge-min slippage
  case **$5.0747**). Live TON price $0.731795, ETH $1544.21 (DefiLlama 2026-12-24T21:42Z).

## 3. Private mempool / front-running

- **No TON/EVM private relay applies:** TON has no public EVM-style mempool and no Flashbots Protect,
  MEV Blocker, bloXroute, Merkle or Titan private builder endpoint; external messages go directly to
  liteservers/validators and are ordered by wallet seqno and validator policy. There is no private
  submission endpoint to name beyond your own liteserver or low-latency RPC.
- **Mitigation in package:** preflight checks code/data hashes and wallet balance; script waits for
  each seqno, sends `REGISTER_DEPOSIT` then immediately `WITHDRAW_JETTON` per escrow, and checks that
  escrow data/basket wallet data changed before continuing. Use a pre-deployed/funded wallet, a
  low-latency Toncenter/own RPC, and run `run.sh --broadcast` with the mnemonic ready.
- **Copycat analysis:** the registration is bound to `msg.sender` in escrow storage, so a copycat
  cannot use your queryId or record (wrong caller fails exit 413; wrong secret 411). A watcher can
  race *other* escrows by registering/withdrawing them first; order is determined by validator
  inclusion. The attacker has no secret to steal (lock preimage public), so value is first-come; a
  copycat re-implementing the call could take TDI/ESC001/ESC002 before your txs land. Worst case is
  gas spent (~0.05 TON ≈ $0.04) plus lost opportunity, no principal at risk; execute quickly with
  all three escrows prepared.

## 4. Flashloan feasibility

All hypotheses tested with exact numbers:
1. **Atomic flashloan of required asset (TON):** required working capital is **0.7 TON** total
   (~$0.52; dust, <0.2% of $500 budget). TON is a TVM chain: there is no Aave/Balancer/Uniswap/
   Morpho/Euler EVM flashloan pool and no atomic same-transaction callback flashloan wrapper for
   TON/jettons; the exploit is two asynchronous messages per escrow (`REGISTER` then `WITHDRAW`),
   not one atomic transaction. No TON lender/interface was used or needed.
2. **Acquisition-only flashloan:** Not applicable — the drained assets are the 6 basket jetton
   balances; no token/position must be acquired first, and the only capital is TON gas (~$0.52).
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT token is involved; jettons
   are transferred directly from escrow-owned jetton wallets using the public lock preimage.
4. **Flashloan + collateralized loop:** Not applicable — no lending market or loop; looping is
   impossible because each escrow's record is deleted after all baskets are processed and balances
   become zero.
5. **Cross-chain / non-atomic substitute:** inherently non-atomic sequential TON messages; best
   funding is OKX/Binance withdrawal of 0.7 TON (~$0.52 all-in) or an existing TON balance.
6. **Final determination:** **unnecessary (capital is dust) AND atomic flashloan impossible by TON
   architecture**; `flashloan_feasible=false`, `flashloan_provider="none needed (0.7 TON dust; TON
   TVM has no atomic flashloan wrapper; async message sequence)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.7 TON initial funding (covers ~0.337 TON exploit net spend + 0.22 TON
  swap gas + 0.02 misc) at live TON $0.731795 = $0.5123 + CEX fees $0.0046 = **$0.52** (rounded
  $0.517 in `economics.json`). Fits **$500** with 99.9% headroom. Full max-profit route uses same 0.7
  TON; no lock/principal beyond gas.
- **Cash-flow verification:** sandbox test starting with 0.70 TON across TDI_Es (0.35 withdraw value,
  0.02 register), Escrow-001 (0.20/0.02), Escrow-002 (0.30/0.02) exits 0, final main balance 0.3551
  TON before swaps — sufficient for 0.22 TON swap gas and 0.02 TON bridge deposit.
- **Loopability:** **false** (`loops=0`). Each escrow can be drained once; after withdrawal all basket
  balances are zero and the pending record is deleted. No other funded same-code escrows exist in
  the pinned sweep (TONP_Es empty; main vaults not vulnerable). The dust TOI_Es baskets are not worth
  swapping (value $0.072 vs ~$0.30 swap gas), which is why they are skipped. Binding constraints:
  CEX funding minimum/fee and DEX swap gas (~0.22 TON = $0.16), not exploit capital.

## 6. Maximum profit and siblings

- **Exit optimization arithmetic:** STON combined `8519551749+1291191642 = 9810743391` raw
  (9.810743391) → STON.fi quote **3.950242651 TON** (impact 0.015%, gas est 0.06 TON). DUST combined
  `4260690925+1495987495+859162717 = 6615841137` raw (6.615841137) → DeDust Router v2 quote output
  **2.631744473 TON** (pool `EQDcm06R…`, fresh on-chain reserves 7,124.396933 TON / 17,858.373566
  DUST, 0.25% fee, impact -0.13%; STON.fi alt 2.457962975 TON), budget gas 0.10 TON. STORM
  413370137867 raw (413.370137867) → STON.fi quote **1.130216667 TON** (gas est 0.06 TON; DeDust alt
  1.134505568 TON with ~0.04 TON extra gas not worth it). Total **7.712203791 TON** = $5.6438 at
  live TON; net after all costs and bridge **$5.13**. Max optimistic (DeDust actual route network fee
  0.03 vs 0.10 budget, all quotes at expected not min) **$5.18**; at 1Click 1% min **$5.07**.
- **Sibling table:**

| Target | Chain | Address | TVL / locked basket balances | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| TDI_Es (TDI escrow) | TON | `EQBRBreA0bxgUMSzl-C4mWMaEMlne4R1e3ne8TlBcn2Eq8SY` | 8.519551749 STON + 4.260690925 DUST + 413.370137867 STORM = ~$4.546 | 3 baskets; DEX share 3.430351 STON TON + 1.694879 DUST TON + 1.130217 STORM TON = 6.255447 TON (~$4.578) | LIVE/exploited in package | fresh_states.json, sandbox_fresh_result.json |
| Escrow-001 (hidden) | TON | `EQAKnUqMsh3P2bOjJZiiPXlQiJVlBwE5vjNRjbtWx-8snmXf` | 1.495987495 DUST = ~$0.430 | DEX share 0.595095 TON (~$0.435) | LIVE/exploited | fresh_states.json, sandbox_fresh_result.json |
| Escrow-002 (hidden) | TON | `EQAmXbOJ1TLcRxiG9Wk_ikBq4MrMKy5S4Z9jn6s7uS-nc4mX` | 1.291191642 STON + 0.859162717 DUST = ~$0.625 | DEX share 0.519891 STON TON + 0.341770 DUST TON = 0.861661 TON (~$0.631) | LIVE/exploited | fresh_states.json, sandbox_fresh_result.json |
| TOI_Es (TOI escrow) | TON | `EQCMGkRrPf_v_ocdlR2b-M1YEPT2VEnOY1bwYRbPj50MsQtH` | 5 dust baskets DOGS/REDO/CATS/NOT/PX ~$0.072 | 0.0947 TON gross vs 0.25 exploit + 0.30 swap gas → negative | LIVE, economically skipped | sandbox_fresh_result.json, stonfi_combined_quotes.json |
| TON+_Es (TON+ escrow) | TON | `EQCfnnCTntIRTK-dLpzkJnwJqnUsmxfOXCDEzFFgwAcncYXb` | no funded basket wallets in pinned states (97.7 TON account balance only fees/storage) | 0 | empty / no baskets | states_tdi.json, fresh_vs_dossier.json |
| Main vaults TDI/TOI/TON+/bglUSD | TON | `EQAnERLO…`, `EQBYFBWk…`, `EQD-Kyn…`, `EQC2Moin…` | main vault TVL ~$32 | 0 (correct proportional mint/burn math) | not vulnerable | dossier decomp + code hashes unchanged |
| Cross-chain Bagel escrows | all | none found | — | 0 | no other Bagel deployment discovered in dossier sweep | dossier §2/§8, pocs/INDEX.csv |
| Overlap with other 223 dossiers / EX-01–83 reports | all | grep Bagel/escrow/TON | — | 0 overlap | only EX-140 Balus is TON but different contracts/addresses; no duplicate | pocs/INDEX.csv, execution-campaign/reports |

## 7. Timing, locks and maturity

- **No gate/lock/epoch/oracle/victim:** `REGISTER_DEPOSIT` and `WITHDRAW_JETTON` are permissionless
  plain internal messages; only gate is wallet balance ≥0.7 TON and correct lock preimage `"ton"`
  (public constant). State is live now.
- **Execution calendar:** T0 preflight/dry-run (seconds, reads 22 accounts) → T0+~10–30s fund wallet
  if needed via CEX withdrawal (~1–5 min) → T0+3 escrow register/withdraw pairs (~seconds each on TON
  0.4s blocks) → T0+~1–3min swap STON/DUST/STORM to TON via STON.fi/DeDust → T0+~19s NEAR Intents
  1Click TON→ETH → ETH treasury. No >24h lock; `maturity_days=0`, `maturity_date="none (immediate)"`.
- **How to be first:** public preimage and unprivileged path; pre-sign/fund wallet and execute all
  three escrow pairs promptly. TON has no private mempool; see §3; worst-case loss is gas/lost
  opportunity, no capital held by protocol.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/data changed, escrow drained, library behavior on STORM | L | H | Preflight aborts on any code/data hash mismatch (escrows + 6 basket wallets); STORM library hash exists on-chain and last mainnet tx `0x0f8a7ea5` exit 0; only 3 source baskets targeted | Low-MEDIUM; STORM leg not re-executed in sandbox (emulator NIP unsupported) |
| Market: TON/ETH/token price moves; DEX quote slippage | M | M | Execution→bridge in minutes; use 1% min quote; DeDust deep DUST pool; compute at live prices; net only $5.13 so 2% adverse move drops <$5 | High sensitivity — thin margin |
| Execution: RPC 429/outage, seqno ordering, failed message | M | L | Retry/read preflight; sequential seqno; abort if registration data unchanged; worst-case gas ~0.05 TON; package tested dry-run | Low; TON messages irreversible but small exposure |
| MEV/front-run: copycat drains other escrows first | M | M | No TON private mempool; can't steal your queryId (owner bound); pre-fund wallet and execute promptly; worst-case opportunity loss, gas only | Medium; first-come among escrows |
| Bridge: 1Click quote expiry/solver pause; CEX withdrawal pause/memo error | M | H | Live 1Click quote 19s; fallback OKX/Binance sale or USDT0 0.03% (~1d); CEX withdrawal small test; memo verified | If bridge stuck, TON remains worth ~$5.6 on TON; delay only |
| Regulatory/legal: CEX KYC/sanctions/reporting; token classification | M | M | Use compliant OKX/Binance account; permissionless alternative exists but costs ~$2.7 and makes net <$5; document taxable disposal | Operational KYC requirement is a binding caveat for GO |
| Counterparty: CEX custody of ~$0.73 funding only; RPC provider censoring | L | M | Fund only 0.7 TON; withdraw immediately to self-custody TON wallet; multiple RPCs | Low; no large CEX balance held |
| Token behavior: jettons standard TEP-74; exotic library wallets; drained token decimal/fee | M | L | Verified code hashes/data owners/masters and balances; only STON/DUST/STORM; skip dust; no transfer tax on TEP-74 | Low |
| Funding: no CEX account / Symbiosis min 0.05 ETH | M | H | Check CEX funding first; if only Symbiosis, skip (net ~$2.45 < $5) or use existing TON | **Flips GO to NO-GO if CEX not available** |

- **Worst-case loss:** on-chain gas spend ~0.34 TON if all registrations land but no withdrawals plus
  swap gas ~0.22 TON = ~0.56 TON ≈ **$0.41** (plus 0.7 TON funding is recoverable/convertible); if
  copycat drains before you, loss is gas/opportunity only; if CEX/bridge fails, coins remain in
  self-custody TON wallet (~$0.73 + any drained jettons) and can be retried. No large principal or
  collateral at risk.

## 9. Execution package

- Files in `broadcast/`: `exploit.cjs` (guarded Node/TonConnect-free signing script, reads
  `TON_RPC_URL`/`TON_API_KEY`/`TON_MNEMONIC` from env only, dry-run default, broadcast gated),
  `run.sh` (installs `@ton/ton @ton/core @ton/crypto` in `/tmp/ex156-tx-deps`, defaults dry-run,
  enforces `CONFIRM_BROADCAST=YES` + `TON_MNEMONIC` for broadcast), `exploit_plan.json` (unsigned
  plan/preflight snapshot), `README.md` (commands, addresses, expected output, abort conditions,
  private-mempool route, rollback/exit).
- Commands:
```bash
export TON_RPC_URL="<Toncenter v2 JSON-RPC endpoint>"
# optional export TON_API_KEY="<key>"     # env only
export TON_MNEMONIC="<24 words>"          # only for broadcast; env only
bash execution-campaign/reports/EX-156-bagel-finance-v2-escrow-drain/broadcast/run.sh
CONFIRM_BROADCAST=YES bash execution-campaign/reports/EX-156-bagel-finance-v2-escrow-drain/broadcast/run.sh --broadcast
```
- **Preflight/expected output:** `evidence/broadcast_dryrun.log` captured live preflight at seqno
  113982091 (later than pin, state hashes still matched), printed 3 registration + 3 withdrawal
  bodies and `[DRY-RUN OK] Preflight passed; no transaction signed or sent.` `broadcast_refusal.log`
  shows abort exit 2 when `CONFIRM_BROADCAST` omitted. Abort conditions: missing env, inactive/wrong
  code/data hash, missing wallet buffer 0.7 TON, registration data unchanged, basket wallet data
  unchanged, timeout.
- **Fork/simulation evidence:** `evidence/sandbox_fresh_result.json` and `.log` (fresh live state
  sandbox, all successful legs + controls); `evidence/library_wallet_last_tx.json` mainnet proof.
- **Private-mempool submission command:** no TON private relay exists; use own liteserver/low-latency
  RPC with `run.sh --broadcast` (sends sequentially with tight seqno polling); see §3.
- **Rollback/exit plan:** TON messages irreversible; if registration lands but withdrawal fails, retry
  withdrawal with same queryId (record remains), or register fresh queryId for remaining baskets. If
  a copycat drains an escrow first, skip it (gas lost). After baskets land, swap STON/STORM on STON.fi
  and DUST on DeDust Router v2, then bridge TON→ETH via 1Click (quote/log in `README.md`/`REPORT §2`).

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Decisive verified facts: fresh state at TON masterchain seqno
113972725 has identical code/data hashes/balances for all 22 accounts; sandbox exploit succeeds for
TDI_Es STON/DUST and both hidden escrows with negative controls; STORM/library wallet mainnet last
tx `0x0f8a7ea5` exit 0 and library cell exists; real DEX exit quotes yield **7.712203791 TON**
($5.6438); after all live costs (exploit 0.3366, swap gas 0.22, misc 0.02, 1Click 1.56% bridge,
0.7 TON CEX funding) expected net now is **$5.13** (max $5.18; 1% bridge-min case $5.07), ≥ $5;
minimum capital **$0.52** ≤ $500; no flashloan needed; no gate/lock (`maturity_days=0`); no siblings
or duplicates. Residual caveats: margin is razor-thin and GO depends on **CEX funding (OKX/Binance
KYC account)** or existing TON — the only permissionless bridge route (Symbiosis/Changelly min 0.05
ETH) costs ~$2.7 roundtrip and makes net ~$2.45 → NO-GO; STORM library leg not re-executed in
sandbox (emulator NIP unsupported) though mainnet history and library existence confirm; CEX fee
data is a 2026-12-24 public snapshot, not a live API quote. Any >2% adverse price/slippage or extra
fee turns net below $5; re-run live dry-run/economics immediately before acting.

## 11. Evidence index

- `evidence/fresh_head_before.json`, `fresh_head_after.json`, `fresh_states.json`,
  `fresh_vs_dossier.json` — fresh TON masterchain heads (seqno 113972725 → 113972781), all 22 account
  raw code/data/balances and exact equality comparison vs dossier pin.
- `evidence/storm_library_boc.json`, `evidence/library_wallet_last_tx.json` — on-chain library cell
  `ba2918…` and last mainnet `0x0f8a7ea5` tx for STORM/NOT/DOGS/PX wallets (exits 0).
- `evidence/sandbox_fresh.js`, `sandbox_fresh_result.json`, `sandbox_fresh.log` — fresh-pin sandbox
  drains, corrected TOI mapping, registration value probe, negative controls.
- `evidence/llama_prices_raw.json`, `llama_ton_eth_price_raw.json`, `stonfi_combined_quotes.json`,
  `dedust_router_quote_raw.json`, `dedust_router_quotes_all.json`, `stonfi_relevant_pools.json`,
  `dedust_relevant_pools.json` — live prices and DEX quotes (STON/DUST/STORM).
- `evidence/near_intents_exit_quote_7836.json`, `near_intents_quotes_raw.json`,
  `near_intents_funding_quotes.json`, `symbiosis_funding_quote_archive.json`,
  `cex_funding_fee_notes.json` — exit/funding live quotes and CEX fee snapshot.
- `evidence/economics_calc.py`, `economics.json` — exact arithmetic for gross DEX, costs, expected
  net $5.13, max $5.18, min $5.07, min capital $0.52.
- `evidence/broadcast_dryrun.log`, `broadcast_refusal.log` — package dry-run/refusal evidence.
- `UNVERIFIED`: STORM/TOI library legs cannot execute in sandbox emulator (TVM NIP unsupported;
  mainnet last tx exit 0 is the proof); exact 1Click solver availability at broadcast time may
  change; CEX withdrawal fees are a 2026-12-24 web snapshot; CEX KYC/account availability is assumed.
