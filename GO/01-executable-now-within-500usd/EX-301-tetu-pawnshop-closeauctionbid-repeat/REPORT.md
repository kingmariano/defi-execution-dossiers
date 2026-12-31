# EX-301 — Tetu Pawnshop — Polygon

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:09:37Z / Polygon block 99932161 (`0x55c33964...a9f0ec`)
**Dossier:** `extractables/executable_now/EX-301-tetu-pawnshop-closeauctionbid-repeat.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
Tetu Pawnshop v1.0.2/v1.0.3/v1.0.5 expose a permissionless repeat-refund bug: `closeAuctionBid` never requires `_bid.open` and `closePosition` leaves open bids live (`!pos.open` makes the guard pass forever). Self-bid `S`, close the position, then call `closeAuctionBid` twice: the first returns the bid, the second pays `S` again out of the shop's pre-existing ERC20 balance. All 12 target (shop, token) pairs at 4 open shops are still live at block 99932161, holding **21.6259 USD** gross of USDC.e/USDT/UNI/TETU/WPOL/DAI. A single atomic constructor transaction (`TetuAtomicDeployer`) uses a **0%-fee Balancer V2 flashloan** (fork-proven at block 99932975) and buys the tiny 999.7532 TETU working capital inside the tx from borrowed USDC.e; no upfront token capital is needed. Fork-tested exit swaps yield **21.557188 native USDC on Polygon**, and Across delivers **21.541993 USDC on Ethereum**. After all gas, L1 and bridge/funding costs, **expected net now ≈ $21.30**; minimum capital **≈$0.324** (0.0002 ETH funding + L1 gas), no lock. GO `executable_within_budget`.

## 1. Dossier re-derivation against live state
- **Protocol/chain:** Tetu Pawnshop, Polygon PoS (chain id 137); Family = 17 Tetu deployer `0xbbbbb8c4364ec2ce52c59d2ed3e56f307e529a94` creations; 4 open shops hold target value (v1.0.5b `0xDeABAd6Cf2Ffc7357651D0C52739536e89870532`, v1.0.2a `0xe57527957CC0DF30D9B102AAdbB9Ff7d04469279`, v1.0.3b `0x77E3012dD1d768B4897AB20062722c078B388297`, main v1.0.6 `0x0c9FA52D7Ed12a6316d3738c80931eCbC6C49907`).
- **Live code hashes (keccak256 runtime, fresh read at block 99932161):** v1.0.5b `0x847e73dded9d4a22e697403daa41469a02b187187cade1264b15a082853e39aa` (19,057 B, matches dossier); v1.0.2a `0x416452b73bd907497987e2c6ec69869df282f7d74f89683e6bbb8793ecd6551e` (18,380 B); v1.0.3b `0x80697e3b52d96795c24753f80ba9066c0a44df28d032ddf39c1dce94a5e2f7f0` (18,535 B); main v1.0.6 `0x9814a6fa6391cf1c8fb36e9367a2e1a7f856d431b4f34c8d8adfe97a3d2e60e7` (19,408 B). Raw reads: `evidence/fresh_live_state.json`.
- **Vulnerable code path (deployed source):** `closeAuctionBid` writes `_bid.open = false` but never checks it; after `closePosition` sets `pos.open=false`, the guard `(isLastBid && isAuctionEnded) || !isLastBid || !pos.open` is permanently true. v1.0.5/v1.0.6 send refund to `_bid.lender` (attacker = lender); v1.0.2/v1.0.3 send to `msg.sender` (anyone). All shops are unpaused/open; restricted v1.0.0/v1.1.0 are gated by `controller.isAllowedUser` (`evidence/restricted_gate_checks.json`: sample EOA false at `0x6678814c...`).
- **Live balances (block 99932161) and status:** v1.0.5b: USDC.e 8.36, USDT 1.10, UNI 1.1000000000000001, TETU 591.75, WPOL 1.0, tetuBAL 0.10; v1.0.2a: USDC.e 5.00, USDT 1.00001, DAI 0.0016, TETU 11.0022; v1.0.3b: USDC.e 0.113, USDT 1.00, TETU 397.001; main v1.0.6: tetuBAL 0.11. All balances unchanged vs dossier; total executable target tokens = **21.6259 USD** gross (market value, excluding optional 0.21 tetuBAL NAV ~$0.029).
- **Fork proof:** `forge test` at block 99932975 (latest fork, 6/6 PASS): `test_atomic_single_tx_flashloan_drain` executes all 12 drains in one constructor tx; post-run balances match exact quantities; `test_exit_swaps_to_native_usdc` yields 21,557,188 native USDC; negative controls: restricted shop reverts, non-owner call reverts `NotOwner`, post-drain `checkState` reverts `StateChanged`. Log: `evidence/fork_verify.log`, `evidence/dry_run.log`.
- **Dossier vs live differences table:**

| Item | Dossier said | Live observation (block 99932161 / fork 99932975) | Difference/reconciliation |
|---|---|---|---|
| v1.0.5b balances | USDC.e 8.36, UNI 1.1, USDT 1.10, TETU 591.75, WPOL 1, tetuBAL 0.1 | identical units | no change |
| v1.0.2a deposit | "0.01 TETU for live shops" | actual `100000000000000` = **0.0001 TETU** | dossier mislabeled deposit; value dust, deposit returned |
| v1.0.6 deposit | "0.01 TETU" | actual **100 TETU** (`100000000000000000000`) | dossier wrong; ~$0.00207, returned; not material |
| v1.0.3b deposit | "0.01 TETU" | actual **1 TETU** (`1e18`) | dossier wrong; returned |
| Aggregate gross | ~$21.67 including tetuBAL ~$0.14 | 21.6259 USD executable excl. tetuBAL; actual tetuBAL 0.21 NAV ~$0.0289 | dossier overstates tetuBAL ~5×; excluded |
| Profit | ~$21.67 gross | net after DEX/bridge/gas/L1 **≈$21.30** | dossier is gross, not all-in net |
| PoC instance | v1.0.5b USDC.e 8.36 only | same + v1.0.2a/v1.0.3b/more tokens; fork 6/6 | expanded live drain |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Polygon gas (primary, live LI.FI/Layerswap quote):** send **0.0002 ETH** (≈$0.3081) via LI.FI Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` (`swapTokensForExact...` route; quote `evidence/funding_quote_lifi.json`) to Layerswap; output **5.5803962 native POL** on Polygon; ETA ~17 s; fixed+LayerSwap fee ≈$0.006–0.009 plus L1 gas 178,042 gas ≈$0.0162 at 59 gwei. Delivers native POL directly, so no destination gas is needed. Min probe: 0.00015 ETH → 4.168 POL (barely above the 4.095 POL gas need); 0.0002 ETH gives 36% buffer.
- **Fallback funding:** Across Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`: native ETH→WETH min 0.000324 ETH, fill ~2 s, fee ~$0.004 (quote `evidence/across_quotes.json`); then swap WETH→POL, requiring a small pre-existing POL balance for destination gas. Last resort CEX POL withdrawal (~$1–2, KYC).
- **Gas-token acquisition:** covered by LI.FI native POL output; no WETH swap needed on Polygon.
- **Polygon → Ethereum (primary, live Across quote):** after exit swaps (fork-proven) to **21.557188 native USDC** on Polygon, approve Across SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`, deposit native USDC `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` → Ethereum USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`; quote: output **21.541993 USDC**, fee **0.015195 USDC**, fill ~7 s, minDeposit 0.500140 USDC, maxDeposit 562,336.88 USDC (`evidence/repatriation_quote_across.json`). No L1 gas payable by user for receipt (relayer).
- **Fallbacks:** Across USDT route (`0xc2132D...`→`0xdAC17F...`) or Polygon PoS bridge (slower, manual claim); final native USDC on Ethereum can be kept as treasury USD or swapped to ETH on Uniswap V3 (extra ~$0.001 fee + L1 gas). Exit liquidity for tokens is deep: USDC.e/native USDC 0.01% pool ~$1.1M; USDT/native USDC 0.01% ~$283k; UNI/USDC.e 0.3% ~$19k; WPOL/USDC.e 0.05% ~$111k; TETU/USDC.e QuickSwap $106 TVL (1,999 TETU = $0.041).
- **Net repatriated value:** **21.541993 USDC on Ethereum**; after funding/L1/gas costs, **≈$21.30 net**.

## 3. Private mempool / front-running
- **Polygon Private Mempool** (official Polygon, launched Apr 2026; write-RPC swap; free/paid tiers via request/access): use env `POLYGON_PRIVATE_RPC_URL` in `broadcast/submit.sh`; transactions go straight to elected producers, skipping the public mempool.
- **bloXroute BDN** `polygon_private_tx` at `https://api.blxrbdn.com/` with `Authorization: $BLXR_AUTH` (prepaid balance; docs `docs.bloxroute.com/polygon/submit-transactions/private-transactions`); `submit.sh` supports it.
- **Copycat analysis:** the exploit is one atomic contract-creation tx, so no intra-tx interleave is possible. However, the deploy bytecode contains shop/token addresses; a searcher who sees it in the public mempool can copy it with a higher priority fee and drain first. Mitigation: private route (`submit.sh`), never expose signed tx, do not use public `--broadcast` unless private route unavailable; fallback use own/trusted RPC with immediate high priority. No whitelist/privileged role required.

