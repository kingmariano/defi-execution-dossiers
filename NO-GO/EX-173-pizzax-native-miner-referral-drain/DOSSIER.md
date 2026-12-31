# PizzaX — 100%/day miner accrual + two-address self-referral cycle drains the native BNB pool

- **Protocol:** PizzaX (DefiLlama `Ponzi`, track `services-tools`, queue rank 1235, wave 25 agent 18)
- **Chain:** BNB Smart Chain (chain id 56), single chain, live
- **Pinned block:** `141115000` (timestamp `1798069538` = 2026-12-23 ~23:45 UTC)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_25/work/pizzax/fuzz/test/PizzaxAudit.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_25/work/pizzax/fuzz/pizzax_test.log` (and `work/pizzax/evidence/forge_test.log`)

## Addresses (BSC, all verified)

| Role | Address | Code / evidence |
|---|---|---|
| PizzaX ERC20 token | `0x488739D593DC2BC13Fd738CBaa35498bad5F8556` | 5,902 B, OZ ERC20+Ownable solc 0.8.24, runtime hash `0x5392488d...`; `name/symbol=PizzaX`, 18 dec, supply 100,000,000e18, `owner()=0` (renounced); creator EOA `0x78d6e0590dfc14fA0f5576c1B710b7A58aB10865` (nonce 59) holds 83,040,421.65 PizzaX (83.04%); creation block 36280667 |
| **Native BNB miner (primary target)** | `0x0c869d0de4f0f3119b96221c0ef4849cb1f1e583` | 2,620 B, verified PizzaX solc 0.8.4; `owner()=recAdd=0x699230c665aEbeF64B8bB4E9218b16cB4a5FFF0a` EOA; `initialized=true`, `marketPies=6260524130066995535537683`, `PIES_TO_OVEN_1MINERS=86400`, `PSN=10000`, `PSNH=5000`, `devFeeVal=3`; balance **10,199,938,519,646,115 wei = 0.010199938519646115 BNB** at pin; creation block 36500386 tx `0x2f6f...` |
| PizzaX-token miner | `0x1A504B8b13AC0e80f235D850FC1484EaA7633B51` | 4,136 B, verified PizzaXToken solc 0.8.4 (runtime hash `0xaed1...`); same params with `devFeeVal=4`, `acceptingToken=PizzaX`, owner/recAdd `0x699230...`, `initialized=true`, `marketPie=5263577282972977874`; balance **2,846,343,302,047,935,042,227 raw** (2,846.34 PizzaX); creation block 36500473 tx `0x92fe...` |
| USDT miner | `0xaE13bba370E2A8D2Fa651C60a4B628CA71615ef0` | Same 4,136 B PizzaXToken runtime; `acceptingToken=0x55d398326f99059fF775485246999027B3197955` (BSC USDT); `initialized=true`, `marketPie=18622418583890194`; balance **289,904,879,247,846,549 raw** (0.289904879247846549 USDT); creation block 36500478 tx `0x248d...` |
| PancakeSwap V2 PizzaX/WBNB pair | `0x7cb4161cA48617d438Af3c8E130E4D0D8Ec80823` | PancakePair 14,981 B verified; reserves at pin **47,648,791,903,604,031,930,461 PizzaX / 47,493,693,747,650 wei WBNB**; LP totalSupply `0x149c08de8d889caf` (1,485,071,729,075,723,439 raw); created by token deployer `0x78d6...` via Pancake factory tx `0xc18f...` block 36500491; 99.9999% LP held by PancakeSwap FeeTo `0x0ed943...` |
| PinkSale presale clone | `0xad3a94f438c85c4b92c7b4850c39eeb831463f60` | 45 B EIP-1167 clone -> impl `0xfefb51a7faca1d048b7faadadf42d12372e9b0c3`; created via PinkSale factory `0x4d874ddd...` tx `0x017f...` from `0x78d6...` block 36443052; owner `0x78d6...`; `poolSettings` token `0x488739...`, state `1`, 433 contributors; holds **515,823,110,752,770,889,908,738 raw PizzaX**; `claim()` from non-contributor yields 0 (tested) |
| Deployers | `0x78d6...` (token/presale/LP) and `0x699230...` (3 miners) | Both EOAs (`eth_getCode=0`); CREATE address sweeps: `0x78d6` nonce 59 only token direct creation; `0x699230` nonce 20 nonces 0/1/2 are the three miners, no other direct contract creations. Full lineage in `addresses/pizzax.json` |

## Bug / root cause

PizzaX is a BSC "miner" Ponzi set whose live TVL ($4.86) is held in the native BNB miner (0.0102 BNB) and USDT miner (0.2899 USDT). The deployed code violates its own advertised 15%/day economics and has a referral cycle:

1. **Unfunded 100%/day perpetual accrual.** `PIES_TO_OVEN_1MINERS = 86400`; `buyPies` converts purchased pie credit `P` into `ovenryMiners[msg.sender] += P / 86400` and sets `lastOven = block.timestamp`. `getPieSinceLastOven(adr) = min(86400, block.timestamp - lastOven[adr]) * ovenryMiners[adr]` (PizzaX.sol lines 393-400), so after 86,400 seconds it accrues `P` again — **100% of the pie credit per day, not the advertised 15%**, and the miners are never consumed by `sellPies`. The same code exists in `PizzaXToken` (`Pies_TO_Oven_1MINERS=86400`). Liabilities are unbounded while the contract holds only a finite pool: insolvent by design.
2. **Two-address self-referral bypass.** `ovenPies(ref)` only neutralizes `ref == msg.sender` (`if (ref == msg.sender) ref = address(0)`), then records `referrals[msg.sender] = ref` and immediately credits `claimedPies[referrals[msg.sender]] += piesUsed / 5` (20%). Any attacker can use a second EOA/contract as `ref`; that second address can call `sellPies()` in the same or next block and receive 20% of the deposit value from the pool, while the first address keeps the full miner stream.
3. **`PizzaXToken.ovenPie` balance-input bug (token miners).** `calculatePieBuy(amount, acceptingToken.balanceOf(address(this)) - amount)` is evaluated **before** the tokens are transferred in, so `contractBalance` is understated by `amount` (uses `B - A` instead of prior `B`); the quote simplifies to `marketPie * A / B` instead of intended `marketPie * A / (A + B)` — up to 2x over-credit when `A` approaches `B` (`A > B` reverts in SafeMath). `transferFrom` return values are also unchecked (current PizzaX/USDT both revert on failure, so no silent-failure path with current tokens).

The Ethereum-style hardcoded miner formula `calculateTrade(rt,rs,bs) = bs*rt/(rt+rs)` is otherwise standard, but combined with the 100%/day accrual rate and 20% referral it turns every deposit into an unprivileged withdrawal stream from the existing pool.

## Path (deployed bytecode, BSC fork at block 141115000)

1. Attacker deposits `A = 493,677,024,350,871 wei` (`B * 4.84%`, `B = 10,199,938,519,646,115` latest balance at pin) with `buyPies(ref = 0xBEEF2)`, where `0xBEEF2` is a second attacker-controlled address. `ref != msg.sender` passes the guard; the 20% referral credit is booked to `0xBEEF2`.
2. `0xBEEF2` immediately calls `sellPies()`. `claimedPies[0xBEEF2] > 0`; `calculatePieSell` uses current pool balance / `marketPies`; contract sends 97% of pie value to `0xBEEF2` (3% fee to `recAdd=0x699230`).
3. Warp **1 day** (`86,400s`). Attacker calls `sellPies()`: `getPieSinceLastOven` returns `86,400 * (P/86400) = P`; `sellPies` pays 97% of `calculateTrade(P, marketPies, address(this).balance)` after 3% fee, resets `claimedPies/lastOven`, adds `P` to `marketPies`; the underlying `ovenryMiners` remain and repeat daily.
4. Repeating for 7 days drains **2,014,841,825,548,154 wei** net of the 493,677,024,350,871 wei deposit, leaving the native miner with **8,092,703,326,154,068 wei** (from 10,199,938,519,646,115).
5. Same mechanism on `PizzaXToken` miners: buying 592.98 PizzaX for 0.0000006 BNB, depositing 479,608,846,395,077,054,615 raw into `0x1A50...`, and selling daily from attacker + referral returns **2,734,062,719,186,883,886,363 raw PizzaX** over 30 days (miner remaining 576,882,759,426,379,326,394 raw); the (M*A/B) quote bug gives up to ~10.6% first-day token gain vs native ~6.1%.

## Before / after state (fork block 141115000)

| Item | Before | After |
|---|---:|---:|
| Native miner BNB balance | `10,199,938,519,646,115 wei` (0.0101999385 BNB) | 1d: `10,138,812,632,838,335 wei`; 7d: `8,092,703,326,154,068 wei` |
| Attacker deposit (`A`) | — | `493,677,024,350,871 wei` |
| Attacker + ref combined BNB | `493,677,024,350,871 wei` (deposit held by attacker) | 1d: `523,792,822,415,282 wei`; 7d: `2,508,518,849,899,025 wei` |
| Net profit | — | 1d: `+30,115,798,064,411 wei`; 7d: `+2,014,841,825,548,154 wei` |
| Native miner `marketPies` | `6,260,524,130,066,995,535,537,683` | increased by 20% of pieUsed each ovenPie; deterministic 4.84% deposit test |
| USDT miner balance | `289,904,879,247,846,549 raw` USDT | unchanged unless used; same code |
| PizzaX miner balance | `2,846,343,302,047,935,042,227 raw` PizzaX | 30d after 479.61 PizzaX deposit: `576,882,759,426,379,326,394 raw` |
| PinkSale presale balance | `515,823,110,752,770,889,908,738 raw` PizzaX | unchanged; random attacker `claim()` gain = 0 |
| Token owner / token supply | owner `0x0`; supply 100M PizzaX | unchanged (no mint path) |

## Economics (pinned-block prices)

- **Prices at pin:** BNB `$454.2522605322251` (DefiLlama coins API); BSC gas `50,000,000 wei` (0.05 gwei).
- **1-day path:** deposit `0.000493677 BNB ≈ $0.2242`; gross profit `0.0000301158 BNB ≈ $0.01368`; gas 325,128 gas × 0.05 gwei = `1.62564e13 wei ≈ $0.00738`; **net ≈ +$0.0063**.
- **7-day path:** gross profit `0.0020148418 BNB ≈ $0.9150`; gas 723,961 gas = `3.619805e13 wei ≈ $0.01644`; **net ≈ +$0.90** after gas; deposit fully recovered from accrued sells over the period (principal effectively accrues daily). Up to 30 days the same deposit removes ~59% of the pool (simulation: profit 0.00543878 BNB on 0.0102 BNB pool).
- **Token miner:** 30-day 479.61 PizzaX deposit returns 2,141 PizzaX profit; PizzaX LP price is only `~4.53e-7 USD` (47,648.79 PizzaX / 0.00004749 WBNB), so token profits are economically dust after gas; native BNB miner is the profitable path.
- **Gate:** capital-only plus wall-clock wait (1 day minimum, 7 days material). No role, allowlist, signature, oracle, flash loan, slippage/bridging required. Pool balance caps total extraction (~0.0102 BNB, ~$4.63); other sellers/miners (existing `ovenryMiners`) can drain the pool first, and owner EOA cannot be used to rescue. Trigger: anyone calls `buyPies(ref)` at current state and waits.

## Why this is unprivileged

- `buyPies(address)` is public payable; `sellPies()` and `ovenPies(address)` are public with no access control; the second referral address is a normal EOA. `owner/recAdd` EOA `0x699230...` is only a fee recipient/admin of ownership transfer and `seedMarket` (already initialized, `marketPies != 0`); no privileged step is required.
- The contract is an insolvent Ponzi by design: perpetual `100%/day` pie accrual + 20% referral are liabilities far above the raw BNB/USDT/PizzaX balances; withdrawals are funded from the existing pool and new deposits (SVC-10 invariant "liabilities including promised ROI/referral rewards <= available assets" fails).

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/pizzax/fuzz
BSC_RPC=https://bsc-mainnet.public.blastapi.io forge test --match-path test/PizzaxAudit.t.sol -vv
```

