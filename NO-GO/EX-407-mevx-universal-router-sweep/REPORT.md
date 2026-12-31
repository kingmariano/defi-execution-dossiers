# EX-407 — MEVX — Base
**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T06:27:24Z (Base block 77108343, hash `0x525c21d490fb01b7204f017cb5dde1462dd3d24a848ecea2fdd480f44d3a1ef5`)
**Dossier:** `extractables/executable_now/EX-407-mevx-universal-router-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The dossier's Base MEVX/UniversalRouter fork sweep is **live and fork-proven** at fresh Base pin **77108343** (4,848 blocks after dossier pin 76,861,495). Four contracts are drainable: two `execute(bytes,bytes[],uint128,address)` selector `0xe57eb2b7` `SWEEP` paths (`0x0A0E...` 1,166,900,000,000,000 wei and `0x005E...` 99,100,000,000,000 wei) and two public `refundETH()` paths (`0x867d...` 837,709,898,065 wei and proxy `0xc4ef...` 300,000,000,000 wei). Total = **1,267,137,709,898,065 wei = 0.001267137709898065 ETH = $2.000 gross** at Base Chainlink ETH/USD $1578.26896262 (pinned). But **NO-GO**: after live Base gas ($0.0025), L1 data fee (~$0.0002), Relay ETH->Base funding L1 gas + fee (~$0.056), and Relay Base->ETH repatriation fee (~$0.0487), all-in net is only **$1.8864**, far below the **$5 GO floor**. An exhaustive scan of 860 MEVX deployer contracts across Ethereum, Base, BSC, Avalanche, HyperEVM and Monad found no additional permissionlessly sweepable balance: larger sibling balances are locked behind owner-only `payout()`/`withdrawTokens()` or no-op stubs (`0x9784...` holds 0.002504 ETH but `refundETH()` is a no-op; Ethereum `0x50a9...` holds 0.01025 ETH but is an owner-only fee router). No loop/stream exists; balances are static residual ETH.

## 1. Dossier re-derivation against live state

- Dossier pin Base **76,861,495**; fresh pin **77,108,343**, hash `0x525c21d490fb01b7204f017cb5dde1462dd3d24a848ecea2fdd480f44d3a1ef5`, timestamp 2026-12-30T06:27:24Z, baseFee 5,000,000 wei, eth_gasPrice 6,000,000 wei (1,000,000 priority), L1 base fee 1,649,233,410 wei. Raw calls/code hashes/balances in `evidence/raw_live_state_base.json`.
- Live target code/balances at pin match dossier exactly:
  - `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4`: code size 24,386 B, keccak `0x3385bd3c4c58b35a115afe05c046f4397735246e23375a457861d0608707d8ba` (matches dossier), balance **1,166,900,000,000,000** wei; `owner()` = `0x2803e636498568182594f2909c8d6cce8820be15`.
  - `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf`: code size 23,633 B, keccak `0x9df61749e8a28b61b3f595c087b077db45aca076c8fc9b0e555883ca929d9295`, balance **99,100,000,000,000** wei.
  - `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC`: code size 23,238 B, balance **837,709,898,065** wei; public `refundETH()` (selector `0x12210e8a`) sends full ETH balance to `msg.sender` (fork trace).
  - `0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740`: ERC-1967 proxy code size 1,159 B, balance **300,000,000,000** wei; impl `0x6618c4a186a214c7aaf3d2627cfca305a09e86d0`; public `refundETH()` delegates and sweeps.
  - Control `0x9784D79023A1C66f6959d1d147BfDA234577BFA1`: balance 2,504,085,300,902,155 wei; `refundETH()` returns success but is a no-op (0 gain, balance unchanged); `e57eb2b7` reverts.
- Vulnerability path in live bytecode/behaviour: `execute(bytes,bytes[],uint128,address)` selector `0xe57eb2b7` (fee/recipient overload) on `0x0A0E...`/`0x005E...` reaches the Universal Router command dispatcher without owner/payer restriction; command `0x04` SWEEP with token=0, recipient=attacker, amountMin=0 sends `address(this).balance`. The standard `execute(bytes,bytes[])` path is locked (`ContractLocked()` negative control on fork), and newer MEVX SwapRouter-style siblings stub `refundETH()` to a no-op. `0x867d` and proxy `0xc4ef` are SwapRouter02-style routers whose public `refundETH()` sends the full native balance to `msg.sender`.
- Fresh fork tests at pin 77108343 (`evidence/fork_test_base.log`, source `broadcast/test/Ex407Fork.t.sol`): `test_bundle_drains_all_four` PASS (atomic `SweepBundle` gains exactly 1,267,137,709,898,065 wei; all four balances 0); `test_stub_control_no_gain` PASS; `test_direct_execute_negative_control_reverts` PASS. Fresh per-contract scan of all 27 Base nonzero MEVX contracts (`evidence/negative_controls_base.txt`) confirms only those four yield positive gain; every other `refundETH`/e57 call gains 0.
- Difference table:

| Dossier claim | Fresh live observation (pin 77108343) | Difference / reconciliation |
|---|---|---|
| Pin 76,861,495 | Pin 77,108,343, hash `0x525c21…` | +246,848 blocks; balances unchanged to the wei |
| Four sweepable balances total 1,267,137,709,898,065 wei | Same exact total; all four fork-drained | Confirmed |
| ETH price $1,543.385; gross $1.95568 | Chainlink ETH/USD at pin $1,578.26896262; gross **$1.99988** | Price +$34.88; gross +$0.0442; still <$5 |
| L2 gas 164,165 gas × 6,000,000 wei = $0.00152 | Direct-call traces 164,165 execution gas; atomic `SweepBundle` estimated tx gas 239,574 (foundry measured 211,626 execution + intrinsic/deploy) × 6,000,000 = 0.000001437 ETH = $0.00227; L1 fee ~$0.0002 | Dossier omitted EOA intrinsic bases/deployment; corrected gas still ~$0.0025 |
| "Base L1 data fee sub-cent; reserve $0.05" | Actual similar 291,890-gas Base tx receipt L1 fee `0x1cc6f545ab` = 123,597,047,211 wei = $0.000195; conservative use 123.6e9 wei | Dossier reservation conservative; actual lower |
| Net ≈ $1.9542 "no bridging" | All-in net from ETH treasury = **$1.8864** after Base gas + L1 fee + Relay ETH->Base funding L1 gas/fee + Relay Base->ETH repatriation fee | Dossier ignored funding/repatriation costs (~$0.113 total); corrected net lower, verdict unchanged |
| Total extractable ~$1.95 gross; 4 contracts | Same four only; 23 other Base contracts no gain; all sibling chains locked/dust | Dossier did not scan siblings; our scan confirms no additional permissionless value |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Base (funding + gas token)**: **Relay** live quote at `api.relay.link` (originChainId 1 -> 8453, native ETH): input **0.00002 ETH** -> output **0.000007095194881961 ETH** on Base; relayer fee **0.0000129048 ETH ≈ $0.0204**; L1 source tx gas `32,433 × maxFee 707,393,272 wei = 0.0000229429 ETH ≈ $0.0362`; total upfront L1 spend **0.0000429429 ETH = $0.0678** (fits $500 easily); fill seconds. Fallback: official Base OptimismPortal/L1StandardBridge `depositTransaction`/`depositETH` (no protocol bridge fee, pays L1 gas only; similar/higher L1 gas depending base fee; official L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`, Base portal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`).
- **Base -> Ethereum (profit repatriation)**: **Relay** live quote for post-gas `0.001272449056108609 ETH` input -> **0.001238199131928024 ETH** L1 output; relayer fee **0.0000342499 ETH ≈ $0.0541**; Base source tx gas `32,433 × maxFee 6,500,065 wei = 0.0000002138 ETH`; seconds. Alternative **Across** quote for gross `0.001267137709898065 ETH`: output **0.001220350706339147 ETH**, total fee **0.0000467870 ETH ≈ $0.0733** (3.69%, fill ~6s, min deposit 0.0003178 ETH, quote block 26741700). Fallback: official Base L2StandardBridge `0x4200000000000000000000000000000000000010` withdrawal to L1 (7-day challenge period, no protocol fee except L1/L2 gas); not instant.
- **Gas-token acquisition**: included in the same Relay ETH->Base quote; 0.00002 ETH input yields 0.000007095 ETH on Base, enough for the 0.000001437 ETH L2 gas + 0.000000124 ETH L1 data + 0.000000214 ETH repatriation source gas with ~2.5× margin. If user already holds Base ETH, funding step and its ~$0.056 cost can be skipped (net then ~$1.943 before bridge, still <$5).
- **Net repatriated value**: gross 0.001267137709898065 ETH ($1.99988) minus Base gas/L1 ($0.00246) minus funding L1 gas + Relay fee ($0.0566) minus repatriation Relay fee ($0.0541) = **0.001195256245937248 ETH = $1.8864** at pinned Base Chainlink ETH/USD $1578.26896262 (all-in costs $0.1134). Across fallback would be lower (~$1.84).

## 3. Private mempool / ordering / copying

- Base is an OP Stack L2 with a centralized Coinbase sequencer. There is **no public gossip mempool** and **no canonical Flashbots Protect / MEV Blocker private relay for Base**. Use the direct Base sequencer RPC `https://mainnet.base.org` (or your own/private RPC endpoint) and submit with `forge script ... --broadcast --rpc-url "$RPC_URL"`; `cast send --rpc-url https://mainnet.base.org ...` is equivalent after local signing.
- Mitigation: `SweepBundle` deploys a constructor that calls all four paths atomically in one transaction and forwards ETH to the recipient; no multi-step mempool window exists between sweeps. Copycat analysis: a searcher who sees the pending transaction initcode could copy it with their own recipient; on Base the sequencer ordering is centralized and there is no public mempool, so visibility is limited to the RPC/sequencer; use a low-latency private provider and submit directly. Because expected profit is <$5, this is not worth an MEV auction; atomic single-tx minimizes risk. Worst-case copycat loss = gas/funding (~$0.068) if front-run; no principal at risk.
- Non-EVM: not applicable (Base is EVM).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (native ETH)**: **unnecessary**. Required trading principal is **0 wei**; the exploit calls existing contracts and receives native ETH directly. Exact base-chain gas needed is only `239,574 × 6,000,000 = 1,437,444,000,000 wei = 0.000001437444 ETH` (plus ~0.000000124 ETH L1 data fee and ~$0.02–0.06 funding). A flashloan cannot pay transaction gas from borrowed funds (gas must be prepaid by the EOA), and any flashloan fee (e.g., 0.05% on any borrowed amount) would be pure negative P&L. Exact flashloan fee on 0 principal = $0; on any positive amount >0 net < $1.8864. No Aave/Balancer/Morpho/Uni liquidity read is required for a zero-principal call; we did not borrow.
2. **Acquisition-only flashloan**: N/A — no token/position is acquired. The call sweeps existing native balances; `token=address(0)` SWEEP sends ETH to arbitrary recipient; `refundETH` sends native ETH to `msg.sender`.
3. **LP/receipt/PT token flashloan**: not applicable — there is no LP, receipt, or PT token in the path; the four targets hold native ETH only (major ERC-20 balance scan across all MEVX deployments found only dust: Base 0xb9bd USDC 100000 units = $0.10, BSC USDT/WBNB dust, Avalanche WAVAX dust; see `evidence/live_sibling_scan.json`).
4. **Flashloan + collateralized loop**: not applicable — no collateral, no leverage, no loop; one-shot sweep and positions are native ETH balances.
5. **Cross-chain / non-atomic substitute**: not needed for the sweep itself (single Base transaction atomic); the only cross-chain step is treasury funding/repatriation via Relay (quotes above), not a flashloan. No multi-block/epoch lock.
- **Final determination: unnecessary (capital is dust/small) — 0 principal, ~0.00000166 ETH Base gas ($0.0027) + $0.0566 funding + $0.0541 repatriation; flashloan fee $0; `flashloan_feasible=false`.**

