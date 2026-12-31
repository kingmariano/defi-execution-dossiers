# EX-319 — OOIA (P2P NFT Lending) — TON

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:29:03Z / TON masterchain block 115087679 (root `wRpM55o2bU1KChCWLCkvac8+NJPb2oMUD0mObPoObMI=`, file `JB2pK6mn+SJWl1aZeyKtVyJSnqrtuIs0aVz8fJbT0hU=`; state stable through head 115087948)
**Dossier:** `extractables/executable_now/EX-319-ooia-p2p-lending-external-check.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The OOIA lending Helper `recv_external` bug is **live** at fresh TON pin: the open victim Master
`EQAboK...` (`0:1ba0a743...ad3b84`) still has `active=1`, `offer_accept=0`, `amount=10 TON`,
`apr=2 TON`, `loan_duration=86400`, `nft_fee=0.03 TON`, balance **147,380,764 lamports
(0.147380764 TON)**, and still owns the TON DNS NFT `satoshifriends88.ton`. Because
`now() + accepted(0) > loan_duration` is always true, an unauthenticated external message to a
Helper created with `owner=attacker` forces `give_away_nft` to attacker and returns the 10 TON
offer via `send_destroy`. A local `@ton/sandbox` reproduction using the **exact deployed BOC
code** (`xBf368...` Master / `Xg1bx...` Helper) and exact live parameters/balance measures
attacker net **+66,382,364 lamports = +0.066382364 TON = $0.04494** (TON $0.677003); master and
helper end at the 8,000,000 lamport reserve.

**Only one open Master owns an NFT**; the other open Master has no NFT/reserve dust, and the 25
accepted-loan Masters reject new offers (error 701; triggering only pays the recorded lender).
There is no repeatable/time-accruing stream, and the NFT has no observable sale/bid. On-chain
profit is **$0.045**, far below the $5 threshold; from an ETH treasury the round-trip fixed
costs (~$0.53–$0.66) make net **≈ -$0.62**. **NO-GO (`no_go`).**

## 1. Dossier re-derivation against live state

Evidence: `evidence/live_state.json`, `evidence/victim_getter_raw.json`,
`evidence/sandbox_reproduction.log`, `evidence/live_sandbox_test.ts`,
`evidence/source_and_state_notes.md`.

- **Chain / pin:** TON mainnet (global id -239, workchain 0); fresh masterchain seqno
  **115087679** (`gen_utime=1798597743` = 2026-12-30T02:29:03Z), head before 115087679, head
  after 115087948; every account last-transaction unchanged (most last active 2025).
- **Deployed code unchanged:** all **27** mapped Masters have code hash
  `xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=`; all **25** mapped Helpers have
  `Xg1bxARZLYHZFcJ5T20VRid4rFi+iyFRnNC8xtlXP3s=`. Victim storage `helper_code` hash equals
  `Xg1bx...`; exact deployed BOC codes were used in the sandbox test, which asserts both hashes.
- **Live victim Master state (raw `0:1ba0a743...` / friendly `EQAboK...`):** active=1,
  offer_accept=0, amount=10,000,000,000 lamports, duration=86,400, apr=2,000,000,000 lamports,
  platform_fee=100,000,000 lamports, nft_fee=30,000,000 lamports (decoded from account data),
  current_helper_id=0, jetton_wallet = native TON sentinel `UQAA...JKZ`.
  NFT `EQAmMafImYelUdLSex0wObfMdIMOqpIar2Zt-zEMmHg4boDi` (`satoshifriends88.ton`) owner via
  `get_nft_data` = victim Master; sale=None.
- **Family live state:** 27 active Masters; **2 open (`offer_accept=0`)**: victim (owns NFT,
  0.14738 TON) and `0:b02f7c...` (balance 8,000,000 lamports, its referenced NFT
  `EQB03vo...` is owned by wallet `0x615130...`, not the Master); **25 accepted
  (`offer_accept=1`)**, including second Master `0xdaebe123...` with 186,258,702 lamports and
  NFT `EQDPag7...` (`HODL, FUCK MAN! #363`). Only two Masters hold >8M lamports (victim and
  accepted second); all 25 mapped Helpers hold exactly 8,000,000 reserve, is_active=0.
