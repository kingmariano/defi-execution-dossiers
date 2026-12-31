# EX-365 — MoonPie — Asset Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:22:53Z / Asset Chain block 2263857 (`0x0000162c000018d2a681eca18043182d93354d3f78b7aa5d34fb74b26362e2a8`)
**Dossier:** `extractables/executable_now/EX-365-moonpie-reinit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is live at fresh Asset Chain block **2263857**: both V2 MoonPie exchange clones (`__initialize` has no initialized guard) and legacy SafeLaunch clones accept attacker-controlled re-initialization. We re-derived and **expanded** the dossier’s result: 2 V2 clones hold **0.001788630031055982 xRWA** (drained via teamAllocation=100%), and 15 legacy clones hold **6.8300439 xRWA**; each legacy sub-1-token balance is fully extractable by topping up to 1 whole xRWA and buying 1 whole token with a fake payment token (fork-proven on all 15 clones, dry-run passes). Total extractable **6.831832530031 xRWA**. At the live Uni V3 xRWA/USDT price **$0.001478** (the stale oracle says $0.012639, 8.55× overstated), gross is **$0.01007**; after DEX fee/gas net is **$0.01006**, and net to the ETH treasury is **$0** after bridge/claim gas. This is ~500× below the $5 floor and one-shot. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain/addresses:** Asset Chain chain id 42420 (native gas token RWA, 18 decimals; Blockscout coin price $0.00054857; gas price 1,025,012,000 wei = 1.025 gwei). V2 factory `0xac50ee7504C2609163C964dBE29933BefC54c056` (codehash `0x0a3967da…ca9`), V2 exchange impl `0xcF31fe9Fd2FaB5Dc0cC20Fa8BD5f616038B0E5c3` (`0xe4190ecf…0686`), V2 token impl `0x170e9214737C33668Fed9150e5412e90B4B6Fbf9`. Legacy factory `0x43264B907cE6A8214403F0a08Bb7Ee97ff7E0390` (`0x23f1e53c…2116`), legacy exchange impl `0x7e4064d6fC0961aa908C1f2EE9c605ab8ae26E40` (`0x1587b9c1…fec9`, unverified; Heimdall decompiled), legacy token impl `0x1a6c456Ac6130c2EB1D7Bc67D8d77A9c21376240`. `xRWA` `0x02afe9989D86a0357fbb238579FE035dc17BcAB0` (`0xb1eacea0…2f36`, 18 dec, totalSupply 12,059,137.043351e18, `isLockActive=false`, `TOKEN_ORIGINAL=0x3096e7BFd0878Cc65be71f8899Bc4CFB57187Ba3` Arbitrum, `CHAIN_ID_ORIGINAL=42161`). All codehashes/sizes match dossier; no upgrades.
- **Bug path verified in deployed bytecode + fork:** (1) V2 clone `__initialize` selector `0x388d5ca2` sets owner/feeReceiver/paymentToken, sets `teamWallet=initialBuyer`, `teamTokensPurchased=maxSupply*teamAllocationPercentage/100`, and calls `IERC20(token).transfer(teamWallet, teamTokensPurchased)`. With `token=xRWA`, `maxSupply=clone balance`, `teamAllocationPercentage=100`, `paymentToken=fake`, `initialBuyer=attacker`, it transfers the clone’s entire xRWA balance. (2) Legacy `__initialize` selector `0x4e1ed5b2` + `buyTokens` selector `0x3610724e`: quote selector `0xac762957` returns whole-token amounts; with fake payment (transferFrom returns true) and `token=xRWA`, a clone whose balance is <1e18 cannot sell whole tokens until topped up to 1e18. Sending `1e18-balance` xRWA then `buyTokens` with the exact 1-token payment threshold (per-clone values in `evidence/legacy_topup_thresholds.log`) transfers **1e18 xRWA** back to the attacker, netting the clone’s stranded balance. All 15 legacy unlocks were executed in fork/dry-run; total gain equals **6,831,832,530,031,055,982** raw exactly.
- **Live state at pin (raw in `evidence/asset_chain_live_state.json`):** factories emitted exactly 28 V2 + 16 legacy `TokenDeployed` logs, latest block 1748603, zero new deployments between dossier pin 2258073 and live pin 2263857 (and none in old factory `0x52A8…B914`). All 44 exchange clones were re-read: total xRWA **6,831,832,530,031,055,982** (V2 `1,788,630,031,055,982` on 2 clones; legacy `6,830,043,900,000,000,000` on 15 clones), 27 clones hold 0 xRWA, native balances 0, original-token balances **43,996,244,176,800,000,000,000,000,000 raw** (43.996B tokens).
- **Exit liquidity check:** xRWA/USDT Uni V3 fees 100/500/3000/10000 queried on factory `0xa9d53862D01190e78dDAf924a8F497b4F8bb5163`. Only pool with real liquidity is fee 3000 `0xD3133BC015E20DDbeF61205e8Cf1A577f966AB15`: `liquidity=292,645,625,359,719,539,613,092`, xRWA 5,446,382.817, USDT 7,569.228, sqrtPriceX96 `3045966077301452623228477863` → **0.001478056232826002 USDT/xRWA**. Oracle `0x67dFd90607711e98475e70f8B1B30A569d28D5Dc` (`getLatestPrice`) returns 12,639,393,948,786,844 ($0.012639) but `updatedAt` 1790798402 = **2026-09-30T20:00:02Z** (stale 90 days) and 8.55× above DEX. Arbitrum original RWA/WETH 3000 pool `0x066b28f0c160935cf285f75ed600967bf8417035` has 5,226,321.738 RWA / 4.699 WETH → **$0.001409/RWA** at Chainlink ETH/USD $1,567.17; consistent with Asset Chain DEX, confirming oracle overvaluation. All 44 original launched tokens have **zero Uniswap V3 pools** vs xRWA or WETH across fee tiers 100/500/3000/10000 → no observable exit; realizable $0.
- **Historical anchor:** representative tx `0xcf8c12534c8b727eebb73c664b64f25e204fa1830ad961ba7c127860a81247e6` at block 2106800 exists (`evidence/asset_chain_live_state.json` historical_tx_anchor), consistent with prior attacker 0xD7F474… at blocks 2106715–2106800.
- **Difference table:**

| Claim | Dossier (block 2258073) | Live (block 2263857) | Difference |
|---|---|---|---|
| V2 residual xRWA | 0.001788630 xRWA | 0.001788630031055982 xRWA | unchanged |
| Legacy xRWA | 6.8300439 xRWA, “sub-1-token not extractable” | 6.8300439 xRWA, **all extractable via top-up to 1 whole token + fake-payment buyTokens** | dossier false negative; +$0.010 DEX value (or +$0.086 oracle value) |
| Total extractable | 0.00178863 xRWA (≈$0.00002261 oracle) | **6.83183253 xRWA** (DEX $0.01010 / oracle $0.08635) | 3,820× more xRWA than dossier claimed |
| xRWA price | oracle $0.012639 | DEX $0.001478 (Arbitrum $0.001409); oracle stale | oracle 8.55× overstates realizable value |
| Clone count/new deployments | 44 (28 V2 + 16 legacy) | 44, no new logs since block 1748603 | unchanged |
| Legacy clone hash in summary | evidence_summary said `0xcb7b00…` (actually token clone) | exchange clone codehash `0xb6597675…fb41` (matches dossier line 18) | dossier prose correct; summary file wrong field |
| Gas/price economics | tiny, oracle-valued | min capital $0.000033; net $0.01006 on Asset Chain; $0 to ETH | corrected live numbers |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Asset Chain:** Asset Chain Native Bridge (`https://bridge.assetchain.org`). Verified live via public RPC: Ethereum source `BridgeAssistMintUpgradeable` USDC `0x85FCf4D25895Eeb5306643777F1205331415F51a`, USDT `0x26fa2991f15473B3502D767b49e5805753b8F7F8`, WETH `0x1B2322a56f43DBDcB19fcd97527EeB734EEeD119`; Asset Chain destination USDC `0xA6c8B33edD4894E42d0C5585fEC52aAC6FF9147d`, USDT `0x196434734f09DFE6D479b5a248a45cfbe516382a`, WETH `0x32cA10Bb1af2535937b8D84aAA6DBfe95dc15A5d`. Live reads: feeSend=0, feeFulfill=0, paused=false, 3-relayer consensus, `limitPerSend` USDC 1e12 raw (1M USDC), USDT/WETH 1e24 raw, xRWA 1e25 raw; `exchangeRateFrom("evm.42420")=1` for ETH-side USDC/USDT/WETH, AC-side USDT→evm.1 rate 1e12 (18→6 decimals), xRWA→evm.42161 rate 1. Source Ethereum gas (~$0.3–$2) plus destination claim/relayers dominates. Fallback MoonPieV2 bridge proxy `0x3ef2Dfe905502b82b1f47bCF5D4B13C0Fc7CE10f` (impl `0x13cC0012863C34f7ba7ff4da6Ad79bdA65B70276`, ABI bridge, no launchpad bug), another bridge, or CEX. `evidence/bridge_route_live_reads.json`.
- **Gas-token acquisition:** bridge USDC/USDT/WETH from Ethereum, then swap to native **RWA** gas on `swap.assetchain.org` (native RWA ~$0.00054857; gas 1.025 gwei). Native RWA has no direct BridgeAssist entry in the frontend map; swapping from bridged USDT/USDC/WETH is the route.
- **Asset Chain → ETH:** sell extracted xRWA → USDT on Uni V3 pool `0xD313…AB15` (0.3%, ~0.01007 USDT), then `BridgeAssist` USDT `0x1964…382a` `send(amount, "evm.1")` (rate 1e12, min amount/exchangeRate ≥10,000 ⇒ min 0.01 USDT for 18-dec source; 0.01007 USDT is barely above min) → relayer-signed `fulfill` on Ethereum USDT assist `0x26fa…F7F8` (Ethereum gas ≥ several cents to dollars > $0.0101 profit). Alternative: bridge xRWA 1:1 to Arbitrum via AC assist `0x14d65D3E8491E51742a237Ce84993897bBA13131` → Arbitrum assist `0x5116990d844bda038DBD037D943FcB7481b5Fee7`, sell on Arbitrum RWA/WETH pool `0x066b…035` at ~$0.001409/RWA; gross ~$0.0096 net before Arbitrum claim/sell gas (not better). Fallback MoonPie bridge or CEX.
- **Net repatriated value:** **$0** / negative after any Ethereum-side gas or bridge claim; even the best on-chain Asset Chain realization is **$0.01006**. Fixed bridge/claim costs exceed the entire prize by >10×.

