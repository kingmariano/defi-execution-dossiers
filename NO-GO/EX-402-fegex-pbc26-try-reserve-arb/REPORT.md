# EX-402 — Fegex — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:14:32Z / BSC block 142304660 (hash `0x439cab21a8e2741d54ae61dc43297bc782bed2201d6c3eede7a89c8fad613fc6`, timestamp 1798605295 = 2026-12-30T04:34:55Z)
**Dossier:** `extractables/executable_now/EX-402-fegex-pbc26-try-reserve-arb.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The FEGexV2 pool `P_bc26` on BSC still stores a stale free-reserve record (`recordToken=707951832946855948` TRY raw, `recordWrap=995814709563578` fBNB raw, both unchanged from the dossier pin) while the external PancakeSwap TRY/WBNB market repriced 3.21x upward (0.0006121 -> 0.0019652 BNB/TRY). The dossier's direction (buy TRY on PancakeSwap, SELL into P_bc26) is now **unprofitable and reverts on the first SELL with `ERR_MATH_APPROX`** in a fresh fork at block 142304660 (0.0002 BNB input lost: -$0.0909). The reverse direction (BUY TRY from P_bc26, sell on PancakeSwap) has a fresh-fork maximum gross of **19,202,048,166,693 wei = 0.00001920 BNB = $0.00873** at 0.00015 BNB input, which is **below execution gas alone** (533,425 gas x 50,000,000 wei = 0.00002667 BNB = $0.01212) and below $5 even at zero gas. Absolute free-reserve value in the pool is $1.1617. **Expected net now = $0; max all-in = $0; min on-chain capital = $0.0809.** NO-GO: dust, gas-negative, no loop, and bridge fees (~$0.030 in / ~$0.025 out) exceed any gross.

## 1. Dossier re-derivation against live state

- Protocol: Fegex (FEGexV2), BSC chain id 56. Target pool `P_bc26` `0xbc26Fac021Ee15dEE618c5B67c17a2Fc6eFA430D` runtime 24,558 B, codehash `0x96982ea9fe7b660077cc57ef16a0e069d1240231fa3b17024a524bada6ee8c34` — **unchanged** from dossier. `Token()=0xc12eCeE46ed65D970EE5C899FCC7AE133AfF9b03` (TRYfinance TRY, 18 dec, 20,234 B runtime, codehash `0xb0f5641d33602645d031ba3519046b6f5574a53e13a11d377413e5911cdc68ad`); `Wrap()=0x87b1AccE6a1958E522233A737313C086551a5c76` (fBNB, 6,759 B). External market: PancakeSwap V2 TRY/WBNB pair `0xf4F8758Baa31525760f23E572914d7800e82B52D`, Router02 `0x10ED43C718714eb63d5aA57B78B54704E256024E`.
- Live state at block 142304660 (raw calls in `evidence/raw_rpc_reads.json`, parsed in `evidence/live_state.json`):
  - `getBalance(TRY)=707951832946855948` (0.707951832946855948 TRY); `getBalance(fBNB)=995814709563578` (0.000995814709563578 fBNB) — identical to dossier.
  - Actual balances: `TRY.balanceOf(pool)=9358110044842606818`; `fBNB.balanceOf(pool)=3162917538076614401`; `_totalSupply1()=8650158211895750870`; `_totalSupply2()=3161753234919122292`. Free TRY = 0.707951832946855948; free fBNB = 0.001164303157492109. The actual free fBNB exceeds the stored record by **168,488,447,928,531 wei** (1.68488e14), vs 1.68373e14 at the dossier pin: a drift of +1.1512e11 wei from wrapper yield/reflections over 120,438 blocks.
  - Pancake TRY/WBNB reserves at fresh pin: **0.007709130433644313 WBNB / 3.922834367555793792 TRY** => **0.00196519 BNB/TRY** ($0.89331/TRY at BNB $454.5651 from Pancake USDT/WBNB pair `0x16b9a82891338f9bA80E2D6970FDDa79D1eb0daE`: 6,176,431.889 USDT / 13,587.564 WBNB). Fegex record price = 0.00140661 BNB/TRY = 71.6% of market.
- Bug path in deployed verified source (`FEGexV2`, source artifact in wave_56 recon): `BUY()` uses `inRecord.balance`/`outRecord.balance` (stored `_records`) in `calcSpotPrice`/`calcOutGivenIn`, charges 99/100 on input with `_swapFee=2e15` (0.2%), then resyncs records to `balanceOf(this) - _totalSupply`. `SELL()` uses `tokenAmountIn*98/100`, charges output fees `RPF=1000`, `FSS=25`, `PSS=500`, then requires `spotPriceAfter >= spotPriceBefore`, `tokenAmountIn <= bmul(inRecord.balance, MAX_SELL_RATIO)` (10%). `noContract()` requires `extcodehash(msg.sender)==0` or whitelist, so contracts must act from a constructor (proven in fork).
- Fresh fork at block 142304660 (command in `evidence/fresh_fork.log`):
  - Direction A (dossier): deploy constructor with 0.0002 BNB -> Pancake buy TRY -> SELL loop of 9% chunks. **First SELL reverts `ERR_MATH_APPROX`** (`evidence/sell_revert_trace.log`): after the SELL updates records to actual balances, `spotPriceAfter` is marginally below `spotPriceBefore` because the resynced free fBNB (1.16430e15) is above the stale stored record (0.99581e15) by more than the trade moves it. The 0.0002 BNB is not returned: attacker delta **-0.0002 BNB (-$0.09091)**. Before that revert, the trade is already uneconomic: buying TRY at 0.0019652 BNB/TRY and selling at the pool's ~0.0014066 is ~28.4% below market before 2% TRY transfer fee + 1% fees.
  - Direction B (reverse): deploy constructor calling `BUY(TRY)` then selling all TRY on PancakeSwap. Grid search over 0.00001..0.00044 BNB (pristine state): best input 0.00015 BNB, best gross delta **+19,202,048,166,693 wei = 0.000019202048 BNB = $0.00873** (`evidence/fresh_fork_multi.log`). Multi-call splits (N=1..6, each 0.00005..0.0006 BNB) did not beat single buy.
- Difference table:

| Item | Dossier (block 142184222) | Live (block 142304660) | Difference / impact |
|---|---|---|---|
| P_bc26 code size/hash | 24,558 B / `0x9698...8c34` | same | unchanged |
| `recordToken` / `recordWrap` | 707951832946855948 / 995814709563578 | same | records stale but unchanged |
| actual fBNB free | 1,164,188,037,662,302 wei | 1,164,303,157,492,109 wei | +115,119,829,807 wei; tips SELL `spotPriceAfter` check to revert |
| Pancake TRY/WBNB reserves | 0.004296 WBNB / 7.018423 TRY | 0.007709 WBNB / 3.922834 TRY | TRY price 0.0006121 -> 0.0019652 BNB (+221%); SELL direction dead |
| Dossier gross/net | +0.000114073 BNB / net +0.000054073 BNB ($0.0248) | direction A reverts; reverse max gross $0.00873, net -$0.00401 | dossier stale and already < $5 |
| Gas price | 50,000,000 wei | 50,000,000 wei (baseFee 0) | unchanged |
| BNB/USD | $459.01 | $454.5651 | -1.0% |

**Dossier claim found wrong:** the dossier's statement that the SELL arb remains callable/positive at pinned state is superseded by the fresh pin; the external TRY market moved 3.21x and the first SELL now reverts. The dossier also labeled a net of ~$0.025 as `executable_now` although the campaign GO bar requires >= $5 net.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> BSC gas token (BNB)**: live Relay quote (`https://api.relay.link/quote`, saved raw in `evidence/bridge_quotes.json`): 0.001 ETH -> **0.003323296191495527 BNB**, totalImpact **-$0.030084** (relayer 0.0000170911 ETH = $0.02634 + gas $0.00568), ~1 s; 0.01 ETH -> 0.033644848126775155 BNB, impact -$0.113549, ~1 s. Native BNB is the BSC gas token. Fallbacks: Stargate V2/LayerZero or CEX (Binance/OKX) BNB withdrawal; CEX has KYC/withdrawal minimum and is slower.
- **BSC -> ETH**: Relay 0.0001 BNB -> **0.000013534463094712 ETH**, totalImpact **-$0.024612** (~54% on $0.0455 input; fixed fee dominates), ~4 s. Fallback: CEX/binance or cross-chain swap. For the dust profit ($0.0087 gross), the fixed repatriation fee alone exceeds gross.
- **Net repatriated value**: negative. A roundtrip starting from ETH costs >= ~$0.030 (in) + >= ~$0.025 (out) = >= ~$0.055 in bridge fees, dwarfing the $0.0087 max gross and even the $0.00017 on-chain gas/principal. Min bridge input quote 0.001 ETH ($1.5416) mostly returns as 0.003323 BNB, but fixed fees exceed any edge.

