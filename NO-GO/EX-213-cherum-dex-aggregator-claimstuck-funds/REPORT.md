# EX-213 — Cherum DEX Aggregator — Polygon PoS

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:15:10Z (Polygon pin 99625185; latest recheck 99626405 at 2026-12-24T20:45:40Z)
**Dossier:** `extractables/conditional/EX-213-cherum-dex-aggregator-claimstuck-funds.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`CherumFanOutRouter` (`0x925A2EdA850f786fc40BEF6AFb42c2B36631d391`, Polygon) still pays `claimStuckFunds` from its aggregate balance instead of a per-leg returned balance. At fresh pin 99625185 it holds **30,000 raw USDC = $0.03** (native Polygon USDC) and `refundReserved[USDC]=106,660,048` raw. Any EOA can self-sign a Permit2 order, open a 30,000-raw BRIDGED leg through allowlisted RelayApprovalProxyV3 (the attacker's own 30,000 is returned in the same tx via public RelayRouter), wait the mandatory >1 hour past deadline, then call `claimStuckFunds` to sweep the 30,000 stray. Fresh fork at 99625185 PASSES (open callGas 303,455; claim callGas 69,055; attacker +30,000 raw).

Economics: gross $0.029994; exploit gas 430,000 × 280 gwei = 0.1204 POL = **$0.00677**; local net **$0.02322** (max local after optional QuickSwap exit to WPOL **$0.02092**). All-in to Ethereum treasury is **$0.00**: Across Polygon→Ethereum quote at 29,994 raw returns `AMOUNT_TOO_LOW` (also too low at 0.5 USDC); 1 USDC quote fee 29,835 raw (2.98%), minimum >$0.50; ETH→Polygon Across route `ROUTE_NOT_ENABLED` and fallback funding costs exceed the gross. **NO-GO — `no_go`:** profit is ~217× below the $5 threshold; 1-hour self-imposed deadline wait is permissionless but not atomic; one-shot; dossier also missed 20,000 raw USDC on CherumRouter and 10,000 raw USDC on CherumClaim (both unprivileged-inaccessible).

## 1. Dossier re-derivation against live state

### 1.1 Code/addresses/pins

| Item | Dossier (pin 99590660) | Live at fresh pin 99625185 (latest recheck 99626405) | Status |
|---|---|---|---|
| Chain | Polygon PoS 137 | Polygon PoS 137 | ok |
| FanOutRouter | `0x925A2EdA...` 12,854 B codehash `0x8710a9ec90bb352dd0bb259b3ea56de9762ccfe943d9bf5dcbc6262c2650120c` | same 12,854 B, codehash `0x8710...120c`; Sourcify exact_match source vendored in `evidence/deployed_CherumFanOutRouter.sol` | unchanged/live |
| Owner / pause | Safe `0x3271Bd56...`, paused=false | owner `0x3271Bd563cD39cAa67EC8944f2Dc7e67a81543B0`, `paused=false`, `maxBatchLegs=12`, `relayerEnabled=false`, `maxNotionalUsdPerIntent=0`, `globalDailyUsdCap=0` | unchanged |
| USDC balance | 30,000 raw | **30,000 raw** native USDC `0x3c49...`; USDC.e/USDT/WETH/DAI/WPOL 0; native 0 | unchanged |
| `refundReserved[USDC]` | 106,660,048 | **106,660,048** | unchanged |
| Provider allowlist | RelayApprovalProxyV3 `0xCcC8...`, selector `0xf9e4bab4` enabled | `allowedTarget=true`, `allowedSelector=true`, `bridgeKilled=false`, `approveTargetFor=0`, provider code 7,746 B codehash `0xa3b36a6a...` | live |
| Pins | 99590660 hash `0xad59a54a...` (05:51:58Z) | 99625185 hash `0x6a7064da...9b2faf` (20:15:10Z); latest 99626405 hash `0x13d0de6b...` (20:45:40Z) | fresh |
| Other contracts | dossier text: "all other current/legacy contracts zero" | Polygon **CherumRouter `0xa0eca6...` = 20,000 raw USDC**; **CherumClaim `0xfdb201...` = 10,000 raw USDC**; both also present in dossier's own `all_deployment_balances.json` snapshot at 99590402 | **dossier text wrong; neither is extractable (see below)** |

### 1.2 Bug path in exact deployed source

Vendored `CherumFanOutRouter.sol` (Cherum contracts commit `d38b93d`, solc 0.8.35, viaIR) and excerpt in `evidence/source_excerpts.txt`:

```solidity
function claimStuckFunds(bytes32 intentId, uint256 legIdx) external nonReentrant {
    LegState memory st = legState[legKey(intentId,legIdx)];
    if (st.status != LegStatus.BRIDGED) revert LegNotBridged(...);
    if (block.timestamp <= uint256(st.deadline)) revert RefundNotReady(...);
    if (msg.sender != st.refundRecipient && msg.sender != owner()) revert NotRefundRecipientOrOwner(...);
    _settleRefund(legKey(intentId,legIdx), st, false, legIdx, intentId);
}
function _settleRefund(...) private {
    uint256 bal = IERC20(st.tokenIn).balanceOf(address(this));
    if (bal < uint256(st.amountIn)) revert RouterLacksRefundBalance(...);
    uint256 reserved = refundReserved[st.tokenIn];
    if (reserved < uint256(st.amountIn)) revert RouterLacksRefundBalance(...);
    legState[key].status = LegStatus.REFUNDED;
    refundReserved[st.tokenIn] = reserved - uint256(st.amountIn);
    IERC20(st.tokenIn).safeTransfer(st.refundRecipient, uint256(st.amountIn));
}
```

`_settleRefund` never verifies that this leg's bridge call was actually returned/refunded — only that the router's aggregate USDC balance and aggregate `refundReserved` exceed the leg amount. `bridgeAndCallBatch` lets `account == msg.sender` self-submit (`relayerEnabled=false` blocks third-party relayer submission), pulls `totalAmountIn` via Permit2 witness (deadline enforced `>= now+1h` and `<= now+24h`), approves the bridge provider, records leg state `BRIDGED`, increments `refundReserved[tokenIn] += legAmount`, then calls provider and enforces `preBridgeBal - postBridgeBal == legAmount`. The attacker uses allowlisted RelayApprovalProxyV3 selector `0xf9e4bab4`, whose public RelayRouterV3 multicall sends the attacker's own 30,000 USDC back to attacker, leaving the router's pre-existing 30,000 stray untouched; after deadline `claimStuckFunds` pays the attacker the 30,000 stray from the router balance.

### 1.3 Live state / fork proof

- Raw calls in `evidence/raw_rpc_reads.json`: FanOutRouter USDC `30000`, refundReserved `106660048`, owner/allowlist/pause as table. Router USDC `20000`, Claim USDC `10000`, Claim `held(USDC)=0`. Safe owner unchanged. Other current Cherum deployments on Ethereum (block 26702527), Base (74763346), Arbitrum (536384482), Optimism (161272140), BNB (141278322), HyperEVM (54783881) all have 0 tested canonical token balances; Safe treasury holds ~$215 stables across chains under 2-of-3 + AllowanceModule — not attacker-reachable.
- Fork proof at 99625185 (`evidence/dryrun.log` / `evidence/fork_tests.log`): attacker = deterministic test key (`0xd696...`), deal 30,000 USDC, approve Permit2, sign witness order (deadline=now+3601), `bridgeAndCallBatch`: own 30,000 returned, router stray remains 30,000, leg BRIDGED, `refundReserved` +30,000; early `claimStuckFunds` reverts; warp deadline+1; claim succeeds → attacker 60,000, router 0, reserve restored 106,660,048. Measured call gas: open 303,455; claim 69,055 (total external 372,510).

### 1.4 Difference table

| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| FanOutRouter code/owner/state | codehash `0x8710...`, owner Safe, paused=false, USDC 30,000, reserve 106,660,048 | identical at fresh pin + latest recheck | none |
| Fork proof | PASS at 99590660; open 303,695 / claim 71,740 gas | PASS at 99625185; open 303,455 / claim 69,055 call gas; same state | gas minor compiler/measurement variance; path identical |
| Other contract balances | text: all other current/legacy contracts zero | Router `0xa0eca6...` = 20,000 raw USDC; Claim `0xfdb201...` = 10,000 raw USDC (also shown in dossier's own `all_deployment_balances.json`) | **dossier text inaccurate**; but Router rescue onlyOwner whenPaused + baseline preserved by batchSwap, Claim has no ERC20 sweep and `held(USDC)=0`; max extractable unchanged 30,000 raw |
| Gross | $0.0299939653 | 30,000 × $0.99979965 = **$0.029994** | unchanged |
| Gas | 430,000 × 276 gwei = $0.006721; net $0.023273 | 430,000 × 280 gwei = 0.1204 POL × $0.0562403 = **$0.006771**; net **$0.023223** | live gas price/price slight; net ~$0.0232 |
| Repatriation | not costed (said profit positive) | Across Polygon→Ethereum 29,994 raw `AMOUNT_TOO_LOW`; 0.5 USDC also too low; 1 USDC fee 29,835 raw (2.98%); ETH→Polygon `ROUTE_NOT_ENABLED`; treasury net **$0.00** | **dossier omitted bridge/funding, decisive for all-in economics** |
| Dossier classification | conditional (1h wait) | permissionless self-manufactured trigger (open own leg + wait 1h) but non-atomic and <$5 | still NO-GO `no_go`; not `maturity_gated` (>24h) |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes saved in `evidence/bridge_quotes.json`; QuickSwap quote in `evidence/exit_liquidity.json`.

- **ETH → Polygon (gas + capital):** Across API `ETH->Polygon` for 0.005 ETH returns `ROUTE_NOT_ENABLED`. Fallback: Polygon PoS RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` `depositETH` on Ethereum (Ethereum gas ~$0.02+ and bridge; ~5–10 min) then swap ETH→POL via QuickSwap `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff`/WETH withdraw; or CEX POL withdrawal (KYC + withdrawal fee/min > $0.03). Required local gas 0.1204 POL ($0.00677); the only working-capital principal 0.03 USDC is recovered in tx1, but funding from a cold ETH treasury costs more than the entire $0.03 gross.
- **Polygon → Ethereum (profit):** Across V3 SpokePool Polygon `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, asset native USDC. Live quote at 29,994 raw: `AMOUNT_TOO_LOW`; at 500,000 raw: `AMOUNT_TOO_LOW`; at 1,000,000 raw: fee `29,835` raw (2.9835%), output `970,165` raw, fill ~7 s, min ~0.50+ USDC. Fallback CEX USDC deposit on Polygon then withdraw to ETH: deposit min/withdrawal fee/KYC exceeds $0.03. Realizable treasury net **$0.00**.
- **Local exit (if ignoring treasury):** QuickSwap V2 `getAmountsOut(30000, [USDC, WPOL])` = `534,306,871,604,662,313` wei WPOL = 0.5343068716 POL × $0.0562403 = $0.030050; swap gas ~150,000 × 280 gwei = 0.042 POL = $0.002362; net local after exploit gas + exit gas = **$0.02092**. Holding USDC locally gives local net **$0.02322**.

## 3. Private mempool / front-running

- **Polygon EVM private route:** Polygon Private Mempool official endpoint (routes directly to elected block producers; obtain URL from Polygon dashboard and set `PRIVATE_RPC_URL`), or **bloXroute** `polygon_private_tx` via Cloud API `https://api.blxrbdn.com/` (Authorization header, prepaid/Cloud account). There is no permissionless Flashbots Protect default on Polygon PoS. Never submit to the public Polygon mempool.
- **Submission command:** `RPC_URL=<Polygon read RPC> PRIVATE_RPC_URL=<Polygon private endpoint> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213 PRIVATE_KEY="$PRIVATE_KEY" PERMIT2_NONCE=0 STEP=open ./submit.sh --send`; after >1h `STEP=claim ./submit.sh --send`.
- **Copycat/front-run analysis:** Permit2 signature binds `order.account=msg.sender` (and `relayerEnabled=false`), so a searcher cannot replay your order from another address. However, a copycat who sees your public open tx can open **their own** 30,000-raw leg with their own USDC and `deadline=now+3600` landing in an earlier block than yours; after 1h their deadline precedes yours and they can claim the 30,000 stray first, causing your `claimStuckFunds` to revert with `RouterLacksRefundBalance`. Because your own 30,000 USDC returns in the open tx regardless, worst-case loss is **gas only (~0.12 POL ≈ $0.0068)**, not principal. Mitigation: private submission, minimum deadline (`now+3601`), and preflight immediately before open; if stray balance drops before claim, abort.

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset:** **unnecessary** (capital is dust). Feasible lender checklist at pin (`evidence/flashloan_liquidity.json`): Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`, `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps); native USDC aToken `0xa4d94019934d8333ef880abffbf2fdd611c762bd` holds **11,028,783.278650 USDC** available; borrowing 30,000 raw USDC costs floor(30,000×5/10,000)=**15 raw (0.000015 USDC)** and requires repayment **30,015 raw**; because the leg returns the same 30,000 raw in tx1, the borrower is still 15 raw short and must supply ≥15 raw own (or open leg <30,000, reducing claim). Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds 28,238.966614 USDC (0 fee) — borrowing feasible in tx1 too, but the flashloan **cannot span the mandatory 1-hour wait** for `claimStuckFunds`; only the open-leg tx1 can be flash-funded. Any loan adds a receiver contract, gas, and fee for zero benefit over holding 0.03 USDC.
- **2) Acquisition-only flashloan:** feasible in tx1 (borrow 30,000 raw, open leg, receive 30,000 back, repay 30,015 — needs 15 raw own); not needed because acquiring 30,000 raw USDC costs $0.03 (under $500) and is recovered same tx.
- **3) LP/receipt/PT token flashloan:** not applicable — no LP, receipt, or PT token exists; the leg is non-tokenized `legState` storage, not an ERC-20/ERC-721.
- **4) Flashloan + collateralized loop:** not applicable — no lending collateral/debt loop, no price/oracle; one-shot fixed 30,000 stray; no loopable capital.
- **5) Cross-chain / non-atomic variant:** mandatory deadline/claim separation (`deadline >= now+1h`; `claim` requires `timestamp > deadline`) makes a single atomic transaction impossible for the claim; best non-atomic funding is own 0.03 USDC + ~0.12 POL gas. No cross-chain bridge needed on Polygon, but cold ETH-treasury funding is uneconomic (see §2).
- **Final determination: unnecessary (capital is dust: 0.03 USDC working capital recovered same tx + ~$0.0068 gas).** Feasible Aave/Balancer lenders exist and are quantified, but flashloans cannot improve economics and cannot cover the 1-hour wait.

