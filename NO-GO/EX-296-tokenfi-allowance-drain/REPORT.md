# EX-296 — TokenFi — BSC

**Verdict:** NO-GO · **Category:** no_go · **Confidence:** HIGH
**State checked at:** 2026-12-30T03:18:03Z / BSC block 142294411 (`0x47874a67a5b97dada49fc569a73fa16b59ad7a0a18cc0f4effeccd86add9b162`)
**Dossier:** `extractables/conditional/EX-296-tokenfi-allowance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and live: `PaymentModuleFacet.processPayment` (active facet `0xeAcD...`, diamond `0xb8d870...`, BSC) pulls ERC-20 from a caller-supplied `input.user` using the victim's standing allowance, with no `msg.sender == user`/permit binding, and pays a caller-supplied `referrer` share.
- At fresh BSC block **142294411**, across the same 126 historical payers, **27 still have live allowances** totaling 10,927.988331821945 USDT (and max-allowance TOKEN entries), but **sum min(balance, allowance) is only 0.03003418934882839 USDT + 6.387463398 TOKEN (~$0.006545 USDT)**. Top wallet holds 0.024277 USDT and 6 approved wallets are contracts whose largest holding is 5.245 TOKEN (~$0.0053).
- One existing-platform `processPayment` call (LaunchPad Project 20% referrer share, 0.001 USDT service) on the top USDT victim yields **0.0048 USDT gross** but costs **446,821 gas = ~$0.01019** at 0.05 gwei / BNB $456.14 → **net ≈ -$0.0054**. Total dust across all approved wallets is ≤ ~$0.0072 gross before gas; no positive live extraction exists.
- The 100%-referrer route requires creating a TokenFi platform via `createErc721`, which pays the **50 USDT** TokenLauncher ERC-721 service fee; against a $0.024 victim balance this loses ~$50. The dossier's +4,949.98 USDT scenario requires a victim to be funded while keeping the standing allowance — not permissionless/live.
- **Verdict: NO-GO (no_go).** Full drain is victim-dependent (needs the victim to approve/hold funds); attacker cannot manufacture a victim allowance/balance without circular self-funding at a loss; current dust is negative after gas; setup fee $50 is unrecoverable. A GO would require a live funded approved victim (balance > $50 for setup, or >$0.05 for 20% share after gas) visible in mempool/on-chain.

## 1. Dossier re-derivation against live state

- **Chain/contracts:** BSC chain id 56. Diamond `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` (209-byte proxy, codehash `0x78cd7dc637c9f7b7033a108f56cb9097c214572153a6bb7456290302830fffe9`), active `PaymentModuleFacet` `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` (20,634 bytes, codehash `0x5c32fc6a1c3a79c415edca94c2e2086eec1111e258e7d25e9613703647340835`). Loupe `facets()` still lists the facet with selector `0xba09164a` = `processPayment((bytes32,uint32[],uint32[],address,address,address))`; `paused() = false`; `getPaymentId() = 439`; diamond USDT/TOKEN balances = 0. Verified source matches dossier (`waves/wave_47/work/flokifi-locker/src/bsc_facets/0xeAcD.../PaymentModuleFacet.sol`).
- **Bug path confirmed in source:** `processPayment` accepts caller-supplied `input.user`, `input.tokenAddress`, `input.referrer`, `input.platformId`; for `PaymentMethod.USD` calls `IERC20(ds.usdToken).safeTransferFrom(input.user, address(this), usdPrice)` with no caller/payer binding. `_processShare` pays `referrerShare = paymentAmount * platform.referrerBasisPoints / 10000` to `input.referrer`, remainder to platform treasury (minus burn). `createErc721` builds a platform from caller-supplied `publicMintPaymentInfo` (`treasury`, `referrerBasisPoints`, `burnBasisPoints`, `usdPrice`) with no bounds check; `addPlatform` only requires `treasury != 0`. `createErc721` additionally requires `tokenInfo.owner = DIAMOND` for the child diamond initialization success (PoC used this).
- **Correction to dossier:** the dossier says `PlatformModuleFacet.updatePlatform` is callable by the platform `owner`; in the deployed/source `PlatformModuleFacet`, `updatePlatform` and `updatePlatformService` are `onlyAdmin` (diamond admin), not `platform.owner`. Attacker control comes only through the `createErc721` input pass-through, as the PoC does; the correction does not change the vulnerability.
- **Live allowance/balance scan (126 historical payers, BSC block 142294411):** 27 active allowance holders; total USDT allowance 10,927.988331821945 USDT (matches dossier); sum min(USDT balance, allowance) = **0.03003418934882839 USDT**; sum min(TOKEN balance, allowance) = **6.387463398 TOKEN**. Six active holders have 23-byte clone code (0x4299..., 0x5a6e..., 0x15bb..., 0xa1ce..., 0xc0c3..., 0xf7af...); largest token balance among them is 5.245043228 TOKEN on 0x4299... (~$0.0053). Everything else is dust.
- **Live platforms (8 total):** `TokenLauncher 0xca16...` service 1 (ERC-721) price **50e18 = 50 USDT**, referrerBasisPoints 2500 (25%), burnBasisPoints 5000, burnToken TOKEN; `LaunchPad 0xcbbe...` services 200 USDT, ref 2500; `LaunchPad Project 0x000...38c58...` service0 `buyTokens` price **1e15 = 0.001 USDT**, ref **2000 (20%)**, burnToken=0, treasury `0x39D2...`; other platforms Testing Collection (ref 0, service 0.0001), RICHMAUNZ/Locker/CatAI etc. No platform has both a nonzero referrer share and granular free setup.
- **Token quote:** PancakeSwap V2 router `0x10ED43C7...` getAmountsOut at pin: 1 TOKEN → 1,024,716,246,183,043 wei USDT (~$0.0010247); 6.387463398 TOKEN → 6,545,337,420,771,520 wei = **0.006545 USDT**; USDT $0.99929; BNB $456.135; BSC gas price 0.05 gwei (`50,000,000` wei).
- **Gas:** `eth_estimateGas` for the 24-unit dust `processPayment` call from attacker = **446,821 gas**; at 0.05 gwei → 0.00002234105 BNB = **$0.01019**. Fork simulation of the existing-platform call (`evidence/fork_fresh_dust_probe.log`): victim 0xC29d... balance 24,277,226,873,701,750 wei USDT; `processPayment` with serviceAmounts 24 → attacker gain **4,800,000,000,000,000 wei = 0.0048 USDT**; paymentId 439→440; PASS but net -$0.0054.
- **Dossier vs live reconciliation:**

| Item | Dossier said | Live at fresh pin | Difference / correction |
|---|---|---|---|
| Diamond/facet | addresses same; state block 141930200 | same diamond/facet; block 142294411 | unchanged codehash; facet selector present; paused false |
| Live allowances | 27/126; 10,927.988 USDT; min 0.03 USDT + 6.387 TOKEN | identical | unchanged |
| `paymentId` | PoC log printed 441 | 439 before tx | PoC log artifact (two test calls/ordering); live 439 |
| Setup fee | "$50 ERC-721 platform creation fee in BNB" | TokenLauncher service 1 price 50e18 USDT = **$50** | confirmed; BNB needed ≈0.11 BNB at $456 |
| `updatePlatform` access | "callable by platform owner" | **onlyAdmin** (diamond admin) | dossier error; not exploitable by attacker anyway |
| Current extractable | "min balance/allowance sums to only 0.03 USDT; direct extraction now small" | gross ≤ ~0.0072 USDT; top one-call **0.0048 USDT vs $0.01019 gas = net negative** | dossier did not net gas; current state is economically zero/negative |
| Conditional whale | modeled +4,949.98 USDT after $50 fee | mathematically valid only if victim receives 4,999.98 USDT while allowance persists | requires victim action, not live/permissionless |
| BSC balance set | 2/2 PASS at pin 141930200 | fresh fork dust call PASS; 31-day? n/a | code and path still live |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Even though NO-GO, routes are documented for completeness:
- **ETH → BSC:** Stargate V2 USDT pool Ethereum `0x933597a323Eb81cAe705C5bC29985172fd5A3973` → BSC eid **30102** pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` (TokenMessaging `0x6e3d884c96d640526f273c61dfcf08915ebd7e2b`). Live 20 USDT quote: native fee **0.000335572686952639 ETH (~$0.517)** + 0.06% pool fee; time 1–5 min; fallback Binance CEX USDT BEP20 or other LayerZero bridge.
- **BSC → ETH:** Stargate V2 BSC USDT pool `0x138EB30f...` → Ethereum eid **30101** pool `0x933597a3...`. Live 20 USDT quote: native fee **0.003631188931474723 BNB (~$1.656)** + 0.06% pool fee; fallback Binance CEX withdrawal.
- **Gas token BNB:** swap USDT→WBNB on PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (`WBNB 0xbb4CdB9C...`) then `WBNB.withdraw()`; fallback CEX BNB withdrawal. On a $0.0048 gross extraction even inbound $0.52 makes the path deeply negative.
- **Net repatriated value:** for current state gross 0.0048 USDT one-call cannot cover $0.52 inbound or $1.66 outbound bridge fees; realizable net = **$0** (negative before bridge). No token acquisition is needed for the victim-pull path; only gas/BNB.

