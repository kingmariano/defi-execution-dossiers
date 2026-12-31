# EX-145 — Orange Finance — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:12:24Z / block 536384850
**Dossier:** `extractables/executable_now/EX-145-orange-finance-residual-allowance-drainer.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The dossier's bug is **real and still live** at fresh Arbitrum block
  **536384850** (L1 block 26702535, timestamp 1798143144, base fee
  20,004,000 wei = 0.020004 gwei): all 9 attacker-upgraded vault proxies
  still point to malicious implementation
  `0x17c8ea17f174b5fa49d5090933ff28ce2df10a3c` (runtime 24,277 B, keccak
  `0xb7b2ea597ef86994a2b625bd45dbc4cd97dd1a7c4ad01ada7e68503baaf21799`,
  contains unauthenticated selector `0x2998f2d5`), and the same 26 owners'
  balances/allowances remain drainable.
- **Gross drainable at pin = 0.000199337680428085 WETH + 0.261797 USDC =
  $0.566673** (ETH $1529.444). BOOP dust 7.478e-7 BOOP ≈ $2.6e-12 is
  valueless and skipped. **Net on Arbitrum = $0.5316 conservative L1 /
  $0.5472 measured L1** after 635,419 gas + L1 data; **far below the $5
  floor**. One-shot, non-loopable.
- **Repatriation blocker:** Across quotes `AMOUNT_TOO_LOW` for both 0.000199
  WETH and 0.2618 USDC; minimum quoted bridge 0.001 WETH charges 3.17%, 1
  USDC charges 4.41%; canonical Outbox takes ~7 days. ETH->Arbitrum funding
  adds ~$0.007 relay fee + L1 gas (~$0.02-0.08). Net after bridge remains
  <$1 and below $5.
- **Decisive blockers:** profit < $5; residual-allowance one-shot bounded by
  dust; bridge minimum/fee makes ETH repatriation uneconomic; any copycat can
  take the same permissionless tx. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / address / deployed code:** Arbitrum One (chain id 42161). Malicious
  implementation `0x17c8ea17f174b5fa49d5090933ff28ce2df10a3c` (code 24,277 B,
  keccak as above; raw byte scan confirms PUSH4 `0x2998f2d5` present and
  owner-only `0xfcb2245c` present; `evidence/impl_selector_check.json`). All 9
  affected vault proxies (`0xe1B68841…7c2C`, `0x708790D7…48FaA`,
  `0x3D2692Bb…12A9`, `0xE3213228…5f396`, `0x01E371c5…253Ea`,
  `0x5f6D5a7e…284e0`, `0x22dd31a4…C1162`, `0x49f60f02…0c6bf`,
  `0x5bb109e8…a80d`) have EIP-1967 implementation slot
  `0x360894a1…2bbc` = `0x17c8ea17f174b5fa49d5090933ff28ce2df10a3c` at pin.
- **Exact bug path in deployed bytecode:** selector `0x2998f2d5` with ABI
  shape `(address token, address[] froms, address to, address spender)` has no
  `msg.sender`/`isOwner` gate. The compiled branch (decompiled Yul in
  `research/.../orange-finance/evidence/attack_impl_decompiled.yul` lines
  1438-1640, re-checked) checks `callvalue == 0`, validates ABI offsets,
  loops `froms`, calls `token.balanceOf(from)` and
  `token.allowance(from, spender)`, then calls
  `token.transferFrom(from, to, min(balance, allowance))`. The vault executes
  the transferFrom as `msg.sender`, so `spender` must equal the vault for the
  allowance read to match; `to` is attacker-controlled. No approval/role/
  signature/oracle is needed. Owner-only `0xfcb2245c` reverts
  `Unauthorized()` (`0x82b42900`) for a random caller.
- **Live state at block 536384850** (`evidence/arb_state_raw.json`):
  Chainlink ETH/USD `0x639Fe6Ab…3ba612` = **1529.44436567** USD; WETH
  `0x82aF4944…fBab1` 2,092 B, USDC `0xaf88d065…e5831` 1,852 B, BOOP
  `0x13A7DeDb…772B3` 4,775 B. All 26 known entries read fresh: **0 changes**
  vs dossier summary: 22 WETH owners sum **199,337,680,428,085 wei**; 2 USDC
  owners sum **261,797 units** (260,211 from `0xDdbE…4E6a` on `0x708790…` +
  1,586 from `0x57000e…6e0b` on `0xE321…`); 2 BOOP owners sum
  747,803,054,648 wei. Changes count 0, allowances/balances identical to
  dossier at its pin 24.3h earlier.
- **Fresh fork proof:** `evidence/fork_fresh_block536384850.log` (arb1 RPC at
  block 536384850): `test_allowanceDrainProfit` PASS (WETH 199,041,043,154,414
  + USDC 260,211; call gas 108,342 + 87,756 = 196,098), controls PASS (benign
  vault `0x4FF5…A5F7` has no selector; owner-only `0xfcb2245c` reverts
  `0x82b42900`), and `test_fullDrainKnown26` PASS: all four vault calls `full
  ok: 4`, WETH gained **199,337,680,428,085**, USDC gained **261,797**, BOOP
  gained **747,803,054,648**, call gas 537,328 + 87,731 + 70,619 + 105,046 =
  **800,724**. `evidence/fork_latest_check.log` re-ran at latest block
  536392569: all 4 tests still PASS, values identical (still live).
- **Path still reachable?** Yes — no pause/upgrade; malicious impl still set
  on all 9; victim balances/allowances intact; selector still present. New
  Approval logs to the 9 vaults from dossier pin (536072031) to fresh pin
  (536384850) = **0** (`evidence/arb_recent_approvals.json`). Full EIP-1967
  scan of all 1,269 Arbitrum census addresses at block 536388991 found
  **exactly the same 9 holders** of the malicious implementation
  (`evidence/arb_full_impl_scan.json`); no additional compromised vault.
- **BOOP value check:** live Uniswap V3 BOOP/WETH pools exist; the deepest
  1% pool `0xe24F6234…6389` has tick -199025 -> 1 BOOP = 2.2745e-9 WETH =
  **$3.48e-6**; drained 7.478e-7 BOOP = **$2.6e-12** (no USDC pools). Excluded.

### Difference table (dossier vs live)

| Dossier claim | Live observation @536384850 | Difference / impact |
|---|---|---|
| Pin L2 536,072,031 (L1 26,695,295), ts 1798055653, base fee 20,012,000 wei; ETH $1513.93 | Fresh pin L2 **536,384,850** (L1 26,702,535), ts 1798143144, base fee **20,004,000 wei**; ETH **$1529.444** | 24.3h later; all 26 entries/9 impls unchanged |
| 26 drainable owners / 4 vaults; WETH 199,337,680,428,085; USDC 261,797; BOOP 747,803,054,648 | Identical exactly; 0 changes | Live state still vulnerable |
| Top 3-victim PoC gross corrected $0.56154521; all 26 $0.56358029 at ETH $1513.93 | Top 3 gross **$0.5646**; all 26 gross **$0.566673** at ETH $1529.444 | +$0.0031 from ETH price; WETH+USDC units unchanged |
| 2-call gas 196,098; corrected net ≈+$0.5535/$0.555 (no L1 detail) | 2-call gas same 196,098; full 3-value-call Multicall3 estimate **635,419 gas** = $0.01944 L2 + L1 data $0.000003 measured / $0.0156 conservative bound; net **$0.5316-$0.5472** | Dossier omitted full 26-owner calldata L1 data cost and bridge; net lower |
| BOOP dust ~$0 | Price 3.48e-6 USD/BOOP; amount 7.478e-7 = $2.6e-12 | Matches (valueless) |
| 9 attacker proxies; no Bera malicious impl | Exactly 9/1269 Arb census addresses hold 0x17c8 at block 536388991; 0x17c8 has no code on Bera (`eth_getCode` = `0x`), 111 Bera census addresses not re-scanned | Matches; no new Arb sibling |
| Implementation created block 293,061,914 tx `0x192fe9…482a` | Live code size/hash/selectors verified; creation tx not re-fetched | Creation-tx metadata inherited/UNVERIFIED; deployed behavior verified |
| 1,000-run fuzz PASS | Not re-run 1,000 times; deterministic profit/full-drain/controls re-run fresh all PASS | Matches outcome |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Arbitrum (funding / gas token):** Treasury is Ethereum mainnet.
  Primary route **Across V3 SpokePool** Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Arbitrum SpokePool
  `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`. Live quote
  (`evidence/bridge_quotes_raw.json`) for **0.001 ETH** (~$1.53 gas float):
  total relay fee **0.000004590097164266 ETH (~$0.00702)**, estimated fill
  **2 seconds**, capital/relay fee ~0.459%, no minimum issue at 0.001 ETH;
  plus Ethereum L1 deposit gas (estimated ~150k gas at observed 0.337 gwei =
  **~$0.077**, actual gas varies; at the low 0.0856 gwei pin it would be
  ~$0.020). Failure modes: Across relayer downtime, L1 gas spike, quote
  expiry; fallback **canonical Arbitrum Delayed Inbox**
  `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` deposit ETH (~10 min, L1 gas
  only, no relay fee), or CEX withdrawal to Arbitrum One (KYC).
- **Arbitrum -> ETH (profit repatriation):** Drained assets are WETH +
  USDC on Arbitrum. Across quoted **AMOUNT_TOO_LOW** for the actual
  0.00019933768 WETH and 0.261797 USDC; minimum quoted transfer **0.001 WETH**
  costs **0.000031654215280894 WETH = 3.165%** (~$0.0484 at $1529) and
  **1 USDC** costs **0.0441 USDC = 4.41%**, both plus destination/L1 gas.
  To bridge ~$0.53 of profit you would have to top up to the 0.001 WETH/1 USDC
  minimum and lose 3-4% + gas; canonical **Outbox**
  `0x0B9857ae2D4A3DBe74ffE1d7DFa0458F4FF6C8F9` withdrawal takes ~7 days
  challenge + L1 prove/finalize gas. Failure modes: relayer pause, amount
  below minimum, L1 gas spike, 7-day canonical delay; fallback: accumulate on
  Arbitrum, swap to WETH and use canonical later, or CEX deposit/withdraw.
- **Gas-token acquisition:** Arbitrum ETH via the same Across/canonical
  route; script needs ~$0.02-0.04 Arbitrum ETH. Minimum working capital from
  ETH treasury = 0.001 ETH float ($1.529) + relay fee $0.0070 + L1 deposit gas
  ~$0.077 + Arbitrum gas/L1 data ~$0.035 = **~$1.65** (float mostly retained).
- **Net repatriated value after bridge:** on Arbitrum net **$0.5316-$0.5472**;
  after ETH->Arb funding cost (~$0.084+) and ETH exit (minimum bridge fee
  ≥$0.048 or 7-day canonical + L1 gas), net to ETH treasury is roughly
  **$0.40 or less**, still far below $5 and not worth the operational cost.
  Without an exit, realizable ETH value on Ethereum is **$0** (assets sit on
  Arbitrum).

## 3. Private mempool / front-running

- **Arbitrum One ordering:** Arbitrum One has **no public mempool**; ordinary
  txs are sent directly to the Offchain Labs sequencer RPC
  (`https://arb1.arbitrum.io/rpc` or private/sequencer endpoint) and ordered
  by arrival (Timeboost express-lane auction can give ordering priority).
  Flashbots Protect (`REDACTED`) and MEV Blocker are
  Ethereum-mainnet routes; there is no ordinary Flashbots Protect endpoint for
  Arbitrum. Optional private submission via an account-configured
  bloXroute/Automata Arbitrum RPC; not required.
