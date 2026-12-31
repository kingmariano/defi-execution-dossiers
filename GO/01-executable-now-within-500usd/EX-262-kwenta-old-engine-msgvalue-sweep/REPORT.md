# EX-262 — Kwenta deprecated Smart Margin v3 Engine `msg.value` reuse — Base

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:30:54Z / Base block 77019396 (hash `0xa2392c47ddde9543f393eb8694556669dbe2f8043e053e6c4edffd87b1adcb42`)
**Dossier:** `extractables/executable_now/EX-262-kwenta-old-engine-msgvalue-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Deprecated Kwenta Engine implementation `0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478` on Base still holds **0.01 ETH** (`10,000,000,000,000,000` wei) and its payable `multicall` + payable `fulfillOracleQuery` path still lets anyone reuse `msg.value` across subcalls to drain the contract's pre-existing ETH.
- Fresh live state at Base block **77019396** confirms codehash `0x535645eb...f480`, 22,090 bytes, balance exact 0.01 ETH; fresh fork test and fresh anvil execution both drain it to 0 and net the attacker **+0.01 ETH**.
- Gross value at live Chainlink Base ETH/USD **$1,540.63** is **$15.4063**. After live gas (L2 + L1 data fee), Across funding/repatriation fees and L1 funding gas, expected **net now = $15.35**.
- Minimum all-in capital is **$0.52** using K=51/101 subcalls (limited by Across minDeposit ~0.00033 ETH + L1 gas); the simple K=2 path needs ~$15.50. Both are far inside the **$500** budget; no lock, no gate, no flashloan needed.
- **GO — executable_within_budget** (confidence HIGH). Dossier's $15.85 headline slightly overstates net because it used a stale ETH price and omitted bridge/funding/repatriation.

## 1. Dossier re-derivation against live state

**Protocol/chain:** Kwenta (perps aggregator / Smart Margin v3 Engine), Base mainnet chain id **8453**.

**Fresh pin:** Base block `77019396`, hash `0xa2392c47ddde9543f393eb8694556669dbe2f8043e053e6c4edffd87b1adcb42`, timestamp `1798594254` = **2026-12-30T01:30:54Z**. (Dossier pin: block `76000000`, hash `0xa3e618b2...36b3`, ts `1798390375`.)

**Deployed code / balances at fresh pin** (`evidence/live_state_raw.json`):

| Contract | Code size | Codehash | ETH balance |
|---|---:|---|---:|
| Deprecated Engine impl `0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478` | 22,090 B | `0x535645eb6a46345b43586bfe9f535412161c01498c3cbabf0dd66f789ac4f480` | **10,000,000,000,000,000 wei (0.01 ETH)** |
| Current Engine proxy `0xe331a7eeC851Ba702aA8BF43070a178451d6D28E` | 183 B | `0xa56da91a02d3141840b66d642d1d7790a68b3cbbb603ecedde711c75ced68c68` (impl slot `0xe0adc...`) | 3,530 wei |
| Current impl `0xE0adcEde8853725A99bFAb7eBfd51A96d4c00000` | 22,416 B | `0xda7500f0f1b464faeb48dd4d56ee38f1fbbeea94275fbda341b8703caf2d570b` | 0 |
| Historical impl `0xD1F129e0cDd3Cc5c65ea00041623841C3d709F83` | 21,917 B | `0xe661cfaae14e8e3f59453bec7ab5bff16d6940cd8d89ff9a7747874d23c83222` | 0 |
| Historical impl `0x6b17Cfa48ee616C864e5310e4a04b863051CCCeA` | 20,131 B | `0x714df80c2b8872193f75cd3f31fce833c3b063c24cf9e7f8ae8bb85f8b9de065` | 0 |

Token reads at pin: old impl holds `4,990,000,000,000,000,000` wei of snxUSD `0x09d51516F38980035153a554c26Df3C6f51a23C3` (locked, not moved by this path); USDC/WETH = 0. Current proxy holds `2,558,597,571,229,781,132,377` wei snxUSD + `46,405,807` USDC units + 3,530 wei ETH.

**Bug path in deployed code:** `MulticallablePayable.multicall(bytes[])` (`0xac9650d8`) is payable and delegatecalls each element to `address(this)`, preserving the original `msg.value` in every subcall. `EIP7412.fulfillOracleQuery(address payable EIP7412Implementer, bytes data)` (`0x582dbef5`) is public payable and forwards `msg.value` to the caller-supplied implementer. With `msg.value = 0.01 ETH`, two `fulfillOracleQuery(sink, "")` subcalls forward `2 x 0.01 ETH` from the contract (0.01 pre-existing + 0.01 incoming = 0.02), draining its balance to zero while the sink receives 0.02 ETH and the attacker nets +0.01 ETH. No ownership, allowlist, oracle, signature, or user interaction is required.

**Live proof:** Fresh Base fork test at block 77019396 (`evidence/fork_poc_fresh.log`): all K = 2, 3, 5, 11, 21, 51, 101 drain tests PASS; old impl `balance -> 0`, attacker net `+10,000,000,000,000,000` wei. Fresh anvil fork at block 77019396 (`evidence/anvil_simulation.json`): deploy `KwentaDrainSink` tx `0x87c32c76...` gasUsed 158,432; exploit tx `0x4ec91b42...` gasUsed 57,219; attacker `0x...bEEF` went from `0.999999109767288547` to `1.009998785232008609 ETH` (+0.009998785 ETH total after deployment + exploit gas). Morpho zero-fee flashloan variant also fork-proved (`test_morphoZeroFeeFlashloanDrain`, profit 0.01 WETH, old impl drained to 0).

**Dossier differences:** balance/codehash/state unchanged; ETH price changed from dossier `$1,585.54` to live `$1,540.63` (gross $15.85 -> $15.4063); dossier omitted bridge/repatriation; dossier gas was internal 75,509 / test 331,661 incl deploy vs fresh deploy 158,432 + exploit 57,219. Full table in `evidence/dossier_reconciliation.md`. No false positive: bug still live and reachable.

## 2. Cross-chain funding and repatriation (ETH treasury)

Treasury is ETH on Ethereum mainnet. Target-chain gas asset is ETH on Base, so no gas-token swap is needed.

- **ETH -> Base:** Across SpokePool native ETH. Live quote 2026-12-30 (`evidence/bridge_quotes.json`, quoteBlock 26740140, ts 1798597715): deposit **0.011 ETH** on Ethereum -> **0.010997036841 ETH** on Base; total fee **0.000002963159 ETH** (~$0.0046); quote limits minDeposit ~0.000323-0.000325 ETH, maxDeposit ~200.5 ETH; expected fill ~2 s. Contracts: Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. L1 source tx gas modelled 200,000 gas at live L1 gas price `53,665,779 wei` = **0.000010733 ETH** (~$0.0165).
- **Base -> Ethereum:** Across SpokePool. Live quote: deposit **0.020993 ETH** on Base -> **0.020971520221 ETH** on Ethereum; total fee **0.000021479779 ETH** (~$0.0331); ~2 s; source Base tx gas ~$0.0011 (reserve 0.000002 ETH on Base).
- **Fallbacks:** Official Base canonical bridge: Ethereum `L1StandardBridge` `0x3154Cf16ccdb4C6d922629664174b904D80F2C35` `depositETH(uint32,bytes)` (~minutes, L1 gas only) for funding; withdrawal via Base `L2StandardBridge` `0x4200000000000000000000000000000000000010` then L1 prove/finalize (~7-day challenge, not suitable for quick $15 profit); alternatively hold Base ETH, or CEX Base->Ethereum ETH (KYC/fees).
- **Net repatriated value:** Gross 0.01 ETH = $15.4063. Costs: Across-in fee $0.0046 + L1 funding gas $0.0165 + Base deploy/exploit gas (L2 $0.0025 + L1 data ~$0.00001) + Across-out fee $0.0331 ≈ **$0.0567**; plus $0.0031 unrepatriated Base dust ignored. **Net now = $15.3459 ≈ $15.35** (0.00996079 ETH returned net over the 0.011 ETH funded plus L1 gas). All-in net is positive and robust to bridge fee/gas variance.

## 3. Private mempool / front-running

Base is an OP-Stack single-sequencer chain with **no public peer-to-peer mempool**: Base docs state nodes do not gossip pending transactions and public RPC endpoints removed txpool namespace (verified in Base docs during this run). Submit via the official sequencer submission endpoint `https://mainnet-sequencer.base.org` (tx submit only) or a reputable MEV-protected Base RPC / own node; avoid providers exposing `txpool_content`. No Flashbots Protect on Base is required (Flashbots Protect is Ethereum mainnet); third-party private Base relays are optional and were not independently verified.

