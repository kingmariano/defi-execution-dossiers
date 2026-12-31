# EX-75 — Peeps `PeepsProtocolFeeRouter` free A913 attribution — Robinhood Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:32:21Z / Robinhood Chain block **143752595**
(`0xd6c5e42a903a5ff816b0279e8af9640ca178e94c8e69818ec6fa4f2d377c34b2`, ts 1797902998 = 2026-12-22T01:29:58Z)
**Dossier:** `extractables/executable_now/EX-75-peeps-fee-router-free-usdg.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The permissionless attribution bug is real and still live.** `PeepsProtocolFeeRouter` at
  `0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D` holds `balanceOf(A913)=3e18` with `reserved(A913)=0`
  at block 143752595; creating a Bonding V3 token with attacker referrer + calling
  `notifyFees(token, A913, A913, 3e18, 0)` + `claim(A913)` still pays the referrer `0.5e18` A913
  (fork PASS at the pin and at the dossier pin 143000000). No fee-router events occurred after
  block 143000000; code and wiring are unchanged.
- **But the dossier's profit is a ~600× token mispricing.** The free asset `0xA913C4C2...` is an
  18-decimal "Global Dollar"/"USDG" symbol clone with essentially no liquidity: GeckoTerminal lists
  its top pool at **$0.0001231125/token** (FDV $123,112; the only V4 A913/canonical-USDG pool has ~**$2.10**
  total reserve); the only A913/WETH V3 pool `0x6596...` has **`liquidity()=0`**, 0.0000766 WETH and
  561.8M A913 (stale spot $0.001685). Canonical USDG is the **6-decimal** `0x5fc5360D...` (price
  $1.00026, $8.04M USDG/WETH pool), which the fee router does **not** hold (`balance=0`).
- **Net now (best-case, no A913 exit slippage):** 0.5 A913 at the stale V3 quote = **$0.000843**
  (at top-pool $0.000123 = $0.000062) vs creation fee **$0.369858** + measured core gas **$0.098964**
  = core cost **$0.468822**; with helper deploy + L1 funding gas all-in cost **$0.485852** →
  **expected net now ≈ -$0.4850** (core-call-only **-$0.4680**).
- **Decisive blocker:** the profit token is a non-canonical illiquid symbol-clone, not $1 USDG;
  no path to repatriate it economically (Across rejects A913; V3 pool liquidity=0; V4 reserve $2.10).
  Capital (~$0.49) fits the $500 budget, but the economics fail the brief's $5 / token-liquidity /
  repatriation NO-GO rules.
- **What flips a NO-GO:** A913 acquiring real $1 redemption or DEX depth for ≥3-4 tokens, OR the fee
  router accumulating free canonical USDG6/WETH worth ≥ ~$2.9 (1/6 share ≥ $0.48); currently free
  canonical USDG6 = 0, free WETH = 0 (WETH/FS901 100% reserved).
- **Other accounts/assets checked:** WETH `5,925,150,000,000` wei and FS901 `3,208,152,428,375,050,162,131`
  wei are fully reserved (free=0); fee-router ETH=0; `PeepsV4DividendDistributor` 0xD6B9 has all 11
  configured tokens pendingWeth/pendingMeme=0 and its 0.0003399 WETH equals existing holders'
  withdrawableWeth (no past-dividend theft via syncShare).

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned block

| Item | Value |
|---|---|
| Chain | Robinhood Chain, chain id **4663** (Arbitrum Nitro L2, ~100ms blocks), live `eth_blockNumber` 143,752,? at collection; pin 143752595 |
| Pinned block | **143752595**, hash `0xd6c5e42a903a5ff816b0279e8af9640ca178e94c8e69818ec6fa4f2d377c34b2`, ts 1797902998 = **2026-12-22T01:29:58Z**, baseFee **20,014,000 wei**, gasLimit 1,125,899,906,842,624; L1 block 0x197251f |
| Dossier pin | 143000000 (2026-12-21; state at that block re-read via archive RPC) |
| Target fee router | `0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D`, runtime **8,563 B**, `cast keccak(eth_getCode)` = `0x905ae1d80da4028302064378e2e3a2455f9dcb1b1c01b5f12527098810dfe7d1` (identical at blocks 143000000, 143614000, 143752595) |
| Binder hub | `0x3530B6258979E648bC54DE131cdf49D4487B9735` (3,185 B, hash `0xd625a19c...`), `feeRouter()`=`0xd729...`, `owner()`=`0xD13e...`, `admin()`=`0xD13e...`, `instantV4Factory()`=`0x6079...` |
| Bonding V3 factory / router | `0x84A9Ac2A545B72efed12CD8E8EaB647Af0e3f303` (26,156 B) / `0x7aFbda8014507beF89385a61B2a81B8874FCE579` (6,176 B) |
| Factory wiring | `factory.feeRouter()`=`0x3530...` (binder hub), `hub.planFactory(factory)`=**true**, `factory.creationFee()`=`250000000000000` (0.00025 ETH), `pauseCreates()`=false, `router.factory()`=`0x84A9...` |
| Free asset A913 | `0xA913C4C2F28AA7b0B15A7C6008a6e19Ff8Bf85c0`, 44-byte minimal proxy → impl `0x3de12ec4...` (21,564 B); name "Global Dollar", symbol "USDG", **18 decimals**, totalSupply `999,999,997e18` |
| Canonical USDG6 | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168`, 170-byte ERC-1967 proxy, 6 decimals, "Global Dollar"/"USDG", totalSupply `620,106,830,878,015` raw |
| Platform (5/6) / owner | `0x364716c52a6e1EBF60B4e3dc6610dB1A1c852E7b` / `0xD13e31e26Cfe3235cCDC988e824A573aa6cb0A0E` |