## 3. Private mempool / front-running

- BSC has a public mempool. Exact private route: **bloXroute Protect RPC `https://bsc.rpc.blxrbdn.com`** (live `eth_chainId` verified = 56) as `RPC_URL`; alternative bloXroute Cloud API `bsc_private_tx` at `https://api.blxrbdn.com` (Authorization from env; paid/dedicated) or another protected BSC RPC/validator.
- Copycat analysis: a searcher sees the constructor `BUY(address,uint256)` targeting P_bc26 and can copy/race the same stale pool; because BUY is single-shot and state-clearing (records resync after trade), only one arb captures the residual. Worst-case loss from being front-run is gas + bridged input (~$0.08-$0.13); max stealable edge is $0.0087 gross (< gas). No positive value to protect; still use private submission for any demo tx.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (BNB/WBNB)**: Live lenders at block 142304660: Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` (runtime code verified, `FLASHLOAN_PREMIUM_TOTAL()=5` bps), aWBNB `0x9b00a09492a626678e5a3009982191586c444df9` holds **124,921.077596402567545822 WBNB**; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **0.000435286748097377 WBNB** and 6.337938839667689949 native BNB. Required input is 0.00015 BNB/WBNB; Aave could lend it with fee 5 bps = 0.0000000075 WBNB ($0.0000034), repayment 0.0001500075 WBNB after unwrap/rewrap. However: (a) a flashloan receiver contract cannot call `BUY` directly because `noContract` rejects contract callers; only a constructor (child contract) or whitelisted contract could, adding deployment gas (~200k+); (b) gross is $0.00873 < current gas $0.0127 and < bridge cost; the fee and callback gas make net worse. Feasible to borrow, but **not useful for positive net**.
2. **Acquisition-only flashloan**: Borrow 0.00015 WBNB on Aave (5 bps), unwrap to BNB, deploy child constructor to BUY TRY and swap to ETH, wrap proceeds and repay 0.0001500075 WBNB. Same economics as (1): gross $0.00873, fee $0.0000034, gas > gross, bridge out > gross; net negative.
3. **LP/receipt/PT token flashloan**: The only external token is TRY (no receipt/PT/LP wrapper used by the path); the path requires BNB for BUY, not LP tokens. No LP token flashloan helps. Not applicable (N/A) because the binding asset is native BNB/TRY-acquisition, and capital is dust.
4. **Flashloan + collateralized loop**: No loop exists; the stale free reserve is one-shot and bounded by 0.70795 TRY + 0.0011643 fBNB ($1.1617 total). Collateralized borrowing of $0.081 at any APY adds cost with no scalable edge.
5. **Cross-chain/non-atomic variant**: The arb is single-chain atomic; cross-chain funding (Relay 0.001 ETH -> 0.003323 BNB) costs $0.030 and adds latency; non-atomic EOA path is 3 txs (BUY, approve, swap) with ~63k extra intrinsic gas. No cross-chain version improves economics.
6. **Final determination: unnecessary (capital is dust)**. On-chain capital is 0.00015 BNB input + ~0.000028 BNB gas = **$0.0809** (<< $500); flashloan fee would be $0.0000034 and cannot turn the negative trade positive. `flashloan_feasible=false` (technically borrowable but not usable for net-positive execution); provider detail recorded in verdict.json.

## 5. Minimum capital and loopability

- All-in minimum on BSC for the best current reverse path: 0.00015 BNB principal ($0.06818) + gas 560,425 x 50,000,000 wei = 0.000028021 BNB ($0.01274) = **0.000178021 BNB = $0.08092**; comfortably under the $500 wallet budget. If funding from an empty BSC wallet via Relay, the live minimum quote 0.001 ETH = $1.5416 yields 0.003323 BNB (mostly recoverable) plus ~$0.030 fee; still under $500 but fixed cost exceeds any profit.
- Loopability: **not loopable**. The stale reserve is not a time-accruing stream; each BUY/SELL resyncs `_records` to actual balances and consumes free TRY (0.70795) / free fBNB (0.0011643). Even if you repeated until all free reserves were drained (and ignored curve/fees), the absolute upper bound is **$1.1617** (free TRY at market $0.6324 + free fBNB $0.5293), below $5. In practice a single optimal trade yields $0.00873 gross and is gas-negative; no number of loops reaches $5. Stop condition: none viable.

## 6. Maximum profit and siblings

- Optimized size at fresh pin: reverse BUY path best at 0.00015 BNB input, gross **$0.00873**, net **-$0.00401** after estimated 560,425 gas at 50,000,000 wei; break-even gas price is 35,997,653 wei (0.036 gwei) excluding intrinsic gas (current 50,000,000 wei). At 0 gas gross is still $0.00873. Dossier direction A reverts; if forced loss is -$0.0909.
- Caps: free-reserve value $1.1617; gas; 2% TRY transfer fee + 1% Fegex fee; Pancake TRY/WBNB pair depth only 0.007709 WBNB / 3.9228 TRY (selling >0.1 TRY moves price sharply); bridge fixed fees.
- Siblings (full data in `evidence/siblings_live.json`, fresh pins BSC 142304660 / ETH 26740880, ETH fork log `evidence/siblings_eth_fork.log`):

| Target | Chain | Address | TVL / free reserve | Estimated extractable | Status / evidence |
|---|---|---|---:|---|---|
| P_bc26 (primary) | BSC | `0xbc26Fac...430D` | free TRY 0.708 ($0.632) + free fBNB 0.001164 ($0.529) | gross max $0.0087 (reverse); SELL reverts | live, dust |
| P_314e FEG/fBNB | BSC | `0x314edd...9940` | free fBNB 0.002520 ($1.145) + free FEG 23.08e18 raw ($0.812); native 0.002795 BNB stuck | dossier fork gross 0.000058 BNB ($0.026) pre-gas; bound <$2 | live; codehash unchanged; no >$5 path |
| P_baa FEG/fUSDT | BSC | `0xbAa663...eede` | actualWrap 79.04 fUSDT < s2 233.17 -> insolvent | $0 (SELL underflow/reverts; no withdraw path) | bricked wrapper accounting |
| P_1a3e RICH/fBNB | BSC | `0x1A3ED2...106F` | free fBNB 0.0001669 ($0.076) | <= $0.076 | live, small |
| P_8974 FEG/f$GOLD | BSC | `0x897429...e81d` | free f$GOLD 1.707 (~$0.00009) + free FEG (~$0.021) | <= $0.03 | live, low value |
| P_f1e47 FEG/fETH | ETH | `0xf1E471...989e` | free fETH 0.0020997 ETH ($3.237); native 0.331191 ETH stuck; free FEG $2.05 | fresh fork SellFegArb gross 0.00005514 ETH ($0.085) at 0.0003 ETH, gas ~$0.074 -> ~$0.011 pre-bridge; bound $3.24 | live; stuck native unsweepable; <$5 |
| P_a404 TRY/fETH | ETH | `0xa40462...8f7a` | free fETH 0.1101 ETH ($169.7), free TRY 428.38 | $0: fresh fork BuyTryArb negative at every size 0.00001..0.05 ETH; 0.1 ETH reverts MAX_IN_RATIO; 2% TRY fee + spread | live; non-extractable |
| P_42fdd INU/fETH | ETH | `0x42fDd0...Bb49` | free fETH 0.07529 ETH ($116), free INU 137,610 | ~$0.004 (only 4.864 INU on sole DEX pair `0xAE0F...5b3` with 1.001e-10 WETH; no other INU market) | live; token side inaccessible |
| P_dc802 FEG/fETH | ETH | `0xdC8028...ACfF` | free fETH 0.00002658 ETH ($0.041) | <= $0.041 | live, tiny |

- Overlap/duplicate check: `pocs/INDEX.csv` (416 rows) contains only EX-402 for Fegex; grep across all existing EX-01..EX-223/other reports found no prior report for target `0xbc26Fac...430D` or FEGexV2. No overlap with EX-400/401 (EX-51 Keys family) or EX-371/EX-150.

## 7. Timing, locks and maturity

- No time gate: the stale state is live now at block 142304660, setters/buy are permissionless, no lock or epoch. The execution path is immediate (single constructor tx or 3 EOA txs), but no profitable execution exists at current state.
- Because TRY/WBNB pair price is external and moves, the direction can flip; at current state it is already unprofitable/reverting. Re-check external pair before any attempt; no dated maturity.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert/hidden guard/upgrade) | H | M | Fresh fork + codehash/size/record check; SELL currently reverts ERR_MATH_APPROX; constructor only bypass for BUY | H — path reverts at fresh pin |
| Market (TRY repriced/depeg, pool state moves) | H | H | Live reserves/records checked; TRY repriced 3.21x; re-check before any tx; no trade if gross < gas | H — dust and stale quote |
| Execution (gas/RPC/nonce/key) | M | L | Dry-run default, env-only key, atomic CREATE, gas cap 650k, preflight abort conditions | L |
| MEV/front-running (copycat races stale pool) | M | L | Use bloXroute Protect `https://bsc.rpc.blxrbdn.com`/bsc_private_tx; edge < gas so theft value bounded by gas | L |
| Bridge (fee/delay/wrapped asset) | H | M | Relay 0.001 ETH quote $0.030 fee + 0.0001 BNB return quote $0.0246; fallback Stargate/CEX; fees > gross | H — economically blocked |
| Regulatory/legal (sanctions/terms) | L | L | Ordinary DEX interaction; no KYC contract gate; comply local law/ToS | L |
| Counterparty/admin (controller/poolOwner/whitelist) | M | M | `noContract`, `saveLostTokens` controller-only, `setController` controller-only; immutable bytecode; no pause found; preflight state | L |
| Token behavior (TRY 2% fee-on-transfer, 18 dec) | H | M | Fork-tested exact fee; router `SupportingFeeOnTransferTokens`; fee eats spread | M |
| Accounting false positive (stored record vs actual) | H | H | Reconciled stored vs actual free balances; confirmed +1.151e11 drift causes SELL revert; no record extrapolation | H — dossier corrected |

