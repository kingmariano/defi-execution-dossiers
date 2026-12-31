# EX-328 — Stealcam — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:01:44Z / Arbitrum One block **537939499**
**Dossier:** `extractables/conditional/EX-328-stealcam-stale-approval-reclaim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`Stealcam.steal(id)` writes `_ownerOf[id]` directly and never calls Solmate `_transfer`, so a seller's
per-token `getApproved[id]` survives a paid `steal()` and the seller's alt can reclaim the NFT with
`transferFrom(buyer, alt, id)` (the buyer's zero `_balanceOf` underflows unchecked). This is a
**victim-buyer trap**, not a permissionless drain: the attacker must already own a token and a
different buyer must voluntarily call `steal()` later. At fresh Arbitrum block **537939499** the bug
and live token `19280` state are unchanged, but there is no pre-existing stale approval
(`getApproved(39802)=0`, `getApproved(19280)=0`) and the last `Stolen` event was block **429881019**
(2026-02-08T09:23:23Z), ~325 days before pin. Self-steal is fork-proven negative EV
(-0.0065549971 ETH = **-$10.07** before gas). Expected net now = **$0.00**; even a fresh attacker
who buys token `19280` at min (`0.12109994 ETH` = $186.13) and gets a min-price victim nets only
**~$9.04** after gas/bridge; an existing owner's gross receipt is **$176.05** but still requires a
victim. The dossier's "$175.52 seller net" is gross receipt for a zero-basis existing owner, not a
permissionless profit. **NO-GO** because the required victim action cannot be forced and is dormant.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Stealcam, Arbitrum One (chain id 42161), main contract
  `0x2f60c9cee6450a8090e17a79e3dd2615a1c419eb`.
- **Code:** live runtime 7,404 B, keccak256
  `0xc960c218ffa0294154c843ab5aa2026ae3c1862c509f0c133a25ad70f2d205e4` — exactly matches dossier and
  Sourcify exact match 150922 (solc 0.8.19). Fresh `eth_getCode` at block 537939499 is stored raw in
  `evidence/arbitrum_live_state_fresh_block.json`; earlier archived pin 537926448 is in
  `evidence/arbitrum_live_state_block.json`. No proxy/admin upgrade; owner unchanged.
- **Bug path (source verified, runtime hash unchanged):** `steal()` emits `Transfer` after direct
  `_ownerOf[id] = msg.sender` and does not touch `getApproved[id]` or `_balanceOf`. Solmate
  `transferFrom` checks `from == _ownerOf[id]`, `msg.sender == from || isApprovedForAll[from][msg.sender]
  || msg.sender == getApproved[id]`, then unchecked `_balanceOf[from]--` / `_balanceOf[to]++` and
  deletes `getApproved[id]`. Thus a prior token approval remains authorised against the new buyer.
- **Live state at 537939499 (raw calls in evidence):**
  - `owner()` = `0x1d97d5c7d68e03bae6fbb1ec6e5887d6eaaaaa7d`
  - contract ETH balance = `22548970597314995` wei (0.0225489706 ETH; owner-only `withdraw()`)
  - token `19280`: `ownerOf = 0xb146a64D0650A195dBFf4aF35e0753A2400a4F83`, `creator =
    0x91eD722E42D3BF37786cE3F583fa8F26caf7B213`, `previousStealPrice = 109181765377272086` wei,
    `getApproved = 0`, `balanceOf(owner) = 0`
  - token `39802` (only historical per-token `Approval`): `getApproved(39802) = 0`
  - Chainlink ETH/USD `0x639Fe6ab55C921f74e7fac1ee960C0B6293ba612`: answer `153698000000` / 1e8 =
    **$1,536.98** (updatedAt 1798603241); `baseFee = 0x1312d00` (0.02 gwei), gasPrice `0x1319290`
    = 20,026,000 wei.
- **Activity / approvals:** Etherscan V2 logs on main contract show exactly **1** `Approval` event
  (token 39802, later cleared) and **180** `ApprovalForAll` events. `ApprovalForAll` is keyed by
  the operator's owner (`isApprovedForAll[from][msg.sender]`), so an old owner's operator is **not**
  authorised to transfer the new buyer's token after `steal`; only per-token `getApproved` is stale
  across ownership and no live per-token approval exists. `Stolen` events: 5 in blocks
  400,000,000–450,000,000, last at **429881019** (`0x199f76bb`, timestamp 1770542603 =
  2026-02-08T09:23:23Z); **0** in blocks 450,000,000–537,939,499 and 0 in 500,000,000–537,939,499.

**Difference table (dossier vs live):**

| Item | Dossier (block 537419459) | Live (block 537939499) | Reconciliation |
|---|---|---|---|
| Main codehash / size | `0xc960...05e4` / 7,404 B | same | unchanged, no upgrade |
| Contract ETH balance | 22,548,970,597,314,995 wei | same | unchanged |
| Token 19280 owner / prev / creator | `0xb146...` / `109181765377272086` / `0x91eD...` | same | unchanged |
| `getApproved(19280)`, `getApproved(39802)` | 0 / not cited | 0 / 0 | no live stale per-token approval |
| ETH/USD | $1,532.29379904 | **$1,536.98** | +0.3% Chainlink move |
| Seller receipt at min | "**attacker net +$175.52**" | $176.05 **gross receipt**; fresh attacker net per min victim **$9.04** after acquisition/gas/bridge | dossier overstates by ignoring current owner != attacker and token acquisition basis |
| Victim activity | "live mints/steals through 2026" (no recency) | last `Stolen` **2026-02-08**, 0 events last ~108M blocks | victim-buyer flow dormant ~325 days |
| Approval events | "only one historical Approval" | 1 Approval + 180 ApprovalForAll | ApprovalForAll not exploitable across steal; add to analysis |

The bug is real and still present; the path is reachable only by a token owner who pre-approves an
alt and then waits for a different buyer to call `steal()`. There is no pause/guard/role gate on
`steal`, but `steal` requires `msg.value` paid by the caller and rejects underpayment.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** Across SpokePool quote live at collection (see `evidence/bridge_quotes.json`): `0.122 ETH` Ethereum →
  Arbitrum gives `0.121983969138818209 ETH`, total fee `16030861181791` wei = **$0.0246**, fill
  **~2 s**, `isAmountTooLow=false`; `minDeposit = 325025677028485` wei (~0.000325 ETH = $0.50).
  Fallback: Arbitrum canonical bridge (retryable ticket, ~minutes; withdrawal has 7-day challenge),
  Relay/LiFi, or CEX. Gas token on Arbitrum is native **ETH**.
- **Arbitrum → ETH treasury:** Across quote `0.0059 ETH` Arbitrum → Ethereum gives
  `0.005886727179757629 ETH`, fee `13272820242371` wei = **$0.0204**, fill **~6 s**. At 0.12 ETH
  quote fee was `72056693128435` wei ($0.111). Fallback: canonical Arbitrum bridge (7-day),
  CEX/withdrawal, or keep ETH on Arbitrum (native asset, no wrapped-asset risk).
- **Gas token acquisition:** ETH is the native gas token; bridging ETH via Across supplies gas
  simultaneously. Minimum viable funding from an Ethereum treasury is ~0.122 ETH for a fresh token
  acquisition at token 19280 + gas; if the attacker already owns an eligible token, ~0.000325 ETH
  min bridge deposit (capital not spent) + ~$0.02 L1 bridging gas.
- **Net repatriated value:** Fresh-attacker conditional per-victim net `$9.0674` minus gas
  `$0.0082` minus Across fee `$0.0204` = **~$9.04**; realizable now = **$0.00**. The actual seller
  receipt for an existing owner at min is `0.114544944819249329 ETH` = $176.05; after
  Arbitrum→Ethereum Across at 0.12 ETH ($0.111) it is ~$175.94, still victim-dependent.

## 3. Private mempool / front-running

- **Arbitrum One:** Nitro L2 with a centralized sequencer and **no public pending-transaction
  mempool** (no Ethereum-style Flashbots Protect / MEV Blocker for this app; bloXroute/Merkle
  builder relays are not documented as Arbitrum submission endpoints). Submit via a trusted RPC or
  own node; ordering is sequencer priority/FCFS. No HTTP RPC URL with keys is stored in this
  package (`RPC_URL` env only).
- **Copycat / front-run analysis:** `getApproved(19280)` is public on-chain state; a careful buyer
  can see the seller's approval and refuse to steal, which is the operational reason the victim gate
  is weak. A searcher cannot redirect the stale approval (it is fixed to the seller's `alt`), and
  copying a buyer's `steal()` tx just makes the buyer's tx revert on price while the copier holds
  an illiquid NFT; there is no profitable atomic copycat bundle. The seller's `approve` and the
  victim's `steal` are separate txs, so atomicity/private orderflow cannot manufacture the victim.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (ETH/WETH, Arbitrum):** Aave V3 Pool
   `0x794a61358D6845594F94dc1DB02A252b5b4814aD` exists (2,400 B code); `getReserveData(WETH)`
   returns aWETH `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8`, holding **14,928.91 WETH** live;
   `FLASHLOAN_PREMIUM_TOTAL = 5` (0.05% = 5 bps). Balancer V2 Vault
   `0xBA12222222228d8Ba445958a75a0704d566BF2C8` also exists and holds **106.12 WETH**. If a
   flashloan of `minSteal = 0.12109994 ETH` were taken to self-steal, premium = `0.00006055 ETH`;
   self-steal itself loses `0.0065549971 ETH` (45% creator + 10% protocol of the 0.011918 ETH
   surplus) so repayment is short by `0.00661555 ETH` = **-$10.17** before gas. A flashloan cannot
   create a second-party victim in the same tx: `steal()` only transfers the NFT to `msg.sender`;
   the stale-approval reclaim is useful only against a **later** buyer transaction. There is no
   atomic path that both pays the buyer's ETH and gets it back from the contract.
2. **Acquisition-only flashloan:** Borrowing 0.1211 ETH to acquire token 19280 would leave the
   attacker owning a token whose value can only be realised by another buyer calling `steal()` in a
   later block. Non-atomic and unrepayable in the same tx; not feasible.
3. **LP/receipt/PT token flashloan:** Not applicable — Stealcam token is the ERC-721 itself, not a
   receipt/LP/PT token; no token is borrowed in the exploit. `StealcamPeek` is only a fee helper.
4. **Flashloan + collateralized loop:** No yield/borrow market for Stealcam NFTs and no carry;
   any loop adds cost and cannot manufacture a victim. Not applicable.
5. **Cross-chain / non-atomic substitute:** The only real path is non-atomic: acquire token 19280
   (or another token) → approve alt → wait for victim `steal` → alt `transferFrom` → bridge ETH.
   Minimum non-atomic capital is ~$186.16 (token acquisition); flashloan cannot replace the wait.
6. **Final determination:** **unnecessary** for a seller who already owns a token (gas only) and
   **impossible** as an atomic profitable flashloan (self-steal loses 0.006555 ETH + 0.0000606 ETH
   premium; victim path is multi-block). `flashloan_feasible=false`, `flashloan_provider="none
   (atomic flashloan cannot repay; victim path non-atomic; Aave V3 Arbitrum aWETH 14,928.91 WETH
   and Balancer Vault 106.12 WETH exist but only increase the loss)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Fresh attacker targeting token 19280:** acquisition `minSteal = 121099941914999294` wei =
  **$186.13**; seller-side gas (steal acquisition 70,346 + approve 82,899 + alt transferFrom 82,899
  + 3 tx bases 63,000 ≈ 266,245 gas at 20,026,000 wei) = 5.3318e-6 ETH = **$0.0082**; ETH→Arbitrum
  Across fee at 0.122 ETH = **$0.0246**. **All-in minimum ≈ $186.16**, under the $500 budget. If the
  attacker already owns an eligible token, minimum is gas only (~$0.008 plus bridge min deposit
  ~$0.50, capital remains theirs).
