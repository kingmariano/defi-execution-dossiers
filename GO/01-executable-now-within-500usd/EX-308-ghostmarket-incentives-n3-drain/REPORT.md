# EX-308 — GhostMarket — Neo N3

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:45:53Z / Neo N3 block `16135635` (hash `0x48bb50095f7dc7c8e1f84d7b8125c4bd16b3ce82c957c4d85e91b8a33df61fc6`, timestamp `1798595153029`)
**Dossier:** `extractables/executable_now/EX-308-ghostmarket-incentives-n3-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The GhostMarket Incentives N3 contract `0x77ea9103…` still exposes an unauthenticated `nep17Transfer(baseScriptHash, from, to, amount, data)` helper that forwards `transfer` with `CallFlags.All`. With `from = Incentives`, GM's `CheckWitness(from)` passes because the calling script hash is Incentives, and the contract's entire GM balance is sent to any recipient. Fresh read at block **16,135,635**: **150,427,956,327 raw GM = 1,504.27956327 GM**, paused = false, update counters/checksum unchanged from the dossier, and fresh `invokescript` simulation returns `HALT`, stack `true`, and the exact GM `Transfer(Incentives → recipient, 150427956327)` notification. Negative controls (direct GM.transfer or wrong `from`) return false with no Transfer event, confirming the exact bug path. Flamingo Router quote at the same state gives **12,916.94256978 FLM → 8.70063627 GAS**; at the live Binance GAS/USDT bid `$0.837` that is **$7.28 gross**. After the live CEX/ETH off-ramp costs (0.05 GAS withdrawal fee, 0.1% trade fee, 0.60 USDT ERC20 withdrawal fee, L1 gas, conservative 0.05 GAS N3 gas budget), **expected net now is $6.52**, minimum capital **$5.02** (5 USDT Binance minimum order + L1 gas; or ~0.15 GAS if GAS already held) — far below the $500 budget. **GO `executable_within_budget`; confidence MEDIUM** because the ~$6.5 net depends on a custodial CEX off-ramp and N3 has no private mempool. Flashloan is **unnecessary** (no principal needed; dust gas capital).

## 1. Dossier re-derivation against live state

- **Chain / target:** Neo N3 mainnet. Vulnerable contract `0x77ea91034026654ba85ab0042dcc43b91ac6e442` (`GhostMarket Incentives contract`), update counter **5**, NEF checksum **595,538,273**, NEF script length 2,750, script sha256 `71fc6a5165b1bde821214a9a105b28337d9b07067d61ea2e9d975d107c7a50b7` — exactly matching the dossier's cited NEF. GM token `0x9b049f1283515eef1d3f6ac610e1595ed25ca3e9`, update counter **4**, checksum **1,749,583,954**, decimals 8, totalSupply 100,000,000 GM.
- **Fresh pinned state:** height `16135635`, previous-block hash `0x48bb50095f7dc7c8e1f84d7b8125c4bd16b3ce82c957c4d85e91b8a33df61fc6`, block time `1798595153029` = `2026-12-30T01:45:53Z`; seed1/seed2 NEO RPC agreed. Raw calls in `evidence/neo_fresh_state.json`.
- **Bug path in deployed code:** manifest marks `nep17Transfer` `safe=false`; decompiled deployed NEF (dossier evidence `decompiled_INCENTIVES.txt` lines 426-428, re-derived against fresh NEF bytes via identical script sha256) is:
  ```
  fn nep17Transfer(baseScriptHash, from, to, amount, data) -> bool {
      return Contract.Call(baseScriptHash, "transfer", CallFlags.All, [from, to, amount, data]);
  }
  ```
  No caller auth, no `from` allow-list, no whitelist. When `baseScriptHash=GM` and `from=Incentives`, GM's `transfer` calls `CheckWitness(from)`; inside that nested call the calling script hash is Incentives, so the witness check succeeds. `from` = any third party (e.g. attacker) fails.
- **Fresh live simulation (`invokefunction` / `invokescript`):** `nep17Transfer(GM, Incentives, 0x112233…3344, 150427956327, "")` → `state: HALT`, `gasconsumed: 168777`, stack `Boolean true`, notification `Transfer(contract=GM, from=Incentives, to=recipient, amount=150427956327)`. `isPaused() = false`. `getToken() = 0x9b049f…` (GM). GM `balanceOf(Incentives) = 150,427,956,327`; `getnep17balances(Incentives)` lists only GM with `lastupdatedblock = 6,328,211` (no new deposits since long before dossier).
- **Negative controls:** direct call `GM.transfer(from=Incentives, …)` via invokefunction returned `HALT` with stack `Boolean false`, **no notifications** (no Transfer); `Incentives.nep17Transfer(from=attacker, …)` returned `HALT` false, no notifications. This confirms the exploit is specifically the unauth helper forwarding the contract's own script hash, not a generic token transfer privilege.
- **Siblings checked at same pin:** `GFUND` holds `742,616,322,048,266` raw GM (7,426,163.22 GM), `BANK` holds `3,362,542,678,678` raw GM (33,625.43 GM), `EXCHANGE` holds `53.55 GM` and `10,269.9571845 FLM`; no new unprivileged transfer/sweep in their manifests, BANK's claim is gated to GFUND caller, GFUND withdraw reverts on BANK insolvency; EVM `ERC20Incentive` source has `claim()` paying only `availableIncentives[msg.sender]` with owner-only allocation, no public sweep. Only Incentives holds the live unauth `nep17Transfer` primitive (`evidence/siblings.json`, `evidence/siblings_balances.json`).

### Difference table (dossier vs fresh live)

| Item | Dossier said | Fresh live | Difference |
|---|---:|---:|---:|
| Height | 16,088,519 (hash 0x3b6eca79…) | 16,135,635 (hash 0x48bb5009...), time 2026-12-30T01:45:53Z | +47,116 blocks; state unchanged |
| Incentives GM balance | 150,427,956,327 raw (1,504.27956327 GM) | exactly 150,427,956,327 raw | no change |
| isPaused / update counter / checksum | false / 5 / 595538273 | false / 5 / 595538273; NEF script sha matches dossier | unchanged |
| Simulation | HALT, Transfer, gasconsumed 166,781 | HALT, Transfer, gasconsumed 168,777 | +1,996 datoshi gas; same result |
| GM/FLM reserves | 55,193.5679644 GM / 488,278.96783214 FLM | exact same; token balanceOf(pair) matches reserves | unchanged |
| FLM/GAS exit pair | not quoted; external FLM price $0.00053932 | pair `0x171d791c…` reserves 4,732.07085634 GAS / 6,991,266.55237827 FLM; on-chain 2-hop quote 1,504.27956327 GM → 12,916.94256978 FLM → 8.70063627 GAS | dossier undervalued FLM exit/hop; dossier omitted second hop |
| Gross exit | ~12,954.78 FLM ≈ $6.96 | 8.70063627 GAS × Binance bid $0.837 = **$7.28 gross** (before 0.1% taker) | +$0.32 vs dossier; fresh live route |
| Gas | 0.00166781 GAS (~$0.0014) | drain 0.00168777 GAS; conservative total 0.05 GAS for drain+2 swaps (~$0.042) | dust; still negligible |
| Net | ~$6.95–$7.18 (no CEX/bridge fixed fees) | **$6.52 net** after GAS withdrawal fee 0.05 GAS, trading fees, 0.60 USDT ERC20 withdrawal, L1 gas, N3 gas | dossier omitted off-ramp fixed costs; still ≥$5 |
| Verdict/confidence | EXTRACTABLE/HIGH | **GO executable_within_budget, MEDIUM** | core verified; CEX/MEV externality lowers confidence |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum is the treasury chain. The profit asset is **N3 GAS** after the on-chain Flamingo swaps. Because the target chain is non-EVM, there is no EVM bridge contract inside the exploit path; off-ramp is via the live Neo N3 CEX order books and a documented non-custodial fallback.

- **ETH → Neo N3 (gas token + minimal float):**
  - Primary: send ETH (or USDT) from Ethereum treasury to **Binance** deposit (deposit free; Ethereum L1 transfer at current 0.048 gwei ≈ $0.02) → trade ETH/USDT at 0.1% → buy **GAS/USDT** (live Binance ticker 0.839, ask 0.840, minimum notional **5 USDT**, lot 0.1, filter verified via live exchangeInfo) → withdraw GAS on **NEO3** network (public fee tracker: fee **0.05 GAS**, minimum **0.1 GAS**, 5 confirmations). Need only ~0.1 GAS on N3; extra GAS bought stays on Binance and is sold back at exit. Cost ~0.05 GAS ($0.042) + ~$0.005 trade + ~$0.02 L1 gas.
  - Fallbacks: **OKX GAS-N3** (tracker fee 0.071 GAS, min 2 GAS); **HTX** (min 0.1 GAS); non-custodial fallback via **Neo X**: bridge USDC/WETH to Neo X through Chainlink CCIP (live quote **UNVERIFIED**), swap to GAS on Neo X, then native **Neo X → Neo N3 bridge** (`xbridge.neo.org`; public notice says GAS/NEO bridge fee reduced to 0.01-0.03 GAS, min unknown). Live authenticated CEX fee API not available; public fee trackers recorded in `evidence/bridge_routes.json` and marked accordingly.
- **Neo N3 → ETH (profit repatriation):**
  - On-chain: drain GM → Router `swapTokenInForTokenOut` GM→FLM (Flamingo pair `0xf23221a92c29beffbea6e46c681c8380d9794579`, 0.3% swap fee; live quote `1291694256978` raw FLM) → Router swap FLM→GAS (pair `0x171d791c0301c332cfe95c6371ee32965e34b606`, live quote `870063627` raw = 8.70063627 GAS). Both pairs are official FlamingoSwapPair contracts with verified source (`flamingo-finance/flamingo-contract-swap`), K-invariant swap and router-only swap guard; reserves match token balanceOf.
  - Off-ramp primary: send GAS from N3 to Binance N3 deposit (free; N3 network fee ~0.002 GAS) → sell GAS/USDT into a **bid $0.837 with 1,250 GAS at top bid** (order book live 2026-12-30; sell 8.7 GAS has negligible book impact, 0.1% taker) → withdraw USDT to Ethereum ERC20 (public fee tracker: **0.60 USDT**, minimum 5 USDT) → swap USDT→ETH on Uniswap V3 (0.05% fee + ~$0.02 L1 gas at 0.048 gwei). 
  - Cheaper fallback: Arbitrum One USDT withdrawal (~0.30 USDT fee, min 3) then USDT→ETH on Arbitrum and bridge ETH to Ethereum via Across; or OKX/HTX; or non-custodial N3→Neo X native bridge + CCIP USDC.e/WETH to Ethereum (UNVERIFIED live quote). Worst-case fallback: hold GAS on N3 and sell later.
- **Net repatriated value:** gross 8.70063627 GAS × $0.837 = $7.2824; sell taker 0.1% = -$0.0073; N3 gas budget 0.05 GAS × $0.837 = -$0.0419; Binance GAS withdrawal fee 0.05 GAS = -$0.0419; funding trade fees ≈ -$0.005; L1 funding gas ≈ -$0.02; USDT ERC20 withdrawal -$0.60; Uniswap fee + L1 gas ≈ -$0.025 → **net $6.52** (`evidence/calculations.json`). All-in bridge/CEX fixed costs ~$0.73, dwarfing N3 gas but leaving >$5.

## 3. Private mempool / front-running

- **Exact route:** Neo N3 is non-EVM and has **no Flashbots/MEV-Blocker/private-mempool relay**. Public `sendrawtransaction` propagation exposes the signed transaction (including recipient) to other nodes/mempool observers. There is no atomic private bundle primitive.
- **Mitigation:** construct and sign offline, submit `sendrawtransaction` directly to a controlled/trusted N3 RPC node (`NEO_RPC_URL` in package; optionally your own node) immediately before the next ~15 s block; do not share the signed hex; avoid public broadcast. The package's `run.sh` defaults to dry-run and requires explicit `CONFIRM_BROADCAST=YES` for broadcast.
- **Copycat analysis:** a watcher who sees the transaction can copy the script with their own recipient; because the drain is first-come and consumes the full GM balance, a copied front-run wins and our tx reverts/gets false. No one can drain twice after our tx lands. Because no principal is locked, worst-case MEV/copy loss is gas + funding fees (~$0.06), not the $6.5 profit; the opportunity is lost. If a public mempool submission is used, front-running likelihood is moderate on active infra but N3 activity is low; using a direct node mitigates.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — unnecessary / no provider needed.** The exploit requires **zero principal**: GM is transferred out of Incentives by calling its own helper, not bought or borrowed. Simulated drain gas is `168,777` datoshi = **0.00168777 GAS** (~$0.00141); a conservative budget of 0.05 GAS for drain+2 swaps is $0.0419. Neo N3 has no Aave/Balancer deployment used here and Flamingo Swap has no flashloan entrypoint; regardless, there is nothing to finance.
2. **Acquisition-only flashloan — not applicable.** Attacker does not acquire GM or FLM before entry; drained GM directly funds the exit swaps. Own N3 gas dust only.
3. **LP/receipt/PT token flashloan — not applicable.** No LP/receipt/PT token participates in the drain; GM is a vanilla NEP-17 token held by Incentives.
4. **Flashloan + collateralized loop — not applicable.** No collateral/leverage function is used; a loan would add fee with zero benefit.
5. **Cross-chain / non-atomic substitute — not applicable for exploit core.** The drain is one atomic N3 transaction; exit swaps/repatriation are downstream and self-funded by drained GM/GAS with no debt to repay. The only non-atomicity is CEX off-ramp steps, executed after value is already owned.
6. **Final determination:** **unnecessary** (capital is dust: $0.0014 simulated gas; startup funding minimum $5.02 from ETH treasury, or ~$0.13 if GAS already held). `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum from ETH treasury:** minimum Binance GAS/USDT order is **5 USDT** (live exchangeInfo NOTIONAL minNotional 5.0), plus ~$0.02 L1 gas/transfer = **$5.02**. If the user already holds N3 GAS, minimum capital is only ~0.15 GAS ($0.13) to cover withdrawal fee + N3 gas. Both far below **$500** (99% headroom). Recommended practical float: 0.2 GAS (~$0.17) on N3 and 5-6 USDT on Binance.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Incentives holds a single fixed GM balance; the first successful drain sets its GM balance to 0. `lastupdatedblock = 6,328,211` vs current 16,135,635 shows no new incentive deposits for ~9.8M blocks. Stop condition: GM balance becomes 0. Future deposits would create a new one-shot opportunity (same call), not a continuous stream.

