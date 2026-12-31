# EX-269 — Naos Trade — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:35:50Z (Base block **77020876**, hash `0xb88de1578ba1184c708899642537c945a0beceabacef85b6846620278d2514e7`; Ethereum comparison block 26740104, hash `0x01f7ace9f086a2bbed54f6d0c4e7b21c88af2dc6442267b0a5de444a4fd3010a`)
**Dossier:** `extractables/executable_now/EX-269-naos-trade-router-refund-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Naos's active Base router `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531` pays the caller **the contract's entire native balance** (`address(this).balance`) as the "refund" at the end of a valid swap, instead of only unspent `msg.value`. The router is verified Payable `0xbc79339b` and accepts a caller-built Uniswap V3 step with an **empty quote signature**; no owner/signature/allowlist gate. At fresh Base block 77020876 the router still holds **100,000,000,000,000 wei (0.0001 ETH)**, unchanged from dossier pin 76070328.

The path is live and permissionless, and a fork test drains the full 0.0001 ETH in one tx. However, the entire extractable value is **0.0001 ETH = $0.154201 at the live ETH price $1,542.014** (optimized `msg.value = 1 wei` gives net +0.000099999999999999 ETH; `msg.value=1e12` gives +0.000099 ETH plus 0.001532 USDC). After conservative target gas ($0.003543, including Base L1 data fee) and the realistic Across ETH→Base→ETH roundtrip ($0.017668 on a 0.0005 ETH funding float), **all-in net now = $0.13299** (or **$0.15066** if Base gas is already prefunded). Both are far below the $5 threshold. The balance is static one-shot; there is no repeatable/time-accruing stream, no loop, and no way to manufacture more ETH in the router. All other Naos routers on Base (38 scanned) either hold zero, or are old-generation routers whose pre-existing balances were fork-proven **not** refundable: `0x21e99b…` 0.050024 ETH, `0x1d733e…` 0.027483 ETH, `0x8d0d11…` 0.003134 ETH. **NO-GO / no_go**.

## 1. Dossier re-derivation against live state

- **Target**: Base chain 8453, router `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531`, runtime **24,272 bytes**, keccak **`0xb3e86907ecc11028535bcd09f3b6e8cfc91421a550b2b36ce4cf70e8f11fb6a9`** (matches dossier exactly), sha256 `0x669d1c2b…49fb09`. Live native balance at pin 77020876: **100,000,000,000,000 wei**. Code not upgradeable/patched; no pause/guard observed.
- **Bug path**: Payable entry `0xbc79339b(uint256,uint256,Step[],Config)` treats `amountIn=0` as using `msg.value`; after the Uniswap V3 WETH→USDC step through SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481`, the router refunds its full `address(this).balance` to `msg.sender`. The `Config` quote signature field is not validated (dossier's variant tests with empty, zero, stale signatures and altered future deadline all succeeded; our fresh fork test re-used the empty-signature calldata `FRESH_CALL` and succeeded). No caller binding, owner check, or allowlist.
- **Fresh fork proof (`evidence/fork_test.log`)** at Base block 77020876:
  - `msg.value = 1 wei` (optimal): router `100,000,000,000,000 → 0`; attacker net ETH gain **99,999,999,999,999 wei**; USDC gain 0; gas 200,634.
  - `msg.value = 1e12 wei` (dossier size): router → 0; attacker net ETH gain **99,000,000,000,000 wei**; USDC gain **1,532 raw** (≈$0.001532); gas 255,636.
  - `msg.value = 1e6 wei`: net +99,999,999,000,000 wei, USDC 0; `msg.value = 1e9`: net +99,999,000,000,000 wei + 1 raw USDC.
  - `msg.value = 0` reverts (custom error `0xe9d27914`), so 1 wei is the minimum working value.
- **Difference table**:

| Item | Dossier said (pin 76070328 / ETH 26724100) | Live at fresh pin 77020876 / ETH 26740104 | Difference / reconciliation |
|---|---|---|---|
| Base router code | 24,272 B, keccak `b3e86907…fb6a9` | 24,272 B, keccak `b3e86907…fb6a9` | identical |
| Base router balance | 1e14 wei (0.0001 ETH) | 1e14 wei | unchanged |
| ETH price used | ~$1,593 (pool implied) | Uniswap V3 Base WETH/USDC 500 pool slot0 → **$1,542.014155** (3000 pool similar) | market moved; value $0.15420 not $0.159 |
| Dossier call size | 1e12 wei msg.value; net +0.000099 ETH + 0.001593 USDC; gas 245,938 | 1 wei msg.value is better: +0.000099999999999999 ETH, 0 USDC, fork gas 200,634; 1e12 gives +0.000099 ETH + 0.001532 USDC, gas 255,636; dry-run gasLimit 218,744 | Found cheaper 1-wei input; ETH price change reconciles USDC dust 1,593→1,532 |
| Latest ETH router `0xa561…` | 0 ETH, latent bug | ETH block 26740104: code 21,259 B, keccak `bf76fe9e…2c1`, balance 0; Base same address has different 5,880 B template code, balance 0 | confirmed zero live value |
| Old routers | Base 0.050/0.027 ETH and Avalanche 1.11 AVAX not refundable | Base live at pin: `0x21e99b…` 50,023,713,315,870,039 wei (0.050024 ETH), `0x1d733e…` 27,482,916,530,240,807 wei (0.027483 ETH), `0x8d0d11…` 3,133,758,909,097,047 wei (0.003134 ETH). Fork negative control sends valid `0x0f27c5c1` swaps with 0.001 ETH and asserts pre-existing router balances unchanged (all three PASS). | Third old router discovered (0.0031 ETH); total old-gen Base float 0.08064 ETH, proven unreachable by swap. Avalanche/ABS old-gen not re-forked this wave (see §11 UNVERIFIED). |
| Base router population | claimed only 0xaa1abc live extractable among new-gen | 38 Base routers scanned at pin: nonzero only old three + `0xaa1abc` (0.0001 ETH) | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base**: Across SpokePool (Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`), native ETH. Live quotes (`evidence/bridge_quotes.json`): at 0.01 ETH fee **2,864,085,309,039 wei (~$0.00442)**, 2 s fill, `minDeposit=324,317,312,058,117 wei`; at 0.0005 ETH fee **1,918,822,860,210 wei ($0.00296)**; at min 0.000324317 ETH fee **1,901,252,409,051 wei ($0.00293)**. Fallbacks: Relay (captured ~0.0000201 ETH fee on 0.01 ETH), official Base bridge (`0x3154Cf16ccdb4C6d922629664174b904D80F2C35`; no fee but L1 gas + 7-day withdrawal), CEX. Gas token is native ETH.
- **Base → ETH**: Across Base SpokePool → Ethereum SpokePool, native ETH. At 0.04 ETH fee **27,644,341,365,118 wei (0.06911%, $0.04263)**; at 0.0005 ETH fee **9,539,164,759,736 wei (1.9078%, $0.01471)**; at min 0.000324317 ETH fee **9,459,888,988,020 wei ($0.01459)**, fill ~6 s. **Critical minimum**: a 0.0001 ETH profit alone returns `AMOUNT_TOO_LOW` from Across (`evidence/bridge_quotes.json: base_to_eth_eth_0p0001_too_low`), and 0.16 USDC also returns `AMOUNT_TOO_LOW` (min USDC ~0.500122). Profit therefore cannot be repatriated alone; it must be combined with a funding float (e.g. 0.0005 ETH roundtrip) or kept on Base. Alternative: swap ETH→USDC on Base and bridge USDC (min ~0.50 USDC; same below-min issue), official bridge (7-day delay), CEX, or accumulate with other Base treasury activity.
- **Route modeled**: fund 0.0005 ETH from Ethereum mainnet via Across (fee 0.000001918823 ETH), drain router (+0.0001 ETH), bridge ETH back via Across (fee 0.000009539165 ETH on ~0.0006 ETH; quoted 0.0005 tier is conservative) = roundtrip fee **0.0000114580 ETH = $0.01767**. Net repatriated = gross $0.154201 − gas $0.003543 − bridge $0.017668 = **$0.132990**.

## 3. Private mempool / front-running

- Base is an OP-Stack L2 with a **single Coinbase sequencer and no public P2P mempool**; Flashbots Protect currently supports Ethereum mainnet only (docs updated 2026-11-23). Exact submission route: Base sequencer RPC `https://mainnet.base.org` or a private/own Base node; command `forge script script/NaosSweep.s.sol:NaosSweepScript --rpc-url "$RPC_URL" --broadcast -vvvv` via `bash submit.sh`. Do not submit through a public third-party RPC that could copy the calldata.
- **Copycat analysis**: A searcher who sees the 836-byte calldata can copy the call with any sender and take the 0.0001 ETH in the next block. The exploit is a single atomic EOA call with `msg.value=1 wei`; there is no approval/allowance to revoke. At-risk capital is only 1 wei + gas ($0.0035); if front-run, the call reverts or drains an empty router and loses gas only. Mitigation: preflight balance/codehash, submit immediately to sequencer/private RPC, accept negligible risk.

## 4. Flashloan feasibility

Required capital is **1 wei ETH** for `msg.value` + target gas (~$0.0035); there is no token principal to borrow. Hypotheses tested:

1. **Atomic flashloan of required asset**: Native ETH cannot be flashloaned directly; a lender could flashloan WETH and unwrap to ETH. Live Base lender depth at pin 77020876: Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **52,169.721876 USDC + 21.007192282495730593 WETH**; Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` holds 180,852,373.096276 USDC + 93,941.951460017387830464 WETH; Aave V3 Pool proxy `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` exists but was not relied on. A 1-wei WETH flashloan would cost ~0 (5 bps rounds at wei scale; Balancer fee 0) and is **not needed**. Even if borrowed, the EOA still must have ETH to pay gas; flashloan cannot fund native gas.
2. **Acquisition-only flashloan**: No token/position is acquired; output is native ETH; N/A.
3. **LP/receipt/PT token flashloan**: None involved; N/A.
4. **Flashloan + collateralized loop**: No collateral or loop; output capped at static 0.0001 ETH; N/A.
5. **Cross-chain / non-atomic variant**: Not required; single atomic Base tx, no lock/epoch. No non-atomic variant improves value.
- **Final determination**: **unnecessary** — capital is dust: 1 wei ($1.5e-15) + max gas 0.000002296812 ETH ($0.00354) = **$0.00354** all-in; `flashloan_feasible=false`, provider `""`, fee `$0`.

## 5. Minimum capital and loopability

- **All-in minimum**: Principal 1 wei; target gas at dry-run max fee: 218,744 gas × 0.0105 gwei = **0.000002296812 ETH** (~$0.00354) + Base L1 data fee **694,823,274 wei** (~$0.00000107). If funding from ETH mainnet, Across `minDeposit` 0.000323788 ETH = **$0.4993** covers gas and returns as part of the bridge back; realistic modeled float 0.0005 ETH = $0.771. **Minimum capital = $0.50** (well under $500).
- **Loopability**: **Not loopable / not time-accruing**. The router balance is a one-shot static stranded amount; the drain sets it to 0 permanently. There is no permissionless way to send new ETH into the router (only third-party accident/forced send), no staking/farm/epoch/reward/referral/compound mechanism, and no repeatable claim. `loops=0`, `loopable=false`, `maturity_days=0`, `maturity_date=""`. Cumulative profit curve is flat $0.15420 gross at t=0 after one call; no decay/compound/break-even schedule exists; earliest threshold $5 is never reached at current state (would require router balance ≥ ~0.00324 ETH, ~32.4× current).

## 6. Maximum profit and siblings

- **Optimized size**: Full router balance 100,000,000,000,000 wei, drained with minimal `msg.value=1 wei`. Gross **0.000099999999999999 ETH = $0.154201**; target gas $0.003543; all-in with Across roundtrip $0.017668 → **net now $0.132990**; if gas is already on Base and profit is kept/combined, marginal net **$0.150659**. Max extractable value regardless of exit route is ~**$0.13–$0.15**.
- **Sibling scan (`evidence/sibling_scan.json`)**: 38 Base Naos routers, 28 Ethereum Naos routers; only 4 Base routers nonzero and 0 ETH routers nonzero.

| Target | Chain | Address | Balance | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| Active Base router | Base | `0xaA1ABCaa41c51F38f91A5cfF69a35c00EA0FE531` | 0.0001 ETH ($0.1542) | $0.13–$0.15 | **LIVE, drained in fork at 77020876** |
| Old-gen router 1 | Base | `0x21e99B325d53FE3d574ac948B9CB1519DA03E518` | 0.050023713 ETH ($77.14) | $0 | Fork call `0x0f27c5c1` succeeds, router balance unchanged; refund only accounted `msg.value` |
| Old-gen router 2 | Base | `0x1d733ed8E8aEDCD99074ef785bf6d4c2d893Da06` | 0.027482917 ETH ($42.38) | $0 | Same fork negative control, balance unchanged |
| Old-gen router 3 | Base | `0x8D0D118070B728e104294471fBe93C2e3affd694` | 0.003133759 ETH ($4.83) | $0 | Same fork negative control, balance unchanged |
| Latest ETH router | Ethereum | `0xA5619f0bBb5277BAbbFdEdC6B1Ee2Cd002FcB5A2` | 0 ETH at 26740104 | $0 | Latent only; zero balance |
| All other Base/ETH routers | Base/Eth | 62 addresses | 0 ETH | $0 | Scan JSON |
| Old-gen Avalanche router | Avalanche | `0xa3a50041beb7ce541fe11c6f0a438b522302e500` | 1.110162933 AVAX at block 104418864 | excluded $0 | Same old-gen 0xfcf3 family; dossier reports no refund; **not fork-tested in this wave — UNVERIFIED** |
| Old-gen ABS router | ABS | `0xa3a50041beb7ce541fe11c6f0a438b522302e500` | 297 gwei | $0 | Dust; same old-gen; excluded |
| Robinhood dust router | Robinhood | `0xb01ca24b…` / `0x39ecce49` family | 1e13 wei dust (~$0.00001) | $0 | Dust, not material |

- **What caps total**: Base router balance $0.1542 and old routers proven unreachable; no other new-gen router with meaningful balance. Total ≤ $0.16 gross.
- **Duplicate/overlap check**: `pocs/INDEX.csv` 416 rows; only EX-269 covers Naos Trade and these addresses. No prior `EX-01…EX-223` report covers Naos; no overlap with EX-51/400/401 (Keys) or EX-371/150. No duplicate GO.

## 7. Timing, locks and maturity

- **Gate**: None. Permissionless single-tx call; no oracle/epoch/keeper/victim/signature. Best window: immediate, before a copycat or the router owner/operator sweeps the balance via another path (owner/emergency withdraw paths may exist; not callable by us). No lock; maturity_days 0.
- **Dated calendar**: **T0 (2026-12-30 02:xx UTC)** preflight `run.sh` (codehash + balance); **T0+seconds** broadcast single call from Base-funded EOA (`value=1 wei`); **T0+~2 s** router sends 0.0001 ETH to sender; **T0+minutes** combine with 0.0005 ETH float, bridge via Across Base→ETH (6 s), or hold on Base. No maturity event to wait for; waiting only increases risk of front-run/owner sweep.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router upgraded/replaced or balance swept | L | H | `run.sh` checks runtime keccak `b3e86907…fb6a9` and live balance >0; abort if changed/zero; fork-tested fresh | Medium (value loss if swept before tx) |
| Smart contract: call reverts (empty balance/no swap path) | L | L | Fresh fork 5/5 PASS; dry-run simulates; revert costs only ~$0.0035 gas | Low |
| Market: ETH price moves | M | L | Immediate exit; 0.0001 ETH value changes by <$0.001 per $10 ETH move; value far below $5 at any plausible price | Low |
| Execution: gas/RPC/nonce failure | L | L | Max-fee gas $0.00354; retry; single atomic call | Low |
| MEV/front-run: copycat takes 0.0001 ETH first | M | H | Submit via sequencer/direct private RPC immediately; no principal at risk beyond gas; if copied, tx fails/loses gas ~$0.0035 | Medium (upside only) |
| Bridge: Across minDeposit/AMOUNT_TOO_LOW, relayer delay/failure | H | L | Profit alone is below min; model bundles with 0.0005 ETH float or leaves on Base; fallbacks official bridge/CEX; adverse cost already included in all-in net | Medium (repatriation inconvenience) |
| Regulatory/legal: sweeping another protocol's stranded ETH, ToS/sanctions | L | M | Permissionless self-custody, tiny value; user assesses legal/ethical risk before broadcast | Low-Medium |
| Counterparty/admin: Naos owner/operator rescues router balance | M | H | Execute immediately; preflight abort if zero; owner action does not affect other routers but can remove this target | Medium |
| Token behavior: USDC/WETH/USDC dust | L | L | Router funds are native ETH; swap path uses canonical WETH/USDC, no exotic token; 1-wei input avoids dust dependency | Low |

- **Worst-case loss**: gas ~$0.00354 + optional bridge roundtrip fees ~$0.01767 = **≤ $0.0212** if attempting and losing to front-run/bridge; no principal, collateral, or lock. Even immediate success yields only **$0.133 all-in** (< $5).

## 9. Execution package

- Files: `broadcast/script/NaosSweep.s.sol` (Foundry script; requires chain 8453, checks `ROUTER.balance > 0`, calls `ROUTER.call{value:1}(FRESH_CALL)`; reads `PRIVATE_KEY` from env only if set, else simulates from `SENDER`); `broadcast/run.sh` (preflight codehash + balance; dry-run default); `broadcast/submit.sh` (explicit broadcast gate); `broadcast/tx_unsigned.json` (single unsigned call `to=router`, `value=1`, `gas=0x35678`, input 836 bytes); `broadcast/README.md`; vendored `broadcast/lib/forge-std` (unlisted).
- Exact commands:
```bash
cd execution-campaign/reports/EX-269-naos-trade-router-refund-sweep/broadcast
export RPC_URL="https://mainnet.base.org"
bash run.sh                                   # DRY-RUN only; no key needed
export PRIVATE_KEY="<your funded Base EOA key from secure env>"
export CONFIRM_BROADCAST=YES
bash submit.sh                                # NO-GO; sends 1 wei, drains 0.0001 ETH, gas ~$0.0035
```
- Preflight / expected output: chain id 8453; router codehash matches `0xb3e869…`; router balance `100000000000000`; dry-run trace shows router balance 1e14→0 and sender receives `100000000000000` wei (net +99,999,999,999,999 after 1-wei value); gasLimit 218,744, estimated amount required 0.000002296812 ETH. Abort conditions: wrong chain, codehash mismatch, router balance 0, missing `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY` for broadcast.
- Simulation/fork evidence: `evidence/fork_test.log` (5/5 PASS incl. 1-wei drain, 1e12 drain, value variants, old-router negative control), `evidence/broadcast_dryrun.log`, `evidence/NaosFork.t.sol`.
- Private mempool command: `RPC_URL=<own Base node/sequencer> CONFIRM_BROADCAST=YES PRIVATE_KEY=... bash submit.sh`; Base has no public P2P mempool.
- Rollback/exit plan: Single EOA call, no approvals; if it reverts no state changes beyond gas. If it succeeds, sender holds extra 0.0001 ETH; exit is simply holding ETH (already canonical). No multi-step broadcast to roll back.

## 10. Verdict and reasoning

**NO-GO / `no_go`**. Decisive verified blockers:
1. **Value < $5**: live router balance 0.0001 ETH = **$0.154201 gross** at ETH $1,542.014; after target gas ($0.003543) and modeled Across roundtrip ($0.017668), **all-in net $0.132990** (marginal $0.150659 if Base gas prefunded). Profit alone is below Across `AMOUNT_TOO_LOW`/minDeposit (0.000323788 ETH / 0.50 USDC), so roundtrip funding is required.
2. **No loop / no time accrual**: static one-shot balance; drain sets it to 0; no permissionless stream to accumulate ≥$5; would need router balance ≥ ~0.00324 ETH (~32.4× current).
3. **All siblings either zero or proven unreachable**: 38 Base + 28 Ethereum routers scanned; old Base routers holding 0.0806 ETH reject pre-existing-balance refund in fork negative control; ETH latest router 0 ETH. Old-gen Avalanche 1.11 AVAX is not re-forked (UNVERIFIED) but same old-gen family dossier-tested non-refundable and excluded; it is not the assigned Base target and does not change the Base verdict.

What would flip the verdict: Base router (or any new-gen router) holding ≥ ~0.0035 ETH (about 35× current) so gross ≥ ~$5 after gas/bridge, or a second independent new-gen router with ≥ ~$5 live balance. Confidence HIGH for NO-GO: core code/state/fork proof complete and margin to threshold is >30×. No broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/fresh_state.json` — Base pin 77020876 header/code/balance/keccak, pool prices, gas price, Base GasPriceOracle l1BaseFee/blobBaseFee, ETH comparison pin 26740104 router states.
- `evidence/rpc_raw_base_eth.json` — raw JSON-RPC request/response pairs for fresh Base/ETH reads.
- `evidence/sibling_scan.json` — 38 Base + 28 Ethereum Naos routers with balances/code sizes; AVAX/ABS extra reads.
- `evidence/lender_liquidity.json` — Balancer/Morpho/Uniswap/Aave Base reads at pin (flashloan checks).
- `evidence/bridge_quotes.json` — live Across quotes incl. minimum/AMOUNT_TOO_LOW cases and Relay fallback.
- `evidence/calculations.json` — exact math: gross $0.154201, gas $0.003543, bridge $0.017668, net $0.132990 / prefunded $0.150659, min capital $0.50.
- `evidence/fork_test.log` + `evidence/NaosFork.t.sol` — fresh-pin fork proof and negative controls.
- `evidence/broadcast_dryrun.log` — `bash run.sh` dry-run output (gasLimit 218,744; amount 0.000002296812 ETH).
- **UNVERIFIED**: old-gen Avalanche router `0xa3a500…` (1.110162933 AVAX) and ABS `0xa3a500…` (297 gwei) were not fork-tested on their chains in this wave (no local Avalanche/ABS archive fork run); dossier reports the same old-gen `0x0f27c5c1` flow does not refund pre-existing balance, and Base lineage fork confirms. Robinhood dust router not bridged/checked; dust 1e13 wei. Bridge fill is quote-based (live Across API) not an actual fill. No broadcast/sign/transfer was performed.