Tests (all PASS, pinned block 141115000):
- `test_native_miner_one_day_extraction` — logs pool 10,199,938,519,646,115; deposit 493,677,024,350,871; profit 30,115,798,064,411 wei.
- `test_native_miner_7day_extraction` — profit 2,014,841,825,548,154 wei; pool remaining 8,092,703,326,154,068 wei.
- `testFuzz_nativeMinerOneDayProfit(uint16 xBps)` — 1,000 runs, x in 1%-10% of pool, 1000/1000 positive profit on deployed code.
- `test_pizzax_token_miner_extraction_via_lp_purchase` — 30-day token miner returns 2,734,062,719,186,883,886,363 raw PizzaX vs 479,608,846,395,077,054,615 deposited.
- `test_presale_claim_no_free_tokens` — 0 PizzaX gain from `claim()` for non-contributor.

## Risks / limitations

- **Tiny absolute TVL:** $4.86 total per DefiLlama; native BNB miner holds only 0.0102 BNB (~$4.63), so max extraction is bounded by the pool; USDT miner ~$0.29 and PizzaX ~$0.001. Findings are economically real for native miner but small in absolute USD.
- **Wall-clock/pool competition:** 1-day/7-day wait is required; existing miners/other users can withdraw first; the 1-day net (~$0.006) is marginal against gas; 7-day net (~$0.90) is clear.
- **Owner EOA:** `0x699230...` is owner of the three miners and `recAdd`; it can transfer ownership but has no sweep function on the native miner; `PizzaXToken` owner can call `setAcceptingToken` (could alter/break pools) but no current sweep of native BNB. Admin path not used.
- **PinkSale presale:** 515,823 PizzaX sits in presale clone 0xad3a94, but `claim()` pays only caller's own purchased volume (random caller 0) and no other public claim/sweep found; owner/factory/operator privileged.

## Fix direction

Cap/limit emission budget and accrue only from funded rewards (not perpetual `100%/day`); remove or bound referral rewards and enforce referral != self at claim/transfer; require `A <= B` and use pre-transfer balance correctly (`balanceOf(this)` before transfer / return `A*fee`); use `SafeERC20` return checks; add an explicit solvency invariant (liabilities <= pool assets) and pause/exit path for depositors.