## 6. Maximum profit and siblings

- **Optimized size:** fixed by contract balance; no trade-size degree of freedom for drain. Selling full 1,504.27956327 GM moves 2.725% of the GM/FLM GM reserve and 0.185% of the FLM/GAS FLM reserve; Router quote gives exact 8.70063627 GAS. Net after all costs $6.52. Selling less only lowers proceeds linearly with slightly better price; optimum is full balance (2-hop curve calibrated in `evidence/router_quote.json`). Live exit liquidity: GM/FLM pair 55,193.57 GM / 488,278.97 FLM; FLM/GAS pair 4,732.07 GAS / 6,991,266.55 FLM. At current burn rate a single drain does not exhaust either pool.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity at pin | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| GhostMarket Incentives | Neo N3 | `0x77ea9103…` | 1,504.27956327 GM ($7.28 gross) | **$6.52 all-in net** | LIVE vulnerable; fresh HALT+Transfer at 16,135,635; `neo_fresh_state.json` |
| GFUND | Neo N3 | `0xb91888ba…` | 7,426,163.22 GM + 347k FLM | 0 | withdraw reverts on BANK claim insufficiency; no public sweep |
| BANK | Neo N3 | `0xb9383751…` | 33,625.43 GM | 0 | claimMintingRewards gated to GFUND calling script |
| Exchange | Neo N3 | `0xcc638d55…` | 53.55 GM + 10,269.96 FLM + 10.62 GAS | 0 | bid/offer paths require witness/script patterns; no unauth sweep |
| Flamingo LP Staking | Neo N3 | `0xd1a9f78e…` | external Flamingo LP positions | 0 | audited external Staking; not target-owned |
| GhostMarket ERC20Incentive (EVM family) | Ethereum/BSC/Polygon/Avalanche/Base/Neo X | e.g. legacy Polygon `0x8bd85e91…` (9,764.18 old GM), Ethereum `0x3417e77e…` (20,000 old GM) | legacy old GM balances | 0 | verified source `claim()` pays only `incentives[msg.sender].availableIncentives`; allocation onlyOwner; no arbitrary transfer/sweep |
| ExchangeWrapperCore (EVM legacy) | multiple EVM chains | multiple proxies | 0 ETH/no valuable tokens per dossier balance checks | 0 currently | latent `transferChange` sweep requires stranded excess funds; none found |