- **Fits $500?** Yes, acquisition path fits ($186.16). But it is not a profit path without a victim.
- **Loopability / binding constraint:** Binding constraint is **victim buyer action**, not capital.
  There is no permissionless loop: `steal()` requires the buyer's `msg.value`; the attacker cannot
  force any address to call it. The last on-chain `Stolen` event was 2026-02-08 (~325 days before
  pin) and there are no `Stolen` logs in the last ~108M blocks. If a victim appeared, the first
  cycle on a freshly acquired token nets `+0.0058994974 ETH` = **$9.0674** (before gas/bridge) and
  keeps the token; subsequent victims would each add ~4.5% of the new previous price + 0.00045 ETH
  (e.g. next cycle ~0.0065 ETH) only if further victims appear. Stop condition: no live stale
  approval, no pending/active buyer flow, or self-steal loss; no time-based maturity or accrual.

## 6. Maximum profit and siblings

- **Optimized size / max at current state:** Realizable **$0.00** now. One-shot conditional max for
  a fresh attacker acquiring token 19280 at min and receiving a min-price victim:
  `victimSeller - acquisition = 126999439301174262 - 121099941914999294 = 5899497386174968 wei`
  = $9.0674 before gas/bridge; after gas ($0.0082) and Arbitrum→Ethereum Across ($0.0204) =
  **~$9.04**. An existing owner (zero basis, not the user) would receive $176.05 gross if a victim
  paid min; if a victim overpaid, 45% of the surplus accrues to seller, unbounded by the protocol
  but bounded by the victim's payment. No observable marketplace/order-book exit exists for the
  NFT itself; its value is only the next `steal` payment.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity / state | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Stealcam main (target) | Arbitrum | `0x2f60...19eb` | 0.02254897 ETH (owner-only); 44k+ historical Stolen logs; last stolen 2026-02-08 | $0 now (conditional ~$9.04 fresh / $176 existing owner) | live codehash matches; fork test `evidence/fork_fresh.log` |
