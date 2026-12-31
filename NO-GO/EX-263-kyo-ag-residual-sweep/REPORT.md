# EX-263 — Kyo Ag residual token sweep via `Router.swap` arbitrary logic — Robinhood Chain / siblings

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (economics/dust blocker) · **State checked at:** 2026-12-30T03:15:25Z / Robinhood block 149511764 (hash `0x90c7f0aae5030593b5046fcac53e397baa6d85a016bfc5c49825b45f3569818b`)
**Dossier:** `extractables/executable_now/EX-263-kyo-ag-residual-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Kyo Ag's Robinhood Router `0xf9f3...afb4` still accepts an arbitrary caller-supplied SwapLogic and program; restricted SwapLogic `0x327e...36a2` trusts `msg.sender == Router`, and opcode `0x00` treats its pre-existing token balance as current-call gain. A single permissionless call still sweeps all 8 residual tokens to any caller (fresh fork test PASS at block 149494166; fresh live state at 149511764 identical).
- The residuals are **dust scam/airdrop tokens**: live fresh DexScreener marks (deepest pools) total **$0.053455** (`0x51Ba`, `0x15b3`, `0xa39d` unpriced; `0x7D5A` negligible; `0x0EF3` now has a deep pool at $0.001594). Even using the most optimistic observed pool price (alt `0x0EF3` $0.003027) gross is only **$0.079249**.
- Fresh sweep gas is **440,474** gas (not dossier's 67,457), cost ~**$0.01363** at pin gas price 20,090,000 wei; four sell txs (~800k gas) ~**$0.02476**. On-chain net before bridge is at most **$0.0150** (deep marks) / **$0.0408** (max-pool upper bound). Including Ethereum-treasury funding/repatriation (Across minDeposit/L1 gas) all-in net is **-$0.0209**.
- Gross value is ~63× (deep) to ~94× (max) below the **$5** floor; token exits may even be unsellable. **NO-GO — no_go.** No loop/time-accrual: balances unchanged over 4 days; 13 post-pin stock-token flows through the logic all ended at 0 balance.
- Sibling chains re-checked: HyperEVM 1 LILLY ($0.000417) vs gas $0.001085 (net -$0.000667); Soneium RSNC non-transferable + legacy2 ETH dust 379,335,133,903 wei (~$0.00058) < gas; Elysium/Monad/RISE native ETH = 0.

## 1. Dossier re-derivation against live state

**Protocol/chain:** Kyo Ag DEX/meta-aggregator, primary live value on **Robinhood Chain (chain id 4663)**, plus HyperEVM (999), Soneium (1868), Monad (143), RISE (4153), Elysium (99901).

**Fresh pins / live reads:** Robinhood live state reads at block **149511764**, hash `0x90c7f0aae5030593b5046fcac53e397baa6d85a016bfc5c49825b45f3569818b`, timestamp `1798600525` (`evidence/live_state_raw.json`, `evidence/block_pin_robinhood_149511764.json`). Robinhood RPC prunes historical state quickly; the fork PoC was separately PASSed at block `149494166` (hash `0xb73fe7e1...d27d7`, `evidence/fork_poc_robinhood_fresh.log`), and all 8 balances at 149511764 are identical to that block and to dossier pin 147908327.

**Deployed code / custody at fresh pin:**

| |
|---|
| Router `0xF9F3E372fC38260034a5811b41F831f1e052Afb4`: 3,811 B, codehash `0x7e1355c602aae6821f5f65bf24b1b20c1449ea33908ad7b5def26855c8ac0337`, owner `0x14F6c627d2Ed9fa9985BE5c3fd72e5Df900d4255`, ETH 0. |
| SwapLogic `0x327E6a9C4dcFD787a4238F3D605555bfF54C36a2`: 24,116 B, codehash `0xd03efeb472e34064a565ea57cb4756a9b7a5b75eb1b833be50e87d617f61b416`, ETH 0. |

| Residual token | Symbol | Raw balance at logic | Tokens | Fresh price (deep pool) | Gross USD |
|---|---|---:|---:|---:|---:|
| `0x51Ba8B360feE0C88bbe4fA613aA07A85086dab28` | USDG | 4,000,000,000,000,000,000,000,000 | 4,000,000 | no pair | $0 |
| `0x7D5AfaBD12a30eC1e213BBcEfaCeD2ffbdE56948` | USDG | 2,000,000,000,000,000,000,000,000 | 2,000,000 | 3.395e-21 | ~$0 |
| `0xEf1645a18673B5e5374377ea28a784452b4DaC70` | USDG | 30,000,000,000,000,000,000,000 | 30,000 | $0.0000004708 | $0.014124 |
| `0x15b36A51a52aFEDa7c82cE81C67B2f930F9e9130` | USDG | 20,000,000,000,000,000,000 | 20 | no pair | $0 |
| `0x0EF3fcCbC4C73BE8BB14411cFe801df141e309C0` | USDG | 18,000,000,000,000,000,000 | 18 | $0.001594 (pool $1.196M) | $0.028692 |
| `0xa39d86CE85CaE7549dA7c8f9A59FC6D7148C7eFb` | USDG | 15,000,000,000,000,000,000 | 15 | no pair | $0 |
| `0xDFbB3961e4fb060eCE169811d8881591D6A9a5aE` | SHAREHOLDER | 1,000,000,000,000,000,000 | 1 | $0.001463 | $0.001463 |
| `0xA1e87F506118AD30D6A35102C6C1226A4830Dd52` | USDG | 1,000,000,000,000,000,000 | 1 | $0.009176 | $0.009176 |
| **Total (deep marks)** | | | | | **$0.053455** |
| **Max-pool upper bound** (`0x0EF3` at $0.003027) | | | | | **$0.079249** |

**Bug path in deployed code:** `Router.swap(ISwapLogic logic, Asset srcToken, Asset dstToken, uint256 maxAmountIn, uint256 minAmountOut, bytes program)` validates neither `logic` nor `program`; it calls `logic.swap(msg.sender, program)`, so `msg.sender` is the Router. Restricted SwapLogic's `UnauthorizedCaller` guard on `swap` only checks `msg.sender == ROUTER`, so any caller reaches it through the Router. Opcode `0x00` computes `_recordGain(token, token.balanceOf(address(this)) - _balance(token))`; transient `_balance` starts at 0 each tx, so it records the full pre-existing balance as gain, then `_transferBalances(recipient)` transfers all 8 tokens to the caller. Caller passes `maxAmountIn=0`, `minAmountOut=0`, native `srcToken`, program = `concat(0x00 || token_i)` for 8 tokens.

**Fresh proof:** `test_fresh_robinhood_sweep` at block 149494166 PASS (`evidence/fork_poc_robinhood_fresh.log`): after call, attacker `0x...bEEF` holds exact 8 balances (sum raw 6,030,055,000,000,000,000,000,000), logic balances all 0, `amountIn=0`, `amountOut=4e24`. Gas internal in forge test 445,685; `cast estimate` 440,474 (dossier's 67,457 is understated ~6.5×).

**Dossier differences:** (1) dossier gross $0.02590 missed `0x0EF3` pool; fresh gross $0.053455 (max $0.079249); (2) dossier sweep gas 67,457 -> fresh 440,474 (6.5×); (3) dossier net $0.0094 ignored all-in bridge/funding, L1 fee, and omitted one priced token; fresh on-chain net before bridge ~$0.0150 (deep) / ~$0.0408 (max), all-in from ETH **-$0.0209**. State/code unchanged; 8 residual balances unchanged. Full table in `evidence/dossier_reconciliation.md`. Also minor harness note: `KyoAgFork.t.sol` labels `0x36af...75d0` as `SN_OLD_LOGIC`; that address is actually the RISE Router, used only in a no-op fuzz test. Not verdict-relevant.

## 2. Cross-chain funding and repatriation (ETH treasury)

Robinhood Chain is an Arbitrum Orbit L3 settling to Ethereum (parent chain id 1; chain id 4663; native gas ETH). Contracts per Robinhood docs: bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, sequencerInbox `0xBd0D173EEb87D57A09521c24388a12789F33ba96`, outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, rollup `0x23A19d23e89166adedbDcB432518AB01e4272D94`.

- **ETH -> Robinhood:** Across intent bridge live quote (`evidence/bridge_quotes_robinhood.json`, quoteBlock 26740240): deposit **0.00033 ETH** on Ethereum -> **0.000325393287 ETH** on Robinhood (fee 0.000004606713 ETH ≈ $0.0071; minDeposit ~0.000323-0.000325 ETH; ~seconds). Larger 0.01 ETH quote: 0.01 -> 0.009994728 ETH (fee 0.000005272 ETH). Fallback: Arbitrum canonical bridge/portal (~10 min deposit; L1 gas only).
- **Robinhood -> Ethereum:** Across live quote: **0.000338 ETH -> 0.000330022 ETH** on Ethereum (fee 0.000007978 ETH ≈ $0.0123; seconds). Fallback: canonical Arbitrum withdrawal ~7-day challenge then L1 claim (not economic at dust size; strong maturity penalty).
- **Gas-token acquisition:** Native ETH is gas on Robinhood; funding route includes ETH. L1 funding tx gas ~200,000 at live 53,665,779 wei = 0.000010733 ETH (~$0.0165).
- **Net repatriated value:** Start from treasury spend 0.00033 + 0.000010733 = **0.000340733 ETH ($0.5249)**. On Robinhood receive 0.000325393 ETH; add token sale proceeds (at most $0.053455 = 0.00003470 ETH), subtract sweep gas 0.00000885 ETH and 4 sells ~0.00001607 ETH; end ≈ 0.00033517 ETH; bridge back less ~0.00000798 fee -> ~0.00032717 ETH = **$0.5041**; **all-in net ≈ -$0.0209**. At max-pool upper bound $0.07925, all-in net still only ~+$0.004 at best, before L1 data fee/sell slippage; far below $5. If the 4 spam tokens are unsellable, realizable value is $0 and net loss is ~$0.53 (unless funds kept on Robinhood).

## 3. Private mempool / front-running

Robinhood Chain is an Arbitrum Orbit chain with a single Robinhood-operated sequencer and **no public peer-to-peer mempool**; transactions go to the sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`) or your own node. There is no documented third-party private relay/Flashbots for Robinhood Chain. Mitigation: submit directly to the sequencer/own node (no txpool-exposing provider), single atomic call, no value sent (`msg.value=0`), `maxAmountIn=0`/`minAmountOut=0`, gas price competitive (20.09 gwei at pin). Copycat analysis: a copycat who sees the tx and races can sweep the same $0.05 dust first; our call then returns `amountOut=0`/reverts harmlessly; max loss is gas (~$0.014) and no principal is at risk. Because economics are NO-GO, do not broadcast.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** NOT APPLICABLE / UNNECESSARY — the exploit requires **zero principal**: `maxAmountIn=0`, native `srcToken`, `msg.value=0`; it only requires ~0.00000885 ETH (~$0.0136) of gas. There is no borrowed asset to repay. Even if one wanted gas via flashloan, it would add a lender/callback and repayment overhead without benefit; no chain-native flashloan lender is needed. (For completeness, no capital is locked and no acquisition is required.)
2. **Acquisition-only flashloan:** NOT APPLICABLE — no token/position is acquired; residual tokens are received for free, and the 8 tokens are the output, not an input.
3. **LP/receipt/PT token flashloan:** NOT APPLICABLE — no LP/receipt/PT token exists in the path or is needed; the exploit uses Router.swap with arbitrary logic and opcode 0x00.
4. **Flashloan + collateralized loop:** NOT APPLICABLE — zero collateral/leverage; no lender/loop exists relevant to sweeping residuals.
5. **Cross-chain / non-atomic variant:** NOT NEEDED — the sweep is single-transaction atomic on Robinhood; no multi-block epoch/victim/bridge dependency. Cross-chain siblings are independent one-shot sweeps (HyperEVM etc.), not funding routes.
6. **Final determination: UNNECESSARY (capital is $0 principal; gas-only, dust economics).** `flashloan_feasible=false` in verdict because no flashloan is needed or meaningfully feasible/required for a zero-principal call; `flashloan_fee_usd=0`. Flashloan is not the blocker; the blocker is realized value $0.053 max.

