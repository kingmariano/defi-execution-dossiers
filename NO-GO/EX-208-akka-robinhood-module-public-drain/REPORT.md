# EX-208 — AKKA `NonLinearSwapModule` — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:45:40Z / block 145909537
**Dossier:** `extractables/executable_now/EX-208-akka-robinhood-module-public-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and live: AKKA's `NonLinearSwapModule` at `0xAE3F...c6e` has a public
`executeNonLinearSwap` with no caller authentication and spends the module's own airdropped token
balance. At the fresh pin block **145909537** the module still holds `80,000,000,000e18` raw of
token `0xeC90...74a3e`; a fresh Foundry fork call drained it through the module's inline V4 pool
(fee 90%, tickSpacing 9000) and paid **33,150,325,995,800 wei = 0.0000331503259958 ETH**
(≈ **$0.0510** at ETH $1,538.30). After the ~$0.0040 exploit gas, on-chain net is **$0.0470**;
after the cheapest live bridge to Ethereum (Layerswap/LI.FI, ~$0.0055 source gas + ~$0.0100 fee)
the repatriated net with pre-funded gas is **$0.0314**. Starting from an empty Ethereum treasury
the fixed bridge-in/out costs exceed the output: all-in net ≈ **-$0.034**. The profit floor is
**< $5** and the all-in treasury economics are negative; the dossier's "strictly net-positive"
framing only holds before cross-chain costs. **NO-GO**, not a false positive.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** AKKA on Robinhood Chain (chain ID 4663). Router
  `0x0B00004Ccc39408Fa289e9F6853BFE4eac3E52c8`; `router.nonLinearSwapModule()` returns
  `0xAE3FBA9dbc5226A23e4E95EE2C729143d3dB5c6e` at pin; `router.owner()` =
  `0x1F39F9A60164D439Cf68a422265d575477337583`. Module code at pin: **21,619 bytes**, code hash
  `0xb4096ae9ed99af30d09c2baa14617bb7ada3631ddda7b8d75791cd73122fea95`, matching the wave-29
  lineage file (`addresses/akka.json`), so bytecode is unchanged.
- **Bug path in deployed code:** `executeNonLinearSwap(uint256,uint256,(uint256,uint256,uint256,
  uint256,(address,address,address,uint256,uint256,uint256,uint256,uint256,bytes)[]),address,uint256,address)`
  is external with no `msg.sender == router` check. A one-step route with `liquidityType=24`
  (`data=abi.encode(int24(9000), address(0), address(0), TOKEN)`, `srcToken=TOKEN`,
  `dstToken=0x0Bd7...AD73` WETH sentinel, `pairAddr=PoolManager 0x8366...e40951`, `fee=900000`)
  calls the inline V4 path and pays native ETH to the arbitrary `to`.
- **Live state read (raw in `evidence/raw_live_state.json`, block 145909537):**
  - block hash `0x0134dc1ca41bad23a3ea73f9c131104521422c3062a7680d9cf11604a6b19412`,
    timestamp 1798145140 (2026-12-24T20:45:40Z), `eth_gasPrice` = `0x1312d00` = 20,000,000 wei.
  - `0xeC90...balanceOf(module)` = `80000000000000000000000000000` raw.
  - module native balance = 0; PoolManager code present.
  - `eth_call` simulation of the exploit at pin and fresh fork test (`evidence/fork_test.log`)
    both yield `33,150,325,995,800` wei; module token balance becomes 0.
  - `eth_estimateGas` for the exact calldata from an unprivileged address = `0x1fb92`
    = 129,938 gas.
  - A negative control with `srcAmount=0` reverts.
- **Still vulnerable?** Yes. No pause, no proxy/upgrade on the module, owner cannot change the
  deployed module address retroactively; the missing caller check is still present and the module
  still holds the balance.

### Difference table (dossier vs live)

| Claim | Dossier | Live at block 145909537 | Reconciliation |
|---|---:|---:|---|
| Pinned block | 145424276 | 145909537 | ~485k blocks later; state advanced |
| Module code size | "43,241" | 21,619 bytes (43,240 hex chars) | Dossier quoted hex-string length as bytes; code hash matches lineage |
| Module token balance | 80e9 tokens (`8e28` raw) | `8e28` raw | unchanged |
| Output for one call | 34,711,027,855,276 wei | 33,150,325,995,800 wei | **-1,560,701,859,476 wei (-4.50%)** from V4 pool state/fee at later block |
| Gas | 138,769 (fork call) | 129,938 (`eth_estimateGas`); 129,761 call gas in fresh fork | 21k intrinsic/calldata differences; gas cost $0.0040 |
| Token holdings count | ~86 total / 74 non-dust | Blockscout returns **357** token entries; 58 with balance ≥1e-6 | More dust/airdrop entries; 175 priced tokens total only $0.000968; top 58 no-fee pool estimate ≤ $0.4877 |
| Net profit | ≈ $0.0489 | Gross $0.0510; on-chain net $0.0470; repatriated pre-funded $0.0314; all-in empty treasury **-$0.034** | Dossier omitted exit bridge/source gas and fixed roundtrip costs |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum-style bridge: call `depositEth(address)` selector
  `0x439370b1` on Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`
  (`0x1A07...7a2D`). No bridge fee; ~91k–93k L1 gas (~$0.02–$0.15 at low gas), ~10 min, minimum
  effectively L1 gas + any amount; L2 retryable can be redeemed within 7 days if undergassed.
  Live fast quote (LI.FI/Across, `evidence/lifi_quotes.json`): 0.001 ETH → 0.0009928526 ETH on
  Robinhood, ~2 s, $1.5393 in, $1.5280 out, fees ~$0.011, L1 gas ~$0.0526. Fallback: Relay via
  LI.FI, or CEX/Robinhood app bridge.