- **Worst-case loss** (not upside): reverse demo deployment with 0.00015 BNB + gas + bridge = ~$0.081 on-chain + ~$0.030 ETH->BSC bridge fee (+ maybe $0.025 return) ≈ **$0.11-$0.14**; dossier direction A forces loss of 0.0002 BNB ($0.091) before gas/bridge (~$0.15 total). No funds locked beyond the tx; contract self-destructs? no, residual TRY in helper none for reverse path (sold atomically); direction A leaves TRY stuck in helper worth ~$0.04.

## 9. Execution package

- Files: `broadcast/script/FegexPbc26Demo.s.sol` (preflight + `Pbc26ReverseArb` constructor helper + guarded broadcast), `broadcast/foundry.toml` (solc 0.8.23, no libs), `broadcast/run.sh` (preflight + dry-run default), `broadcast/submit.sh` (explicit-confirm gate), `broadcast/tx_unsigned.json` (compiled CREATE initcode + constructor args and EOA 3-step unsigned calldata; not signed), `broadcast/README.md`, `evidence/broadcast_dryrun.log`.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-402-fegex-pbc26-try-reserve-arb/broadcast
  export RPC_URL="https://bsc-rpc.publicnode.com"   # public preflight; private bloXroute for broadcast
  bash run.sh                                        # dry-run simulation only
  # demo only after reading report:
  export PRIVATE_KEY="<env>"                         # never commit/echo
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX402_NO_GO bash submit.sh
  ```
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `INPUT_WEI` (default 150000000000000, capped 500000000000000), `BENEFICIARY`.
- Preflight checks: chain id 56; pool code size 24,558; codehash `0x9698...8c34`; `Token()==TRY`; `Wrap()==fBNB`; `getBalance(TRY)==707951832946855948`; `getBalance(fBNB)==995814709563578`. Abort if any fail, chain wrong, input out of bounds, confirm phrase wrong, or key missing for broadcast.
- Expected dry-run output in `evidence/broadcast_dryrun.log`: `Preflight OK: chain=56 pool=0xbc26...430D size=24558 codehash=0x9698...8c34 recTRY=707951832946855948 recfBNB=995814709563578 actualTRY=9358110044842606818 actualfBNB=3162917538076604401 gasPriceWei=50000000` then `DRY_RUN: preflight OK... VERDICT NO-GO: dust < $5.`
- Private-mempool submission: set `RPC_URL=https://bsc.rpc.blxrbdn.com` (bloXroute Protect, chain 56) or use `bsc_private_tx` Cloud API with Authorization from env.
- Rollback/exit: atomic CREATE; if revert, no state change and only gas spent; if successful, all TRY sold to beneficiary in constructor, no residual; worst-case loss bounded above (~$0.11). Do not broadcast for profit.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**. Decisive verified blockers: (1) fresh fork at block 142304660 shows dossier SELL direction reverts `ERR_MATH_APPROX` and loses its 0.0002 BNB input because TRY repriced 3.21x and actual fBNB free drifted above record; (2) best alternative reverse path max gross is **$0.00873**, below execution gas (~$0.0127 incl intrinsic) at live 50,000,000 wei, and **< $5 even at zero gas**; (3) absolute free-reserve upper bound in the pool is **$1.1617 < $5**; (4) cross-chain funding/repatriation fixed fees ≥ ~$0.055 exceed gross; (5) no loop/time-accrual exists. What would flip: external TRY price falling below ~0.0009 BNB/TRY while records remain stale so SELL pays net > gas, or free reserve growing/being mispriced enough for total net > $5 and bridge fees — none present at pin. Residual caveat: P_314e sibling was not fresh-forked (bound <$2 by fresh balances); bridge quotes are off-chain Relay API reads (execution route risk); block explorer/off-chain frontend not audited.

