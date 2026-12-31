# EX-277 — DefiEdge — Arbitrum / Optimism / Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:04:05Z / blocks 537927916 (Arbitrum), 161500450 (Optimism), 99929461 (Polygon)
**Dossier:** `extractables/executable_now/EX-277-defiedge-first-deposit-dust.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Nine abandoned DefiEdge legacy ERC-20 liquidity-manager strategies across Arbitrum (7), Optimism (1) and Polygon (1) still have `totalSupply() == 0` with stranded idle token AUM; public `mint(0xae3dfa28)` with a tiny seed then `burn(0x05a10028)` captures 98–100% of the stranded tokens. All nine are verified on fresh forks at the pins above (3 fork tests PASS, 9/9 strategies profitable). However, live gross value of **all nine** is only **$0.862** at current prices (ETH $1,539, BTC $48,032): Arbitrum $0.806, Optimism $0.0459–$0.047, Polygon $0.00984. After live gas (Arb $0.3818, OP $0.0117, Poly $0.0245) total on-chain net is $0.444 (Arb+OP $0.459); standalone all-in from an ETH treasury with bridge funding/repatriation is negative on Optimism (−$0.029) and Polygon (−$0.128), and **optimal all-in (Arbitrum only) is only ~$0.345** — far below $5. **NO-GO: decisive blocker is profit < $5** even gross; single-shot, non-loopable, no time accrual; gas/bridge costs consume most or all of it.

## 1. Dossier re-derivation against live state

- **Protocol / chains / addresses:** nine legacy strategies:
  - Arbitrum: `0x96daee2755cB2C22AB512c86235BdBaC65b68f50`, `0x12a49F8D6C2E0Db118e3d008a2c30267df820E85`, `0xa41aB045b4532a2509F35FB1Ac56Dac713A11915`, `0xbAbBe79fe3b788df917D1393c799eAB9303eEb3b`, `0xa041d84BfF81E74f8a0201a86dA2F515B66FC22B`, `0xfF3c220d9F487A850422375243Fce007860F6DB2`, `0x871BE605412eC23C5bAeF983eCb38325Ab65F6f9`.
  - Optimism: `0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395`.
  - Polygon: `0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83`.
- **Bytecode:** runtime sizes/keccak match dossier exactly at fresh pins: Arbitrum legacy `0xb7ff06a8…` 19,524 bytes (4 strategies: `0x96da`,`0x12a4`,`0xa41a`,`0xbAbB`); `0xcaaa9c2e…` 20,355 bytes (`0xa041`,`0xfF3c`); `0xa30d6ec8…` 20,573 bytes (`0x871B`); Optimism `0x4152660f…` 20,355 bytes; Polygon `0x1aa1aa77…` 20,386 bytes. No proxy/upgrade.
- **Live state:** all nine `totalSupply() == 0` at fresh pins; live token balances equal `getAUMWithFees` exactly (idle tokens, no V3 position value): 7 Arb strategies and OP/Poly raw values match dossier table exactly (e.g. Arbitrum `0x96da`: 68,627,871,198 DAI wei; OP `0x4F2c`: 27,507 USDC.e units + 20,634,882,069,051,018 DAI wei; Poly `0x3FCA`: 5,249 USDC.e units + 2,985,410,454,639 WETH wei).
- **Bug path:** legacy ERC-20 share vault; when `totalSupply()==0`, `mint(amount0,amount1,0,0,0)` issues shares priced off the new tiny deposit only, then `burn(shares,0,0)` pays pro-rata share of `token.balanceOf(this)` (all stranded AUM) plus deposit. Public, no whitelist/role/signature check on these deployed contracts (the later verified source's `manager.isUserWhiteListed` gate is absent in the live legacy bytecode path, as proven by fork calls from `0x...bEEF`). No pause. `mint`/`burn` succeed on all nine fresh forks (`evidence/fork_test.log`).
- **Reconciled fresh fork outputs:** Arbitrum all 7 profits identical to dossier raw table (12 positive legs); Polygon identical (5,248 USDC.e / 2,985,410,454,638 WETH wei); Optimism at fresh pin with the dossier's 0.05 seed gives 25,955 USDC.e / 19,939,192,096,705,304 DAI (dossier's pin 160,000,000 gave 25,955 / 19,743,760,957,210,287); the broadcast script using a tiny 0.0001 seed captures more of the AUM: 26,953 USDC.e / 20,221,618,443,022,419 DAI (≈98%).
- **Dossier differences / errors:**

| Dossier claim | Dossier value/statement | Live verification at fresh pins | Difference / correction |
|---|---|---|---|
| No effective locked minimum; `totalSupply_after_mint == attacker balance`; `totalSupply_after_burn == 0` | claimed for all legacy strategies | True for Polygon (`ts_after_burn = 0`); **false for Optimism**: `ts_after_mint = 641,311,742,673,762` vs attacker shares `628,485,507,820,287`; `ts_after_burn = 12,826,234,853,475` (~2% locked shares remain; contract keeps 551 USDC wei + 412,697,641,381,013 DAI wei). At pin 160M: `ts_after_mint 739,175,889,015,590`, shares 724,392,371,235,279, `ts_after_burn 14,783,517,780,311`. Arbitrum leaves 0–1 wei except `0xa041` leaves ~1.46e12 WETH wei + 824 USDC units (~$0.003). | Dossier root-cause sentence overgeneralized; exploit still captures 98–100%, but Optimism locked ~2% of shares (stranded tokens unrecoverable by attacker) and its raw profit/burn math differs slightly by block. |
| Optimism profit | 25,955 / 19,743,760,957,210,287 | fresh fork 0.05 seed: 25,955 / 19,939,192,096,705,304; tiny-seed script: 26,953 / 20,221,618,443,022,419 | profit varies slightly with seed/pin; dossier value stale by ~0.000195 DAI |
| ETH / WBTC valuation | ETH $3,000, WBTC $60,000 | live ETH $1,539.35, BTC $48,031.54 (DefiLlama 2026-12-30) | gross USD roughly halves vs dossier's ETH $3k table; live total gross $0.862 |
| Polygon gas cost | 30 gwei × 2,120,925 gas = "$190.88 (not viable)" | gas is paid in **POL**, not ETH: at 30 gwei = 0.0636 POL ≈ $0.0034; at live 275 gwei & 1.66M gas = 0.456 POL = **$0.0245** | Dossier's $190.88 used ETH $3000 for POL gas (~6,000× overstatement). Polygon is still gas-negative at live gas ($0.00984 gross < $0.0245 gas), but for the corrected reason. |
| Dossier "combined stranded AUM ~$1.29 at ETH $3k / ~$0.95 at ETH $1.5k" | $1.29 / $0.95 | live $0.862 gross all 9 | consistent with live prices; corrected figure $0.862 |
| Harness path in pocs INDEX | `.../defiedge/fuzz/test/DefiEdge.t.sol` | actual `.../defiedge/dust_poc/src/*.t.sol` | INDEX path does not exist; evidence `dust_poc_local.log` real |
| Arbitrum pin in dossier | 26,726,941 | fresh Arbitrum pin 537,927,916 (current chain height 537.9M); fork `block.number` returns L1 block ~26.74M | dossier's "26726941" appears to be L1 block number / earlier fork artifact, not Arbitrum L2 height; same state values at fresh L2 pin |

- **Still reachable?** Yes at all nine fresh pins; no one has captured them (totalSupply still 0). Other 2,523 strategies have nonzero supply or zero AUM; re-scan details in `evidence/rescan_summary.json`.

## 2. Cross-chain funding and repatriation (ETH treasury)

Raw live Relay quotes in `evidence/bridge_*.json` (captured 2026-12-30):

- **ETH → Arbitrum:** 0.01 ETH ($15.4379) → 0.00998148 ETH ($15.4093); relayer fee $0.0286 + source gas $0.0067 = **$0.0353** cost, ~10 min via canonical Arbitrum (Relay quote instant route); fallback canonical Arbitrum One bridge (L1→L2 minutes, no payout fee beyond L1 gas), LI.FI (captured earlier 591 s, fee $0.0385+$0.0044+gas $0.018). Gas token is ETH (no swap needed).
- **ETH → Optimism:** 0.01 ETH → 0.00998204 ETH ($15.4102); fee $0.0277 + gas $0.0067 = **$0.0344**, ~2 s at Relay/Across; fallback Optimism Portal (~10-20 min L1 finality) or LI.FI Across. Gas token ETH.
- **ETH → Polygon (POL gas):** 0.01 ETH → 284.094 POL ($15.3642); fee $0.0737 + gas $0.0067 = **$0.0804**, ~16 s; fallback LayerSwap/LI.FI (16 s, fee ~$0.055+gas) or CEX POL withdrawal. Need POL for gas; native gas token via relay delivers POL.
- **Repatriation to ETH:** Arbitrum USDC.e 2 USDC → 0.00127737 ETH ($1.9715), cost $0.0445 (1.4% relayer + $0.0164 source gas); fallback swap to WETH and Across (~6 s) or native USDC + bridge. Optimism 2 USDC → $1.9712, cost $0.0283 (1.4% + $0.00003 gas); fallback Across/LI.FI. Polygon 2 USDC → $1.9695, cost $0.0326; fallback LI.FI/other bridge or CEX.
- **Gas-token acquisition:** Arb/OP use ETH directly (bridge ETH); Polygon requires POL; for $0.01 profit it is uneconomic to fund Polygon separately (funding fee $0.08 >> gross $0.0098).
- **Net repatriated value:** as in `evidence/economics.json`:
  - Arbitrum: gross $0.8063 − gas $0.3818 = $0.4245 on-chain; − funding $0.0353 − return $0.0445 = **$0.3447 all-in**.
  - Optimism: gross $0.0459 − gas $0.0117 = $0.0342; − funding $0.0344 − return $0.0283 = **−$0.0285** (skip standalone).
  - Polygon: gross $0.0098 − gas $0.0245 = −$0.0147; − bridges $0.0804+$0.0326 = **−$0.1276** (skip).
  - All 9 on-chain net (if already funded on L2s): $0.444; Arb+OP on-chain $0.4587; **optimal all-in ETH treasury: $0.3447**.

## 3. Private mempool / front-running

- **Arbitrum / Optimism:** single centralized sequencer, no public mempool exposed to third-party bots; transactions are ordered by arrival at the sequencer (Arbitrum uses priority gas ordering/Timeboost lane). Flashbots Protect is Ethereum-mainnet only (and Sepolia/Holesky testnets); bloXroute Protect RPC documentation covers Ethereum and BSC only. No private RPC is needed/available for these L2s; submit directly via trusted Arbitrum/Optimism RPC. Residual: the sequencer itself can reorder/censor; value ~$0.81 on Arb and $0.046 on OP.
- **Polygon PoS:** public Bor mempool exposes pending txs. Use bloXroute Polygon private tx (`polygon_private_tx` via `api.blxrbdn.com`, paid/auth) or Polygon's registered official Private Mempool endpoint; fallback direct RPC with tiny value and immediate mint/burn. No Flashbots on Polygon. Copycat risk: a bot seeing `mint` cannot steal attacker's shares; it could front-run the `mint`/`burn` sequence by depositing first to change supply pricing, reducing capture; on Arb/OP no public mempool preview; on Polygon value is $0.0098 (gas > profit) so not worth broadcasting publicly.
- **Copycat analysis:** the only value is the first-depositor share pricing; atomic sequence on one chain; worst-case loss is gas (~$0.002-0.01 per reverted tx) plus bridge if attempted; no key/secret to steal.

## 4. Flashloan feasibility

Tested all five hypotheses with exact numbers (evidence: `economics.json`, `fork_test.log`, `live_state.json`):

1. **Atomic flashloan of required asset (seed tokens):** required principal is seed `10**decimals/10000` of each pool token, all returned in the burn proceeds in the same strategy sequence. Maximum per-strategy seed is `0xbAbB` (WBTC 8 dec): 0.0001 WBTC = $4.83 + 0.0001 WETH = $0.15 → **$4.98**; other strategies $0.15–$0.25 each. Total all 9 if not reused across txs ≈ $5.2, but sequential execution reuses/returns seed per strategy. With existing wallet tokens, **capital is dust (≤$5, <1% of $500 budget)**; fork test proves the sequence pays out deposit+AUM (profit >0) with no external lender. If a flashloan were used, even a 5 bps Aave V3 fee on $5 = $0.0025/strategy plus flashloan gas ~$0.01-0.02 would add cost > total per-strategy profit ($0.00000007–$0.267) on most strategies; not needed and not economically sensible. **Determination: unnecessary (exact max seed $4.98; returned same tx; under budget).**
2. **Acquisition-only flashloan:** would borrow the $5 seed, mint/burn, and repay from proceeds in same tx; mathematically possible if a verified lender existed, but unnecessary because capital is ≤$5 vs $500 budget; adds fee/gas, reduces already-dust net. No lender assumed (did not rely on Aave/Balancer existence); capital requirement is proven from live token prices and deterministic seed formula.
3. **LP/receipt/PT token flashloan:** **not applicable** — before the exploit each strategy has `totalSupply() == 0`, so there is no strategy share/receipt/LP token to borrow (`balanceOf(any)=0`). The strategy holds only idle ERC-20 balances (token balances equal AUM; no Uniswap position NFT/value), so no LP/PT token exists to flashloan.
4. **Flashloan + collateralized loop:** **not applicable** — no lending/collateral mechanism; capture is a one-shot first-depositor event. After mint `totalSupply()>0`, subsequent deposits are priced pro-rata and cannot capture stranded AUM; no loop exists.
5. **Cross-chain / non-atomic variant:** **not applicable** — each strategy exploit is same-chain atomic (two approvals + mint + burn; no multi-block lock/epoch/victim/keeper); no need to flashloan cross-chain. (Broadcast script sends sequential txs from an EOA; if mint lands alone, shares belong to attacker and can be burned in the next tx; no adversary can take them.)

**Final:** `flashloan_feasible = false`, `flashloan_provider = "none (unnecessary: seed <= $4.98 WBTC+WETH, returned in burn same tx)"`, `flashloan_fee_usd = 0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** seed tokens per strategy max **$4.98** (`0xbAbB` WBTC/WETH) + gas: Arbitrum 7 strategies 11.74M gas × 0.02002 gwei = 0.000235 ETH ≈ $0.362 (+L1 data ~$0.02) = ~$0.382; Optimism 1.064M × 1,027,575 wei = $0.0017 (+L1 ~$0.01) = ~$0.012; Polygon 1.656M × 275 gwei = 0.455 POL = $0.0245. If doing Arbitrum only: ~$5.0 seed (returned same tx) + $0.38 gas + optional bridge $0.08 = ~$5.46 all-in, **well under $500**. If all 9 sequentially: ~$5.5–$5.9 (seed returned each strategy) plus bridges. **Fits $500 budget**; binding constraint is not capital but zero/negative net.
- **Loopability:** **not loopable**. One-shot first-depositor capture per strategy; after the first mint `totalSupply()>0` (and Optimism retains ~2% locked shares), so the bug cannot be repeated on the same strategy, and no new strategy state with zero supply plus AUM appears spontaneously (stranded AUM is fixed; no interest/rate/epoch accrual). Profit per loop = single capture; total loops = 1 per strategy (9 distinct targets). Decay: none; cumulative profit cannot exceed live stranded AUM $0.862 gross / $0.345 all-in optimal. Stop condition: all targets captured or gas exceeds profit; Polygon/OP standalone are already negative.

## 6. Maximum profit and siblings

**Optimized size:** size is not selectable — capture is capped by each strategy's stranded AUM; all nine captured gives **gross $0.8620** (`economics.json`: Arb $0.806266, OP $0.045891, Poly $0.009843) at live prices. On-chain net after gas (if already funded on L2): Arb $0.4245, OP $0.0342, Poly −$0.0147, total $0.4440 (Arb+OP $0.4587). All-in ETH-treasury net: **Arbitrum-only $0.3447 maximum** (OP −$0.0285, Poly −$0.1276 skipped). Live exit liquidity quotes (`evidence/dex_exit_quotes.json`): Arbitrum WETH/USDC.e 500 pool `0xC31E54c7…` liquidity 9.29e15/9.19e15; WBTC/USDC.e 500 pool `0xac70bd…` quote 276 sats → 132,502 USDC units ($0.1325 vs oracle $0.1326); WETH 4.33e13 wei → 66,872 USDC units ($0.0669 vs oracle $0.0670); USDC.e→native USDC 100 fee 99.98%; DAI dust 6.86e-8 quotes 0 due to 6-dec rounding but is transferable/bridgeable and value $6.9e-8; Optimism USDC.e→USDC 25,955→25,949, DAI 0.019939→0.019930 USDC.e; Polygon USDC.e→USDC 5,248→5,246, WETH 2.985e-6→4,607 USDC units ($0.004607 vs oracle $0.00460). No asset lacks an observable exit.

**Sibling table (all live at fresh pins; full detail `evidence/live_state.json`, `evidence/rescan_summary.json`):**

| Target | Chain | Address | AUM / TVL (live) | Est. gross extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Strategy 0 | Arbitrum | `0x96daee…8f50` | 68,627,871,198 DAI wei + 0 USDC | $0.00000007 | live vulnerable (totalSupply 0) | fork idx 0 PASS; buy live state |
| Strategy 1 | Arbitrum | `0x12a49F…0E85` | 0 DAI + 33,055 USDT units | $0.03302 | live vulnerable | fork idx 1 PASS |
| Strategy 2 | Arbitrum | `0xa41aB0…1915` | 0.000043331 WETH + 0.119629 USDC.e | $0.1866 | live vulnerable | fork idx 2 PASS |
| Strategy 3 | Arbitrum | `0xbAbBe7…Eb3b` | 276 WBTC sats + 0.000086591 WETH | $0.2672 | live vulnerable | fork idx 3 PASS; single test PASS |
| Strategy 4 | Arbitrum | `0xa041d8…C22B` | 0.000044753 WETH + 0.081532 USDC.e | $0.1507 | live vulnerable | fork idx 4 PASS |
| Strategy 5 | Arbitrum | `0xfF3c22…6dB2` | 0.000025133 WETH + 0.047381 USDC.e | $0.0862 | live vulnerable | fork idx 5 PASS |
| Strategy 6 | Arbitrum | `0x871BE6…F6f9` | 0.000027284 WETH + 0.042618 USDC.e | $0.0848 | live vulnerable | fork idx 6 PASS |
| Strategy 7 | Optimism | `0x4F2c58…a395` | 27,507 USDC.e + 0.020634882 DAI | $0.0459–0.0472 | live vulnerable | fork PASS; script dry-run PASS |
| Strategy 8 | Polygon | `0x3FCA3c…5F83` | 5,249 USDC.e + 0.000002985 WETH | $0.00984 | live vulnerable | fork PASS; script dry-run PASS; gas-negative |
| Other 2,523 strategies | 13 chains | — | 0 ts0-AUM | $0 | no exploit path (nonzero supply / zero AUM / BeaconProxy gated) | `rescan_summary.json`; raw all_* scans |
| 5 BeaconProxy strategies | Arb/BSC | `0x97b9…`, `0x1055…`, `0x609a…`, `0x8110…`, `0x0230…` | small residual | $0 | totalSupply() reverts, mint/withdraw role/allowlist-gated | `proof_code_hashes.json`; prior wave tests |
| 3 manager wrappers | Arbitrum | `0x0d31…`, `0xea0e…`, `0x1d7d…` | 0 balances | $0 | not ERC-20 strategies; links to existing strategies | `proof_code_hashes.json` |

- **Rescan coverage:** fresh `totalSupply()` scan of all 1,116 Arbitrum (489 ts0; 122 reverts/BeaconProxy; 505 nonzero) found exactly the 7 with assets; fresh scan of 571 Polygon (225 ts0; 0 errors → 1 nonzero) and 246 Optimism (119 ts0; 1 RPC timeout among zero-balance/other contracts → 1 nonzero) at rescan pins 537917000/99926040/161497900 (live_state re-read at 537927916/161500450/99929461 gives identical values); prior full scan of all 2,532 across 13 chains found 0 additional ts0 with AUM on other chains. 1 Optimism RPC timeout noted UNVERIFIED below.
- **Overlap/duplicate check:** `pocs/INDEX.csv` only has EX-277; no existing `EX-01…EX-223` or wave-3 reports mention DefiEdge or any of the nine addresses. No overlap with EX-51/EX-400/EX-401 or EX-371/EX-150.
- **What caps total:** live stranded AUM ($0.862 gross) and L2 gas/bridge costs; there is no larger pool of this bug.

## 7. Timing, locks and maturity

- **Gate:** none. No oracle, epoch, report, NAV, keeper, liquidation or victim action. Each strategy is already zero-supply with AUM; callable now by any unprivileged address. Next action is simply your first `mint` tx (be first on that strategy, but totalSupply is 0 and unchallenged at pins).
- **Locks >24h:** none. Mint and burn are same/next block; no lock. Maturity days = 0. Dated calendar: T0 = dry-run/preflight (block N) → T0 same block/next tx approve tokens + mint (shares assigned) → T0 immediate burn → T0+1 exit tokens/DEX or hold; bridges ~2–16 s/side if used. No time accrual or vesting; no way to shorten because nothing is locked.
- **What would extend profit over time?** Nothing — stranded AUM does not accrue yield; no referral/epoch/reward mechanism in these strategies. Do not treat as time-accruing stream.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: someone captures/fixes totalSupply before us | M | H | Preflight `totalSupply()==0` reverts; execute immediately; tiny prize | Competition could zero profit; no fix observed |
| Smart contract: mint/burn reverts due to legacy bytecode/guard | L | M | All 9 fork-tested at fresh pins; preflight checks AUM/code | Some strategies leave 2% locked on OP; still 98% capture |
| Smart contract: reentrancy/upgrade/pause | L | M | Non-upgradeable legacy bytecode, codehash matches; no pause in tested path | No admin can upgrade; owner/whitelist only in later source not deployed |
| Market: token price drop / stable depeg | M | M | Live DefiLlama prices; dust values; immediate exit; DAI/USDC ~$1 | Already <$1 gross; no material change |
| Market/exit liquidity: slippage / no exit | L | L | Live Uniswap V3 pools + QuoterV2 quotes (`dex_exit_quotes.json`) at fresh blocks; amounts tiny | Slippage <1%; DAI dust rounds to 0 at 6 dec |
| Execution: gas spike / L1 data fee | H (relative to dust) | H | Pinned gas prices; all-in net shown; abort if gas too high; Polygon/OP skipped if negative | Gas $0.38 Arb vs gross $0.81; still <$5 |
| Execution: RPC failure/nonce/key handling | M | M | Dry-run first; env-only PRIVATE_KEY; separate txs; preflight | Failed tx loses gas ~$0.002-0.01 |
| MEV/front-running: public mempool copycat on Polygon; sequencer visibility | M | M | Arb/OP private sequencer; Polygon private tx endpoint or skip Polygon; atomic mint/burn | Sequencer can reorder; value tiny |
| Bridge: relayer failure / wrapped asset / funding cost | M | H | Live Relay quotes; fallbacks LI.FI/official bridges/CEX; Arbitrum canonical fallback | Bridge fees $0.035 + $0.044 exceed tiny profit; skip bridges if already funded |
| Regulatory/legal: exploit classification/venue restrictions | L | M | Not broadcasting; audit reproduction; no securities/token sale | No profit motive |
| Counterparty/admin: owner could whitelist-gate or upgrade later | L | L | Deployed legacy contracts have no proxy; fork proof calls succeed unprivileged | Future state change only affects future; no owner action observed |
| Token behavior: fee-on-transfer/blacklist/non-standard | L | M | Major tokens DAI/USDC/USDT/WETH/WBTC; fork transfers exact | Standard tokens; no fee observed |

**Worst-case loss:** gas for reverted/broadcast attempts on Arbitrum ~0.38 USD-equivalent (11.7M gas × 0.02002 gwei ≈ 0.000235 ETH; if all 9 + gas/bridge ~$0.50); seed max ~$5 is returned in the same mint/burn sequence if burn succeeds; if a strategy bricks between mint and burn, attacker still owns shares and can burn later (value recoverable). If contract/token somehow irrecoverable, worst-case locked seed ≈ $5.0 + gas/bridge ≈ **$5.6** (still far below $500 and only if unusual failure); normal worst-case ~$0.5.

## 9. Execution package

- **Files:** `broadcast/README.md`; `broadcast/run.sh` (default dry-run, requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env for `--broadcast`); `broadcast/submit.sh` (guarded `cast publish` of `SIGNED_TX_FILE` or run.sh); `broadcast/script/DustCapture.s.sol` (handles chain id 42161/10/137; preflight totalSupply/AUM/seed; approve→mint→burn all targets; dry-run uses `vm.prank` + test-only token deals; broadcast reads real seed balances); `broadcast/unsigned_tx.json` (unsigned approval+mint templates for all 9 targets); `broadcast/foundry.toml`; vendored `broadcast/lib/forge-std/` (unlisted).
- **Commands:** `./run.sh --dry-run arbitrum`, `./run.sh --dry-run optimism`, `./run.sh --dry-run polygon`; broadcast only with `CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./run.sh --broadcast arbitrum`. RPC overrides `ARBITRUM_RPC_URL`, `OPTIMISM_RPC_URL`, `POLYGON_RPC_URL`; no key-bearing URL in files.
- **Preflight/abort:** unsupported chain id; any target totalSupply !=0; any target no stranded AUM; insufficient seed balances in broadcast mode; mint/burn revert; share balance 0.
- **Expected dry-run output:** logs `EX277 preflight chainId`, `targets` (7/1/1), `captured idx 0..6` with shares, final token balances (recorded in `evidence/fork_test.log` for fresh fork and observed in dry-runs: Arb 7 executed, OP shares 1,256,971,015,639, Poly shares 1,623,306,993,304). Explorers: `https://arbiscan.io/address/<addr>`, `https://optimistic.etherscan.io/address/0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395`, `https://polygonscan.com/address/0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83`.
- **Simulation/fork evidence:** `evidence/fork_test.log` (fresh forks at pins: all 3 suites PASS; profits/gas), `evidence/fresh_fork_test.t.sol`; dry-run script outputs verified in /tmp (not kept as artifacts); `evidence/live_state.json`, `evidence/dex_exit_quotes.json`.
- **Private mempool:** Arb/OP direct sequencer RPC (no public mempool); Polygon bloXroute `polygon_private_tx`/official private mempool or direct RPC (no Flashbots L2).
- **Rollback/exit plan:** if mint lands but burn fails, attacker holds shares; call `burn(shares,0,0)` directly (public). Each strategy independent; stop after any failure. After burn, tokens sit in attacker wallet; exit via quoted Uniswap V3 pools/router or bridge. No admin rescue, no locked funds beyond Optimism ~2% locked shares (unrecoverable but not attacker loss).

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers:
1. **Profit < $5** — maximum gross across all 9 live strategies is **$0.8620**; even on-chain net (if already funded on L2) is $0.444 (Arb+OP $0.459); all-in from ETH treasury with live bridge/gas is **$0.3447 optimal (Arbitrum only)**, with Optimism (−$0.0285) and Polygon (−$0.1276) standalone negative.
2. **No loop / no time accrual** — single-shot first-depositor capture per strategy; after one mint `totalSupply()>0`; no epoch/rate/compounding stream to reach $5 over time.
3. **Dossier overstatements corrected:** Optimism does have a ~2% locked-share minimum (dossier said none), fresh Optimism profit differs slightly; Polygon gas arithmetic was wrong by ~6,000× (POL vs ETH), though Polygon remains gas-negative at live gas; live ETH/BTC prices halve USD valuation.

**What would change the verdict:** if additional zero-supply DefiEdge strategies with >~$4.2 AUM appear (e.g. new abandoned strategies after LP burns all shares), or stranded AUM rises >5× via token price appreciation / new deposits, or gas/bridge costs become zero/shared such that gross >$5; then re-run the rescan and execute. At current live state, NO-GO is decisive. **Confidence: HIGH** (live state, code hashes, 9/9 fork proofs, DEX exit quotes, gas, bridge quotes complete; minor UNVERIFIED: 1 Optimism rescan RPC timeout among zero-AUM strategies, mitigated by prior full scan + direct reads).

## 11. Evidence index

- `evidence/live_state.json` — raw RPC reads at fresh pins for all 9 strategies: block headers/hashes/timestamps/gas prices per chain, code length/keccak, totalSupply, getAUMWithFees (both selector variants), token0/token1/manager/pool, token balances/decimals.
- `evidence/fork_test.log`, `evidence/fresh_fork_test.t.sol` — fresh Foundry fork tests at Arb 537927916 / OP 161500450 / Poly 99929461: all 9 strategies mint/burn PASS with exact profits and gas (Arb all7 11,078,512 gas; OP 976,072; Poly 1,568,216).
- `evidence/economics.json` — exact live-price arithmetic per leg/chain, gas, bridge costs, standalone/all-in nets, optimal $0.3447, verdict fields.
- `evidence/dex_exit_quotes.json` — Uniswap V3 factory/pool/slot0/liquidity + QuoterV2 quotes to USDC/USDC.e for every profit token at fresh-ish blocks (Arbitrum block 537927916, Optimism 161500450, Polygon 99929461).
- `evidence/rescan_summary.json` — fresh totalSupply/balance rescan counts: Arb 1,116 (489 ts0, 122 reverts, 7 nonzero), Polygon 571 (225 ts0, 0 errors, 1 nonzero), Optimism 246 (119 ts0, 1 timeout, 1 nonzero), other 10 chains from full scan (0 ts0-AUM).
- `evidence/price_quotes.json` — DefiLlama live prices (ETH $1,539.35, BTC $48,031.54, DAI $1.00008, USDC $0.99981, USDT $0.99897, POL $0.053787).
- `evidence/bridge_eth_to_arbitrum_0.01eth.json`, `bridge_eth_to_optimism_0.01eth.json`, `bridge_eth_to_polygon_0.01eth.json`, `bridge_usdce_arbitrum_to_eth_2usdc.json`, `bridge_usdce_optimism_to_eth_2usdc.json`, `bridge_usdce_polygon_to_eth_2usdc.json` — raw Relay quotes.
- `evidence/fresh_fork_test.t.sol` — self-contained test source used for fresh forks.
- **UNVERIFIED:** (1) 1 of 119 Optimism ts0 strategies failed balance read during rescan due to RPC timeout; prior wave full scan and rescan2 (batch that found 1 nonzero) support no additional AUM; (2) Arbitrum historical state for old dossier pin 26,726,941 / even 537,917,000 is pruned on free RPCs — we pinned fresh recent block 537927916 and saved raw state/logs; if re-running later on a free RPC whose state window moved, use a fresh block (preflight checks totalSupply/AUM live); (3) exhaustive source verification of deployed legacy bytecode not available (unverified source on explorers), but behavior is proven directly against deployed bytecode by fork tests and codehash matching dossier.
