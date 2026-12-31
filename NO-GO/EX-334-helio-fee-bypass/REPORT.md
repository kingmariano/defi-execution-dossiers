# EX-334 — Helio — Solana

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:22:39Z / Solana slot **487659341**
**Dossier:** `extractables/conditional/EX-334-helio-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The fee-rate bug is real and live at fresh Solana slot 487659341**: Helio Program 1
  (`ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4`, ELF sha256 unchanged) takes `baseFee` from the
  caller; `withdraw(baseFee=0)` succeeds with log `fee 0` and pays the full 4,500 USDC, while
  `baseFee=35` charges 15.75 USDC. The 4,500 USDC expired stream `EwHK...` is still unclaimed.
- **But it is holder-only fee avoidance, not permissionless extraction.** `withdraw` requires the
  signer to equal the stored recipient; our fresh simulation with a non-recipient signer returns
  **`UnauthorizedSigner` 6015** (`withdraw.rs:15`). The stored recipient `DyhwMP...` is an
  ordinary system-owned wallet (lamports 999,941,668, data length 0); an attacker cannot sign for it.
- The 57,832 USDC P1 escrow and ~$202.41 intended fee saving belong to senders/recipients; an
  attacker's extractable value is **$0.00 now and $0.00 maximum**. No acquisition market exists for
  a payment account (P1-owned PDA; IDL has no transfer/recipient-change instruction), and no
  flashloan can forge the recipient ed25519 signature.
- **NO-GO blocker:** stored-recipient signer gate; no unprivileged path; requires the recipient's
  own key/action. What flips it: a program upgrade where withdraw/cancel pays the caller or allows
  recipient reassignment, or an attacker who already controls a claimable P1 recipient stream.

## 1. Dossier re-derivation against live state

- **Chain/pin:** Solana mainnet. Dossier proof slot **487020956/487020957**; fresh pin slot
  **487659341** (epoch 1128, block time `1798604559` = 2026-12-30T04:22:39Z; slot advanced 638,385
  slots since dossier). Raw reads/simulations: `evidence/live_solana.json`; proof script:
  `evidence/fresh_solana_proof.py`.
- **Deployed code unchanged:**
  - P1 `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4`, ProgramData `Hzfe2Fnv…ss8Tk`:
    **ELF sha256 `702a610fd556c87e1815ac8c7147e26ecff65581448d18a6a806b952903d3863`** (matches
    dossier), last deploy slot 272937680, upgrade authority
    `4tgC8LDoaFydDjA8WYxgufF5xdJAcgnAgbVyX3HY8JxQ`.
  - P2 `3KPRuKWxV6PtneZXbokMBwdF4T9brCFx7FcmKJ2tPqqt`: ELF sha256
    `6ce54c61343457b60da6922b1970777e84850ac0ca8b4a240593d868202a5857` (unchanged; hard-coded
    35 bps control; unaffected by P1 caller-supplied fee).
  - On-chain IDL `5hVtMoA23K3Fw94Mu9sxb8WE2vR1edEPcK9CSWLnDHNx`: decoded fresh; instructions include
    `withdraw` arg `baseFee:u64` (13 fixed accounts, signer = stored recipient), `cancelPayment`
    arg `baseFee:u64`, `singlePayment(amount,baseFee,remainingAmounts)`, and no instruction to
    transfer a payment account or change its stored recipient.
- **Live payment account state** (`EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3`, owner P1):
  amount `4,500,000,000` raw = **4,500.000000 USDC**; withdrawal `0`; startAt 1710348015
  (2024-03-13T16:40:15Z); endAt 1733676015 (**2024-12-08T16:40:15Z**, expired); interval 2,592,000;
  sender `5EMr9jqZ4f7v4o3ekv2F7HLRxKSaqyimkKULQdxj1dtt`; recipient
  `DyhwMPB6pi1br7XAoio5xJS56DPLXG5BfE8G8n3aw6w5`; mint USDC
  `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`; payment token account
  `3bZXLCV6myUW6hxWrXuSWmkERnEEnzr8XyheKyxQe9tB` balance **`4,500,000,000` raw = 4,500 USDC**;
  PDA signer `ATUaZqAFTXFS2swcW7RbXcpWg2Aq3RpBmNTrpxHF3gUR`.
- **Fresh read-only mainnet simulations at slot ~487659341** (`evidence/live_solana.json`):
  - `withdraw(baseFee=0)` with stored recipient signer: **err=null**, log
    `Amount to withdraw 4500000000, fee 0, total: 4500000000` (fee bypass real for recipient).
  - `withdraw(baseFee=35)` with recipient signer: **err=null**, log
    `Amount to withdraw 4484250000, fee 15750000, total: 4500000000` (0.35% = 15.75 USDC).
  - `withdraw(baseFee=10000)` with recipient signer: **err Custom 6014 `InvalidFee`** (upper bound).
  - `withdraw(baseFee=0)` with **non-recipient signer** `9xQeWv...` (funded fee payer recipient to
    avoid fee-payer masking): **err Custom 6015 `UnauthorizedSigner`** at
    `programs/helio-protocol/src/instructions/withdraw.rs:15` — decisive blocker.
- **What changed since dossier:** only slot/block time; P1/P2 ELF hashes, payment account amount,
  withdrawal counter and token balance are identical to dossier. P1 aggregate account scan
  (7,157 accounts / 57,832 USDC) was not re-enumerated in this pass (see UNVERIFIED §11); immaterial
  because no attacker path exists.
- **Dossier differences / reconciliation:**

| Item | Dossier | Live fresh state | Reconciliation |
|---|---|---|---|
| Pin | slot 487020956/487020957 | slot 487659341 (block time 1798604559) | +638k slots; state unchanged |
| P1 ELF sha256 | `702a610f…d3863` | identical | code unchanged |
| P2 ELF sha256 / fixed 35bps | `6ce54c61…a5857` | identical; P2 not part of path | unchanged |
| Payment `EwHK...` balance | 4,500,000,000 raw | 4,500,000,000 raw, withdrawal 0 | still unclaimed |
| `withdraw(baseFee=0)` | success, fee 0 | success, fee 0 at fresh slot | confirmed |
| Non-recipient signer | dossier notes `UnauthorizedSigner` 6015 in recon | fresh sim returns 6015 | confirmed; blocker |
| Scope | dossier calls it "unprivileged extraction path… payee can call directly" | requires stored recipient signature; attacker has no path | **dossier classification wrong for attacker** — it is holder-only fee avoidance |
| Aggregate P1 escrow/fees | 57,832.132166 USDC, ~202.41 USDC fees | not re-summed; per-account sample unchanged | **UNVERIFIED aggregate**; even if accurate, only recipients can withdraw |
| Cost/repatriation | dossier lists only ~5,000 lamports gas, no bridge | gas dust ~$0.0003; ETH↔SOL routes documented (Relay ~1.1–1.6% loss) | no attacker value to repatriate; $0 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana (gas token SOL):** Relay live quote 0.001 ETH ($1.537032) → **0.025693384 SOL**
  ($1.517245), loss **$0.024618 (~1.60%)**, ~1 s (EVM origin user, Solana recipient; captured live
  from `api.relay.link/quote`, `evidence/bridge_quotes.json`). Fallback: Wormhole native ETH bridge
  to Solana wrapped ETH then Jupiter swap to SOL; or CEX withdrawal (Coinbase/Binance) to Solana
  wallet. Minimum: 0.001 ETH on Relay.
- **Solana → Ethereum treasury:** Relay live quote 0.05 SOL ($2.9526) → **0.001894008303606191 ETH**
  ($2.920302), loss **$0.032297 (~1.09%)**, ~4 s. Fallback: swap SOL/USDC to canonical asset then
  Wormhole/CEX; USDC SPL can bridge via CEX or Wormhole. For this NO-GO finding there is **no
  attacker profit to repatriate (net $0)**; routes are documented only for completeness.
- **Gas-token acquisition:** SOL is native; Relay quote above covers 0.0257 SOL for ~$0.0246 fee.
  For the recipient's own withdrawal only ~0.000005 SOL base fee is needed (~$0.0003), so if the
  recipient already holds SOL no bridge is needed; an attacker still cannot sign.

## 3. Private mempool / front-running

- **Non-EVM (Solana):** there is **no private mempool**; transactions are forwarded via Gulf
  Stream/TPU to validators. Mitigation: use your own/private RPC or direct TPU connection, single
  atomic transaction (withdraw moves funds and updates state in one instruction), and avoid public
  frontends. Because accounts and destinations are program-constrained and the signer must equal the
  stored recipient, a copycat cannot redirect the withdrawal or steal the recipient's funds; there
  is no attacker-facing MEV opportunity here. A third party cannot copy a recipient's signed tx to
  change destination accounts (account metas are constrained by P1).
- **Copycat/worst-case:** for the NO-GO attacker path there is nothing to front-run; for the actual
  recipient, the only risk is a user broadcasting through a compromised RPC that logs transactions;
  use own node/private RPC.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **impossible to help.** `withdraw` takes no caller
   assets; its 13 accounts are fixed (no lender/callback accounts); the only authority check is
   ed25519 signature equal to the stored recipient (fresh sim non-recipient → `UnauthorizedSigner`
   6015). Borrowing USDC/SOL cannot produce the recipient signature or alter the destination token
   account. No Solana lender instruction appears in the IDL.
2. **Acquisition-only flashloan:** **impossible.** The PaymentAccount is a P1-owned PDA; the IDL has
   no transfer/assignment/recipient-change instruction (only create/cancel/withdraw/single/topup
   variants); the stored recipient is in account data. No secondary market or token wrapper exists.
3. **LP/receipt/PT token flashloan:** **not applicable.** There is no receipt/PT/LP token
   representing a P1 payment stream; `withdraw` does not accept one.
4. **Flashloan + collateralized loop:** **not applicable / impossible.** No borrow/collateral
   instruction; withdraw only pays the stored recipient from the payment token account.
5. **Cross-chain / non-atomic variant:** **impossible.** The signature gate persists in any
   transaction/chain; no bridge or multi-block flow changes the stored recipient or lets another
   signer claim the stream.
6. **Final determination: impossible.** Capital is not the constraint (withdraw needs zero caller
   principal; base fee ~5,000 lamports dust), but cryptographic recipient authorization cannot be
   manufactured by any flashloan or non-atomic funding. `flashloan_feasible=false`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** for the stored recipient, only Solana base fee ~5,000 lamports =
  0.000005 SOL (~$0.0003 at ~$59/SOL) and an existing USDC token account; ~$0.01 dust. For an
  arbitrary attacker the path is unreachable at any capital level (infinite / no path). This is
  below the $500 budget, but budget is irrelevant because there is no permissionless profit.
- **Loopability:** not loopable for an attacker. The stream is already expired (endAt 2024-12-08),
  fully vested 4,500 USDC; after the recipient withdraws, the payment account is spent. Attacker
  profit per loop **$0**, cumulative **$0**, loops **0**; stop/block condition = signer mismatch
  (`UnauthorizedSigner` 6015). No time-accruing permissionless stream exists, so no maturity date:
  `loopable=false, loops=0, maturity_days=0, maturity_date=""`.

## 6. Maximum profit and siblings

- **Maximum extractable for attacker at current state:** **$0.00** (gross protocol fees at risk are
  recipient-owned; 15.75 USDC on the sampled stream and dossier-estimated ~202.41 USDC aggregate
  fee savings are not attacker cash). Optimized size = irrelevant; invoking as non-recipient always
  reverts 6015. Realizable value = $0; no exit needed.
- **Sibling table:**

| Target | Chain | Address | TVL/value | Est. attacker extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Helio P1 (caller `baseFee` variable) | Solana | `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4` | 57,832.13 USDC + 16.44 SOL excess (dossier; not re-summed) | **$0** | live bug real but recipient-only; fresh sim recipient fee 0; attacker 6015 |
| Helio P2 (legacy) | Solana | `3KPRuKWxV6PtneZXbokMBwdF4T9brCFx7FcmKJ2tPqqt` | 10.26 USDC + SOL accounts (dossier) | $0 | hard-coded 35 bps; ELF unchanged; not affected |
| Helio NFT escrow | Solana | `Gfz4VD7NmjyxeQexzLtwqpxUVkXHGQ61BTD6XUB5j55x` | 139 size-178 escrow accounts, no excess SOL | $0 | separate escrow; no fee path |
| Helio EVM proxies | EVM chains | `0xbCe4…` / `0x644c…` (dossier) | zero balances | $0 | non-custodial `payment()` routers; not part of finding |
| P1 individual payment accounts | Solana | PDAs owned by P1 | 4,500 USDC sampled (`EwHK...`) | $0 to attacker | each requires its own stored recipient signature; no acquisition/transfer |
- **What caps total:** recipient signatures and lack of transferability. Even if all 57,832 USDC
  were withdrawn with `baseFee=0`, the saved ~202 USDC belongs to the respective recipients, not an
  attacker; no protocol fee wallet is drained to caller.
- **Duplicate/overlap:** `pocs/INDEX.csv` has only EX-334 for Helio; no prior EX report mentions
  Helio (`evidence/overlap_check.json`). No overlap with other Solana findings.

## 7. Timing, locks and maturity

- **Gate:** ed25519 signature of the stored recipient (holder-only), not an oracle/epoch/keeper/
  victim action that can be manufactured permissionlessly. The payment stream is already expired
  and fully withdrawable, so there is no time gate to wait for.
- **Locks >24 h:** none for the recipient (withdraw immediately); for an attacker there is no
  reachable lock because the path is blocked by signature. `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** no attacker execution calendar exists. For the actual recipient: T0 any time
  now → `withdraw(baseFee=0)` (one atomic tx, ~45k CU) → USDC to recipient's existing token account;
  no maturity. The stream end date was **2024-12-08T16:40:15Z** (past).