**Copycat analysis:** the exploit is visible only to the submission path/sequencer, not a public mempool. If a copycat nevertheless sees and races with the same call, they must supply their own 0.01 ETH and drain first. Our transaction then reverts atomically (old impl has 0 + 0.01 msg.value cannot fund two 0.01 subcalls; fork test `test_eoaDirect_k2_repeat_fails` PASS), so we lose only gas (~$0.0000003) and already-incurred bridge fees (~$0.02 for a 0.011 ETH funding round trip) — no principal loss beyond recoverable Base ETH. Run preflight immediately before sending; abort if old impl balance != 0.01 ETH.

## 4. Flashloan feasibility

Required asset is ETH (or WETH unwrapped to ETH) to pass `msg.value` to `multicall`. Lender reads at Base block 77019396 (`evidence/lender_liquidity.json`):

1. **Atomic flashloan of required asset — FEASIBLE, fork-proven:** Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` holds **93,941.9456 WETH**; `flashLoan(WETH, 0.01e18, data)` fee **0 bps**. Fork test at block 77019396 (`FlashloanTest`): borrow 0.01 WETH -> unwrap -> `multicall{value:0.01}(2 x fulfill)` -> sink returns 0.02 ETH -> wrap 0.02 WETH -> repay 0.01 WETH -> **0.01 WETH profit**, old impl drained to 0; internal gas 146,340. Repayment math: 0.01 WETH borrowed + 0 fee = 0.01 WETH owed; contract ends with 0.02 WETH, so repayment leaves 0.01 WETH gross.
2. **Acquisition-only flashloan:** NOT APPLICABLE — there is no separate token/position to acquire; the asset borrowed is the ETH used for `msg.value`.
3. **LP/receipt/PT token flashloan:** NOT APPLICABLE — no LP/receipt/PT token is needed or accepted; flashloan provider tokens (WETH) are only wrapped ETH.
4. **Flashloan + collateralized loop:** NOT APPLICABLE — no leverage or collateralized loop exists; one-shot balance drain.
5. **Cross-chain/non-atomic variant:** NOT NEEDED — exploit is single-block atomic on Base; no bridge/epoch/victim transaction dependency.
6. **Final determination: FEASIBLE but UNNECESSARY.** Capital is dust: direct own-capital K=2 plan requires 0.01 ETH principal ($15.50 all-in) and K=11 ~$1.57; K=51/101 ~$0.52 all-in (Across minDeposit floor). All << **$500** budget; direct path uses less gas/contract complexity. Fallback lenders if ever wanted: Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **21.0072 WETH**, fee 0 bps; Aave V3 `aBasWETH` `0xD4a0e0b9149BCee3C920d2E00b5dE09138fd8bb7` holds **21,462.6587 WETH**, 5 bps (0.01 ETH -> 0.010005 WETH repay, fee 0.0000005 ETH = $0.00077); Uniswap V3 WETH/USDC pool `0xd0b53D9277642d899DF5C87A3966A349A798F224` holds **2,466.7405 WETH**, fee 5 bps.

## 5. Minimum capital and loopability

All-in from Ethereum treasury (principal + Base gas + Across in/out fees + L1 funding gas; no flashloan fee, no token acquisition, no lock):

| K subcalls | msg.value (principal) | Base gas ETH (model) | Across deposit ETH (incl. minDeposit) | L1 funding gas ETH | All-in capital USD |
|---:|---:|---:|---:|---:|---:|
| 2 | 0.010000 | 0.00000162 | 0.010052 | 0.00001073 | $15.50 |
| 3 | 0.005000 | 0.00000176 | 0.005027 | 0.00001073 | $7.76 |
| 5 | 0.002500 | 0.00000204 | 0.002515 | 0.00001073 | $3.89 |
| 11 | 0.001000 | 0.00000288 | 0.001008 | 0.00001073 | $1.57 |
| 21 | 0.000500 | 0.00000429 | 0.000507 | 0.00001073 | $0.80 |
| 51 | 0.000200 | 0.00000850 | 0.000330 (minDeposit) | 0.00001073 | **$0.52** |
| 101 | 0.000100 | 0.00001551 | 0.000330 (minDeposit) | 0.00001073 | **$0.52** |

- **Fits $500?** Yes; minimum all-in **$0.52** (K=51/101), recommended simple K=2 $15.50. Exact shortfall: none.
- **Loopability:** **Not loopable** (`loops=0`). Old impl has one fixed 0.01 ETH residual; after spending it, balance is 0 and a repeat multicall with K=2 reverts (fork test). There is no stream, epoch, or new deposit. Single execution profit curve: one step +$15.35 net; stop condition = old impl balance 0. Binding constraint = one-shot residual balance.
- **Worst-case loss:** if deploy lands and exploit fails/reverts (copycat or state change), only deployment gas (~0.0000011 ETH ≈ $0.002) + bridge round-trip fee/gas (~$0.055) are lost; principal 0.01 ETH remains in the attacker EOA/on Base and is recoverable. If key compromised, cap exposure to funded wallet; use dedicated low-balance key.

## 6. Maximum profit and siblings

- **Maximum extractable:** capped by old impl's fixed 0.01 ETH = **$15.4063 gross**; **max net $15.35** after all costs. K=2 gives lowest gas and same gross; K=51/101 lower capital but slightly higher gas (net ~$15.31). No leverage to increase gross; no additional value in other implementations/proxy.
- **Siblings table:**

| Target | Chain | Address | Value / TVL | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Deprecated Engine impl v0.8.20 (primary) | Base | `0x7219cE...Ae478` | 0.01 ETH + 4.99 snxUSD | **$15.35 net** | Live, fork+anvil proven; `evidence/live_state_raw.json`, `fork_poc_fresh.log` |
| Historical Engine impl `0xD1F1...` | Base | `0xD1F129e0cDd3Cc5c65ea00041623841C3d709F83` | 0 ETH | $0 | Live codehash match; zero balance |
| Historical Engine impl `0x6b17...` | Base | `0x6b17Cfa48ee616C864e5310e4a04b863051CCCeA` | 0 ETH | $0 | Live codehash match; zero balance |
| Current Engine proxy `0xe331...` | Base | `0xe331a7eeC851Ba702aA8BF43070a178451d6D28E` | 3,530 wei ETH + 2,558.60 snxUSD + 46.405807 USDC | $0.0000054 gross wei (< gas >$0.0004) | Same multicall path drains 3,530 wei; fresh fork `test_proxyDust_k2`; sUSD/USDC locked |
| Current Engine impl `0xE0ad...` | Base | `0xE0adcEde8853725A99bFAb7eBfd51A96d4c00000` | 0 | $0 | zero balance |
| Optimism Smart Margin v2 Factory / accounts | Optimism | `0x8234F990...` / 11,953 account proxies | 49.768424 USDC locked (Factory); user-owned ETH in accounts | $0 | Dossier verified no sweep/withdraw; not re-audited this pass beyond dossier; not a sibling path on Base |
| Same selector/pattern on other chains | multi-chain | Kwenta Engine historical impls only Base | 0 | $0 | Deployer `0x12d970...` / `0x1f908d...` Base-only lineage per dossier; no other live value-holding impl found |

- **What caps total:** single residual 0.01 ETH on one contract; base fee/L1 bridge costs; all other balances locked or zero. Duplicate/overlap check: `pocs/INDEX.csv` contains only EX-262 for Kwenta; no other EX-01..EX-223 report targets Kwenta or `0x7219...` (grep found only unrelated evidence string); no duplicate GO created.

## 7. Timing, locks and maturity

- **Gate:** none. The call is permissionless immediately at current state; no oracle/epoch/report/liquidation/victim/keeper needed. No privileged role or allowlist.
- **Locks/maturity:** none (`maturity_days=0`, `maturity_date=""`). Profit is liquid ETH in attacker EOA after one atomic exploit tx.
- **Dated calendar:** T0 = now (2026-12-30T01:30:54Z pin); fund Base with ~0.011 ETH via Across (2 s) or canonical bridge (~minutes); deploy sink + call multicall in next Base blocks (~1-2 s); bridge ~0.020993 ETH back via Across (~2 s) to Ethereum treasury. No maturity/lock; if using canonical withdrawal fallback instead, T+7 days challenge.
- **How to be first:** execute immediately; use direct sequencer/private submission; preflight aborts if another actor already drained.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old impl code/state changes, hidden guard, upgraded/destroyed | L | H | Preflight checks codehash `0x5356...480` and exact 0.01 ETH balance; fork test; abort on mismatch | Low; immutable deployed implementation has no owner pause |
| Smart contract: multicall/EIP7412 path reverts or forwards wrong amount | L | M | Fork test at pinned block proves exact 2x msg.value -> sink 0.02 ETH; fresh anvil tx executed successfully | Very low; atomic revert loses only gas |
| Market: ETH price falls reducing USD net | M | L | Live Chainlink ETH/USD $1,540.63; economics recomputed; at $1,000 gross still $10 > $5; preflight can re-price; no lock | Moderate USD volatility only |
| Market: gas/base fee spike or L1 gas spike | L | L | Gas at 6M wei ~$0.0025; even 100 gwei ~$0.03; L1 deposit gas modelled 200k; buffer | Low |
| Execution: wrong chain/RPC/nonce/key; delegated/smart-wallet recipient swallows ETH | M | M | Chain-id 8453 check; fresh EOA with no code/EIP-7702 delegation (EIP-7702 warning documented); preflight sender balance; `--slow`; simulation | Medium operational; mitigated by fresh key |
| MEV/front-running: copycat races to drain 0.01 ETH first | L | M | Base no public mempool; direct sequencer/private RPC; atomic revert of our tx; only gas/bridge loss | Low-medium; principal recoverable |
| Bridge: Across quote expiry/solver failure/delayed fill | L | L | Live quotes recorded; fallback canonical Base bridge (~minutes deposit, 7-day exit) or hold Base ETH/CEX; exposure ~$17 | Low |
| Regulatory/legal: characterization of permissionless drain, sanctions, tax | M | M | Permissionless on-chain action; permitted jurisdiction; no KYC/CEX needed; tax review; avoid sanctioned addresses | Medium; user responsibility |
| Counterparty/admin: Kwenta pDAO can upgrade current proxy (not old impl), but old impl has no admin | L | L | Old deprecated implementation immutable and unowned; current proxy not used | Very low |
| Token behavior: none used (native ETH) | L | L | Native ETH only; sink forwards ETH; no ERC20/approval risk | None |
| **Worst-case loss** | M | L | If copycat/failure: loss ≤ ~$0.06 gas+bridge with 0.01 ETH principal recoverable; no borrowed funds/lock | Capped small |

## 9. Execution package

- `broadcast/src/KwentaDrain.s.sol` — `KwentaDrainSink` + `KwentaDrainScript` (`forge script` entrypoint; reads `PRIVATE_KEY` from env; checks old-impl balance/codehash; `K` optional env default 2; calls `vm.startBroadcast` and executes deploy + multicall).
- `broadcast/test/KwentaDrainFork.t.sol` — fork tests K=2/11/51/101 draining to 0 and net +0.01 ETH.
- `broadcast/unsigned_tx.json` — unsigned deploy/exploit tx templates (example placeholders; script builds real ones).
- `broadcast/run.sh` — preflight (chain 8453, codehash, exact balance, sender balance) + dry-run simulation only.
- `broadcast/submit.sh` — requires `CONFIRM_BROADCAST=YES`, runs preflight + dry-run, then `forge script ... --broadcast` via `PRIVATE_RPC_URL`.
- `broadcast/README.md` — full commands/env/addresses/abort conditions/private-mempool/rollback.

**Env vars (names only):** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `K`, `PRIVATE_RPC_URL`, `FORK_BLOCK=77019396`.

**Exact commands:**
```bash
cd execution-campaign/reports/EX-262-kwenta-old-engine-msgvalue-sweep/broadcast
export RPC_URL="https://mainnet.base.org"
export PRIVATE_KEY="<fresh funded Base EOA key>"
export FORK_BLOCK=77019396
./run.sh --dry-run
CONFIRM_BROADCAST=YES ./submit.sh
```
Fork test: `forge test --fork-url "$RPC_URL" --fork-block-number 77019396 -vv`.

**Expected output:** deploy gas ~158k (anvil) / ~191k upper; exploit gas ~57k anvil / ~79k conservative; old impl 0.01 -> 0; attacker +0.01 ETH net before gas; net after all-in ~$15.35. Dry-run trace in `evidence/broadcast_dryrun.log` got `Script ran successfully` with deploy `KwentaDrainSink` and multicall `{value: 10000000000000000}`. Abort conditions as in README. **Private-mempool submission:** use Base sequencer direct or private MEV-protected Base RPC; never submit via txpool-exposing public provider. **Rollback/exit:** if exploit reverts, sink empty and only deploy gas lost; if lands, bridge 0.020993 ETH back via Across (reserve 0.000002 ETH Base gas); fallback canonical withdrawal/hold/CEX.

## 10. Verdict and reasoning

**GO / executable_within_budget / confidence HIGH.** Decisive numbers: live balance 0.01 ETH ($15.4063 gross at $1,540.63), fresh fork+anvil proven drain to 0, net now **$15.35** after ~$0.06 gas+bridge+fees, min capital **$0.52** (K=51/101) or $15.50 (K=2), all ≤$500, no lock/gate/victim/role. Why GO: live state and bytecode unchanged, path reachable and permissionless, real exit (native ETH) with liquid Across route on both sides, economics comfortably above $5 even after all-in costs. Residual caveats: Across quotes/fill latency and L1 gas are modelled from live quotes; use fresh non-delegated EOA; Base no public mempool so submit directly; old impl snxUSD 4.99 is not part of profit.

## 11. Evidence index

- `evidence/live_state_raw.json` — pinned reads: block header, old impl balance/codehash/size/nonce, historical impls, proxy impl slot and balances, token meta, gas price, chain id.
- `evidence/block_pin_77019396.json` — raw Base block header.
- `evidence/prices.json` — Chainlink ETH/USD round data + UniV3 WETH/USDC pool state.
- `evidence/lender_liquidity.json` — Morpho/Balancer/Aave/UniV3 live WETH liquidity and fee math.
- `evidence/bridge_quotes.json` — live Across quotes (1->8453 and 8453->1) plus minDeposit.
- `evidence/economics.json`, `evidence/gas_l1_table.json` — exact arithmetic and per-K gas/L1 fee table.
- `evidence/fork_poc_fresh.log` — fresh forge tests at block 77019396: 11 PASS (K drains, EOA negative control, proxy dust, Morpho zero-fee flashloan).
- `evidence/anvil_simulation.json` — fresh anvil fork tx receipts, gas, raw txs, L1 fees, EIP-7702 warning.
- `evidence/broadcast_dryrun.log` — guarded forge script dry-run output (no broadcast).
- `evidence/dossier_reconciliation.md`, `evidence/negative_controls.md`, `evidence/unverified.md` — reconcilation, controls, UNVERIFIED items.
- **UNVERIFIED blockers:** none decisive; see `evidence/unverified.md` (L1 deposit gas assumed 200k; Across fill latency not executed; private Base RPC alternatives not tested; old impl snxUSD path not re-fuzzed).
