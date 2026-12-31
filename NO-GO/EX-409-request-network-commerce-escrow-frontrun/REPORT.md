# EX-409 — Request Network — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:52:40Z / Base block 77079925 (hash `0x2ee833ff686fe8be0f73a419bae9e6999d802d972ac881a037b36f5649afd15d`)
**Dossier:** `extractables/conditional/EX-409-request-network-commerce-escrow-frontrun.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`ERC20CommerceEscrowWrapper` at `0x9A73b3774183d07d4a2b585B04982F2Ec672B03b` on Base is still live and still has the unbound `merchant`/`operator` bug at fresh pin **77079925** (same codehash `0x8db288fc...6c86`; immutable dependencies unchanged; fresh fork 7/7 tests PASS including 200-run fuzz). `_createPaymentInfo` omits `merchant`/`operator` from `AuthCaptureEscrow.PaymentInfo` (and thus from the Permit2 nonce hash), while `_storePaymentData` stores caller-supplied values; a front-runner can copy a victim's signed `ChargeParams` with `merchant=operator=attacker` and receive the victim's USDC in one tx, or call `authorizePayment` then `capturePayment`.

**But there is no live victim, no signed authorization, and no value at risk now:** wrapper USDC balance **0**, native balance **0**, nonce 1, predicted TokenStore `0x9199...` has no code and 0 USDC, and `eth_getLogs(wrapper, 76908532..77079925)` in four ≤50k chunks returned **0 logs** (dossier Blockscout logs/txs also empty). The gate is a victim-signed Permit2 authorization, which cannot be manufactured permissionlessly; the 100 USDC example in the dossier is a synthetic `vm.deal` payer, not live value. **Expected net now = $0.00; max realizable = $0.00; if a future victim signs and attacker wins the race, net = amount − ~$0.004 gas.** **NO-GO (`no_go`)**.

## 1. Dossier re-derivation against live state

Evidence: `evidence/live_state_raw.json`, `evidence/live_state_summary.json`, `evidence/fork_exploit_freshpin.log`, `evidence/fork_all_controls_fuzz_freshpin.log`, `evidence/exit_and_gas_quotes.json`.

- **Chain / pin:** Base mainnet chain ID **8453**. Fresh pin **77079925** (`eth_getBlockByNumber`), hash `0x2ee833ff686fe8be0f73a419bae9e6999d802d972ac881a037b36f5649afd15d`, timestamp 1798606360 (2026-12-30T04:52:40Z), baseFee 5,000,000 wei; latest during check 77084419 (and 77110678 later). Dossier pin was 76908532 (2026-12-29). Raw calls via public Base RPC `https://base-rpc.publicnode.com` (no key).
- **Deployed code unchanged (exact byte lengths and keccak runtime hashes):**
  - Wrapper `0x9A73b3774183d07d4a2b585B04982F2Ec672B03b` **13,681 B**, hash `0x8db288fc56e06a70f3e51ad256769e4447ed261be1ad8ba856d6e31b31dc6c86` — matches dossier and verified source (`ERC20CommerceEscrowWrapper.sol` evidence).
  - AuthCaptureEscrow `0xBdEA0D1bcC5966192B070Fdf62aB4EF5b4420cff` **11,053 B**, hash `0x06c981228c864c5e6e57b57a98092e5b57557839db5a71c20b9435e687ff4b20`, `tokenStoreImplementation()=0xEd411C46508C2acf1D387754Df9cc98D0ef80D08`.
  - Permit2PaymentCollector `0x992476B9Ee81d52a5BdA0622C333938D0Af0aB26` **4,049 B**, hash `0xcc32a5c21946c75e402b26c4d777c3be6e62e9e5f1332d7c7c8bd83bd7b5ed24`; `collectorType()=0`, `authCaptureEscrow()=0xBdEA...`, `permit2()=0x000000000022D473030F116dDEE9F6B43aC78BA3`.
  - ERC20FeeProxy `0x1892196E80C4c17ea5100Da765Ab48c1fE2Fb814` **2,165 B**, hash `0xfe7593c88edf3d2c4fbdabb513ce5945efdece6fbc2a2cfe733c4599e231d141`.
  - Base USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` **1,852 B**, hash `0xa6705a10...fefab`, `decimals()=6`, `symbol()="USDC"`. Canonical Permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3` **9,152 B**, hash `0xa67739ab...f8ed`.
