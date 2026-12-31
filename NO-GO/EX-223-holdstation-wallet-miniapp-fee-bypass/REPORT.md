# EX-223 — Holdstation Wallet Miniapp — World Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:27:33Z / World Chain block **39404207**
**Dossier:** `extractables/executable_now/EX-223-holdstation-wallet-miniapp-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The zero-fee bug is real and live** at World Chain block 39404207: EIP-1967 proxy
  `0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0` → implementation
  `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2` (10,002 B, hash unchanged) accepts caller-supplied
  fee 0 on `fillQuoteEthToToken` / `fillQuoteTokenToToken` / `fillQuoteTokenToEth` despite the
  advertised 0.6% fee; real txs already show fee 0 (`0xa30e…bc5`) and 180 raw = 0.006% instead of
  18,000 raw = 0.6% (`0x8550…46a`).
- **But this is a discount on the caller's own swap, not extractable profit.** A $1,000
  round-trip at zero Holdstation fee still loses the venue fee: **−$5.99 absolute** on a deep
  pool, and **−$17.94** if the honest 0.6% per leg is paid. The dossier's "+$5.99 net" is a
  relative saving vs paying the fee on one trade you would make anyway; no USD profit is created.
- **Residual balances are real but not extractable:** router holds 77.871075336120266330 WLD
  (≈$20.17) + 24.368866 USDC.e (≈$24.36), total **≈$44.53**; legacy router holds ≈$0.001 dust.
  Six targeted fork tests (overpull, delta-only buy/sell, owner-only calls) at both pins show no
  unprivileged sweep path — owner-only `withdrawToken/withdrawEth` controlled by an EOA.
- **Expected net now: $0.00. Maximum extractable: $0.00.** Minimum all-in capital ≈**$0.01**
  dust (<< $500 budget) but every closed cycle loses venue fees. **NO-GO blocker:** own-swap fee
  discount only + zero unprivileged residual sweep path; no positive absolute cycle.
- **What flips it:** any unprivileged residual sweep or arbitrary-call/allowance drain of the
  ≈$44.53 held by the router, or a third-party flow that pays the fee leg to the attacker.

## 1. Dossier re-derivation against live state

- **Chain/pins:** World Chain chain id **480**; dossier pin **39380847** (hash
  `0xde29b0be…e3b56a`, timestamp 1798097333 = 2026-12-24T07:28:53Z); fresh pin **39404207**
  (hash `0xb6f758db…7a42d60d`, timestamp 1798144053 = **2026-12-24T20:27:33Z**). Raw calls in
  `evidence/raw_rpc_world.json` and `evidence/state_summary.json`.
- **Deployed code/slots unchanged** at both pins:
  - Proxy `0x4322…cFF0`: 806 B, codehash `0x4d967a92…6dc33`; EIP-1967 impl slot =
    `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2`; admin slot `0x48a9F0C4…5A74F`.
  - Impl `0x7f0D…c0A2`: 10,002 B, codehash `0x932b929b…32dd3`; `owner()=0`, holds no funds.
  - Legacy proxy `0x297e…8e9C`: 806 B, codehash `0x35eaa46d…b98e`; impl
    `0x903366B8…2dEb` 7,245 B; owner same, feeReceiver `0x318C…A987`.
  - Admin `0x48a9…5A74F`: 982 B, codehash `0x3bdadb2b…9351`, `owner()=0xD77982DFA1Cb0fC3e22e2d353dbe0e9B4f1d60D9`
    (EOA, same as router owner/fee receiver admin). Proxy `initialize` already consumed (dossier
    test; `impl.owner()=0` but impl holds zero balances and has no proxy effect).
- **Live views:** router `owner=0xD779…60D9`, `feeReceiver=0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23`,
  `permit2=0x000000000022D473030F116dDEE9F6B43aC78BA3`. Allowlisted `swapTargets=true` for
  Uniswap V2 router `0x541aB7c3…0bd`, Uniswap V3 router `0x091AD9e2…6cF6`, target
  `0x0EA1F3aD…55f3`, Permit2 settler `0x0000…2734`, agg router `0x0281c83C…70`, WETH
  `0x4200…0006`; false for `0x49D02f4F…69fd`, `0xa08401e6…1fc`. Partner whitelist shares:
  `0x664b…8FA4` = 1e10 (100%), `0x6E20…a8De`/`0xF04A…6677`/`0x4bb2…0f4ee`/`0x7728…c1ba` =
  6.666e9, `0x2ac6…f58939` = 8e9.
- **Bug path in deployed code:** all three entrypoints take fee from calldata and enforce no
  minimum/signed quote: `fillQuoteEthToToken` uses `partnerData` low 240 bits as ETH fee
  (`msg.value - fee` forwarded), `fillQuoteTokenToToken` uses `partnerData` low 240 bits as fee
  amount in feeToken units, `fillQuoteTokenToEth` uses `feePercentage` (`ethOut*feePercentage/1e18`).
  Zero is accepted, feeReceiver gets 0, caller keeps full output. Decompiled code confirms no
  minimum check or server signature; only target allowlist and Permit2 signature binding.
- **Live receipts re-verified** (`evidence/raw_rpc_world.json`, `state_summary.json`):
  - tx `0xa30e…bc5` block 39223827: `fillQuoteTokenToEth` sell 1.5 USDC.e, `feePercentage=0`,
    status 1, no fee transfer/FeeDistributed log (expected 9,000 raw = 0.009 USDC).
  - tx `0x4b25…4e99` block 37191483: `fillQuoteTokenToEth`, `feePercentage=0`, status 1, no
    FeeDistributed.
  - tx `0x8550…846a` block 39223953: `fillQuoteTokenToToken` sell 3 USDC.e → WLD, feeToken 0,
    partnerData=180 raw; receipt shows USDC Transfer to feereceiver = **180 raw (0.00018 USDC)** vs
    0.6% expected **18,000 raw (0.018 USDC)** = 99% underpayment.
- **Fork proofs at fresh pin 39404207** (`evidence/fork_fee_bypass_fresh.log`,
  `fork_HoldstationForkFresh.t.sol`): 2/2 PASS including `test_feeBypass_zeroFeeAcceptedAllPaths`
  (zero fee accepted on tokenToToken/tokenToEth/ethToToken paths; honest 0.6% charges; held
  balances unchanged). Dossier pin rerun 2/2 PASS.
- **Sweep / residual tests at fresh pin** (`evidence/fork_sweep_fresh.log`, `fork_HoldSweep.t.sol`,
  6/6 PASS; same at dossier pin): router balances at fresh pin are identical to dossier:
  WLD **77,871,075,336,120,266,330 raw (77.871075336120266330)**; USDC.e **24,368,866 raw
  (24.368866)**; WETH 0; ETH 0. Old proxy: 739 raw USDC.e (0.000739) + 162,017,002,035 wei ETH
  (0.000000162017 ETH); impl all 0.
  - `fillQuoteEthToToken` with buyToken=WLD sends only the balance delta; router WLD unchanged
    before/after (77,871,...,6630).
  - `fillQuoteTokenToToken` buying USDC.e sends exact expected output delta (1,463,840 raw); router
    USDC.e unchanged at 24,368,866. Selling WLD/USDC.e with malicious calldata pulling
    `routerBalance + sellAmount` **reverts** (allowance is exact; call ok = no); non-owner
    `withdrawToken` reverts. Thus no unprivileged sweep of the ≈$44.53 residual.
- **Difference table (dossier vs live):**

| Claim | Dossier | Live at 39404207 | Reconciliation |
|---|---|---|---|
| Proxy/impl codehash/size | 806 / 10,002; hashes `0x4d96…`/`0x932b…` | same | unchanged |
| Owner/feeReceiver/permit2 | `0xD779…`/`0x23e8…`/canonical Permit2 | same | unchanged |
| Held WLD / USDC.e | 77.8710753361 / 24.368866 | identical both pins | unchanged |
| Real tx 8550 fee paid | 180 raw vs 18,000 expected | 180 raw vs 18,000 (receipt parsed) | confirmed |
| Real tx a30 fee | 0 vs 0.009 USDC | feePercentage=0, no fee transfer | confirmed |
| “1,000 USDC.e swap net +$5.99” | counted as profit | **−$5.99 absolute roundtrip** (zero Holdstation fee, deep pool) | dossier conflated relative fee saving with absolute PnL |
| Router residual sweep | no path found (untested targeted paths) | 6/6 targeted sweep tests; no path | confirmed no sweep |
| Legacy router tx history (8 owner txs, 0 swaps) | dossier only | not re-enumerated logs (balances verified) | **UNVERIFIED** logs |
| Full 51,200-call invariant | not completed in dossier | not re-run; targeted + fuzz subset enough | **UNVERIFIED** full invariant |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → World Chain:** Across live quote **0.01 ETH Ethereum → 0.009998719857477934 ETH** on
  World Chain, total fee **0.000001280143 ETH (~$0.00197)**, fill ~2 s, `isAmountTooLow=false`
  (`evidence/bridge_quotes.json`). Fallback: native OP Stack World Chain bridge / Superbridge
  canonical contracts (~minutes; withdraw ~7 day challenge), Relay/LiFi, or CEX. Gas token is
  **ETH** (native on World Chain). If starting on Base, bridge Base→Ethereum→World or use a
  multi-chain route.
- **World Chain → ETH treasury:** Across World origin SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`: live quote **10 USDC.e → 9.972251 USDC** on
  Ethereum, fee 0.027749 USDC (0.2775% at $10; fixed ~26,749 raw + 1,000 raw capital fee; at
  larger sizes fixed portion shrinks), fill ~7 s; then mainnet USDC→ETH via Uniswap V3 0.05%
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`. Fallback: canonical 7-day withdrawal /
  Superbridge / Relay / CEX. Profit asset is USDC.e/ETH (liquid); WLD residual (if it were
  extractable) has deep V3 pools (≈$100k+ WLD/USDC.e) but is not extractable.
- **Net repatriated value:** no positive gross to repatriate; the fee saving is spent against the
  venue fee and is not cash. At $1,000 roundtrip, zero fee ends ≈−$5.99 and bridging adds ~$0.03+
  fixed costs; negative.

## 3. Private mempool / front-running

- **World Chain:** OP Stack L2 with centralized sequencer; **no public pending-tx mempool and no
  documented builder/private relay** (no Flashbots/MEV Blocker/World-specific bundle API). Submit
  through a trusted/private RPC (`RPC_URL`; own node, Alchemy/QuickNode) after dry-run; ordering is
  sequencer FIFO / priority-fee. **Mitigation:** single atomic tx, min-out/slippage guards inside
  the venue swapCalldata, preflight simulation, split size, direct sequencer/trusted RPC.
- **Copycat analysis:** Output goes to `msg.sender`/caller; a copier cannot redirect it because
  Permit2 digest binds spender=router and caller is `owner` in `permitTransferFrom` (verified by
  test `test_permit2_signature_format_matches_real_tx_8550` and permit binding tests; no victim
  permit replay). A sandwich on the DEX leg could tax a zero-fee swap if calldata lacks min-out;
  because the flow is an own-swap discount with no absolute profit, no profitable MEV to steal.
  **UNVERIFIED:** private relay availability on World Chain beyond trusted RPC (none documented).

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset (USDC.e/WETH/WLD):** Aave V3 Pool
  `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` has **no code** on World Chain (`0x`). Balancer V2
  Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` exists but holds **0 USDC.e and 0 WLD**.
  Uniswap V3 WLD/USDC.e 0.3% pool `0xC19B…0684` holds **47,677.73 USDC.e + 388,213.71 WLD**
  (flash fee 0.3%); 1% pool `0x610E…ba39` holds **82,755.59 USDC.e + 397,874.29 WLD** (fee 1%).
  Flash loan is technically possible at 0.3–1% fee, but on 1,000 USDC.e costs $3–$10 and the
  zero-fee roundtrip already loses −$5.99; repayment short by fee + venue loss. Impossible to
  repay profitably at any size.