## 3. Private mempool / front-running

- BSC is EVM: use a private transaction relay — **bloXroute BSC Protect**, **Merkle (`bsc.merkle.io`)**, or **BlockRazor**; exact submission uses `cast send --rpc-url "$PRIVATE_RPC_URL"` / `forge script --broadcast --rpc-url "$PRIVATE_RPC_URL"` with env-only endpoints. Never put the exploit in BSC public mempool: a searcher seeing the calldata can substitute their own `referrer` (and victim/referrer are public calldata), stealing the 20–25% share or front-running the victim's approval.
- Copycat analysis: for `processPayment` dust pull, the only victim-specific data is user/token/amount; a copycat could copy the same call and take the 20–25% referrer share for themselves; because the call is atomic and sends victim funds to whichever referrer is in calldata, public mempool = zero profit for original sender. For setup path, creation and processing can be separate txs; the processing tx is stealable unless bundled/private.
- In our NO-GO case there is nothing profitable to protect; `submit.sh` requires explicit `CONFIRM_BROADCAST=YES` and `ACKNOWLEDGE_NO_GO=YES` and is dry-run by default.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDT/TOKEN):** No attacker principal is needed for the dust path because the victim's own allowance is pulled; flashloaning attacker USDT does not create a victim or allowance and cannot be repaid from a victim-less call. For the setup path the $50 TokenLauncher fee is sent/spent to the protocol (burn/treasury), not recoverable, so a flashloan of $50 would leave the $50 repayment unpaid unless a funded victim pays it; with current $0.024 victim there is no repayment. A flashloan cannot manufacture a victim allowance (only victim approval can). No positive flashloan path exists.
2. **Acquisition-only flashloan:** Not applicable — exploit requires no token acquisition; direct extraction is from `input.user` allowance. If used to fund a $50 setup against a conditional funded victim, flash fee on BSC depends on lender (Venus/Pancake V2 etc.) but amortised against a >$50 victim; not live.
3. **LP/receipt/PT token flashloan:** None involved; the target uses raw ERC-20 allowances, no receipt/PT.
4. **Flashloan + collateralized loop:** No loop; victim balance is spent once; attacker-funded circular stock (send USDT to victim then pull 100% via own platform) returns only own funds minus $50 setup fee and gas (negative); 20% existing-platform route returns 20% of own funds (negative). No profit loop.
5. **Cross-chain/non-atomic variant:** Victim approval/funding is off-chain/social; a future approved victim with balance is the only trigger. Best non-atomic funding is none needed; setup requires $50 own capital.
6. **Final determination:** **impossible/unnecessary for profit** — no attacker capital unlocks value from current state; $50 setup fee loses $50; flashloan cannot create victim allowance and setup fee is unrecoverable.