- **Bug path in deployed code (source evidence + storage/ABI reads):**
  - `_createPaymentInfo` (`ERC20CommerceEscrowWrapper.sol` 322–358) builds `PaymentInfo{operator:address(this), payer, receiver:address(this), token, maxAmount, preApprovalExpiry, authorizationExpiry, refundExpiry, minFeeBps:0, maxFeeBps:10000, feeReceiver:address(0), salt:keccak256(paymentReference)}` — no `merchant`/`operator`.
  - `_executeAuthorization` / `_executeCharge` then call `_storePaymentData(..., params.merchant, params.operator, ...)` (lines 282–294, 600–612) trusting caller fields; `capturePayment` `onlyOperator` checks stored `payment.operator` (lines 439–444) and sends entire wrapper balance to stored `payment.merchant` via `ERC20FeeProxy.transferFromWithReferenceAndFee` (lines 461–489). `chargePayment` stores attacker merchant/operator then calls escrow `charge` with PaymentInfo, then `_transferToMerchant` sends wrapper balance to `params.merchant` with `feeBps`/`feeReceiver` attacker-chosen (lines 569–695).
  - `AuthCaptureEscrow.getHash(PaymentInfo)` = `keccak256(chainid, contract, keccak256(PAYMENT_INFO_TYPEHASH, PaymentInfo))` (evidence `AuthCaptureEscrow.sol` 383–387); `Permit2PaymentCollector._collectTokens` uses `permitTransferFrom` with `permitted.token=paymentInfo.token`, `permitted.amount=paymentInfo.maxAmount`, `nonce=uint256(_getHashPayerAgnostic(paymentInfo))`, `deadline=paymentInfo.preApprovalExpiry`, `owner=paymentInfo.payer`, `to=tokenStore`, `requestedAmount=amount` (evidence `Permit2PaymentCollector.sol` 37–55). Neither `merchant` nor `operator` is in the signed struct, and the wrapper always calls escrow with `operator=receiver=wrapper`.
  - Live immutables: `wrapper.commerceEscrow()=0xBdEA0D1bcC5966192B070Fdf62aB4EF5b4420cff`, `wrapper.erc20FeeProxy()=0x1892196E80C4c17ea5100Da765Ab48c1fE2Fb814`.
- **Live state (fresh pin):** wrapper USDC `0`, native `0`, nonce `1`; TokenStore `0x91996e1D6ca09F51039F9Fbe259AC2A418424162` code `0x`, USDC `0`; AuthCaptureEscrow native 0; wrapper logs in 4 chunks covering `76908532..77079925` = `[]`; `eth_getLogs` not needed beyond dossier's full-history Blockscout snapshot `{"items":[]}` for logs and txs. `eth_getCode` wrapper old dossier pin == fresh pin? Dossier codehash matched current fresh pin; creation tx metadata in dossier unchanged (creation block 39363932; source sha256 matches repo). No pause/upgrade path: wrapper is immutable, no owner/admin/upgrade functions.
- **Fresh fork proof (Base block 77079925, `BASE_RPC=https://base-rpc.publicnode.com`):**
  - `test_exploit_chargeFrontrunSingleTx` PASS (gas 475,708): 100 USDC synthetic payer → attacker +100e6 raw, payer −100e6, wrapper 0, legit merchant 0.
  - `test_exploit_frontrunAuthorizationAndSweepToAttacker` PASS (gas 630,439): attacker `authorizePayment` stores merchant/operator attacker; `capturePayment` sends 100 USDC to attacker.
  - `test_exploit_tinyAmount6Wei` PASS (gas 478,029): 6 raw units works (dust boundary).
  - Controls PASS: wrong signature reverts, no valid signature reverts, legitimate merchant path works (97.5 USDC merchant + 2.5 USDC fee on 100 USDC).
  - Fuzz `testFuzz_exploitAnyAmountAndFee` PASS **200 runs** across amount % and feeBps 0–10000 (`evidence/fork_all_controls_fuzz_freshpin.log`; dossier original 1,000-run log also read). 7/7 PASS.

