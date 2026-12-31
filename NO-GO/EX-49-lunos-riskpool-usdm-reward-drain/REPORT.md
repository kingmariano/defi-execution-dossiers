# EX-49 — Lunos (UnoRe) — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:28:23Z (Ethereum block 26682350)
**Dossier:** `extractables/executable_now/EX-49-lunos-riskpool-usdm-reward-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The unguarded `RiskPoolUSDM.transferUSDMReward(address,uint256)` selector `0x42a19304`
is still present on both USDM pools, still has no caller check, and a pinned fork at
block **26,682,350** drained real USDM to an arbitrary address. However the two live
balances are unchanged dust: RP0 `0.102316375136041299` USDM and RP1
`0.016793843278779573` USDM, total gain `0.119110218394820870` USDM.
Gross value is **$0.11905**; drain-only in-kind net is **$0.10446** after two txs, and
full USDM→ETH repatriation net is **$0.03069** (conservative 893,948 gas at pinned
base fee 66,569,555 wei and ETH $1,486.8244). All-in gas capital is ~$0.09 (well under
$500), flashloan is unnecessary, and the path is a one-shot with no loop (no new
deposits). **NO-GO: bug is real and live, but net extractable value is dust (<$5
threshold) and unloopable.**

## 1. Dossier re-derivation against live state

**Pinned block:** Ethereum mainnet block **26,682,350** (hash
`0x531042eae2484461b597501df6ebf2e7ee97b1596a5b26fda434c676de9c1f88`, timestamp
`1797899303` = 2026-12-22T00:28:23Z, baseFeePerGas `66,569,555` wei, gasLimit
60,000,000, gasUsed 31,735,237). Live head was 26,682,472 during packaging; chain ID 1
and block progression confirmed (`evidence/liveness.json`).

**Addresses / code hashes (live at pin):**

| Contract | Address | Live evidence |
|---|---|---|
| `RiskPoolUSDM` RP0 | `0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5` | runtime 9,320 bytes, codehash `0x0d9b2fa2ed679b6a3d4b41c52d9fb500aec8ae29499737b526f7c24ae8216fdb`, selector `0x42a19304 address,uint256 nonpayable` |
| `RiskPoolUSDM` RP1 | `0xf132F417CE26e2192B6B6295E6c88395e8bF81Af` | same runtime size & codehash `0x0d9b2f...`, same selector |
| USDM token | `0x59D9356E565Ab3A36dD77763Fc0d87fEaf85508C` | `currency()` of both pools; 18 decimals; totalSupply `1,285,634.492793882218520282`; `rewardMultiplier()` `1.08544121226e18` |
| USDM RiskPoolFactory | `0x72407ae752048c97a9fb6db986a20968d807fcfb` | nonce 3; nonce1→RP0, nonce2→RP1; nonce0 `0xabe62C...` has no code |
| Curve exit pool USDM/sDAI | `0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802` | coins(0)=sDAI, coins(1)=USDM; balances 12,379.72 sDAI / 26,545.76 USDM |

**Bug path in deployed behavior:** `transferUSDMReward(address _to,uint256 _amount)`
has no `onlySSRP`/owner check. Live `eth_call` from arbitrary
`0x000000000000000000000000000000000000bEEF` at block 26682350 succeeds (returns `0x`)
for both `RP0.transferUSDMReward(attacker, 102316375126041299)` and
`RP1.transferUSDMReward(attacker, 16793843268779573)` (`evidence/rpc_reads.json`).
The deployed contracts are **unverified on Etherscan**; behavior is proven by runtime
selector, live `eth_call`, the fork execution, and matching revert strings
(`evidence/UNVERIFIED.md`). The dossier's `RiskPoolUSDM` source model matches observed
behavior.

**Live state read (raw in `evidence/rpc_reads.json`, block 26682350):**
- `USDM.balanceOf(RP0)` = `102316375136041299` wei (0.102316375136041299 USDM)
- `USDM.balanceOf(RP1)` = `16793843278779573` wei (0.016793843278779573 USDM)
- `RP0.MIN_LP_CAPITAL()` = `10000000` wei; `RP1.MIN_LP_CAPITAL()` = `10000000` wei
- `RP0.SSRP()` = `0x892211413F9daf6B23bf007141437704A3a2d641`;
  `RP1.SSRP()` = `0x19a41cC53c93a004AFdbcc76d458f0cb57A865B4`
- `currency()` = USDM on both; `lpPriceUno()` = `1e18`; totalSupply RP0 `9e17`, RP1 `4e17`
- Fork test (`evidence/fork_test.log`, block 26682350) from arbitrary `0xA11CE`:
  - RP0 gain `102,316,375,126,041,298` wei; RP0 left `10,000,001` wei
  - RP1 gain `16,793,843,268,779,572` wei; RP1 left `10,000,000` wei
  - total attacker USDM gain `119,110,218,394,820,870` wei (2 wei lost to USDM
    transfer rounding vs requested sum).
- Negative controls (same fork, `test_negative_controls`):
  - amount `balance - MIN + 1` reverts `"UnoRe: insufficient balance"`
  - amount `balance + 1` reverts `"UnoRe: Insufficient USDM balance"`
  - main USDC RiskPool `0xF37c...` has no `0x42a19304` selector; call reverts and
    its 13,932.79 USDC balance is unchanged.
- Prior live exploit tx `0x066eac...` at block **26,258,384** status 1: USDM
  `Transfer` from RP1 to `0xd906...` amount `384,305,660,252,390,720` wei
  (selector `0x42a19304`) then swapped; raw tx/receipt in
  `evidence/prior_exploit_tx.json`.

**Bug still present?** Yes. Code hash unchanged, both pools still hold USDM above
`MIN_LP_CAPITAL`, path reachable by any address, no pause/guard.

**Difference table (dossier vs live):**

| Claim | Dossier (block 26,679,805) | Live (block 26,682,350) | Difference |
|---|---|---|---|
| RP0 USDM | 102,316,375,136,041,299 wei | 102,316,375,136,041,299 wei | unchanged |
| RP1 USDM | 16,793,843,278,779,573 wei | 16,793,843,278,779,573 wei | unchanged |
| Codehash / selector | `0x42a19304` present | same codehash `0x0d9b2f...`, selector present | unchanged |
| Gas price | 266,532,308 wei (0.2665 gwei) | baseFee 66,569,555 wei (0.0666 gwei) | ~4× cheaper now |
| ETH/USD | $1,478.94 | $1,486.8244 (Chainlink at pin) | +$7.88 |
| USDM/USD | $0.999497 | $0.9995258 (DefiLlama ts 1797895274) | +0.003% |
| Dossier net | ≈+$0.07997 primary in-kind | $0.10446 in-kind both pools; $0.03069 full ETH exit | dossier omitted full exit gas; still dust |
| RP1 alone | net −$0.0055 at 0.2665 gwei | RP1 in-kind net +$0.0113 at 0.0666 gwei (cast est 73,722) | positive now but dust |
| Factory children | "nonce 3, exactly two children" | nonce 3; nonce1=RP0, nonce2=RP1; nonce0 address has no code | "two live children" correct; 3 CREATE nonces |
| Siblings | other pools no unprivileged path | verified main ETH pools lack selector; BSC/Rollux/Kava no USDM pool | consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none. Target is Ethereum mainnet, the treasury chain.
  Gas is native ETH; acquire via existing treasury/CEX/DEX. No bridge fee/time/minimum.
- **Target chain → ETH:** no bridge; on-chain exit:
  1. RP0/RP1 `transferUSDMReward` → USDM in attacker wallet (2 txs, eth_estimateGas
     73,734 + 73,722 = 147,456 gas, $0.01459 at pinned base fee).
  2. Curve stable-ng USDM/sDAI pool `0x425BfB...` `exchange(1→0, 119,110,218,394,820,870)`
     → fork returned `100,502,212,398,495,149` sDAI (quote
     `100,502,212,398,495,150`, `get_dy` at pin).
  3. sDAI `redeem(shares, attacker, attacker)` → fork returned
     `119,043,051,172,943,528` DAI.
  4. Uniswap V3 DAI/WETH 0.05% pool `0x60594a...` via SwapRouter02
     `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` → fork returned
     `0.000080147738488365` WETH; unwrap WETH → ETH.
- **Fees/time/minimum:** Curve/Uniswap DEX fee+slippage measured in fork output
  (USDM $0.119054 → ETH $0.119166 at pin; essentially <0.1% loss); time <1 min;
  no minimum beyond dust; gas cost 893,948 gas total (7 txs conservative) =
  0.00005951 ETH = **$0.08848** at pinned 0.06657 gwei.
- **Fallbacks:** Curve USDM/crvUSD `0x30cE6E5A75586F0E83bCAc77C9135E980e6bc7A8`
  (`get_dy` 0.119016 crvUSD; tiny ~$48 TVL but quote covers dust); Curve USDM/3CRV
  `0xC83b79...` has only ~$2 TVL (rejected); hold USDM (~$0.9995/unit, not ETH).
  Direct Mountain redemption is KYC-gated/unverified.
- **Net repatriated value:** final ETH `0.000080147738488365` = **$0.119166**;
  minus gas **$0.08848** = **$0.03069 net** (or **$0.03357** using cast-estimate drain
  gas 864,806 total). In-kind net without swap: **$0.10446**. Bridge cost **$0**.
- Full detail and exact commands: `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **EVM private route:** Ethereum mainnet. Submission through **Flashbots Protect**
  `REDACTED` (default `BROADCAST_RPC_URL` in `broadcast/run.sh`);
  alternative **MEV Blocker** `https://rpc.mevblocker.io`. Exact command:
  `BROADCAST_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_I_UNDERSTAND ./run.sh --broadcast`.
