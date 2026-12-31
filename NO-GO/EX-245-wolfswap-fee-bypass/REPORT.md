# EX-245 — Wolfswap (MoonSwapAggregator) — Cronos

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:00Z / pinned Cronos block **114,734,659** (`0x19f59a0c74d1a8cb1ee713b04c5f43813932def044ba7f89a82ee791e7e18b28`, ts `2026-12-30T01:59:26Z`)
**Dossier:** `extractables/executable_now/EX-245-wolfswap-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The fee bug is **real and live** at fresh Cronos block 114,734,659: router proxy `0xeC68090566397DCC37e54B30Cc264B2d68CF0489` still points to impl `0x5f473EC1…` (24,243 B, codehash `0xbd4c0c5f…`, identical at dossier pin), `Fee=50` bps, owner/FeeCollector/WETH unchanged. Fork test at the fresh pin: honest `amountOutTotal=3,000,000` on 100 CRO gives user **3,122,660** USDC-units + FeeCollector **15,000**; bypass `amountOutTotal=1` gives user **3,137,651** and FeeCollector **0** (`fee=floor(1*50/10000)=0`).
**But this is avoided protocol fee on the caller's own trade, not attacker cash profit.** A direct VVS swap gives the same gross output without any Wolfswap fee; the one-way swap loses ~0.3% VVS fee/price impact vs holding (31,850 CRO ≈ $1,002 → 998.89 USDC, −$3.46), and to save $5 of fee requires ~31,885 CRO (~$1,004) notional where actual swap P&L vs holding is **−$3.47** and cross-chain Relay roundtrip costs ~2%+2% (~$40). No victim/protocol custody is touched (router native balance 0; FeeCollector is an EOA with 82.80 CRO, owner-only withdrawal functions revert for attacker). **Expected net now $0, max $0, min capital ~$3.13 pre-funded (or $15.40 from ETH via Relay). NO-GO.**

## 1. Dossier re-derivation against live state

**Fresh pin and code (`evidence/live_state_cronos.json`)** — Cronos block **114,734,659**, hash `0x19f59a0c…`, timestamp `1798595966` (`2026-12-30T01:59:26Z`), baseFee 375 gwei, gasPrice 378.75 gwei. Dossier pin was 114,374,140 (about 4 days earlier).
- Proxy `0xeC68090566397DCC37e54B30Cc264B2d68CF0489`: 140 B, codehash `0xb9c40cadb421f8f4bf2e0f46b395304211515d7095115c2078504ec9fd30799b`; EIP-1967 impl slot = `0x5f473EC1a13099aEdA99185da3559f083DB5E99F`; impl 24,243 B, codehash **`0xbd4c0c5f3a4fa624abb7a13b950a7bf5dd61fdc80ff24743ae24cf27d0302384`** (identical at dossier pin and fresh pin; verified by comparing `eth_getCode` hashes).
- Live config: `version()="0.1.24"`, `Fee()=50`, `FeeCollector()=0x580837BF30d5E3eC24C409887e809FFD11EF4bed` (EOA code 0, balance 82.802944732012304330 CRO), `owner()=0xFbfF4df52bD43D7AbC1fD9c5a9A29b856C4866c5` (nonce 28,315), `WETH()=0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23`, `Counter()=2,479,133`, `ServiceWalletRegistry=0xD4ee1B06A0C90B33ccd924Eb5020322eFd87271F` (attacker inactive in registry), router native balance **0** (was 0.3895 CRO at dossier pin, owner withdrew/spent it).
- Bug path (decompiled bytecode evidence from dossier + fresh fork confirmation): `MoonSwapAggregator.swap(SwapRequest)` pulls/wraps caller's `amountInTotal`, executes DEX parts, enforces min-out `amountOutTotal`, then computes `fee = amountOutTotal * Fee / 10000` from the caller-supplied min-out instead of actual received output; pays `fee` to `FeeCollector` and `actualOutput - fee` to `to`. With `amountOutTotal=1`, `floor(1*50/10000)=0`, while actual output (~3.13 USDC for 100 CRO) satisfies the min-out check. Same self-reported `amountOut` pattern in `swapPartner`/`swapPartnerV2` (dossier probe; not re-run, see UNVERIFIED).
- Fresh fork tests at pin 114,734,659 (`evidence/fork_live_test.log`, harness `evidence/WolfFresh.t.sol`): **5/5 PASS**:
  - `test_feeBypass_fresh`: honest out 3,122,660 / fee 15,000; bypass out 3,137,651 / fee 0; gain vs honest 14,991 units (9-unit drift because first swap moves VVS reserves; gross output 3,137,660 = 3,122,660 + 15,000). Gas honest 307,923 / bypass 278,149 (gasleft; ~300k tx gas).
  - `test_live_state`: version 0.1.24, Fee 50, FeeCollector/owner/WETH exact, Counter 2,479,133, router CRO 0, FeeCollector CRO 82.802944732012304330, registry attacker inactive.
  - `test_negative_controls`: expired deadline reverts; impossible min-out reverts `InsufficientOutputAmount`; zero `msg.value` with amountIn reverts; admin `setFee/setFeeCollector/withdrawAll/updateCode/initialize` revert for attacker.
  - `test_swap_partner_v2_self_reported_fee`: 1000 CRO bypass out 31,376,200 USDC units (31.3762 USDC), FeeCollector delta 0.
  - `test_vvs_pair_flashswap_feasible`: VVS pair `0xe61Db569…b6d6` borrowed 100 WCRO, callback `vvsCall` repaid 100.31 WCRO, pair kept 0.31 WCRO (proves feasible flash lender + 0.3% fee; exact required repayment 100/0.997=100.3009, overpay 100.31 accepted).
- Difference table:

| Item | Dossier claim @114,374,140 | Live @114,734,659 | Difference / assessment |
|---|---|---|---|
| Proxy/impl code | proxy 140 B; impl 24,243 B v0.1.24 unverified | proxy codehash `0xb9c40c…`; impl codehash `0xbd4c0c…` identical at both pins | unchanged deployed code |
| Fee / owner / FeeCollector / WETH | 50 bps / 0xFbfF… / 0x580837… / 0x5C7F… | identical | unchanged |
| Counter | 2,478,372 | **2,479,133** | +761 swaps since dossier |
| Router native balance | `0.389520201205627493 CRO` | **0** | owner withdraw path/balance moved; no attacker sweep |
| FeeCollector CRO | ~40.008 CRO | **82.802944732012304330 CRO** | fees accumulated (EOA) |
| 100 CRO VVS quote | honest 3,211,733 / bypass 3,226,723 (gross 3,226,733) | honest 3,122,660 / bypass 3,137,651 (gross 3,137,660) | **−2.76%** CRO/USD price move over ~4 days |
| Dossier economics | "gain 14,990 units on 100 CRO; positive-net secondary finding; $5 per $10k swapped" | Actual one-way swap loses ~0.3% vs holding (100 CRO → 3.13766 USDC vs VVS mid 3.14710; −$0.0094) + gas; fee saved is not cash received; direct VVS swap same gross | **Dossier overstates as profit**: avoided protocol fee on own trade; no cash extraction |
| Partner/PACK probes | dossier logs only | not re-run fresh | UNVERIFIED per chain/path; core `swap` bug confirmed |
| Blast chain | unverified (RPC/explorer failed) | still unreadable (DNS) | UNVERIFIED |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cronos (funding + gas token CRO):** **Relay** supports Cronos (live `/chains` entry id 25 `depositEnabled=true`, `tokenSupport=All`, `withdrawalFee=25`); live quotes (`evidence/market_bridge_quotes.json`): **0.01 ETH** ($15.40 at ETH $1540.19) → **486.421577445323340686 CRO** (impact −2.02%, fee loss ~$0.31; ~1s); **0.05 ETH** ($77.01) → **2,434.125527447504951387 CRO** (impact −2.01%, ~$1.55 loss); deposit tx to Relay contract from quote `steps[].items[]`. Fallback: CEX Crypto.com withdrawal to Cronos (UNVERIFIED fees/time) or another bridge (none live-quoted).
- **Gas token acquisition:** CRO is native Cronos gas token; Relay delivers native CRO directly. Gas price 378.75 gwei; 300k gas = 0.113625 CRO ≈ $0.0036 at CRO $0.0313 (Coinbase).
- **Cronos → ETH (repatriation):** profit asset after swap is USDC (`0xc21223249CA28397B4B6541dfFaEcC539BfF0c59`, 6 dec on Cronos); **Relay** live quote 1,000 CRO → **0.019815852833100812 ETH** (impact −1.56% / ~$0.49 loss; ~1s); 1 CRO/100 CRO-scale exits are uneconomic relative to fixed/min fees. Swap USDC→CRO via VVS 0.3% then Relay CRO→ETH; or Relay USDC directly if supported (Cronos featured USDC address differs `0x3d7f…`; VVS output `0xc212…` not confirmed in Relay featured list — **UNVERIFIED**). Fallback: CEX USDC/CRO deposit (UNVERIFIED). **Net repatriated value after all costs: $0 realizable profit** (roundtrip loses ~4%+).
- **All-in economics:** at the $1,004 notional needed to avoid $5.00 of protocol fee (31,885 CRO), VVS output is ~$1,000 and VVS fee/impact vs mid = **−$3.47**; gas $0.0036; Relay roundtrip 2.0% + 1.56% ≈ **−$35.8** (at $1,004); net vs starting treasury ≈ **−$39**; and a direct VVS route avoids Wolfswap's 0.5% altogether without the exploit. At the dossier's 100 CRO: fee avoided $0.0157, actual swap loss vs VVS mid −$0.0094, gas −$0.0036 → **actual net vs holding −$0.013**; relative to an honest Wolfswap call +$0.0121, still **<$5** and not cash profit.

## 3. Private mempool / front-running

- **Cronos EVM:** **no canonical Flashbots Protect / MEV Blocker / public builder private relay verified**. Mitigation: submit via own/private Cronos RPC (`PRIVATE_RPC_URL`/`BROADCAST_RPC_URL`, direct node), single atomic tx, tight min-out/slippage, split if needed. `README` documents `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245` + private RPC guard.
- **Copycat/front-run:** `swap` spends only `msg.sender`'s native CRO/tokens and sends output to caller-chosen `to`; no victim approvals/allowance pull; overpayment is retained by router, not refundable; no public sweep. A copier can only do their own swap; ordering risk is sandwiching your own VVS route (worth ~0.3% fee + price impact, ~$0.01 at 100 CRO). `swapOrder`/`swapOrderV2` require `ServiceWalletRegistry.isActive(msg.sender)` (attacker inactive at pin) + off-chain signature; not usable. Worst-case loss: gas + route slippage on your own swap; no protocol/victim custody at risk.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (CRO/WCRO or USDC): FEASIBLE via VVS V2 pair.** Live pair `0xe61Db569E231B3f5530168Aa2C9D50246525b6d6` holds **69,373,928.056392910127114825 WCRO** and **2,183,271.358040 USDC** (reserves read at pin), supports Uniswap-V2-style flash swap `swap(amount0Out,amount1Out,to,data)` with callback selector **`0x38d7b3cb` = `vvsCall(address,uint256,uint256,bytes)`** present in pair bytecode; fee ~0.30% (quotes confirm 0.997 factor). **Fork-tested at pin**: borrowed 100 WCRO, repaid 100.31 WCRO (`100/0.997=100.3009` required), pair kept 0.31 WCRO (test PASS). Interface: `swap(uint256 amount0Out,uint256 amount1Out,address to,bytes data)`, callback `vvsCall(address sender,uint256 amount0,uint256 amount1,bytes data)`.
2. **Acquisition-only flashloan:** borrow WCRO, swap CRO→USDC via Wolfswap bypass (saves 0.5% vs honest Wolfswap), then must repay borrowed WCRO by buying WCRO back with USDC through VVS: second swap costs another 0.3% + price impact + gas; **two VVS legs (~0.6% + impact + gas) > 0.5% fee avoided**; repay in same asset loses. Borrow USDC and buy CRO then sell back: same negative. Exact math: for X notional, fee saved = 0.005X; roundtrip VVS fee = ~0.006X + 2×impact; net < 0 before gas; at 100 CRO saved $0.0157 vs VVS fee $0.0188 + gas $0.0036 ⇒ negative. So flashloan cannot turn this into positive extraction.
3. **LP/receipt/PT token flashloan:** router has no LP/receipt/PT token or share/escrow; non-custodial per-swap router holds only residual native (0 at pin) and no victim funds. Not applicable.
4. **Flashloan + collateralized loop:** no directional/price edge in fee bypass; borrowing to swap is a market conversion; loop roundtrip loses DEX fees/impact and collateralized leverage adds interest/liquidation risk; no positive net. Not applicable.
5. **Cross-chain / non-atomic variant:** exploit is single atomic tx; cross-chain Relay funding/exit costs ~2% each way (~$0.31 at $15 min; ~$36 at $1,004) far exceed any avoided fee; no lock/epoch/victim. Only non-atomic route is normal own-capital swap (still value-destructive vs holding).
**Final determination:** flashloan **feasible** (VVS pair, 0.3% fee, huge reserves, fork-tested) but **unnecessary** (100 CRO input = $3.13 dust) and **unprofitable** (no positive net; fee saved is not cash received). `flashloan_feasible=true`, `flashloan_fee_usd=0.0097` for 100 CRO test (~0.31 CRO), `expected_profit_now_usd=0`.

## 5. Minimum capital and loopability

- **Minimum capital:** pre-funded on Cronos: 100 CRO = **$3.13** at CRO $0.0313 + gas 0.1136 CRO = $0.0036 → **$3.13 total**; fits $500 by far. From ETH treasury via Relay min tested quote 0.01 ETH = **$15.40** → 486.42 CRO (2.02% loss) + exit bridge 1,000 CRO→0.0198 ETH (1.56%) — fixed/percentage costs dominate at small size. (For $5 fee avoided: 31,885 CRO ≈ $1,004 notional, capital > $500 and all-in loss ~$39.)
- **Loopability: none.** Each swap is one-way conversion of your own CRO to USDC; repeating loses VVS 0.3% fee + price impact + gas each loop. No claim/epoch/reward stream; no replenishing pool. Binding constraint: no positive edge (direct VVS swap dominates Wolfswap bypass), 0 profitable loops, cumulative max $0. Stop after 0 loops.

## 6. Maximum profit and siblings

- **Optimized size against live VVS liquidity (reserves 69.37M CRO / 2.183M USDC, 0.3% fee; VVS mid $0.031471 vs Coinbase $0.0313):**
  - 10 CRO → 0.313766 USDC (fee avoided $0.00157; actual net vs holding −$0.0045 incl. gas).
  - 100 CRO → 3.137660 USDC (fee avoided $0.01569; actual net −$0.0130; relative to honest Wolfswap +$0.0121 before gas).
  - 1,000 CRO → 31.376200 USDC (fee avoided $0.1569; actual net −$0.0984).
  - 10,000 CRO → 313.721425 USDC (fee avoided $1.5686; actual net −$0.9928).
  - 31,850 CRO → 998.889120 USDC (fee avoided $4.9944; actual net vs holding **−$3.4678**; gas $0.0036).
  - 100,000 CRO → 3,133.162330 USDC (fee avoided $15.6658; actual net **−$13.9477**).
  - $5 fee avoided requires ~31,885 CRO (~$1,004 notional); actual swap still loses ~$3.47 before any bridge costs and **direct VVS router pays the same output without Wolfswap fee**.
- **Max extractable at current state: $0.** Protocol FeeCollector holds 82.80 CRO but is an EOA; router native balance 0; no unprivileged withdrawal/sweep (`setFee/setFeeCollector/withdrawAll/withdrawErc20*/approveErc20/updateCode/initialize` owner-only or initialized; `swapOrder` registry-gated; `swap` only uses caller funds). Avoided fee can at most be $0.5% of own trade and is not cash received; realizable to ETH is **$0**.
- **Sibling table (live reads `evidence/siblings_live.json`):**

| Chain | Router proxy | Impl | Version | Fee bps | Owner | Live status / extractable |
|---|---|---|---|---:|---|---|
| Cronos (primary) | `0xeC68…0489` | `0x5f47…E99F` | 0.1.24 | 50 | `0xFbfF…66c5` | **Bug confirmed fork**; $0 realizable |
| Polygon | `0x9fB5…20d9` | `0x25e4…8a16` | 0.0.15 | 50 | `0xFbfF…66c5` | Live same family; not individually fork-tested; $0 avoid-fee class |
| Base | `0xE617…8F9` | `0x43fc…ee32` | 0.0.9-base | 50 | `0xFbfF…66c5` | Live same family; $0 avoid-fee class |
| Avalanche | `0x643d…a56F` | `0xc44b…6de0` | 0.0.9-avax4 | 50 | `0xFbfF…66c5` | Live same family; $0 |
| Linea | `0x560a…31d4` | `0x1085…af86` | 0.0.9 | 50 | `0xFbfF…66c5` | Live same family; $0 |
| Chiliz | `0x1AD8…de30` | `0x643d…a56f` | 0.0.5 | 50 | `0xFbfF…66c5` | Live same family; $0 |
| zkCronos | `0x7c39…766F` | `0x1258…32c7` | 0.1.3 | 60 | `0xFbfF…66c5` | Live; $0 |
| MegaETH | `0x33d4…1a75` | `0xb86a…8d0c` | 0.1.17 | 100 | `0xFbfF…66c5` | Live; $0 |
| Robinhood | `0x9c27…6348` | `0xb308…73fb` | 0.1.22 | 100 | `0xFbfF…66c5` | Live; $0 |
| Stable | `0x9c27…6348` | `0xc860…b98c` | 0.1.22 | 50 | `0xFbfF…66c5` | Live; $0 |
| Ink | `0x8491…5c16` | `0x9c27…6348` | 0.1.23 | 100 | `0xFbfF…66c5` | Live; $0 |
| Blast | `0xb86a…8d0c` | unverified | — | — | — | **UNVERIFIED** (RPC/explorer unavailable) |

- **Duplicate/overlap:** `pocs/INDEX.csv` (416 rows) contains only EX-244/EX-245 for Vooi/Wolfswap; no existing EX-01…EX-223 report covers Wolfswap/MoonSwapAggregator. Class-related fee-bypass reports EX-209 ApStation, EX-215 Dirol, EX-222 Helmswap, EX-223 Holdstation concern different protocols/addresses and established "avoided own-swap fee is not cash profit" precedent. Cap: no protocol/victim custody; actual swap P&L negative; bridge costs; no positive net.

## 7. Timing, locks and maturity

- **Gate: none.** `swap()` permissionless now; no oracle/epoch/keeper/victim/liquidation/admin trigger. `deadline` must be future; `amountOutTotal=1` passes min-out whenever actual output ≥1 raw unit (USDC 6-dec; 0.000001 USDC); `amountInTotal` splits sum must equal input (`InvalidAmounts` enforced, dossier/probe). `paused` not exposed; owner can `updateCode` impl / change Fee/FeeCollector but none needed at pin.
- **Locks: none.** Single atomic tx; output USDC immediately in wallet. Maturity 0 days; dated calendar: T0 preflight (chain 25, impl/owner/Fee/FeeCollector) → T0+1 block `swap{value: 100 CRO}(amountOutTotal=1)` via private/own RPC → immediate USDC; no exit lock (but converting USDC back to ETH loses bridge/DEX fees; hold/repatriate uneconomic for dust).
- **Maturity/loopability:** no time accrue, `maturity_days=0`, `maturity_date=""`, `loopable=false`, `loops=0`. Best window: any; no timing edge; periodic FeeCollector growth (82.8 CRO) is owner-only EOA, not claimable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy/impl upgrade, owner changes Fee/FeeCollector, swap reverts | L | M | Preflight checks impl slot/codehash/Fee=50/FeeCollector/owner/version; fork/dry-run; abort on mismatch | Owner EOA can upgrade/change config; our path only uses `swap`, no custody |
| Market: CRO/USDC price move, VVS 0.3% fee + price impact, slippage at size | H (always pay 0.3%+) | M (loss vs holding) | If trading anyway use tight min-out; direct VVS router avoids Wolfswap fee; don't trade for profit | Actual one-way swap loses ~0.3% via VVS + impact; $1,000 notional loses ~$3.47; fee saved not cash |
| Execution: gas spike, RPC failure, wrong chain, nonce, deadline expiry | L | L | Chain id 25, deadline +1000s, private/own RPC, dry-run, gas capped; gas only $0.0036 | Revert loses gas only; no fund lock |
| MEV/front-run/copycat: no private mempool on Cronos; sandwich own VVS route | M | L | Own/private RPC, atomic single tx, tight min-out, small size; no victim approval to copy | Slippage/sandwich on own trade ~0.1–0.3% |
| Bridge/funding: Relay 2% ETH→CRO / 1.56% CRO→ETH; no canonical other route verified; CEX fallback unverified | H if funding from ETH | M | Live Relay quotes; keep funding tiny or pre-fund CRO; fallback CEX UNVERIFIED; do not attempt for profit | Roundtrip ~4%+ > any avoided fee; fixed costs dominate small size |
| Regulatory/legal: jurisdiction/sanctions/CEX terms | L | L | Self-custody/Relay/DEX only; no CEX required in primary route | Minimal |
| Counterparty/admin: owner EOA, FeeCollector EOA, registry service wallets; upgradeable proxy | M | M | Preflight verifies config; no reliance on FeeCollector payout; no admin function callable | Owner can mutate config/impl; no victim/protocol funds at risk in our swap |
| Token behavior: CRO/WCRO native wrap, USDC 6 dec standard; no fee-on-transfer/rebasing | L | L | Only WCRO/USDC standard path; exact 1:1 wrap; verify decimals | None |
| Worst-case loss | M | M | Do not broadcast for profit; dry-run first; if attempted from ETH at $1,004 notional, loss = VVS $3.47 + gas $0.004 + Relay roundtrip ~$36 = ~$39; pre-funded 100 CRO loss ~$0.013 + gas | Max loss bounded by own input + bridge fees; no leverage |

## 9. Execution package

- Files: `broadcast/run.sh` (preflight + dry-run/broadcast wrapper), `broadcast/submit.sh` (guarded broadcast), `broadcast/script/FeeBypass.s.sol` (Foundry script, `vm.startBroadcast`, reads `PRIVATE_KEY`/`RPC_URL` from env, default `amountOutTotal=1`), `broadcast/unsigned_txs.json` (unsigned calldata template), `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (unlisted), `broadcast/README.md`.
- Exact commands: `export RPC_URL="<Cronos RPC>"; export PRIVATE_KEY="<env-only>"; ./run.sh` (dry-run) → `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245 PRIVATE_RPC_URL="<own/private Cronos RPC>" ./run.sh --broadcast` (or `./submit.sh`). Preflight abort checks chain 25, router code, impl `0x5f473ec1…`, owner `0xFbfF…66c5`, Fee 50, FeeCollector `0x5808…4bed`, version 0.1.24, sender CRO ≥ AMOUNT_IN_WEI.
- Expected output: `router version 0.1.24`, `Fee bps 50`, `user USDC delta ~3.12e6` (100 CRO at current price), `FeeCollector USDC delta 0`, `expected fee 0`. Dry-run evidence `evidence/broadcast_dryrun.log` (local anvil fork block 114,751,086, no real broadcast); fork proof `evidence/fork_live_test.log`.
- Private-mempool submission: `PRIVATE_RPC_URL="<own/private Cronos RPC>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245 ./submit.sh` (Cronos has no canonical private relay; direct/private RPC + atomic tx).
- Rollback/exit: single atomic swap; revert leaves state unchanged (gas only); if landed, USDC is in wallet, no lock; converting back to ETH loses VVS 0.3% + Relay 1.56%, so hold/abandon if only reproduced for audit; no protocol funds swept (owner-only functions verified reverting for attacker).

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** Decisive verified facts:
1. **Mechanism real and live** at fresh pin 114,734,659: codehash `0xbd4c0c5f…` unchanged; `Fee=50`; fork test shows honest fee 15,000 units vs bypass fee 0 and full 3,137,651 output; negative controls/admin gates pass.
2. **No realizable attacker profit:** bypass is avoided 0.5% protocol fee on the caller's own swap, not cash received. Direct VVS route gives the same gross output without Wolfswap; actual one-way swap loses VVS 0.3% fee + price impact vs holding (100 CRO −$0.0094, 31,850 CRO −$3.46); fee avoided $5 requires ~31,885 CRO (~$1,004) notional where actual swap net is −$3.47 and Relay roundtrip adds ~$36; realizable value to ETH **$0**.
3. **No victim/protocol custody:** router native balance 0; FeeCollector is EOA 0x5808… (82.80 CRO) with owner-only withdrawal; swap only spends msg.sender funds; `swapOrder` registry/signature-gated; no unprivileged sweep found. `swap` arbitrary `dex` only receives caller's own tokens.
4. **Flashloan cannot help:** VVS pair flash swap feasible and fork-proven (69.37M CRO/2.18M USDC, 0.3% fee) but roundtrip needs two VVS swaps (~0.6%+impact) > 0.5% fee saved; input is $3.13 dust; no positive loop.
- **What would flip verdict:** a way to make the avoided fee cash (e.g., protocol paying a rebate or victim funds/allowance accessible through swap; none exists), or a DEX route where Wolfswap bypass beats direct VVS plus all bridge/gas costs by ≥$5 (not true at live quotes). A token/order path that pays out protocol treasury would also flip; FeeCollector funds are EOA/owner-only.