- **How to be first:** not an attacker race; only recipient can sign. If recipient later signs,
  front-running cannot alter destination accounts.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: P1 upgraded to enforce fee floor/break path | L | M | Verify ELF sha256 at every run; abort if changed; current hash live | Upgrade authority can patch; finding valid only for current ELF |
| Smart contract: simulation/IDL mismatch/revert | L | L | Fresh dry-run simulation each run; abort on non-null error or missing fee-0 log | Low |
| Market: SOL/USDC price, gas | L | L | ATTACKER path needs no capital; recipient path only dust base fee; no lock | Low |
| Execution: RPC error, wrong signer, expired blockhash | M | L | Retry/alternate RPC; own RPC; preflight program hash; atomic tx | Low; gas dust |
| MEV/front-running: copycat/sandwich | L | L | Solana has no private mempool; single atomic tx, program-constrained accounts, recipient signature required | Low; no attacker MEV |
| Bridge: Relay/Wormhole/CEX delay/fee | L | L | No attacker profit to bridge; recipient can hold USDC or use fallback Wormhole/CEX; live Relay quotes documented | Low |
| Regulatory/legal: sanctions/KYC/CEX | L | L | Self-custody non-custodial interaction; comply with local law; use CEX only if permitted | Low |
| Counterparty/admin: upgrade authority `4tgC8...` or Helio/MoonPay | M | M | Verify ELF hash each run; do not rely on protocol not patching; current deployment verified | Admin can patch/withdraw if able; no attacker funds at risk |
| Accounting false positive: counting recipient fee saving/57,832 escrow as attacker profit | H | H | Verdict $0 attacker value; require signer==recipient proof; aggregate marked UNVERIFIED; flashloan/lock tests all negative | High importance to prevent false GO |

