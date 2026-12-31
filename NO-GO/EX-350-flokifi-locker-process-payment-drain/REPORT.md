# EX-350 — FlokiFi Locker / TokenFi App Diamond — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T03:57:48Z / BSC block 142299710
**Dossier:** `extractables/conditional/EX-350-flokifi-locker-process-payment-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`PaymentModuleFacet.processPayment` on the shared Diamond `0xb8d870…` remains live and
unauthenticated at fresh BSC block **142299710** (codehash unchanged; `paused()==false`;
`paymentId=439`), allowing any caller to charge an arbitrary `input.user`'s standing ERC20
allowance and receive a 20–25% referrer share. **But live extractable value is dust.** All 439
payments (126 unique payers) were re-scanned: 27 have a live allowance; the sum of
`min(balance, allowance)` is **0.030034 USDT** and **6.387463 TOKEN (≈$0.00657)**. Even the
25% upper bound over every live victim is **$0.00915 gross**. The best single call
(`0xC29d…`, LaunchPad Project 0.001 USDT × 24 = 0.024 USDT → attacker 20% = **0.0048 USDT**)
costs **442,601 gas ≈ $0.01008** at 0.05 gwei / BNB $455.47, so **net now = −$0.00528**.
**NO-GO:** gross dust upper bound < one-call gas; the dossier's $1,249.996 profit relied on a
5,000 USDT fork top-up from a whale. This target is also a **duplicate of EX-296** (same
Diamond/facet/function).

## 1. Dossier re-derivation against live state

- **Chain / pin:** BSC chain id 56, fresh pin **142299710**
  (`0x5d1969ed532bfc3be4756a15e66453a18f8d5c4156578935ca42751275f8cbc7`,
  timestamp 1798603068 = 2026-12-30T03:57:48Z); dossier pin 142014970.
- **Deployed code (raw `eth_getCode` hashes, `evidence/raw_rpc_reads_bsc.json`):**
  - Diamond `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8`: 209 B, keccak
    `0x78cd7dc637c9f7b7033a108f56cb9097c214572153a6bb7456290302830fffe9`
    (identical at dossier pin 142014970).
  - `PaymentModuleFacet` `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C`: 20,634 B, keccak
    `0x5c32fc6a1c3a79c415edca94c2e2086eec1111e258e7d25e9613703647340835`
    (identical at dossier pin and on Base 8453).
  - `facets()` raw contains facet `0xeAcD…` and `processPayment` selector `0xba09164a`;
    `paused()=false`.
- **Bug path (deployed source verified at the facet):** `processPayment` takes caller-supplied
  `input.user`, `input.referrer`, `input.services`, `input.serviceAmounts`, `input.tokenAddress`,
  with **no `msg.sender == input.user` or signature check**. For `PaymentMethod.USD` (USDT,
  tokenType 1) it calls `IERC20(usdToken).safeTransferFrom(input.user, diamond, usdPrice)`;
  for `ALTCOIN` (TOKEN, type 2) it pulls the required TOKEN from `input.user`; `_processShare`
  then pays `referrerShare = paymentAmount * platform.referrerBasisPoints / 10000` to
  caller-chosen `input.referrer`. Diamond config at pin: accepted tokens `[native, USDT, TOKEN]`;
  `getUsdToken()=USDT`; router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (Pancake V2,
  `isV2Router()=true`); Locker platform `0xca24…4725` referrer 2500 / burn 2500; LaunchPad
  Project `0x000…38c58…` referrer 2000 / burn 2000, service 0 `buyTokens` = `0.001e18 USDT`.
- **Live state scan (`evidence/bsc_payers_scan_pinned.json`):** decoded all `getPaymentById(1..439)`;
  126 unique payers; 27 positive allowances. `min(balance, allowance)` totals:
  **USDT 30,034,189,348,828,387 wei = 0.0300341893 USDT**; **TOKEN 6,387,463,398 raw (9 dec)
  = 6.387463398 TOKEN**. TOKEN/USDT Pancake pair `0xb58f64…43d9` reserves 21,775.921 TOKEN /
  22.455460 USDT ⇒ spot $0.0010312/TOKEN; constant-product 0.25%-fee sale value of all victim
  TOKEN = **$0.006569**. Attacker 25% upper bound = 0.0075085 (USDT) + 0.0016422 (TOKEN) =
  **$0.0091508**.
- **Path reachability proof at fresh pin:** Foundry fork at block 142299710
  (`evidence/fork_test_bsc_142299710.log`, 2/2 PASS): live victim `0xC29d…` improved by
  0.0048 USDT on a 0.024 USDT charge (gas ≈442,601), and a zero-balance victim call reverted
  (negative control). No pause/guard/upgrade blocked it.
- **Base sibling:** block `77073874`, `paymentId=47`, 18 payers, accepted native + USDC;
  facet active in diamond; **0 positive USDC allowances** (`evidence/base_payers_scan_pinned.json`).

### Dossier difference table

| Dossier claim | Live observation at fresh pin | Difference |
|---|---|---|
| 31 addresses with positive live allowances (scan ~142,012,112) | 27 of 126 payment payers have positive allowances at 142299710 | 4 allowances spent/revoked/used since dossier; expected drift |
| Victim `0x6c7B…` allowance 4,999.986 USDT, discount 9999 bps, balance 0.0003226 USDT | Confirmed exact: 4,999.986 USDT allowance, 9999 bps, 0.000322622444928701 USDT | Matches; live extractable from this victim is 0.0003226 × 25% = $0.0000806 |
| PoC drained 4,999.985 USDT and paid attacker 1,249.99625 USDT | That required a 5,000 USDT `transfer` from whale to victim on the fork | **Not live state / not attacker profit**; no 5,000 USDT victim balance exists |
| Gas 813,612 (Locker platform with FLOKI burn swap) | Best live path LaunchPad Project: gas ≈442,601; cost $0.01008 | Gas varies by platform; still > dust gross |
| Base latent, no lingering USDC allowances | Confirmed: 47 payments, 18 payers, 0 positive USDC allowances | Matches |
| BSC and Base same facet, primary BSC live exploit | Facet codehash matches; active only in BSC and Base Diamonds. Facet contract bytecode exists at same address on ETH/Arb/OP/Sonic/Avax but is **not** in those Diamonds' `facets()` | Slightly narrower than "same diamond" claim: other chains have dangling facet code only |
| `referrerBasisPoints` 2500 Locker / max 2500 existing platforms | Confirmed Locker/TokenLauncher/LaunchPad 2500, LaunchPad Project 2000; EX-296 also notes attacker can create a 10000 bps platform for a $50 fee | Upper bound 25% holds for existing platforms; 100% setup costs $50 and is negative on dust |
| Target is FlokiFi Locker | Same Diamond/facet/`processPayment` as **EX-296 TokenFi allowance drain** | **Duplicate target**; EX-350 is not an independent extractable target |

## 2. Cross-chain funding and repatriation (ETH treasury)

LiFi live quotes (`evidence/bridge_quotes_lifi.json`, captured 2026-12-30):

- **ETH → BSC:** 0.01 ETH ($15.4157) → **0.03377371 BNB** ($15.3687) via Layerswap, estimated
  23 s, approval to LiFi diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE`; total cost ≈
  $0.047 (0.3%). Minimum quote 0.0001 ETH ($0.1543) → 0.0032074 BNB ($0.1460), cost ≈ $0.0083.
  Fallback: Stargate/Across or CEX (Binance) BNB withdrawal.