- **Sandbox proof (`live_sandbox_test.ts`, exact deployed BOC + live params):** PASS; NFT owner
  becomes attacker; attacker balance delta **+66,382,364 lamports**; master before/after
  `147,380,764 -> 8,000,000`; helper after `8,000,000`. The test uses current time
  1798597743 and reproduces `now()+accepted > loan_duration` with accepted=0.

**Difference table**

| Dossier claim | Live observation at fresh pin | Difference / correction |
|---|---|---|
| Pinned masterchain seqno 114737058, victim balance 147,380,764 lamports, active=1, offer_accept=0, amount=10 TON, apr=2 TON, duration=86400, owns `satoshifriends88.ton` | Fresh seqno 115087679; same balance 147,380,764; same fields; NFT owner still victim Master; last tx LT 58,407,913,000,003 unchanged | State identical; seqno advanced ~350k blocks (~4 days) |
| Code hash Master `xBf368...`, Helper `Xg1bx...`, 27 masters | All 27 masters `xBf368...`; 25 mapped helpers `Xg1bx...` | Dossier text said "26 helper instances observed" but its saved `helper_family_decoded.json` has 25; fresh live check confirms 25 mapped helpers all same hash. One helper text-count discrepancy, non-material. |
| PoC attacker balance delta +66,382,400 lamports (0.0663824 TON) | Exact live-param sandbox: **+66,382,364 lamports** (0.066382364 TON) | Matches within 36 lamports; authoritative live number is +66,382,364 |
| "current master balance 0.147..., so realized gain is larger (~0.1 TON after 0.03 NFT fee and gas)" | Exact live-balance sandbox net is **0.066382364 TON**, not ~0.1 TON; master pays nft_fee + helper cycle reserves/gas | Dossier's ~0.1 TON estimate overstated; corrected to 0.066382364 TON ($0.0449) |
| "same broken predicate also affects already-accepted loans (second master)" | True for unauthorized early settlement to the **recorded helper.owner (lender)**, but `make_offer` reverts error 701 when `offer_accept=1`; attacker cannot become helper owner or redirect payout | Dossier implies extraction from second master; it is griefing/lender-payout only, **not attacker profit** |
| "realized TON profit ≈ $0.047 before NFT value at $0.7104" | At live TON $0.677003: 0.066382364 TON = **$0.04494** | Price changed slightly; still far below $5 |
| "NFT is a TON DNS domain, additional positive value" | No active sale/order (`sale=None`); historical Feb-2025 auction-purchase trace ~2.7 TON is not a live bid; even at old price total ~$1.87 < $5 | NFT realizable value counted as $0 |

## 2. Cross-chain funding and repatriation (ETH treasury)

Evidence: `evidence/bridge_fees_binance.json`, `evidence/calculations.json`,
`evidence/web_evidence.md`.

- **ETH -> TON:** legacy TON Bridge `bridge-v3.ton.org` closed permanently 2026-09-01; do not
  use. Live Binance network table: **native TON/GRAM deposit & withdraw are disabled**
  (`withdrawEnable=false`); **USDT on TON** withdraw is enabled: `withdrawFee=0.30 USDT`,
  `withdrawMin=3 USDT`, 1 conf, contract `EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs`.
  Route: Ethereum ETH/USDT -> Binance USDT -> withdraw USDT on TON -> swap USDT->GRAM/TON on
  STON.fi/DeDust (~0.3% + gas). Fallback: Symbiosis / STON.fi Omniston / Layerswap / Stargate
  cross-chain swap delivering USD₮/GRAM directly (Symbiosis published 0.4 ETH quote fee+gas
  $2.81, ~73s; ~$7-size quote UNVERIFIED). GRAM is renamed TON ticker since 2026-06-15; network
  still TON.
- **TON -> ETH:** swap GRAM/TON -> USDT on STON.fi/DeDust (~0.3% + gas), deposit USDT on TON to
  Binance (free, 1 conf), sell to ETH (~0.1%), withdraw ETH on Ethereum: live
  `withdrawFee=0.00015 ETH` ≈ $0.232, `withdrawMin=0.001 ETH`, 6 conf. Fallback:
  Symbiosis/Layerswap TON->Ethereum (fixed fee >$0.30, UNVERIFIED quote).