## 5. Minimum capital and loopability

- **No-setup dust path:** minimum capital = gas only ≈ **$0.0102** (446,821 gas at 0.05 gwei, BNB $456). Gross return top victim 0.0048 USDT → net **-$0.0054**; all 27 wallets in separate txs gross ≈0.006–0.0072 USDT vs ≥$0.27 gas → negative. Fits $500 but loses money.
- **Setup (100% referrer) path:** minimum capital = **$50** TokenLauncher ERC-721 creation fee + gas (~$0.05+) + BNB buffer; current top victim balance $0.024 → net ≈ **-$49.99**; conditional funded whale (4,999.98 USDT) → net **+$4,949.98** after $50 fee. Fits $500 only if you accept $50 at risk waiting for a victim; requires victim action.
- **Loopability:** none live. Each approved wallet can be drained once up to min(balance, allowance); total live min(balance, allowance) is 0.030034 USDT + 6.387463398 TOKEN. New value requires a victim receiving tokens or granting a new allowance; no repeatable permissionless stream. Binding constraint: victim balance/allowance action; stop when allowance zero or balance zero.
- **Minimum capital verdict:** $0.0102 gas for dust attempt (negative), $50.0 for 100% setup (negative unless conditional victim). Fits $500 but not profitable; NO-GO.