- **Hypothesis 2 — acquisition-only flashloan:** Not needed; input capital is dust. Borrowing to
  acquire tokens then swapping back adds lender fee and cannot create value.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** Not applicable — router mints no receipt/LP/PT
  token; exploit only needs caller's own input.
- **Hypothesis 4 — flashloan + collateralized loop:** No yield market for fee savings; any
  collateralized loop adds borrow cost on negative carry.
- **Hypothesis 5 — cross-chain/non-atomic:** No atomicity requirement/gate; the path is a single
  tx on World Chain; non-atomic own funding is trivially available (≈$0.01) and still negative.
- **Final determination:** **unnecessary** (capital dust <$500) and **impossible to profit**
  (all fee + venue factors <1). `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** no minimum fee; smallest path `fillQuoteEthToToken` with msg.value >0. Dust
  principal ~$0.001 + one-leg L2 gas ~400k × 1,500,000 wei = 0.0000006 ETH ($0.000922) + Across
  fixed funding $0.001967 ≈ **$0.01** total; fits the **$500** budget with ~$499.99 unused.
- Dossier's avoided-fee > conservative $0.01 gas break-even at ~$1.67 swap; at measured $0.0009
  gas break-even ~$0.19 — still dust. Neither is profitable absolute because venue fee >0.
- **Loopability:** **false / 0 loops**. Each roundtrip multiplies by venue factor(s) `(1−0.003)²`
  (Uniswap V2 0.3% each leg) plus optional 0.6% per leg; even at zero Holdstation fee a $1,000
  cycle loses $5.99; repeated loops linearly compound losses. No decay-to-profit; stop condition
  is never start.

## 6. Maximum profit and siblings

- **Max extractable now: $0.00.** Arithmetic: zero-fee $1,000 roundtrip loses $5.99 (fork:
  1,000 → 994.009059550487252796, −0.599094%); honest 0.6% loses $17.94 (982.063003946111274150,
  −1.7937%). Relative saving $11.95 is not cash. Residual $44.53 is owner-only (no sweep).
- **Live liquidity (if exit needed):** WLD exits are deep enough for 77.9 WLD: V3 0.3% pool
  47,677 USDC.e + 388,214 WLD (~$148k), 1% pool 82,756 USDC.e + 397,874 WLD (~$186k), WLD/WETH
  0.3% pool 18.71 WETH + 363,686 WLD; V2 pools are tiny (13.20 WLD + $3.43; 11.83 WLD + 0.001997
  WETH). But no path moves residual to attacker.

| Sibling | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Holdstation current router proxy | World | `0x4322…cFF0` → impl `0x7f0D…c0A2` | holds ≈$44.53 residual; deep WLD pools | $0 (own-fee discount; residual owner-only) | live, codehash unchanged, no fee floor | raw_rpc_world.json, fork_sweep_fresh.log |
| Legacy proxy/impl | World | `0x297e…8e9C` → `0x9033…2dEb` | 739 raw USDC.e + 0.000000162 ETH dust | $0 | live, owner-only | raw_rpc_world.json |
| Deployer family other impls (`0xb3c3…`, `0x0e0f…`, `0x7749…`) | World | from dossier lineage | not re-read | $0 expected | UNVERIFIED | dossier addresses only |
| Similar fee-bypass classes | Base/Monad/HyperEVM/etc | EX-222 Helm, EX-215 Dirol, EX-209 ApStation | own-swap discounts | $0 | different protocols/addresses | pocs/INDEX.csv |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-222 and EX-223 for these protocols;
  no other dossier targets Holdstation miniapp proxy or address. Similar fee-bypass reports are
  distinct; prior EX-43/EX-50 fee-discount verdicts are NO-GO consistent.

## 7. Timing, locks and maturity

- No gate, oracle, epoch, keeper, lock, or wait; any caller with own input can call immediately.
- Locks >24 h: none. Maturity days 0; maturity date n/a.
- Dated calendar: T0 → fund World ETH via Across (~2 s) / canonical (~minutes) → one atomic
  fillQuote* tx → immediately hold output / WETH (no lock or maturity). No profitable window.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (proxy upgraded/paused or path fixed) | L | M | Live impl slot/codehash checked at two pins; owner EOA can upgrade (trust boundary) | Owner could set min fee/upgrade; no unprivileged drain |
| Market (venue fee/slippage/depeg) | H | H | Fork roundtrip shows −$5.99 absolute at zero fee; never execute for profit | Structural negative absolute PnL |
| Execution (gas/RPC/revert/Permit2 nonce) | L | L | Dry-run default, preflight, atomic tx; Permit2 nonce only consumed on success | RPC 429/500 observed on public endpoints → use reliable RPC |
| MEV/front-running (DEX-leg sandwich) | M | M | Trusted/private RPC (no relay documented); min-out in venue calldata; atomic | Sequencer ordering / no private relay |
| Bridge (Across/canonical delay/failure) | L | L | Across ~2–7 s quotes; canonical Superbridge fallback; USDC.e canonical | Bridge/relayer risk |
| Regulatory/legal (DEX use/AML) | L | L | Ordinary own-wallet swap; no mixer/allowlist | Jurisdiction compliance |
| Counterparty/admin (owner EOA owns proxy/admin/feeReceiver) | M | M | Owner is EOA (trust boundary); no unprivileged admin path found; residual owner-only | Admin could move residual/upgrade; not attacker value |
| Token behavior (WLD/USDC.e standard, blacklists) | L | M | Standard tokens; balance-delta accounting verified; USDC.e compliance risk | Issuer controls |
| Residual sweep false positive | L | H | 6/6 targeted fork tests: overpull reverts, delta-only buy, non-owner withdraw reverts, held balances unchanged | No path found; re-audit if new target allowlisted |

- **Worst-case loss:** any own-swap execution loses venue fee/slippage + gas (e.g. $1,000 swap
  roundtrip −$5.99 zero fee, −$17.94 honest; dust demo ~$0.001 gas); if attempting unauthorized
  residual sweep, gas only and tx reverts (no principal moved). No locked funds.

## 9. Execution package

- `broadcast/foundry.toml` — solc 0.8.28, no dependencies.
- `broadcast/script/HoldstationZeroFeeDemo.s.sol` — preflight chain 480, proxy 806 B, impl
  10,002 B, owner/feeReceiver/Permit2/WETH allowlist unchanged; **dry-run by default**; broadcast
  branch only when `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO` and `PRIVATE_KEY` both set,
  then calls `fillQuoteEthToToken(WETH, WETH, deposit(), 0, 0)` with 0.001 ETH (zero fee).
- `broadcast/run.sh` — cast preflight (chain id, proxy/impl sizes, EIP-1967 slot, owner,
  feeReceiver, WETH target, held residual print), dry-run default `forge script` without
  `--broadcast`; explicit confirmation only; never prints keys.
- `broadcast/submit.sh` — refuses without confirmation + `PRIVATE_KEY` + `RPC_URL`.
- `broadcast/tx_unsigned.json` — unsigned illustrative template (selector 0x64d9f797).
- `broadcast/README.md` — exact commands, env names, addresses, explorer link, expected output,
  abort conditions, no-private-relay note/mitigation, rollback.

Exact commands:
```bash
cd execution-campaign/reports/EX-223-holdstation-wallet-miniapp-fee-bypass/broadcast
export RPC_URL="https://worldchain-mainnet.g.alchemy.com/public"  # or own/trusted node
bash run.sh                                   # DRY-RUN only, no tx
export PRIVATE_KEY="<env only>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO bash submit.sh   # demo only; still NO-GO
```
- Dry-run tested (`evidence/broadcast_dryrun_test.log`): preflight OK (chain 480, proxy 806 B,
  impl 10,002 B, residual WLD/USDC printed), `DRY_RUN: preflight OK ... VERDICT NO-GO`, exit 0, no
  tx. Abort conditions: chain/size/slot/owner/feeReceiver/target/key/confirmation mismatch.
  Rollback: single atomic tx (ETH→WETH wrap to sender); revert leaves no state; success means
  sender simply holds WETH (unwrap via `WETH.withdraw`). No Permit2 allowance used in demo path.

## 10. Verdict and reasoning

- **NO-GO** (`no_go`), confidence HIGH.
- Decisive facts: zero-fee accepted on all three entrypoints (fork + real txs) but it is an
  own-swap discount; zero-fee $1,000 roundtrip is **−0.599% ($5.99) absolute** and honest is
  **−1.794% ($17.94)**; no positive loop at any size. Residual router balance ≈**$44.53** cannot
  be swept by an unprivileged caller (6/6 targeted fork tests; owner-only withdraw; malicious
  overpull reverts). Expected net now = $0; max extractable = $0; min capital ≈$0.01; no lock.
- What would change verdict: discovery of an unprivileged drain/sweep of the held WLD/USDC.e,
  whitelist/partner path paying attacker from protocol funds, or signed-quote/fee semantics that
  make a third party pay. None exists in current deployed code.
- Residual caveats: full 51,200-call invariant not re-run (targeted tests cover the relevant
  surface); legacy router tx-history enumeration and other deployer-family impls not re-read
  (UNVERIFIED, balances checked); World Chain private relay availability undocumented.

## 11. Evidence index

- `evidence/raw_rpc_world.json` — fresh/dossier block headers, code hashes/slots, views,
  balances, pairs, real tx txs+receipts, prices.
- `evidence/state_summary.json` — decoded state, residual valuation, real-tx summary.
- `evidence/live_liquidity.json` — WLD/USDC.e and WLD/WETH V2/V3 pool reserves/balances at pin.
- `evidence/bridge_quotes.json` — live Across ETH→World and USDC.e World→Ethereum quotes.
- `evidence/fork_HoldstationForkFresh.t.sol` + `fork_fee_bypass_fresh.log` /
  `fork_fee_bypass_dossierpin.log` — deployed-state + zero-fee all paths PASS.
- `evidence/fork_HoldSweep.t.sol` + `fork_sweep_fresh.log` / `fork_sweep_dossierpin.log` — 6/6
  overpull/buy-delta/owner-only/heap tests PASS, held balances unchanged.
- `evidence/fork_HoldRoundTrip.t.sol` + `fork_roundtrip.log` — 1,000 roundtrip zero fee −0.599%,
  honest −1.794% PASS.
- `evidence/broadcast_dryrun_test.log` — guarded dry-run, no tx.
- `evidence/calculations.md` / `calculations.json` — exact arithmetic.
- **UNVERIFIED:** full 51,200-call invariant not completed (RPC limits); legacy router 8-tx
  history logs not re-enumerated; other deployer-family implementations not re-read; no private
  relay documented on World Chain; per-block archive calls require reliable provider (used
  alchemy public at fresh pin; dossier pin archive verified via same endpoint).
