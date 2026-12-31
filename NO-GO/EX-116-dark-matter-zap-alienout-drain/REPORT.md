# EX-116 — Dark Matter — Fantom

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:12Z (Fantom block 124503754, hash `0x000574da000009d63ea9fbbf4a51a3b5820407e9a1c9d07dfbc661dc2bc4d32b`, timestamp 1798141932)
**Dossier:** `extractables/executable_now/EX-116-dark-matter-zap-alienout-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live: deployed `Zap` at `0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3` has no caller/parameter auth in `alienOut`, so any EOA can deploy a fake LP/router and drain its native FTM, DMD, and WETH in one atomic transaction. At fresh pin 124503754 the exact custody is unchanged from dossier pin 124494612 (`1.997357594596050927 FTM`, `2107.452540187603953749 DMD`, `0.000032869737984977 WETH`), codehash unchanged (`0x718e9230...32d44`), fork-proven.

However, **live gross is only $0.04784** at best-exit quotes, not the dossier's $0.122043: DMD exits for 0.59035 FTM (not $0.03357) and depegged Fantom WETH exits for 0.01082 WFTM = $0.000199 (not $0.049). Gas is $0.000030. In-chain net is **$0.04781**, below the $5 floor by ~105x. Worse, from an ETH treasury every funding/repatriation route costs at least one Ethereum L1 transaction (~$0.085 at pin) or a CEX minimum 7.43 FTM (~$0.137), so **ETH-treasury net is negative (≤ -$0.037, worse after repatriation); profit cannot be repatriated economically**.

## 1. Dossier re-derivation against live state

- **Chain/addresses:** Fantom Opera chain id 250. Zap `0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3`, owner `0x1173581baCC46453A2E83550C03FA8B996644b1C` (MasterChef feeAddress), DMD `0x90E892FED501ae00596448aECF998C88816e5C0F`, WETH `0x74b23882a30290451A17c44f4F05243b6b58C76d`, WFTM `0x21be370D5312f44cB42ce377BC9b8a0cEF1A4C83`.
- **Code/state:** runtime bytecode 18,125 bytes, codehash `0x718e9230588d04e2b489db8d66a7bab979c1e445dd637f319bd9755a93832d44` identical at old pin 124494612 (hash `0x000574d2...d1696`, ts 1798036303) and fresh pin. `owner()` unchanged. No proxy/upgrade/pause. All three balances match dossier byte-for-byte.
- **Bug path in deployed code (re-derived by executing bytecode at fresh pin):** `alienOut(address _from, uint256 amount, address routerAddr, address _recipient)` accepts attacker-controlled fake LP (`token0`/`token1` arbitrary), attacker router, and recipient. With `amount = 0`, fake LP `transferFrom` returns true, then Zap calls fake LP `token0()`/`token1()` and grants `type(uint256).max` allowance from Zap to attacker router for those tokens (`_approveTokenIfNeeded`). Fake router `removeLiquidityETH` returns `amtETH = zap.balance`; Zap calls `TransferHelper.safeTransferETH(_recipient, amtETH)` from its own native balance. Attack router then `transferFrom(Zap, attacker, balance)` pulls DMD/WETH using the granted max allowance.
- **Live reads:** `Zap.balance = 1997357594596050927` wei; `DMD.balanceOf(Zap) = 2107452540187603953749`; `WETH.balanceOf(Zap) = 32869737984977`; `WFTM.balanceOf(Zap) = 0`. Raw calls in `evidence/raw_rpc.json` and `evidence/live_state.json`.
- **Fork proof:** dossier PoC re-run at fresh pin PASS (`evidence/fork_poc_fresh.log`, gas 1,240,976, drains exact amounts). New single-tx broadcast contract `ZapDrainer` fork test PASS (`evidence/fork_drainer_test.log`, gas 1,071,967) and dry-run simulation PASS (`evidence/dry_run.log`, 1,282,828 gas).

### Difference table (dossier vs live)

| Item | Dossier at 124494612 | Live at 124503754 | Difference |
|---|---:|---:|---|
| Zap native | 1,997,357,594,596,050,927 wei | same | 0 |
| Zap DMD | 2,107,452,540,187,603,953,749 wei | same | 0 |
| Zap WETH | 32,869,737,984,977 wei | same | 0 |
| Owner / codehash | `0x1173...` / unchanged | same | 0 |
| FTM price | $0.019718639 | $0.018409578 (CoinGecko; DefiLlama WFTM $0.024990213) | -6.6% (base) |
| DMD exit value | mark $0.03357 | live DEX quote $0.01087 (0.59035 FTM) | dossier 3.1x high |
| WETH exit value | ETH-mark $0.04908 | live pool exit $0.000199 (0.01082 WFTM) | dossier ~246x high |
| Gross value | $0.122043 | $0.047838 base / $0.064938 upper | dossier 2.55x high |
| Gas cost | ~$0.000003 (claimed) | $0.0000299 (1,582,828 gas incl swaps) | dossier ~10x low (still dust) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Fantom:** (a) **Squid Router / Axelar** supports Fantom chain id 250 (Axelarscan `getChains` confirms gateway `0x304acf330bbE08d1e512eefaa92F6a57871fD895`, native FTM); exact quote/fee/min UNVERIFIED because Squid API DNS failed and LI.FI `/v1/chains` supports only `[1,56,43114,146]` and excludes Fantom 250. (b) **CEX** FTM on Fantom: Binance disabled FTM Fantom deposits/withdrawals after the Sonic migration (Jan 2025 announcement); third-party listings show BingX/Bitget/Bybit Fantom withdrawal minimums of ~7.15–12 FTM ($0.132–$0.221) with 0.05–12 FTM fees — minimum alone exceeds total exploit gross $0.0478. (c) **Portal/Wormhole** USDC Ethereum -> USDC.e Fantom then Spooky swap to WFTM: requires an Ethereum L1 deposit tx; at pin L1 gas 278,141,518 wei, 200k gas = 0.00005563 ETH = $0.0851, already 1.78x gross before Wormhole fee/Fantom claim/Spooky swap. No atomic bridge; minutes.
- **Fantom -> ETH:** (a) CEX deposit FTM Fantom -> sell -> withdraw ETH on Ethereum: ETH withdrawal fixed fee (~$0.45–$1.50 typical) plus minimum/trade thresholds > total gross; Binance route disabled. (b) Spooky swap FTM/DMD/WETH -> USDC.e -> Portal/Wormhole/Squid to Ethereum: destination claim needs L1 gas ≥$0.085 at pin, > gross $0.0478. (c) Squid/Axelar legacy Opera route UNVERIFIED and Fantom Opera declared legacy infrastructure (FTM->S Opera bridge closed 2026-06-30).
- **Gas token:** local gas is tiny (`0.001622 FTM = $0.0000299`), but obtaining it from ETH costs ≥$0.085 (L1 tx) or ≥7.43 FTM CEX minimum. **Net repatriated value after costs is negative**; even local in-chain value is $0.0478.
- **Fallback:** if user already has Fantom dust, no bridge is needed to run the exploit, but the $0.0478 proceeds still cannot justify any L1/CEX withdrawal.

## 3. Private mempool / front-running

- Fantom Opera is EVM with public RPC gossip. **No verified Flashbots Protect/MEV Blocker/sequencer-private endpoint is documented for Fantom**; do not invent one. Use your own Fantom node or direct RPC (`RPC_URL`) and submit the single atomic creation transaction promptly.
- **Copycat analysis:** the entire drain is in `ZapDrainer`'s constructor, so there is no intermediate state to sandwich. A searcher seeing the pending tx in a public mempool could copy the same deployment with higher gas and drain Zap first; the victim tx would then revert or drain zero. Profit ($0.048) is far below MEV economics, and worst-case loss is gas (~0.0013 FTM). Private submission via a verified bloXroute BDN endpoint is optional if available in your account tier (not verified for Fantom here).

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** **not needed — required token principal is 0.** `alienOut` is called with `amount = 0`; the only deployed inputs are tiny `FakeLP`/`FakeRouter` contracts paid in gas. `flashloan_fee_usd = 0`.
- **Provider checks at pin:** canonical Aave V3 Pool `0x87870Bca...` has no code on Fantom (`code_size=0`); canonical Uniswap V3 factory `0x1F98431c...` has no code; canonical Balancer V2 Vault `0xBA122222...` has only 1,456 bytes and `getProtocolFeesCollector()` returns `0x` (no usable flashloan interface verified). SpookySwap V2 pairs exist with WFTM liquidity: DMD/WFTM pair `0xF10f...` holds 3,696.044976 WFTM; WETH/WFTM pair `0xf070...` holds 239,856.571 WFTM. If a WFTM flash swap were desired, the pair interface supports it, but there is no borrowed asset in this exploit; native gas must be prepaid by the EOA and cannot be flashloaned inside the transaction that pays its own gas.
- **Acquisition-only flashloan:** N/A — no token/LP/position acquisition before the drain; attacker deploys fake contracts only.
- **LP/receipt/PT flashloan:** N/A — no real LP, receipt, or PT token is used; fake LP is attacker-deployed and returns constants.
- **Flashloan + collateralized loop:** N/A — no collateral, debt, or loop; single call drains existing custody.
- **Cross-chain / non-atomic substitute:** N/A — exploit is atomic on Fantom in one transaction; non-atomic only relates to uneconomic funding/repatriation.
- **Final determination: unnecessary (zero principal; gas-only 0.001622 FTM = $0.0000299); `flashloan_feasible=false`, provider `none needed`, fee $0.**

## 5. Minimum capital and loopability

- **All-in minimum from ETH treasury:** at least one Ethereum L1 transaction to fund Fantom gas at pin = 200k gas × 0.278141518 gwei = 0.00005563 ETH = **$0.08512** (if bridge/CEX fee were zero; actual route fees/minimums higher, e.g. CEX minimum 7.43 FTM = $0.1368). Local in-chain capital = gas only 0.001622 FTM = **$0.000030**; zero token principal.
- **Fits $500?** Yes trivially (min_capital_usd set to the $0.08512 all-in funding lower bound) — capital is not the blocker; economics are.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Zap holds a fixed one-time custody pot; after one drain Zap balance is zero. New value would need a new external transfer to Zap; there is no protocol inflow or repeat function. Stop condition: single transaction drains all three assets; no second loop exists.

## 6. Maximum profit and siblings

- **Optimized/live-capped max:** the exploit can only drain what Zap holds. Best live exit quotes: native `1.997357594596050927 FTM` + DMD `0.590349768301259227 FTM` (best route DMD->USDC->WFTM; direct 0.588896; DAI route 0.587916) + WETH `0.010818776566684831 FTM` = `2.598526139464 FTM`. At base FTM `$0.018409578` = `$0.047838` gross; gas `$0.000030` => **max in-chain net $0.047808**. Upper FTM price `$0.024990213` gives `$0.064908`. No larger size route because balances are fixed; exit liquidity is sufficient for full size (2.6 FTM against pair reserves quoted) but value is dust.
- **Siblings table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---:|---|
| Zap `alienOut` | Fantom | `0x0027...78d3` | 1.9974 FTM + 2,107.45 DMD + 0.00003287 WETH | $0.04781 in-chain | LIVE, fork-proven 124503754 | `live_state.json`, `fork_*.log` |
| MasterChef | Fantom | `0x7c36...a7a4` | 5,097,045.55 DMD + 0.03358 WETH | 0 | audited MasterChef; no unprivileged path in lineage sweep | `live_state.json` |
| DMD lotteries | Fantom | `0x6862...`, `0xf1c2...`, `0x07c7...` | 0.4/6.4/0.2 FTM + 3,928/2,984/354 DMD | 0 | `fulfillRandomness` public fairness bug only; exits owner-gated | `live_state.json` |
| Gnosis Safe | Fantom | `0x0631...2428` | 0.25358 FTM + 312,998 DMD | 0 | 2/5 initialized nonce 112 | `live_state.json` |
| Legacy staking | Fantom | `0xaae8...8735` | 48 DMD, paused/owner renounced | 0 | paused | `live_state.json` |
| Cross-chain siblings | other | none | DefiLlama chains only Fantom; 67 addresses all Fantom | 0 | no other chain deployment found | `addresses/dark-matter.json`, `siblings.json` |

- **Duplicates/overlaps:** grep across 223 `pocs/INDEX.csv` and all extractable dossiers finds only EX-116 for Dark Matter/DMD/Zap; no overlap with prior EX-01…EX-83 reports.
- **Cap:** live Zap custody and realizable exit price; no protocol-owned vault in scope can add value.

## 7. Timing, locks and maturity

- No gate, epoch, oracle print, keeper, victim, or privileged action: `alienOut` is permissionless at any block; best execution window is immediately at any pinned state.
- No lock or maturity: `maturity_days=0`, `maturity_date=""`. Funds never enter a lock; drain is atomic in one transaction.
- **Execution calendar:** T0 preflight (chain-id 250, codehash, owner, balances) → single deployment tx in block N (atomic drain) → T0+minutes optional Spooky swaps DMD/WETH→WFTM → hold/accept dust or stop (repatriation uneconomic). No maturity wait or shortcut needed.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Zap path changed/fixed/upgraded or hidden guard | L | H | Preflight codehash/owner and fork simulation immediately before any tx; abort on change | codehash unchanged at pin |
| Smart contract: negative control/ABI mismatch or fake router returns wrong type causing revert | L | L | Fork PoC and atomic drainer test PASS; simulation before broadcast | low |
| Market: FTM/DMD/WETH exit price moves or pool reserve changes | H | M | Re-quote Spooky `getAmountsOut`; keep small; worst case exit value lower, still dust | profit already << $5 |
| Market: DMD/WETH liquidity/config or token behavior changes (fees/blacklist) | M | L | Use live quotes; DMD standard ERC20; WETH pool depegged; swap with amountOutMin | residual pool risk |
| Execution: RPC failure, wrong chain-id, nonce/gas, key handling | M | L | run.sh chain-id/codehash/balance preflight; private env keys only; `--slow`; abort on failure | gas loss ~0.0013 FTM |
| MEV/front-running: copycat drains Zap first from public mempool | M | L | Own node/direct RPC, single atomic tx, submit promptly; no verified private Fantom relay; profit below MEV economics | if copied, only gas lost |
| Bridge/repatriation: Squid/Axelar route unavailable/deprecated; CEX withdrawals disabled; L1 gas | H | M | Do not rely on bridge; quantify local value; fallback own Fantom funds only; report UNVERIFIED quotes | no viable ETH exit; net negative |
| Regulatory/legal: unauthorized drain characterization, sanctions/KYC on CEX route | M | H | Read-only analysis, NO-GO; do not broadcast; avoid CEX/KYC exposure | no execution recommended |
| Counterparty/admin: owner feeAddress/timelock cannot stop alienOut; no proxy | L | M | Owner is feeAddress, not attacker; code immutable non-proxy; verify owner | none material |
| Worst-case loss: failed deployment gas ~0.0013 FTM ($0.000024) + funding tx/CEX route $0.085–$0.137; no principal locked | M | L | Dry-run first; no token principal; abort on preflight mismatch | worst loss ~$0.09–$0.14 if attempted from ETH treasury |

## 9. Execution package

- **Files:** `broadcast/src/ZapDrainer.s.sol` (`ZapDrainer` + `DarkMatterZapDrainScript`), `broadcast/test/ZapDrainerFork.t.sol` (fork test), `broadcast/unsigned_tx.json` (unsigned CREATE data, value 0, gas `0x13930c`), `broadcast/run.sh` (preflight + dry-run), `broadcast/submit.sh` (explicit confirmation gate + broadcast), `broadcast/foundry.toml`, `broadcast/README.md`.
- **Commands:** `export RPC_URL=...; export PRIVATE_KEY=...; export FORK_BLOCK=124503754; ./run.sh --dry-run`; after reviewing output `CONFIRM_BROADCAST=YES ./submit.sh`. `run.sh` never passes `--broadcast`; `submit.sh` requires `CONFIRM_BROADCAST=YES`, re-runs preflight/simulation, then broadcasts one atomic deployment tx. Keys only from env; no secrets in files.
- **Preflight/abort:** chain-id 250; codehash exact `0x718e...32d44`; owner exact `0x1173...`; Zap native ≥1.5 FTM, DMD ≥2,000 DMD, WETH ≥0.000032 WETH; sender FTM ≥0.01; simulation must succeed.
- **Expected output:** `ZapDrainer` deploy drains `1,997,357,594,596,050,927` wei FTM + `2,107,452,540,187,603,953,749` wei DMD + `32,869,737,984,977` wei WETH to sender; gas ~1.28M. Optional swaps via Spooky router yield ~2.5985 WFTM (~$0.0478).
- **Private-mempool submission:** no verified Fantom private relay; direct/own-node RPC, single atomic tx; do not use explorer relay.
- **Rollback/exit plan:** deployment atomic; revert loses only gas. If it lands, assets are in sender EOA with no lock; swap or hold. No second drain expected after success; re-simulate if Zap receives new funds.

## 10. Verdict and reasoning

**NO-GO (`no_go`)** — decisive verified blockers:
1. **Economics far below floor:** max in-chain net at live quotes is **$0.047808** (`2.598526 FTM`), 105x below the $5 minimum; dossier $0.122043 is 2.55x overstated because DMD/WETH exit values are far lower than mark prices.
2. **Treasury funding/repatriation negative:** one Ethereum L1 funding tx (~$0.085 at pin) already exceeds gross $0.0478; all-in round-trip is worse (≤ -$0.037 optimistic before repatriation, ~ -$0.12 with two L1 txs); CEX minimum 7.43 FTM (~$0.137) exceeds gross and Binance Fantom withdrawals are disabled; LI.FI excludes Fantom and exact Squid/Axelar quote UNVERIFIED; Fantom Opera bridge deprecated.
3. **No loop:** one-time custody pot `1.997 FTM + 2107 DMD + 0.00003287 WETH`; after drain no repeat.
4. **Bug real, not false positive:** codehash/owner/state unchanged and fresh fork tests PASS; this is an economic/repatriation NO-GO.
- **What would change the verdict:** Zap receives enough new FTM/DMD value that gross exceeds $5 **and** a live low-fee ETH<->Fantom route is verified with fees/minimum << extractable value; then re-simulate and re-evaluate. Current state fails decisively.

## 11. Evidence index

- `evidence/block_pin_124503754.json` — fresh block header/hash/timestamp, zap state/code sizes, raw envelope.
- `evidence/live_state.json` — fresh/old balances, codehash, owner, pair reserves, router quotes, token metadata, DMD state, sibling balances, provider checks, prices, L1 gas.
- `evidence/raw_rpc.json` — all raw RPC requests/responses used at pins (Fantom drpc, Ethereum publicnode).
- `evidence/exit_liquidity.json` — pair reserves/quotes proving actual DMD/WETH/native exit value.
- `evidence/calculations.json` — exact arithmetic: gross, gas, net, dossier reconciliation, bridge/repatriation, flashloan.
- `evidence/flashloan_proof.json` — all flashloan hypotheses and provider checks.
- `evidence/bridges.json` — ETH->Fantom and Fantom->ETH routes/fees/time/failure modes, L1 gas.
- `evidence/siblings.json` — sibling/lineage table and duplicate check.
- `evidence/dossier_reconciliation.md` — claim-by-claim difference table.
- `evidence/fork_poc_fresh.log` — dossier PoC re-run at block 124503754.
- `evidence/fork_drainer_test.log` — broadcast `ZapDrainer` fork test PASS at 124503754.
- `evidence/dry_run.log` — `forge script` preflight dry-run simulation (1,282,828 gas).
- `evidence/unverified.json` — Squid/Portal/CEX exact quotes and WETH redemption UNVERIFIED with blockers.