## 3. Private mempool / front-running

- **Non-EVM-style ordering environment:** Asset Chain is a Fantom-Lachesis aBFT EVM L1; there is no documented Flashbots Protect / MEV-Blocker public relay. Mitigation: submit through your own validator/node RPC (`PRIVATE_RPC_URL`), keep the per-clone `__initialize`/`buyTokens` calls atomic per tx, pre-fund top-up xRWA, and submit in the sorted order in the script. Exact command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_01_USD PRIVATE_KEY=<env> PRIVATE_RPC_URL=<env> ./run.sh --broadcast` (env names only).
- **Copycat/front-run analysis:** `__initialize` is permissionless; any observer can call it first on a clone once they see the calldata, and the first caller takes that clone’s xRWA/ownership. Because the prize is only ~$0.01 total and the top-up is recoverable only by the successful buyer, the economic incentive to front-run is tiny; worst-case loss is gas (~$0.00001) plus a stranded top-up on one clone (~$0.0014 at DEX). No key/signature/private order flow to steal. Ranking by highest balance first minimizes top-up capital and exposure.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (xRWA):** Feasible lender verified live: Uniswap V3 xRWA/USDT 3000 pool `0xD3133BC015E20DDbeF61205e8Cf1A577f966AB15` holds **5,446,382.817089668232526079 xRWA** and supports `flash(recipient, amount0, amount1, data)` with fee 0.30% (3000/1e6). Needed top-up after V2 drain = **0.015785169968944017 xRWA**; flash fee = 0.01578517×0.003 = **0.0000473555 xRWA = $0.000000070**; repayment = **0.0158325255 xRWA**; repay from final 6.8476 xRWA sale in same tx. This is technically feasible but **unnecessary** because own capital is only **$0.0000234** (far under $500) and the callback/contract adds complexity/gas.
2. **Acquisition-only flashloan:** Equivalent to the xRWA flash above (flash the 0.0157852 xRWA, unlock clones, sell 6.85 xRWA, repay 0.01583 xRWA in the same tx). Same net ~$0.010, same $0.00000007 fee; unnecessary given the $0.000023 capital is dust.
3. **LP/receipt/PT token flashloan:** Not applicable — the position is a spot xRWA balance inside exchange clones, not an LP/PT/receipt token; the exit is a spot DEX swap, and no receipt token is needed.
4. **Flashloan + collateralized loop:** Not applicable — no collateral, no debt, no yield/loop; the balance is one-shot and consumed when each clone is drained.
5. **Cross-chain / non-atomic variant:** Not applicable to the exploit itself (Asset Chain-local, each clone call atomic); cross-chain only matters for payout and is uneconomic because Ethereum/Arbitrum claim+sell gas ≥ prize. Best non-atomic funding is simply buying 0.015785 xRWA with ~$0.000023 own USDT before the run.
6. **Final determination:** **Unnecessary (capital is dust):** exact working capital $0.0000234 + gas ~$0.00001 = **$0.0000334**, <$500; feasible Uni V3 flash exists but adds a fee/contract with no economic benefit; total net stays $0.01006.

## 5. Minimum capital and loopability

- **All-in minimum (Asset Chain):** after V2 drain gives 0.001788630031 xRWA free, buy **0.015785169968944017 xRWA** on the USDT 3000 pool = **$0.000023401** (incl. 0.3% fee), plus native RWA gas for ~17–20M gas at 1.025 gwei ≈ 0.02 RWA = **$0.000011** (total ≈ **$0.0000334 USD**). Fits $500 trivially. From ETH treasury, ETH source gas/bridge/claim costs >$0.50–$1, so all-in is >$0.50 and net is negative; minimum ETH→AC practical bridge amount is far above $0.01.
- **Loopability:** **not loopable** (`loops = 0`). Binding constraint is the finite per-clone xRWA balance (total 6.83183253 xRWA) on 17 clones; after one pass, all 17 balances are 0 and no time accrual/epoch/reward stream exists. New accidental xRWA transfers to clones would become sweepable, but there is no permissionless live stream to accrue. Stop condition: all 44 clone balances zero (17 drained; 27 already zero).

## 6. Maximum profit and siblings

- **Optimized size:** fixed by live state — **6.831832530031055982 xRWA** total (V2 0.001788630031055982 + legacy 6.8300439). At live DEX price $0.001478056, spot value **$0.0100978**; selling 6.8476177 final xRWA after the initial 0.01578517 purchase yields **$0.0100908** USDT (0.3% fee), minus $0.0000234 initial buy and ~$0.00001 gas = **net $0.010057 USD**. At stale oracle $0.012639 it would be $0.08635, but that is not realizable (no oracle-priced redemption; DEX/Arbitrum ~$0.0014–0.00148). Max to ETH treasury **$0**.
- **Sibling table:**

| Target | Chain | Address | TVL / live balance | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| V2 exchange clone 1 | Asset Chain | `0x752B…d08b` | 1,682,685,485,759,220 raw xRWA | $0.0000025 DEX / $0.0000213 oracle | LIVE, fork/dry-run drained | `asset_chain_live_state.json`, `fork_test.log` |
| V2 exchange clone 2 | Asset Chain | `0x9517…89fD` | 105,944,545,296,762 raw xRWA | included above | LIVE, drained | same |
| Legacy clone 0x160f… | Asset Chain | `0x160f…5eB1` | 0.9824262 xRWA (max) | $0.00145 DEX / $0.0124 oracle | LIVE, topup-unlock fork-proven | same, `legacy_topup_thresholds.log` |
| Other 14 legacy clones | Asset Chain | 14 addresses in report/evidence | 5.8476177 xRWA combined | $0.00865 DEX / $0.0739 oracle | LIVE, dry-run all 15 drained | same |
| Other 27 clones | Asset Chain | 28 V2 + 16 legacy total | 0 xRWA each | $0 | scanned at pin | `asset_chain_live_state.json` |
| Original launched tokens | Asset Chain | 44 token addresses | 43.996B tokens held by clones | $0 realizable | fork drains whole tokens with fake payment but 0 Uni V3 pools (xRWA/WETH all fee tiers) | `asset_chain_live_state.json` original_token_v3_pools=[] |
| Same factories/impls other chains | ETH/Arbitrum/Base/BSC/Bitlayer | `0xac50…`, `0xcF31…`, `0x7e4064…` | 0 code bytes at all tested chains | $0 | no launchpad sibling found; only MoonPieV2 bridge proxies (`0x9d5d…` Base, `0x3B03…` Arbitrum) distinct ABI | `sibling_chain_code_checks.json` |

- **Cap:** fixed on-chain xRWA balance × DEX price (~$0.0101 gross) and no exit for original tokens. No sibling ≥$5.
- **Duplicate/overlap:** `pocs/INDEX.csv` contains only EX-365 for MoonPie; no EX-01..EX-223 report overlaps MoonPie (grep of `execution-campaign/reports` returns only unrelated “zap” in EX-280). Cross-chain MoonPieV2 bridge proxies share ABI/name but are bridge contracts (`MoonPieV2`) with no `__initialize` launchpad bug and zero native balances per dossier; our code checks found only bridge proxies on Base/Arbitrum and no factory/impl code elsewhere.

## 7. Timing, locks and maturity

- **Gate:** none — `__initialize` is permissionless and callable immediately; no epoch/oracle/keeper/victim/holder action. Only ordering competition: be first to each clone. Oracle price is stale but does not gate `__initialize`/`buyTokens`; legacy buy uses oracle but fake payment means no real cost; quote thresholds fixed at pinned state.
- **Locks >24 h:** none (`maturity_days = 0`, `maturity_date = ""`). No way to accrue more over time; balances are static unless someone else transfers xRWA into clones (not a permissionless stream).
- **Dated calendar:** T0 now → pre-buy 0.01578517 xRWA on Asset Chain DEX (1 swap, ~$0.000023) → V2 `__initialize` on 2 clones (drain 0.00178863 xRWA) → sequentially top-up/init/buy 15 legacy clones (sorted by descending balance, ~15×3 txs; ~17M gas) → sell final 6.8476177 xRWA → USDT (~$0.01009) in same hour → no maturity/lock → keep USDT on Asset Chain or (uneconomic) bridge to ETH. All can execute within minutes.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: clones upgraded/fixed or another caller initializes first | L | H | Preflight exact clone codehashes/balances and oracle; submit quickly via private/own RPC | Permissionless race; copycat can take $0.01 |
| Smart contract: legacy quote/payment threshold rounding mismatch (`PurchaseExceedsSupply`) | M | M | Hardcoded per-clone payment thresholds verified in fork/dry-run with quote==1e18 check; abort on change | If state changes, re-derive thresholds |
| Smart contract: xRWA blacklist/lock active | L | H | Live `isLockActive=false`, attacker not blacklisted; multisig can blacklist later | Owner multisig can freeze addresses |
| Market: DEX xRWA price falls/fee/slippage; oracle far above DEX | M | L | Use live Uni V3 slot0/price $0.001478 and 0.3% fee; dust size negligible impact; Arbitrum route checked lower | Value stays dust |
| Execution: gas spike, revert, nonce/RPC failure, key handling | M | L | Dry-run fork, env-only key, status preflight, own node; worst-case gas ~$0.00001 + possible stuck topup ~$0.0014 | Small |
| MEV/front-run/ordering: public mempool copycat sees permissionless init | H | L | Private/own validator RPC, sorted minimal-topup order, atomic per-tx calls | No privacy guarantee; front-run loss bounded |
| Bridge: ETH↔Asset Chain bridge/claim liveness, gas, relayer consensus 3 | H | H | Do not bridge for $0.01; if testing use native BridgeAssist with 3-relayer verification, fallback MoonPie bridge/CEX; live fee=0/limit/paused reads | Bridge/claim gas exceeds profit; net to ETH $0 |
| Regulatory/legal: none material (permissionless takeover of uninitialized public contracts) | L | L | Self-custody, lawful jurisdiction, no KYC/allowlist on path, no security sale | No material issue |
| Counterparty/admin: clone owners/factory owner, xRWA multisig, oracle owner | L | L | No dependency on admin for init/buy; monitor oracle/xRWA lock; codehashes immutable | Multisig can blacklist xRWA transfers in future |
| Token behavior: xRWA bridged ERC20 standard, 18 decimals, no fee-on-transfer; legacy tokens unverified but unused | L | L | Fork exercises actual xRWA transfers and legacy bytecode; no original-token exit relied upon | None observed |
| Worst-case loss | — | — | Gas ~$0.00001 + at most one stuck topup ~$0.0014 if a transfer lands then init/buy fails; bridge attempt loses >$0.5 fee | Worst-case ~$0.0014 on-chain / >$0.5 if bridged |

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links, private route, rollback/exit and cross-chain routes.
- `broadcast/run.sh` — `status`, `--dry-run` (fork simulation; PRIVATE_KEY must be unset), `--broadcast` double-gated with `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_01_USD`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` (and sender balance checks).
- `broadcast/submit.sh` — wrapper for `--broadcast` with identical gates.
- `broadcast/script/MoonpieSweep.s.sol` — no-dependency Foundry script; `DRY_RUN=1` forks RPC_URL with local actor funded from the xRWA pool; `DRY_RUN=0` reads `PRIVATE_KEY` env and uses `vm.startBroadcast(pk)`. It checks all codehashes/balances/oracle, drains 2 V2 clones, loops 15 legacy clones with exact top-ups/payment thresholds, verifies all clone balances become 0 and total gain is exactly 6,831,832,530,031,055,982 raw.
- `broadcast/foundry.toml`, `broadcast/unsigned_tx.json` (unsigned template only).
- Exact commands: see README; default dry-run `./run.sh --dry-run` with `RPC_URL` env (no key), requires no funded sender. Expected dry-run output: `SweepRun(... totalGain=6831832530031055982, actorFinalXrwa=6851832530031055982)`; all 17 clones zero.
- Preflight/abort: chain 42420, xRWA/xRWA-clone/V2 impl codehashes, oracle 12639303948786844, V2 balances exact, legacy balances exact, payment quote==1e18; broadcast needs sender ≥0.015785169968944018 xRWA + ≥0.03 native RWA.
- Rollback/partial failure: each broadcast call is a separate tx; if a top-up lands and the clone init/buy fails, complete that clone manually with the listed payment threshold (or re-top-up to 1e18) instead of rerunning full script (preflight would abort on changed balance). Extracted xRWA can always be sold on the Uni V3 pool; no funds are locked longer than tx confirmation.