## 4. Flashloan feasibility
1. **Atomic flashloan of required assets — FEASIBLE & FORK-PROVEN.** Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` `flashLoan(recipient, tokens, amounts, data)`; live `getFlashLoanFeePercentage() = 0` at block 99932101/99932975. Live Vault balances at block 99932101: WPOL 878,302.68; USDC.e 399,988.23; USDT 32,821.94; DAI 41,510.53; UNI 46.42 — all far above borrow amounts (WPOL 1.0, USDC.e 13.473, USDT 3.10001, DAI 0.0016, UNI 1.1). Repayment math: each token is borrowed, spent as bid, returned twice by `closeAuctionBid`, and `amount+fee` (=amount, fee 0) is transferred back to the Vault inside `receiveFlashLoan`; fork test executes and asserts exact profit. Flashloan fee USD = **$0**.
2. **Acquisition-only flashloan — FEASIBLE within same tx.** We borrow USDC.e and buy exactly 999.7532 TETU with QuickSwap V2 `swapTokensForExactTokens` (max 0.10 USDC.e; actual cost 0.020741 USDC.e). This avoids needing TETU capital/another tx. Balancer TETU Vault balance is not relied on.
3. **LP/receipt/PT token flashloan — N/A.** Target assets are USDC.e/USDT/DAI/UNI/WPOL/TETU; no LP/receipt token is needed except optional tetuBAL 0.21 (no DEX pair; excluded; no borrow source).
4. **Flashloan + collateralized loop — NOT NEEDED.** No leverage or collateral; single atomic flashloan; capital requirement is $0 principal.
5. **Cross-chain/non-atomic variant — N/A for exploit** (atomic on Polygon); funding is cross-chain to POL gas only (LI.FI/Layerswap), and repatriation is Across USDC to Ethereum.
6. **Alternatives checked:** Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` premium 5 bps, aUSDC.e liquidity **1,731,266.679061 USDC.e** at block 99932101 (also feasible, fee $0.0042 on 8.36, but unnecessary); Uniswap V3 / QuickSwap pools can flash-swap but not needed. **Final determination: feasible (Balancer V2, fee 0; fork-proven).** Capital is also below budget, so flashloan is optional; package uses it to keep min capital at gas-only.