- **Worst-case loss:** for the NO-GO attacker path, only RPC/simulation time and at most a
  non-broadcast transaction fee if one mistakenly submitted: base fee 5,000 lamports ≈ **$0.0003**
  (0.000005 SOL at ~$59/SOL), plus optional priority fee. No principal, no approval, no lock, no
  bridge loss. For a recipient who signs, worst case is the same dust fee plus their USDC arriving
  in their own account.

## 9. Execution package

- `broadcast/README.md` — addresses, exact commands, env names, expected dry-run logs, abort
  conditions, Solana no-private-mempool mitigation, cross-chain routes, rollback/exit.
- `broadcast/helio_withdraw.py` — chain-native Python/solders script. Default `--dry-run` performs
  read-only `simulateTransaction(sigVerify=false)` for recipient `baseFee=0`, recipient `baseFee=35`
  and non-recipient negative control; `--broadcast` requires `CONFIRM_BROADCAST` +
  `PRIVATE_KEY` (base58 secret) env and aborts unless the key is the stored recipient.
- `broadcast/run.sh` — dry-run default; checks python/solders; only calls `--broadcast` when
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX334_NO_GO` and `PRIVATE_KEY` are in env.
- `broadcast/submit.sh` — refuses unless explicit confirmation, `PRIVATE_KEY`, `SOLANA_RPC_URL` env.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-334-helio-fee-bypass/broadcast
  export SOLANA_RPC_URL="https://solana-rpc.publicnode.com"   # or own/private Solana RPC
  bash run.sh                                                 # DRY-RUN; no signing/broadcast
  # NO-GO: only an actual stored recipient could arm this; arbitrary attacker key aborts:
  # export PRIVATE_KEY="<your own base58 secret key from env>"
  # CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX334_NO_GO bash submit.sh
  ```
