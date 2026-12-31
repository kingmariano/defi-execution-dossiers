# EX-394 — cro.trade Spot — Cronos

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:31:34Z / Cronos block `114753005`
**Dossier:** `extractables/executable_now/EX-394-cro.trade-spot-legacy-v5-fcku-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy `CroTradeRouterV5` (`0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22`) bug is real and still live. At fresh Cronos block `114753005`, the router still holds exactly `115,000 FCKU` and its codehash, unpaused state and owner are unchanged. A fresh fork at that block executes the whole sweep and WolfStreet sale atomically, yielding `2.654290379347001987 CRO` gross (`$0.08385` at live WCRO `$0.0315898`). After ~1.2M gas at live 378.75 gwei (`0.4545 CRO` = `$0.01436`), on-chain net is only **`2.199790379347001987 CRO` ≈ `$0.0695`**. Even the zero-cost gross ceiling is 59.7× below the $5 GO floor, and the live Relay repatriation quote charges a fixed `2.2747 CRO` fee on a 3 CRO transfer (larger than the whole net profit). **NO-GO: profit < $5**, with the bridge round-trip additionally uneconomic.

## 1. Dossier re-derivation against live state

- Chain: Cronos mainnet, chain id `25`; fresh pinned block `114753005`, hash `0x53b1296202384eabe629af78ace57ed11fca4687b3faa2b6411ea2e423a2291a`, timestamp `1798605094` (`2026-12-30T04:31:34Z`). Dossier pin was `114610937`.
- Deployed target `CroTradeRouterV5 = 0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22`; bytecode size `23,922`, codehash `0xc5e5873669a76d402d092673175d09196649a11a6f0691f0d9cfd798dc7a466e` (matches dossier and Sourcify verified source). `paused() = false`; `owner() = 0xE57653C10A1c044403e4863eb16F4bD7A255382D`.
- FCKU `0x709ad1B16f020Bb49688Ba76AB768875CEdba4b9`: 18 decimals, symbol `FCKU` (live `symbol()`), totalSupply `1,000,000,000e18`, transfer tax 2.5% (observed in fork: 115,000 FCKU becomes 112,125 FCKU at attacker). `FCKU.balanceOf(V5) = 115,000,000,000,000,000,000,000` wei at block `114753005`.
- Root cause path in deployed code: `swapExactTokensForTokens(tokenIn, tokenOut, amountIn, amountOutMin, path, dexRouter, deadline)` (selector `0x...` verified from Sourcify source in dossier recon) has **no `amountIn > 0` check**, computes `actualBalance = IERC20(tokenIn).balanceOf(address(this))`, max-approves `path[0]` to caller-supplied `dexRouter`, and calls `swapExactTokensForTokensSupportingFeeOnTransferTokens` on it. With `amountIn=0`, `path=[FCKU,FCKU]`, attacker `dexRouter` has code and its callback pulls `amountIn = actualBalance = 115,000 FCKU` via `transferFrom(V5, attacker, 115000e18)`. The attacker then approves WolfStreet `0xe1412941248833B538dF80810D68583B7e27f74C` and `sellTokens(FCKU,112125e18,0)` returns CRO.
- Reachability at fresh pin: no role/allowlist/paused guard; `dexRouter` is caller supplied; attacker EOA cannot be `dexRouter` (no code → call to non-contract reverts), so the minimal wrapper contract in `broadcast/src/CroTradeLegacyExploit.sol` is required (control confirmed by dossier EOA test).
- Fresh fork evidence: `forge test --fork-url https://rpc.cro.trade --fork-block-number 114753005 --match-test testFinalExploit -vv` → `[PASS] testFinalExploit() (gas: 1067309)` with `router FCKU before 115000000000000000000000`, `router FCKU after 0`, `attacker CRO gross gain 2654290379347001987`, deploy gas `768494`, exploit gas `322152` (`evidence/fork_test_fresh.log`).
- Control: `eth_call` at block `114753005` returns V5 `paused()=0x0`, paused false; FCKU transfer tax confirmed by exact fork output.

### Difference table: dossier vs live