- **Net repatriated value:** on-chain net +$0.04494; fixed round-trip costs (0.30 USDT TON
  withdraw + 0.00015 ETH withdraw = $0.5316, plus ~0.1% CEX trade fees $0.0139, ~0.3%×2 TON
  swap fees $0.0416, ~0.1 TON gas buffer $0.0677, L1 deposit gas ~$0.01) total ≈ **$0.665** =>
  ETH-treasury net ≈ **-$0.620**. Thus even the small on-chain gain cannot be economically
  repatriated; only if GRAM is already held does +$0.0449 exist, still <$5.

## 3. Private mempool / front-running

- **TON has no EVM-style public pending-tx mempool or Flashbots private relay.** External
  messages are submitted to validators via wallet/toncenter/TonAPI or own node; no private
  bundle market in the EVM sense. Mitigation: use direct/own node or Toncenter API key; submit
  step 1 (`make_offer`) and wait for Helper funding, then immediately submit the empty-body
  external message to Helper. Script polls helper owner/master before triggering.
- **Copycat analysis:** the external trigger is unauthenticated and can be sent by anyone; if a
  copycat triggers the Helper first, the Helper still pays `owner` (attacker) and sends the NFT
  to attacker, so it cannot steal value. A copycat could only preempt by landing its own
  10+ TON `make_offer` on the same Master before ours; it would lock ≥10 TON for a domain with
  no observable bid ($0.05 TON residual), irrational but possible griefing. Worst-case if
  preempted: our make_offer either reverts (`offer_accept=1`) or creates a second offer; if
  ours lands and we stop, owner can cancel Helper (`op 0x72551da1`) or trigger later to recover;
  maximum loss gas (~0.01–0.05 TON, <$0.04) or temporarily 10 TON locked recoverable.

## 4. Flashloan feasibility

Evidence: `evidence/calculations.json`, `evidence/sandbox_reproduction.log`.

1. **Atomic flashloan of required asset (TON/GRAM):** **impossible atomically** — TON has no
   EVM-style same-transaction flashloan primitive or Aave/Balancer/Euler equivalent; message
   execution is asynchronous across blocks/messages, and the exploit requires two separate
   messages (internal `make_offer` → Helper deployment, then external `recv_external`). Even if
   some TON lending/jetton flash facility existed, it cannot atomically lend native TON or
   guarantee repayment within the same transaction. Required temporary capital is 10.2 TON
   (offer 10 TON + ~0.2 TON fee buffer) ≈ **$6.91**, well under $500.
2. **Acquisition-only flashloan:** not applicable — no token acquisition; the offer amount is
   returned by Helper `send_destroy` to attacker in the same message chain (net cost gas only,
   sandbox net +0.066382 TON).
3. **LP/receipt/PT token flashloan:** not applicable — the Master requires native TON
   (`jetton_wallet == ton_key` sentinel); no LP/receipt/PT token is accepted or useful.
4. **Flashloan + collateralized loop:** not applicable — no collateralized lending market for
   this Master/Helper; the flow is self-funded temporary offer capital returned.
5. **Cross-chain / non-atomic variant:** required non-atomic capital is simply 10.2 TON from
   funding route (Binance USDT-TON swap or Symbiosis), returned on success. No cross-chain
   flashloan exists.