## 5. Minimum capital and loopability

- **All-in minimum:** 0.03 USDC working capital (pulled and returned in tx1; +$0.03) + exploit gas 430,000 × 280 gwei = 0.1204 POL = $0.00677; optional exit swap gas ~150k = 0.042 POL = $0.00236. Local min wallet capital ≈ **$0.037** (≈$0.039 with optional exit swap); consumed cost excluding recovered principal **$0.00677** (exploit only) or **$0.00913** with exit swap. Fits $500 with ~12,800× headroom. Cold ETH-treasury funding requires bridge/CEX minimum >$0.50 (and ETH→Polygon Across route disabled), uneconomic vs $0.03.
- **Loopability: not loopable (loops = 0).** Binding constraint: fixed 30,000 raw stray USDC in FanOutRouter; after claim router balance 0 and `legState` for that intent REFUNDED. Only new returned bridge refunds/third-party stray transfers could replenish; none scheduled/observable. Profit per pass = $0.0232 local; cumulative max = $0.0232; decay = 100%; stop condition = router USDC 0. One-shot.

## 6. Maximum profit and siblings

- **Optimized size / current-state cap:** fixed at 30,000 raw USDC because `_settleRefund` requires `bal >= st.amountIn` and router balance = 30,000; opening larger leg reverts on claim (balance < amount). Gross $0.029994; local net after exploit gas $0.02322; max local exit-to-POL net $0.02092; ETH-treasury net $0.00 (bridge minimum/fee exceed gross). No size optimization beyond 30,000. Router `batchSwap` cannot reach the extra 20,000 because it tracks baseline `fromBalBefore` and only sweeps excess; Claim has no token sweep and `held(USDC)=0`.
- **Sibling table (`evidence/siblings_scan.json`, `evidence/raw_rpc_reads.json`):**