- **Robinhood Chain → Ethereum:** canonical withdrawal is three steps: initiate on L2, wait the
  ~7-day challenge period (45,818 L1 blocks / ~6.4 days), then claim on Ethereum Outbox
  `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` paying L1 gas. Live fast quote (LI.FI/Layerswap)
  for the exact exploit output 33,150,325,995,800 wei: **0.00002661 ETH** out, ~17 s,
  min 0.00002648 ETH, fees ~$0.0100 (LayerSwap $0.009918 + LI.FI $0.0001), source gas ~$0.0055.
  Fallback: Across/Relay, or wait 7 days for canonical Outbox (uneconomic).
- **Net repatriated value:** with pre-funded Robinhood gas, $0.0410 output − $0.0040 exploit gas
  − $0.0055 exit source gas = **$0.0314**. Starting from an empty Ethereum treasury, bridging
  0.001 ETH in (cost $1.5909 including L1 gas) and bridging the post-exploit ~0.00102 ETH back
  yields ~$1.5568, net **-$0.034**. The output is native ETH on Robinhood, not a token requiring
  acquisition, but fixed cross-chain costs dominate.

## 3. Private mempool / front-running

Robinhood Chain is an Arbitrum Orbit L2 with a single sequencer. No Flashbots Protect, MEV
Blocker, bloXroute, Merkle, Titan or documented private endpoint exists for chain 4663; normal
submission goes directly to the sequencer RPC (`RPC_URL`). The exploit is one atomic call spending
the module's full balance to a caller-chosen recipient. A copycat who sees the calldata before
inclusion can submit the same call with their own recipient; the first included transaction wins.
Mitigation: do not pre-announce, use a direct/fresh RPC connection, submit as a single atomic tx
with adequate fee, and preflight the module balance in the same block. Worst case if raced is
gas loss (~$0.004) and no state change for the sender. Because the finding is NO-GO, no broadcast
is recommended.

## 4. Flashloan feasibility

The call needs **zero principal**: it spends the module's own existing token balance and pays out
native ETH. Exact hypotheses:

1. **Atomic flashloan of required asset:** required amount = **0**. Even so, a verified live
   lender exists on Robinhood: Morpho Blue `0x9D53d5E3bd5E8d4Cbfa6DB1ca238AEA02E651010`
   (15,582 bytes code) holds **238.327 WETH** (`238327179338768723314` raw at pin) and 65 units
   of `0xeC90...` (`65000000000000000000` raw); Morpho flashLoan fee is 0 bps. Borrowing the
   asset is pointless: the exploit already has access to `8e28` raw in the module; Morpho holds
   only 65 tokens (shortfall `~7.9999999935e28` raw vs the module balance, and no need to borrow
   anyway). Borrowing 1 WETH for gas is also not needed and cannot pay transaction gas from a
   flashloan callback without repayment. Net effect of any nonzero flashloan fee is strictly
   negative.
2. **Acquisition-only flashloan:** not applicable; no token purchase/acquisition is required.
   If one wanted to acquire the output asset, native ETH is the chain gas token (no DEX purchase).
3. **LP/receipt/PT token flashloan:** not applicable; no LP, receipt, or PT position is involved.
4. **Flashloan + collateralized loop:** no loop; module balance is a finite one-shot `8e28` raw.
5. **Cross-chain / non-atomic variant:** unnecessary; the exploit is single-chain atomic and
   immediate. Cross-chain is only the funding/repatriation bridge described in §2.
6. **Final determination: unnecessary (capital is dust/zero principal).** Gas required is
   ~0.0000026 ETH ($0.0040); a flashloan of 1 WETH at even 0 bps would add contract complexity
   and repayment risk and cannot reduce that gas cost; at a 4 bps fee it would add cost. No
   flashloan improves the $0.031–$0.047 net.

## 5. Minimum capital and loopability

- **Minimum capital:** if the sender already has Robinhood ETH for gas, only **~$0.0040**
  (0.00000259876 ETH at 129,938 gas × 20,000,000 wei). From an empty Ethereum treasury the live
  all-in route needs **~$1.59** (0.001 ETH bridged in + ~$0.053 Ethereum L1 gas; bridge output
  $1.528, leftover returned). Either is far below the $500 budget.
- **Fits $500?** Yes, but the output/profit is only $0.031–$0.047 and the empty-treasury roundtrip
  is negative.
- **Loopability:** false. Module balance is zero after one call; there is no repeatable accrual or
  refresh. Other tokens in the module can be swept via the fake-V2-pair path or individual V4
  pools, but 175 priced tokens total $0.000968 and the top 58 no-fee constant-product upper bound
  is $0.4877 (actual fees and liquidity reduce this further); even optimistically the total module
  portfolio cannot reach $5. Binding constraint: token value/liquidity and fixed bridge costs.

## 6. Maximum profit and siblings

- **Maximum extractable at live state:** top token single call yields **$0.0510 gross**,
  **$0.0470 net of exploit gas on chain**, **$0.0314 net repatriated with pre-funded gas**.
  All 357 Blockscout token entries: 175 with exchange rates sum to **$0.000968**; 58 entries with
  balance ≥1e-6 have a no-fee constant-product estimate of **$0.4877** across all found pools
  (including the 90%-fee top pool, whose no-fee estimate $0.430 is only $0.051 actual). PONS
  3 wei swap at pool 0xdb1e... yields 0 output in fork test. Thus max verified net is ~$0.031
  (pre-funded gas) and even the loose multi-token ceiling is < $5.
- **Siblings (same AKKA module family):** live module code and native balances at current heads
  (`evidence/siblings_native_live.json`) are all 0 native; token holdings from wave-29 scan are
  dust except the Robinhood module's `8e28` token (primary above):