### Difference table (dossier vs live)

| Item | Dossier | Live at block 77079925 | Difference |
|---|---|---|---|
| Pin | Base 76908532 (2026-12-29) | 77079925 hash `0x2ee833ff...afd15d` (2026-12-30T04:52:40Z) | +171,393 blocks; same code/state |
| Wrapper code | 13,681 B `0x8db288fc...6c86` | 13,681 B identical hash | none |
| Dependencies/immutables | escrow/collector/feeProxy hashes + `commerceEscrow`/`erc20FeeProxy` | identical; `collectorType=0`, `permit2` matches; TokenStore still no code | none |
| Activity | 0 wrapper USDC/native; Blockscout logs/txs [] | 0 USDC/native, nonce 1; 0 logs in 4 chunks from 76908532..77079925; TokenStore code 0x/0 USDC | none; still no users |
| Exploit PoC | 7/7 PASS at 76908532 incl. 1000 fuzz | 7/7 PASS at 77079925 incl. 200 fuzz; same gas (~409k inner) | none; still live |
| Gas/USD | ~2.05e12 wei (~$0.006 at ETH $3,000) + small L1 | pinned base 5,000,000 + priority 1,000,000: inner 409,446 gas → 2,456,676,000,000 wei L2 + 606,776,797 wei L1 = 2,457,282,776,797 wei = **$0.00379** at live ETH **$1,541.82**; test total 482,938 gas = $0.00447 | ETH assumption changed; gas still ~$0.004 |
| Headline value | "gross extraction: full victim-authorized amount (e.g. 100 USDC)" | **$0 live**: 100 USDC was a synthetic `vm.deal` payer; no victim signature/payload; wrapper 0 balance | dossier overstates current value; conditional only |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Live public quote (2026-12-30, ETH/USD $1,541.82 from Base Chainlink `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70`, answer 154,181,736,428 @8dp): 0.01 ETH fee `2,879,131,720,139 wei` = $0.00444, output 0.0099971209 ETH, fill ~2 s; 0.001 ETH fee `1,981,841,125,058 wei` = $0.00306; **minDeposit `318,319,274,232,054 wei` = 0.000318319 ETH = $0.49**; `isAmountTooLow=false`. Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH` (L1 gas ~$0.07–0.13 at ~0.87 gwei, ~2–5 min), or CEX ETH withdrawal to Base. Base native ETH is the gas token.
- **Base → Ethereum (profit USDC):** Across Base SpokePool `0x09aea4...` → Ethereum `0x5c7BCd...`; live quote 100 USDC: fee `173,291` raw = **$0.173291** (0.173%), output 99.826709 USDC, fill ~7 s, minDeposit 531,136 raw = 0.531136 USDC. Fallback: swap USDC→ETH on Uniswap V3 Base pool `0xd0b53d9277642d899df5c87a3966a349a798f224` (fee 500; live balances 1,068,922.34 USDC / 2,473.485 WETH; pool slot0 price $1,541.689/ETH, matching Chainlink; deep enough for $100 with negligible impact) then Across ETH Base→Ethereum, or canonical L2StandardBridge `0x4200000000000000000000000000000000000010` `withdraw` (7-day challenge).
- **Gas-token acquisition:** ETH is already Base gas token; Across ETH route above funds it. Starting capital from Ethereum: min deposit $0.49 (remains as Base ETH) + L1 deposit gas modeled 100k × 0.87255755 gwei = 0.00008726 ETH ($0.1345) ⇒ **≈$0.63**; if already on Base only gas spend ~$0.0038.
- **Net repatriated value:** **$0 now** (no live victim/position). If a future victim payment of `A` USDC were captured, net ≈ A − ~$0.004 gas (Base) − 0.173% Across USDC fee − Ethereum swap/withdrawal (or hold USDC on Base/Ethereum); one-shot per `paymentReference`. Failure modes: Across relayer delay, pool/L1 congestion; fallback L2StandardBridge 7-day or swap to ETH on Base then bridge.

## 3. Private mempool / front-running

- Base is an OP Stack single-sequencer chain with **no public P2P mempool**; **Flashbots Protect and MEV Blocker do not support Base**. Submit via the official Base sequencer RPC `https://mainnet.base.org` or a trusted RPC (optional `https://base.merkle.io` base endpoint) with a competitive priority fee; never share a signed victim payload on public channels. There is no verified builder/private bundle relay for Base; the sequencer orders transactions itself.
- Copycat/front-run analysis: the attack needs the victim's signed Permit2 `collectorData` + `paymentReference`/PaymentInfo fields. Anyone who sees that payload can call `chargePayment` with `merchant=operator=attacker` and win if included first; winner gets `amount`, loser's tx reverts on `PaymentAlreadyExists`/`PaymentAlreadyCollected` (or Permit2 nonce used). Because Base has no public mempool, the leak vector is the payer's relayer/API or a public broadcaster outside Base; a malicious relayer/API can always submit first. Worst-case loss for attacker if front-run or victim tx lands first: Base gas ~$0.0038 (plus any bridge gas ~$0.13); no principal at risk. Best defense/copycat risk: keep payload private, submit directly to sequencer immediately; atomicity protects against partial loss.