- **BSC → ETH:** 0.01 BNB ($4.5505) → **0.00291397 ETH** ($4.4921) via Relay deposit, estimated
  4 s (~1.28% all-in cost). 1 USDT → 0.0006278 ETH ($0.9678) via Relay (~3.22% cost incl. fixed
  fee). Fallback: CEX or Stargate/Across.
- **Gas token:** BNB acquired by the same ETH→BSC route; no separate gas-token swap needed.
- **Profit asset:** USDT on BSC has deep Pancake liquidity, but fixed bridge/exit costs are
  orders of magnitude above the $0.00915 gross dust. Net repatriated value of the maximum
  live gross: **≤ $0.0092 before gas**, and **negative after one call**; at the quoted 1.28%+
  fixed return fee it remains < $0.01 and unrepatriable economically.

## 3. Private mempool / front-running

BSC has **no canonical permissionless Flashbots-style private mempool**. `submit.sh` submits
directly to `RPC_URL`; an optional authenticated bloXroute BSC Protect or 48Club private relay
can be used via `RPC_URL` (credentials in env only), otherwise the tx is public-mempool.
The call is a single atomic EOA transaction (no helper/approval), so a copycat can only
replay the same call against the same victim; it cannot steal funds already sent to the
attacker. Current gross share is ≤$0.0048 per victim against ~$0.010 gas, so a copycat loses
gas. The only future risk is front-running a new funded approval; no live funded victim exists.