- **Why:** `transferUSDMReward` has no caller check. If submitted to a public mempool,
  any searcher can copy the calldata (same `_to` modified to themselves) with a higher
  tip and take the USDM; the transaction is not atomic-profitable to steal in a complex
  way, but it is trivially replaceable. At $0.12 dust most bots may ignore it, but
  private orderflow removes the race.
- **Copycat analysis:** something a searcher sees = `to=RP0/RP1`, selector
  `0x42a19304`, arbitrary recipient/size. Reaction time = next block / builder bundle;
  two independent 1-call drains. No victim/lock; whoever lands first takes that pool's
  balance above MIN. Private submission is the only credit-worthy mitigation; also
  check balances immediately before broadcast because another caller may have drained.
- **Non-EVM:** n/a (Ethereum mainnet).

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** unnecessary. Required principal = **$0**
  (gas only). The function transfers existing pool USDM to any `_to`; borrowing USDM
  adds fee and repayment with no benefit. No atomic capital requirement.
- **Providers/interface/fee math (for completeness):** any lender (Aave V3, Balancer V2,
  Uniswap V3) could lend dust at 0.01–0.05% + gas, but borrowing `0` principal is
  optimal. **Verdict: unnecessary (capital is dust).**
- **Acquisition-only flashloan:** not applicable — USDM is the output, not an input;
  the attacker never needs to acquire USDM.