## 4. Flashloan feasibility

Required asset/principal is **$0.00**; the USDC is pulled from the victim into the escrow/wrapper and transferred to attacker in the same tx. Only attacker gas (~$0.0038) is needed.

1. **Atomic flashloan of required asset:** Not needed — attacker needs no USDC and posts no collateral. Exact required principal `0.00 USDC`; gas `409,446 × 6,000,000 wei + 606,776,797 wei L1 = 2,457,282,776,797 wei = $0.00379`. Any flashloan would add a fee (e.g., Aave V3 0.05% of borrowed amount) with zero benefit; a flashloan cannot be used to manufacture the missing victim Permit2 signature. No flashloan provider interaction required.
2. **Acquisition-only flashloan:** Not applicable — attacker acquires no token/position and needs no upfront USDC; profit is received directly from victim via Permit2/escrow in the same tx. Borrowing USDC only to hold it adds fee/repayment risk with no acquisition.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP, receipt, or PT token is involved in the path; the assets are Base USDC and canonical Permit2 authorization.
4. **Flashloan + collateralized loop:** Not applicable — no collateral, debt, or yield loop; any loop would add interest/fee cost against a one-shot victim payment.
5. **Cross-chain / non-atomic variant:** Not applicable — exploit is a single Base transaction once a victim signature exists; the only non-atomic dependency is off-chain signature acquisition/ordering, which a flashloan cannot span. Bridging only funds ~$0.63 attacker gas from Ethereum treasury.
6. **Final determination:** **unnecessary** — exact attacker principal **$0.00**, all-in gas **$0.00379** at pinned block; `flashloan_feasible=false`, `flashloan_provider="none needed (attacker principal $0; gas $0.0038-$0.0043; victim USDC pulled via Permit2 in same tx)"`, `flashloan_fee_usd=0`.
   - Fork proof: fresh fork at 77079925 passed all 7 exploit/control/fuzz tests with no flashloan and no attacker USDC balance before the front-run (only synthetic victim payer `vm.deal` in test). Negative controls (wrong/no signature) revert.

## 5. Minimum capital and loopability

- **All-in minimum:** principal **$0.00**; Base gas **$0.00379** (pinned) to **$0.00447** (test total) at ETH $1,541.82; no flashloan fee; no token acquisition; no lock. From Ethereum treasury, Across min deposit **0.000318319 ETH = $0.4908** (remains on Base as gas balance) + L1 gas ~$0.1345 ⇒ **$0.63** starting capital; from an existing Base wallet **$0.0038**. Fits $500 by a wide margin.
- **Loopability:** Not a stream; each victim signed `paymentReference` is one-shot (PaymentAlreadyExists / Permit2 nonce consumed after one charge; wrapper records `commercePaymentHash`). There is no live victim now; number of loops = 0; cumulative profit now $0. If multiple distinct future victim payments existed, each would be an independent one-shot race; no accrual/decay/maturity. Stop condition: no pending signed payload. Binding constraint: **victim signature + ordering**, not capital. `loopable=false, loops=0`.

## 6. Maximum profit and siblings