| Chain | Module address | Code bytes | Native at latest | Token status / extractable |
|---|---|---:|---:|---|
| Robinhood | `0xAE3FBA9dbc5226A23e4E95EE2C729143d3dB5c6e` | 21,619 | 0 | **8e28 raw `0xeC90...`; $0.051 gross / $0.031 net** |
| Ethereum | `0xFF74880F17d80b2C56b65C991cF2EC019E443a86` | 24,399 | 0 | wave-29 scan: dust only (563 tokens ≤1e9 wei) |
| Arbitrum | `0x3E52EB96ffA0482FbF09628977Cf17819d31Edbf` | 24,079 | 0 | wave-29 scan: dust only (168 tokens ≤4 wei) |
| BSC | `0x85A912AA3C175852dcEc22adEF8E5339CE665E96` | 24,062 | 0 | wave-29 scan: major tokens 0 |
| HyperEVM | `0x97689122f9cbBd0e540819B41179f81ac0EB1CAB` | 21,619 | 0 | wave-29 scan: major tokens 0 |
| XDC | `0x7C70fD4D5BED4759b24A6Afd7d0c20E43b110229` | 21,619 | 0 | wave-29 scan: major tokens 0 |
| Elysium | `0xb258058BbeAa5E3b647b5DB86436Db4D43Bc2BA2` | 22,169 | 0 | wave-29 scan: major tokens 0 |

- **Duplicate/overlap check:** `evidence/duplicate_overlap_check.txt`; no other EX dossier or
  prior execution report targets EX-208/AKKA or address `0xAE3F...c6e` or router
  `0x0B00004C...`; only `pocs/INDEX.csv` itself and our dossier/results reference it. No overlap
  with EX-209/ApStation.
- **What caps total:** token liquidity/residual value (top pool has quote reserve 0.001656 ETH,
  90% fee) and bridge fixed costs.

## 7. Timing, locks and maturity

No gate, oracle print, epoch, keeper, or lock: the call is permissionless and immediate at any
block. Best execution window is now while the module still holds `8e28` raw (unchanged through
block 145909537; earlier pin 145424276 also held it). Maturity days = 0. Execution calendar:
T0 preflight balance/chain → T0 single atomic tx → T0 native ETH received on Robinhood → optional
17 s Layerswap exit to Ethereum (or 7-day canonical withdrawal). No lock >24 h.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: route reverts/state changed | L | H | Preflight exact balance 8e28, chain id 4663, pool key fee=900000/tickSpacing=9000; script asserts output>0 and balance 0 | Some revert risk if pool paused/liquidity changed; gas loss only |
| Smart contract: module drained by another caller first | M | H | Submit atomically/direct RPC; check balance same block; no public mempool | Race loss = gas only (~$0.004) |
| Market: V4 pool 90% fee / price impact | H | H | Measured live fork output 33,150,325,995,800 wei; no size optimization possible (fixed 8e28 balance) | Output already reflects 90% fee; gross only $0.051 |
| Execution: gas/L1 data fee spike | M | M | Gas at pin 0.02 gwei, 129,938 gas ≈ $0.004; cap via gas limit; abort if fee > output | Could turn net negative if gas spikes |
| MEV/front-running/copycat | M | H | No private relay on Robinhood Chain; direct sequencer submission, atomic full-balance sweep | Can lose opportunity; gas-only loss |
| Bridge: Layerswap/Relay liquidity/counterparty | M | M | Use Layerswap/LI.FI quote with minOut 0.00002648 ETH; fallback canonical Delayed Inbox/Outbox | Bridge failure leaves ETH on Robinhood; 7-day canonical wait |
| Cross-chain funding: fixed L1 gas and bridge fees | H | M | For small amounts use fast quote; note fees exceed output from empty treasury | All-in from empty treasury negative (-$0.034) |
| Regulatory/legal/sanctions | L | L | No KYC in permissionless contract call; use compliant address; no securities | Minimal |
| Counterparty/admin: owner cannot upgrade module | L | L | Module code immutable, owner only sets module pointer; bytecode hash verified | Low |

**Worst-case loss:** with pre-funded Robinhood gas, ~$0.004 gas if the tx reverts/races, or up to
~$1.59 if the full treasury bridge-in is made and the exploit is raced (funds remain as ETH/HYPE
on Robinhood, recoverable via 7-day bridge or fast exit with ~$0.02 fees). No principal is locked
in a protocol contract.

## 9. Execution package

- `broadcast/DrainModule.s.sol`: Foundry script reading `PRIVATE_KEY`/`RPC_URL` from env only;
  `vm.startBroadcast(pk)` when key provided, `SIM_SENDER` in dry-run; checks chain 4663 and module
  balance == `80_000_000_000e18`, calls the route, verifies token/output/balance.