| Claim | Dossier at block 114610937 | Live at block 114753005 | Difference / effect |
|---|---|---|---|
| V5 bytecode / codehash | 23,922 B / `0xc5e587...7a466e` | same | unchanged |
| `paused()` / owner | false / `0xE576...382D` | false / `0xe576...382d` | unchanged |
| V5 FCKU balance | `115000000000000000000000` | `115000000000000000000000` | unchanged |
| V6c BTB balance | `960000000000000000000` | `960000000000000000000` | unchanged |
| Fork gross CRO | `2654290379347001987` | `2654290379347001987` | exact match |
| Gas price | `378750000000` wei | `378750000000` wei | exact match |
| CRO price | $0.03148 | $0.031589826 (DefiLlama 2026-12-30) | +0.35%; net $0.0692 → $0.0695 |
| Net after gas | 2.19979 CRO (~$0.0692) | 2.199790379347001987 CRO ($0.06949) | unchanged/negligible |
| Profit verdict | EXTRACTABLE headline | <$5 gross and net; bridge round-trip negative | NO-GO correction |

No dossier error in addresses/token/decimal/gas/fork output; the dossier's "EXTRACTABLE" classification omitted the $5 campaign floor and bridge-repatriation cost. Its secondary note that V6c BTB is non-realizable is confirmed below.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cronos** (treasury funding): live Relay depository quote (via relay.link; saved `evidence/bridge_relay_eth_to_cro_0p01.json`): `0.01 ETH` → `488.591684940807056632 CRO` at `2026-12-30`; fees shown `0.0000418947 ETH` L1 gas (`$0.0658`) + `0.0000328366 ETH` relayer (`$0.0516`) + `0.0000001914 ETH` relayerGas (`$0.0003`) + `$0.0513` relayerService, total fee ≈ `$0.169`; ETA small (Relay depository, seconds-minutes; `timeEstimate` absent in quote, so exact ETA UNVERIFIED but the route is live). Fallback: official Cronos Bridge (`bridge.cronos.org`, Crypto.com bridge) or Crypto.com App/Exchange CRO deposit (~KYC). Gas token: CRO is native Cronos gas token; no swap needed.
- **Cronos → ETH** (profit repatriation): live Relay quote (`evidence/bridge_relay_cro_to_eth_3.json`): `3 CRO` → `0.000013851669190986 ETH` (`$0.02176`), with relayer fee `2.2746781120223251 CRO` (`$0.07165`) + destination/Polygon gas accounting `$0.00038` and relayerGas/service inside that fee. For the dossier's 2.2 CRO net profit, the fixed `2.27 CRO` relayer fee exceeds the entire balance; an output quote for 2.2 CRO on Relay would be below minimum/uneconomic. Fallback: official Cronos Bridge withdrawal to Ethereum (Cronos Bridge supports CRO/ETH; withdrawal completion needs checkpoint time and destination L1 gas) or Crypto.com CEX sale/withdrawal (KYC). **All-in ETH-treasury net after these costs is negative (~-$0.10 to -$0.25)**, versus on-chain net +$0.0695.
- There is no L1 data fee concept on Cronos EVM execution like OP-stack; target-chain gas at pinned gas price is 0.4545 CRO for 1.2M gas.
- Funding + repatriation alone costs more than 2× gross: `$0.169 + >=$0.07` vs `$0.0838` gross.

## 3. Private mempool / front-running