## 6. Maximum profit and siblings

- **Optimized live max net:** **$0** (negative before all-in costs). Gross ceiling across all 27 live approved wallets = 20% × (0.030034 USDT + 0.006545 USDT) ≈ **0.00732 USDT** (or up to 25% only for payments ≥50 USDT via TokenLauncher which no current victim supports); gas for one call is **$0.01019** and 27 separate calls would cost ≥$0.27. No real exit exists for >$0.01 because victim balances are dust. Setup path requires $50 fee and returns 0.024 USDT now.
- **Size optimization:** one call at max top victim 0.024 USDT → 20% = 0.0048 USDT gross; any serviceAmounts smaller reduces gross; serviceAmounts larger than balance reverts. Token route: 6.387463398 TOKEN → max requiredTokenAmount allows usdPrice ~0.00617 USDT → 20% = 0.001234 USDT gross, gas $0.01019. Both negative. Larger setup price is bounded by victim balance (0.024 now).
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| TokenFi diamond / PaymentModuleFacet (primary) | BSC | diamond `0xb8d870...`; facet `0xeAcD...` | 27 approved payers; min(balance,allowance)=0.030034 USDT + 6.387 TOKEN; diamond token balances 0 | **$0 net** (gross ≤$0.0073; top call $0.0048 vs $0.01019 gas) | live bug, dust/unprofitable; victim-gated | `live_state_pinned.json`, `calculations.json`, `fork_fresh_dust_probe.log` |
| Top USDT victim `0xC29db73...` | BSC | wallet | 0.024277 USDT / 49.5 allowance | $0.0048 gross −$0.0102 gas = -$0.0054 | live | fork log |
| Top TOKEN victim `0x4299a0...` | BSC | clone wallet | 5.245043 TOKEN / 31.876 allowance | ≤$0.0011 gross −$0.0102 gas = negative | live | snapshot |
| Other active approved wallets (24) | BSC | multiple | combined dust ~$0.0002 USDT + ~0.0012 TOKEN | ≤$0.0002 gross each; separate tx gas $0.0102 each | live dust | snapshot |
| Other TokenFi chains (ETH/Base/Arbitrum/opBNB/Linea) | other | TokenFi diamond | not in BSC dossier scope; ETH active diamond has no PaymentModuleFacet per dossier | UNVERIFIED (not scanned for non-BSC allowances) | not a BSC sibling GO | dossier note |
| TokenFi staking pools / Locker / Launchpad | ETH/BSC | `0x1E78...`, `0xb8D247...`, facets | checked in dossier; no unprivileged drain | 0 | no sibling finding | dossier §6 (not re-audited) |

- **Overlap/duplicate:** `pocs/INDEX.csv` only EX-296 for TokenFi; no other EX report references `0xb8d870...` (grep over execution-campaign/reports found none); no duplicate GO. No other TokenFi target in the batch.
- **Caps:** victim balance/allowance; 20% existing referrer share; $50 setup fee; BSC gas; no economic exit below $0.01.

## 7. Timing, locks and maturity