- **Optimized size / max extractable at current state:** **$0.00** (wrapper balance 0, no victim, no TokenStore, no pending authorization). Conditional future: for victim authorized amount `A`, gross = A, net ≈ A − $0.004 gas; capped only by the victim's USDC balance/maxAmount and signed authorization; one-shot. Dossier's 100 USDC example is synthetic test value; not live. Max live max_profit_usd = **0**.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Request Network ERC20CommerceEscrowWrapper | Base 8453 | `0x9A73b3774183d07d4a2b585B04982F2Ec672B03b` | 0 USDC/0 native; 0 events; no live users | $0 now (conditional on victim signature) | Live bug, latent, NO-GO current | `evidence/live_state_raw.json` |
| Same wrapper (testnet) | Sepolia | `0xc9b2eCBc2bfb38908f0Ee59729875959A09E6Ea5` | testnet only | $0 | not mainnet value | `req_repo_deployments.json` (dossier evidence) |
| Other Request Network proxies (ERC20FeeProxy, escrow-to-pay, etc.) | multi-chain | various | n/a | $0 | distinct older contracts; no unbound merchant/operator wrapper bug shown | `req_deployments.json`, `req_code_verification.json` |
| Other Coinbase collectors (`ERC3009`, `PreApproval`, `SpendPermission`) | Base | not wrapper-specific | no wrapper instance | $0 | same unbound-parameter pattern if a payer uses them with wrapper; no live user/payload | dossier + collector sources |
| Request Network older payment/escrow proxies | 19 chains | none matching wrapper | n/a | $0 | no other `ERC20CommerceEscrowWrapper` deployment (only Base + Sepolia); Tombchain dead/TVL 0 | `req_deployments.json` |

- **Arithmetic shown:** live state value 0; gas $0.00379; conditional 100 USDC → $99.996 net before exit; exit Across 0.173% → ~$99.823 net. No live 100 USDC authorization exists. Caps: victim signature availability, Base USDC liquidity (deep: 1.07M USDC / 2,473 WETH Uniswap V3), bridge fee.
- **Overlap check:** `pocs/INDEX.csv` (416 rows), existing `EX-*` reports, `extractables/` searched for Request Network / ERC20CommerceEscrowWrapper. Only EX-409 matches; no duplicate or sibling wrapper GO. Non-duplicates: EX-279 Base PrimusTip, EX-310 Solana Jade, EX-324 Base/Robinhood PumpBox (unrelated). Repo deployment JSON confirms only Base + Sepolia instances; no other chain wrapper. Also checked known Wave-3 overlap pairs EX-400/EX-401 vs EX-51 (fan.fun/HyperEVM) and EX-371 vs EX-150 (Poolz/BSC): neither intersects Request Network/Base; no conflict. No duplicate GO conflict.

## 7. Timing, locks and maturity