**Dossier codehash discrepancy:** the dossier (and `addresses/peeps.json`) states codehash
`f16b79cd5911f1b96ccf2ce5b5ae082024d07d8790835901793296f70fc027c4`, but `cast keccak` over the raw
`eth_getCode` bytes at all three pins is `0x905ae1d8...` (same 8,563 B runtime). This is a tooling/hash-method
mismatch in dossier metadata, not a code change; fork behavior matches the recovered source. Noted in
`evidence/code_hashes.json` and marked UNVERIFIED for source-bytecode compile equivalence.

### 1.2 Bug path in deployed code

Recovered deployed source (`evidence/deployed_PeepsProtocolFeeRouter_0xd729.sol`):

```solidity
function notifyFees(address launchToken, address token0, address token1, uint256 amount0, uint256 amount1) external nonReentrant {
    TokenPlan memory p = _planOrNone(launchToken);
    _distributeAsset(launchToken, p, token0, amount0);
    if (token1 != token0) _distributeAsset(launchToken, p, token1, amount1);
}
function _distributeAsset(address launchToken, TokenPlan memory p, address asset, uint256 amountCap) private {
    if (asset == address(0) || amountCap == 0) return;
    uint256 bal = IERC20(asset).balanceOf(address(this));
    uint256 free = bal - reserved[asset];
    if (free == 0) return;
    uint256 amount = amountCap == type(uint256).max ? free : amountCap;
    if (amount > free) revert InsufficientFreeBalance();
    if (p.plan == Plan.Normal) { refAmt = (amount * 5) / 30; platAmt = amount - refAmt; }
    ...
    claimable[p.referrer][asset] += refAmt; reserved[asset] += refAmt;
    claimable[platform][asset] += platAmt; reserved[asset] += platAmt;
}
```

No caller check, no provenance check, no token whitelist. `PeepsBondingV3Factory.createTokenWithPlan`
(via `_bindReferralPlan`) calls `setTokenPlan(token, Plan.Normal, referrer, creator)` on the hub for
any non-zero `referrer`; `creator` is the router caller and `referrer != creator` is enforced (`SelfReferral`).
Special offer path exists (`redeemSpecialOffer`, 12 offers created historically; binder-only) but only
binder/factory can redeem, and any offer share is still only ≤3 A913 tokens (<$0.005 at live price).
Events show no `notifyFees`/`claim`/free-attribution events after block 143000000; the last event at all
is block 68,834,888; the free balance remained untouched.

Attacker flow: deploy `PeepsClaimer(owner=sender)` → sender calls router `createToken{value:0.00025 ether}`
with `referrer=claimer`, `specialCodeHash=0`, `creator=sender` → `claimer.notifyAndClaim(token, A913,
free=3e18, minClaim=5e17)` calls permissionless `notifyFees` then `claim(A913)` and forwards 0.5 A913.