| Stealcam v1 | Arbitrum | `0x3ea91aea450ec50058609ba70bab05a6a32d2f45` | 0 ETH, 7,381 B same bug; 18 historical Stolen logs; no approvals | $0 | no activity/value; no live approvals |
| Stealcam v0 test | Arbitrum | `0x40bb86987054b7e07db0f64d2fd4853f1addc56b` | 0 ETH, 6,020 B creation only | $0 | no tokens/txs |
| Stealcam v0.5 test | Arbitrum | `0xc78c64dd3d07713292b4d3c525b9fb8f37a42fa7` | 0 ETH, 7,260 B creation only | $0 | no tokens/txs |
| StealcamPeek helper | Arbitrum | `0xdc33a4a2c9d73029e9eaa8be50437649408f81ee` | 0 ETH, 1,531 B fee helper | $0 | no custody |
| Other chains / factories | — | none found in campaign lineage (deployer nonces 0,1,2,12,296 direct CREATE) | — | $0 | addresses/stealcam.json + recon |

- **Cap:** Total extractable is capped by victim action (zero in current state), not by contract
  ETH (owner-only) or token supply. No duplicate or sibling report exists: `pocs/INDEX.csv` has only
  EX-328 for Stealcam; overlap check against all 416 dossiers and existing reports found no other
  Stealcam target.