## 11. Evidence index

- `evidence/live_state_cronos.json` — fresh pin 114,734,659 header/hash/timestamp, proxy/impl codehash/sizes, Fee/owner/FeeCollector/WETH/Counter/version, native balances, VVS pair reserves/amountsOut grid, dossier comparison.
- `evidence/fork_live_test.log`, `evidence/WolfFresh.t.sol` — 5/5 fork tests at pin (honest vs bypass, negative controls, 1000 CRO bypass, VVS pair flash swap 100→100.31 WCRO).
- `evidence/market_bridge_quotes.json` — VVS reserves/fee/size grid, Relay ETH→CRO / CRO→ETH quotes, Cronos chain config, CRO/ETH prices, gas, size-for-$5 calculation.
- `evidence/calculations.json` — fee-bypass arithmetic, size grid P&L, min capital, flashloan math, sibling summary.
- `evidence/siblings_live.json` — live router proxy/impl/version/Fee/owner reads on 10 chains (Blast unreadable).
- `evidence/broadcast_dryrun.log` — local anvil fork dry-run of `run.sh` (no real broadcast).
- `evidence/UNVERIFIED.md` — partner/pack probes not re-run, Blast unreadable, sibling per-chain fork not run, Cronos private relay absence, future owner action.
- `broadcast/` files in §9 and `verdict.json files`.
