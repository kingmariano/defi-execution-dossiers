# EX-388 — Bloom Trading Bot — Base/multi-chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:35:38Z (pins: Base 77073436, BSC 142304145, Ethereum 26740746, Ink 65106927, Robinhood 149550354, Arc 39024259, HyperEVM 55253827, Monad 135210223)
**Dossier:** `extractables/executable_now/EX-388-bloom-trading-bot-uninitialized-routers.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Bloom routers across Base/BSC/Ethereum/Ink/Robinhood/Arc include **81 publicly-initializable contracts with `owner() == address(0)`** (dossier said 71; Arc's 10 new-style routers were missed). Calling `initialize()` (old) or `initialize(attacker,attacker,attacker)` (new) makes the caller owner, and owner-only `withdrawFees(token,amount)` pays out the router's native/ERC-20 balance. We re-derived and fork-proved this at fresh pins: all 6 funded native routers + Base WETH dust are drainable (3/3 fork tests pass). **However the entire live extractable value is $0.05253 gross** (50,480,695,943,640 wei native + 488,149,739,395 wei WETH), gas-optimal ~$0.03844 if gas is pre-funded, and **~$0.0020 all-in net** from the ETH treasury after live Across ETH<->Base fees/gas (BSC cross-chain route costs ~$0.075 > its $0.01086 gross). That is far below the $5 threshold and there is no repeatable/accruing stream. **Expected net now: $0.0020; NO-GO.** Realizable gross if one already holds gas: $0.05253; gain if funded from ETH treasury is dust.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Bloom Trading Bot EVM routers, deployed by 4 EOAs (`0x2083...`, `0x224b...`, `0x3387...`, `0x51fd...`) across 8 EVM chains (305 deployer-created contracts in `lineage_direct.json`). DefiLlama id 5806.
- **Fresh state reads:** `evidence/fresh_live_state.json` (Base/BSC/Ethereum/Ink/Arc/HyperEVM batch reads at fresh pins) and `evidence/fresh_live_state_other_chains.json` (sequential rescan fixing RPC batch gaps for Arc/HyperEVM/Robinhood/Ink/Monad). Raw block headers in `evidence/pin_headers.json`. Pin timestamps: Base 2026-12-30T04:31:02Z, BSC 04:31:03Z, Ethereum 04:30:35Z; other chain pins 04:35:07Z-04:35:41Z.
- **Deployed bug path:** bytecode of old-style routers contains selector `0x8129fc1c` (`initialize()`), `0x8da5cb5b` (`owner()`), `0xad3b1b47` (`withdrawFees(address,uint256)`); decompiled old implementation (`decomp/hd_old_impl/decompiled.sol` lines 72-97, 334-356) shows `initialize()` sets storage owner to `msg.sender` without access control when uninitialized and emits `OwnershipTransferred(0,msg.sender)`; `withdrawFees` checks `msg.sender == owner` and transfers native (`arg0==0`) or ERC-20 to `msg.sender`. New-style routers expose `0xc0c53b8b` (`initialize(address,address,address)`), verified by `cast selectors` and `eth_call` simulation.
- **Live vulnerability:** all 81 initializable owner-zero routers accepted `eth_call` `initialize` simulation at fresh pins (`evidence/initialize_call_simulation.json`: base 21/21, bsc 31/31, ethereum 10/10, ink 3/3, robinhood 6/6, arc 10/10 OK; hyperevm 0 initializable). `owner()` is `0x000...000`, not paused/renamed. Fork at pin 77073436/142304145/26740746 drained all 6 funded routers + Base WETH dust and passed negative controls (initialized router init reverts, non-owner `withdrawFees` reverts, double-init reverts) in `evidence/fork_fresh_pins.log`.
- **Balances at fresh pins (unchanged vs dossier):** Base 26,583,888,325,246 wei across `0xfbeb...` (23,583,888,325,246), `0x2e87...` (2,000,000,000,000), `0x3964...` (1,000,000,000,000); BSC 23,896,807,618,394 wei across `0xdd93...` (10,396,775,718,388), `0x2835...` (3,500,031,900,006), `0xd177...` (10,000,000,000,000); Base `0xdd93...` WETH 488,149,739,395 wei. Major-token scan (11 tokens: WETH/WBNB/USDC/USDT/DAI/USDbC/cbBTC/AERO/CAKE/WBTC/BUSD) across all owner-zero routers found only the WETH dust.
- **Code state:** funded routers fork-proven at fresh state; no proxy upgrade/pause path used. Note dossier called them "direct contracts, not EIP-1967 proxies" while its own evidence marks some Etherscan proxy flags with implementations; our bytecode/owner/fork check establishes the callable path regardless.
- **Difference table:**

| Dossier claim | Live observation | Difference |
|---|---|---|
| 71 publicly initializable owner-zero routers (Arc 10 no known init) | **81** initializable: base 21, bsc 31, ethereum 10, ink 3, robinhood 6, **arc 10**; hyperevm 5 owner-zero non-init; monad 0 owner-zero | Dossier missed 10 Arc initializable new-style routers (all zero balance; no USD impact) |
| Base/BSC/Ethereum native sums and WETH dust | Exact same wei at fresh pins | None |
| ETH $1556.91, BNB $461.36; gross $0.0532; gas ~$0.0037; net ~$0.0495 | ETH $1539.05, BNB $454.51046344; gross $0.05252657; gas-optimal $0.03844 pre-funded; all-in Across round trip net ~$0.0020; BSC cross-chain quote ~$0.075 > $0.01086 gross | Dossier omitted bridge/funding and understated BSC gas ~4x; net overstated ~25x (still << $5) |
| Gas 76,580 init / 36,502 withdraw per router | Fresh fork exec gas init 75,212-79,802; withdraw 42,058-42,494; +21k intrinsic/tx | Withdraw +~5.5k; still dust |
| Robinhood owner-set `0xda4522...` 0.00356101 ETH not affected | Live at robinhood pin 149559877: balance 0.00356101 ETH (~$5.48), owner `0x51fd7131...`, non-owner withdrawFees reverts `OWNER` | None; note this $5.48 sibling is owner-gated |
| Solana program `b1oom...` upgrade authority/no IDL | Not re-verified in EVM pass | UNVERIFIED; no dependency for EVM router path |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> target chain:**
  - **Base (recommended):** Across SpokePool deposit; live `app.across.to/api/suggested-fees` quote at 2026-12-30: `totalRelayFee` 2,863,534,160,834 wei ($0.00441 on 0.01 ETH), minDeposit 324,359,390,204,346 wei (0.000324359 ETH = $0.4992), instant relayer. Source L1 send gas from LiFi SEND estimate 9,266,951,408,715 wei ($0.01426). Fallback: official Base Bridge OptimismPortal2 (withdrawal 7-day challenge) or LiFi gasZipBridge (fixed $0.0386 + $0.0143 L1 gas).
  - **BSC:** LiFi LayerSwap quote 0.01 ETH -> BSC: fixed LiFi fee $0.0386 + LayerSwap 0.11% $0.01673 + source gas $0.0198 = ~$0.075 > BSC gross $0.01086. Fallback: CEX BNB withdrawal (fee/min UNVERIFIED) or other bridge; not economic.
- **Target chain -> ETH:**
  - **Base:** Across Base SpokePool `totalRelayFee` for 0.00035 ETH = 9,455,760,527,603 wei ($0.01455) + Base send gas ~$0.00119 (128,589 gas estimate in LiFi route), instant relayer; fallback official Bridge (7-day) or Coinbase/Binance ETH withdrawal (fee UNVERIFIED).
  - **BSC:** same uneconomic quote; if BSC dust is swept, spend only pre-held BNB or accept net loss.
- **Gas-token acquisition:** native ETH (Base) / BNB (BSC) is the only required asset; no target ERC-20 purchase needed. WETH dust router `0xdd93...` on Base ($0.00075) costs ~$0.00160 gas to withdraw and then needs a WETH->ETH swap, so skip.
- **Net repatriated value:** Base gross $0.04091393; Base sweep gas $0.00448035; Across in fee $0.00440712 + L1 send gas $0.01426230; Across out fee $0.01455289 + Base send gas $0.00118743 => **all-in net $0.00202384**. If gas is pre-funded on Base+BSC, gas-optimal net is $0.03843996 (Base 3 native net $0.03643358 + BSC 2 positive routers net $0.00200638). Full sweep all 6 native + WETH is not optimal (WETH and 0x2835 negative after gas).

## 3. Private mempool / front-running

- **Base:** centralized Coinbase sequencer; there is no public pending-transaction gossip mempool like Ethereum mainnet and no Flashbots Protect/MEV Blocker relay for Base. Submit directly to the Base sequencer RPC (`PRIVATE_RPC_URL`, official Base RPC or own node) with `bash submit.sh --broadcast`. Ordering is sequencer first-come.
- **BSC:** public validator mempool; use bloXroute Protect (BSC), 48Club, or NodeReal MegaFuel private RPC as `PRIVATE_RPC_URL` (provider endpoints live-availability UNVERIFIED; not embedded). Command: `PRIVATE_RPC_URL=<private BSC RPC> TARGET_CHAIN_ID=56 TARGET_ROUTER=<router> CONFIRM_BROADCAST=YES PRIVATE_KEY=<env> bash submit.sh --broadcast`.
- **Ethereum/Ink/Robinhood/Arc/HyperEVM:** value is zero (no exploit worth ordering). Ethereum mainnet would use Flashbots Protect (`REDACTED`) if ever funded.
- **Copycat analysis:** `initialize()` calldata is trivially discoverable; any copier who sees it can call initialize first and take ownership. Impact is at most the dust balance (~$0.036 max single router) or gas wasted (~$0.002). Base's no-public-mempool design reduces exposure; BSC needs private RPC. Atomicity per router means no multi-tx race.

## 4. Flashloan feasibility

Required asset for this bug is **none** — `withdrawFees` transfers the router's existing balance to `msg.sender`; the attacker supplies only gas. Hypotheses tested with exact numbers:
1. **Atomic flashloan of required asset:** There is no required borrowed principal ($0); borrowing $0 has $0 fee. The largest single router pays 0.000023583888325246 ETH ($0.03630) while standalone gas is ~164,400 gas × 6,004,393 wei = 0.0000009871 ETH ($0.00152); no leverage is created by borrowing. A flashloan would add a fee and a same-tx repayment obligation with no asset to amplify. Determined **unnecessary (zero principal)**, not "impossible".
2. **Acquisition-only flashloan:** No token/position acquisition is needed (native/ERC-20 already in contract). Not applicable; borrowing to fund gas cannot be repaid from a same-tx profit larger than dust without a lending market; Determined **unnecessary/not applicable**.
3. **LP/receipt/PT token flashloan:** No LP/receipt/PT position exists in the path; routers are plain ownable contracts. Determined **not applicable**.
4. **Flashloan + collateralized loop:** A collateralized loop would borrow against principal to fund gas; with total gross $0.05253 and gas-optimal net $0.03844 pre-funded or $0.0020 all-in, any borrow interest/fee exceeds net; no lender accepts these router balances/ownership as collateral. Determined **impossible/uneconomic**.
5. **Cross-chain / non-atomic variant:** Execution is per-chain and non-atomic across chains because each router is independent; funding requires bridge (Across to Base quote $0.00441 + $0.01426 L1 gas in, $0.01455 + $0.00119 out) and can be done with own capital (~$0.51 min), not a flashloan. Best non-atomic funding is Across ETH->Base with 0.000324+ ETH min deposit.
6. **Final determination:** `flashloan_feasible = false`; profit has zero borrowed-principal dependency. We did not fork-test a lender because no borrow is required; exact gas/balance arithmetic proves a loan cannot improve net (any positive fee reduces the $0.05253 gross).

## 5. Minimum capital and loopability

- **All-in minimum capital:** Across minBase deposit 0.000324359390204346 ETH = $0.49921 + L1 send gas estimate $0.01426 = **$0.51347**; executed on Base with ~$0.00448 sweep gas. Well under the **$500** budget. If starting with ETH on Base already, min capital is gas only (~$0.0015 for the top router).
- **Fits $500?** Yes; not capital-gated. It is simply below the $5 profit threshold.
- **Loopability:** Not loopable. Each of the 81 initializable routers can be taken over once; ownership is permanent per router and no value accrues thereafter (no fees/deposits observed; current balances are static dust). 81 one-time targets yield $0.05253 gross total; max single target $0.03630; no repeat loop, no decay/compound, no stop condition beyond exhaust (once-and-done). Binding constraint: total existing dust $0.05253 and gas/funding costs. Worst-case loss if bridging and executing then failing: gas+bridge ~$0.03-$0.08; no principal at risk.

## 6. Maximum profit and siblings

- **Optimized size/live liquidity:** There is no trade size optimization; balances are fixed. Per-router net (fresh gas, prices): Base `0xfbeb` gross $0.03629678, gas $0.00152238, net **$0.03477440**; Base `0x2e87` gross $0.00307810, gas $0.00147903, net $0.00159907; Base `0x3964` gross $0.00153905, gas $0.00147893, net $0.00006012; Base `0xdd93` WETH gross $0.00075129, gas $0.00159522, net **-$0.00084394**; BSC `0xdd93` gross $0.00472544, gas $0.00362631, net $0.00109913; BSC `0x2835` gross $0.00159080, gas $0.00362638, net **-$0.00203558**; BSC `0xd177` gross $0.00454510, gas $0.00363786, net $0.00090725. Gas-optimal subset net = **$0.03843996** (Base 3 native + BSC `0xdd93`/`0xd177`); all-in after Across ETH<->Base = **$0.00202384**; full sweep including negatives is worse.
- **Sibling table (fresh state; details `evidence/siblings_overlap.json`):**

| Target | Chain | Address | Balance/liquidity | Est. extractable net | Status | Evidence |
|---|---|---|---:|---:|---|---|
| 81 publicly-initializable owner-zero routers | Base/BSC/ETH/Ink/Robinhood/Arc | lists in evidence | $0.05253 gross | $0.0020 all-in ($0.0384 pre-funded gas) | vulnerable but dust <$5 | fresh_live_state*.json |
| Base primary | Base | `0xfbeb201ae6d1333bdca51d98a7444fb696269fdd` | $0.036297 | $0.034774 (pre-bridge) | fork-proven | fork_fresh_pins.log |
| Base WETH dust | Base | `0xdd93c422bcc8b363e2510ef01030050d845b0fd5` | $0.000751 | $0 (gas > value) | initiable; skip | fresh_live_state.json |
| BSC 3 native routers | BSC | `0xdd93...`, `0x2835...`, `0xd177...` | $0.010861 | $0.002006 (2 positive) | fork-proven; bridge cost > gross | fork_fresh_pins.log |
| Robinhood owner-set router | Robinhood | `0xda4522a59f45bb263a4942a309b1aa3cd4b8f8f8` | 0.00356101 ETH ($5.48) | $0 | NOT affected: owner `0x51fd...`, non-owner withdraw reverts | other_routers_and_controls.json |
| Arc 10 owner-zero new-style | Arc | list | $0 | $0 | initiable (dossier missed) but zero | initialize_call_simulation.json |
| Ink 3 / Ethereum 10 / HyperEVM 5 / Monad 31 | multichain | lists | $0 | $0 | zero value / non-init | fresh_live_state*.json |

- **Cap on total:** total live dust $0.05253; exit/funding fixed costs. No sibling holds >$5 unguarded (Robinhood $5.48 is owner-gated). Duplicate check: `pocs/INDEX.csv` only EX-388 for Bloom; no EX-01..EX-223 report references Bloom or these addresses (`evidence/siblings_overlap.json`). No duplicate GO created.

## 7. Timing, locks and maturity

- No gate/epoch/wait; ownership callable immediately, no lock >24h, no maturity. Execution window is immediate; next gate = none.
- Dated calendar: T0 2026-12-30 (fresh pins) -> bridge ETH->Base (~16s; 0.000324 ETH min) -> initialize+withdrawFees per router (seconds) -> bridge Base->ETH (~8s) or hold. Maturity: none (0 days).
- If value were to appear later (accidental donation/future fees), the same owner-zero routers could be swept then, but that is speculative and unverified; no stream/keeper/oracle can manufacture >$5 now. What would flip verdict: any owner-zero router holding >$5 in a token or observable fee stream; none found.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: some router already initialized/renounced or proxy upgraded | L | H | Preflight `owner()==0` + fork `eth_call initialize`; abort on revert | Verified all 81 at pin; future changes checked by preflight |
| Market: ETH/BNB price move or WETH swap/slippage reduces dust value | H | L | Use Chainlink pin prices; skip WETH router; only execute net-positive routers | Value is dust even before move |
| Execution/funding: bridge/funding fixed cost > dust; failed bridge tx | H | M | Across quote ~$0.034 round trip; skip BSC (LiFi $0.075 > gross); keep gas funded; fallback bridge/CEX | Net only ~$0.002 all-in; worst-case loss ~$0.03-$0.08 |
| MEV/front-run: copycat sees initialize calldata and front-runs ownership | M | L | Base direct sequencer (no public mempool); BSC private RPC (bloXroute/48Club/NodeReal); atomic per-router | Loss limited to gas + dust (~$0.002-$0.04) |
| Bridge/cross-chain: relayer/liquidity/delay, min deposit, destination failure | L | M | Live Across quote/minDeposit 0.000324 ETH; fallback official Base bridge 7-day or CEX; 0.01 ETH size | Quote may change; all-in stays << $5 |
| Counterparty/admin: router owner/admin pause/upgrade, future fees routed elsewhere | M | L | Execute immediately; do not bank on future fee capture (valued $0) | No current fee/deposit path observed |
| Token behavior: unknown ERC20 dust/blacklist/transfer revert | L | L | Only call withdrawFees for known native/WETH confirmed on fork; major-token scan | Unknown token dust not exhaustively enumerated (MEDIUM confidence) |
| Regulatory/legal: unauthorized takeover of live contracts | L | L | Only own funded gas; no KYC/allowlist; legal review if material | Dust value and no victim principal path found |

- **Worst-case loss:** ~$0.03-$0.08 gas+bridge if funding from ETH treasury and target turns out initialized/dust; no capital locked, no LP, no principal sent to routers (other than gas). If BSC route attempted, ~$0.075 route cost alone exceeds gross.

## 9. Execution package

- Files: `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/Exploit.s.sol`, `test/BloomFreshFork.t.sol`, `tx_unsigned.json`.
- Exact commands: dry-run `bash run.sh --dry-run` (no key; runs 3 fork tests). Broadcast guarded: set env names `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` (from env), `TARGET_CHAIN_ID`, `TARGET_ROUTER`, `INIT_STYLE=old`, `PRIVATE_RPC_URL`, then `bash submit.sh --broadcast`. Script checks `CONFIRM_BROADCAST`, chainId 8453/56, `owner()==0`, `balance>0`, then `initialize()`/`withdrawFees` under `vm.startBroadcast`.
- Preflight/expected: `owner()==0`, native balance matches saved wei, `INIT_STYLE=old`; expected `OwnershipTransferred(0, attacker)` and router balance 0. Abort conditions: owner non-zero, zero/changed balance, wrong chainId, no confirmation, negative net after gas/bridge, nonce/RPC failure.
- Simulation/fork evidence: `../evidence/fork_fresh_pins.log` (3 tests pass, all 6 funded routers + WETH drained, negative controls PASS), `../evidence/initialize_call_simulation.json` (81/81 `eth_call` OK), `tx_unsigned.json` templates.
- Private-mempool submission: Base direct sequencer `PRIVATE_RPC_URL` via submit.sh; BSC bloXroute Protect/48Club/NodeReal private endpoint via `PRIVATE_RPC_URL`. Never public BSC mempool for this call.
- Rollback/exit: if initialize lands but withdraw fails, owner persists; resend `withdrawFees(address(0), balance)` with fresh nonce/gas; optionally renounce/transfer ownership. Reverted tx costs only gas; bridge funds return via Across/fallback.

## 10. Verdict and reasoning

**NO-GO / no_go.** Decisive numbers: live gross extractable across all 81 publicly-initializable owner-zero routers is **$0.05252657** (50,480,695,943,640 wei native + 488,149,739,395 wei WETH), gas-optimal pre-funded net **$0.03843996**, all-in ETH-treasury net **$0.00202384** with live Across quotes; BSC bridge route ~$0.075 > $0.01086 gross; WETH router net -$0.00084; single top router net $0.03477. That is **~2,500x below the $5 GO threshold** (and 95x below on gross alone), with no loop, no maturity stream, no flashloan need/benefit. The dossier's `$0.0495` net understated gas and omitted bridge costs; it also missed the 10 Arc initializable routers (zero value). What would change the verdict: an owner-zero router holding >$5 of any asset, or real fee/deposit flow accruing to these routers (>$5 net after costs). Confidence MEDIUM because token dust beyond 11 scanned majors is not exhaustively enumerated and future fee capture is speculative; core blocker is verified. Residual caveats for parent: candidate is a NO-GO dust finding; broadcast package is intentionally guarded and should not be broadcast for profit.

## 11. Evidence index

- `evidence/fresh_live_state.json` — Base/BSC/Ethereum/Ink/Arc/HyperEVM reads at fresh pins: all 305 contracts code/owner/balance, owner-zero counts, token scan, pins/hashes/gas prices.
- `evidence/fresh_live_state_other_chains.json` — Arc/HyperEVM/Robinhood/Ink/Monad sequential rescan (fixes RPC batch gaps; Arc 10 owner-zero initiable; HyperEVM 5 non-init; Monad 0 owner-zero).
- `evidence/initialize_call_simulation.json` — `eth_call` initialize simulations: 81/81 OK, per-router raw results.
- `evidence/fork_fresh_pins.log` — fresh-pin Foundry test: 3/3 pass, balances/gas, negative controls.
- `evidence/prices_and_fees.json` — Chainlink ETH/USD $1539.05 (ethereum pin 26740746), BNB/USD $454.51046344 (bsc pin 142304145), descriptions/rounds/raw.
- `evidence/base_l1_fee_oracle.json` — Base GasPriceOracle getL1Fee samples ~495,610,293 wei; upper bound 200B 970,488,713 wei; l1BaseFee 48,410,698 wei; decimals 6.
- `evidence/bridge_quotes.json`, `evidence/bridge_quotes_return.json` — live Across/LiFi ETH<->Base and ETH<->BSC quotes (raw JSON, no keys).
- `evidence/other_routers_and_controls.json` — Robinhood owner-set router `0xda4522...` balance 0.00356101 ETH, owner, withdraw revert; Arc init sim.
- `evidence/calculations.json` — full arithmetic gross/gas/bridge/all-in/min capital per router.
- `evidence/dossier_reconciliation.json` — claim-vs-live differences; `evidence/siblings_overlap.json` — sibling table and duplicate checks; `evidence/pin_headers.json` — raw block headers at pins.
- Source evidence (dossier harness, read-only): decompiled old implementation `research/campaigns/.../wave_54/work/bloom-trading-bot/decomp/hd_old_impl/decompiled.sol` and `evidence/src_*.json`; routers are not fully source-verified on explorer; runtime/fork verified. `evidence/broadcast_dryrun.log` — dry-run 3/3 tests pass.
- **UNVERIFIED:** Unknown ERC-20 dust beyond the 11 major tokens scanned on funded chains; Solana `b1oom...` program authority/state (out of scope); BSC private-RPC endpoint availability (configured via env by user). None changes the dust NO-GO.