## 5. Minimum capital and loopability

- **All-in minimum capital:** In-chain gas-only ~0.000009 ETH (~$0.014) if the EOA already holds Robinhood ETH; from Ethereum treasury, Across minDeposit 0.00033 ETH + L1 gas 0.000010733 ETH = **$0.5249** spent, of which ~$0.50 remains as ETH principal and ~$0.021 is lost after round-trip if tokens sell at deep marks. Fits $500 but is uneconomic.
- **Loopability:** **Not loopable / no time-accruing stream**. One sweep empties the 8 residual tokens to 0; no epoch/farm/staking/reward/referral mechanism exists. Post-pin incoming transfer scan (52 chunks of 29,999 blocks, 147,908,327..149,511,764) found 13 stock-token contracts sending Transfer events to logic (GOOGL, SPY, WETH, TSLA, MSTR, GLD, SPCX, xAERO, cbBTC, CRCL, NVDA, ANT, USDG), but **all 13 current balances are 0** — they are normal swap-flow intermediates, not retained residuals. The original 8 balances are unchanged over ~4 days; cumulative observed profit remains $0.053 gross. If unsolicited spam tokens arrive later, a monitoring loop could sweep them, but zero accrual rate has been observed and any future value is speculative; the earliest cumulative net reaching $5 cannot be dated from on-chain evidence. `loopable=false`, `loops=0`.
- **Break-even/stop condition:** Stop if monitoring shows total marked value >= $5 (or a real liquid token residual); do not spend gas/bridge for <$5 dust. Binding constraint = token market value/exit liquidity, not capital or time.