- Cronos is an EVM chain with a public mempool and no canonical Flashbots Protect / MEV Blocker relay for Cronos identified. The exact private-submission option in the package is `PRIVATE_RPC_URL` in `broadcast/submit.sh` (a trusted/validator/private RPC that accepts `eth_sendRawTransaction`); public RPCs expose the deployment/exploit tx.
- Copycat analysis: the exploit transaction's calldata reveals the target router (`0xA68E...`) and `amountIn=0`; a searcher can copy the minimal wrapper contract and front-run with higher gas. Since the exploit contract is stateless and the value is only `2.654 CRO` gross (~$0.084), rational copycat incentives are low but not zero; mitigate by atomic deploy+exploit (single script run), tight deadline (`block.timestamp+300`), and private submission.
- Because the package is a NO-GO, no public-mempool broadcast is recommended at all. The dry-run path in `broadcast/run.sh` submits nothing.
- If ever broadcast, rollback: if deploy succeeds and exploit fails, contract holds 0; if exploit lands, FCKU is sold to CRO in same tx and forwarded to sender; no residual EOA approvals (only the disposable exploit contract was approved by the router's temporary max approval, and it is empty afterwards).

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** not applicable/needed. The only attacker capital is gas; the token asset is pulled from the vulnerable router inside the same atomic call. No principal is borrowed. Required CRO gas = `0.4545 CRO` (`$0.01436`) at live 378.75 gwei; that is dust below the $500 budget and below the $5 profit threshold. A CRO flashloan would add a fee and repayment path for no benefit.
- **Acquisition-only flashloan:** not applicable — no token purchase is needed; FCKU is supplied by the victim router.
- **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT position is required or produced.
- **Flashloan + collateralized loop:** not applicable — no collateral, no loop (router balance is swept to zero in one call; no stream).
- **Cross-chain/non-atomic variant:** not applicable — the exploit is single-transaction atomic; only gas funding crosses chains via Relay/ETH→Cronos.
- **Final determination: unnecessary (capital is gas dust 0.4545 CRO / $0.0144)**. `flashloan_feasible=false`, provider string documents no lender needed, fee 0.

## 5. Minimum capital and loopability

- All-in on-chain minimum: gas only `1,200,000 × 378.75 gwei = 454,500,000,000,000,000 wei = 0.4545 CRO = $0.01436`; no principal, no token acquisition, no approval cost beyond included gas, no lock, no slippage beyond the 2.5% FCKU token tax (the fork output already nets the tax).
- Fits `$500` budget trivially (0.0144 USD). If starting on Ethereum, the 0.01 ETH bridge quote costs ~$15.71 principal plus ~$0.169 fee + L1 gas; to fund just 0.5 CRO requires a smaller quote (~0.0011 ETH), but the L1 gas and fixed routing costs still exceed the $0.0695 upside (UNVERIFIED exact minimum quote; live 0.01 ETH quote is saved and already shows fixed costs > gross). Either way the $5 GO floor fails.
- Loopability: **false**. V5 FCKU balance goes from 115,000 to 0 in the single call (`evidence/fork_test_fresh.log`). A second call reverts/no value until a third party sends new FCKU to V5. V6c BTB sibling is finite dust and incremental gas `~0.1136 CRO` > gross `0.0198 CRO` (net negative). No epoch/stream/referral/reinvest mechanism. `loops=0`, binding constraint = one-shot router balance and sub-$5 size.

## 6. Maximum profit and siblings

- Optimized size = full router balance (only possible size; any smaller `amountIn` is ignored because V5 uses `balanceOf(this)`, so the only extraction is all 115,000 FCKU). Arithmetic:
  - FCKU in: `115,000,000,000,000,000,000,000` wei (115,000 FCKU)
  - 2.5% fee-on-transfer: attacker receives `115,000 × 0.975 = 112,125` FCKU
  - WolfStreet quote/fork output: `2,654,290,379,347,001,987` wei = `2.654290379347001987 CRO`
  - Gross USD: `2.654290379347001987 × $0.031589826 = $0.083842`
  - Gas: `1,200,000 × 378.75e9 = 0.4545 CRO`; USD `0.014358`
  - Net: `2,199,790,379,347,001,987 wei = 2.199790379 CRO = $0.069487`
  - Even zero-gas gross ceiling `$0.08384` is 59.6× below `$5`.
- Sibling table:

| Target | Chain | Address | Live balance / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| CroTradeRouterV5 | Cronos | `0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22` | 115,000 FCKU | 2.65429 CRO gross; 2.19979 CRO net ($0.0695) | live, fork-proven, NO-GO on size | `cronos_state.json`, `fork_test_fresh.log` |
| CroTradeRouterV6c | Cronos | `0x07a383E7833B15d9B1f8bab808255B02bB5A8116` | 960 BTB (10% tax) | 0.01981 CRO gross; incremental exploit gas ~0.1136 CRO → net −0.0938 CRO | non-realizable | `cronos_state.json` + dossier BTB quote |
| CroTradeTgBotRouter | Cronos | `0x28d373d407acd655bc1e2922bc4a299ef6f70f0b` | 1 wei MCGA | $0 | dust | dossier recon/bs2 |
| Other 22 cro.trade deployments (V2/V3/V4/V7/V9/V10, factories, EIP-1167 accounts, burner, delegates) | Cronos | see `research/.../cro.trade-spot/recon/deployments_summary.json` | no positive token value beyond dust in dossier Blockscout snapshot | $0 | no live value found | dossier recon/bs2 + fresh V5/V6c direct reads |
| Other chains | — | — | no cro.trade router deployment outside Cronos found in dossier discovery | — | none | dossier branch full |

- Duplicate/overlap check: all 416 `pocs/INDEX.csv` dossiers and all existing `EX-01…EX-393` reports were grepped for `0xA68Eb1E3`, `CroTradeRouter`, `cro.trade` and `FCKU`; only EX-394 matches. No duplicate GO, no shared-family overlap with Ex-400/401 or EX-371/EX-150.
- What caps total: the router balance is fixed and gas is non-zero; bridge fixed fees exceed gross.

## 7. Timing, locks and maturity

- Gate: none beyond a live block/gas. Permissionless call; no oracle, epoch, keeper, victim or admin action. Deadline is caller-chosen (`block.timestamp+300`), so execution is atomic once deployed.
- Lock: none. `maturity_days=0`, `maturity_date=""`.
- Dated calendar:
  - T0 (now, 2026-12-30T04:31:34Z pinned): prepare signed deploy+exploit tx locally; dry-run fork verifies 2.65429 CRO gross and 115,000→0 FCKU.
  - T0+seconds: if user insists, broadcast via private RPC with `CONFIRM_BROADCAST=YES`; deploy + exploit mine; attacker EOA receives 2.65429 CRO gross.
  - T0+minutes: sell/keep CRO; repatriation via Relay (fee 2.27 CRO) is uneconomic; no path to reach $5 at any timing.
- Can the gate be manufactured? N/A — already permissionless; cannot manufacture more FCKU balance in router without a third party sending it.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy V5 balance zeroed by another actor or token pause/blacklist | L (balance unchanged at pin) | H (profit →0) | Preflight read V5 FCKU balance/codehash/paused at latest block; abort if changed | L |
| Smart contract: attacker wrapper callback/ABI mismatch | L | H | Fork test at block 114753005 and package dry-run pass; stateless contract | L |
| Market: CRO price drop / FCKU exit slippage | L | M | WolfStreet live quote/PoC exact 2.654 CRO; 2.5% tax already in output; tiny value | M (already sub-$5) |
| Execution: gas spike / deploy gas above budget | M | M | Budget 1.2M gas at pinned 378.75 gwei; abort if gas price > ~750 gwei or simulation net <= 0 | L |
| MEV/front-run: copycat sweeps router first from public mempool | M | H | Use private/trusted RPC `PRIVATE_RPC_URL`; tight deadline; atomic script; value tiny limits incentive | M |
| Bridge: Relay fixed fee 2.27 CRO / route failure | H | H | Do not bridge; hold CRO or use official Cronos Bridge/CEX fallback; adds cost > profit | H (decisive NO-GO) |
| Regulatory/legal: CEX KYC or token classification | L (Cronos native CRO, no securities feature; no KYC needed to hold) | L | Do not use CEX; keep on-chain; sanctions screening on sender only | L |
| Counterparty/admin: owner can pause/upgrade? V5 is legacy, owner EOA cannot affect caller path while unpaused | L | M | Preflight paused() false and codehash unchanged; no upgrade proxy | L |
| Token behavior: FCKU 2.5% tax changes? | L | M | Fork observed exact 112,125 FCKU; preflight fork/dry-run; abort if output deviates | L |

- Worst-case loss: on-chain gas `0.4545 CRO (~$0.0144)` plus (if bridging from ETH) L1 gas + route fee ~$0.17–$0.24, total **<$0.30** out of the $500 budget. Upside max `$0.0695`; risk/reward is negative after bridge. No funds are locked beyond transaction gas.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links, private-mempool route, rollback/exit.
- `broadcast/run.sh` — dry-run by default; requires `RPC_URL` and `PRIVATE_KEY` from env; only passes `--broadcast` when `CONFIRM_BROADCAST=YES` (never prints key). Uses `forge script script/Exploit.s.sol:ExploitScript --rpc-url $RPC_URL`.
- `broadcast/submit.sh` — refuses unless `CONFIRM_BROADCAST=YES`; uses optional `PRIVATE_RPC_URL` for private/validator submission; still runs the same guarded Foundry script.
- `broadcast/src/CroTradeLegacyExploit.sol` — wrapper contract; `exploit(deadline)` calls V5 with zero `amountIn`, callback transfers FCKU from V5, sells via WolfStreet, forwards CRO to sender.
- `broadcast/script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(pk)`/`vm.stopBroadcast()`; `PRIVATE_KEY` read via `vm.envUint("PRIVATE_KEY")` only.
- `broadcast/unsigned_tx.json` — unsigned deployment bytecode + exploit-call template for chain 25.
- `broadcast/foundry.toml` — solc 0.8.24, evm_version shanghai (matching Cronos fork; paris caused NotActivated on V5's PUSH0/shift opcodes in local test, shanghai passed).
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-394-cro.trade-spot-legacy-v5-fcku-sweep/broadcast
  export RPC_URL="https://rpc.cro.trade"
  # export PRIVATE_KEY=<from local wallet/secret manager>   # from your wallet env, never commit
  ./run.sh                     # dry-run only
  CONFIRM_BROADCAST=YES ./run.sh
  ```
- Preflight checks: chain id 25, V5 codehash `0xc5e587...7a466e`, `paused()=false`, FCKU balance ≥ gas break-even; dry-run success. Abort if any fails or if V5 balance changed.
- Simulation/fork evidence: `evidence/fork_test_fresh.log` (fresh fork at block 114753005), `evidence/package_dryrun.log` (package script dry-run at latest block, `Script ran successfully`). Explorer: https://explorer.cronos.org/address/0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22
- Private-mempool command: no canonical Cronos Flashbots relay; set `PRIVATE_RPC_URL` to a trusted/validator RPC and run `CONFIRM_BROADCAST=YES ./submit.sh`; never submit to public mempool with copycat risk.
- Rollback/exit plan: if deploy succeeds and exploit reverts, abandon empty contract (loss deploy gas ~0.29 CRO = $0.009); if exploit lands, CRO is in sender EOA, no token approval from EOA, no rollback. If using bridge, return CRO via Relay/official bridge/CEX; note Relayer fee > profit.

## 10. Verdict and reasoning

- **NO-GO — decisive blocker: profit < $5 even before gas.** Live gross ceiling is `2.654290379347001987 CRO = $0.08384`; after on-chain gas net is `2.199790379347001987 CRO = $0.06949`; the $5 floor requires `158.28 CRO` net (6,876× more FCKU at current price, or CRO price ~$2.27 given current 2.19979 CRO net). Additionally, live Relay `Cronos→ETH` fixed fee `2.2747 CRO` exceeds the entire balance, making ETH-treasury all-in net negative.
- What would change the verdict: (a) CRO price rises to ≥ `$2.273` (still ~72× current) so 2.19979 CRO nets ≥$5, or (b) V5/router balance grows to ≥ `~158.3 CRO` of realizable value (≥ `~790M FCKU` at current price/tax), plus a bridge route whose fixed fee is trivial; or (c) a no-fee repatriation path to a $5+ target. Until then, NO-GO.
- Residual caveats for parent: the dossier's evidence tier `fork-executed` is accurate for the mechanism, but its EXTRACTABLE label is not a GO; this report reconciles to `no_go`. The package is shipped complete and guarded for reproducibility even though no broadcast is advised.

## 11. Evidence index

- `evidence/cronos_state.json` — raw JSON-RPC reads at Cronos block `114753005`, block header, V5 paused/owner/FCKU balance, FCKU symbol/name/decimals/totalSupply, V6c BTB balance, code sizes/hashes, gasPrice `0x582f425b80` (378.75 gwei), chainId `0x19`.
- `evidence/fork_test_fresh.log` — Foundry fork test at block `114753005` (rpc `https://rpc.cro.trade`): PASS, FCKU 115000e18→0, CRO gain `2654290379347001987`, gas logs.
- `evidence/package_dryrun.log` — broadcast package dry-run (`--skip-simulation` after local simulation) at latest Cronos block; Script ran successfully.
- `evidence/prices_live.json` — DefiLlama live prices: WCRO `$0.0315898263`, WETH `$1569.49`, WPOL `$0.0548248`, USDT `$0.999057`, DAI `$1.000004` (timestamps 1798608164–1798609802).
- `evidence/economics.json` — full arithmetic: gross/gas/net wei+USD, V6c sibling, bridge quotes, threshold needed.
- `evidence/live_vs_dossier.json` — fresh vs dossier state comparison, code hashes, fork result.
- `evidence/siblings.json` — sibling table and duplicate/overlap check against 416 dossiers and prior reports.
- `evidence/bridge_relay_eth_to_cro_0p01.json` and `evidence/bridge_relay_cro_to_eth_3.json` — raw Relay quote responses (funding and repatriation; no API key).
- Any `UNVERIFIED`: exact minimum Relay ETH→CRO quote size below 0.01 ETH; Cronos-only private-relay endpoint availability (`PRIVATE_RPC_URL` chosen by user). Neither changes the decision: gross ceiling is 59.7× below $5.