## 10. Verdict and reasoning

**NO-GO.** Decisive live numbers: all 44 clones hold **6.831832530031055982 xRWA** total; two V2 clones drain 0.001788630031055982 xRWA directly and all 15 legacy clones’ 6.8300439 xRWA are extractable after a 0.01578517 xRWA top-up with fake payment (fork/dry-run proven for all 15). At the live Uni V3 price $0.001478056 (8.55× below the stale oracle $0.012639), gross is **$0.01010**, net on Asset Chain is **$0.010057**, and net to the ETH treasury is **$0** after bridge/claim gas. The dossier missed the legacy top-up unlock (3,820× understatement of xRWA, though still dust) and used the stale oracle for valuation. The path is one-shot with no loop/time accrual; original tokens have zero observable Uni V3 pools. What would flip: live extractable xRWA ≥ ~$5 (≈3,383,000 xRWA at current DEX price) or a large liquid market for original tokens + funding that is cheaper than profit; re-derive fresh. Residual caveats: xRWA multisig can blacklist, and the historical attacker/anyone can initialize clones first.

## 11. Evidence index

- `evidence/asset_chain_live_state.json` — raw pinned block header/hash/timestamp, code hashes/sizes, all 44 clone balances/codehashes, factory logs/deployments, oracle, xRWA V3 pools, original-token pool scan, historical tx anchor.
- `evidence/fork_test.log`, `evidence/MoonpieFresh.t.sol` — Foundry fork at block 2263857: V2 drain, legacy ordinary buy, legacy xRWA probe, top-up unlock proof, all tests pass.
- `evidence/legacy_topup_thresholds.log` — exact 1-whole-token payment thresholds for all 15 legacy clones at pin.
- `evidence/dry_run_simulation.log` — guarded script dry-run draining all 17 clones; totalGain exact; no broadcast.
- `evidence/economics.json` — exact arithmetic (DEX/oracle/Arbitrum valuations, capital, flashloan, bridges, dossier comparison).
- `evidence/bridge_route_live_reads.json`, `evidence/sibling_chain_code_checks.json` — live bridge contract/oracle/limit/fee reads and cross-chain sibling code checks.
- All figures consistent with `verdict.json` and this report. No UNVERIFIED blocker changes NO-GO; stale oracle updatedAt verified; DEX price read on-chain; bridge contract reads live (time-to-claim not live-quoted but immaterial). No secrets in package.