6. **Final determination:** **impossible atomically / unnecessary** (two-message TON flow;
   temporary capital 10.2 TON ≈ $6.91 under budget; net after fee = +0.066382364 TON).
   `flashloan_feasible=false`, `flashloan_provider="none — non-atomic two-message flow; no
   atomic flashloan on TON; temporary 10.2 TON (~$6.91) own capital"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** temporary 10.2 TON offer + ~0.05 TON gas buffer = **10.25 TON** =
  **$6.939** at $0.677003; plus USDT-TON withdrawal fee 0.30 USDT and ~0.3% swap slippage
  ($0.021) => **≈ $7.26** from an ETH-treasury/CEX funding route. Fits $500 budget by a wide
  margin; shortfall $0. However expected **return** is only +$0.045 on-chain and **-$0.62**
  all-in from ETH after repatriation.
- **Loopability:** `loopable=false`, `loops=0`. Binding constraint: only **one** open Master owns
  an NFT; the second open Master owns no NFT and has 8M reserve (triggering it loses the offer
  cycle fees), and 25 accepted Masters reject `make_offer` (error 701). After exploit the
  victim Master/Helper self-destroy (reserve 8M), so no repeat stream; not time-accruing/epoch.
  Cumulative profit = +0.066382364 TON once; no loop reaches $5.

## 6. Maximum profit and siblings

- **Optimized size:** one victim Master; take max is bounded by master balance
  `147,380,764 − 8,000,000 = 139,380,764 lamports` (0.139380764 TON = $0.0944 upper bound before
  helper/offer cycle and gas). Exact sandbox net **+66,382,364 lamports = 0.066382364 TON =
  $0.04494**. NFT `satoshifriends88.ton` no observable bid/sale => realizable $0; even if
  historical 2.7 TON auction price could be realized (unverified/illiquid), total ≈$1.87 <$5.
- **Liquidity/exit cap:** TON native has deep exit but amount is dust; NFT domain has no
  observable offer; strict cap realizable = $0.045 on-chain.
- **Sibling / overlap table**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Victim open Master (primary) | TON | `EQAboKdDr5w2vB-Z2FoRPeunrvycBdwVOK9V4Wy6re07hF1m` (`0:1ba0a7...3b84`) | 0.147380764 TON + `satoshifriends88.ton`; no NFT bid | +0.066382364 TON = $0.04494 on-chain; $0 NFT exit; ETH-treasury net -$0.62 | LIVE, exact deployed-code sandbox proven | live_state.json; sandbox_reproduction.log |
| Open Master without NFT | TON | `0:b02f7cad9cd166fde3eb02004149b031dcb12ea5e60f1ec9bfdf079a80f1b2ab` | 0.008 TON reserve; referenced NFT `EQB03vo...` owned by wallet `0x6151...` | negative (offer cycle costs ~0.073 TON > 0.008 payout; no NFT) | open but non-profitable | live_state.json |
| Accepted-loan Master #2 | TON | `EQDa6-EjJh4LqGfAO5NyrTAOMH1h6XEAk0BoT5B06d1ObG2l` (`0:daebe123...`) | 0.186258702 TON + `HODL, FUCK MAN! #363`; offer_accept=1 | $0 to attacker (make_offer reverts 701; helper check pays existing lender) | accepted loan, not attacker-extractable | live_state.json; source notes |
| Other 24 accepted Masters | TON | 24 addresses in live_state.json | each 0.008 TON reserve; referenced NFTs not owned by Masters | $0 (all accepted; no open offer) | not extractable | live_state.json; source notes |
| 25 mapped Helpers | TON | addresses in live_state.json | each 0.008 TON reserve; is_active=0; owner != attacker | $0 (external check pays recorded owner) | not extractable | live_state.json |
| Other TON DNS domains in collection | TON | collection `0:b774d9...6ccf` | not mapped to OOIA Master; unrelated | $0 | not a sibling exploit | nft states |

- **Duplicates/overlap:** `pocs/INDEX.csv` has only EX-319 for OOIA; no prior EX report/dossier
  duplicates this Helper/Master bug (grep across 416 INDEX rows and all reports found only
  incidental raw data hits in unrelated files). Distinct from all other EX entries.
- **Dossier discrepancy:** dossier claims 26 Helper instances observed; its saved evidence has
  25, and all 25 mapped were re-verified live. Even a hypothetical extra Helper would only be
  meaningful if paired with another open Master owning an NFT; full code-hash scan not re-run
  (UNVERIFIED, non-material to $5 threshold: each extra max ~$0.09).

## 7. Timing, locks and maturity

- **Gate:** none — no signature/role/oracle/victim action. Victim Master is open now
  (`active=1, offer_accept=0`), NFT owned by Master. Best execution window: immediate while
  `offer_accept=0` and NFT owner unchanged; owner can cancel Master at any time (owner
  `EQBi7wi...`), so state can change. Monitor fresh getter immediately before execution.