- **Gate:** victim must possess USDC, approve canonical Permit2, sign a `PermitTransferFrom` for `Permit2PaymentCollector` over the wrapper's PaymentInfo hash, and submit `authorizePayment`/`chargePayment` (directly or via relayer/API). Attacker then needs to observe the signed payload and win ordering. **No permissionless way to manufacture the victim's signature/Permit2 approval**; no on-chain pending signature exists at fresh pin; no wrapper events.
- **Next gate / when:** none scheduled; probabilistic future user action. No epoch/oracle/keeper/liquidation trigger; no lock >24 h and no maturity date (`maturity_days=0`, `maturity_date=""`). If a payload appears, execute in the same block/next tx directly to sequencer; if victim tx lands first, opportunity gone.
- **Dated calendar:** not applicable while no victim; T0 = moment a signed payload becomes visible → submit `chargePayment` with substituted merchant/operator immediately (same block if possible) → if first, victim USDC in attacker wallet at T0+~2s Base block; exit via Across USDC $0.173/100 USDC or swap on Base; if victim/other wins, revert and lose gas ~$0.004.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: wrapper/dependency upgrade/pause/fix | L | M | No proxy/admin/upgrade in wrapper; preflight code hashes/immutables at fresh pin; redeploy could replace but old address remains vulnerable forever | Source/repo could deprecate integration; immutable wrapper cannot be patched |
| Smart contract: Permit2/escrow behavior or signature encoding edge (ERC6492) | L | M | Fresh fork 7/7 tests + controls + fuzz 200 runs using real Base contracts; preflight validates code hashes | Unusual payer contract/ERC1271/ERC6492 signatures not live-tested; payer EOA path proven |
| Market/liquidity: **no live victim/payload** | H | H | Live wrapper 0 balance/0 logs/no pending signature; count $0; NO-GO | Off-chain pending signed payloads unknowable; could appear later |
| Market: USDC depeg/exit slippage | L | L | USDC canonical Base; Across 0.173% quote; Uniswap V3 deep pool; one-shot small size | Depeg/bridge delay; not material to NO-GO |
| Execution: Base gas/L1 data fee spike or RPC failure | L | L | Gas ~$0.004 at pinned 6 gwei-equivalent; generous 500k gas; official/trusted RPC; abort on chain id mismatch | Gas spike still <$0.05 unless extreme |
| MEV/front-run/copycat: another attacker/victim tx lands first; payload leak | H | M | No public Base mempool; submit directly to sequencer with priority fee; keep payload private; one atomic tx | Malicious relayer/API sees payload first and can steal; race unavoidable |
| Bridge: Across ETH funding/USDC repatriation delay/failure | L | L | Live Across quotes, fill 2–7 s, min deposit $0.49; fallback canonical L1/L2 bridge (7-day) or Base DEX swap | Bridge contract/relayer risk small; funds tiny |
| Regulatory/legal: front-running/stealing user payment; unauthorized access to signed authorization | M | H | Do not broadcast; NO-GO; only act with genuine authorization/legal advice | High legal/reputational risk if misused |
| Counterparty: Coinbase AuthCaptureEscrow/Permit2 admin controls | L | L | Immutable/standard contracts; code hashes pinned; no admin path in wrapper | Coinbase could pause escrow globally (not observed/likely) |
| Token behavior: USDC blacklist/fee-on-transfer/revert | L | L | USDC standard 6-dp; fork-tested with real USDC; feeBps validated ≤10000; attack uses feeBps 0 | Blacklisted attacker could block transfer; not current |
| Off-chain/order: victim uses different collector/signature format | M | M | Wrapper supports Permit2 path proven; other collectors same flaw but untested live | No victim; conditional only |

- **Worst-case loss:** attacker principal **$0**; if front-run loses, loss = Base gas ~**$0.0038** (plus Ethereum L1 deposit gas ~$0.13 and bridge fee ~$0.004 if funding from ETH treasury, total < $0.63 because min deposit remains as Base gas). No locked funds, no flashloan debt, no collateral; if a payload is a scam/replay, tx reverts and loses only gas.

## 9. Execution package

Files and purpose are in `broadcast/README.md`. Quick reference:

- `broadcast/src/Frontrun.s.sol` — guarded Foundry script reading ChargeParams from env; aborts with `NO_LIVE_PAYLOAD` if `COLLECTOR_DATA` empty; `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX409` simulates locally; broadcast reads `PRIVATE_KEY` from env and calls `vm.startBroadcast(pk)`.
- `broadcast/test/CommerceEscrowFrontrun_fresh.t.sol` — fresh-pin fork tests (pin 77079925; vendored `lib/forge-std` unlisted).
- `broadcast/run.sh` — preflight (chain id, code hashes, immutables, balances, tokenstore, logs) + dry-run default (runs fork tests); `--broadcast` double-gated.
- `broadcast/submit.sh` — explicit broadcast wrapper; `build_unsigned_tx.py` / `unsigned_tx.json` — unsigned template.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-409-request-network-commerce-escrow-frontrun/broadcast
  RPC_URL="<Base RPC>" ./run.sh --dry-run
  # broadcast only if a real independent victim signs (NO-GO): set PRIVATE_KEY, CONFIRM_BROADCAST,
  # ACKNOWLEDGE_NO_GO and PAYMENT_REFERENCE/PAYER/AMOUNT/.../COLLECTOR_DATA
  ```
- Preflight/abort conditions: chain 8453; wrapper/escrow/collector/feeProxy hashes; immutables; wrapper balances 0; TokenStore code 0x; 0 logs since dossier pin; dry-run 7/7 PASS; broadcast requires all env + consent.
- Simulation/fork evidence: `evidence/fork_exploit_freshpin.log`, `evidence/fork_all_controls_fuzz_freshpin.log`, `evidence/run_dryrun.log`.
- Private-mempool route: Base single sequencer; submit direct to `https://mainnet.base.org` (or own node/trusted endpoint) with priority fee; no Flashbots/MEV Blocker.
- Rollback/exit plan: single atomic tx; revert = gas only; success consumes victim signature and pays attacker USDC irreversibly (no admin to undo); sweep USDC via Across/USDC→ETH route. No action recommended (NO-GO).

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence MEDIUM).** Decisive verified blockers: (1) fresh live state has **no victim and no value**: wrapper USDC/native 0, TokenStore no code/0 USDC, 0 logs from deployment through fresh pin 77079925, dossier Blockscout logs/txs empty; expected/realizable value now **$0.00**; (2) the required gate is a **victim-signed Permit2 authorization** (payer signature over PaymentInfo hash); no on-chain or pending signed payload exists, and it **cannot be manufactured permissionlessly** (controls prove wrong/no signature reverts); (3) dossier headline 100 USDC is only a synthetic `vm.deal` test payer, not live value; (4) live exploit is proven at fresh pin (7/7 tests PASS, 200-run fuzz) but is a one-shot front-run race with zero principal and gas-only cost ~$0.0038; if a real victim authorization appears and leaks, attacker could net `amount − ~$0.004` (and exit costs ~0.17% via Across), but that is a future off-chain event, not current extractable value. **What would flip the verdict:** a real live victim signs and exposes a wrapper Permit2 authorization for a non-dust amount (e.g., >$5 net) before the legitimate tx lands, or the wrapper accrues USDC/has stranded payment state — then it becomes a `triggerable_conditional` front-run (one-shot, needs ordering) with minimal capital and no flashloan. Currently none exists. Residual caveats: off-chain relayer payloads unknowable; Base mempool privacy means front-run requires payload visibility; other collectors untested live (same pattern); no victim means no dated maturity.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw Base JSON-RPC at fresh pin 77079925: chain id, block headers, code for wrapper/escrow/collector/feeProxy/USDC/Permit2/predicted TokenStore/gas oracle, balances, wrapper immutables, USDC decimals/symbol/balances, TokenStore implementation getter, gas oracle l1BaseFee/blobBaseFee/isEcotone, 4 chunks of `eth_getLogs` from 76908532..77079925 all empty; dossier creation receipt note (archive 403).
- `evidence/live_state_summary.json` — parsed code hashes/live state/fresh fork summary.
- `evidence/exit_and_gas_quotes.json` — Chainlink ETH/USD latestRoundData/decimals, Uniswap V3 factory getPool + pool USDC/WETH balances, GasPriceOracle `getL1Fee(700-byte)`=606,776,797 wei, l1BaseFee/blobBaseFee, Across live quotes for ETH 0.01/0.001 Ethereum→Base and 100 USDC Base→Ethereum.
- `evidence/economics.json` — exact gas/fee arithmetic, min capital $0.63 from Ethereum / $0.00379 on Base, conditional hypothetical, flashloan hypotheses, expected/max profit $0, worst-case loss.
- `evidence/dossier_reconciliation.json` — dossier vs live differences, wrong claims, unverified notes.
- `evidence/overlap_check.json`, `evidence/siblings.json` — duplicate/sibling/overlap search across 416 dossiers and existing reports; only Base + Sepolia deployments; no other wrapper.
- `evidence/fork_exploit_freshpin.log` — fresh-pin exploit tests output (3 exploit tests PASS at 77079925).
- `evidence/fork_all_controls_fuzz_freshpin.log` — 7/7 tests (controls + 200-run fuzz) at 77079925.
- `evidence/run_dryrun.log` — `run.sh --dry-run` preflight + fork test output.
- `broadcast/` — guarded package (`README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `src/Frontrun.s.sol`, `test/CommerceEscrowFrontrun_fresh.t.sol`, `unsigned_tx.json`, `build_unsigned_tx.py`).
- **UNVERIFIED:** any off-chain pending signed authorization / relayer feed (not visible on-chain; no wrapper events); historical creation tx receipt re-fetch on free archive RPC returned HTTP 403 (dossier creation tx metadata + live codehash match); whether a future victim will use the wrapper. None changes current NO-GO.