## 6. Maximum profit and siblings

- **Optimized size vs live liquidity:** The entire residual set is the maximum; sweeping does not have a size parameter. Gross at deepest live pools = **$0.053455**; optimistic max-pool = **$0.079249**. On-chain net after sweep + 4 sells = $0.0150 (deep) / $0.0408 (max); after funding/repatriation = -$0.0209 (deep) / ~+$0.004 (max before L1 data fee/slippage). Value is capped by hopelessly thin/zero-liquidity spam tokens; no size optimization can reach $5.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Robinhood current SwapLogic (primary) | Robinhood 4663 | `0x327e6a9c...c36a2` / Router `0xf9f3e372...afb4` | 8 tokens, $0.0535 deep / $0.0792 max | $0.015 on-chain; -$0.021 all-in | Live, fork PASS; `evidence/live_state_raw.json`, `fork_poc_robinhood_fresh.log` |
| HyperEVM current SwapLogic | HyperEVM 999 | `0x42a21323...b046c` / Router `0x463E17...66b80` at block 55249077 | 1 LILLY (1,000,000 raw 6-dec) = $0.000417 | **-$0.000667** (gas 138,558 @120M wei = $0.001085) | Live, codehash match, net negative; `evidence/siblings_chains_raw.json` |
| Soneium legacy logic | Soneium 1868 | `0xB3f8F672...c9c3C0` at block 32732941 | 13,559 RSNC (0-dec) | $0 | `transfer` from logic reverts `Non-transferable`; RSNC `0x4183...cb33` |
| Soneium legacy2 Router dust | Soneium 1868 | `0xf4087AFf...10712` | 379,335,133,903 wei ETH (~$0.00058) | $0 | Dust < gas (> $0.001); codehash `0x062ed3...`; not profitable |
| Elysium logic / Router | Elysium 99901 | `0x315944ed...83ee` / `0xbffa...4e72` | 0 ETH at pin; dossier says 2 spam tokens transfer-revert | $0 | Live codehash/codesize match, ETH 0; token balances UNVERIFIED (explorer Cloudflare) |
| Monad / RISE Router+Logic | Monad 143 / RISE 4153 | `0x852a...e34e`/`0xbea1...d930`; `0x36af...75d0`/`0xf8a7...b49` | 0 ETH each at live blocks | $0 | Live codehash match clusters; zero native balances |
| Other Soneium secondary deployer logics (67) | Soneium | deployer `0x0AB8...1F87` | dossier sweep: all empty; not re-enumerated fresh | $0 | Dossier evidence `soneium_0ab8_logic_tokenlists.json`; no value expected |