### 1.3 Live state reads (raw, pinned block 143752595; `evidence/raw_rpc_pinned_143752595.json`)

| Call | Result |
|---|---|
| `A913.balanceOf(feeRouter)` | `3000000000000000000` (3e18) |
| `feeRouter.reserved(A913)` | `0` |
| `feeRouter.claimable(platform, A913)` | `0` |
| `feeRouter.reserved(WETH)` / `WETH.balanceOf(feeRouter)` | `5925150000000` / `5925150000000` (free 0) |
| `feeRouter.reserved(FS901)` / `FS901.balanceOf(feeRouter)` | `3208152428375050162131` / same (free 0) |
| `USDG6.balanceOf(feeRouter)` | `0` (canonical USDG absent) |
| `A913.decimals()` / `totalSupply()` | `18` / `999999997000000000000000000` |
| `A913/WETH V3 pool 0x6596...` | token0 WETH, token1 A913, fee 100 (0.01%), `liquidity()=0`, WETH balance `76648050335742` wei (0.00007665 WETH), A913 balance `561,765,930.213...e18`; slot0 sqrtPriceX96 `887271` (stale/manipulated) |
| `A913` top pool / GeckoTerminal | price USD **0.0001231125152**, FDV $123,112.52, total reserve $5.06; V4 pool `0x8fe1...` "USDG / USDG 95%" reserve **$2.1032**, 0 volume; V3 quote $0.001685014436 (empty liquidity) |
| Canonical USDG6 | V3 WETH/USDG 0.01% pool `0x52e65b...` liquidity `0x05e3501a18d3d4a3`, ~$8.04M reserve, price $1.00026 |
| Fee router native ETH | `0` |
| Fee router platform ETH | `691635000000` wei (if unrelated) |
| `hub.planFactory(V3F)` / `hub.planFactory(V4F)` | `true` / `true` |
| `F3.feeRouter()` | `0x3530...` (hub) |
| `F3.creationFee()` / `F3.pauseCreates()` | `250000000000000` / `false` |
| `R3.factory()` | `0x84A9Ac2A...` |

Fork tests (`evidence/fork_exploit_control.log`; pinned block 143752595, 7/7 PASS):
`test_exploit_live_pin` claims 0.5e18 A913; `test_helper_contract_exploit_live_pin` proves the
single-key helper flow; negative controls prove no-referrer yields Plan.None and attacker 0,
no-notify yields 0/revert, a second notify is a no-op with free=0, and WETH/FS901/canonical USDG
have zero free balance; gas measured create 3,141,020 / notify 114,727 / claim 86,579.
Old-pin run (`evidence/fork_exploit_oldpin_143000000.log`) PASS at block 143000000 (same 3e18 free).

### 1.4 Difference table: dossier vs live