- **LP/receipt/PT token flashloan:** not applicable — no pool LP/receipt token is
  required; the exploit calls the pool directly.
- **Flashloan + collateralized loop:** impossible/pointless — no collateralized
  position or looping path; balances are fixed pool dust.
- **Non-atomic substitute:** none needed; the calls are atomic single-function
  transfers. Fee = $0; repayment = n/a.
- **Proof:** fork test directly called both pools from an unfunded arbitrary address
  (`0xA11CE` with only test ETH for gas) and received 0.119110 USDM. No flashloan.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **$0**; gas:
  - drain only: 147,456 gas × 66,569,555 wei = 0.000009816 ETH = **$0.01459**
  - full exit to ETH (7 txs, conservative): 893,948 gas = 0.000059510 ETH =
    **$0.08848**
  - bridge fees $0; flashloan fee $0; token acquisition $0; lock $0.
  - **Fits $500 budget** (shortfall none; uses ~0.02% of budget).
- **Binding constraint:** available USDM balance above `MIN_LP_CAPITAL` in RP0/RP1
  (currently only 0.119110 USDM total). Not capital.
- **Loopability:** **not loopable**. One execution drains each pool to
  `MIN_LP_CAPITAL` (+1/0 wei rounding). After drain, profit per additional loop = $0.
  Decay curve: loop 1 = $0.03069 net full exit; loop 2+ = $0 unless new staker deposits/
  USDM rebase inflow arrives (not controllable, unknown). Stop condition: both pool
  balances ≤ `MIN_LP_CAPITAL` or new deposit view. `loops = 0` (no repeatable loop;
  one one-shot cycle drains both pools).

