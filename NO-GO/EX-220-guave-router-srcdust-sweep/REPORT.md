# EX-220 — Guave — Polygon/Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:22:00Z / Polygon block 99626327, Base block 74773568
**Dossier:** `extractables/executable_now/EX-220-guave-router-srcdust-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The `GuaveRouter.swap` full-balance `srcDust` bug is **real and live** at fresh pins: all five current routers still have byte-identical 3,553-byte runtime `0x57bba7…6257`; Polygon router block 99626327 and Base router block 74773568 still hold sweeps. Fork test at fresh pins PASS 4/4: Polygon 6/6 tokens swept, Base 13/22 valid-code tokens swept (9 tokens have invalid 1-byte `0xef` code and revert on `balanceOf`).
- **Expected net now (local, optimized) = $0.0308** vs dossier's “$0.0412 net” (dossier omitted gas and mis-scaled Polygon gas by 1,000×). Gross sweepable liquid value at pins is $0.041154 on Polygon; optimal subset (skip SANTA_P because gas $0.001857 > $0.001048 value) nets **$0.03070** after 280 gwei gas, tier fees and 0.3% swap fee/price impact. Base nets effectively $0 (best marginal SANTA +$0.000066; all other Base tokens lose more than the $0.009400 tier0 fee).
- **Repatriation kills it:** ETH→Polygon native Across route not enabled; USDC 1 USDC bridge costs $0.0051; Polygon→ETH Across quote for the actual $0.041154 returns HTTP 400 `AMOUNT_TOO_LOW`; official PoS claim gas > $0.04. ETH-treasury net ≈ $0. Total < $5 floor by >160×; **NO-GO**.
- Flashloan **unnecessary** (capital is dust: 0.16506 POL = $0.009285 operating gas for 5 optimal calls; Balancer V2 Vault 869,335 WPOL and Aave V3 28.3M WPOL verified live; Aave 5 bps on total = $0.0000046). All-in minimum capital from ETH treasury ≈ $0.0154 consumed ($1.01 if bridging the minimum accepted 1 USDC); << $500. Not loopable; one-time pot.

## 1. Dossier re-derivation against live state

- **Protocol/addresses:** GuaveRouter live at Ethereum/Polygon `0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6`, Base `0x94583743e729377367ccF6B7cC5a973A62be9e99`, Arbitrum `0x428cD277fa23a073D5F4Cc39FA95196DE64bDaF9`, Optimism `0x3D888DDeDE57C995690b789b818cC4C4823aAEab`. Code at fresh pins on all five = 3,553 B, keccak `0x57bba799f2a98383525bd02fd7ee3b96e9401a1a92ffe2b569055101f4a86257` (Sourcify exact_match `src/GuaveRouter.sol` solc 0.8.39 viaIR, unchanged).
- **Exact bug path in deployed code:** `evidence/GuaveRouter_deployed_source.sol` lines 81-123. `swap(router, srcToken, srcAmount, dstToken, tier, swapCalldata)` pulls `srcAmount` (`0` allowed), approves router `0`, calls whitelisted Kyber `0x6131…37b5` with attacker calldata `hex"8da5cb5b"` (`owner()` view, succeeds), computes `dstAmount = balanceOf(dstToken)-dstBefore = 0`, then `uint256 srcDust = IERC20(srcToken).balanceOf(address(this)); if (srcDust>0) safeTransfer(msg.sender, srcDust)` — the router's **full pre-existing balance**, not unspent input. No role/approval/signature/victim; only `nonReentrant`, `whitelistedRouters[router]`, and `msg.value >= tierFees[0]` (6,099,435,462,298 wei; tier 0). Owner rescue only.
- **Live state read (raw JSON `evidence/rpc_state.json`):** Router owner `0x1917…6698`, feeCollector `0xdfaa…9a74` (Polygon/ETH) / `0x0811…f867` (Base), tierCount=9, tierFees0=`6099435462298`, tierFees1=`603844110767521`, tierFees8=`609937446794357632`, whitelistedRouters(Kyber)=true, whitelistedRouters(OpenOcean `0x6352…4e64`)=true, router native=0, feeCollector native Polygon/Base balances recorded. Kyber runtime exists (18,652 B Polygon / 18,312 B Base). Pins: Polygon 99626327, Base 74773568, Ethereum 26702647, Arbitrum 536391472, Optimism 161273111; supplemental finance pins Polygon 99627652 / Base 74783509.
- **Still present/reachable?** Yes. No overwrite/upgrade; all token balances unchanged vs dossier pin (Polygon 6 tokens; Base main tokens unchanged). `evidence/guave_fork_test.log` at fresh pins: 4/4 tests PASS (Polygon 6/6, Base 13/13 valid-code; 9 invalid-code skipped/reverted; negative controls 5). No pause/guard/new whitelist issue.
- **Dossier vs live differences:**

| Claim | Dossier | Live fresh observation | Reconciliation |
|---|---|---|---|
| Polygon gross/net | EVAA/BEAT/GENESIS/AI/SUT/SANTA ~$0.0412 gross, “net ≈ $0.0412” | 6 balances unchanged at block 99626327; gross $0.041154; gas 117,833–117,884 @280 gwei = 0.0330064 POL = $0.0018569/call | Dossier omitted $0.00186/call gas and mis-stated wei (41.25e12 vs 4.125e16 wei). Optimal skip SANTA_P → local net **$0.03070**; all-6 net $0.0295 |
| Polygon legacy routers | “other chains old routers zero tokens” | Legacy `0x297370…` Polygon holds 50 SUT = $0.0036615 | Dossier missed a token on legacy Polygon; negligible |
| Base token inventory | Only SANTA 50, MAGA 32, CLAUDE 2, PENGU 20,165 | 22 nonzero tokens; 9 have 1-byte `0xef` code (PENGU, SNOWBALL, UNOTF, AROS, META, USOTF, NOTF, GEM, WCOR) revert; 13 valid-code tokens swept: SANTA, MAGA, CLAUDE, ESSE, THE BUILDERS, ZORRA, NEIRO, LFI, BITPE, XST, NVIDIA, AXIS, UDOF | Dossier tested only 4 and assumed all others absent/unpriced. 8 swept tokens have no DEX price/pair → realizable $0; MAGA pair has 0 liquidity; only SANTA marginally > tier fee ($0.010615 vs $0.0094005 tier + $0.001115 gas) = +$0.000066; Base net effectively $0 |
| Base legacy | 3 routers ~$0.009/$0.011/$0.005 | `0x149D…` CLAUDE 2 + NVIDIA_OLD 119.83 = $0.01116; `0x9650…` AGENT 10 + AEON 10 = $0.00935; `0x9043…` GEM 10 + AGENT 10 = $0.00499 (GEM invalid code) | Total liquid legacy Base $0.02550; excluded from max (not fork-tested) |
| Base break-even claim | SANTA roughly break-even/slightly negative | SANTA net +$0.000066 at 0.3% fee, negative at ≥0.7% fee | Effectively zero; risk dominates; no economic case |
| Verdict | EXTRACTABLE HIGH | Bug live/fork-proven, economics $0.0308 < $5, non-repatriable | **NO-GO** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** Across native ETH route returns `ROUTE_NOT_ENABLED`; Across USDC route (1 USDC) quote fee `5,076` micro-USDC ($0.005076), fill 1s. Fallback: Polygon PoS Portal (`RootChainManager`/predicate bridge; deposit on Ethereum costs L1 gas + L2 execution; exit claim on Ethereum L1 gas >> $0.04; addresses verified in campaign dossier). Minimum POL operating capital for 5 optimal calls = 5 × (117,884 × 280 gwei + 6.099e12 wei) = 0.1650625 POL = $0.009285; swap USDC→WPOL/POL on Polygon adds ~0.3% ($0.00003). If bridging minimum 1 USDC, upfront capital ≈ $1.01 (mostly recoverable USDC), consumed cost ≈ $0.0154.
- **Polygon → ETH:** Across `suggested-fees` for 1 USDC: fee 19,035 micro-USDC ($0.019035), fill 7s; quote for actual 0.041154 USDC returns HTTP 400 `AMOUNT_TOO_LOW` (“Sent amount is too low relative to fees”). Official PoS Portal exit requires an Ethereum claim transaction (L1 gas order $0.5–$2 at current gas > entire $0.041 gross). CEX deposit/withdraw fixed fees ($1+) > gross. Therefore the $0.0308 local net cannot be economically repatriated; ETH-treasury realizable value ≈ **$0**.
- **ETH → Base / Base → ETH:** Across 0.001 ETH quote fee 1,967,432,567,555 wei (0.000001967 ETH ≈ $0.00303), fill 2s; 0.0002 ETH returns `AMOUNT_TOO_LOW`. Base→ETH 1 USDC quote fee 20,560 micro-USDC ($0.02056), fill 7s; actual ~$0.033 quote returns `AMOUNT_TOO_LOW`; Base official bridge L1 claim gas > gross. Base has no positive net anyway (tier0 $0.0094/call). Fallback: Stargate/other bridge fixed fee still exceeds $0.04; CEX fixed fees exceed gross.
- **Gas-token acquisition:** On Polygon acquire POL via swap of bridged USDC/ETH on Uniswap V3 WPOL/USDC pair (DexScreener liquidity $72k+ tokens; WPOL/USDT pool exists); on Base native ETH is gas token (bridge ETH). Holding gas on target chain from prior activity avoids bridge; no way to source $0.0093 POL from ETH treasury without fixed cost > profit.
- Net repatriated value after all bridge/swap costs: **≤ $0** (negative if bridge minimum/claim gas counted).

## 3. Private mempool / front-running

- **Polygon:** Polygon launched Private Mempool (2026-04-02) — paid tier endpoint routing directly to elected producers, no public endpoint published; access via Polygon team. bloXroute BDN offers `polygon_private_tx` on `https://api.blxrbdn.com/` (HTTPS/WSS, prepaid balance, `Authorization: $BLXROUTE_AUTH`; $0.24 landed / $0.06 attempted low tier), or rubic-polygon/other bloXroute endpoint. Use `cast send --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" ...` with `PRIVATE_RPC_URL` = private endpoint. Public Bor RPC is public mempool — avoid for value.
- **Base:** No traditional public mempool; OP-stack sequencer ordering via `https://mainnet.base.org`. Flashbots Protect supports Ethereum mainnet/Sepolia/Holesky only, not Base. bloXroute BackRunMe/Protect supports Base with paid account (`BLXROUTE_BASE_RPC_URL`). Direct sequencer tx is atomic; no pending-tx mempool leak, though sequencer ordering/priority fee can be observed.
- **Copycat analysis:** Sweep calldata is public/identical for any caller (`srcAmount=0`); any observer who can front-run on Polygon can call `swap` first and take the ~$0.03 of tokens (one call per token). On Base sequencer there is no public mempool; copycats see only included tx. Because value is $0.03 and gas/tier economics <$5, copycat loss is bounded by ~$0.03 max; using Polygon Private Mempool/bloXroute hides it until inclusion. No approvals are needed, so no allowance front-run.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset (native gas/fee):**
  - **Polygon:** Required per optimal call = 0.0330125 POL (117,884 gas × 280 gwei = 0.0330064 POL + tier fee 6.099e12 wei = 0.0000061 POL), USD $0.001857; 5 calls total 0.1650625 POL = $0.009285. Live providers at pin 99627652: **Balancer V2 Vault** `0xBA12…F2C8` holds 869,335.401 WPOL ($48,906) at 0% flashloan fee; **Aave V3 Pool** `0x794a…14aD` aToken `0x6d80…ea97` holds 28,307,951.578 WPOL ($1.592M), `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps). Exact repayment: Balancer 0.1650625 POL; Aave 0.1650625 × 1.0005 = 0.1651450 POL (fee 0.0000825 POL = $0.00000464). Providers include interface `flashLoan`/`flashLoanSimple`; repayment same tx.
  - **Base:** Required per call = 0.000006823 ETH (120,586 gas × 6 gwei = 0.0000007235 ETH + tier 6.099e12 wei = 0.0000060994 ETH), USD $0.010516. **Balancer Vault** holds 21.1856 WETH ($32,651); **Aave V3 Base Pool** aToken `0xd4a0…8bb7` holds 18,706.55 WETH ($28.83M), 5 bps; repayment 0.000006826 ETH (fee $0.00000526).
  - **Proof/verdict:** Feasible in size by both providers; **unnecessary** because capital is dust (<$0.02 vs $500). Also a flashloan cannot fund transaction gas outside the loan—attacker still needs pre-funded POL/ETH; no flashloan needed.
- **Hypothesis 2 — acquisition-only flashloan:** Not applicable: tokens are already held by GuaveRouter; attacker acquires no token, principal 0.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** Not applicable; no LP/receipt/PT token involved; no token is staked/locked.
- **Hypothesis 4 — flashloan + collateralized loop:** Not applicable; no yield/loop; router balance is a fixed one-time pot; looping cannot mint balance (only new external transfers).
- **Hypothesis 5 — cross-chain / non-atomic substitute:** Not needed; the sweep is atomic per token on target chain, no cross-chain state/time dependency; non-atomic substitute would only add cost.
- **Final determination: unnecessary (capital is dust — 0.16506 POL = $0.009285 operating; exact provider liquidity/fee enumerated above; min capital << $500).**

## 5. Minimum capital and loopability

- All-in minimum capital: operating 0.1650625 POL + tier fees included = $0.009285; plus funding from ETH treasury (Across USDC 1 USDC fee $0.005076 + gateway ETH gas ~$0.001) → consumed cost ≈ $0.0154; upfront bridge transfer minimum 1 USDC coin ≈ $1.01 (recoverable). All far below **$500** (no shortfall).
- Loopability: **not loopable**. One-time pot (router balance); after sweep router balance = 0; no repeatable reward/epoch/yield. Binding constraint = available dust balances (currently ~$0.041 gross). `loops = 0`; stop after one sweep per token. New tokens would require a new external transfer; not a loop. Optimize size: sweep only tokens where value > gas+tier+swap; currently 5 Polygon tokens (exclude SANTA_P) and optional Base SANTA (marginal $0.000066, not worth risk). Max local net = **$0.030767**; no cumulative growth.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** Polygon successful tokens (all balance unchanged at fresh pin 99626327): EVAA 100 × $0.00008991 = $0.008991; BEAT 50 × $0.0001879 = $0.009395; GENESIS 50,050 × 1.8e-7 = $0.009009; AI 20 × $0.0004525 = $0.009050; SUT 50 × $0.00007323 = $0.0036615; SANTA_P 50,000 × 2.095e-8 = $0.0010475. Gross all 6 = $0.041154. Gas 117,883 × 280 gwei = $0.001857/call; tier0 negligible; DEX 0.3% + impact ~$0.00012 total. Optimal 5 tokens net = **$0.0307007** (skip SANTA_P net −$0.000813). Base valid-code tokens: SANTA $0.010615, MAGA $0.00929 (liq 0 → exit $0), CLAUDE $0.001890, BITPE $0.0057765, XST $0.002138, NVIDIA $0.003160, UDOF $0.000998; others no pair/price. Tier0 $0.0094005/call dominates: only SANTA net +$0.000066; all others negative. **Total optimal local max = $0.030767**; gross static $0.041154 Polygon + ~$0.0339 Base (pre-fee). Exit liquidity depth: all priced pools $58.6k–$897k TVL; $0.04 trade impact <0.0001%, not liquidity-capped. What caps total: dust balances + $5 economic floor + bridge minimum/repatriation.
- **Sibling table (live at fresh pins; full data `evidence/siblings.json`, `evidence/rpc_state.json`):**

| Target | Chain | Address | TVL/liquidity held or market | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| GuaveRouter current (same codehash) | Ethereum | `0x00d257…452f6` | native 0; 0 of dossier token set | $0 | live, vulnerable code, zero tokens at pin 26702647 |
| GuaveRouter current | Optimism | `0x3D888D…AEab` | native 0; 0 tokens | $0 | live, same code, pin 161273111 |
| GuaveRouter current | Arbitrum | `0x428cD2…DaF9` | native 0; 0 tokens | $0 | live, same code, pin 536391472 |
| GuaveRouter current | Polygon | `0x00d257…452f6` | 6 tokens, 0.041154 gross; pools $58k–$362k | $0.03070 optimal net | LIVE fork-proven; pins 99626327/99627652 |
| GuaveRouter current | Base | `0x945837…e99` | 22 nonzero tokens, 9 invalid-code; SANTA etc | $0.000066 marginal (SANTA); effectively $0 | LIVE fork-proven; pins 74773568/74783509 |
| Legacy FlatExRouter/early routers | Polygon | `0x297370…11A2` | 50 SUT = $0.0036615 | ≤$0.00366 (not fork-tested) | live legacy, code 3,553B `0x68fd…`; pin 99626327 |
| Legacy early routers | Base | `0x149D72…3eb5`, `0x965047…1C6Dc`, `0x9043CA…351f4` | known tokens $0.01116 / $0.00935 / $0.00499 | ≤$0.0255 combined (not fork-tested) | live code sizes 5,886/3,432/3,553B; pin 74773568 |
| Other chains legacy | Eth/Arb/Opt | `0xa93F…`, `0x202A…`, `0x2973…` | native 0, token balances 0 in checked set | $0 | live code verified, no tokens |
| Kyber MetaRouter `owner()` | Polygon/Base | `0x6131…37b5` | view succeeds; no value transfer | n/a | preflight requirement verified in fork |

- Duplicate/overlap check: `pocs/INDEX.csv` has 224 rows (EX-220/EX-221 only match guave/haiku); 221 prior report folders scanned — no prior report mentions Guave/GuaveRouter/srcDust/hashes; all 223 extractable dossiers searched — only EX-220/EX-221 mention these protocols (no duplicate finding). Earlier campaign repo not present locally; no overlap found.

## 7. Timing, locks and maturity

- No gate, epoch, oracle, keeper, or victim action: `swap` is permissionless now. Best execution window is immediately after any new ERC-20 transfer to a router (watch `Transfer` logs to routers); current balances are static. No lock; `maturity_days=0`, no lock >24h. Execution calendar: T0 read balances/gas/whitelist → T0 (same block/next block, atomic per token) sweep & sell on DEX; no maturity date. If profits were larger, use Polygon Private Mempool/bloXroute for inclusion; now copycat risk is immaterial.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: GuaveRouter behavior/whitelist/owner changes or `rescueToken` sweeps dust before execution | L | H | Re-run preflight code hash, whitelist(Kyber), owner/feeCollector, balances immediately before tx; abort on mismatch | Low; owner can rescue anytime (race) |
| Smart contract: token non-standard/blacklist/transfer failure (9 Base 1-byte `0xef` tokens proved invalid; others may revert) | H | M | Fork test per token; only valid-code tokens; try/catch/abort; skip tokens with no DEX pair/liquidity | Medium for Base; 9 invalid tokens excluded |
| Market: DEX price/liquidity drops or token price is stale/zero before sale | M | M | Live DexScreener quotes + pool checks; 0.3% fee and 2V/L impact included; sell only into >$50k TVL pools; stop if value < gas+tier | Low–Medium; profit tiny so any move erases it |
| Execution: gas spike / L1 data fee / nonce/RPC failure | M | M | Use fresh `eth_gasPrice`; Polygon gas at 280 gwei already makes SANTA_P negative; skip low-value tokens; dry-run simulation | Low; already uneconomic |
| MEV/front-running: copycat replays identical `swap` on public mempool and takes tokens first | M | L | Use Polygon Private Mempool/bloXroute private tx; Base sequencer no public mempool; value only ~$0.03 | Low; cap loss 0.03 |
| Bridge/cross-chain: Across minimum/AMOUNT_TOO_LOW, official PoS exit L1 claim gas, bridge insolvency/delay | H | H | Avoid bridging (net $0); if attempting, only >$5 value; official bridge fallback monitor | High; decisive no-go blocker |
| Regulatory/legal: sanctions/KYC on CEX exit; taxable event; token sale restrictions | L | M | On-chain DEX sale only; no CEX; keep records | Low–Medium |
| Counterparty/admin: owner EOA `0x1917…` rescues dust or changes fees; Kyber router upgrade/fee; token issuer blacklist | M | H | Monitor owner/fee events; use on-chain immediately; no dependence on issuer goodwill | Medium; owner can drain |
| Token behavior: fee-on-transfer/rebasing/honeypot tokens (Base invalid/proxy meme tokens; MAGA zero liquidity) | H | M | Fork-test each token; exclude no-price/no-liq; only standard tokens proven sweep+transfer in fork | Medium (Base); Polygon standard ERC20s verified |

- **Worst-case loss including gas/bridge:** If operating from ETH treasury, funding + bridge costs (~$0.015 consumed + possible full $1.01 bridge deposit if tx reverts/fails cross-chain) can exceed the ~$0.03 local extraction; worst case ~$1.03 lost vs max +$0.001 net treasury (or +$0.0308 local if already funded). Risk-adjusted EV ≤ $0; NO-GO.

## 9. Execution package

- Files: `broadcast/README.md` (exact commands, addresses, abort conditions, private routes), `broadcast/run.sh` + `submit.sh` (dry-run default; broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` from env), `broadcast/script/GuaveSweep.s.sol` (Foundry script with `vm.startBroadcast`, dummy key unless confirmed; preflights chain 137/8453, whitelist, tier0, Kyber `owner()` view), `broadcast/unsigned_txs.json` (5 Polygon + 1 Base unsigned tx templates), `broadcast/lib/forge-std/` vendored.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-220-guave-router-srcdust-sweep/broadcast
  export RPC_URL="<Polygon or Base RPC>"
  ./run.sh          # dry-run simulation only, no key needed
  # NOT recommended: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./submit.sh --broadcast
  ```
- Preflight/expected output: chainid 137/8453, router, attacker, tier0 fee 6099435462298, per-token router balances (100e18 EVAA etc.), forge simulation completes; dry-run log saved `evidence/broadcast_dryrun.log`. Abort if chain mismatch, whitelist false, fee 0, owner call fails, balances changed; `submit.sh` aborts if router code missing.
- Private-mempool submission command: use `PRIVATE_RPC_URL` (Polygon Private Mempool paid / bloXroute BDN base or Base bloXroute Protect) with `cast send --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" --value 6099435462298 <router> "swap(address,address,uint256,address,uint8,bytes)" 0x6131…37b5 <token> 0 <token> 0 0x8da5cb5b`; for bloXroute raw `polygon_private_tx` JSON-RPC to `api.blxrbdn.com` with `Authorization: $BLXROUTE_AUTH`.
- Rollback/exit plan: no approvals/state to revoke; if one call fails and reverts, remaining router balances unchanged; re-read before retry; never re-send swept token; sell tokens via Uniswap V3 pools from `token_prices_normalized.json`; bridge abort if quote `AMOUNT_TOO_LOW`. No secrets in files; no broadcast/sign/transfer performed.
- Fork evidence: `evidence/guave_fork_test.log` (4/4 PASS at Polygon 99626327, Base 74773568; negative controls) and `evidence/guave_fork_test.sol`.