## 7. Timing, locks and maturity

- **Gate:** a separate buyer must call `steal(id)` with `msg.value >= previousStealPrice*110/100 +
  0.001 ETH` after the seller approves an alt. The seller cannot manufacture this gate
  permissionlessly; there is no keeper/oracle/epoch that triggers it. The victim buyer must see the
  listing and choose to pay; `getApproved` is public and can discourage them.
- **Current timing:** last on-chain `Stolen` event was 2026-02-08T09:23:23Z; no `Stolen` events in
  the last ~108M Arbitrum blocks (~325 days). No lock or maturity: if a victim appears, the
  seller-side sequence is `T0 approve()` → `T1 victim steal()` (separate tx) → `T2 alt
  transferFrom()` → `T3 Across/bridge` (~6 s). Without a victim, no dated maturity exists; this is
  not `maturity_gated` (no permissionless stream). Monitor event activity to see if a live buyer
  flow returns; that is a hypothesis, not an accrual.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `steal()`/`transferFrom` behavior | L | H | Fork-proven at block 537942238 on deployed bytecode; self-steal/control tests PASS | No code risk if exact token/approval state used |
| Market: no buyer victim / illiquid NFT | **H** | **H** | Do not acquire token until activity returns; monitor `Stolen` events; treat as NO-GO | Dominant blocker; last buyer 325 days ago |
| Execution: wrong owner/alt, revert, nonce | M | M | Script preflight `ownerOf == sender`, code size, approval check; `DRY_RUN_ONLY` default; use trusted RPC | Reverts cost gas only; token acquisition ETH at risk if no buyer |
| MEV/front-running/copycat | M | L | No public Arbitrum mempool; private/trusted RPC; buyer sees public `getApproved` and may avoid | Copycat cannot redirect alt; can only kill demand |
| Bridge (Across/canonical) | L | L | Across ~2–6 s; canonical/CEX fallback; ETH is native | Bridge delay/fee; no wrapped-asset risk (native ETH) |
| Regulatory/legal | L | M | NFT game theft/payment; no KYC/allowlist in contract; user jurisdiction unknown | Treat as adversarial game action, not a securities claim |
| Counterparty/admin | L | M | Contract owner-only `withdraw` and `setBaseUri`; no upgrade; cannot affect token ownership path | Owner can change metadata/withdraw residual only |
| Token behavior / buyer inspection | M | H | Stale approval is visible on-chain; buyers may refuse; cannot hide `getApproved` | Victim may not act even if activity returns |

- **Worst-case loss:** fresh attacker acquires token 19280 at min ($186.13) + gas/bridge ($0.033)
  and no victim appears: ~**$186.16 locked** in an illiquid NFT (recoverable only if another buyer
  eventually steals at ≥0.1342 ETH or an off-chain buyer exists; no observable marketplace bid).
  Self-steal route loses `$10.07` before gas. Existing owner with no victim loses no principal if
  they do not approve; if they approve and no buyer appears, only gas. Contract ETH 0.02255 is
  owner-only and not at risk.

## 9. Execution package