## 6. Maximum profit and siblings

**Optimized size:** drain maximum `balance - MIN_LP_CAPITAL` on both pools; cannot
exceed live balances. Arithmetic (pinned block 26682350):
- RP0: `102,316,375,136,041,299 - 10,000,000 = 102,316,375,126,041,299` requested;
  fork gain `102,316,375,126,041,298` wei (1 wei rounding)
- RP1: `16,793,843,278,779,573 - 10,000,000 = 16,793,843,268,779,573` requested;
  fork gain `16,793,843,268,779,572` wei
- Total gain `119,110,218,394,820,870` wei = 0.11911021839482087 USDM
- Gross USD at USDM $0.9995257533 = **$0.119054**
- Drain gas `147,456 × 66,569,555 / 1e18 = 9.81608e-6 ETH = $0.014595`
  → in-kind net **$0.104459**
- Full exit: final 0.000080147738488365 ETH = $0.119166; gas $0.088481
  → **net $0.030685** (optimistic cast-est estimate **$0.033570**)

**Siblings / duplicate table:**

| Target | Chain | Address | Live balance / TVL | Est. extractable (net) | Status | Evidence |
|---|---|---|---|---|---|---|
| `RiskPoolUSDM` RP0 | Ethereum | `0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5` | 0.102316 USDM | $0.09497 standalone in-kind net (gas $0.00730); combined full exit below | live vulnerable, dust | pinned balance, selector, fork test |
| `RiskPoolUSDM` RP1 | Ethereum | `0xf132F417CE26e2192B6B6295E6c88395e8bF81Af` | 0.016794 USDM | $0.00949 standalone in-kind net (gas $0.00729); combined full exit $0.03069 | live vulnerable, dust | pinned balance, selector, fork test |
| USDM RiskPoolFactory nonce0 | Ethereum | `0xabe62C343Dc624971e1A82991Fc7550609247922` | 0 (no code) | $0 | dead/non-code | `code_hashes.txt`, nonce |
| Main RiskPools (ETH/USDT/USDC/UNO/SSRP) | Ethereum | `0x929F/0x442e/0xF37c/0x8978/0x076E` | 2.009 ETH; 13,053.97 USDT; 13,932.79 USDC; UNO | $0 via 0x42a19304 | selector absent on 0xF37c; reviewed dossier | `selectors.txt` |
| Lunos BSC/Rollux pools | BSC / Rollux | per `addresses/lunos.json` | USDC/UNO/WSYS/USDT | $0 | no USDM RiskPoolUSDM deployment; no selector | dossier lineage + wave result |
| Kava | Kava | none | — | $0 | no live code | dossier lineage |
| Duplicate check other EX | — | EX-01..EX-83 | — | none | only EX-49 mentions Lunos/RiskPoolUSDM | grep extractables/pocs |

**What caps total:** live pool balances above MIN (0.119110 USDM); USDM 18-dec
transfer rounding (2 wei); DEX gas + liquidity; no future inflow assumption.

## 7. Timing, locks and maturity

- **Gate:** none. No oracle, epoch, keeper, role, or signature. Only condition is pool
  USDM balance > `MIN_LP_CAPITAL`. Permissionless immediately; cannot be manufactured
  because no inflow path under our control.
- **Best window:** any block; check balances immediately before broadcast because the
  function is public and first caller wins. Private bundle avoids copycats.
