# EX-224 — Ooga Booga — Berachain

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:13:44Z / Berachain block 30789254 (Ethereum exit pin 26740056, 2026-12-30T02:11:47Z)
**Dossier:** `extractables/executable_now/EX-224-ooga-booga-obexecutor-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`OBExecutor.executePath(bytes)` (`0x3e9a2161`) is permissionless and accepts a 20-byte path
(`abi.encodePacked(token)`) as a complete zero-command route, so it calls `token.transfer(msg.sender, token.balanceOf(executor))`. At fresh Berachain block `30789254`, all 24 OBExecutors have the same runtime code hashes as the dossier pin, and five executors still hold the exact dossier balances: **0.025967953823087152 rswETH, 0.00052449 pumpBTC.bera, 2.893086551 MIM, 0.005955807 EUL, 0.00000056 LBTC**, plus newly found dust (PENDLE, AIBERA, gBERA and 106 one-wei rows).

The dossier's **$75.05 mark is not realizable on Berachain**: local rswETH/beraETH pool liquidity is only ~$0.97, pumpBTC.bera local exit is ~$0.52 (not $30.30 — the $57,771 mark belongs to a different canonical pumpBTC), and MIM/EUL/LBTC exits total ~$0.07. The rswETH holding is a LayerZero v2 OFT: peer `30101` is the Ethereum adapter `0x1486...5079` holding **61.634711 rswETH** inventory. Bridging 0.025967 rswETH (after shared-decimal 6 dust removal) and selling through Curve `0xeE04...3939` yields **0.028084434332492368 ETH** ($43.24). After the pinned LayerZero fee (39.854997 BERA = $2.63), 0.0018 ETH funding cost, gas and BERA return, **expected net now ≈ $40.51**; with all side tokens liquidated, **max ≈ $41.08**. **Minimum capital ≈ $2.82** (under the $500 budget). No lock, no loop: GO `executable_within_budget`.

## 1. Dossier re-derivation against live state

- **Deployment family (Berachain 80094, fresh pin 30789254, hash `0xb751f2be...66c7`, 2026-12-30T01:13:44Z):** 24 OBExecutors (`selector_executePath=true`, excluding OBRouter). All 24 fresh runtime code sizes/hashes match the dossier lineage entry-for-entry (`executor_codehash_comparison.json`); e.g. `0x062a2B0e...8245` 15,621 B hash `0x07f08b...d3e1`; current `0x27F66bA3...ccf7` 23,292 B hash `0x74bcf7...d7e1`. Router `0xFd88...3dE7` (6,385 B, hash `0x966a0f...ab4d`) and FeeVault `0x37b9...c642` (3,478 B, hash `0xc22ca8...2cbdf`) unchanged. No new B009 contract creations after dossier pin (`Etherscan V2 txlist` empty after block 30694844; deployer nonce 174).
- **Bug path (deployed bytecode, unverified source):** `executePath(bytes)` decodes a 20-byte path as output token with zero commands; final sweep reads `balanceOf(executor)` and calls `transfer(msg.sender, fullBalance)`, then calls the fee module `logFee(token,0,0,...)`. No caller auth, no minimum path length. Verified by fork tests against deployed bytecode (`fork_Ex224Fork.t.sol`): 8 sweeps PASS and negative-control zero-balance call succeeds without moving unrelated tokens.
- **Live balances at fresh pin (equal to dossier pin balances):**

| Executor | Token | Live balance raw | Dossier raw | Local exit (realizable) | Bridgeable value |
|---|---|---:|---:|---:|---:|
| `0x062a2B0e...8245` | rswETH `0x850C...A3b8` | `25967953823087152` | same | ~$0.97 via thin Kodiak pool | **$43.24 gross via OFT+Curve** |
| `0x12622Dae...861d` + `0x8430e357...48c7` | pumpBTC.bera `0x1fCc...4e1E` | `26245` + `26204` = `52449` | same | ~$0.48–0.52 | OFT fee $1.58 > $0.55 value → no |
| `0x27F66bA3...ccf7` | MIM `0x5B82...002a` | `2893086551059724048` | same | ~$0.0289 (limit order; AMM pool dead) | OFT fee $2.58 > value → no |
| `0x27F66bA3...ccf7` | EUL `0xEb9b...DAC6` | `5955807349986802` | same | ~$0.0177 (Kodiak V3) | not an OFT → no |
| `0x41574499...5c2c` | LBTC `0xecAc...1c1` | `56` | same | ~$0.0259 (LBTC/WBTC pool) | fee > value → no |
| `0x1262...861d` | PENDLE `0xFf9c...AeF6` | `364875276594563` | not listed | ~$0.00021 | no |
| `0x27F6...ccf7` | AIBERA `0xCc6A...E67F` | `19932521003103308257762` | not listed | $0.00049 | no |
| `0xa154...53ed` | gBERA `0x3b3d...68e2` + 106 one-wei dust rows | `2` / `1` | not listed | <$0.001 total | no |

- **Multicall sweep:** all 138 canonical Berachain metadata tokens + 10 dossier/extra tokens were checked for all 24 executors via `Multicall3.aggregate3` at block 30789254 (`token_scan_multicall.json`). No other material token exists.
- **Dossier vs live difference table:**

| Item | Dossier said | Live observation | Difference/reconciliation |
|---|---|---|---|
| rswETH value | $44.67 at $1,720.37 mark | Berachain pool max out 0.000593159 beraETH ≈ $0.97; LayerZero+Ethereum Curve gross $43.24 | Dossier used oracle mark, not local exit; centralized exchange price is only reachable via L2→L1 OFT bridge |
| pumpBTC.bera value | $30.30 at $57,771.00 | 0.00052449 exits for ~$0.48–0.52 (Berachain pool/limit); Ethereum OFT peer also only ~$0.55, fee $1.58 | Dossier mispriced a non-canonical/illiquid `pumpBTC.bera` using canonical pumpBTC mark |
| MIM/EUL/LBTC values | $0.046/$0.0042/$0.028 | $0.029/$0.018/$0.026 | Dossier used stale/USD marks; tiny absolute differences |
| Total | ~$75.05 "net positive" | **$40.51 net now** (rswETH), max $41.08 | Corrected all-in realizable after LZ fee, bridge/gas, Curve swap and BERA round-trip (dossier used stale mark-to-market, not exit liquidity) |
| Extra tokens | not listed | PENDLE/AIBERA/gBERA + one-wei dust | Added from exhaustive Multicall scan; total <$0.001 except counted side tokens |
| Pin | 30694844 | 30789254 (fresh); code hashes and main balances unchanged | No state drift in 94,410 blocks |

The path remains reachable (no pause, no owner gate, executor code unchanged, balances still present). `fork_Ex224Fork.t.sol` at pin 30789254 passes: `testDrainAllMainAndExtraTokens` (8 sweeps) and `testOftQuoteAndSendRswETH` (quotes 39.854997307021697913 BERA and sends successfully on fork).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Berachain (gas + LayerZero fee):** Live LiFi quote (2026-12-30, `bridge_quotes_lifi.json`): **0.0018 ETH → 41.432744783862980292 BERA** (min 41.225581059943665390) via LiFi Relay depository; fees: $0.0069 LiFi fixed + $0.0001 relayer gas + $0.0255 relayer service + $0.0117 source gas; destination gas is native BERA; execution time not returned by LiFi (`UNVERIFIED`, relay routes normally seconds–minutes). Fallback: LiFi GasZip **0.002 ETH → 46.307538934929160000 BERA** (min 46.076001240254514200, fees $0.0077 + gas $0.0110), or CEX. BERA obtained from the same bridge covers Berachain gas and the 39.855 BERA LayerZero fee.
- **Berachain → Ethereum (profit):** rswETH is a LayerZero v2 OFT (`oftVersion 0x02e49c2c,1`, endpoint `0x6F475642...DD5B`, sharedDecimals 6). Destination EID `30101` (Ethereum) peer is `0x1486D39646cdee84619bd05997319545A8575079`, an adapter whose `token()` is Ethereum rswETH `0xFAe103DC9cf190eD75350761e95403b7b8aFa6c0`; adapter balance at block 26740056 is **61.634711 rswETH**, ample for 0.025967. `quoteOFT` at pin: amountSentLD = amountReceivedLD = **25,967,000,000,000,000** (0.025967 rswETH; dust 953,823,087,152 wei remains). `quoteSend` (200k lzReceive options) at pin = **39,854,997,307,021,697,913 wei BERA = 39.854997 BERA** ($2.632 at BERA $0.06604). On Ethereum, Curve stable-ng pool `0xeE04382c4cA6c450213923fE0f0daB19b0ff3939` (`rswETH/ETH`, coins `[WETH, rswETH]`, fee 0.02%, balances 0.935735 WETH / 2.433815 rswETH) `get_dy(1→0, 25,967,000,000,000,000)` = **28,084,433,432,492,368 wei WETH = 0.028084434332492368 ETH** ($43.236). Fork test `testCurveExitRswETHToETH` at block 26740056 executes exchange + WETH unwrap and returns exactly `28084434332492368`.
- **Repatriation fallback / residual BERA:** local Berachain rswETH sale would recover only ~$0.97 (~97.7% loss); keep as last resort. Leftover BERA (after LZ fee/gas) can return via reverse GasZip/LiFi quote: 1 BERA → 0.000040935235479859 ETH (~4.6% all-in cost; larger-amount reverse quote was rate-limited and linearly scaled from the live 1-BERA quote). Profit itself arrives on Ethereum mainnet (treasury chain), then Curve WETH is unwrapped to native ETH. Net repatriated ETH = **0.026317199712860208 ETH = $40.51** (funding and exit gas included); with side tokens ≈ **$41.08**.
- **Fallbacks:** another LiFi route/GasZip; CEX transfer of BERA; for rswETH if LayerZero relayer is delayed, monitor source `guid`/packet and retry through LayerZero scan; if adapter changes peer, do not send. Worst-case bridge failure loses swept rswETH value (~$43.24) and fee ($2.63), not extra treasury principal beyond the $2.82 funding/gas.

## 3. Private mempool / front-running

- **Berachain:** no public Flashbots/MEV-Blocker/builder private relay is documented for Berachain mainnet; CometBFT mempool is `nop` and the geth execution mempool is public devp2p (HackMD MEV-on-Berachain notes; Berachain node architecture docs). Submit via your own full node or a trusted/private RPC over direct `eth_sendRawTransaction`; exactly: `RPC_URL=<trusted Berachain RPC> bash broadcast/submit.sh`. If only public RPC is available, the calldata reveals the target token and any searcher can copy the `executePath(abi.encodePacked(token))` call; mitigation is atomic/batched sweeps, competitive priority fee, preflight immediately before send, and abort if balances changed. No private bundle API is documented on Berachain.
- **Ethereum exit leg:** use Flashbots Protect RPC `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io`, bloXroute protected) with the `SwapRswEthCurve` script; the Curve exit is a normal swap with minOut 0.1% slippage guard.
- **Copycat analysis:** an observer sees token address + `0x3e9a2161` and can submit the same call to drain the same executor; because all sweeps are independent transactions, front-running one sweep only steals that token's residual, and if the rswETH sweep is copied first its ~$40 profit is lost. Worst-case loss from front-run is gas (~$0.00003 on BERA) and lost opportunity, not existing funds. There is no bundling/private relay available to make this trustless on Berachain; this is the main residual risk and reason confidence is MEDIUM.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required principal is not the tokens (swept via `msg.sender`), but the **LayerZero native fee 39.854997 BERA + gas** (~$2.82 total including funding). No atomic lender can be repaid from the same transaction because `send` burns rswETH on Berachain and the rswETH/ETH proceeds only arrive on Ethereum asynchronously after the LayerZero relayer delivers the packet. Flashloan of BERA would have to be repaid in BERA in the same tx with no same-tx BERA revenue (only rswETH/value leaves the chain); thus atomic flashloan of the fee is **not feasible/not useful**. It is also unnecessary: $2.82 is 0.56% of the $500 budget.
2. **Acquisition-only flashloan:** none — no target token is bought; `executePath` needs only gas and the swept tokens are free. Capital is dust $2.82, no acquisition loan.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT position is acquired or redeemed; executors hold plain ERC-20 residuals.
4. **Flashloan + collateralized loop:** not applicable — no collateral/leverage and no loop; profit is one-shot residual sweep.
5. **Cross-chain / non-atomic variant:** the only non-atomic leg is LayerZero OFT delivery to Ethereum; funded with 0.0018 ETH via LiFi (not a loan), verified `quoteSend` and fork `send` succeed. Final determination: **unnecessary** (capital dust $2.82 << $500); `flashloan_feasible=false`, provider none, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum:** 0.0018 ETH funding ($2.771) + 0.000007615 ETH funding source gas ($0.0117) + Ethereum exit gas 0.000024 ETH ($0.0369) + Berachain gas 0.005 BERA ($0.0003) = **0.0018316 ETH = $2.82** (simple rswETH-only path). If side tokens are sold first (~$0.56 BERA, reducing the USD needed for the 39.855 BERA fee), the LiFi 0.0015 ETH quote ($2.357 total) is sufficient; headline min uses the simpler 0.0018 ETH path. **Fits $500 budget with 99.4% headroom.**
- **Loopability:** not loopable; `loopable=false`, `loops=0`. Each `executePath` sets the executor's token balance to zero; the mechanism is a one-time sweep of residual balances (no staking/emission/epoch stream). Future residuals could reappear only if the protocol routes new swaps through legacy executors, which is not guaranteed or permissionless to manufacture; monitor and resweep manually if they do.
- Binding constraint: residual balances (currently capped by rswETH executor balance 0.0259679538; max value ~$41.08) and exit liquidity (Curve pool depth $5.5k, negligible impact for $43).

## 6. Maximum profit and siblings

- **Optimized extraction at live state:** rswETH gross $43.236 minus LZ fee $2.632 minus funding/gas $0.049 minus exit gas $0.037 plus leftover BERA $0.099 = **$40.515 net**; side tokens best exits (pumpBTC 7.919 BERA, MIM 0.437, EUL 0.268, LBTC 0.392, PENDLE 0.003, AIBERA 0.008 = 9.027 BERA, $0.569 net after BERA round-trip) raise max to **$41.084** (conservative AMM pumpBTC pool path gives $41.045). Max is liquidity-capped by the fixed balances; future residuals not counted.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Ooga OBExecutor family (24) | Berachain 80094 | 24 executors; main 5 as §1 | balances above; local pools thin | **$41.08 current max** through L2→L1 rswETH bridge | live, same bug | raw_rpc_berachain_fresh.json, token_scan_multicall.json |
| Ooga executor `0x474bbbe5...6456` | HyperEVM 999 | `0x474BbbE5108930472e7D4b9F6A2ce5f81FeF6456` | native 0; top-19 HyperEVM tokens all 0 at block 55245411 | $0 observed | sibling code 23,292 B with selector; no balances | siblings.json |
| Ooga router/fee module | Monad 143 | router `0x5fbd...f411` 7,248 B; no executor found | router native 3.529979 MON | $0 (no OBExecutor deployment identified) | router only | siblings.json |
| Ooga documented deployments | Botanix 3637 | documented addresses | $0 | $0 | dead chain/not re-tested (UNVERIFIED) | dossier chain exclusion |
| Key-heavy/duplicate checks | all | — | — | — | EX-01..EX-223 reports and 416 pocs/INDEX have no other Ooga/OBExecutor target; no duplicate GO | siblings.json |

- **What caps total:** rswETH executor balance 0.0259679538 + OFT/Curve liquidity ($5.5k pool) + LZ adapter inventory (61.63 rswETH); side token liquidity is dust. No other sibling chain has material residual balances.

## 7. Timing, locks and maturity

- **Best execution window:** now; no epoch/oracle/victim gate. Requires only a live block and successful LayerZero delivery to Ethereum. `maturity_days=0`, `maturity_date=""`; no >24 h lock.
- **Dated calendar:** T0 today (2026-12-30): fund 0.0018 ETH→BERA via LiFi (`~1–5 min`, verifies BERA balance ≥ 40 BERA); T0+minutes: run broadcast script sweeps all 8 positions + sends OFT packet (one Berachain block ~2 s per tx); wait LayerZero delivery (~2–15 min; `UNVERIFIED` exact relayer time, monitor LayerZero scan); T0+~30 min: Ethereum Curve swap rswETH→WETH + unwrap ETH; T0+~1 h: optional side-token swaps/BERA return. Full loop < 1 day; no maturity gate.
- **Shorten/bypass:** none needed; canonical bridge is already direct L2→L1.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: OBExecutor bytecode reverts/upgraded/fixed | L | M | Code size/hash + selector checked at pin; fork tests pass; preflight reverts if changed | L |
| Smart contract: rswETH OFT unverified source / pause / peer mismatch | L | H | Peer 30101 matches adapter; quoteOFT/quoteSend live; fork send passes; adapter holds 61.63 rswETH; preflight checks code+peer | M |
| Market: Ethereum Curve slippage/price move on rswETH exit | L | M | Pool $5.5k vs $43 trade; get_dy + 0.1% minOut; fork verified 0.028084 WETH | L |
| Market: BERA/LZ fee volatility | M | M | Fresh quoteSend in script; buffer; fee only $2.63 vs $43 gross; 0.0018 ETH funding | L |
| Execution: gas/RPC/revert/nonce/key handling | M | L | Dry-run default, env-only key, preflight, abort on size/peer/balance mismatch | L |
| Execution/bridge: source burn succeeds, LayerZero destination delivery delayed/fails | L | H | Monitor GUID; LayerZero v2 standard OFT + adapter inventory; fallback retry; worst-case loss ~$43.24 swept value + $2.63 fee | M |
| MEV/front-running: public mempool copycat sweeps executor first | H | M | No documented Berachain private relay; use trusted/private RPC or own node, priority fee, immediate execution, abort if balances moved | H |
| Bridge: LiFi Relay depository failure/delay | L | L | Fallback GasZip 0.002 ETH quote and CEX; BERA needed only ~40 | L |
| Regulatory/legal: token swap/KYT | L | L | Ordinary DEX swaps of non-sanctioned tokens; no mixer/allowlist | L |
| Counterparty/admin: Ooga deployer sweeps or rswETH owner pauses/upgrades | M | H | Execute promptly; preflight checks; no admin action needed by attacker; acceptance of owner trust | M |
| Token behavior: OFT dust removal/transfer restrictions | L | L | quoteOFT returns 25,967,000,000,000,000; dust $0.0016 retained; standard ERC20 sends verified | L |

- **Worst-case loss:** out-of-pocket capital at risk is at most the $2.82 funding + gas; if the sweep is front-run after funding, loss ≈ $0.012 (funding tx/source gas) plus any unused BERA (still yours). If the sweep succeeds, then LayerZero burns rswETH but destination delivery fails, economic loss is the swept rswETH (~$43.24 gross) plus $2.63 fee (~$45.87 value including expected profit); no treasury funds beyond $2.82 are at risk. Attempting a public-mempool transaction can lose the opportunity (~$40.5 expected profit) to a copycat.

## 9. Execution package

- `broadcast/README.md` — commands, addresses, env vars, expected output, abort conditions, explorer links, private-mempool note and rollback/exit plan.
- `broadcast/foundry.toml` — solc 0.8.27, no dependencies.
- `broadcast/script/OogaSweepBridge.s.sol` — Berachain preflight + guarded `vm.startBroadcast` sweeps of 8 positions (`executePath`) and rswETH OFT `send`.
- `broadcast/script/SwapRswEthCurve.s.sol` — Ethereum preflight + guarded Curve `exchange(1,0,bal,minOut,user)` and WETH unwrap.
- `broadcast/run.sh` / `broadcast/submit.sh` — default dry-run; broadcast requires **both** `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST` and `PRIVATE_KEY` (+ trusted `RPC_URL`).
- `broadcast/tx_unsigned.json` — unsigned template for the first sweep.
- **Exact commands (env names only):**
  ```bash
  cd execution-campaign/reports/EX-224-ooga-booga-obexecutor-sweep/broadcast
  export RPC_URL="https://rpc.berachain.com"          # or trusted/private Berachain RPC
  bash run.sh                                          # DRY-RUN preflight, sends nothing
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST PRIVATE_KEY=<env> bash submit.sh
  # After LayerZero delivery on Ethereum:
  cd execution-campaign/reports/EX-224-ooga-booga-obexecutor-sweep/broadcast
  export RPC_URL="https://ethereum.publicnode.com"     # or Flashbots Protect URL for broadcast
  forge script script/SwapRswEthCurve.s.sol:SwapRswEthCurve --rpc-url "$RPC_URL" -vv   # dry-run
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST PRIVATE_KEY=<env> forge script script/SwapRswEthCurve.s.sol:SwapRswEthCurve --rpc-url "$RPC_URL" --broadcast -vvvv
  ```
- **Expected output (dry-run):** preflight logs chain=80094, code sizes unchanged, OFT peer verified, balances, live quoteSend fee (~40 BERA at current head; pinned 39.855) and `DRY_RUN: no transaction sent`. Ethereum exit dry-run logs user rswETH balance and quoted WETH. Abort if chain id wrong, code size/hash change, peer changed, rswETH balance swept, one of main balances zero, fee quote zero, no rswETH at sender on Ethereum, or quote zero.
- **Simulation evidence:** `evidence/fork_bera.log` (PASS 2 tests at 30789254) and `evidence/fork_eth.log` (PASS exit test at 26740056); `evidence/broadcast_dryrun.log`.
- **Private mempool:** no Berachain private relay documented; use trusted/private RPC or own node; Ethereum exit via Flashbots Protect `/ MEV Blocker`.
- **Rollback/exit plan:** if a sweep reverts, only that call reverts (gas spent) and executor balances remain; if OFT send reverts, rswETH stays at the recipient EOA (sell on Berachain only as ~$1 fallback, or retry send); if destination delivery is delayed, track GUID on LayerZero scan; if Curve swap reverts due minOut, rswETH remains in wallet and can be re-quoted/retried; unsold side tokens stay in recipient wallet.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Live state and deployed bytecode reproduce the unauthenticated full-balance sweep at fresh block 30789254 (all 24 executor code hashes unchanged; fork PASS on sweep + LayerZero OFT send). All-in expected net now **$40.51** after pinned LayerZero fee, 0.0018 ETH funding, Ethereum/Berachain gas and BERA round-trip; **max $41.08** including side tokens. **Minimum capital $2.82** (≤$500); no lock, no gate, no flashloan needed. Confidence **MEDIUM** (not HIGH): no Berachain private mempool documented (copycat risk is the dominant residual), the rswETH OFT source is not verified on Etherscan though behavior is proven by quoteOFT/quoteSend and fork send, LayerZero relayer delay is external, and the reverse BERA quote above 1 BERA is linearly scaled. Parent caveats: execute promptly while balances remain; do not attempt public-mempool broadcast; side tokens are tiny and optional.

## 11. Evidence index

- `evidence/raw_rpc_berachain_fresh.json` — raw Berachain reads at pin 30789254: block header/hash/timestamp, all 24 executor bytecodes, native balances, 6 token balances, gas price (999 KB).
- `evidence/executor_codehash_comparison.json` — 24/24 runtime code hashes match dossier lineage; selector present; router/vault hashes.
- `evidence/token_scan_multicall.json` — Multicall3 scan of 138 canonical tokens across 24 executors + dust extras and values.
- `evidence/pinned_exit_and_bridge_reads.json` — exchange rates, quoteOFT/quoteSend at pin, OFT peers/adapter inventory, Curve balances/get_dy, gas/prices.
- `evidence/exit_liquidity_berachain_kyber.json` / `exit_liquidity_ethereum_kyber.json` — live Kyber routes/quotes for every token and rswETH Ethereum exit.
- `evidence/bridge_quotes_lifi.json` — live LiFi ETH↔BERA quotes (0.0015/0.0018/0.002 ETH and reverse 1 BERA).
- `evidence/calculations.json` / `calculations.md` — complete arithmetic and reconciliation.
- `evidence/fork_Ex224Fork.t.sol`, `fork_bera.log`, `fork_eth.log` — fork tests and outputs.
- `evidence/broadcast_dryrun.log`, `eth_exit_dryrun.log` — guarded dry-run logs.
- `evidence/siblings.json` — HyperEVM/Monad/Botanix and duplicate/overlap checks.
- **UNVERIFIED items:** exact LayerZero relayer delivery time; rswETH Berachain source verification (Etherscan source empty; bytecode/behavior verified on fork); exact reverse LiFi quote for >1 BERA (429; scaled from live 1-BERA quote); full obscure-token enumeration on HyperEVM sibling (top 19 tokens checked, all zero; no free HyperEVM token-index API); Botanix dead-chain status not re-tested.