- **What caps total:** token sellability/liquidity ($8.62, $5.68, $6.2 thin pools; deep $376k/$1.19M/$1.33M pools but spam tokens may be honeypots), sweep gas, bridge minimum/fees. **Overlap/duplicates:** `pocs/INDEX.csv` has only EX-263 for Kyo Ag; no prior EX-01..EX-223 report targets Kyo Ag or these addresses (grep found none). Same residual-sweep bug class appears in other aggregator dossiers (e.g., EX-232 Rubic, EX-236 SuperBoring, EX-240 Swing, etc.) but different protocols/contracts/chains; not duplicates. We create no GO.

## 7. Timing, locks and maturity

- **Gate:** none. Permissionless public Router call, immediate; no oracle/epoch/keeper/victim/owner action. Cannot be made to yield more by waiting; only unknown future airdrops (not observed over 4 days).
- **Locks/maturity:** none (`maturity_days=0`, `maturity_date=""`); tokens are immediately transferable (transfer from logic succeeded in fork). `minAmountOut=0`; atomic tx.
- **Dated calendar:** T0 = 2026-12-30T03:15:25Z pin; fund 0.00033 ETH via Across (~seconds) or canonical (~10 min); sweep in 1 tx (~440k gas); sell priced tokens via Robinhood Uniswap v4 pools; bridge back via Across (~seconds) or canonical withdrawal (~7 days). No lock; the only reason not to execute is economics.
- **Time-accrual analysis:** cumulative value is flat at $0.053 across dossier pin 147908327 (Dec 27) to fresh 149511764 (Dec 30); no stream, no break-even date ≥$5 computable. If new spam arrives, earliest >=$5 date is unknown and unsupported by observed data.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Router/Logic codehash or balances change, owner rescue/upgrade | L | M | Preflight checks chain 4663, router/logic codehashes, exact residual sum pinned; abort on change | Low; Router immutable (no proxy), owner rescue only router; logic has no owner |
| Smart contract: exploit reverts/no-op if logic already swept or program parsing changes | L | L | Fresh fork PASS; preflight sum>0; atomic call; max loss gas ~$0.014 | Low |
| Market/token: spam tokens are honeypots, fee-on-transfer, or unsellable; pool quotes vanish | H | M | Treat receipts as $0 until sold; upper bound gross $0.053-$0.079 already << $5; do not broadcast | High likelihood of zero exit; verdict NO-GO either way |
| Market: slippage/thin pool impact on tiny sells | M | L | Pools described in `dexscreener_prices_raw.json`; amounts tiny vs deep pools, but some pools $6-$8; simulated not executed | Low USD impact, high uncertainty on sellability |
| Execution: wrong chain/RPC/nonce, key handling, insufficient gas | L | L | Chain-id 4663, sender balance >=0.00005 ETH, dry-run, env-only key, --slow | Low |
| MEV/front-running: copycat races to sweep dust | M | L | Single sequencer/no public mempool; direct submission; atomic tx; no value sent; only gas at risk | Low |
| Bridge: Across quote expiry/minDeposit/fill failure, canonical 7-day challenge | M | L | Live quote saved; fallback canonical bridge/hold on Robinhood; tiny $0.50 exposure | Low; all-in already negative |
| Regulatory/legal: spam token characterization, sanctions/CEX if used | M | L | No CEX needed; read-only analysis + NO-GO; avoid sanctioned actors; tax review | Low at dust size |
| Counterparty/admin: Router owner `0x14F6...` can `rescueTokens` on Router only; logic immutable | L | L | Logic has no owner/rescue; residual holds in logic, not Router; preflight codehash | Low |
| Token behavior: ERC20 `transfer` reverts/blacklists | M | M | Fork test successfully transfers all 8; exit optional; if sell reverts, keep/ignore | Medium; value already dust |
| **Worst-case loss** | M | L | From Ethereum treasury: ~$0.53 round-trip if nothing sells (funding deposit remains as ETH on Robinhood if held, so recoverable minus fees); in-chain gas-only max loss ~$0.014; no borrowed funds/lock | Small |