- **What caps total:** single Incentives GM balance (1,504.28 GM) and live pair exit depth; no sibling deployment reproduces the N3 calling-script witness path. **Duplicates/overlaps:** `pocs/INDEX.csv` grep for GhostMarket returns only EX-308; prior EX-01…EX-223 reports contain no GhostMarket; no overlap with EX-51/EX-400/EX-401 or EX-371/EX-150. Recorded in `evidence/siblings.json`.

## 7. Timing, locks and maturity

- **Gate:** none. `nep17Transfer` is directly callable now; `isPaused=false`; no signer/victim/oracle/epoch required. Next block ~15 s; best execution is immediately after preflight. Block time/height pinned at 16,135,635 / `2026-12-30T01:45:53Z`.
- **Locks >24 h:** none (`maturity_days=0`, `maturity_date=""`). N3 tx finality/block ~15 s; CEX N3 deposit credit 5 confirmations (~1-2 min); Binance withdrawal/credit ~5-15 min; total execution calendar ~15-45 min including CEX.
- **Dated calendar (T0 = 2026-12-30T01:46Z approximate):**
  - T0: preflight dry-run (height/checksum/balance/paused/simulation); fund N3 address with ~0.1 GAS from Binance (or existing GAS).
  - T0+5-15 min: submit `drain` via trusted N3 RPC (one block ~15 s).
  - T0+15-60 s: submit `swap1` GM→FLM, then `swap2` FLM→GAS (last block deadline +600 s; 1% min-out).
  - T0+1-5 min: deposit GAS to Binance NEO3 (5 conf ≈1.25 min) → sell GAS/USDT → withdraw USDT ERC20 (~0.60 fee) → swap USDT→ETH on Ethereum.
  - T0+15-45 min: ETH treasury settled; no lock/maturity delay.