| Target | Chain | Address | TVL / live balance | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| CherumFanOutRouter (target) | Polygon | `0x925A2E...d391` | 30,000 raw USDC ($0.03) + refundReserved 106.66 USDC | $0.02322 local ($0 treasury) | **Live, fork-proven** at 99625185 |
| CherumRouter | Polygon | `0xa0eca6...12fa` | 20,000 raw USDC ($0.02) | $0 | `rescue()` onlyOwner whenPaused; batchSwap preserves baseline; no unprivileged path |
| CherumClaim | Polygon | `0xfdb201...a560` | 10,000 raw USDC ($0.01) | $0 | no ERC20 sweep; `held(USDC)=0`; claim requires valid Merkle leaf/proof |
| FanOutRouter other chains | Ethereum/Base/Arbitrum/Optimism/BNB/HyperEVM | 7 deployments | 0 tested canonical tokens | $0 | fresh scan blocks 26702527/74763346/536384482/161272140/99625018/141278322/54783881 |
| Other current/legacy Cherum contracts (104 rows) | 7 chains | addresses file | 0 tested canonical tokens | $0 | fresh scan `siblings_scan.json` |
| Safe treasury | 7 chains | `0x3271Bd56...` | ~$215 stables (Ethereum 96.07, Base 102.59, Optimism 4.67, Arbitrum 2.26, Polygon 2.65, BNB 7.43) | $0 | 2-of-3 Safe + AllowanceModule 2 EOA delegates; owner-only, not reachable |
| Dossier duplicate/overlap | all 223 | `pocs/INDEX.csv` | only EX-213 matches Cherum/address | — | no overlap with EX-01..EX-223 or prior reports |