- `broadcast/unsigned_tx.json`: unsigned raw tx template (chainId 4663, to module, calldata,
  gas 129,938, gasPrice 20,000,000 wei, value 0; no signature).
- `broadcast/run.sh` and `broadcast/submit.sh`: dry-run default; broadcast requires both
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env; never prints key.
- Exact commands:
  ```bash
  cd broadcast
  RPC_URL="https://rpc.mainnet.chain.robinhood.com" ./run.sh --dry-run
  # guarded real broadcast only if deliberately overriding NO-GO:
  CONFIRM_BROADCAST=YES RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast
  ```
- Preflight: `cast call 0xeC90... "balanceOf(address)(uint256)" 0xAE3F...c6e --rpc-url $RPC_URL`
  must equal `80000000000000000000000000000`; `cast chain-id` = 4663.
- Expected output: module token balance 0; recipient native ETH +33,150,325,995,800 wei (may vary
  slightly with live pool state). Abort on any other balance, wrong chain, zero output, or changed
  pool key.
- Simulation evidence: `evidence/fork_test.log` (fresh pin, PASS), `evidence/broadcast_dryrun.log`
  (Foundry dry-run, SIMULATION COMPLETE, not broadcast).
- Private-mempool submission: none on Robinhood Chain; direct sequencer RPC only.
- Rollback/exit: single atomic tx; if it reverts no state change; if it lands you hold native ETH
  on Robinhood and exit via Layerswap/LI.FI (~17 s) or canonical bridge (~7 days).

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The vulnerability is live and fork-proven, but the
live extractable value is only **$0.0510 gross / $0.0470 after exploit gas / $0.0314 repatriated
with pre-funded gas**; from an empty Ethereum treasury all-in net is **-$0.034** because fixed
bridge and L1 gas costs exceed the output. The $5 profit floor is not met even across all 357
module token balances (priced sum $0.000968; no-fee top-58 ceiling $0.4877). Siblings on the
other six AKKA chains hold zero native and dust tokens. What would change the verdict: a material
increase in the module's token value/liquidity (or a much cheaper/zero-fee L1 bridge and a
pre-funded gas balance plus token value above ~$5 net), or a different module balance with a
liquid token worth >$5 after exit costs.

## 11. Evidence index

- `evidence/raw_live_state.json` — raw block header, code, code hashes, balance calls, gas price,
  estimateGas at pin block 145909537.
- `evidence/live_calldata_estimate.json` — exact calldata, estimateGas `0x1fb92` = 129,938,
  gas price `0x1312d00` = 20,000,000 wei.
- `evidence/fork_test.log` + `evidence/fork_test_source.sol` — fresh-pin Foundry fork test:
  main PASS out 33,150,325,995,800 wei, PONS out 0, zero-src negative control reverts.
- `evidence/broadcast_dryrun.log` — Foundry script dry-run (no broadcast).
- `evidence/calculations.json` — exact gross, gas, exit, entry, all-in arithmetic.
- `evidence/module_token_balances_raw.txt` — Blockscout token-balance JSON snapshot (357 entries).
- `evidence/dexscreener_57_liquid_candidates.json` — per-token DexScreener pairs for 58 tokens
  with balance ≥1e-6; `dexscreener_all_module_tokens.json`, `dexscreener_top_unvalued_raw.json`.
- `evidence/lifi_quotes.json` — live LI.FI quotes for entry and exit.
- `evidence/flashloan_lender_robinhood.json` — Morpho Blue address, code size, WETH and token
  balances at pin.
- `evidence/siblings_native_live.json` — current native/module code balances on six other chains.
- `evidence/duplicate_overlap_check.txt` — no overlap with other EX dossiers/prior reports.
- **UNVERIFIED:** token holdings on the six non-Robinhood sibling chains other than native balance
  are taken from wave-29 scan, not re-enumerated at current heads (native balances rechecked = 0);
  exact Blockscout snapshot timestamp for the 357-token list was not pinned to block 145909537.
  These do not affect the decisive Robinhood live balance/fork result.