## 5. Minimum capital and loopability

- All-in minimum capital from ETH treasury: **0.0000429429 ETH = $0.0678** (funding input 0.00002 ETH + L1 funding tx gas 0.0000229429 ETH at Relay quote maxFee; Base gas is paid out of the 0.000007095 ETH received). Fits the $500 budget with >7,000× headroom; `min_capital_usd = 0.0678`. If user already has Base ETH, min capital = Base gas + L1 data ~ $0.0025.
- Capital is not locked; execution is atomic in one Base tx and repatriation fills in seconds via Relay/Across; no >24h lock and no maturity gate.
- Loopability: **false / 0 loops**. The four target balances are static residual refunds; the sweep zeros them. There is no staking/miner/farm/epoch/referral/compound/reinvest/vesting stream and no permissionless function that creates new ETH for the attacker. Balances can grow passively only when third-party MEVX users leave refunds, which is not triggerable, predictable, or a stream the attacker controls. Cumulative profit over time is non-deterministic/external; at current state, max one-shot net = **$1.8864**.

## 6. Maximum profit and siblings

- Optimized size: all four balances cannot be partially optimized — each sweep sends the entire balance; attacker simply calls all four. Gross **1,267,137,709,898,065 wei = $1.999884** at pinned Chainlink ETH/USD $1578.26896262; net after all costs **$1.886436** (`evidence/calculations.json`). No size optimization can increase it because pool/bid liquidity is not involved and balances are fixed.
- Sibling table (fresh scan of 860 MEVX deployer creations + token balances; full details `evidence/live_sibling_scan.json`):