| Claim | Dossier (block 143000000 / 143629541) | Live (block 143752595) | Difference / explanation |
|---|---:|---:|---|
| Free balance / reserved | 3e18 / 0 | 3e18 / 0 | **unchanged**; no fee-router events after block 143000000 (all logs scanned 24,990,000→143,752,595; 387 total, latest block 68,834,888) |
| Fee router code | 8,563 B, stated hash f16b79cd... | 8,563 B, hash `0x905ae1...` | hash-method discrepancy; bytecode identical at 143000000/143614000/143752595 |
| A913 price used | $1.00007 ("USDG") | $0.000123 (top pool); $0.001685 stale empty V3 | **dossier used canonical USDG price for an 18-dec symbol clone; no llama price for A913** |
| Revenue 0.5 asset | $0.500035 | $0.000062–$0.000843 (upper bound, zero slippage) | −99.8% to −99.99% |
| Creation fee / gas | $0.36575 + $0.09778 = $0.46354 | $0.369858 + $0.098964 core = $0.468822; all-in $0.485852 | ETH $1,479.43 vs $1,463; gas 3,342,326 vs 3,342,103 |
| Net | +$0.0365 | **-$0.467979 core / -$0.485010 all-in** (best case) | negative; not a rounding issue |
| Canonical USDG6 in router | not distinguished | 0 | only A913 (spoof) is free |
| WETH / FS901 free | dossier ignored | free = 0 (both fully reserved) | no additional free value |
| Special offers | not assessed | 12 created historically, binder-only redemption; max 3 A913 (<$0.005) | cannot improve economics |
| Explorer/docs context | — | Vimen deploy runbook: "fake tokens with identical tickers exist" on Robinhood Chain | confirms symbol cloning hazard |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Nitro Delayed Inbox
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector `0x439370b1`; live
  `eth_estimateGas` **92,957** gas at mainnet gasPrice 59,245,550 wei = `0.000005507` ETH ≈ **$0.00815**;
  expected time ~10 min; min = msg.value > 0 (no protocol min); fallback: Across Ethereum ETH → Robinhood
  ETH live quote 0.001 ETH → **0.000995327693 ETH**, total fee **0.000004672307 ETH (~$0.00691, 0.467%)**,
  fill ~2s, `minDeposit=0.000338272106 ETH`, max 140.78 ETH. Gas token on Robinhood Chain is **ETH**
  (bridged by either route). Canonical L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`.
- **Robinhood Chain → ETH treasury (profit asset A913):** **no viable route.** Across returns
  `INVALID_PARAM: Unsupported token on given origin chain` for A913 (`across_a913_...` in
  `evidence/bridge_and_market_raw.json`). On-chain A913/WETH V3 pool `0x6596...` has `liquidity()=0`
  and only 0.0000766 WETH; the only A913 pool with reserve is Uniswap V4 A913/canonical-USDG
  (~$2.10 reserve, 95% fee, $0.000123 price). Even if 0.5 A913 could be swapped at the stale spot
  ($0.000843), that value is below Across's **minDeposit 0.500120 USDG** and far below Ethereum swap gas.
  **Net repatriated value: ~$0.00** (stranded A913; best-case marked value <$0.001).
- **Fallback route if asset were canonical USDG6 (not applicable here):** Across USDG6 → Ethereum
  USDC 1 USDG → 0.986051 USDC (fee 0.013949 = 1.395% at tiny size; minDeposit 0.500120 USDG; ~8s), then
  mainnet Uniswap V3 USDC/WETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`; canonical 7-day
  Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, Relay/LiFi as fallback. Unhelpful for A913.
- **All-in net (best case):** revenue $0.000843 − creation $0.369858 − core gas $0.098964 − helper
  deploy est $0.008883 − L1 funding $0.008148 = **-$0.485010**. Worst-case loss if broadcast: the same
  ~$0.485 (no principal beyond fee/gas); if partial failure, fee may be spent without claim.

## 3. Private mempool / front-running

- Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx
  mempool and no known Flashbots Protect / MEV Blocker / bloXroute private relay**. Submit via the
  official sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC
  (`PRIVATE_RPC_URL`); ordering is FIFO. No bundle/private-orderflow endpoint is documented (UNVERIFIED).
- Copycat analysis: `notifyFees` is permissionless and first-call-wins for the free balance. A searcher
  would need to deploy/use their own token with a registered plan (creation fee 0.00025 ETH) and call
  `notifyFees` before us to divert 1/6 of A913. At live A913 value (<$0.001), that costs >$0.37 to
  capture <$0.001, so rational copycats/front-runners do not exist. If the token were worth $1, a
  searcher seeing the createToken tx could race `notifyFees`; use private/trusted RPC and preflight.
- Atomicity: our flow is 3 txs (deploy helper, create token, helper notify+claim). A front-run between
  createToken and notify could only redirect the tiny free share to a competing plan; no funds beyond
  fee/gas are at risk. Everything is bounded by `MIN_CLAIM` guard.

## 4. Flashloan feasibility

- **Verdict: unnecessary (capital is dust, $0.48 < $500) and impossible for the fee asset's value.**
- Hypotheses: (a) atomic flashloan of required asset — not applicable: the asset is claimed from the
  router's free balance; no capital is locked; the only needed ETH is 0.00025 ETH creation fee + gas,
  which is dust and cannot be flashloaned as ETH in a useful way (not needed). (b) acquisition-only
  flashloan — no token acquisition required (attacker receives A913 directly). (c) LP/receipt/PT token
  flashloan — none exists for A913; V3 pool liquidity=0; V4 pool reserve $2.10 cannot lend. (d)
  flashloan + collateralized loop — no yield loop; free balance is one-shot. (e) non-atomic substitute
  — not needed; flow is just 3 ordinary txs and fits budget.