- **Locks >24h:** none (`maturity_days=0`, `maturity_date=""`). Offer returns in same message
  chain (seconds); no lock. No way to shorten needed; no epoch/time accrual.
- **Dated calendar:** T0 = 2026-12-30 preflight at seqno 115087679 → send make_offer (internal,
  10.2 TON) → Helper deployed/funded (~seconds) → send external empty message to Helper →
  Master sends NFT + residual TON to attacker, Helper returns 10 TON minus fee reserve; total
  seconds; no maturity date. Exit TON via swap/CEX; profit $0.045 on-chain or -$0.62 all-in.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Master/Helper state changes (owner cancels, third party fills offer, NFT moved) before tx | L | H | Preflight getter/codehash/NFT owner; use private/near-immediate submission; abort checks in script | Revert/gas loss or 10 TON locked until cancel |
| Smart contract: deployed code differs/new version/role guard | L | H | Verified code hash `xBf368...`/`Xg1bx...`; exact BOC sandbox reproduction | None observed; re-check at run |
| Smart contract: `make_offer` value/gas insufficient or helper funding fails | L | M | Script sends 10.2 TON (10 + 0.2 buffer); polls helper active/funded >9 TON before trigger; 10 TON recoverable via cancel/trigger | Gas loss (~0.01–0.05 TON) |
| Market: NFT domain unsellable / no bid; TON price moves | H | M | Count NFT $0; on-chain gain only ~$0.045; don't rely on NFT sale | Realizable $0 NFT; total $0.045 |
| Execution: RPC/Toncenter rate limit (429), network congestion, external message not processed | M | M | Use Toncenter API key/own node; script polls/reports; retry external message; cancellation fallback | Delayed; gas; temporary lock |
| MEV/front-running: copycat preempts with own 10 TON offer or triggers helper | L | L | If copycat triggers our helper, payout still to our owner; if preempts offer, only gas lost or recover via cancel; no public mempool; low value target | <$0.04 gas or temporary lock |
| Bridge: USDT-TON withdrawal disabled/delayed; native TON withdraw disabled; bridge closed | M | M | Live Binance USDT-TON enabled (0.3 USDT, min 3); fallback Symbiosis/Omniston/Layerswap; do not use closed official bridge | Delay/fee; could block funding but small amount |
| Regulatory/legal: taking NFT via authorization bug; jurisdiction/sanctions | M | H | Do not execute; security research/audit only; consult counsel | Legal exposure if exploited for gain |
| Counterparty/admin: owner `EQBi7wi...` cancels Master or moves NFT; TON validators/seqno censorship | L | M | Monitor owner/Master state immediately before send; no admin key needed; direct validator route | Tx failure/gas |
| Token behavior: NFT transfer forward fee/bounce; helper reserve; TON network fee changes | L | L | Sandbox with exact live nft_fee 0.03/platform_fee 0.1 and live balance; 0.2 TON buffer; 8M reserve behavior known | Small fee variance |

- **Worst-case loss:** if cap/state changes: gas ~0.01–0.05 TON (<$0.04); if make_offer lands
  but trigger fails: 10.2 TON temporarily locked (~$6.91) but recoverable by triggering later
  or owner cancellation (no permanent loss unless Master owner also cancels and loses? owner
  cancellation sends offer back to attacker via helper cancel if helper owner calls cancel;
  wait helper cancellation requires sender owner/master_owner/master; attacker is helper
  owner, so can cancel and recover 10 TON minus reserve/gas). If funds bridged and no execution:
  round-trip fees ~$0.30–$0.66 loss. No principal risk beyond temporary 10.2 TON lock.

## 9. Execution package

- Files in `broadcast/`: `README.md` (commands/env/addresses/abort/private route), `run.sh`
  (dry-run default preflight; broadcast requires `TON_MNEMONIC` + double consent), `submit.sh`,
  `ton_attack.mjs` (chain-native script: reads Master/NFT via TonClient, asserts code hash/state,
  builds make_offer + external message; dry-run prints BOCs only; broadcast signs WalletV4 from
  `TON_MNEMONIC` env only, polls Helper, sends external, verifies NFT owner), `package.json`
  (`@ton/ton`, `@ton/core`, `@ton/crypto`; no node_modules committed),
  `unsigned_messages.json` (illustrative unsigned BOCs with placeholder attacker).