| Target | Chain | Address | TVL / balance | Estimated extractable (net) | Status / evidence |
|---|---|---|---:|---:|---|
| R1 UniversalRouter fork | Base | `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4` | 0.0011669 ETH | $1.84 contribution / total $1.886 | live; fork-drained; primary target |
| R2 UniversalRouter fork | Base | `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf` | 0.0000991 ETH | included above | live; fork-drained |
| R3 legacy refundETH | Base | `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC` | 837,709,898,065 wei | included above | live; fork-drained |
| R4 proxy refundETH | Base | `0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740` | 300,000,000,000 wei | included above | live; fork-drained |
| Stub control (holds 0.002504 ETH) | Base | `0x9784D79023A1C66f6959d1d147BfDA234577BFA1` | 0.002504 ETH | $0 | refundETH no-op; e57 reverts; fork no gain |
| Other 23 Base MEVX nonzero contracts | Base | e.g. `0x6bc8...`, `0x764b...`, `0x80b0...`, etc. | total ~0.0024 ETH | $0 | refundETH no-op / e57 revert / dust; `negative_controls_base.txt` |
| MEVX fee router proxy (owner-only) | Ethereum | `0x50a9e586bb3d829220bf54eb3231736abff94f6b` | 0.0102486 ETH | $0 | `payout()/withdrawTokens()` revert `OwnableUnauthorizedAccount` for attacker; 0x7a2c impl admin owner-only |
| MEVX SwapRouter02 stub | Ethereum | `0x087297b9987f16ee251137b59d001acf2457579e` | 0.0002688 ETH | $0 | EIP-1967/implementation `refundETH` no-op; e57 reverts |
| MEVX fee router proxy (owner-only) | BSC | `0x50a9e586bb3d829220bf54eb3231736abff94f6b` | 0.020318 BNB | $0 | owner-only payout; no public sweep |
| MEVX proxy router owner-only | BSC | `0x7a21ccce725e11c155b9d92a5069c6cb403ad0e3` | 0.004701 BNB | $0 | impl `0xb68c...` payout owner-only; refund/e57 no gain |
| BSC other nonzero contracts (11) | BSC | `0x922f...`, `0xfa90...`, etc. | total ~0.0063 BNB | $0 | owner-only payout / no-op refundETH / dust; `negative_controls_bsc.txt` |
| Avalanche contract | Avalanche | `0x0b167e4e6fd71f373deb34d1018a8dd335a52531` | 800,000,000,094 wei (~$0.0000045) | $0 | dust below gas/bridge; not material |
| HyperEVM proxy | HyperEVM | `0xb471bec8cf0d70f5eb5a892c7bba04ca80e6c291` | 350,627,561,775,460 wei (~$0.0227) | $0 (not worth bridging; dust) | proxy 1,159 B; value < bridge/gas; not material |
| Monad deployments | Monad | 90 deployments | 0 native | $0 | fresh scan all zero |
| Base USDC dust | Base | `0xb9bd29338ca3ab1332413d8d956dca64d91a549e` | 100,000 USDC units ($0.10) | $0 proven | contract selectors no public refundETH/sweepToken; no e57; dust, even if sweepable total <$5 |

