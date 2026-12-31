# EX-167 — Life DAO stale RFV redemption — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:38:37Z (Avalanche C-Chain block 104005344, hash `0xbdcb3bc73e3400e0d149659bb9e31774ffbc2e7e179b369e401b91c11f4459dd`)
**Dossier:** `extractables/executable_now/EX-167-life-dao-stale-rfv-redemption.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The old `LifeRedistribution` contract `0x921E40DbFdA4B3C7339f6F7D197e2C021160eC8b` still has a
permissionless `swap(uint256)` that pays a static `RFV=558` for LF (≈$5.58/LF) against only
**195,145 raw USDC.e (0.195145 USDC.e)** residual balance. Any unprivileged EOA can buy
34,972,401 raw LF (0.034972401 LF) for 2,871,635,267,887,521 wei MIM (0.002871635 MIM), approve,
and call `swap`; fork-tested at pinned block 103874586 (4/4 PASS) and fresh state at 104005344 is
byte-for-byte identical. The bug is real, **but the money is dust**: gross USDC.e value
**$0.195106**, MIM cost **$0.000045**, 4-EOA-tx gas 354,118 gas at 20 gwei = 0.00708236 AVAX
**$0.04167**, leaving **single-chain net now $0.15339** (max; $0.14692 after swapping to native
USDC) — far below the $5 threshold. Cross-chain from the ETH treasury is decisively negative:
Avalanche Bridge inbound WETH minimum fee **$3**, outbound USDC.e minimum fee **$12**; all-in
round-trip **-$14.878**, realizable value to ETH treasury **$0**. One-shot, not loopable; flashloan
unnecessary (MIM principal $0.000045; Balancer Vault MIM balance 0). **NO-GO** on economics and
bridge minimums.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Life DAO on Avalanche C-Chain (chain ID 43114, native gas AVAX). Fresh pin
  **104,005,344**, hash `0xbdcb3bc73e3400e0d149659bb9e31774ffbc2e7e179b369e401b91c11f4459dd`,
  timestamp `1798144717` (2026-12-24T20:38:37Z), baseFee `20,000,000,000 wei` (20 gwei),
  gasLimit 80,000,000. Dossier pin **103,874,586**, hash
  `0xb25546f80b7ff5d6aafded44009706e7084ef960c92b25695cfa36b76d6d0b1b`, timestamp `1798016233`
  (2026-12-23T08:57:13Z).
- **Deployed code:** `LifeRedistribution` old `0x921E...0eC8b` runtime **2,915 bytes**, keccak
  `0xb15945dc1a52e65bcdeddf60662673f0927a13d1277495206f1b8aeaf233df7e`; LF `0x5684...c2bE8`
  5,132 bytes `0x449f8db1...`; USDC.e `0xA7D7...C664` 12,716 bytes `0x4ad56fbb...`; MIM
  `0x1309...C18D` 10,660 bytes `0x3e0d639a...`; pair `0xd7cD...2e02` 8,945 bytes
  `0x6a0d58c2...`; nLF `0x9D00...2a0a6` 4,916 bytes `0x16bd723f...`; V2 redistribution
  `0xC432...2552` 4,716 bytes `0x47bdfa11...` (`evidence/codehashes.json`).
- **Bug path (verified source, `evidence/LifeRedistribution.source.sol`, lines 190–208):**
  `swap(uint256 _amount)` checks `_amount <= LF.balanceOf(msg.sender)`, `_amount > 0`, allowance
  >= `_amount`; pulls LF via `transferFrom(msg.sender, address(this), _amount)`; computes
  `value = _amount * RFV / 100000`; requires `value <= USDC.balanceOf(address(this))`; sends
  `USDC.transfer(msg.sender, value)`. No caller/role/oracle/freshness check. LF has 9 decimals,
  USDC.e has 6; `RFV=558` (two decimals) means **$5.58/LF** (`558/100000 * 1000`).
- **Live state at fresh pin 104005344 (`evidence/avax_live_state.json`):**
  - `RFV() = 558`; `USDC.e.balanceOf(0x921E...) = 195,145` (0.195145 USDC.e); owner
    `0xf64355ccb38874dbdaae3d604d306a8ba2c8388a`.
  - LF `totalSupply = 911,239,115,530,334` raw (911,239.115530334 LF); LF balance of
    redistribution = `670,729,756,522,482` raw (670,729.756522482 LF); decimals 9; LF `vault()` =
    `0x1E63a2eB2827db56d3CB1e1FF17ef1040B2d3D3f`; LF owner = `0xf643...`.
  - TraderJoe MIM/LF pair `0xd7cDC2e47aB29a6b651704e39374Bb9857F02e02`: token0 MIM, token1 LF;
    reserves **59,154,789,061,850,475,393 wei MIM (59.154789 MIM)** / **722,623,268,153 raw LF
    (722.623268 LF)**; timestamp 1,795,759,158; pair totalSupply `3,883,211,191,961,562`.
  - V2 sibling `LifeRedistribution` `0xC432...2552`: USDC.e balance **694,063,706,358 raw
    (694,063.706358 USDC.e)**; nLF `0x9D000eA13463cC21a59775FBA4C92d7e02e2a0a6` totalSupply
    **132,898,100,000,000 raw (132,898.1 nLF)**, decimals 9, owner `0xf643...`.
  - TraderJoe factory getPair at pin: LF/MIM = `0xd7cD...2e02`; LF/USDC.e =
    `0x797984e905e838e0683b0543fb98a53961d80316` (reserves **133,267 raw LF / 22 raw USDC.e** —
    dust); **nLF/MIM = 0x0, nLF/USDC.e = 0x0, nLF/WAVAX = 0x0** (no DEX liquidity).
  - USDC.e exit depth: USDC.e/native USDC pair `0x2a8a315e82f85d1f0658c5d66a452bbdd9356783`
    reserves 240,454.247424 USDC.e / 240,016.085846 native USDC; USDC.e/WAVAX pair
    `0xa389f9430876455c36478deea9769b7ca4e3ddb1` reserves 169,103.963433 USDC.e / 29,592.8036
    WAVAX (`evidence/exit_liquidity_pin.json`).
- **Fork reproduction (`broadcast/test/LifeDaoDrain.t.sol`, `evidence/fork_test_pin_103874586.log`,
  4/4 PASS):** at pin 103874586 (deployed code/state, archive RPC), `_plan()` computes
  `lfOut=34,972,401`, `mimIn=2,871,635,267,887,521`; the test executes MIM transfer → `pair.swap(0,
  lfOut, attacker, "")` → `LF.approve(REDIST, lfOut)` → `REDIST.swap(lfOut)` as an unprivileged
  actor, receives **195,145 USDC.e**, spends **2,871,635,267,887,521 wei MIM**, leaves
  redistribution USDC.e = 0 and attacker LF = 0. Negative controls: over-drain `swap` reverts
  `"Please wait or contact Life DAO team"`; after full drain a second `swap(1 wei LF)` computes
  `value=0`, pays 0, no loop profit. Measured `sequence_call_gas=270,118` (all 4 calls in one test
  context; `swap` call alone 88,806); adding 4 × 21,000 intrinsic = **354,118 gas** for 4 EOA txs.
  Fork test was run at pin 103874586 because public/free archive RPCs timed out on full state at
  fresh 104005344; direct `eth_call` reads at fresh 104005344 match pin exactly on every value.

### Difference table (dossier vs live)

| Item | Dossier (pin 103874586) | Live (fresh 104005344 / pin) | Difference |
|---|---:|---:|---|
| `USDC.e.balanceOf(0x921E)` | 195,145 | **195,145** (both pins) | unchanged |
| `RFV()` | 558 | **558** | unchanged |
| LF total supply / redist LF balance | 911,239.115530334 / 670,729.756522482 | identical | unchanged |
| MIM/LF reserves | 59.154789 MIM / 722.623268 LF | identical | unchanged |
| `lfMax` / `mimIn` | 34,972,401 / 2,871,635,267,887,521 | identical (fork + math) | exact match |
| V2 USDC.e balance / nLF supply | 694,063.706358 / 132,898.1 | identical | unchanged; no nLF pairs live |
| Dossier net in-tx (281,331 gas) | ≈$0.16245 at AVAX $5.8026 | 4-tx EOA 354,118 gas at 20 gwei, AVAX $5.883878 = $0.04167 gas → **$0.15339** single-chain net | Dossier counted only helper `attack()` 281k gas and omitted 4×21k intrinsic / separate helper deployment; live net $0.1534 vs $0.162 (Δ$0.0086); still dust |
| Cross-chain | "No flash loan needed; capital lockup 0.00287 MIM" | inbound Avalanche Bridge min $3 + L1 gas $0.0316; outbound USDC.e min $12; treasury round-trip **-$14.878** | Dossier did not price ETH-treasury funding/repatriation from Ethereum |

Dossier was materially accurate on the exploit and live balances. Corrections: (1) its quoted net
~$0.162 is the helper-call gas-only number; full path from a fresh EOA is **$0.15339** (or ~$0.067
if using the helper deployment from its test, 1,090,617 gas × 20 gwei = 0.02181234 AVAX $0.1283);
(2) cross-chain treasury economics are decisively negative; (3) V2 nLF mechanism detail is from
dossier's Snowtrace verified source (Etherscan V2 returned unverified at check), but live no-DEX/
owner balances are independently verified (UNVERIFIED exact V2 code gate only, not needed for
NO-GO).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche C-Chain:** primary **Avalanche Bridge** (official support docs fetched
  2026-12-24): Ethereum contract `0x8EB8a3b98659Cce290402893d0123abb75E3ab28` → Avalanche C-Chain
  bridge `0xEb1bB70123B2f43419d070d7fDE5618971cc2F8f`. ETH arrives as **WETH.e**
  `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`, not native AVAX. Published fee: **$3 flat for
  WETH from Ethereum to Avalanche** (other tokens 0.025%, min $3, max $250); time ~**20 min**
  (96 Ethereum confirmations). Ethereum L1 gas at block 26702590 baseFee 0.342 gwei, ~60k gas
  ≈0.0000205 ETH ≈ **$0.0316** (current gas 0.12–0.74 gwei observed). Then swap a small WETH.e
  slice to AVAX (gas token) and to MIM on TraderJoe (deep WETH.e/AVAX liquidity); need
  0.0056 AVAX gas = $0.033 and 0.00287 MIM = $0.000045. Minimum practical inbound funding:
  ≥**$3.07** (of which $3.00 is non-recoverable bridge fee). Fallback: CEX AVAX withdrawal
  (withdrawal fee >$0.16), Relay/Li.fi/Stargate (live quotes rate-limited/unauthorized without API
  key — **UNVERIFIED**; Across API rejects USDC.e as unsupported origin token).
- **Avalanche → Ethereum (repatriation):** profit asset is USDC.e (legacy bridged USDC). Aave
  Bridge FAQ: USDC.e offboard from Avalanche to Ethereum remains enabled; Avalanche → Ethereum fee
  **0.1%, minimum $12, maximum $1,000** (WETH offboard $20 minimum). 0.195145 USDC.e is **61×
  below the $12 minimum**; cannot be economically bridged. Swap to native USDC on TraderJoe
  USDC.e/native-USDC pair `0x2a8a...` (reserves ~$240k each side; 0.3% fee = $0.000585 + ~$0.006
  gas) still leaves $0.1946 native USDC, below CCTP/bridge practical minimums/fees; CEX deposit
  minimums/withdrawal fees also exceed it. **Net repatriated value to ETH treasury = $0.00**
  (best single-chain liquidation $0.14692 after USDC.e→USDC swap).
- **Gas-token acquisition:** AVAX must be obtained on Avalanche (swap WETH.e→AVAX on TraderJoe or
  CEX); bridged ETH alone does not pay gas. MIM acquisition via TraderJoe or bridge/swap.
- **All-in treasury result:** single-chain net $0.15339 − $3.00 inbound fee − $0.03155 Ethereum L1
  gas − $12.00 outbound minimum = **-$14.878** round-trip. Even holding unrepatriated USDC.e on
  Avalanche after treasury funding loses **-$2.878**. Realizable to ETH treasury **$0**.
- **Minimum capital:** on Avalanche, MIM principal $0.000045 + gas $0.04167 = **$0.04172**;
  from Ethereum treasury, **$3.0733** initial (includes $3 fee + L1 gas + on-chain). Both < $500.

## 3. Private mempool / front-running

- **Avalanche C-Chain:** EVM chain with validator tx pools; **no standard Flashbots Protect/MEV
  Blocker/bloXroute private relay** configured for C-Chain. The broadcast script sends 4 sequential
  EOA txs (or can be wrapped in an atomic helper contract). Public submission lets a copycat or
  validator observe the LF buy/approval and call `LifeRedistribution.swap` first to take the same
  0.195145 USDC.e; race prize is only $0.195, so rational MEV is unlikely but non-zero.
- **Mitigation:** atomic helper contract (`LifeDaoDrain`-style) combines buy+approve+swap in one
  tx, but deployment ~0.6–0.8M gas (~$0.08–$0.10) halves net to ~$0.067; or submit via private/own
  Avalanche RPC node. For dust economics, neither is worth defending; NO-GO.
- **Copycat analysis:** same residual is visible to anyone reading chain state; a watcher can
  precompute the same 34,972,401 LF trade and drain in 4 txs or one helper tx. Since the prize is
  fixed 0.195145 USDC.e and one-shot, first executor wins.

## 4. Flashloan feasibility

| Hypothesis | Test / exact numbers | Result |
|---|---|---|
| Atomic flashloan of required asset (MIM) | Required MIM = **0.002871635267887521 MIM = $0.00004527**; gas $0.04167. Balancer V2 Vault `0xBA12...F2C8` exists on Avalanche (24,512-byte code) but `MIM.balanceOf(BalancerVault)` = **0 wei** (zero liquidity). Aave V3 Pool `0x794a...814aD` (2,400 bytes) exists; data provider `0x69FA...0654` returned aToken=0/variableDebt=0 for MIM (no active MIM reserve at pin). | **Unnecessary** — principal $0.000045 dust; no MIM lender liquidity at Balancer/Aave at pin; even zero-fee flashloan cannot change <$5 result. |
| Acquisition-only flashloan | Borrower would still need MIM/AVAX gas and repayment from USDC.e; gross USDC.e only $0.1951, MIM repay $0.000045, gas $0.0417, no cross-chain exit. | Not needed; cannot add value. |
| LP/receipt/PT token flash swap | MIM/LF pair holds **722.623268 LF / 59.154789 MIM**; UniV2 flash swap can borrow LF (`pair.swap(0, lfOut, cb)`) and repay MIM: owed = ceil(mimIn*1000/997) = **2,880,275,? wei MIM** (~0.00288028 MIM), extra 0.3% fee ≈ **$0.00000014**; callback redeems LF for 0.195145 USDC.e, then swap a sliver of USDC.e→MIM to repay via a MIM/USDC pair. Feasible in principle but requires callback/helper and MIM market swap; fee adds ~$0.00000014. | Not useful / not necessary; direct MIM capital is $0.000045; flash swap cannot lift <$5. |
| Flashloan + collateralized loop | No lending market accepts LF as collateral (only old LP; LF/USDC pair has 22 raw USDC.e = $0.000022 dust); no oracle/loop. | Not applicable; loopable=false. |
| Cross-chain / non-atomic variant | ETH treasury → Avalanche uses Avalanche Bridge min $3 fee, ~20 min, arrives WETH.e (swap to AVAX/MIM); not atomic with redemption; direct on-chain capital already $0.0417. | Non-atomic and uneconomic; not used. |
| **Final determination** | **unnecessary** — capital is dust ($0.04172 all-in on Avalanche; MIM principal $0.000045); Balancer MIM liquidity 0, Aave MIM reserve inactive; pair flash swap possible but adds fee with no benefit; `flashloan_feasible=false`, `flashloan_fee_usd=0`. | |

## 5. Minimum capital and loopability

- **On Avalanche (already funded):** MIM principal **$0.000045** + gas 354,118 gas × 20 gwei =
  0.00708236 AVAX × $5.883878 = **$0.04167** = **$0.04172** total; fits **$500** with huge margin.
- **From Ethereum treasury:** inbound Avalanche Bridge **$3.00 minimum fee** + Ethereum L1 gas
  ~$0.03155 + on-chain $0.04172 = **$3.0733** initial capital; still <$500, but $3 fee is lost and
  outbound repatriation minimum $12 loses far more. Budget is not the constraint; economics is.
- **Loopability:** **No** (`loopable=false`, `loops=0`). After one full redemption USDC.e balance
  = 0, redistribution LF balance increases by the input LF, and any second redemption with 1 wei
  LF computes `value = floor(1*558/100000) = 0` and pays 0 (negative control PASS). Maximum
  extractable across all reachable residual = 0.195145 USDC.e one-shot; no repeated loops.

## 6. Maximum profit and siblings

- **Single-chain maximum (live now):** gross USDC.e value $0.1951059 − MIM $0.0000453 − gas
  $0.0416717 = **$0.1533889** (`max_profit_usd`). After swapping USDC.e → native USDC on TraderJoe
  (0.3% fee $0.0005853 + ~$0.005884 gas) = **$0.14692**. Optionally claim/withdraw to ETH/Snowtrace
  chain etc. still no economical bridge.
- **Expected net from ETH treasury now:** **-$14.878** round-trip (or -$2.878 if holding
  unrepatriated); realizable value to ETH treasury **$0.00**. (`expected_profit_now_usd=-14.878`.)
- **Sibling table:**

| Target | Chain / address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---:|---:|---|
| Old LifeRedistribution (target) | Avalanche `0x921E...0eC8b` | 0.195145 USDC.e + 670,729.76 LF | **$0.15339** single-chain net now; $0 treasury | live permissionless; fork PASS at pin; fresh identical |
| LifeRedistribution V2 | Avalanche `0xC432...2552` | **694,063.706358 USDC.e** ($694k) + nLF | **$0 unprivileged** | requires nLF; nLF supply 132,898.1, owner EOA `0xf643...`, no nLF/MIM, nLF/USDC, nLF/WAVAX pairs (getPair=0); no DEX liquidity; exact V2 swap gate UNVERIFIED via Etherscan (dossier cites Snowtrace verified owner-only nLF mint) |
| nLF token | Avalanche `0x9D00...2a0a6` | 132,898.1 nLF supply, owner `0xf643...` | $0 | no DEX pairs; owner-only mint per dossier; live owner verified |
| LF/MIM pair | Avalanche `0xd7cD...2e02` | 59.154789 MIM / 722.623268 LF ≈ $1.38 | acquisition venue only | deep enough for 0.035 LF; only small MIM input needed |
| LF/USDC.e pair | Avalanche `0x7979...0316` | 133,267 raw LF / 22 raw USDC.e ($0.000022) | $0 | dust liquidity, no exit |
| TimeTreasury / TimeStaking / legacy family | Avalanche `0x1E63...`, `0x3c09...` etc. | dossier: 3.3 WAVAX + 0.904 MIM + 4.44M tLF; 114,584.487 LF staked | $0 unprivileged | manager-only spenders; 1:1 public stake/unstake not extraction; first-gen dead supply 0 (dossier lineage; not individually fork-tested, UNVERIFIED details) |

- **What caps total:** residual USDC.e 195,145 raw units fixed; no other reachable stale redemption
  contract; V2 cannot be reached without nLF; LF/MIM pool liquidity not the cap (needed 0.035 LF of
  722.6 LF).
- **Duplicate check:** `pocs/INDEX.csv` EX-167 only; no other EX report/dossier mentions Life DAO
  (`evidence/prior_overlap_check.txt`).

## 7. Timing, locks and maturity

- **Gate:** none; `swap(uint256)` is public and immediately callable at any block while USDC.e
  balance > 0 and RFV=558. No epoch/oracle/keeper/victim. Next gate = now; can be executed in one
  block (or 4 sequential txs / atomic helper).
- **Locks/maturity:** no lock; `maturity_days=0`. Approval+swap can be same tx via helper or
  sequential EOA txs.
- **Risk of pre-emption:** owner EOA `0xf643...` can at any time call `setRfv(0)` or
  `transfer(owner, USDC.balanceOf(this), USDC)` to sweep the 0.195145 USDC.e; residual has already
  sat since 2022 (contract verified 2022-02-16); still live at fresh pin but can vanish if owner
  acts. Also any copycat can execute the same sequence.
- **Calendar:** T0 now (block 104005344) → optionally fund small AVAX/MIM on Avalanche (skip
  treasury due $3 fee) → buy 34,972,401 LF for 2,871,635,267,887,521 wei MIM → approve → call
  `swap(34972401)` → receive 195,145 USDC.e → optionally swap to native USDC ($0.14692) → bridge
  to Ethereum uneconomic ($12 min) / do not bridge. No maturity date; expected lifetime of
  residual = until owner sweep or another actor drains.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `LifeRedistribution.swap` permissionless and verified source; USDC.e/LF standard; no pause | L | L | Source/codehash live; fork-pass at pin; exact rounding drain 195,145 verified | Low; contract could have unknown bug? Simple 15-line swap source verified |
| Market: USDC.e depeg / LF pair thin; MIM/LF only 59.15 MIM/722.6 LF; needed 0.035 LF/0.00287 MIM negligible | L | L | Amount tiny; USDC.e exit pairs ~$240k/$174k depth; 0.3% swap optional | Low |
| Execution: 4 sequential EOA txs non-atomic; MIM could sit in pair between steps; baseFee 20 gwei; public RPC timeout on historical fork | M | L | Run in one forge broadcast or atomic helper; preflight/abort checks; tiny capital | Loss bounded $0.0417 on-chain; MIM excess risk if split |
| MEV/front-running: copycat/validator sees LF buy or swap, drains residual first; no standard private relay on C-Chain | M | H (relative to $0.15) | Atomic helper or private RPC; prize only $0.195 so unlikely | If front-run, lose gas ~$0.04; no principal loss if checks |
| Bridge: Avalanche Bridge $3 min inbound / $12 min outbound USDC.e; third-party quotes unverified; 20 min inbound | H | H | Do not bridge for <$5; keep on Avalanche or skip; CEX fallback not economic | **Decisive**; treasury round-trip -$14.878 |
| Regulatory/legal: permissionless redemption from old protocol, no KYC/allowlist; small amount; no securities/marketplace issue | L | L | Direct contract call; no interaction with sanctioned entities identified | Low |
| Counterparty/admin: owner EOA `0xf643...` can sweep USDC.e or setRfv(0); Avalanche validators; nLF owner | M | L | Execute now before owner acts; dust exposure; residual has survived years | Residual could disappear at any time; bounded $0.195 |
| Token behavior: LF standard ERC20 9 dec; USDC.e 6 dec legacy bridged (CCTP no new USDC.e onboards, but offboard still enabled); MIM standard | L | L | Verified decimals/balances/live pair; value at $0.9998 | USDC.e offboard minimum $12 blocks repatriation |

- **Worst-case loss:** on Avalanche path, all-in capital **$0.04172** (MIM $0.000045 + gas
  $0.04167); if MIM sent to pair and later steps fail, at most MIM $0.000045 + gas lost; no helper
  custody. From ETH treasury, initial **$3.0733** capital at risk (mostly the $3 Avax Bridge fee
  lost; remainder WETH.e/AVAX/MIM can be recovered partly); if attempting outbound $12 minimum
  wasted, loss ~$15. None approaches $500; no locked principal beyond dust.

## 9. Execution package

- `broadcast/README.md` — addresses, commands, expected output, preflight/abort, private-mempool
  route, rollback/exit plan.
- `broadcast/script/LifeDaoDrain.s.sol` — `simulate()` (default dry-run fork simulation with a
  cheat-funded actor; no key/broadcast) and guarded `run()` requiring `CONFIRM_BROADCAST=YES`,
  `PRIVATE_KEY` env, chainid 43114; executes 4 EOA calls via `vm.startBroadcast(pk)`.
- `broadcast/test/LifeDaoDrain.t.sol` — 4 fork tests at pin 103874586: live state + V2/nLF sibling
  assertions, exact exploit, over-drain revert, post-drain second-redemption pays 0.
- `broadcast/unsigned_tx.json` — 4 signed-less calldata templates (MIM transfer → pair swap → LF
  approve → redistribution swap); no keys/signatures.
- `broadcast/run.sh`, `broadcast/submit.sh` — default dry-run; broadcast refused unless
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env present. `broadcast/foundry.toml` + vendored
  `broadcast/lib/forge-std/` (not listed in verdict files).
- Commands (from `broadcast/`):

```bash
RPC_URL="<Avalanche archive RPC>" ./run.sh --dry-run
RPC_URL="<Avalanche archive RPC>" PIN_BLOCK=103874586 forge test -vv
# broadcast (NO-GO; audit only): CONFIRM_BROADCAST=YES PRIVATE_KEY=... RPC_URL=... ./run.sh --broadcast
```

- Expected output at pin/fresh state: `usdc_redist_balance_base6 195145`, `rfv 558`,
  `lf_out_base9 34972401`, `mim_in_wei 2871635267887521`, `mim_spent_wei 2871635267887521`,
  `usdc_received_base6 195145`, `usdc_redist_remaining 0`.
- Preflight checks in script: chainid 43114, `RFV>0`, USDC.e balance>0, pair LF reserve >
  `lfOut`, `MIM.balanceOf(actor) >= mimIn`; refuses if `CONFIRM_BROADCAST != YES` (log
  `evidence/broadcast_guard_refusal.log`).
- Private-mempool submission: no standard private relay; submit directly via RPC or atomic helper;
  public mempool copycat risk is bounded to dust.
- Rollback/exit plan: if step 1 lands alone, MIM is excess in the pair (can be skimmed by anyone;
  avoid splitting steps / use one broadcast run or helper); after step 2 LF is in EOA and can be
  approved/redeemed later; after step 4 USDC.e in EOA can be swapped to native USDC but not
  economically bridged. No helper custody/allowance beyond LF approval to redistribution.

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** Exploit is real, deterministic, permissionless and fork-proven at
  pin 103874586 with fresh live state identical at 104005344: drains exactly 195,145 raw USDC.e
  (0.195145 USDC.e) for 2,871,635,267,887,521 wei MIM (0.002871635 MIM) + gas. Single-chain net now
  **$0.15339** (max; $0.14692 after native-USDC swap) is **~33× below the $5 threshold**; one-shot
  (second redemption pays 0); no loop. From ETH treasury, all-in roundtrip net **-$14.878** due
  Avalanche Bridge $3 inbound minimum and $12 USDC.e outbound minimum; realizable value to treasury
  **$0**. Minimum capital on Avalanche $0.04172 (fits $500); from treasury $3.0733; not capital-
  gated. Flashloan unnecessary (MIM principal $0.000045; Balancer MIM liquidity 0).
- **Decisive blockers:** (1) profit < $5 after all costs even on best-case single-chain path
  ($0.15339); (2) cross-chain funding/repatriation minimums ($3/$12) make ETH-treasury execution
  -$14.88 and leave $0 realizable; (3) fixed one-shot 0.195145 USDC.e residual, no loop; (4) owner
  can sweep/setRfv(0) at any time; (5) V2 694k USDC.e sibling not unprivileged-extractable (nLF no
  DEX liquidity, owner-only mint).
- **What would flip NO-GO → GO (`executable_within_budget`):** residual/profit of at least ~$5.2
  in this or bundled reachable Life DAO/other Avalanche stale redemption contracts, and a bridge/
  exit route with total roundtrip cost < profit (e.g., direct Avalanche→Ethereum route with <$0.05
  fee or already-held AVAX + profitable size), or a permissionless way to acquire/sell nLF to
  unlock the V2 $694k pool (currently no pair/liquidity and owner-only mint). None holds live.

## 11. Evidence index

- `evidence/avax_live_state.json` — raw RPC reads at fresh 104005344 (public node) and pin
  103874586 (archive): block headers, code sizes, USDC.e balances, RFV, LF supply/vault/owner,
  pair reserves, nLF supply/owner, getPair checks (note: WAVAX getPair entries in this file used a
  wrong WAVAX literal and are superseded by `exit_liquidity_pin.json` + fork test with canonical
  `0xB31f...66c7`).
- `evidence/avax_block_104005344.json`, `avax_block_103874586.json` — raw block headers.
- `evidence/exit_liquidity_pin.json` — LF/USDC.e, LF/MIM, USDC.e/USDC native, USDC.e/WAVAX pairs
  and nLF pairs at pin 103874586 with canonical WAVAX.
- `evidence/aave_lender_check.json` — Aave V3 Avalanche pool/data provider/Balancer Vault checks
  (Balancer MIM balance 0; MIM total supply; Aave MIM reserve tokens return 0 aToken/variableDebt).
- `evidence/codehashes.json` — runtime sizes + keccak at pin 103874586.
- `evidence/LifeRedistribution.source.sol`, `evidence/source_metadata.json` — Etherscan V2 verified
  source (chainid 43114) for `0x921E...` and compiled metadata.
- `evidence/defillama_prices.json` — ETH $1536.95, AVAX $5.883878, MIM $0.015766, USDC $0.99979965.
- `evidence/fork_test_pin_103874586.log` — 4/4 passing fork tests at pin 103874586.
- `evidence/broadcast_dryrun_simulate.log`, `evidence/broadcast_guard_refusal.log`.
- `evidence/calculations.json` — exact economics/gas/bridge arithmetic.
- `evidence/mempool_and_bridge_notes.md`, `evidence/prior_overlap_check.txt`.
- `verdict.json`, `REPORT.md`; authored broadcast files listed in `verdict.json.files`.
- **UNVERIFIED:** live Avalanche Bridge UI quote (fee schedule from official support FAQ; UI quote
  not fetched); Relay/Li.fi/Stargate alternative quotes (rate-limited/unauthorized without API key);
  Across API does not support USDC.e origin; V2 LifeRedistribution exact source gate (Etherscan V2
  returned unverified; dossier cites Snowtrace verified owner-only nLF mint) — live no-pair/owner/
  balances verified; fresh-block full fork test at 104005344 not run due public archive RPC timeout
  (fresh eth_call state equality and pin fork test substitute); TimeTreasury/TimeStaking details
  from dossier lineage not individually re-derived.