- Exact math: capital = 0.00025 ETH + ~0.000067 ETH gas = ~0.000317 ETH ≈ $0.469; no lender needed;
  any flashloan fee would only worsen a negative-net trade. No fork proof of a lender is required or
  meaningful. `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- All-in minimum capital: **$0.485852** (creation fee $0.369858 + measured core gas $0.098964 + helper
  deploy est $0.008883 + canonical L1 funding gas $0.008148; across fee fallback $0.00691 similar).
  Fits the **$500** budget with ~$499.51 unused; not capital-gated.
- If L2 ETH is already funded, execution needs only **$0.468822** (0.000317 ETH).
- **Loopability: no (one-shot).** After one `notifyFees`, `reserved(A913)=3e18`, `free=0`; a second
  `notifyFees` is a no-op (fork-proven), and `claim` zeroes claimable. Same 3e18 cannot be attributed
  twice or split across tokens. Binding constraint is the single free balance of A913 (3e18); there is
  no decay/loop; stop condition is free=0.
- If more free A913 is later added (e.g., new fees), repeat would require new token creation fee
  0.00025 ETH each time; at live A913 price each attempt loses ~$0.47, so no loop is economical.

## 6. Maximum profit and siblings

- **Maximum extractable now (live, capped by free balance):** gross = `3e18 * 5/30 = 0.5e18` A913.
  Value at best stale V3 quote $0.001685 = **$0.000843**; top-pool quote $0.000123 = **$0.000062**;
  net after all-in cost = **≤ -$0.485** (optimized size is fixed; taking less reduces claimable share
  linearly without reducing creation fee, so full amount is optimal and still negative).
- Arithmetic: revenue = 0.5 × 0.001685014436 = $0.000842507; cost = 0.369857855 + 0.107846870 +
  0.008147656 = $0.485852; net = -$0.485010. If using top-pool price, net = -$0.485791.
- **Sibling table** (full detail in `evidence/siblings_and_overlap.json`):

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Peeps fee-router free A913 (target) | Robinhood | `0xd729...81B1D` | free 3 A913 ≈ $0.0004–$0.0025 | $0.00084 best-case gross | NO-GO: claim works, token illiquid; `raw_rpc_pinned...` |
| Fee-router free WETH / FS901 | Robinhood | `0xd729...81B1D` | WETH 5.925e12 wei, FS901 3.208e21 wei | $0 | Fully reserved (free=0); canonical USDG6=0; ETH=0 |
| PeepsV4DividendDistributor (older) | Robinhood | `0xD6B9800F...0048d` | 0.0003399 WETH ≈ $0.503 | $0 | 11 tokens all pendingWeth/Meme=0; 339,899,999,999,994 wei withdrawable by existing shares = balance; new sync shares get negative MPS correction; no theft; `d6b9_dividend_distributor_check.json` |
| Peeps graduate V4 DividendDistributor | Robinhood | `0xeE1A4d88...2A92` | 0 | $0 | zero WETH/A913/USDG6 balances |
| Peeps other chains / deployments | none | n/a | — | $0 | DefiLlama lists Peeps only Robinhood Chain; deploy scripts require chainid 4663 |
| Special offer plans | Robinhood | `0xd729...81B1D` | max 3 A913 per offer | <$0.005 gross | 12 offers created, binder-only redemption; even FullCut 3 A913 < creation cost; not attacker-accessible as referrer |

- Duplicate/overlap check: only EX-75 dossier mentions Peeps/0xd729; no other EX dossier or prior execution
  report references PeepsProtocolFeeRouter (EX-42/43/47/60/34/61 are unrelated Robinhood protocols).
  No sibling better than target; maximum extractable capped by free A913 value and lack of exit.

## 7. Timing, locks and maturity

- No gate, oracle, epoch, keeper, role, or signature. `notifyFees`/`claim` are permissionless and
  executable at T0 (the free balance has persisted at least since block 143000000 on 2026-12-21).
- No lock >24h: funds (0.5 A913) arrive immediately on claim; but they are not liquid/repatriable.
- Dated calendar: **T0 2026-12-22 ~01:30 UTC** monitor/preflight free balance → same block/seconds:
  deploy `PeepsClaimer`, `createToken` (fee 0.00025 ETH), `notifyFees`, `claim` → T0+seconds: receive
  0.5 A913 (stranded; no exit route). No maturity; `maturity_days=0`, `maturity_date=""`.
- If gating were only ETH price: with $1 asset, break-even ETH ≈$1,578 at 0.02 gwei (dossier); at live
  A913 value no sane ETH price makes it profitable (creation fee alone exceeds revenue unless ETH < $3.37/token
  at top price, and even then gas > value).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: notifyFees/claim reverts, plan not set, helper owner/self-referral failure | L | M | Fork-proven 7/7 tests at pin and old pin; preflight verifies hub/planFactory/feeRouter and plan==Normal; `MIN_CLAIM` guard; helper owner-only | Low; partial failure loses fee/gas |
| Metadata: codehash mismatch dossier vs runtime | M | L | Same 8,563 B bytecode and behavior at all pins; recovered source matches fork execution | Source-compile equivalence UNVERIFIED |
| Market: A913 is an illiquid 18-dec symbol clone, no DEX depth or $1 redemption | H | H | This is the decisive NO-GO; verify canonical USDG6 0x5fc5 vs A913; do not broadcast | Total revenue loss vs dossier; net -$0.485 |
| Execution: RPC/gas/nonce, helper deployment, wrong chain | L | M | Chain-id 4663 check, dry-run default, confirmation env, preflight, gas margin 0.0001 ETH | Gas ~$0.10 |
| MEV/front-running/copycat: permissionless first-call-wins notifyFees | L | L | No public mempool on Robinhood; FIFO sequencer; negative value makes copycat irrational; private RPC | Tiny race risk if A913 value changes |
| Bridge: A913 unsupported by Across; V3 pool zero liquidity; V4 $2.10 reserve; canonical 7-day fallback unusable for A913 | H | H | No mitigation; asset cannot be repatriated economically | Profit stranded; NO-GO |
| Regulatory/legal: token spoofing/exploit, no KYC; no profit | L | M | Do not execute; if executed, token could be flagged as counterfeit | Reputational/compliance risk |
| Counterparty/admin: owner `skimToPlatform` could remove 3 A913; factory/owner upgrades or pause creates; platform share 5/6 | M | L | Preflight checks live free balance/reserved/planFactory/pause; owner cannot alter our plan tokens; value dust | Free balance can vanish; low impact |
| Token behavior: A913 could be non-standard/proxy upgraded/time-limited | M | M | 18 decimals verified; minimal proxy implementation `0x3de12e...`; standard ERC20 calls work in fork | Fake token, no redemption |

- **Worst-case loss** including gas/bridge: **≈ -$0.485** (creation fee $0.370 + gas/helper $0.108 +
  L1 funding $0.008; asset worth ≤$0.00084). No principal beyond these costs; A913 proceeds stranded.

## 9. Execution package

- Files: `broadcast/README.md` (commands, env names, addresses, expected output, abort conditions,
  explorer/bridge/private-mempool notes); `broadcast/run.sh` (preflight + dry-run default + chain-id 4663
  check + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX75` gate); `broadcast/submit.sh` (guarded wrapper);
  `broadcast/foundry.toml`; `broadcast/src/PeepsClaimer.sol`; `broadcast/script/Exploit.s.sol`
  (`vm.startBroadcast(PRIVATE_KEY)`, deploy helper, create token, notify+claim);
  `broadcast/test/ForkProof.t.sol` (7 tests: exploit, helper, 4 negative controls, gas);
  `broadcast/unsigned_txs.json` (unsigned calldata templates).