- Cap: fixed target balances (no liquidity/exit depth issue because asset is native ETH) and the $5 threshold. Scan totals: Base sweepable 0.0012671 ETH ($2.000); all other chains sweepable **$0**; total gross **$2.000**, net **$1.886**. Overlaps: `pocs/INDEX.csv` has only EX-407 for MEVX; prior EX-01..EX-223 reports contain no MEVX matches; no duplicate GO; known shared-family notes (EX-400/401/EX-51 Keys, EX-371/EX-150) unrelated. Evidence `evidence/overlap_checks.json`.

## 7. Timing, locks and maturity

- No gate/oracle/epoch/keeper/liquidation/victim action is needed once Base pin state exists; both `e57eb2b7` SWEEP and `refundETH()` execute immediately permissionlessly. No lock, no vesting, no maturity; `maturity_days=0`, `maturity_date="none"`.
- Dated calendar: **T0** Ethereum L1: submit Relay funding deposit 0.00002 ETH (L1 tx ~10–30s, output 0.000007095 ETH on Base); **T0+seconds (Base)**: deploy `SweepBundle(attacker)`, atomically sweep all four targets, receive 0.0012671377 ETH (minus ~0.0000018 ETH gas), contract balances 0; **T0+~10s–minutes**: repatriate 0.001272449 ETH via Relay -> 0.001238199 ETH on L1 (or Across 0.001220351 ETH; official bridge fallback 7 days); **T+instant**: net treasury +0.001195256 ETH = $1.886. No waiting for a future gate; if third-party MEVX users later leave more ETH, balances could be re-swept as a separate one-off (not a controlled loop or guaranteed stream).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: MEVX upgrades/proxies targets, changes routers, or another actor sweeps first; stub behavior changes | M | M | Preflight live code size/hash and exact balances; abort if any target balance 0 or changed; atomic bundle; small value at risk | M |
| Market: ETH/USD falls or bridge quote/price moves; profit below $5 regardless | M | L | Use pinned Chainlink price and live Relay quotes; verdict is NO-GO already; no position held | L |
| Execution: Base RPC failure, gas spike, bundle deploy reverts, nonce/replacement error | M | L | Preflight chain id/balances; fund 0.00002 ETH gives 2.5× gas margin; simulate on fork; single tx; low absolute cost | L |
| MEV/front-run: copycat copies bundle initcode with own recipient; centralized sequencer ordering | L | M | No public mempool; submit direct/private RPC; atomic single tx; copycat cannot steal after inclusion; <=$0.068 gas/funding loss if front-run | L |
| Bridge: Relay/Across contract failure, quote slippage, delayed fill; official bridge 7-day delay | L | L | Use live quotes with min output; fallback official Base bridge (7-day) or hold on Base; amount tiny (<$2) | L |
| Regulatory/legal: handling protocol residual ETH, sanctions/allowlist of MEVX users/tokens | L | L | No KYC/allowlist claim; pure permissionless read/call; no token sale; legal review not material to $2 | L |
| Counterparty/admin: MEVX deployer owner `0x2803...` can withdraw residuals, pause/replace, or upgrade proxies before sweep | M | H | Preflight exact state and submit immediately; if owner sweeps first path yields 0; no loss beyond gas if abort | M |
| Token behavior: native ETH no fee-on-transfer/blacklist; ERC-20 dust excluded | L | L | Only native ETH path used; token dust not counted | L |