## 4. Flashloan feasibility

Every hypothesis tested with exact live/arithmetic proof (`evidence/calculations.json`):

1. **Atomic flashloan of required asset (USDT / TOKEN):** The exploit pulls the victim's own
   balance via its allowance; attacker needs zero principal. Borrowing USDT to top up a victim
   and calling `processPayment` with Locker (25% referrer) yields attacker 0.25X, owes
   X + fee ⇒ **−0.75X − fee**; for X=5,000 USDT, Aave V3 5 bps fee = 2.5 USDT, attacker gets
   1,250, repays 5,002.5 ⇒ **shortfall 3,752.5 USDT**. Even a 0-fee lender fails (shortfall
   3,750). With an attacker-created 10,000 bps platform (EX-296 setup, $50 create fee), X can
   be pulled back 100% as referrer, but the attacker still loses the **$50 fee + gas + any
   flashloan fee**; on live dust ($0.0366 total victim value) this is strictly negative.
2. **Acquisition-only flashloan:** Not applicable — the attacker acquires no token/position;
   the only prerequisite is a third-party allowance, which cannot be flashloaned.
3. **LP / receipt / PT token flashloan:** Not applicable — no LP/receipt/PT token is involved
   or useful; there is no way to flashloan an ERC20 allowance.
4. **Flashloan + collateralized loop:** Not applicable — collateral cannot manufacture a
   victim allowance or balance on the Diamond.
5. **Cross-chain / non-atomic variant:** Single-chain BSC/Base state; no cross-chain atomic
   route; bridging would only fund gas and adds cost.
6. **Final determination:** **unnecessary (zero attacker principal; gas-only ~$0.01008/call)
   and impossible to make profitable via flashloan** (any victim top-up destroys ≥75% of the
   loan or pays $50). `flashloan_feasible=false`, `flashloan_provider=none — zero-principal
   exploit; loan-funded top-up loses ≥75% or $50 fee`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Principal:** 0 (victim-funded allowance pull).
- **Gas per call:** measured 442,601 gas (LaunchPad Project, USDT path) by fresh fork at pin;
  BSC gas price 50,000,000 wei (0.05 gwei); BNB price $455.465 (WBNB/USDT reserves at pin) ⇒
  **0.00002213 BNB = $0.01008**.
- **All-in from ETH treasury:** LiFi minimum quote 0.0001 ETH = **$0.1543** → 0.0032074 BNB
  ($0.1460); bridge cost ≈ $0.0083; total economic cost ≈ $0.0184. If BNB is already held,
  minimum is $0.01008. Both fit the $500 budget.