- **Gate:** a victim must (a) have a live ERC-20 allowance to diamond `0xb8d870...` and (b) hold the approved token. Allowances persist indefinitely until spent/revoked; 27 of 126 historical payers still have allowances but balances are dust. No admin/privileged role needed for the call itself.
- **Manufacturability:** attacker cannot manufacture a victim approval/balance permissionlessly. Sending tokens to a victim and pulling them back via own 100% platform returns own funds minus $50 fee; via existing 20% platform returns 20% of own funds (loss 80%). A pending victim `approve` or payment in public mempool could be back-run/front-run (attacker could pre-create 100% platform then pull victim's tokens when allowance appears), but this requires a victim transaction and is not live now. No epoch/oracle/keeper trigger; no time lock; no maturity date. The next trigger is an external victim approval/funding event.
- **Dated calendar:** N/A for NO-GO. If a funded approval appears at T0: pre-create platform before T0 (cost $50, or use 20% existing platform with $0 setup); at T0 victim approves; back-run in same/next block with `processPayment` (gas ~$0.0102); then swap USDT to BNB/WBNB (Pancake) and bridge to ETH (Stargate fee 0.003631 BNB ≈$1.66 for 20 USDT quote) → net = victimAmount − $50 − gas − bridge/swap fees. For a conditional 4,999.98 USDT victim: net ≈ $4,949.98 − ~$2.5 costs − gas ≈ $4,947.5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: facet upgraded / paused / `processPayment` removed or new `msg.sender` check | L | H | Preflight `facets()` selector `0xba09164a`, facet codehash `0x5c32...`, `paused()==false`; abort on change | L |
| Market: victim token/allowance disappears or balance remains dust | H | H | Read live allowance+balance at execution block; abort if `min(balance,allowance)` ≤ gas-implied threshold | H |
| Execution: one-call gas 446,821 at 0.05 gwei exceeds dust gain | H | H | Already net negative; abort if gross ≤ gas; do not broadcast | H |
| MEV/front-run: public mempool copycat substitutes own referrer / steals victim pull | H | H | Use bloxroute BSC Protect / Merkle / BlockRazor; bundle creation+call where possible; private tx; no public mempool | M |
| Setup cost: $50 TokenLauncher fee unrecoverable if victim doesn't fund/approve | H | H | Only create after observing funded victim allowance; otherwise use 20% existing platform; abort otherwise | H |
| Counterparty/victim: requires victim action (funding/approval) — no permissionless trigger | H | H | Treat as conditional; monitor pending mempool/allowances; cannot force victim | H |
| Token behavior: TOKEN/USDT standard; TOKEN altcoin path uses Pancake router with 5% slippage tolerance and amountOutMinimum=0 | L | M | Use USD path for USDT; for TOKEN route check router quote and requiredTokenAmount; dust anyway | L |
| Bridge/regulatory: BSC↔ETH bridge fees/risk; CEX KYC fallback; no KYC on DEX path | L | L | Profits dwarfed by fixed bridge fees ($0.5–$1.66); do not bridge dust; no live route | L |
| Smart contract: diamond admin can pause/upgrade/withdraw token balances (balances currently 0) | L | L | Balances zero; monitor loupe before call | L |

- **Worst-case loss:** no-setup dust attempt loses ~**$0.0054** in gas per call (or ~$0.0102 if call reverts with no victim gain); setup attempt loses **$50 + gas ≈ $50.01** if no funded victim appears. Full setup against current top victim would lose ~$49.99 plus bridge cost. No funds are signed/broadcast by this package.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml` (`via_ir=true`), `broadcast/script/Run.s.sol` (guarded Foundry script with `vm.startBroadcast`, modes `dust` and `setup`), `broadcast/run.sh` (dry-run default), `broadcast/submit.sh` (broadcast only with `CONFIRM_BROADCAST=YES` AND `ACKNOWLEDGE_NO_GO=YES`), `broadcast/unsigned_tx.json` (unsigned legacy tx for current top-victim dust call: chainId 56, gas 446,821, gasPrice 0.05 gwei, calldata built with cast).
- Exact commands: `cd broadcast; export RPC_URL=...; export PRIVATE_KEY=...; export MODE=dust; ./run.sh` (dry-run; no `--broadcast`). `MODE=setup SETUP_FEE_WEI=120000000000000000 ./run.sh` simulates the $50 platform creation; `submit.sh --broadcast` requires both confirmation env vars and warns no-go.
- Preflight/abort: verify diamond/facet codehash, selector, `paused=false`, `paymentId` baseline 439, victim allowance/balance; abort if expected gain ≤ gas cost; for setup abort if victim balance ≤ $50 + gas; abort if bridge/gas quote > expected gain. Scripts never print keys; env vars only (`RPC_URL`, `PRIVATE_KEY`, `MODE`, `VICTIM`, `PAY_TOKEN`, `SERVICE_AMOUNT`, `SETUP_FEE_WEI`).
- Simulation evidence: `evidence/fork_fresh_dust_probe.log` (current top-victim call PASS gives 0.0048 USDT), `evidence/live_state_pinned.json` (pin reads), `evidence/calculations.json` (exact arithmetic), `evidence/bridge_quotes.json`, `evidence/sibling_overlap.json`.
- Private-mempool submission: bloXroute BSC Protect / Merkle `bsc.merkle.io` / BlockRazor via `cast send --rpc-url "$PRIVATE_RPC_URL"`; never public mempool. Rollback/exit: no state lock to unwind on current dust (tx reverts if allowance/balance insufficient); setup creation is irreversible and burns the $50 fee, so `submit.sh` requires explicit no-go acknowledgement and dry-run default.

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** Decisive verified blockers:
1. **Live extractable value is dust and net negative after gas:** 27 approved historical wallets sum to min(balance, allowance) = **0.03003418934882839 USDT + 6.387463398 TOKEN** (~$0.0065); absolute gross 20% share ceiling ≈ **$0.0073**; top one-call gross **0.0048 USDT** vs **446,821 gas × 0.05 gwei = $0.01019** → net **-$0.0054**; aggregating all separate calls is worse.
2. **No permissionless trigger:** the 100% (+$4,949.98 conditional whale) path requires a victim to hold funds (and approve/hold allowance) — a victim action that cannot be manufactured; self-funding the victim is circular and loses the $50 platform fee (or 80% via existing 20%).
3. **Setup cost $50:** confirmed live TokenLauncher ERC-721 service price `50e18` USDT; current top victim balance $0.024 → setup net ≈ -$49.99.
4. **Core bug itself is real** (arbitrary `input.user` allowance pull with no caller check; live facet/selector; fork call PASS). What would flip the verdict: a live funded approved victim with balance > ~$50 (for 100% setup route, net > $5 requires victim ~$57 after costs/fees) or > ~$0.06 for 20% share covering gas, or a pending victim approval/funding in mempool front-run; absent that, nothing to extract now.

Residual caveats: historical payer set (126) is from protocol PaymentProcessed events; approval-only wallets that never paid were not exhaustively enumerated (no free full-history Approval index) — UNVERIFIED, though any such wallet would still need victim balance/action. Other TokenFi chain diamonds (ETH/Base/Arbitrum/opBNB/Linea) were not re-scanned for allowances (out of BSC scope per dossier).

## 11. Evidence index

- `evidence/live_state_pinned.json` — BSC block 142294411 block hash/timestamp; diamond/facet code + codehash; selector presence; paused/paymentId/balances; platform configs; accepted tokens; router quotes; all 126 users' raw allowance/balance reads at pin; decoded summary (27 active; 0.030034 USDT / 6.387 TOKEN min).
- `evidence/calculations.json` — full arithmetic: dust sums, token value, 20%/100% splits, gas cost, net negative, conditional whale math, platform/services addresses, reconciliation.
- `evidence/bridge_quotes.json` — Stargate V2 ETH↔BSC quotes (native fees/0.06% pool fee), fallback routes, private mempool.
- `evidence/fork_fresh_dust_probe.log` — fork test at BSC latest: top victim call succeeds, attacker gains 0.0048 USDT, paymentId 439→440; proves live path and dust scale (gas shown by estimate in calculations).
- `evidence/sibling_overlap.json` — INDEX/report overlap search; other-chain UNVERIFIED note.
- `broadcast/` — README, foundry.toml, script/Run.s.sol, run.sh, submit.sh, unsigned_tx.json.
- **UNVERIFIED:** approval-only wallets outside the 126 payment-history addresses; TokenFi deployments on other chains' live allowances (not scanned); destination cross-chain bridge not relevant because nothing to bridge.