- Worst-case loss: **$0.0678** funding upfront (0.00002 ETH + L1 gas 0.00002294 ETH) + ~$0.0025 Base gas if tx fails after funding; total practical worst case ≈ **$0.07** (if funded). No principal/leverage; no bridge loss beyond small quoted fee; if owner sweeps first, loss only gas/funding. Upside bounded by **$1.886** all-in (<$5).

## 9. Execution package

- `broadcast/script/Ex407Sweep.s.sol`: defines `SweepBundle` (constructor calls R1/R2 `e57eb2b7` SWEEP with recipient, R3/R4 `refundETH()`, forwards all ETH to recipient) and `Ex407Sweep` script; reads `PRIVATE_KEY` from env only (`vm.envUint`), `vm.startBroadcast(pk)`; preflight requires chain id 8453, all four code present, every target balance >0 and total >= 1,267,137,709,898,065 wei; `EX407_PREFLIGHT_ONLY=1` read-only.
- `broadcast/test/Ex407Fork.t.sol`: fork tests at pin 77108343 (atomic bundle exact gain, stub no-gain control, direct `execute(bytes,bytes[])` revert).
- `broadcast/run.sh` (`./run.sh --dry-run`, `--fork-sim`, `--broadcast`), `broadcast/submit.sh`, `broadcast/unsigned_tx.json`, `broadcast/foundry.toml`, vendored `lib/forge-std/`.
- Exact commands, env var names, expected output, abort conditions, private-mempool submission, and rollback/exit plan are in `broadcast/README.md`.
- Simulation evidence: `evidence/fork_test_base.log` (3/3 PASS at pin 77108343), `evidence/base_exploit_result.txt`, `evidence/bundle_result.txt`, `evidence/negative_controls_base.txt`, `negative_controls_ethereum.txt`, `negative_controls_bsc.txt`.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blocker: **economics below the $5 GO floor after all-in costs**. Fresh-pin gross is **1,267,137,709,898,065 wei = $1.99988** at Base Chainlink ETH/USD $1578.26896262; after Base L2 gas $0.00227 + L1 data fee $0.00020 + Relay ETH->Base funding L1 gas $0.0362 + Relay funding fee $0.0204 + Relay Base->ETH repatriation fee $0.0541, all-in net from ETH treasury is **$1.8864** (shortfall **~$3.11** to $5). Even with zero bridge/funding fees, gross $2.000 < $5. Exhaustive sibling scan of 860 MEVX deployments across 6 chains finds no additional sweepable value: all larger ETH/BNB balances are in owner-only fee routers or no-op stubs; total sweepable remains $2.000 gross. No loop/stream exists; balances are static residual ETH.