## 5. Minimum capital and loopability
- **All-in minimum:** principal $0 (flashloan); token acquisition $0 upfront (TETU bought inside tx with borrowed USDC.e); gas 14,892,224 total gas × 275 gwei = **4.0953616 POL ≈ $0.22063** (deploy 13,568,416 gas measured; exit swaps 1,023,808 measured; bridge approve/deposit estimate 300,000); L1 gas ~$0.01622; LI.FI funding fee/slippage ~$0.00742. Funding capital from ETH treasury: **0.0002 ETH ($0.30805) + L1 gas $0.01622 = $0.32427** (yields 5.5803962 POL; leftover 1.4850346 POL = $0.08000 recoverable). **Min capital ≈$0.324**, far under $500; shortfall none.
- **Loopability:** one-shot drain of 12 existing (shop, token) balances; not a time-accruing stream. `loopable=false`, `loops=0` in verdict; internally repeats the 2-call refund per pair. **Binding constraint:** shop balances (fixed at pin) and gas only; after drain shops are empty; no repeat unless new deposits arrive (then re-run re-preflight; not counted). No lock/maturity.

## 6. Maximum profit and siblings
- **Optimized max at live state:** all 12 target pairs drained; gross market value **$21.6259** (USDC.e $13.4692, USDT $3.0971, UNI $4.9834, TETU $0.0207, WPOL $0.0539, DAI $0.0016 at live time). Fork exit swaps produce **21.557188 native USDC** (exit fee/impact ≈$0.0687); Across fee 0.015195 → **21.541993 USDC on Ethereum**; funding/L1/Polygon gas ≈$0.2442 → **net $21.2977 ≈ $21.30**. Optional 0.21 tetuBAL adds only ~**$0.0289 NAV** (0.21 × $0.1376/BPT from Vault pool balances 0.3348 WETH + 17.6106 BAL / 3,766.13 BPT; no DEX pair; excluded). `max_profit_usd=21.30`.
- **Sibling table (all 17 family instances; fresh state block 99932161):**