## 9. Execution package

- `broadcast/src/KyoSweep.s.sol` — `KyoSweepScript` (`forge script` entrypoint; reads `PRIVATE_KEY` from env; checks Router/Logic codehashes; builds program for 8 tokens; calls `Router.swap`).
- `broadcast/test/KyoSweepFork.t.sol` — fork test asserting all 8 balances move to attacker and logic goes to 0.
- `broadcast/unsigned_tx.json` — exact unsigned call tx template (to Router, value 0, gas 500k, calldata 420 bytes, chain 4663).
- `broadcast/run.sh` — preflight + dry-run simulation only; abort conditions if codehash/balances changed or sender gas insufficient.
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES`, prints NO-GO warning, preflight + dry-run then `forge script --broadcast` via `PRIVATE_RPC_URL`.
- `broadcast/README.md` — exact commands, env vars (names only), addresses, explorer links, private-mempool/rollback notes.

**Exact commands:**
```bash
cd execution-campaign/reports/EX-263-kyo-ag-residual-sweep/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
export PRIVATE_KEY="<funded low-balance Robinhood EOA key>"
export FORK_BLOCK=149494166
./run.sh --dry-run
# For audit-reproducibility only (NO-GO economics):
CONFIRM_BROADCAST=YES ./submit.sh
```
Fork test: `forge test --fork-url "$RPC_URL" --fork-block-number 149494166 -vv` (PASS; no broadcast). Package compiled and test PASSed at latest (`forge build`, `forge test`), recorded in this pass.

**Expected output:** Router returns `(amountIn=0, amountOut=4000000000000000000000000)`; attacker receives all 8 balances; logic balances 0. Gas 440,474 (~$0.0136). Abort if residual sum != pinned `6030055000000000000000000` or codehash mismatch. **Private mempool:** none on Orbit; direct sequencer/own node; no value sent. **Rollback/exit:** single atomic tx; if revert/no-op only gas lost; if lands, sell priced tokens on Robinhood Uniswap v4 pools or leave unsold; bridge back via Across (quote 0.000338 -> 0.000330022 ETH) or canonical 7-day withdrawal; do not count unsold spam marks as cash.

## 10. Verdict and reasoning

**NO-GO / no_go / confidence HIGH for the economic blocker.** Decisive verified numbers: fresh live residual gross **$0.053455** deep-pool marks (optimistic max-pool upper bound **$0.079249**), fresh sweep gas **440,474** costing **$0.01363** at pin gas price, four-sell gas ~$0.02476, on-chain net **$0.0150** (deep) / **$0.0408** (max) before L1 fee and bridge; all-in from Ethereum treasury **-$0.0209** (deep) at live Across quotes 0.00033 ETH in / 0.000338 ETH out plus L1 funding gas. Both gross upper bound and every net figure are >60× below the **$5** floor; 3 of 8 tokens have no DEX pair and the priced ones are thin spam tokens with high unsellability risk. No loop/time-accrual: balances unchanged over 4 days; post-pin stock-token flows net to zero. Sibling chains HyperEVM/Soneium/Elysium/Monad/RISE are also dust, non-transferable, or gas-negative. What would flip the verdict: a new residual holding >=$5 of actually liquid/sellable tokens at a Kyo SwapLogic (or a new credible sellable pool/price making current holdings >=$5), with exit liquidity and all-in cost still <$5; none exists at the current pin. Residual caveats: individual spam-token sellability not fork-simulated; Elysium token enumeration UNVERIFIED; Robinhood historical state pruning required fresh pin + separate fork pin.

## 11. Evidence index

- `evidence/live_state_raw.json` — Robinhood fresh pin block, router/logic codehash/size/owner/ETH, all 8 token balances/symbols/decimals/totalSupply/code sizes, gas price.
- `evidence/block_pin_robinhood_149511764.json` and `evidence/block_pin_robinhood_149494166.json` — raw block headers.
- `evidence/post_pin_incoming_tokens.json` / `evidence/robinhood_incoming_transfer_scan.json` — post-dossier Transfer scan (13 token contracts, all current balances 0; 52 chunks).
- `evidence/dexscreener_prices_raw.json` — raw DexScreener responses for all 8 Robinhood tokens + HyperEVM LILLY.
- `evidence/siblings_chains_raw.json` — live reads for HyperEVM, Soneium, Elysium, Monad, RISE (balances, codehashes, gas, estimates, RSNC revert).
- `evidence/bridge_quotes_robinhood.json` — live Across quotes 1->4663 and 4663->1 (0.01 and tiny 0.00033/0.000338 amounts).
- `evidence/economics.json` — exact gross/net/gas/bridge arithmetic and dossier-claim comparison.
- `evidence/fork_poc_robinhood_fresh.log` — forge fork test at block 149494166: fresh sweep PASS; owner check PASS.
- `evidence/dossier_reconciliation.md`, `evidence/unverified.md` — dossier differences and UNVERIFIED items.
- **UNVERIFIED blockers:** none decisive for NO-GO; see `evidence/unverified.md` (individual spam-token sellability, Elysium token enumeration, Robinhood historical state pruning, L1 data fee receipt, bridge fill latency).