- **Preflight/dry-run evidence:** `evidence/broadcast_dryrun.log` — preflight OK, payment amount
  4,500,000,000, fee-0 simulation success, baseFee=35 control fee 15,750,000, negative control
  `UnauthorizedSigner` 6015. No signature was created or broadcast.
- **Abort conditions:** Python package solders missing; P1 ProgramData/ELF hash mismatch; payment
  owner != P1; zero token balance; simulation error; expected `fee 0` log missing; broadcast mode
  missing/wrong confirm, missing `PRIVATE_KEY`, or signer != stored recipient.
- **Private-mempool route:** not applicable on Solana (no private mempool); use own/private RPC or
  direct TPU; single atomic tx; do not submit via public frontend for the recipient's real withdrawal.
- **Rollback/exit plan:** dry-run does not change state; broadcast path is a single atomic
  `withdraw` (if it fails, only base fee is lost). After a real recipient withdrawal, USDC arrives
  in the stored recipient token account; no lock/approval to revoke; recipient can hold, swap, or
  bridge via Relay/Wormhole/CEX.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive blocker: **only the stored recipient can sign `withdraw`**; fresh
  simulation with a non-recipient signer returns `UnauthorizedSigner` 6015. The 4,500 USDC stream
  and the ~202 USDC aggregate intended fee saving belong to recipients; an attacker cannot acquire
  the payment account (P1 PDA, no transfer instruction) and no flashloan can forge the signature.
  Fee bypass saves 15.75 USDC only for the recipient on their own stream — not cash profit to us.