- **Shortening/bypass:** already atomic and immediate; no need to shorten. If CEX is unavailable, use non-custodial Neo X/CCIP fallback or hold GAS.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Incentives/GM upgraded or paused; NEF changed before tx; hidden guard | L | H | `run.sh` preflight checks update counters (5/4), NEF checksums, `isPaused=false`, `nep17Transfer` safe=false, live simulation HALT+Transfer; abort on any mismatch | Owner can pause/update; window is minutes; if paused after preflight tx fails, gas only |
| Smart contract: GM transfer returns false or this is a simulation-only artifact; negative controls | L | H | Fresh simulation exact notification; direct GM.transfer/wrong-from negative controls return false/no event; deployed NEF decomp matches source; if a real tx behaves differently, fungible GM remains on N3 address or tx reverts atomically | Canonical N3 semantics verified via RPC VM; no mainnet tx signed by us (hard rule) |
| Market: FLM/GAS price or pool reserves move between preflight and swaps; thin FLM/GAS depth | M | M | On-chain Router quote recomputed at execution; `amountOutMin` 99% (SLIPPAGE_BPS=100); pairs have ~$7.1k/$4k liquidity vs $7 trade; stop if quote drops >1% | Price could move >1% in 15-30 s; swaps revert, value stays as GM/FLM |
| Execution: RPC failure, wrong network, nonce/fee, key handling, CEX deposit/withdraw outage | M | M | Env-only RPC/key, explicit `CONFIRM_BROADCAST`, preflight simulation, exact fee from policy/policy; retries/fallback RPC; CEX fallback OKX/HTX; no key in files | Worst case stranded GAS/GM on controlled N3 address, recoverable |
| MEV/front-run: copycat sees public N3 tx and replaces recipient; no private mempool | M | H | Direct submit to own/trusted N3 node right before block; offline signing; minimal pre-funding; if front-run loss capped at gas/funding ~$0.06 | N3 has no private relay; copy risk unavoidable but low-activity chain and no stranded principal |
| Bridge/CEX: custodial exchange KYC/sanctions, withdrawal freeze, fee change from public tracker, USDT ERC20 network issue | M | H | Use only small ~$5-11 amounts; withdraw to self-custody Ethereum; fallback Arbitrum USDT/OKX/HTX or non-custodial Neo X/CCIP route | CEX account access and fee schedule are external; live fee API not authenticated (UNVERIFIED exact) |
| Regulatory/legal: exploit characterization / exchange AML flags on drain proceeds | L | M | Research-only read/sim; user signs from own wallet; small amount; no KYC bypass; consider legal jurisdiction before moving proceeds through CEX | Exchange may hold funds for review; self-custody GAS remains |
| Counterparty/admin: GhostMarket owners can pause/update to block or redirect incentives; third-party front-run | L | H | Preflight checks paused/update; execute quickly; no admin role required; use trusted node | Owner active control; no privilege needed by attacker |
| Token behavior: N3 GM standard NEP-17, no transfer fee/freeze observed; FLM/GAS standard | L | L | Simulation shows exact Transfer; pair `balanceOf` matches reserves; router swap K-invariant verified; `amountOutMin` bound | Standard token behavior verified; no blacklist path seen |
| Worst-case loss | — | — | — | Failed/copied tx loses only N3 gas (~0.002-0.05 GAS ≈ $0.002-0.042) + pre-funding/CEX fees (~$0.05); no principal locked if swaps fail, GM/FLM/GAS remains recoverable |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/drain.js` (dry-run preflight + guarded broadcast for `drain`/`swap1`/`swap2`/`sendgas`/`all`), `broadcast/run.sh` (dry-run default, no key), `broadcast/submit.sh` (`CONFIRM_BROADCAST=YES` + env key gate), `broadcast/package.json` (neon-js dependency), `broadcast/unsigned_tx.json` (unsigned template/expected outputs).
- **Environment (names only):** `NEO_RPC_URL`, `NEO_PRIVATE_KEY` (broadcast only), `NEO_RECIPIENT` (optional), `CEX_GAS_ADDRESS` (optional `sendgas`), `CONFIRM_BROADCAST=YES` (required broadcast), `SLIPPAGE_BPS` (default 100).
- **Commands (copy-paste):**
  ```bash
  cd execution-campaign/reports/EX-308-ghostmarket-incentives-n3-drain/broadcast
  npm install --no-audit --no-fund
  export NEO_RPC_URL="http://seed1.neo.org:10332"
  ./run.sh --step drain                  # dry-run; no key used
  # only after reviewing dry-run:
  export NEO_PRIVATE_KEY="<from env>"; export NEO_RECIPIENT="<your N3 address>"; export CONFIRM_BROADCAST=YES
  ./submit.sh drain
  ./submit.sh swap1
  ./submit.sh swap2
  # optional: export CEX_GAS_ADDRESS="<Binance NEO3 GAS deposit addr>"; ./submit.sh sendgas
  ```
- **Preflight checks:** update counters 5/4, NEF checksums 595538273/1749583954, `isPaused=false`, `nep17Transfer` safe=false, GM balance >0, simulation HALT with GM Transfer true, swap simulation HALT, quote fresh; abort on any failure.
- **Expected output:** dry-run `DRAIN_SIM state HALT gasconsumed 168777`, `DRAIN_ROUTE_QUOTE flmOut=1291694256978 gasOut=870063627`; broadcast prints `BROADCAST_SENT <txid>` for each step and `TXID` after wait.
- **Simulation evidence:** `evidence/dry_run_drain.log` (fresh dry-run against seed1 at height ~16,136,987; same balance and HALT), `evidence/neo_fresh_state.json` (raw simulation/negative controls).
- **Private-mempool submission command:** no private relay on N3; set `NEO_RPC_URL` to your own/trusted N3 node and use `./submit.sh drain` (never publish signed hex). If using a public seed, accept copycat risk documented in §3.
- **Rollback/exit plan:** steps are separately broadcast; if `drain` lands but `swap1`/`swap2` fails, retry failed swap (GM/FLM held on N3 address); if a swap reverts, no loss besides gas; graph of balances can be inspected with `run.sh --step ...` dry-run? dry-run simulates with current NEO_ADDRESS; no funds stuck in contract. If CEX off-ramp fails, hold GAS on N3 and retry via OKX/HTX or non-custodial route.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Fresh live state and deployed NEF at block 16,135,635 prove the unauthenticated `nep17Transfer` drains the full **150,427,956,327 raw GM (1,504.27956327 GM)** in one permissionless call; negative controls isolate the exact calling-script witness path. Live Flamingo Router quote yields **8.70063627 GAS** ($7.28 gross at Binance bid $0.837). All-in economics after N3 gas, GAS withdrawal fee 0.05 GAS, CEX trading fees, 0.60 USDT ERC20 withdrawal and L1 gas is **$6.52 net**, with **minimum capital $5.02** from ETH treasury (99.0% below the $500 budget). No flashloan needed (zero principal; dust gas capital). Confidence is **MEDIUM**, not HIGH, because the margin depends on a custodial CEX route whose exact authenticated fee schedule/availability is a public-tracker quote (UNVERIFIED live login) and N3 has no private mempool; these are quantified and bounded (worst-case loss ~$0.06 if front-run/failed). **What would change the verdict to NO-GO:** Incentives paused/updated/drained before execution (simulation abort); GM balance zero; FLM/GAS exit moving >~15% price or pair drained; CEX withdrawal route unavailable and no non-custodial route, leaving net below $5; increased fixed CEX withdrawal fees >$2.2 (would push net <$5). Dossier was directionally right but overstated net by omitting off-ramp fixed costs and used an external FLM mark; its exit hop was re-derived from the live FLM/GAS pair.

## 11. Evidence index

- `evidence/neo_fresh_state.json` — raw N3 RPC reads: height/hash/block time, Incentives/GM/pair contracts, balances, isPaused, getToken, pair reserves, policy fee, simulation, negative controls.
- `evidence/code_verification.json` — fresh NEF script sha/len/checksum/update counters vs dossier NEF; manifests.
- `evidence/router_quote.json` — live Router.getAmountsOut(GM→FLM→GAS) raw call/response.
- `evidence/live_prices_gas.json` — Binance GASUSDT ticker/order book, ETHUSDT, DefiLlama gas/godl/sol/xaut, publicnode eth_gasPrice.
- `evidence/calculations.json` — exact full cashflow, exit math, costs, min capital, net $6.52.
- `evidence/flashloan_proof.json` — all five flashloan hypotheses and exact gas/capital numbers.
- `evidence/bridge_routes.json` — ETH→N3 and N3→ETH routes, fees, times, fallbacks, UNVERIFIED note on CEX/CCIP live quote.
- `evidence/siblings.json`, `evidence/siblings_balances.json` — sibling targets/balances and duplicate check.
- `evidence/dossier_reconciliation.md` — claim-by-claim difference table.
- `evidence/dry_run_drain.log` — live dry-run output of broadcast package (no key, no broadcast).
- `UNVERIFIED`: authenticated Binance/OKX withdrawal fee API (used public fee trackers), live non-custodial Neo X/CCIP fee quote (not fetched; fallback only). These do not alter the $6.52 base or the GO margin unless CEX route is unavailable or fees rise >$2.2.