| Shop | Address | Access | Codehash/version | Live token value / status | Extractable |
|---|---|---|---|---|---|
| v1.0.5b | `0xDeABAd6C...70532` | open | 0x847e73dd... v1.0.5 | USDC.e 8.36 + USDT 1.10 + UNI 1.1 + TETU 591.75 + WPOL 1 + tetuBAL 0.1 | **drained in package (~$18.50)** |
| v1.0.2a | `0xe5752795...69279` | open | 0x416452b7... v1.0.2 | USDC.e 5.00 + USDT 1.00001 + DAI 0.0016 + TETU 11.0022 | **drained (~$8.09)** |
| v1.0.3b | `0x77E3012d...88297` | open | 0x80697e3b... v1.0.3 | USDC.e 0.113 + USDT 1.00 + TETU 397.001 | **drained (~$1.12)** |
| main v1.0.6 | `0x0c9FA52D...49907` | open | 0x9814a6fa... v1.0.6 | tetuBAL 0.11 (~$0.015), AVA 1M no liquidity, spam | excluded (no DEX pair; NAV dust) |
| v1.0.5c | `0xfc401021...82dcc` | open | 0xab1aabe0... v1.0.5 | SACRA 1 (no DEX pair) | $0 |
| v1.0.1a/b/c | `0xcbf113b3...`, `0xc54e7010...`, `0x93916e92...` | open | 0x87b8586b... | empty | $0 |
| v1.0.2b/v1.0.3a/v1.0.3c/v1.0.3d/v1.0.5a | `0x717Cd0...`, `0xb7852f...`, `0x58AB9b...`, `0xc12C8b...`, `0xc0bad1...` | open | various | empty | $0 |
| v1.1.0/v1.0.0a/b/c | `0x603cd2...`, `0xbDE91d...`, `0xDE9aeB...`, `0x3CA8A3...` | restricted | controller `0x6678814c...`, sample EOA `isAllowedUser=false` | restricted (v1.0.0b TETU 2000 ~$0.04 + airdrops) | $0 (not permissionless) |

- **Caps:** live shop balances (no new funds), real DEX/bridge liquidity (deep for stables/UNI/WPOL; thin TETU but dust), gas/bridge fixed costs; no additional sibling deployments: current deployer nonce 18,947 with 0 code-bearing contracts in nonces 18,812–18,960 (checked live), so 17-family remains complete.
- **Duplicate/overlap check:** `pocs/INDEX.csv` line 302 only EX-301 for Tetu Pawnshop; grep of all 416 dossiers and EX-01..EX-223 reports shows no other Tetu Pawnshop/Tetu shop target; no overlap with EX-400/401 (Keys) or EX-371/EX-150. No duplicate GO.