- **Exact commands:** see `broadcast/README.md`; dry-run (after `npm install`):
  `./run.sh --dry-run`; broadcast requires `TON_MNEMONIC`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX319`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX319_DUST`.
- **Preflight/abort:** master active/state/codehash, active=1/offer_accept=0, native TON
  sentinel, NFT owner==Master, required offer <= `MAX_OFFER_TON`; helper active/funded >9 TON;
  helper owner==attacker/master==victim; post-check NFT owner==attacker. Dry-run output in
  `evidence/broadcast_dryrun.log`.
- **Simulation/fork evidence:** `evidence/sandbox_reproduction.log` (exact deployed code +
  live params; net +66,382,364 lamports) and `evidence/live_sandbox_test.ts`.
- **Private mempool command:** TON has none; use own/direct node or Toncenter API key; script
  sends via `TonClient.sendFile`/external BOC; first step wallet internal tx.
- **Rollback/exit plan:** if make_offer lands but trigger fails, call Helper cancellation
  (`op 0x72551da1`) from owner to recover the 10 TON offer (or retry external trigger); after
  trigger, Master/Helper self-drain to 8M reserves; no protocol rollback. Exit TON via DEX/CEX
  (net negative from ETH treasury) or hold; NFT no observable buyer.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence HIGH.** Bug live and reproduced with exact deployed BOC at fresh
TON state; not a false positive/fix. The decisive blocker is **economics**: exact sandbox
on-chain net is **+0.066382364 TON = $0.04494**, below the $5 threshold by ~$4.955; only one
open Master owns an NFT (not loopable/time-accruing), the domain has no observable bid/sale, and
ETH-treasury round-trip fixed costs (~$0.53–0.66) turn net to ≈ **-$0.62**. What would change
the verdict: a real liquid buyer for `satoshifriends88.ton` paying ≥~$5 net (or many more open
Masters each with >$5 extractable), or a dramatic TON price/asset value coupled with an
observable exit; none exists now. Dossier corrections: ~0.1 TON estimate overstated (exact
0.066382 TON); second/accepted Masters are not attacker-profitable; Helper count text 26 vs 25
mapped/live-verified. Residual caveats: full code-hash scan not re-run; exact cross-chain quote
unverified (non-material).

## 11. Evidence index

- `evidence/live_state.json` — fresh pin seqno/header/hashes, all 27 Masters + 25 Helpers decoded
  state, NFT owners/sale status, summary (2 open, 1 owns NFT; 25 accepted; balances).
- `evidence/ton_live_raw.json` — raw TonAPI account/getter responses used to build decoded state.
- `evidence/victim_getter_raw.json` — raw `get_contract_data` stack for victim Master.
- `evidence/sandbox_reproduction.log` — `@ton/sandbox` PASS with exact deployed BOC hashes and
  live parameters: attacker delta +66,382,364 lamports, master/helper 8M reserves.
- `evidence/live_sandbox_test.ts` — sandbox test source (asserts code hashes and exact balance).
- `evidence/calculations.json` — exact arithmetic: balance, upper bound, sandbox net, prices,
  min capital, cross-chain costs, flashloan/loop determinations.
- `evidence/bridge_fees_binance.json` — live Binance network fees/minima (TON native disabled,
  USDT-TON enabled 0.30 USDT; ETH withdraw 0.00015 ETH).
- `evidence/prices.json` — CoinGecko TON/ETH/BNB prices at check.
- `evidence/web_evidence.md` — TON/GRAM rename, bridge closure/working routes, domain history,
  USDT-TON note.
- `evidence/source_and_state_notes.md` — deployed code hash/source bug path, victim/second/family
  state, sandbox result.
- `evidence/broadcast_dryrun.log` — dry-run JSON output from guarded script.
- `evidence/UNVERIFIED.md` — cross-chain quote, full code-hash scan, NFT exit, repo HEAD vs
  deployed BOC, network liveness — each with blocker and materiality.
- `broadcast/*`, `verdict.json`, `REPORT.md` — package files (all listed in verdict.files).