## 11. Evidence index

- `evidence/raw_rpc_reads.json` — raw JSON-RPC calls/responses at BSC block 142304660 (`eth_chainId`, `eth_getBlockByNumber`, `eth_getCode`, `eth_getBalance`, `eth_getStorageAt` not used here, `eth_call` for all pool/token/lender reads).
- `evidence/live_state.json` — parsed live state, codehashes/sizes, free reserves, prices, gas, lenders, dossier comparison.
- `evidence/fresh_fork.log` — fresh fork at block 142304660: direction A delta -0.0002 BNB (SELL revert), direction B grid max +0.00002798 BNB on post-dirA state; `fresh_fork_multi.log` pristine grid max +0.00001920 BNB.
- `evidence/sell_revert_trace.log` — full `-vvvv` trace showing SELL reverts with `ERR_MATH_APPROX` after record resync.
- `evidence/siblings_live.json`, `evidence/siblings_eth_fork.log` — all 9 FEGexV2 pools fresh state, external pairs, fork test of P_f1e47/P_a404/INU, overlap check.
- `evidence/calculations.json` + `evidence/calculations.md` — exact arithmetic at current state, gas/bridge all-in math, free-reserve bound.
- `evidence/bridge_quotes.json` — raw live Relay quotes ETH->BSC and BSC->ETH.
- `evidence/negative_controls.json` — source checks, noContract/native stuck, bricked P_baa, dossier errors.
- `evidence/broadcast_dryrun.log` — dry-run of `broadcast/` at fresh state; no tx sent.
- **UNVERIFIED:** P_314e/P_1a3e/P_8974 exact max arb not additionally fork-tested (upper bounds from live balances prove <$5; dossier fork notes P_314e ~$0.026); P_baa SELL revert taken from dossier fork + live insolvency arithmetic (not re-forked); external Relay quote is an API quote, not an on-chain execution; file-level Sourcify/Etherscan verification of TRY token not re-run (bytecode hash matched dossier).