## 7. Timing, locks and maturity

- **Gate:** `_commonChecks` requires `deadline >= block.timestamp + 1 hours` and `<= now + 24 hours`; `claimStuckFunds` requires `block.timestamp > leg.deadline`. The attacker manufactures the gate permissionlessly by choosing `deadline = now + 3601` and submitting the self-signed Permit2 order; no victim/keeper/oracle/privileged signature is required.
- **Exact maturity from pin:** T0 = 2026-12-24T20:15:10Z (block timestamp 1798143310); earliest deadline 1798143310+3601 = 1798146911 = **2026-12-24T21:15:11Z**; claim can land in the next Polygon block (~2 s) after that; `maturity_days = 0.0417` (1 hour, not >24h, so not `maturity_gated`). No way to shorten below 1h; do not set longer deadline; cannot bypass (no admin path without owner). Principal not locked (recovered tx1); only time-gate on profit claim.
- **Dated calendar (UTC):** T0 2026-12-24T20:45:40Z latest state check -> open leg tx (immediate; plus approve if needed) -> deadline T_open+3601s (~21:15Z) -> claim tx immediately after deadline -> optional QuickSwap USDC→POL (~2s) -> no feasible ETH bridge (destination value $0). If not claimed, leg remains BRIDGED; claim can be made anytime later while `bal >= 30000` and status BRIDGED (no upper time limit besides balance).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router pause/owner removes allowlist provider/selector or code upgrade | L | M | Preflight checks codehash `0x8710...`, owner Safe, paused=false, maxBatchLegs=12, allowedTarget/allowedSelector true, bridgeKilled=false; transact promptly; abort mismatch | Safe could pause/kill provider before tx; gas-only loss (~$0.0068) |
| Accounting/claim: stray swept by competitor/owner before claim; `RouterLacksRefundBalance` revert | M | M | Private submission; minimum deadline; preflight `balanceOf(FanOut)>=30000`; do not open if less; if swept, abandon claim (own 30k already returned) | Opportunity lost; gas-only loss $0.0068; cannot recover 0.03 profit; no principal at risk |
| Market/liquidity exit: USDC depeg or DEX gas/slippage | L | L | USDC $0.9998; QuickSwap 30k→0.5343 WPOL deep pool; local exit net $0.0209; hold USDC if avoiding swap | $0.03 scale; slippage <$0.0001; depeg immaterial |
| Execution: gas price spike, RPC failure, nonce/Permit2 nonce wrong, deadline too short/long | M | L | Preflight 280 gwei; require 0.15 POL buffer; `PERMIT2_NONCE` exported; deadline now+3601 within bounds; simulate fork; retry failed tx | Extra gas; revert safe (own USDC returned) |
| MEV/front-run: copycat opens competing leg earlier and claims stray first | M | M | Private mempool/private-tx RPC; minimum deadline; monitor stray; abort claim if balance 0 | Worst case profit $0, gas loss ~$0.0068; own 0.03 USDC returned atomically |
| Bridge/repatriation: Across `AMOUNT_TOO_LOW`/min fee, ETH→Polygon route disabled/expensive | H | M | Quantified live quotes; verdict NO-GO; do not bridge; hold/treat dust locally only | Treasury value $0; cannot bring $0.03 to Ethereum economically |
| Regulatory/legal: exploit/MEV legal classification, sanctions, CEX KYC fallback | M | M | Self-custody, small value, lawful jurisdiction, no CEX on local path; not legal advice | Off-ramp/CEX may refuse; dust remains on Polygon |
| Counterparty/admin: Safe 2-of-3 + AllowanceModule delegates; owner config/pause; RelayRouter public dependency | L | M | Preflight verifies owner/allowlist; no owner signatures; provider call verified fork; abort if changed | Owner can pause/withdraw/reconfigure; no key control by attacker |
| Token behavior: USDC blacklist/fee/upgrade; Permit2 domain/chainId (137) | L | L | USDC canonical 6d; Permit2 signature includes chainId 137 + verifyingContract; script checks chainId; amount exact | Blacklist of fresh EOA unlikely; standard USDC |
| Worst-case loss: gas + failed tx (own 30k USDC returns in open tx; claim after 1h) | M | L | 0.039 USDC/local gas cap; no flashloan/leverage; abort on state mismatch | Max realized loss ≈ $0.0091 gas (with exit) or $0.0068 exploit-only; no principal loss |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/script/Cherum.s.sol`, `broadcast/test/Ex213Fork.t.sol`; vendored `broadcast/lib/forge-std/` (unlisted).
- **Env vars (names only):** `RPC_URL` (Polygon read RPC), `STEP=open|claim`, `PERMIT2_NONCE`, `PRIVATE_KEY` (broadcast only; read inside script via `vm.envUint`), `PRIVATE_RPC_URL` (broadcast required: Polygon Private Mempool/private-tx RPC), `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213`.
- **Commands:**
  ```bash
  cd execution-campaign/reports/EX-213-cherum-dex-aggregator-claimstuck-funds/broadcast
  ./run.sh                       # dry-run: preflight + fork test at 99625185, no signing/broadcast
  forge test --match-path test/Ex213Fork.t.sol -vv
  # guarded broadcast (NO-GO):
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213 PRIVATE_KEY="$PRIVATE_KEY" \
    PRIVATE_RPC_URL="$PRIVATE_RPC_URL" PERMIT2_NONCE=0 STEP=open ./submit.sh --send
  # after >1h past logged deadline:
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213 PRIVATE_KEY="$PRIVATE_KEY" \
    PRIVATE_RPC_URL="$PRIVATE_RPC_URL" STEP=claim ./submit.sh --send
  ```
- **Preflight checks:** chain 137; codehash; owner Safe; paused=false; maxBatchLegs=12; relayerEnabled=false; USDC stray >=30000; refundReserved>=30000; allowedTarget/S selector true; not killed; Relay code present; sender >=30000 raw USDC and >=0.15 POL in broadcast.
- **Expected output:** dry-run preflight prints all state; fork test `PASS` with `stray USDC 30000`, `refundReserved 106660048`, `open callGas`, `claim callGas`, `attacker final USDC 60000`; `DRY-RUN complete`. Broadcast open logs `intent_id`, `deadline`; claim logs `claimed_raw=30000`, `router_stray_after=0`. See `evidence/dryrun.log`.
- **Private-mempool command:** `RPC_URL=<read RPC> PRIVATE_RPC_URL=<Polygon Private Mempool/bloXroute private endpoint> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX213 PRIVATE_KEY="$PRIVATE_KEY" PERMIT2_NONCE=0 STEP=open ./submit.sh --send`.
- **Rollback/exit plan:** if open reverts, nothing changed (own USDC remains; gas loss ~$0.0068). If open lands, wait until timestamp > logged deadline; run STEP=claim. If claim fails due stray=0/competitor, leg stays BRIDGED but no value remains; do not resend; own 30,000 USDC already back in wallet. If claim lands, 30,000 USDC extra; optionally swap to POL via QuickSwap; do not attempt uneconomic bridge.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive numbers: gross **$0.029994**; exploit gas **$0.006771**; local net **$0.023223**; max local after exit **$0.020916**; ETH-treasury net **$0.00** (Across `AMOUNT_TOO_LOW` at 0.03 and 0.5 USDC; 1 USDC fee 2.98%; ETH→Polygon Across `ROUTE_NOT_ENABLED` and fallback funding > gross). Profit is ~217× below the $5 threshold; one-shot, non-atomic 1-hour wait. Dossier's net $0.0233 matches local math but dossier missed live Router/Claim balances (both unextractable) and did not cost bridge/repatriation. The path is permissionless self-triggered but not `triggerable_conditional` because it is non-atomic and economically far below $5.
- **What would change the verdict:** FanOutRouter receives ≥~5 USDC stray/returned refunds (or ≥~0.5 USDC with a cheap same-chain/CEX route if threshold were waived? for $5 need ≥5 USDC given local net), or Across is re-enabled/cheaper with sufficient bridgeable amount (>~$0.5 min plus >$5 profit), or someone wants to spend 1h for $0.02. If owner removes Relay provider/selector, path breaks.
- **Residual caveats:** 430,000 total gas is an estimate (measured external 372,510 + 42,000 intrinsic + ~15,490 calldata); variance <$0.001. Dossier classification `conditional` is accurate as a 1h timing wait; this report treats it as `no_go` due `< $5` rule. Evidence raw at pin 99625185; latest recheck 99626405 unchanged.

## 11. Evidence index

- `evidence/raw_rpc_reads.json` — raw Polygon eth_getBlockByNumber/code/eth_call reads at 99625185 (FanOut, Router, Claim, Relay, balances, allowlist, paused, owner, held).
- `evidence/pins.json` — fresh/dossier/latest pins.
- `evidence/dryrun.log`, `evidence/fork_tests.log` — guarded dry-run + fork proof at 99625185 (open/claim gas, asserts).
- `evidence/calculations.json`, `evidence/calculations.md` — exact gas/exit/repatriation arithmetic.
- `evidence/bridge_quotes.json` — Across live quotes (Polygon USDC→Ethereum 29,994/500,000/1,000,000 raw; ETH→Polygon `ROUTE_NOT_ENABLED`).
- `evidence/exit_liquidity.json` — QuickSwap `getAmountsOut` 30,000 USDC→534,306,871,604,662,313 wei WPOL.
- `evidence/token_prices.json` — DeFiLlama prices/timestamps.
- `evidence/flashloan_liquidity.json` — Aave V3 Polygon + Balancer Vault USDC liquidity/fees.
- `evidence/siblings_scan.json` — all-current/legacy Cherum live balance scan across 7 chains + duplicate check.
- `evidence/deployed_CherumFanOutRouter.sol`, `evidence/source_excerpts.txt` — exact verified source of FanOutRouter/Router/Claim.
- `evidence/negative_controls.txt`, `evidence/unverified.json` — negative controls & UNVERIFIED items.
- **UNVERIFIED:** exact calldata component of 430k gas (estimate; net far below $5); cold ETH-treasury funding fallback exact fee not simulated (Across route disabled; any path >$0.50 min > $0.03 gross). No effect on verdict.