- **What would change the verdict:** P1 upgrade adding a permissionless path that pays caller,
  allowing recipient reassignment/transfer of payment accounts, or the attacker already holding a
  stored-recipient key with a claimable stream above gas/fees (≥$5). None exists at fresh slot
  487659341. This is not `maturity_gated`: stream is expired and recipient-only; no time-based
  permissionless stream exists.
- **Residual caveats for parent:** aggregate 7,157-account/57,832 USDC escrow figure is dossier
  reported and not re-enumerated (immaterial to $0 attacker value); P2 control values are from
  dossier recon and ELF hash only re-verified; no broadcast/sign occurred.

## 11. Evidence index

- `evidence/live_solana.json` — fresh slot/block time/epoch, P1/P2 program and ProgramData ELF
  sha256/last deploy/auth, decoded IDL instruction/account layout, payment account state,
  recipient account info, and all 4 fresh read-only simulations (fee 0, fee 35, non-recipient 6015,
  fee 10000 6014).
- `evidence/fresh_solana_proof.py` — reproducible read-only script (no signing/broadcast).
- `evidence/broadcast_dryrun.log` — guarded broadcast package dry-run output.
- `evidence/calculations.json`, `evidence/calculations.md`, `evidence/bridge_quotes.json`,
  `evidence/overlap_check.json`.
- **UNVERIFIED:** full P1 account enumeration (7,157 accounts, 57,832.132166 USDC, 16.438 SOL
  excess) was not re-run with `getProgramAccounts`; P2 hard-coded 35 bps control was not
  re-simulated (P2 ELF hash unchanged and irrelevant to P1 path); Solana lender balances were not
  probed because no lender account/callback exists in P1 withdraw IDL and signature gate makes any
  flashloan impossible. None of these affect the decisive 6015 signer blocker.
