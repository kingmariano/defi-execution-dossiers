# EX-304 — CatsApes MasterChef (unfunded 31-day interest) — Kava

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** `2026-12-30T02:26:40Z` / Kava block `24178219` (hash `0xd551e25ea64b861042b53f444b6111705c160608139099f207a4709c66d437d8`; earlier full pool scan block `24178003`, hash `0x15885a246a06392cc031744c035ae8ce088811bd0b01f9bd0e911b80f5c1097c`, timestamp `2026-12-30T02:06:09Z`)
**Dossier:** `extractables/conditional/EX-304-catsapes-interest-insolvency.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The accounting bug is **real and re-proven on the live deployed bytecode** at Kava block 24178219: a 1-micro-USDC seed matures after 31 days (`harvestInterval = 2,678,400 s`), after which a same-transaction `deposit(2, A)` + `deposit(2, 0)` + `withdraw(2, A+1)` harvests 31 days of retroactive interest on `A+1` and drains the entire 95.183183-unit pool-2 balance (`A = 14,621.072657`, pending `95,183,183` units). A flash swap of `A` from Equilibre pair `0x7a08…31d1` (16,422.81 units live) is **fork-proven** and leaves 51.319966 units (net gain 51.319965 over the seed).
- **Fatal economic error in the dossier:** the pool token `0xfA93…A40f` is **Multichain-bridged USDC (MultiUSDC)**, not $1 USDC. Multichain ceased operations in July 2023; this token (owner = Multichain router `0x639A…2c5C`, same owner/code as MultiDAI and MultiUSDT) trades at **~$0.0185/unit** on the only live Kava pools. Kava Lend sets MultiUSDC borrow cap 0 / LTV 0; it cannot be used as $1 collateral.
- **Realizable value:** 95.183183 MultiUSDC × $0.01859 upper-bound pool price = **$1.77 gross** if principal is free; the flash path (needed because no capital is pre-supplied) nets **$1.41 upper bound** after the 0.3% flash fee and the optimal MultiDAI/MultiUSDC pool arbitrage, before any bridge cost (concrete WKAVA route = $1.33). Even the dossier's nominal $95.18 was **overstated ~54–68×**; actual max is **< $2.23**. **NO-GO: profit < $5 decisively.**
- **Minimum capital:** with flash swap, dust seed + Kava gas (~$0.0001 on-chain; bridge fixed fee unquoted). 31-day seed maturity is a timing gate, not a capital lock; maturity from this pin would be **2027-01-30T02:26:40Z**.
- Live state is **unchanged** from the dossier except the block/timestamp: MC USDC 95,183,183 units, DAI 1.008632 DAI, USDT 1.552397 USDT, WKAVA 0, `tokenPerBlock=0`, `totalLockedUpRewards=64,815,030`, owner `0x0071…C013`, runtime keccak `0xc965…a802` (live code length 9,141 bytes vs dossier's 9,142 — off-by-one bookkeeping only).

## 1. Dossier re-derivation against live state

### Identity and code

- Chain: Kava EVM, chain id **2222**.
- MasterChef `0x85602B00C9bd973B1Afb66EC140A62480CF812d3`: `eth_getCode` at block 24178219 = **9,141 bytes**, keccak **`0xc9657bd58af8fba5c3419c7f3d663968e67ddfcb68041a781b0281651c94a802`** (exact match to dossier). Sourcify runtimeMatch=match (`MasterChef.sol`, solc 0.6.2, optimizer 200, istanbul). The dossier's "runtime 9142 bytes" is an off-by-one from hex-string bookkeeping; existing equivalence log confirms executable code 9,088 bytes byte-for-byte equal, exec keccak `0xa17f…a40e`; fresh rerun reproduced identical result (`evidence/source_equivalence.log`, `evidence/source_note.txt`).
- Owner = `0x0071784AC248F5f4E11C0D258b693D5bAcDbC013`, no proxy/upgrade path, no pause. Pool params at pin: 4 pools, all `allocPoint=100`, `harvestInterval=2,678,400`, `depositFeeBP=0`, `interestRate=8`; `tokenPerBlock=0`; `totalAllocPoint=400`; `startBlock=4,463,514`.
- Pool balances at fresh pin 24178219: pool0 WKAVA **0**; pool1 MultiDAI **1,008,632,007,521,851,693** raw (1.008632 DAI); pool2 MultiUSDC **95,183,183** units (95.183183); pool3 MultiUSDT **1,552,397** units (1.552397); `totalLockedUpRewards = 64,815,030`.
- Existing users in pool 2 (fresh): `0x07B8…91E8` amount 88,000,000, rewardLockedUp 64,815,030, nextHarvestUntil 1,685,031,666, lastInterestPaidTimestamp 1,684,954,551; `0x2B18…eC53` amount 7,183,183, nextHarvestUntil 1,693,199,377, lastInterestPaidTimestamp 1,690,520,977. Total recorded principal 95,183,183 plus locked reward 64,815,030 already exceeds the 95,183,183 balance.

### Live bug path (deployed code)

- `deposit(_pid, _amount)` calls `payOrLockupPendingToken(_pid)` **before** adding `_amount` to `user.amount` (lines in verified `MasterChef.sol`; `getAccInterest` uses `passedDays = (block.timestamp - user.lastInterestPaidTimestamp)/86400`, `perDayInterest = interestRate*1000/365 = 21`, `pending = passedDays * 21 * user.amount / 1000 / 100`).
- At `t0` seed `deposit(2,1)` sets `lastInterestPaidTimestamp = t0`, `nextHarvestUntil = t0 + 2,678,400`. At `T = t0 + 2,678,400`, seed pending = `floor(31*21*1/100000) = 0`.
  - `deposit(2, A)` at `T`: `canHarvest` true but `pending == 0 && rewardLockedUp == 0`, so the timestamp/nextHarvestUntil are **not** reset; then `user.amount = A + 1`.
  - `deposit(2, 0)` in the same block: `pending = floor(31*21*(A+1)/100000)`; paid out of the contract's own lpToken balance (other users' principal), timestamp reset.
  - `withdraw(2, A+1)` returns principal + seed; contract balance left 0.
- Exact full-drain choice: `ceil(95,183,183 * 100000 / 651) = 14,621,072,658 = A+1`, so `A = 14,621,072,657` units. `pending = 95,183,183` units.
- Critical correction to dossier's timing model: because the seed harvest timestamp can be **already matured**, the large deposit and harvest/withdraw can occur in the **same block/transaction** (no 2-hour lock needed). Fresh Foundry fork test against deployed bytecode at pin 24178219: seed at `t0`, warp +2,678,400 s, deposit A, deposit 0, withdraw A+1 → **profit 95,183,183 units**, MasterChef balance 0 (`evidence/fork_exploit_fresh_pin.log`). Negative control without waiting: no profit (`no_wait_attacker_delta = 19,999,999,999` vs start 20,000,000,000, i.e., −1 seed unit locked).
- **Token identity (the decisive error):** pool2 lpToken `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f` returns name "USD Coin", symbol "USDC", decimals 6, totalSupply 5,270,064.396607, code 7,558 bytes, **owner `0x639A647fbe20b6c8ac19E48E2de44ea792c62c5C`**. DAI `0x7652…9C61` and USDT `0xB44a…663C` have the identical 7,558-byte code and same owner. All three are **Multichain-bridged anyTokens** (Multichain Kava integration, 2022). Multichain halted withdrawals 2023-07-07 and ceased operations 2023-07-14 after the ~$126M compromise; the owner/router holds 0 MultiUSDC/0 native and there is no redemption path. See `evidence/multichain_depeg_evidence.md`.

### Difference table (dossier vs live)

| Claim | Dossier | Fresh live state | Difference / verdict impact |
|---|---|---|---|
| Pin | block 24,151,087, ts 1,798,442,950 | block 24,178,219 ts `2026-12-30T02:26:40Z`; block 24,178,003 ts 1,798,596,369 | State identical, timestamp +~1.7 days |
| MC runtime | 9,142 bytes, keccak `0xc965…a802` | 9,141 bytes, keccak `0xc965…a802` | Same code hash; length bookkeeping off-by-one |
| Pool balances | USDC 95,183,183; DAI 1.008632; USDT 1.552397; WKAVA 0 | identical at pins 24178003 and 24178219 | Verified |
| Pool params | interestRate 8, harvestInterval 2,678,400, depositFee 0 | identical | Verified |
| User claims | two users listed | identical `userInfo`; claims now larger due to elapsed days | Verified |
| Token value | "USDC" = $1 ⇒ ~$95.18 profit | Multichain MultiUSDC ⇒ $0.0185/unit; max gross $1.77 (flash path ~$1.41) | **Dossier overstates realized profit ~54–68× (95.18 vs $1.41–1.77); decisive NO-GO** |
| Capital lock | 14,620 USDC locked ~2 h; "can be 1 block" | At maturity, deposit A + harvest + withdraw atomic in 1 tx; **Equilibre flash swap fork-proven** | Dossier understated atomicity; no 2h lock |
| Drain amount | A=14,620 leaves 0.006984 USDC | A=14,621,072,657 drains exact 95,183,183 (balance 0) | Minor optimization; same cap |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kava:** Kava is supported by **Axelar Satellite** (ETH USDC → axlUSDC on Kava; Squid routes via Axelar) and **Stargate** inbound (Kava destination supported; docs list Stargate/Axelar as best Kava bridges). LiFi does not list Kava (chain id 2222 absent from `/v1/chains`); Relay chains list has no Kava. Exact live Kava bridge quote is **UNVERIFIED** because keyless Squid/Relay quote endpoints require API keys and returned 4xx/rate limits during this check; fixed fee is expected ~$0.5–2 and time ~seconds–minutes. Fallback: CEX (e.g., exchange supporting KAVA/native Kava deposit via Kava IBC) or IBC to Cosmos DEX/CEX.
- **Kava → ETH:** swap realized MultiUSDC → WKAVA / LION / LINE via Kava DEX, then WKAVA → genuine USDt (`0x919C…109c`) on Kava, then bridge via Axelar Satellite/Squid (or IBC/CEX). Or swap to axlUSDC and redeem via Axelar. Exact live quote UNVERIFIED; bridge fixed fee will consume a large fraction of the ≤$1.41–$2.23 gross value.
- **Gas token:** KAVA (gas price 1 gwei at pin; ~1M gas ≈ 0.001 KAVA ≈ $0.00003). Acquire by bridging a small ETH/USDC amount via Axelar/Squid/Stargate or CEX withdrawal; minimum practical funding is likely ≥$1 due to bridge/CEX minimums.
- **Net repatriated value:** at best $1.41 (flash path) / $2.23 (free-principal upper bound) before bridge; after any realistic bridge/CEX fixed fee net is lower, possibly ~$0. **Even ignoring all bridge costs, the profit is < $5.** `bridge_route` fields in verdict.json note the route and the UNVERIFIED quote.

## 3. Private mempool / front-running

- Kava EVM has **no canonical Flashbots/MEV-Blocker relay**. Submit via a private/direct validator RPC or self-hosted node (`PRIVATE_RPC_URL`, chain id 2222), not a public RPC/mempool; the broadcast script supports `--broadcast` only with `PRIVATE_RPC_URL` and `CONFIRM_BROADCAST=YES`.
- Copycat analysis: the seed deposit is public state; anyone can also seed 1 unit and compete at maturity. The harvest transaction is atomic (flash swap → deposit A → deposit(2,0) → withdraw A+1 → repay in one tx), so a copycat must front-run the entire harvest transaction. Because value at risk is only gas + 1 micro-unit seed (plus flash fee paid from proceeds), worst-case loss is tiny (<$0.001 on-chain). If a copycat wins, the loser loses only gas/seed; no principal at risk beyond the flash swap which reverts atomically if not repaid.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (MultiUSDC):** **FEASIBLE and fork-proven.** Equilibre V2-style pair `0x7a08708E06A118F2B22C9000A990155bdEdC31d1` (USDC/axlUSDC; `token1 = MultiUSDC`) holds **16,422.809270 MultiUSDC** at pin 24178003/24178219 and exposes `swap(uint,uint,address,bytes)` selector `0x022c0d9f` (pair code 13,835 bytes, includes `getReserves`/`token0`/`token1`). Borrow `A = 14,621,072,657` units (below reserve), repay `A + 43,863,218` units (0.3% fee). Fresh fork test (pin 24178219) executed the full flash swap: pair 16,422,809,270 → 16,462,273,008; borrower ended with **51,319,966 units** (net 51,319,965 over the 1-unit seed); MasterChef balance 0 (`evidence/fork_flashswap_fresh_pin.log`). Exact repayment math in `evidence/calculations.json`; net economic value after exit ≈ **$0.95–$1.41** (still <$5).
2. **Acquisition-only flashloan:** Same as (1); the flash swap borrows only what is deposited and is repaid from the same tx's withdrawal. No separate acquisition loan needed.
3. **LP/receipt/PT token flashloan:** Not applicable — the exploit does not use LP/receipt/PT tokens; the seed is 1 micro-unit of the pool's own lpToken (MultiUSDC) and principal A is borrowed directly as MultiUSDC.
4. **Flashloan + collateralized loop:** Not applicable/beneficial — no collateral or leverage loop exists; each pool's balance is fixed, and after drain of pool 2 (95.183183 units) there is no repeatable stream (pool 1/3 balances are 1.0086 DAI / 1.5524 USDT nominal = ~$0.003 real).
5. **Cross-chain / non-atomic substitute:** Not needed — exploit is atomic within Kava after seed maturity. No cross-chain leg. If flash swap unavailable, self-funding A requires acquiring ~14,621 MultiUSDC (~$271 at $0.0185) with real price impact; 14,621 units round-trip through shallow pools would cost far more than the ~$1.8 gross, so flash is the only viable funding route.
6. **Final determination:** **feasible** (`flashloan_feasible=true`), provider Equilibre USDC/axlUSDC pair `0x7a08…31d1`, asset MultiUSDC, amount 14,621.072657 units, fee 43.863218 units nominal ≈ **$0.82** realizable, repayment `A+43,863,218` from `withdraw(A+1)` + harvest payout. Even with this feasible flashloan, net realizable < $2.23 < $5.

## 5. Minimum capital and loopability

- **All-in minimum capital (flash path):** seed 1 micro-MultiUSDC (≈$0.00002; acquire dust on Kava DEX) + gas for seed/harvest ~1.02M gas at 1 gwei = 0.00102 KAVA ≈ **$0.00003** + flash fee paid out of proceeds (no upfront) → on-chain upfront ≈ **$0.01** (rounding for a small swap to get the seed). Bridge funding fixed fee (UNVERIFIED, likely $0.5–2) is the only meaningful capital; total all-in **well below $500**.
- **Without flash:** would require holding ~14,621 MultiUSDC (≈$271 at pool price before slippage), still <$500 in face value but round-trip slippage makes it loss-making; flash path avoids this.
- **Loopability:** **false** for meaningful profit. The 31-day seed is repeatable per address, but the only pool with material value (pool 2) is drained to 0 on the first harvest; remaining DAI/USDT nominal 1.01/1.55 units are worth ~$0.003 combined and need their own 31-day seeds. No permissionless stream remains after one drain; no compounding loop. Binding constraint: realizable token price (MultiUSDC $0.0185), not capital or lock.

## 6. Maximum profit and siblings

- **Optimized size / live exit:** Full drain = 95,183,183 units. All independent exit pools imply ~$0.0183–$0.0186/MultiUSDC; max implied is LINE pool $0.0185937/unit (LINE price from LINE/USDt pool 923.898549 USDt / 205.165865 LINE = $4.503; USDC/LINE reserves 14.438834 LINE / 3,496.918282 USDC). The `MultiUSDC/MultiDAI` pools (`0x9aCA…` 159.454 USDC/6,681.013 DAI and `0xF7Be…` 197.638 USDC/2,772.125 DAI) are mispriced ~3× and an optimal one-shot arb of 33.9889 USDC yields **+24.5798 MultiUSDC**; applied to the 51.319965-unit flash-path profit, final token count = **75.89972 MultiUSDC**.
- Upper-bound realizable value = `75.89972 × $0.0185937 = $1.4113` gross (before DEX fees/slippage and bridge; concrete WKAVA split route = 48.6669 WKAVA = **$1.3069**). If an attacker already held 14,621 MultiUSDC for free, full-drain + arb yields 119.7629 MultiUSDC = **$2.2268** upper bound. Both < $5.
- **Sibling table:**

| Target / chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|
| CatsApes Kava (this dossier) | `0x85602B00C9bd973B1Afb66EC140A62480CF812d3` | 95.183183 MultiUSDC + 1.0086 DAI + 1.5524 USDT; realizable ≈$1.77 gross | $1.41 (flash) / $2.23 (free-principal bound) | Live, fork-proven; this report |
| Verified Credits Kava (EX-297) | `0x0a3b0C346cEE826aa0eBEf78c1eBcB9BE07aD2eb` | 948.670924 MultiUSDC nominal + 1.1 USDT; same Multichain depeg | <$5 economically (same family); distinct contract | INDEX row EX-297; not same contract; family sibling |
| Weld Finance Kava (EX-298) | `0xAbF3edbDf79dAfBBd9AaDBe2efEC078E557762D7` | 391.915353 MultiUSDC nominal + kBRISE/USDk pools; same depeg | <$5; distinct contract (33 pools) | INDEX row EX-298; family sibling |
| Rising Undead Kava (EX-326) | `0xc732471083342a842a728221878327c8DeE8aEDB` | 29 anyUSDT + 0.9008 anyUSDC nominal; dossier itself values depegged DEX at ~$0.0635 | ~$0.06; distinct contract | INDEX row EX-326; family sibling |
| CatsApes Polygon token | `0x38B501279F1b78f2aA8F2117Bf26f64252fe3F2f` | fixed 10M supply, no DEX pairs | $0 | Not affected (recon) |

- **Caps:** the total extractable is capped by the depegged DEX liquidity (~$1.77 gross); no pool/secondary market offers $1 redemption. Duplicate check: no exact duplicate in all 416 `pocs/INDEX.csv` or existing reports; the four Kava MasterChef contracts are distinct siblings (see `evidence/duplicate_check.txt`).

## 7. Timing, locks and maturity

- **Gate:** seed `deposit(2,1)` sets `nextHarvestUntil = block.timestamp + 2,678,400` (31 days). It is permissionless and can be planted immediately. Once elapsed, harvest is **atomic** (no 2-hour large-capital lock; deposit A + deposit(2,0) + withdraw A+1 in one block at `block.timestamp >= nextHarvestUntil`).
- **Exact maturity from this pin:** if seeded in block 24178219 timestamp `1798597600` (`2026-12-30T02:26:40Z`), next harvest window opens at `1801276000` = **`2027-01-30T02:26:40Z`** (31.0 days). If seeded later, shift by 31 days from seed timestamp. The 31-day wait applies only to the 1-unit dust seed; large capital is flash-borrowed at maturity.
- **Dated calendar:** T0 (seed, 2026-12-30T02:26:40Z if executed at pin) → wait 31 days → T1 maturity 2027-01-30T02:26:40Z → harvest tx (flash borrow A, deposit A, deposit(2,0), withdraw A+1, repay, sweep ~51.32 MultiUSDC) in one block → sell via Kava DEX pools to WKAVA/USDt (multi-hop, ~15–30 s) → bridge to ETH via Axelar/Squid (~minutes) → noneconomic at <$2 gross.
- Ways to shorten: none on-chain for a fresh address; `emergencyWithdraw` resets nextHarvestUntil (does not help); pre-existing users with stale timestamps are not controllable. Secondary market for seed position does not exist (userInfo is internal accounting, not transferable).
- Gate cannot be manufactured in less than 31 days even with flashloan because `harvestInterval` is fixed and `block.timestamp` is chain-controlled. This alone would make it `maturity_gated` if profit were ≥$5; here the decisive blocker is realizable value < $5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: MasterChef upgraded/owner changes code or pauses | L | H | Codehash checked at run (`0xc965…a802`), no proxy/upgrade path; preflight aborts on hash/balance change | L |
| Smart contract: interest formula/pending changed by another user harvest draining balance | M | M | Existing users can harvest anytime; monitor MC MultiUSDC balance and abort if < needed; harvest atomically at maturity | M |
| Market: MultiUSDC has no $1 exit/liquidity collapses | H (already depegged) | H | Valued at live DEX implied $0.0185–$0.0186; worst-case realizable could be $0 if pools empty; NO-GO | H (decisive) |
| Market: Kava DEX slippage/fee on exit swap reduces proceeds | M | M | Split across pools, upper bound computed ignoring slippage; still <$5 | M |
| Execution: Kava RPC/state pruning, nonce, key handling | M | L | Use archive RPC/own node; env-only key; guarded run.sh; fork tests | L |
| MEV/front-run: copycat seeds same 1-unit position or front-runs harvest tx | M | L | Private/direct validator RPC, atomic harvest tx, tiny seed/gas at risk; no public Flashbots relay on Kava | L |
| Bridge: Axelar/Squid/Stargate delay, wrapped-asset mismatch, fixed fees > profit | H (fees likely exceed value) | M | Multiple routes/CEX fallback; gross <$2 makes bridge unmaterial; NO-GO | H |
| Regulatory/legal: sanctions/KYC on bridge/CEX, token classification | L | L | Permissionless on-chain; user handles jurisdiction/tax; no solicitation | L |
| Counterparty/admin: owner EOA can change pool params or drain? (no owner withdraw function for principal) | L | M | Verified contract has no owner emergency sweep of lpTokens; owner can `set` pool params but current state fixed; monitor | L |
| Token behavior: Multichain token transfer/fee/blacklist; owner could mint/burn | M | H | Verified standard anyToken transfer works in fork tests; owner is defunct Multichain router; deny valuation at $1 | H (depeg) |

- **Worst-case loss:** on-chain upfront is seed + gas (~$0.01); if self-funded, acquiring 14,621 MultiUSDC at real price could expose ~$271–$500 to slippage/depeg; flash path bounds loss to gas + flash fee if the harvest succeeds but exit pools are empty (payout 51.32 units worth $0, fee already paid in tokens; if no value, loss ≈ gas + dust). Bridge/CEX attempt could lose the small profit in fixed fees. **Upside worst-case is <$2.23 even with zero costs**, so risk/return fails the $5 threshold.

## 9. Execution package

- Files: `broadcast/run.sh` (guarded status/simulate/stage runner), `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/CatsApesAttacker.sol` (seed + atomic flash-swap harvest), `broadcast/script/Execute.s.sol` (fork simulation + stages 1 deploy / 2 seed / 3 harvest), `broadcast/unsigned_txs.json` (reference unsigned calldata), `broadcast/README.md` (commands, env names, abort conditions, explorer links, fallback/rollback).
- Exact commands and env vars are in `broadcast/README.md`; env names only (`RPC_URL`, `PRIVATE_KEY`, `ATTACKER`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES`, optional `FORK_BLOCK`). No keys are stored in any file.
- **Preflight/abort:** chain id must be 2222; codehash must equal `0xc965…a802`; MC MultiUSDC >0; pair MultiUSDC >14,621,072,657; seed must be ≥31 days old for stage 3; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL`; private RPC must be chain 2222; simulation must drain MC and yield ≥51,000,000 units.
- **Simulation/fork evidence:** `evidence/fork_exploit_fresh_pin.log` (no-flash exploit + negative control), `evidence/fork_flashswap_fresh_pin.log` (full Equilibre flash-swap exploit), `evidence/broadcast_simulate.log` (guarded run.sh simulation output: `masterchef_usdc_before 95183183`, `attacker_payout_usdc_units 51319966`, `masterchef_usdc_after 0`).
- **Private-mempool submission:** `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh stage <1|2|3> --broadcast`; see README for route caveat (no canonical Kava relay; direct validator/own node).
- **Rollback/exit:** stage 3 reverts atomically if flash repayment or harvest fails; seed remains in MC and can be retried; after success sweep is automatic. No residual principal in attacker contract.

## 10. Verdict and reasoning

- **NO-GO (`no_go`) — decisive numbers:** dossier's claimed ~95.18 USDC profit is actually **95.183183 Multichain-bridged USDC units** with live DEX implied value **$0.0185/unit**. Maximum gross realizable after optimal exit/DAI-pool arb is **$2.23** (flash path **$1.41**, concrete WKAVA route **$1.31**), before bridge costs. Profit shortfall to $5 is **≥ $2.77** even with costless free principal and zero bridge fees; with flash funding the shortfall is **≥ $3.59**. Kava Lend values MultiUSDC at zero collateral/borrow cap 0, so no $1 exit.
- **What would change the verdict:** a funded redemption/bridge restoring MultiUSDC to ≥$0.06/unit (95.183183 × $0.06 ≈ $5.71) or a new deep exit pool at ≥$0.0525/unit after all costs; or new principal deposits raising balance proportionally while keeping exit price >$0.0525. At current state the market shows no such path; re-run `./run.sh status`/`simulate` and `evidence/calculations.py` if token/exit conditions change.
- **Residual caveats for parent:** the bug is genuine and fork-proven; the dossier's "MEDIUM" confidence is reasonable for the code path but its profit claim is overstated ~54–68× because it assumed $1.00 per Multichain token. Same family as EX-297/EX-298/EX-326; no duplicate GO. Bridge quote for Kava is UNVERIFIED (no keyless endpoint), but irrelevant to the NO-GO because gross <$2.23.

## 11. Evidence index

- `evidence/kava_state_pin_24178219.json` — raw fresh block header + MasterChef codehash, pool params, balances, userInfo, main pool reserves, gas price (pin 24178219).
- `evidence/kava_pools_state_pin_24178003.json` — full 30-pair exit-liquidity scan + token metadata/owners at block 24178003 (`0x15885a…097c`, ts 2026-12-30T02:06:09Z).
- `evidence/kava_hard_params.json` — Kava `hard` module params: `erc20/multichain/usdc` and `multichain/usdt` borrow cap 0, loan_to_value 0.
- `evidence/dexscreener_multiusdc.json` — raw Dexscreener pair list for MultiUSDC (Kava pools, prices/liquidity).
- `evidence/prices_coingecko.json` — live CoinGecko prices used (KAVA/WKAVA, ETH, stables).
- `evidence/fork_exploit_fresh_pin.log` — fresh Foundry fork test at pin 24178219: exploit drains 95,183,183 units; negative control no-wait.
- `evidence/fork_flashswap_fresh_pin.log` — fresh fork test of full Equilibre flash-swap exploit: borrower profit 51,319,966 units, MC drained.
- `evidence/broadcast_simulate.log` — guarded `./run.sh simulate` dry-run log.
- `evidence/source_equivalence.log`, `evidence/source_note.txt` — source bytecode equivalence and length reconciliation.
- `evidence/multichain_depeg_evidence.md` — Multichain identity/depeg proof + web citations + lending/collateral checks.
- `evidence/calculations.py`, `evidence/calculations.json` — all arithmetic (threshold, flash fee, output value, DAI/USDC arb, upper bounds, gas/bridge notes).
- `evidence/duplicate_check.txt` — 416-INDEX/report overlap and sibling check.
- `evidence/` contains no secrets; bridge quotes for Kava are marked UNVERIFIED in calculations.json.