What would flip the verdict: target balances increasing above ~**0.00317 ETH** at current price (0.003168 ETH = $5 gross; e.g., new user refunds accumulating in the four routers) plus all-in costs leaving ≥$5 net; or discovery of another MEVX router on any chain with ≥$3 additional permissionlessly sweepable balance (none in current 860-contract scan); or ETH price rising above ~**$3,946** while balances remain (with net after fees ~$5). Confidence **HIGH** on the $2.00 balance and no-sibling result; residual uncertainty is only future passive deposits/future MEVX deployments.

## 11. Evidence index

- `evidence/raw_live_state_base.json` — Base pin 77108343 block hash/timestamp/baseFee; code sizes/keccak/SHA-256 and balances for R1/R2/R3/R4/proxy impl/stub; all 27 Base nonzero MEVX balances; raw eth_call results for `refundETH()` and `e57eb2b7` SWEEP across chains.
- `evidence/live_sibling_scan.json` — fresh 860-contract scan across Ethereum (26741322), Base (77108343), BSC (142319645), Avalanche (104431013), HyperEVM (55266580), Monad (135251517) with all nonzero balances + major ERC-20 balance scan (dust only).
- `evidence/bridge_and_gas_quotes.json` — live Chainlink ETH/USD at Base pin, GasPriceOracle `l1BaseFee`/`getL1Fee`, Base gasPrice/priority, Across and Relay quotes (funding and repatriation) with raw response fields.
- `evidence/calculations.json` — exact wei/USD arithmetic for gross, Base gas, L1 fee, funding/repatriation costs, net $1.8864, min capital $0.0678, flip thresholds.
- `evidence/fork_test_base.log`, `base_exploit_result.txt`, `bundle_result.txt` — fork proof at pin 77108343 (gross 1,267,137,709,898,065 wei; all four balances 0; stub no gain; atomic bundle).
- `evidence/negative_controls_base.txt`, `negative_controls_ethereum.txt`, `negative_controls_bsc.txt` — per-contract fork scans showing only four Base targets gain and all other MEVX contracts gain 0.
- `evidence/overlap_checks.json` — `pocs/INDEX.csv` 416 rows and prior reports search (no MEVX/Loreum duplicates; only self).