## 10. Verdict and reasoning

- **NO-GO (category `no_go`).** Bug is live and fork-proven, but maximum local net is **$0.030767** (gross $0.041154) — far below the $5 economic floor — and ETH-treasury repatriation is ≤ $0 (Across `AMOUNT_TOO_LOW` for $0.041; official bridge L1 claim gas > gross). Capital is dust (<$0.02 consumed), flashloan unnecessary, no loop, no victim/lock; risk-adjusted EV negative after funding/bridge/risk and worst-case loss ~$1.
- Single blocking fact: **economics + non-repatriation (<$5 floor)**. What would change verdict: a new ERC-20 airdrop/transfer of > $5 value to any router (especially Polygon) after fresh pin, plus a bridge/route accepting transparent small amounts with fee < value; also verifying legacy routers if they receive material value.

## 11. Evidence index

- `evidence/rpc_state.json` — raw RPC batch results at fresh pins (Polygon 99626327, Base 74773568, Ethereum 26702647, Arbitrum 536391472, Optimism 161273111), block headers/hashes, code hashes, configs, all token balances, legacy routers.
- `evidence/token_prices_raw.json` / `token_prices_normalized.json` — DexScreener raw + normalized live prices/liquidity (31 tokens) and Coingecko ETH $1541.21, POL $0.056257, USDC $0.99975.
- `evidence/finance_flashloan.json`, `evidence/bridge_quotes.json` — fresh Aave/Balancer code/liquidity/premium, L1 fee oracle, Across quotes (ETH/USDC routes), Polygon/WPOL route errors.
- `evidence/calculations.json`, `evidence/calculations.md` — full per-token arithmetic, optimal selection, flashloan/hypothesis math, bridge/repatriation math.
- `evidence/guave_fork_test.sol` / `.log`, `evidence/broadcast_dryrun.log` — fresh fork test 4/4 PASS + negative controls and Foundry dry-run.
- `evidence/siblings.json`, `evidence/duplicates_check.json`, `evidence/GuaveRouter_deployed_source.sol`, `evidence/source_notes.md`, `evidence/unverified.md`.
- UNVERIFIED: legacy-router fork behavior (balances/code verified; negligible value); exhaustive Base unknown post-dossier token list beyond dossier-discovered 25 + 4 tokens; Polygon native bridge quote (route not enabled in Across). None affects the no-go.