- `broadcast/README.md` — addresses, env names, exact commands, expected output, abort conditions,
  private route, rollback/exit.
- `broadcast/script/StealcamTrap.s.sol` — Foundry script; dry-run default; preflight checks chain,
  code, `ownerOf == sender`; only `approve(alt, tokenId)` in broadcast mode; no ETH move.
- `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted).
- `broadcast/run.sh` — chain/code/state preflight; `DRY_RUN_ONLY=1 forge script ...`; explicit
  `--broadcast` branch.
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX328_NO_GO` + `PRIVATE_KEY`
  + `RPC_URL`; default dry-run.
- `broadcast/unsigned_txs.json` — unsigned templates for seller approve, victim steal, alt
  transferFrom (no keys/signatures).
- **Commands:** `export RPC_URL=...; export PRIVATE_KEY=...; bash run.sh --dry-run` (default). Dry-run
  output at live sender `0xA780...` logs `PREFLIGHT_ABORT: sender is NOT the current token owner`,
  `No transaction broadcast` (`evidence/broadcast_dryrun.log`). Evidence fork test
  `evidence/StealcamLiveFork.t.sol` run at block 537942238 logs exploit PASS, control PASS,
  self-steal loss `-6554997095749965` wei (`evidence/fork_fresh.log`).
- **Private-mempool submission:** no Arbitrum public mempool; submit via trusted RPC/own node. If
  broadcast ever attempted, only seller approve is sent; buyer tx is external.
- **Rollback/exit:** if approve broadcasts and no buyer acts, revoke with `approve(0, tokenId)`;
  no funds moved. If buyer steals, alt must `transferFrom` promptly; if alt tx fails, buyer keeps
  NFT and seller keeps buyer's ETH (loss of NFT, not profit).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The code bug is confirmed live and fork-proven, but the only profitable path
requires a **victim buyer** to call `steal()` in a later transaction. At block 537939499 there is
no live stale per-token approval (`getApproved(39802)=0`, `getApproved(19280)=0`), the attacker is
not the current owner of token 19280 (`0xb146...`), the last `Stolen` event was 325 days ago, and
self-steal is negative EV (-0.006555 ETH, -$10.07) even before flashloan fees. Expected net now is
**$0.00**; even with a future min-price victim, a fresh attacker's net after acquisition is only
~$9.04, and the dossier's $175.52 is gross receipt for an existing zero-basis owner. The dossier's
claim that attacker net is +$175.52 is wrong for our user because it omits acquisition basis and
the victim dependency.
**What would change the verdict:** a live per-token approval on a token held by the user/seller
plus observable active buyer flow (or a permissionless/free way to become owner and trigger a
buyer), or a marketplace bid enabling the seller to exit the retained NFT; then reassess as a
conditional/GO with exact live profit and capital. Until then, NO-GO.

## 11. Evidence index

- `evidence/arbitrum_live_state_fresh_block.json` — primary fresh pin 537939499: block hash/time,
  code, owner, token 19280/39802 state, Chainlink ETH/USD, gasPrice.
- `evidence/arbitrum_live_state_block.json` — earlier archived pin 537926448 cross-check + sibling
  code/balances.
- `evidence/state_summary.json` — parsed live state summary.
- Token 39802 state is included in `evidence/arbitrum_live_state_fresh_block.json`:
  `getApproved(39802)=0` and `getApproved(19280)=0`.
- `evidence/ethereum_approval_and_stolen_logs.json` — Etherscan V2 Approval (1), ApprovalForAll
  (180), Stolen summary.
- `evidence/last_stolen_event.json`, `evidence/stolen_recent_ranges.json` — last Stolen 2026-02-08;
  zero events in recent ranges.
- `evidence/lender_liquidity.json` — Aave V3 Arbitrum aWETH WETH balance (14,928.91 WETH), premium
  5 bps, Balancer V2 Vault WETH (106.12 WETH).
- `evidence/bridge_quotes.json` — live Across Arbitrum↔Ethereum ETH quotes (fees/time/limits).
- `evidence/StealcamLiveFork.t.sol`, `evidence/fork_fresh.log` — live-fork exploit/control/self-steal
  tests at block 537942238.
- `evidence/broadcast_dryrun.log` — guarded dry-run output (expected owner-gate abort).
- `evidence/calculations.json`, `evidence/calculations.md` — exact arithmetic.
- **UNVERIFIED:** exact time of any future victim buyer is unknowable (no scheduled event); no
  private relay exists on Arbitrum beyond sequencer ordering; historical Sourcify source was not
  re-downloaded, but runtime codehash is unchanged and fork execution proves behavior. No secrets.