- **Locks >24h:** none. `maturity_days = 0`, `maturity_date = ""`.
- **Dated calendar:**
  - T0 (now, 2026-12-22T00:28Z): preflight balances/codehash; build private tx.
  - T+seconds/minutes: submit RP0 then RP1 via Flashbots Protect; confirm USDM receipt.
  - T+1–2 min: Curve USDM→sDAI, sDAI redeem→DAI, DAI→WETH→ETH; confirm ETH.
  - No gate/maturity/exit queue; stop after both pools ≤ `MIN_LP_CAPITAL`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: unverified RiskPoolUSDM hidden branch/guard | L | H | fork-proven arbitrary-caller `eth_call` + transfer at pin; negative controls; source model matches errors | hidden branch could change behavior; UNVERIFIED source equivalence |
| Smart contract: pool paused/upgraded before tx | L | M | no proxy/upgrade path on these pools; codehash preflight check in run.sh | none observed |
| Market: USDM depeg / exit liquidity | L | L | DEX quote + fork swap; USDM price $0.99953; dust amount | small deviation already measured in fork (0.119110 USDM → $0.119166 ETH) |
| Execution: gas spike makes exit net-negative | M (gas volatility) | L (loses only gas or holds USDM) | skip if baseFee high; hold USDM fallback; budget <$0.09 at pin | at >~0.5 gwei full exit net < 0 |
| Execution: RPC/nonce/replacement | L | L | dry-run, chain-id check, single private RPC; retry per-pool | failed tx wastes gas ~$0.005 |
| MEV/front-running/copycat | M | H (steals the USDM) | Flashbots Protect/MEV Blocker private bundle; check balances immediately; two calls trivial | builder censorship/delay; another private searcher could drain first |
| Bridge | L | L | no bridge needed (same chain) | none |
| Regulatory/legal | L | M | USDM is a permissioned stablecoin; draining protocol dust could be unauthorized access; no KYC on DEX route; jurisdiction may treat as civil/criminal | legal risk dominates even if value were material |
| Counterparty: Lunos admin/SSRP break-glass | L | L | no admin pause on pools observed; edits require redeploy/SSRP-only role not present | none |

**Worst-case loss:** gas only. If full exit reverts after draining, attacker holds
transferable USDM worth ~$0.119; net loss of gas ≤ **$0.0885** at pinned base fee
(plus any priority fee). No principal at risk. At extreme gas (e.g. 1 gwei), gas cost
~$1.33 > gross $0.119 → abandon before broadcast (preflight warns).

## 9. Execution package

Files under `broadcast/`:
- `script/EX49Drain.s.sol` — Foundry script, reads `PRIVATE_KEY`/`ATTACKER_ADDRESS`/
  `DRY_RUN`, computes live `balance - MIN_LP_CAPITAL()`, calls `transferUSDMReward` on
  RP0 then RP1 via `vm.startBroadcast()`.
- `run.sh` — preflight: chain-id 1, codehash check, balances/MIN, `eth_call` sim,
  dry-run default, confirmation gate; `--broadcast` uses private RPC.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `tx.json` / `calldata.txt` — unsigned two-tx example + calldata.
- `foundry.toml` — solc 0.8.23, cancun, via_ir.