## 7. Timing, locks and maturity
- **Best execution window:** now; all 4 open shops and all 12 target pairs verified at block 99932161 and again fork-proven at 99932975. No oracle/epoch/keeper gate; no permission needed; state is public and static until someone drains or admin changes.
- **Locks >24 h:** none. Funds available immediately in same atomic block via flashloan; exit swaps + Across fill ~7 s; funding via LI.FI ~17 s. `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** T0 (now, 2026-12-30): bridge 0.0002 ETH → POL (~17 s) → deploy `TetuAtomicDeployer` (one tx, ~13.57M gas) → receive tokens → exit swaps (~1.02M gas) → Across native USDC Polygon→Ethereum (~7 s, output 21.541993 USDC). No wait/gate.
- **Risk of waiting:** admin could pause/upgrade/restrict or another searcher drains; execute promptly; preflight aborts on changes.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: shop upgraded/paused/fee-deposit changed or hidden guard | L | H | Live codehash checks for 4 shops; exact balance/deposit checks in `_checkState`; fork test of deployed bytecode; single atomic tx aborts on any change | L |
| Smart contract: ERC20 non-standard (USDT approve/transfer, token fee) breaks drain | L | M | Use approve(0)+max; fork proof sends exact amounts for all 6 tokens; standard tokens only; skip non-standard spam tokens | L |
| Market: token price/slippage moves during exit | M | L | Exit in same/next block via deep pools; fork exit quotes 21.557 USDC; only ~$21 notional; price impact <0.1% for stabels/UNI/WPOL | L |
| Execution: gas spike / RPC failure / nonce/order / deploy revert | M | L | 13.57M gas measured; 16M limit; POL buffer 36% (5.58 POL for 4.095 POL); single atomic tx reverts all-or-nothing; alternate RPC | L |
| MEV/front-run: copycat sees deploy bytecode in public mempool and re-sends with higher gas | M | H | Submit via Polygon Private Mempool or bloXroute `polygon_private_tx`; submit.sh never prints raw tx; atomic single tx; do not use public mempool | M |
| Bridge: LI.FI/Layerswap funding route unavailable; Across paused/delayed/fee change | M | M | Live quotes saved; fallback Across ETH→WETH + seeded POL or CEX POL; Across min/max checked (0.5–562k USDC), fill 7 s; fallback Across USDT/PoS bridge; hold USDC on Polygon if needed | M |
| Regulatory/legal: sanctions/AML, bridge KYC, token treatment | L | M | Permissionless contract calls, no KYC in exploit; small size; normal wallet; CEX fallback may require KYC | L |
| Counterparty/admin: shop owner pauses/restricts or Tetu controller upgrades; rescue before tx | M | H | Execute now; codehash/timestamp preflight; atomic; no dependence on admin action | M |
| Token behavior: TETU buy via QuickSwap thin pool ($106 TVL) or tetuBAL illiquid | L | L | TETU needed only 999.75 (~$0.021); actual swap cost 0.020741 USDC.e; fork-proven; tetuBAL excluded | L |
| Key handling / operational security | L | H | PRIVATE_KEY env only; never printed/stored; unsigned tx JSON uses throwaway sender; ephemeral dry-run only | L |

- **Worst-case loss:** if exploit tx reverts, only gas/funding fees ≈**$0.024** (plus at most 0.0002 ETH funding converted to POL still in wallet ≈$0.30, recoverable). If exploit lands but exit/bridge fails, up to **~$21.54** sits as tokens/native USDC on Polygon (recoverable with retry; not lost), no principal/borrow to repay (flashloan atomic). No key/victim role dependency.

## 9. Execution package
- Files: `broadcast/src/TetuPawnshopDrain.sol` (`TetuPawnshopDrain` + `TetuAtomicDeployer`), `broadcast/script/TetuDrain.s.sol`, `broadcast/test/TetuFork.t.sol`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_tx.json`, `broadcast/foundry.toml`, `broadcast/README.md`, vendored `broadcast/lib/forge-std/` (unlisted).
- **Exact commands:** `cd execution-campaign/reports/EX-301-tetu-pawnshop-closeauctionbid-repeat/broadcast; export POLYGON_RPC_URL=<env>; PIN_BLOCK=0 ./run.sh --dry-run` (6/6 pass; preflight checks). For live: export `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_POLYGON_MAINNET=YES`, set `POLYGON_PRIVATE_RPC_URL` (or `BLXR_AUTH`) and run `./submit.sh`; or guarded `./run.sh --broadcast`. Full commands/env/addresses in `broadcast/README.md`.
- **Preflight/abort:** chain id 137; 4 codehashes; 12 exact balances; Balancer fee 0 and sufficient liquidity; TETU deposit config; owner POL≥4.5; contract `_checkState`/`_drain` revert on any change.
- **Expected output:** single contract creation; logs `atomic_deploy_tx_gas=13,568,416`, `final_usdc_e=13,452,259`, `final_usdt=3,100,010`, `final_dai=1.6e15`, `final_uni=1.1e18+100`, `final_wpol=1e18`, `final_tetu=1,999.5064e18`; after exit swaps `final_native_usdc≈21,557,188`; Across quote `21,541,993` USDC on Ethereum.
- **Simulation/fork evidence:** `evidence/fork_verify.log`, `evidence/dry_run.log`, `evidence/calculations.json`.
- **Private-mempool submission:** `submit.sh` builds raw tx with `cast mktx --create` then `POLYGON_PRIVATE_RPC_URL` `eth_sendRawTransaction` or bloXroute `polygon_private_tx` (`$BLXR_AUTH`), with explicit confirmation. No secrets in files.
- **Rollback/exit plan:** if deploy reverts, state unchanged; only gas lost. If landed, tokens in sender wallet; run exit swaps per README/test then approve/deposit Across SpokePool; if a swap or bridge fails, tokens stay recoverable; retry or use fallback bridge/USDT/keep USDC on Polygon. Never send exploit to public mempool without private route.