- **Loopability:** **not loopable / no stream.** Each call can charge only one `input.user`;
  12 live addresses have `min(balance, allowance) > 0` but total attacker gross over all of
  them is $0.00915 upper bound (≤ one call's gas, and each victim needs its own call). No
  epoch/time accrual; no permissionless trigger. A new approved+funded victim could be
  front-run (victim-dependent, not a repeatable stream); monitoring gas exceeds expected dust.
  Stop condition: never start (negative EV).

## 6. Maximum profit and siblings

**Live-liquidity-capped max:** gross upper bound over all live victims **$0.0091508**;
best single-call gross **$0.0048** (`0xC29d…`), net **−$0.005279**. Maximum *net* now = **$0**
(do nothing). Per-victim top rows (`bsc_payers_scan_pinned.json`):

| Victim | USDT min(bal,allow) | TOKEN min(bal,allow) | Attacker max (upper) | Note |
|---|---:|---:|---:|---|
| `0xC29d…476E` | 0.024277 | 0 | $0.0048 via LaunchPad 20% (24×0.001) | best single call; gas $0.01008 |
| `0x0b39…d095` | 0.002952 | 0 | $0.000738 upper bound | dust |
| `0x6c7B…a0f4` | 0.0003226 | 0 | $0.0000806 | dossier victim; balance near zero |
| `0x4299…fe95` | 0 | 5.245043 | $0.001348 | TOKEN/USDT exit ~$0.00539 |
| `0xb1aa…43f1` | 0.0003318 | 0 | $0.0000830 | dust |
| `0xbf61…9e28` | 0 | 0 (allowance 0) | $0 | token balance only |
| **All 12 funded+approved** | **0.030034** | **6.387463** | **$0.009151 total upper bound** | < one-call gas |

**Siblings / duplicates:**

| Target | Chain | Address / code | Live state / TVL | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| TokenFi App Diamond (EX-296) | BSC | same Diamond `0xb8d870…` + facet `0xeAcD…` | same 0.030 USDT + 6.387 TOKEN | same $0.00915 | **duplicate target** | `extractables/conditional/EX-296-tokenfi-allowance-drain.md`; identical facet hash |
| FlokiFi/TokenFi Diamond | Base 8453 | same Diamond/facet hashes | 47 payments / 18 payers / 0 allowances | $0 | latent only | `base_payers_scan_pinned.json` |
| Facet contract code at same address | ETH / Arb / OP / Sonic / Avax | 20,634 B `0x5c32fc…` | not present in those Diamonds' `facets()` | $0 | dangling code, not active | `cross_chain_diamond_presence.json` |
| Facet contract code | Polygon / Linea | no code / diamond absent | n/a | $0 | not a target | same |

Cap: victim balances (0.0366 USD total value) and gas ($0.0101/call); no admin/treasury path.

## 7. Timing, locks and maturity

- **Gate:** a victim must have (a) a live ERC20 allowance to the Diamond and (b) a positive
  balance of USDT or TOKEN. This is **not time/epoch gated**; current dust exists now.
- **Can manufacture?** No — the attacker cannot grant a third-party allowance; CPA/ERC20
  permit would need victim signature (not available). New approvals are victim-dependent.
- **Lock / maturity:** none (`maturity_days=0`, no lock). Best execution window: immediately
  upon any future victim approval/funding (same/next block front-run); not deterministic.
- **Dated calendar:** T0 2026-12-30T03:57:48Z live state verified → victim approval/funding
  (none scheduled/known) → front-run in same block → 20–25% USDT receipt → bridge back to ETH
  (LiFi quote 4 s) — but EV is negative at current dust, so the calendar terminates at T0 with
  NO-GO.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Diamond admin upgrades/removes facet or pauses | L | H | preflight facet address/selector, codehash `0x5c32…`, `paused()==false` | M |
| Smart contract: token tax / burn swap revert on ALTCOIN path | M | M | use USDT USD path on LaunchPad Project (no burn swap); simulate first | L |
| Market: USDT depeg / exit slippage | L | L | USDT deep Pancake pools; dust value $0.03 | L |
| Market: TOKEN price/liquidity moves | M | L | token dust only $0.0066; re-read pair reserves | L |
| Execution: gas spike / RPC failure / nonce ordering | M | M | fee cap; simulate dry-run; private RPC option | L |
| MEV/front-run: copycat sees approval/victim | M | L | atomic call; current dust < gas; no live funded victim | L |
| Bridge: ETH↔BSC delay/failure/fee erosion | L | M | Layerswap 23 s / Relay 4 s; fallback Stargate/Across/CEX; min $0.15 | L |
| Regulatory/legal: unauthorized charge/sanctions/KYC | L | M | no privileged path; abandon if restricted; tiny dust | L |
| Counterparty/admin: owner `0xcE6a…` configures platforms/tokens | L | H | verify live config/treasury in preflight; no dependence on admin action | M |
| Token behavior: BSC USDT blacklist/fee | L | L | standard Binance-Peg USDT; simulate transfer | L |

**Worst-case loss:** one call gas **$0.01008** plus round-trip bridge minimum costs
~$0.02–$0.06 ⇒ **~$0.03–$0.07**; if attempting the $50 platform-creation variant, **$50 +
gas**; no principal is locked. Upside is ≤$0.0048 single-call dust.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, abort
  conditions, private route, rollback/exit, explorer links, overlap note.
- `broadcast/foundry.toml`, `broadcast/script/EX350ProcessPayment.s.sol` — standalone Foundry
  script; dry-run default; checks chain id 56, runtime size/codehash, pause, service price,
  victim balance/allowance; calls `processPayment` only when armed.
- `broadcast/run.sh` — dry-run simulation only (no `--broadcast`).
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO` and
  `PRIVATE_KEY` from env; verifies chain id 56; submits directly.
- `broadcast/unsigned_tx.json` — unsigned calldata template (no key/signature).

Commands (env names only):

```bash
cd execution-campaign/reports/EX-350-flokifi-locker-process-payment-drain/broadcast
export RPC_URL="<BSC RPC>"
./run.sh                         # dry-run/simulation (default)
# only for NO-GO reproduction:
export PRIVATE_KEY="<sender key in env only>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO
./submit.sh
```

Preflight aborts on wrong chain, codehash/size change, pause, service price change, victim
balance/allowance shortfall, or charge >0.024e18. Expected dry-run output is recorded in
`evidence/broadcast_dryrun_bsc.log`; fork evidence is `evidence/fork_test_bsc_142299710.log`.
Private-mempool submission: no canonical BSC private relay; `submit.sh` uses `RPC_URL`
(optionally authenticated bloXroute/48Club endpoint). Rollback/exit: single direct call, no
helper/approval; revert costs only gas; success sends ≤0.0048 USDT to sender, no unlock step.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:

1. Live victim dust only: 27 positive allowances across 126 historical payers; aggregate
   `min(balance, allowance)` = **0.030034 USDT + 6.387463 TOKEN**; maximum attacker 25% share
   = **$0.00915 gross**.
2. Best single live call: victim `0xC29d…` LaunchPad Project 24 units → **0.0048 USDT** gross
   vs **442,601 gas = $0.01008** at live BSC gas price/BNB price ⇒ **net −$0.00528**.
3. Dossier's $1,249.996 requires a 5,000 USDT top-up not present on-chain; flashloan top-up
   loses ≥75% (shortfall 3,752.5 on 5,000) or pays a $50 platform fee — impossible to repay.
4. Base sibling has **0 positive allowances**; target is a **duplicate of EX-296**; other-chain
   facet code is dangling, not active.
5. No time-accruing stream: only victim-dependent future approvals; monitoring gas exceeds
   expected value.

**What would flip to GO:** a live victim with a funded balance AND allowance such that
`0.20 * min(balance, allowance) > gas (~$0.0101)`, i.e. >~$0.05 balance for 20% LaunchPad
Project (or >~$0.04 for 25% Locker with ≥$50 unit/discount; with $50 platform creation route
needs >$50 balance just to break even), or a fresh funded approval front-run with sufficient
balance. None exists at pin. Confidence MEDIUM because non-payer approvers could not be
enumerated with free BSC archive logs (see §11); every enumerated payer is dust.

## 11. Evidence index

- `evidence/raw_rpc_reads_bsc.json` — BSC pin header, code hashes at fresh + dossier pin,
  raw `eth_call` results (paymentId 439, accepted tokens, platforms, services, discounts,
  top dossier victim allowance/balance, token reserves, gas price).
- `evidence/bsc_payers_scan_pinned.json` — all 439 payments decoded to 126 payers, 27 positive
  allowances, per-payer allowance/balance, dust sums.
- `evidence/base_payers_scan_pinned.json` — Base pin 77073874, 47 payments, 18 payers, 0 USDC allowances.
- `evidence/cross_chain_diamond_presence.json` — same-address Diamond/facet code and facet
  activation across 9 chains.
- `evidence/bsc_platforms_services.json` — all 8 platforms, referrer/burn bps, treasury, service prices.
- `evidence/calculations.json` — exact dust sums, TokenFi/USDT pricing, gas/net arithmetic,
  flashloan hypotheses, bridge costs, min capital, max profit.
- `evidence/fork_test_bsc_142299710.log` — fresh Foundry fork test 2/2 PASS (live dust call +
  zero-balance negative control) at block 142299710.
- `evidence/broadcast_dryrun_bsc.log` — dry-run preflight output (no broadcast).
- `evidence/bridge_quotes_lifi.json` — live LiFi ETH↔BSC / USDT→ETH and minimum quotes.
- **UNVERIFIED blocker:** non-payer approvers were not enumerable: BSC public RPC
  `eth_getLogs` returned `limit exceeded`; Etherscan V2 logs API returns free-plan BSC
  unsupported; archive `eth_getLogs` endpoints rate/plan limited. Payer enumeration is complete
  (all 439 payments), but a hypothetical address that approved the Diamond without ever paying
  is not disproven. It would still be victim-dependent (not a permissionless stream).