- Exact commands and env names (no values/keys): see `broadcast/README.md`; required `RPC_URL`,
  `PRIVATE_KEY`, optional `MIN_CLAIM`, `FREE_AMOUNT`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`.
- Preflight checks: chain 4663; router/factory/hub wiring; planFactory true; creationFee 0.00025 ETH;
  pauseCreates false; A913 decimals 18; free A913 ≥3e18; sender ETH ≥0.00035; then dry-run
  `forge script ... --fork-url "$RPC_URL" --sender "$SENDER" -vvvv` (no broadcast). Broadcast path
  uses `--broadcast` with `PRIVATE_RPC_URL` default `$RPC_URL` (Robinhood sequencer; no private relay).
- Expected output: plan Normal with referrer helper/creator sender; claim 0.5e18 A913; net negative
  warning printed. Abort conditions listed in README/section 10; no secrets in any file.
- Simulation evidence: `evidence/fork_exploit_control.log`, `evidence/fork_exploit_oldpin_143000000.log`.
- Rollback: if deploy/create fail, only gas/creation fee spent; if notify lands but claim fails,
  `claimable[claimer][A913]=5e17` persists and helper `notifyAndClaim` can be retried; if second notify
  attempted, free=0 (no double dip). No funds beyond fee/gas at risk.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The permissionless free-balance attribution is real and still live, but the
dossier mispriced the free asset by ~600×: A913 is an illiquid 18-decimal symbol clone (top-pool price
$0.000123; stale V3 spot $0.001685; V3 pool liquidity=0; V4 pool reserve ~$2.10), whereas canonical
USDG is 6-decimal `0x5fc5...` (price ~$1.00026) and is not held by the fee router. Claiming 0.5 A913
yields at most **$0.000843** gross (best-case) against a live all-in cost of **$0.485852** (creation fee
$0.369858 + core gas $0.098964 + helper est $0.008883 + L1 deposit gas $0.008148), i.e. **expected net
now = -$0.485010** (core-only -$0.467979). No path to repatriate A913 (Across unsupported; DEX
liquidity absent). The $500 budget is sufficient; the blocker is token value/exit, not capital,
access control, timing or rights. Other free balances are zero (WETH/FS901 fully reserved; canonical
USDG6 absent) and the only sibling (D6B9 dividend distributor) has zero pending pots and its WETH
balance is already owed to existing share accounts.

**What would change the verdict:** A913 acquiring real $1 redemption/DEX depth for ≥3-4 tokens
(flipping net positive at current state), OR the fee router holding free canonical USDG6/WETH with
1/6 share ≥ ~$0.48 (~$2.9 free value), OR a creation-fee reduction below the value of 1/6 free balance.
Until then, do not broadcast; category remains `no_go`.

Residual caveats: recovered source compile equivalence UNVERIFIED (fork behavior proven); exact A913
liquidation value UNVERIFIED (no active liquidity); private sequencer orderflow unknown.

## 11. Evidence index

- `evidence/pinned_block_143752595.json` — pinned header/hash/timestamp/baseFee/latest block.
- `evidence/raw_rpc_pinned_143752595.json` — all raw eth_call/eth_getCode/eth_getBalance/eth_getBlock results
  at pin (fee router free/reserved/platform/owner/binder/hub/factory wiring, A913/USDG6/WETH/FS901 metadata
  and balances, V3 pool state/liquidity, A913 vs canonical USDG pools).
- `evidence/code_hashes.json` — runtime sizes/keccak at blocks 143000000/143614000/143752595 and dossier hash discrepancy.
- `evidence/fork_exploit_control.log` — 7/7 PASS fork tests at pin 143752595 incl. negative controls/gas.
- `evidence/fork_exploit_oldpin_143000000.log` — state/fork reproduction at dossier pin 143000000.
- `evidence/bridge_and_market_raw.json` — raw Across quotes (ETH→RH, A913 unsupported), GeckoTerminal
  A913/canonical USDG pools/prices, DefiLlama coin prices.
- `evidence/eth_mainnet_funding.json` — mainnet Chainlink ETH/USD ($1,479.4314), gas price 59,245,550 wei,
  depositEth gas estimate 92,957, mainnet block 26,682,730.
- `evidence/calculations.json` — exact arithmetic (creation fee, gas, revenue bounds, net core/all-in, dossier delta).
- `evidence/d6b9_dividend_distributor_check.json` — 11 configured tokens states, RewardNotified events,
  share accounts, withdrawable WETH sum vs contract balance.
- `evidence/siblings_and_overlap.json` — duplicate/overlap search, sibling table, no other chain.
- `evidence/unverified.json` — UNVERIFIED items and exact blockers.
- `evidence/deployed_PeepsProtocolFeeRouter_0xd729.sol`, `evidence/PeepsFeeRouterBinderHub.sol`,
  `evidence/PeepsBondingV3Factory.sol` — source artifacts (recovered/verified repo).
- **UNVERIFIED blockers:** exact A913 liquidation value (no on-chain executable liquidity; only indexer/stale
  spot bounds); source-bytecode compile equivalence (recovered decompiled source, codehash method mismatch);
  private sequencer orderflow endpoint; exhaustive spam-token balance scan (known/valued assets checked).