- **Copycat analysis:** selector `0x2998f2d5` is permissionless and any
  searcher watching Arbiscan/state can call it. Because Arbitrum has no public
  mempool, a copycat only sees the tx after it lands in a block (too late) or
  if it is leaked via a public RPC; use a direct sequencer RPC and one atomic
  Multicall3 tx. Worst-case loss if copied is **gas only (~$0.02)**; no
  principal/approval is at risk. If copied, the victim allowances are consumed
  by the copycat.
- **Mitigation:** single atomic `Multicall3.aggregate3` with
  `allowFailure=false`, zero approvals/value, preflight reads, no public
  mempool; submit immediately.

## 4. Flashloan feasibility

Tested all hypotheses with live numbers (`evidence/arb_aave_flashloan_raw.json`,
`calculations.json`):

1. **Atomic flashloan of required asset:** Required principal is **$0** — the
   exploit only calls the live vault's unauthenticated `0x2998f2d5`; it does not
   acquire a token or post collateral. Hypothetically Aave V3 Arbitrum Pool
   `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has flashloan premium **5 bps**
   (0.05%); WETH aToken `0xe50fa9b3c56ffb159cb0fca61f5c9d750e8128c8` holds
   **14,851,387.752266285 WETH**; USDC aToken
   `0x724dc807b04555b71ed48a6896b6f41593b8c637` holds **19,883,507.5067
   USDC** at pin. Borrowing the equivalent $0.5667 at 5 bps costs **$0.000283**
   and must be repaid same tx; the drain yields WETH/USDC but the loan is
   pointless because there is no capital outlay. Fee only reduces net.
2. **Acquisition-only flashloan:** Not applicable — nothing to acquire; the
   tokens already sit in victim wallets and are pulled via their pre-existing
   allowances to the vault. Borrowing tokens cannot increase
   `min(victimBalance, allowance)`.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT token
   is involved; operation is a direct ERC20 `transferFrom` from victims to
   attacker via the compromised vault. Draining a vault token would be
   worthless; vaults hold 0 idle WETH/USDC and LP accounting assets are not
   reachable by this selector.
4. **Flashloan + collateralized loop:** No collateral is posted and no loop
   exists — each run consumes the 26 owners' residual balance/allowance once.
   A flashloan adds a 5 bps fee ($0.000283) and extra gas with zero benefit.
5. **Cross-chain / non-atomic variant:** Execution is a single atomic
   Arbitrum transaction (3 calls via Multicall3); no non-atomic funding or
   cross-chain substitute is required for the drain itself. Cross-chain is
   only needed to fund Arbitrum gas and repatriate WETH/USDC (§2), not
   flashloanable.
6. **Final determination:** **unnecessary** (principal $0; only gas
   ~$0.02-$0.04 needed; capital is dust, far below the $500 budget).
   `flashloan_feasible = false`, fee 0 used.

## 5. Minimum capital and loopability

- **All-in minimum capital:** On Arbitrum, principal = **$0**, only gas
  **~$0.035** (L2 635,419 × 20,004,000 wei = $0.01944 + conservative L1 data
  $0.0156; measured L1 $0.000003). From ETH treasury: 0.001 ETH Across float
  ($1.529) + relay fee $0.0070 + L1 deposit gas ~$0.077 + Arb gas/L1 data
  ~$0.035 = **~$1.6488** (float largely retained). Fits **$500** easily.
  No lock, no maturity, no approvals, no token acquisition cost.
- **Loopability:** **not loopable (0 loops).** Each of the 26 owners has one
  balance/allowance; one call drains min(balance, allowance) and reduces the
  allowance; re-calling yields 0. All 26 drainable entries sum to $0.5667
  once. Binding constraint = remaining victim residual balances/allowances
  ($0.5667 total) and the $5 floor; after drain, repeat profit = $0. Stop
  condition: no drainable owner remains or gas > proceeds. Cumulative =
  $0.5316-$0.5472 once.

## 6. Maximum profit and siblings

- **Optimized size:** Drain all 22 WETH owners (one `froms[]` call) + both
  USDC owners (two calls) in one Multicall3 tx: gross **0.000199337680428085
  WETH + 0.261797 USDC = $0.566673** at ETH $1529.444. Skip the 2 BOOP owners:
  value $2.6e-12, gas ~105k waste. Gas 635,419 (3 value calls; 4-call version
  718,238). Net on Arbitrum **$0.5316 conservative L1 / $0.5472 measured
  L1**. If gas L1 estimate approaches zero, max theoretical net = gross minus
  L2 gas $0.01944 = **$0.5472**; cannot exceed $0.5667 gross. **Max profit in
  verdict = $0.5472**; expected now (conservative L1) = **$0.5316**.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| `odpxWETH-USDC` malicious vault (22 WETH owners) | Arbitrum | `0xe1B68841…7c2C` | 0.00019933768 WETH drainable | $0.3049 | LIVE, <$5 | `arb_state_raw.json`, fork log |
| `odpxUSDC-ARB` malicious vault (1 USDC owner) | Arbitrum | `0x708790D7…48FaA` | 0.260211 USDC | $0.2602 | LIVE, <$5 | same |
| `osykpcsUSDC-ARB` malicious vault (1 USDC owner) | Arbitrum | `0xE3213228…5f396` | 0.001586 USDC | $0.0016 | LIVE, <$5 | same |
| `odpxBOOP-WETH` malicious vault (2 BOOP owners) | Arbitrum | `0x3D2692Bb…12A9` | 7.478e-7 BOOP @ $3.48e-6 | ~$2.6e-12 | valueless dust, skipped | BOOP/WETH pool tick -199025 |
| Other 6 malicious-impl proxies | Arbitrum | `0x01E371…`, `0x5f6D5a…`, `0x22dd31…`, `0x49f60f…`, `0x5bb109…`, `0x3D26…` | 0 drainable | $0 | no residual allowances | `arb_state_raw.json` |
| 1,269 Arbitrum Orange census addresses | Arbitrum | full scan at block 536388991 | — | 0 additional | exactly same 9 impl holders | `arb_full_impl_scan.json` |
| 111 Berachain Orange census addresses | Berachain | Bera census | — | 0 claimed | `0x17c8` code = `0x`; Bera addresses not re-scanned | dossier census + `eth_getCode` |
| Any new approvals since dossier pin | Arbitrum | 9 vaults, blocks 536072031-536384850 | 0 logs | $0 | no new | `arb_recent_approvals.json` |

- **Caps:** total residual victim balances/allowances ($0.5667); no protocol
  vault assets reachable (idle asset balance 0); no other compromised vaults
  among 1,269 census addresses; no cross-chain sibling with code at 0x17c8.
- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-145 for Orange
  Finance; grep of all 223 dossier files and `execution-campaign/reports/`
  finds no other Orange Finance EX or prior report; no overlap with EX-144
  (Cleave).

## 7. Timing, locks and maturity

- **Best execution window:** **Now — no gate/lock.** State was still live at
  pin 536384850 and remained unchanged at latest check block 536392569
  (20:30Z Dec 24); all 26 entries identical. Execution is a single atomic
  Arbitrum tx; no epoch/oracle/keeper/victim action required. The only timing
  factor is that victims can revoke allowances or move funds at any moment, so
  re-preflight immediately before sending.
- **Locks >24h:** None (`maturity_days = 0`). No profit lock after drain;
  WETH/USDC are immediately liquid on Arbitrum. Repatriation via canonical
  Outbox would add ~7 days, but that is optional and not required for the
  on-chain extraction; fast bridge Across is minutes but below minimum for
  the tiny profit.
- **Dated calendar:** T0 = 2026-12-24T20:12Z pin / any time now: preflight
  (impl slots, balances/allowances, gas) -> send atomic Multicall3 tx ->
  receive WETH/USDC in same block (~0.25s Arbitrum block) -> hold or bridge
  later (Across minimum 0.001 WETH/1 USDC; canonical ~7 days). If bridging via
  Across: T0 + ~2s ETH->Arb gas funding and T0 + ~6s Arb->ETH for a ≥0.001
  WETH transfer (subject to fee).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: implementation upgraded/selector removed or vault changed | L | L (tx reverts, gas only) | Preflight EIP-1967 impl == 0x17c8 on 3 vaults; code hash; atomic tx | L |
| Smart contract: token behavior (WETH/USDC standard; no fee/blacklist) or hidden token guard | L | L | Live calls succeed on fork; only WETH/USDC/BOOP known tokens; atomic revert | L |
| Market: victims revoke allowance or move funds before tx (time decay) | M/H | M (proceeds drop; worst-case gas ~$0.02) | Re-read balances/allowances immediately before send; no waiting; atomic; stateless | M |
| Execution: Arbitrum RPC/sequencer outage, nonce/gas error, tx dropped | L/M | L (gas only) | Direct sequencer RPC fallback, gas limit 635,419 estimate, preflight, no value attached | L |
| MEV/copycat: permissionless selector taken by another caller | M | M (profit lost; gas ~$0.02) | Arbitrum no public mempool; private/direct sequencer RPC; single atomic tx; tiny value limits incentive | M |
| Bridge/exit: Across AMOUNT_TOO_LOW, bridge fees 3-4%, canonical 7-day delay; ETH funding gas | H | H (net <$5 / uneconomic repatriation) | Hold/accumulate on Arbitrum or CEX; use canonical later; already NO-GO | H |
| Regulatory/legal: taking users' tokens via residual allowances without consent may be unauthorized transfer/theft | M | H (legal/reputational) | Do not broadcast; return/notify if ever executed; NO-GO | H |
| Counterparty/admin: owner/upgrader of malicious impl or vault can change state; other searchers | L | L/M | Preflight impl/owner/allowance; atomic tx; no admin dependence for path | L |
| Token behavior: BOOP dust has no USDC market and tiny WETH price | H (valueless) | L | Excluded from script; do not spend gas draining BOOP | L |

- **Worst-case loss:** gas on a failed 635k tx **~$0.02-$0.04** (no principal,
  no approval, no lock). If bridging gas float 0.001 ETH via Across and tx
  fails, you retain the Arbitrum ETH (minus relay fee ~$0.007 + L1 gas
  ~$0.02-0.08), so worst-case net loss < **$0.15**; maximum upside < $0.55.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands/env/addresses/abort/private route/
  rollback), `broadcast/run.sh` (default dry-run fork test; delegates only on
  `CONFIRM_BROADCAST=YES`), `broadcast/submit.sh` (requires
  `CONFIRM_BROADCAST=YES` + `ACK_BELOW_5USD=yes` + env `PRIVATE_KEY`/`RPC_URL`),
  `broadcast/script/Drain.s.sol` (single Multicall3 `aggregate3` of 3 vault
  calls; solidity reads `PRIVATE_KEY` via `vm.envUint`; checks chainid 42161,
  EIP-1967 impls, drainable >0), `broadcast/test/OrangePoC.t.sol` (fork PoC +
  controls + full 26 drain; self-contained Vm), `broadcast/foundry.toml`,
  `broadcast/unsigned_tx.json` (unsigned Multicall3 template with placeholder
  recipient 0x...bEEF).
- **Dry-run:** `export RPC_URL="https://arb1.arbitrum.io/rpc"; ./broadcast/run.sh`
  (default `ACTION=simulate`, forks latest; optional `PIN_BLOCK=536384850`).
  Expected: 4/4 PASS, `WETH gained all: 199337680428085`, `USDC gained all:
  261797`, `full ok: 4`. Updated run at latest block 536392569:
  `evidence/fork_latest_check.log`.
- **Broadcast command:** export `PRIVATE_KEY` and `RPC_URL` in env (never write
  key to file); `CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./broadcast/submit.sh`.
  Script encodes recipient = sender derived from key; no CLI key exposure.
- **Preflight/abort:** chainid 42161; 3 vault impl slots == 0x17c8; at least
  one WETH and one USDC drainable; aggregate3 allowFailure=false (all-or-
  nothing); wrapper refuses without both env confirmations; abort if proceeds
  < $0.10 or impl changed.
- **Private mempool:** Arbitrum sequencer direct RPC (no public mempool);
  optional Timeboost/private RPC. Do not submit to Ethereum public mempool.
- **Rollback:** atomic single tx; any inner revert reverts entire tx, only
  ~$0.02 gas lost. No partial state, no approvals, no funds to recover. If
  owners revoke/move, proceeds drop; re-preflight.

## 10. Verdict and reasoning

- **NO-GO / `no_go`.** The bug is real, unprivileged, live and fork-proven,
  but **gross value is $0.5667 and net is only $0.5316-$0.5472 on Arbitrum —
  below the $5 floor**. It is a one-shot residual-allowance dust drain, not
  loopable; Across returns `AMOUNT_TOO_LOW` for the profit amounts and charges
  3.17-4.41% at minimum bridge size; canonical exit is 7 days. ETH funding adds
  ~$0.007 relay + $0.02-0.08 L1 gas. Copycats can take it permissionlessly.
  **NO-GO** is economic and size-based, not a false positive.
- **What would change the verdict:** if remaining drainable residual allowances
  across the 9 malicious vaults exceeded ~$5 net after gas (e.g., new large
  users approve the vault or a new large balance appears) and ETH->Arb->ETH
  bridge costs were <10% of proceeds; or if an Orange vault/impl is found with
  a larger reachable balance not in the 1,269-address census. Current fresh
  state has only $0.5667 gross / $0.53 net and 0 new approvals; BOOP dust
  negligible.
- **Residual caveats for parent:** full historical Approval log scan from
  genesis was inherited from dossier (we re-read all 26 entries fresh and
  post-pin logs = 0); Berachain 111-address value scan inherited (0x17c8 has no
  code on Bera); implementation creation tx not re-fetched (code hash/behavior
  verified); bridge quotes and L1 gas estimates change with time; no broadcast.

## 11. Evidence index

- `evidence/arb_state_raw.json` — raw JSON-RPC at block 536384850: block
  header/header hash, timestamps, base fee, code hashes for impl/WETH/USDC/
  BOOP/CL, all 9 EIP-1967 impl slots, fresh balanceOf/allowance for all 26
  owners, Chainlink ETH/USD 1529.44436567, code sizes/hashes.
- `evidence/arb_full_impl_scan.json` — EIP-1967 slot scan of all 1,269
  Arbitrum census addresses at block 536388991: exactly 9 hold 0x17c8.
- `evidence/arb_recent_approvals.json` — Approval logs to 9 vaults from
  536072031 to 536384850: 0 new logs.
- `evidence/arb_aave_flashloan_raw.json` — Aave V3 Arbitrum premium 5 bps,
  WETH aToken 14,851,387.75 WETH liquidity, USDC aToken 19,883,507.51 USDC.
- `evidence/bridge_quotes_raw.json` — Across suggested-fees raw response for
  ETH->Arb 0.001 ETH (fee 0.0000045901 ETH, 2s), Arb->ETH WETH/USDC profit
  (`AMOUNT_TOO_LOW`), 0.001 WETH (3.165%), 1 USDC (4.41%).
- `evidence/fork_fresh_block536384850.log` — fresh pinned fork run: 4/4 PASS,
  full drain values, controls.
- `evidence/fork_latest_check.log` — re-run at block 536392569: 4/4 PASS,
  values identical.
- `evidence/impl_selector_check.json` — live implementation bytecode contains
  PUSH4 0x2998f2d5 and PUSH4 0xfcb2245c; 24,277 B.
- `evidence/calculations.json` — exact gross/net, gas 635,419 (3 calls) /
  718,238 (4 calls), L1 fee measured 1,300 × 1,475,883 wei and conservative
  calldata bound, BOOP value $2.6e-12, bridge math, min capital $1.6488.
- **UNVERIFIED:** full historical Approval log scan from genesis (inherited
  from dossier; all 26 current entries and post-pin logs verified);
  Berachain 111-address value scan (inherited; 0x17c8 absent on Bera);
  implementation deployment tx metadata (code hash live-verified); exact L1
  deposit gas (150k estimate); bridge quotes change over time; no broadcast.