Exact commands (from `broadcast/`):
```bash
export RPC_URL="<full-ethereum-mainnet-rpc>"
export ATTACKER_ADDRESS="<your-recipient>"
./run.sh --dry-run
# broadcast only if knowingly accepting NO-GO dust economics:
export PRIVATE_KEY="<key-from-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
./run.sh --broadcast
# private mempool alternate: BROADCAST_RPC_URL=https://rpc.mevblocker.io
```
Preflight/expected output and abort conditions are in `broadcast/README.md`.
Simulation/fork evidence: `evidence/fork_test.log` + `evidence/fork_test_source.sol`
(block 26682350) and `evidence/rpc_reads.json`.
Private-mempool submission command: `BROADCAST_RPC_URL=REDACTED
CONFIRM_BROADCAST=YES_I_UNDERSTAND ./run.sh --broadcast`.
Rollback/exit plan: if RP0 tx lands and RP1 fails, retry RP1 (no state left by first
failure); if exit swap fails, keep USDM and retry Curve quote or USDM/crvUSD fallback.
No approvals are left to protocols except USDM→Curve and DAI→router approvals; revoke
after exit if desired.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive numbers:
- Gross extractable now: **$0.119054** (0.119110 USDM at $0.999526).
- Net now after full ETH exit: **$0.030685** (conservative) / **$0.104459** in-kind.
- Minimum capital: **$0.0885** gas (fits $500; no principal), flashloan unnecessary.
- Loopable: **no** (one-shot; after drain pools retain 10,000,001 / 10,000,000 wei).
- Dossier's claim that the bug is live/unprivileged is **correct**; its ~$0.08 net
  figure is in-kind primary only and omits full exit gas; live gas is lower but full
  exit cost is higher. The dossier itself flags "dust-sized" and possible threshold.

**Decisive blocker:** expected net extractable value is **~$0.031**, far below the $5
NO-GO threshold, and cannot be looped/scaled at current state. The bug is real (not a
false positive), but economically below the campaign bar.

**What flips the verdict to GO:** new USDM staker deposits/rebase inflows raise the
drainable balance above roughly **5.1 USDM** across these pools (so net > $5 after
gas/exit), or discovery of another live USDM `RiskPoolUSDM` sibling with >5 USDM
drainable; OR gas/exit costs near zero and balances >~5.2 USDM. Lower gas alone cannot
fix $0.119 gross.

**Residual caveats for parent:** prior exploit tx already proves the same bug on RP1
(384.3 USDM taken at block 26,258,384); source is unverified (exact compiler
equivalence UNVERIFIED); no secrets/keys used; package is guarded and dry-run tested.
A NO-GO here is **not** a claim the contract is safe.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/block_26682350.json` | raw `eth_getBlockByNumber` at pinned Ethereum block 26682350 |
| `evidence/liveness.json` | chain ID 1, gas price, blocks 26682340–26682350 timestamps/hashes/baseFee |
| `evidence/rpc_reads.json` | raw RPC results at 26682350: balances, currency, MIN, SSRP, totalSupply, Curve pool/quotes, sDAI conversion, Chainlink ETH/USD, factory nonce, arbitrary-caller eth_calls |
| `evidence/code_hashes.txt`, `evidence/bytecode_rp0.txt`, `evidence/bytecode_rp1.txt` | runtime bytecode + hashes of both pools |
| `evidence/selectors.txt` | selectors for RP0/RP1 (`0x42a19304` present) and main USDC RiskPool (absent) |
| `evidence/IRiskPoolUSDM.sol` | local interface source; implementation source unverified |
| `evidence/prior_exploit_tx.json` | raw tx + receipt of `0x066eac...` block 26258384 (384.305660252390720 USDM drained from RP1) |
| `evidence/fork_test.log`, `evidence/fork_test_source.sol` | Foundry fork at 26682350: 3/3 pass; positive drain + exit and independent negative controls |
| `evidence/economics_calc.json` | exact arithmetic for in-kind and full-exit net, gas breakdown |
| `evidence/price_sources.json`, `evidence/defillama_usdm_price.json` | Chainlink ETH/USD at pin and USDM price snapshot |
| `evidence/funding_exit_routes.md` | exact ETH funding / DEX exit routes, fees, time, fallbacks, net |
| `evidence/UNVERIFIED.md` | unverified source equivalence, redemption, off-chain price, future inflows, gas volatility |

**UNVERIFIED blockers:** (1) RiskPoolUSDM Solidity source ↔ bytecode compiler
equivalence unverified (Etherscan unverified, no implementation source locally;
blocker = no verified source/compiler metadata); (2) Mountain direct redemption not
tested; (3) future deposits unknown; (4) current priority fee/inclusion price not
pinned. All decisive claims (live balance, selector, arbitrary caller, fork transfer,
negative controls, exit quote) are verified with pinned raw calls/fork execution.