## 10. Verdict and reasoning
**GO — `executable_within_budget`.** Decisive numbers: deployed code at 4 open shops unchanged and fork-proven at block 99932975; live balances at block 99932161 = **$21.6259 gross**; single atomic Balancer 0%-fee flashloan tx (fee $0, 13,568,416 gas) executes in fork; exit swaps yield **21.557188 native USDC** (1,023,808 gas); Across quote delivers **21.541993 USDC on Ethereum** (fee $0.0152, ~7 s); all-in costs ≈$0.2442 (gas $0.2206 + L1 $0.0162 + funding fee ~$0.0074 + bridge $0.0152); **expected net now ≈$21.30**, **max $21.30**, **min capital ≈$0.324** (well under $500), no lock/maturity, loopable=false. Confidence MEDIUM because funding/repatriation are live quotes (not executed) and private mempool requires auth; core exploit/exit is fork-proven.
Residual caveats: optional 0.21 tetuBAL (~$0.029 NAV) excluded due no DEX pair; DAI 0.0016 left as dust; bridge deposit gas is 300k estimate; all state is at the fresh pin; do not broadcast if preflight changed. **No broadcast/sign/transfer/move was performed by this analysis.**

## 11. Evidence index
- `evidence/fresh_live_state.json` — all 17 shops codehashes, deposit configs, balances, controllers at block 99932161 (hash `0x55c33964...`); `evidence/restricted_gate_checks.json` — restricted shops sample EOA false.
- `evidence/fork_verify.log` / `evidence/dry_run.log` — 6/6 fork tests at block 99932975, gas and outputs; `evidence/contract_sizes.log` — runtime/initcode sizes.
- `evidence/lender_liquidity_live.json` — Balancer Vault fee 0 and token balances at block 99932101; Aave V3 Polygon premium 5 bps and aUSDC.e liquidity.
- `evidence/prices.json`, `evidence/dexscreener_pools.json` — live prices and DEX pools (UNI, WPOL, TETU, USDC.e/USDT).
- `evidence/funding_quote_lifi.json`, `evidence/lifi_funding_low_probe.json`, `evidence/across_quotes.json` — funding/repatriation raw quotes and min/max limits.
- `evidence/repatriation_quote_across.json` — Across USDC Polygon→Ethereum quote (input 21,557,188 → output 21,541,993; fee 15,195 units).
- `evidence/calculations.json` — exhaustive balance/price/gas/bridge arithmetic and net.
- `evidence/UNVERIFIED.md` — bridge quotes not executed, 300k bridge gas estimate, private-mempool access, tetuBAL/DAI exclusions.
- Anything `UNVERIFIED`: only external live execution items above; no UNVERIFIED blocker to the exploit itself (live state, code, fork drain, fork exit, and exact profit are verified).
