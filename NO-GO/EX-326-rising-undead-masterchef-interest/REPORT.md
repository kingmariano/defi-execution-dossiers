# EX-326 — Rising Undead — Kava

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:39:46Z / pinned block **24178357** (hash `0x5c5ae301de4c93f7e3aff64d289001708149b71b52a475e07b5dce0de86a8fb0`)
**Dossier:** `extractables/conditional/EX-326-rising-undead-masterchef-interest.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and live: `MasterChef 0xc732471083342a842a728221878327c8DeE8aEDB` pays 31-day pending interest from its pool-token balance, and a 1-unit dust seed whose 30-day pending floors to 0 leaves `lastInterestPaidTimestamp` stale. At fresh pin **24178357**, the contract still holds **29,000,000 units anyUSDT (29.000000)** and **900,800 units anyUSDC (0.900800)**. A fresh-pin Foundry fork of `RisingUndead.t.sol` PASSES (`usdt_profit_units=29,000,000`, `usdc_profit_units=900,800`; gas 1,001,952).
- **Face value is $29.9008, but realizable cash is only $0.05617.** Both tokens are legacy Multichain-bridged assets depegged since 2023. Live on-chain exit through all Kava WKAVA pools (Elk/Surfswap/Equilibre) yields **2.097738 WKAVA = $0.05617** at KAVA $0.026775 (0.30% DEX fee modeled; even 0% fee is <$0.0565).
- **Flash swaps are feasible but worse:** three UniswapV2-style anyUSDT/WKAVA pairs hold 6,620.08 anyUSDT (enough for the 5,846.774193 needed only by nesting across >=2 pairs) and USDC pairs hold >10,000 anyUSDC. At 0.30% fee the borrow costs 17.5403 anyUSDT + 0.5448 anyUSDC, leaving 11.4597 anyUSDT + 0.3560 anyUSDC whose exit is only **$0.02224**. Owning the large deposits costs **$77.63** (2,765.49 WKAVA for 5,846.77 anyUSDT + 133.70 WKAVA for 181.61 anyUSDC) — a ~$78 loss to recover $0.056.
- **All-in from ETH:** modeled $1.00 bridge/funding + ~$0.00013 Kava gas. Expected net now = **−$0.98** (flash-swap route net $0.0222 − $1.00 − $0.0001). Max realizable gross exit = **$0.05617**; min capital = **$1.00** (flash route, bridge+gas; own-token route $78.63). All far below the $5 GO floor.
- **Verdict: NO-GO (`no_go`).** Real finding (bytecode-equivalent to audited MasterChef source), but economically dead: depegged Multichain tokens with $0.056 total DEX exit and 31-day seed wait. Loopable = false; one-shot drain; no organic TVL since DefiLlama deadFrom 2026-09-30 (balances unchanged across 25,446 blocks).

## 1. Dossier re-derivation against live state

- **Chain / pin.** Kava EVM chain id **2222**; fresh pin **24178357** at timestamp `1798598386` = **2026-12-30T02:39:46Z**, block hash `0x5c5ae301de4c93f7e3aff64d289001708149b71b52a475e07b5dce0de86a8fb0`. Public archive RPC `https://evm.kava-rpc.com` (keyless); gas price `1,000,000,000 wei` (1 gwei); recent block time 5.698s (1,000 blocks = 5,698s). Raw state: `evidence/live_state_pin.json`, `evidence/live_code_hashes.txt`.
- **Deployed code unchanged.** Contract runtime **14,431 bytes**, keccak `0x0db547d3d8ebd5ad1a3cacfc149460437a8491ca5fcc9342a0e9055b1eba18f3` — identical to dossier and to solc-0.6.12 optimizer-off compile of `MasterChef.sol` (source readable in `research/.../wave_40` / repo evidence; full prefix matches except 42-byte CBOR tail). No proxy; `owner()` = `0x63bC7ecD56E364C5AC3C1b2506652B5F72FBb1C7` (EOA).
- **Bug path.** `deposit(pid, amount)` calls `payOrLockupPendingToken(_pid)` **before** adding the new deposit; `payOrLockupPendingToken` only refreshes `user.lastInterestPaidTimestamp` when pending interest is nonzero or harvestable. `getAccInterest()` = `floor(passedDays * (interestRate*1000/365) * user.amount / 1000 / 100)` with whole days; `safeTokenTransfer` pays from `pool.lpToken.balanceOf(address(this))` (other users' principal). `tokenPerBlock = 0`. A 1-unit seed just before 31 days has pending `floor(30*16*1/100000)=0`, so a large deposit at `t0+2,678,398s` keeps `lastInterestPaidTimestamp=t0`; at `t0+2,678,402s` pending is computed on `A+1` over 31 days.
- **Live state at pin (raw calls in evidence):** pools 0 USDC / 1 USDT both `allocPoint=100, harvestInterval=2,678,400, depositFeeBP=0, interestRate=6`; pools 2 WKAVA / 3 ETH `allocPoint=100, interestRate=8`; `tokenPerBlock=0`; `totalAllocPoint=400`; `totalLockedUpRewards=40,116,000 units` (> USDT balance 29,000,000 — insolvent against existing locked rewards). Token metadata: anyUSDT `"Tether USD"/"USDT"` 6dp supply 2,560,454.333643; anyUSDC `"USD Coin"/"USDC"` 6dp supply 5,270,064.396607.
- **Fork proof (fresh pin).** `evidence/fork_fresh_pin.log`: `test_PoC_principalFundedInterestDrain` PASS at block **24178357**, logs `contract_usdt_before=29000000`, `contract_usdc_before=900800`, `usdt_profit_units=29000000`, `usdc_profit_units=900800`, `contract_usdt_after_harvest=5846774194`, `contract_usdc_after_harvest=181612904`, final contract token balances 0 after withdrawal; gas 1,001,952. Fuzz test in source passes 1,000 runs.

| Item | Dossier claim (pin 24,152,911) | Live observation (pin 24,178,357) | Difference |
|---|---:|---:|---|
| Contract codehash / size | `0x0db547d3…` / 14,431 B | identical | none |
| anyUSDT in contract | 29,000,000 units | 29,000,000 units (also 29,000,000 at old pin) | none |
| anyUSDC in contract | 900,800 units | 900,800 units (also 900,800 at old pin) | none |
| totalLockedUpRewards | 40,116,000 units | 40,116,000 units | none |
| tokenPerBlock / pool config | 0 / alloc100 rate6 interval 2678400 fee0 | identical | none |
| Market exit value | ~$0.0635 (DexScreener marks) | **$0.05617** = 2.097738 WKAVA (live reserves, KAVA $0.026775) | dossier overstated ~13%; both < $0.0565 even at 0% fee |
| Acquisition cost large tokens | not quantified | $77.63 (2,765.49 WKAVA anyUSDT + 133.70 WKAVA anyUSDC) | new decisive cost |
| Flashloan | assumed actor holds tokens | pair flash swaps feasible via nested DEX pairs; net after 0.30% fee $0.02224 | feasible but still <$5 |
| Loopability | one-shot, insolvent | one-shot; balances unchanged for 3 days; DefiLlama deadFrom 2026-09-30 | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kava primary:** Ethereum ETH/USDC → **Stargate or Squid Router** → Kava EVM (USDT / wETH / axlUSDC) → swap to KAVA via Equilibre/ElkSurf. Kava Help Center names Axelar and Stargate as the best EVM bridge options; axlUSDC live at `0xEB466342C4d449BC9f53A865D5Cb90586f405215` (verified symbol/decimals). **Fallback:** Binance/CEX ETH→KAVA and withdraw KAVA on Kava EVM; or Axelar axlUSDC (note Kava posted an Axelar bridge pause advisory on 2026-11-14; current status **UNVERIFIED**). Time ~5–20 min; fee modeled **$1.00** (live quote UNVERIFIED). Failure modes: bridge pause/relayer delay, slippage, chain/address error.
- **Gas token:** KAVA native; acquire via bridge stablecoin→KAVA swap or CEX; gas price 1 gwei → exploit ~1.0M gas = 0.001 KAVA ($0.00003).
- **Kava → ETH:** extracted **anyUSDT/anyUSDC** cannot be redeemed 1:1 — they are legacy Multichain assets (Multichain bridge dead since 2023). Only exit is DEX sale into WKAVA on Kava: anyUSDT pools Elk `0x6cBf15088EfF0C9039f57ab134aFC9A244AfB7A3` (3,073.88 anyUSDT / 157.62 WKAVA), Surfswap `0xAEeAF2936B831e16a9159eD68eC6ac207da612bd` (3,382.53 / 173.60), third `0x6dAc135e36de51533467fcdC63eD6B9461c074B9` (163.67 / 8.43); anyUSDC pools Surfswap `0x6bBEbe57397D530fb95C69bd58Ac0932d9bD39eB` (3,090.72 / 2,135.19), Equilibre `0x5C27a0D0e6d045b5113D728081268642060f7499` (1,242.25 / 858.48) and five more. Live exit: **2.097738 WKAVA = $0.05617**. Unwrap WKAVA→KAVA and bridge via Stargate/Squid/Axelar/CEX (fixed fee >$1). **Net repatriated value after costs is negative (~−$0.94 before acquisition; −$0.98 including acquisition via flash fee route).**
- **Fallbacks:** CEX KAVA; swap extracted tokens to axlUSDC on Equilibre `0x7a08708E06A118F2B22C9000A990155bdEdC31d1` and bridge; all routes cost orders of magnitude more than $0.056.

## 3. Private mempool / front-running

- **No verified Flashbots-style private relay exists for Kava EVM** (no Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan endpoint for chain 2222). Public RPC exposes tx; use own/direct node for ordering if executing.
- Exploit is two-stage across a **31-day seed wait** (seed tx, then large deposit + harvest ~4s apart). A copycat can see the tx, but cannot steal value: the only value is ~$0.056 of depegged tokens; gas+bridge cost exceed it. Worst-case loss from racing is gas dust (~$0.00014) plus any acquired any-token principal (~$77.63 if not flash-borrowed). No copycat incentive; atomicity not possible because of the 31-day timestamp gate.

## 4. Flashloan feasibility

| Hypothesis | Exact provider / asset / amount / fee / repayment | Result |
|---|---|---|
| **1. Atomic flashloan/flash-swap of required deposit asset** | Required in harvest tx: **5,846.774193 anyUSDT** (5,846,774,193 units) + **181.612903 anyUSDC** (181,612,903 units) for ~4 seconds. UniswapV2-style pair flash swaps exist (verified `swap(uint256,uint256,address,bytes)` selector `0x022c0d9f`): anyUSDT liquidity Elk 3,073.878737 + Surfswap 3,382.529471 + third 163.674263 = **6,620.082471** (enough only by nesting >=2 pairs); anyUSDC across 7 WKAVA pools >10,000 (one pool enough). 0.30% fee = **17.5403 anyUSDT + 0.5448 anyUSDC**; repay from `withdraw()` principal + 29/0.9008 interest, leaving 11.4597 anyUSDT + 0.3560 anyUSDC. Exit of net tokens = **$0.02224**. | **Feasible in principle, economically negative (<$0.03 vs $5 floor).** No verified Aave V3/Balancer/Morpho/Euler lender on Kava EVM. |
| **2. Acquisition-only flashloan** | Borrow WKAVA to buy 5,846.77 anyUSDT: costs **2,765.49 WKAVA ($74.05)** and drains 88% of all anyUSDT pools; 181.61 anyUSDC costs 133.70 WKAVA ($3.58). Exit proceeds $0.056 cannot repay $77.6. | **Impossible to repay / deeply negative.** |
| **3. LP / receipt / PT token flashloan** | No receipt/PT market for these legacy Multichain assets. anyUSDT/WKAVA LP tokens exist only as pool shares; flash-borrowing LP does not deliver the anyUSDT deposit without redeeming and still has no exit value beyond $0.056. | **Not applicable.** |
| **4. Flashloan + collateralized loop** | No verified lending market on Kava EVM accepting anyUSDT/anyUSDC as collateral; even a loop cannot turn $0.056 exit into repayable principal. | **Not applicable / impossible.** |
| **5. Cross-chain / non-atomic substitute** | Multichain redemption is dead; anyUSDT/anyUSDC only trade on Kava DEX at $0.00137/$0.0185. ETH funding via Stargate/Squid/CEX costs >$1; seed must be held 31 days. | **Only non-atomic path, negative.** |

**Final determination:** flashloan is **not economically feasible** (`flashloan_feasible=false`): pair flash swaps can borrow the exact assets by nesting, but 0.30% fee reduces net exit to **$0.02224** and all-in is **−$0.98**; `flashloan_fee_usd = $0.03393` (17.5403 anyUSDT + 0.5448 anyUSDC exact fee converted at live pool prices). Owning the large deposit costs $77.63 and loses ~$78. Flashloan cannot bridge/acquire the dead Multichain tokens at face value.

## 5. Minimum capital and loopability

- **Minimum capital (flash-swap route):** seed dust 1 unit each (~$0.00003 acquired on DEX) + Kava gas ~0.005 KAVA ($0.00013) + modeled ETH→Kava funding/bridge **$1.00** = **$1.00**. Fits $500 with $499 headroom, but returns +$0.0222 before funding → expected net **−$0.98**.
- **Own-token route (no flash swap):** acquisition 5,846.774193 anyUSDT = 2,765.49 WKAVA ($74.05) + 181.612903 anyUSDC = 133.70 WKAVA ($3.58) + gas $0.00013 + bridge $1.00 = **$78.63**; exit $0.05617 → net **−$78.57**.
- **Loopability:** **none** (`loopable=false`, `loops=0`). One drain empties both contract balances; no new deposits occurred in 25,446 blocks (balances identical at old pin 24,152,911 and fresh pin 24,178,357); DefiLlama marks protocol dead since 2026-09-30. A second run after 31 days has zero interest-bearing principal left to extract. Stop condition: after one harvest/withdraw.

## 6. Maximum profit and siblings

- **Live-liquidity-capped maximum:** gross extracted face value **$29.9008**, realizable exit **$0.05617** (2.097738 WKAVA). Maximum flash-swap net before bridge = **$0.02224**; all-in net = **−$0.98**. The $29.90 face value is not cash; anyUSDT trades ~$0.00137 and anyUSDC ~$0.0185 in shallow pools ($9–$10 anyUSDT liquidity, ~$50–$126 anyUSDC pools).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Rising Undead MasterChef (primary) | Kava | `0xc732471083342a842a728221878327c8DeE8aEDB` | 29 anyUSDT + 0.9008 anyUSDC; exit $0.056 | **$0.056 gross / −$0.98 net** | live, fork PASS at 24178357; one-shot |
| Verified Credits MasterChef (same family) | Kava | EX-297 target | distinct deployment | covered by EX-297 dossier/report | separate Kava MasterChef; not duplicate of this address |
| Weld Finance MasterChef | Kava | EX-298 target | distinct deployment | covered by EX-298 | separate contract |
| CatsApes MasterChef | Kava | EX-304 target | distinct deployment | covered by EX-304 | separate contract |
| anyUSDT/WKAVA Elk pair | Kava | `0x6cBf15088EfF0C9039f57ab134aFC9A244AfB7A3` | 3,073.88 USDT / 157.62 WKAVA ($9.35) | exit venue only | verified reserves at pin |
| anyUSDT/WKAVA Surfswap pair | Kava | `0xAEeAF2936B831e16a9159eD68eC6ac207da612bd` | 3,382.53 / 173.60 WKAVA ($10.29) | exit venue only | verified reserves at pin |
| anyUSDC/WKAVA Surfswap pair | Kava | `0x6bBEbe57397D530fb95C69bd58Ac0932d9bD39eB` | 3,090.72 USDC / 2,135.19 WKAVA ($126) | exit venue only | verified reserves at pin |
| anyUSDC/WKAVA Equilibre pair | Kava | `0x5C27a0D0e6d045b5113D728081268642060f7499` | 1,242.25 / 858.48 WKAVA ($51) | exit venue only | verified reserves at pin |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has one Rising Undead entry (EX-326); grep of all 416 dossiers and `execution-campaign/reports` finds no other Rising Undead report. It shares the MasterChef source family with EX-297 (Verified Credits), EX-298 (Weld Finance), EX-304 (CatsApes) but is a distinct Kava deployment/address — not a duplicate, each covered separately. Owner EOA created only this contract (dossier lineage + verified codehash), no factory/sibling.
- **What caps total:** realizable DEX exit liquidity ($0.056) and depegged Multichain token valuation; not contract balance.

## 7. Timing, locks and maturity

- **Gate:** `harvestInterval = 2,678,400s` (31 days) per pool, exact timestamp math. Seed at `T0`; large deposits at `T0+2,678,398s` (30d 23:59:58) so `passedDays=30` and 1-unit pending floors to 0; harvest at `T0+2,678,402s` (31d + 2s). `canHarvest` true and pending on `A+1` over 31 days.
- **Maturity:** >24h lock (dust seed only). If seeded at pin time **2026-12-30T02:39:46Z**, maturity/harvest is **2027-01-30T02:40:28Z** (31 days). `maturity_days=31`, `maturity_date="2027-01-30"`. Cannot shorten: interval enforced on-chain; no secondary market for user positions/receipts.
- **Dated calendar:** 2026-12-30 T0 buy 1 unit anyUSDT + 1 unit anyUSDC, approve, `deposit(1,1)` + `deposit(0,1)` seed → 2027-01-30T02:39:44Z (T0+2,678,398s) deposit 5,846,774,193 anyUSDT units + 181,612,903 anyUSDC units → 2027-01-30T02:40:28Z (T0+2,678,402s) `deposit(pid,0)` harvest → immediately `withdraw` principal+interest → sell 29 anyUSDT + 0.9008 anyUSDC → WKAVA on Elk/Surfswap (2.0977 WKAVA, $0.056) → unwrap/bridge. Even ignoring the 31-day wait, the economics are negative now and at maturity.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner pauses/changes/withdraws or deposits change state before 31-day maturity | L | H | Code has no pause; owner EOA could call owner-only functions or other users could deposit/withdraw altering pool balances; preflight verifies codehash/balances; no owner action observed since deployment | Balance could change during 31 days; immediate tiny float 0.056 anyway |
| Market/liquidity: anyUSDT/anyUSDC depegged and thin; exit ≥$0.056 | H | H | Verified all live pools; counted only 2.0977 WKAVA exit; face value not cash | **Decisive NO-GO**; max cash $0.056 |
| Execution: gas/RPC failure, nonce/order, 31-day timestamp error | L | L | Exact timestamp schedule; fork dry-run; conservative `+2s` boundary margins; preflight state checks | Gas dust ~$0.00013; miss window waits 31 more days |
| MEV/front-running: public Kava mempool copycat front-runs harvest | L | L | No private relay on Kava; exploit value $0.056 < copycat gas/bridge; timing non-competitive | No economic incentive to copy |
| Bridge/funding: Stargate/Squid/Axelar delay/pause; CEX restrictions | M | L | Fallback Stargate/Squid/Binance; keep funding minimal; modeled $1 | Funding cost exceeds exit; live quote UNVERIFIED |
| Regulatory/legal: depegged bridged assets / sanctions / CEX KYC | L | M | Self-custody, lawful jurisdiction, no reliance on dead Multichain redemption | Off-ramp constrained; no profit anyway |
| Counterparty/admin: owner EOA `0x63bC…` (onlyOwner functions), no proxy; token contracts (Multichain) fixed supply no pause observed | L | H | Preflight codehash/owner; tokens standard; no admin needed; act quickly | Owner/token issues could brick; value dust |
| Token behavior: anyUSDT/anyUSDC are legacy Multichain bridged tokens, no 1:1 redemption, low decimals 6 | H | H | Treated at live DEX exit price only; no face-value assumption | Value collapse is the core economic blocker |
| Valuation/oracle: dossier counted nominal $29.90 / ~$0.0635; actual exit $0.05617; acquisition $77.63 | H | H | Live reserve-based quote and acquisition math in evidence | Corrected live max $0.056; net −$0.98 |
| Worst-case loss: flash route loses ~$0.98; own-token route loses ~$78.57 if bridge/tokens bought | M | M | Do not broadcast; NO-GO; if testing use dust/only fork | Max loss ~$78.63 (principal+gas+bridge) |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh` (dry-run default; guarded), `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/RisingUndeadExploit.sol` (owner-only staged helper), `broadcast/script/Execute.s.sol` (preflight default; broadcast stages `deploy/approve/seed/largeDeposit/harvest`), `broadcast/unsigned_txs.json` (templates only); vendored `broadcast/lib/forge-std/` unlisted.
- **Env vars (names only):** `RPC_URL` (Kava EVM chain id 2222), `PRIVATE_KEY` (broadcast only; never in files), `CONFIRM_BROADCAST=YES_BROADCAST_EX326`, `STAGE`, `FORK_BLOCK=24178357`, `EXPLOIT_ADDRESS`, `LARGE_USDT_UNITS=5846774193`, `LARGE_USDC_UNITS=181612903`.
- **Commands:** dry-run `cd execution-campaign/reports/EX-326-rising-undead-masterchef-interest/broadcast && RPC_URL=https://evm.kava-rpc.com FORK_BLOCK=24178357 ./run.sh`; negative control `./run.sh --broadcast` aborts (`evidence/broadcast_abort_no_key.log`); staged live reproduction (NOT RECOMMENDED) requires `CONFIRM_BROADCAST=YES_BROADCAST_EX326`, `PRIVATE_KEY`, and `STAGE=deploy|approve|seed|largeDeposit|harvest`.
- **Preflight/abort:** chain id 2222; contract non-zero USDT/USDC balances; preflight asserts live pin values 29,000,000 / 900,800 units; stage checks timestamps; abort on missing key/confirm or state mismatch. Dry-run passed (`evidence/broadcast_dryrun.log`).
- **Private-mempool submission:** none verified on Kava EVM; use own node; package does not submit to any relay. Rollback: helper only holds deposited tokens; if harvest not reached, principal remains in MasterChef recoverable via `withdraw`/`harvestAndWithdraw` after wait; `sweep(token)` recovers stray ERC20; worst-case gas dust.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** The vulnerability is a true positive and live (fresh-pin fork PASS, codehash unchanged), but the extracted tokens are depegged Multichain assets whose entire live DEX exit is **2.097738 WKAVA = $0.05617** (even before 0.30% flash fee; net $0.02224). Acquisition of the required large-deposit tokens costs **$77.63**; all-in from ETH is **−$0.98** on the best (flash-swap) route and **−$78.57** on own tokens. This is <$5 by ~2 orders of magnitude.
- **Numbers:** expected net now = **−$0.98**; max realizable gross = **$0.05617**; min capital = **$1.00** (flash route) / $78.63 own tokens; flashloan feasible = false economically (fees $0.0339; net $0.0222); loopable = false, loops 0; maturity_days = 31 (seed lock, maturity 2027-01-30 if planted 2026-12-30).
- **What would change the verdict:** a live 1:1 redemption/bridge or deep buyer for anyUSDT/anyUSDC paying >$5 net of acquisition (~$78) and gas/bridge; or a different pool-token balance/asset in the contract with >$5 realizable exit. None exists at pin.
- **Residual caveats:** live bridge quote/fees are modeled at $1.00 (UNVERIFIED API quote); verdict is insensitive because even zero bridge/gas/zero flash fee leaves $0.0562 < $5. Dossier overestimated exit by ~13%; dossier's 31-day gate is accurate.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw pinned block, code size/keccak, token metadata/balances, MasterChef poolInfo/pool config/owner/locked rewards at block 24178357.
- `evidence/live_code_hashes.txt` — codehash/size, fresh vs old-pin balances.
- `evidence/dossier_reconciliation.json` — dossier claims vs live observations.
- `evidence/fork_fresh_pin.log`, `evidence/RisingUndead.freshpin.t.sol` — fresh-pin fork test PASS at 24178357 (profit 29,000,000 + 900,800 units; gas 1,001,952).
- `evidence/exit_liquidity.json` — all Kava pool reserves and live exit/acquisition math ($0.05617 exit; $77.63 acquisition; $0.02224 flash-net).
- `evidence/dexscreener_anyUSDT_kava.json`, `evidence/dexscreener_anyUSDC_kava.json` — Kava pool market snapshots.
- `evidence/flashloan_analysis.json` — all five flashloan hypotheses with exact provider/asset/fee/repayment.
- `evidence/calculations.json` — full arithmetic.
- `evidence/bridge_route_notes.json` — ETH↔Kava routes, fees/time, fallbacks, failure modes.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_abort_no_key.log` — guarded preflight simulation and abort negative control.
- **UNVERIFIED:** live Stargate/Squid/Axelar Kava bridge fee/quote and Axelar pause status (modeled $1.00; immaterial to NO-GO); no private mempool relay verified on Kava EVM (negative finding). No keys/secrets in any file; no broadcast/sign/transfer performed.
