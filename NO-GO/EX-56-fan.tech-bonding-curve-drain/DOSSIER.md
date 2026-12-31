# fan.tech (FanTech v0.3.0) — bond-curve `getSellPrice` lock/`_getSupply` desync drains pool (EXTRACTABLE)

- **Protocol:** fan.tech (`fan-tech`, DefiLlama registry entry `fan-tech`; SoFi / `payments-fintech` track, queue rank 580)
- **Chain:** Mantle (chain ID 5000; pinned fork block **104,873,971**)
- **Affected addresses (Mantle):**
  - FanTech proxy `0x53167401aeebFf5677C31E1DDA945628422D7Ed2` (owner/admin EOA `0xA6B6Fd8bC4A063805bd1174cf3902e3e6b2368E3`; ProxyAdmin `0x6018536f5b58f6c1b550f6650f0b9127f3e59d0c`)
  - FanTech current implementation `0x20aa28a1f66a6cbd97de8eb1907a5643eef7a108` — `FanTech`, source verified, version `0.3.0`
  - Vulnerable live pools: `sharesSubject` `0xd1ECf659e88d0195Dc59B5F888aFa375394642f4`, `0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38` and `0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6`
  - Companion Gift proxy `0xD42A821E584513e18cFB77e56Bf635C551dE5D63` (impl `0xca3c6da9ef077590b75c0d909e808fc07c40981e`) — audited, solvent, not part of this exploit.

## Bug (PAY-10: social bonding-curve pricing/supply desync)

In `FanTech.sol` v0.3.0, `getSellPrice(sharesSubject, amount)` computes an effective supply from `pool.value` using `_getSupply`, then:

```solidity
uint256 supply = pools[sharesSubject].sharesSupply; // real supply
uint256 liquid = pools[sharesSubject].value;        // pooled MNT backing
uint256 _supply = _getSupply(supply, liquid);       // inferred from value
if (_supply <= amount) _supply = amount + 1;
price = getPrice(_supply - amount, amount);
if (price > liquid) price = liquid;                  // cap at the ENTIRE pool value
```

`_getSupply`'s loop (`_normLiquid2 = getPrice(_supply - supply, supply)`) infers an effective supply that can be **much larger than the real share supply** when the pool's `value` is high relative to `getPrice(0, supply)` (e.g., a pool with supply=2 and value ~0.995 MNT — the curve norm for supply 2 is only 0.2 MNT). After a buyer buys 1 share, real supply becomes 3 while `pool.value` rises to ~2.813 MNT. `_getSupply(3, 2.813e18)` returns 5 (because the loop advances until the sliding-window `getPrice(s-3,3)` reaches value), so `getPrice(5-1,1) = 3.2 MNT > liquid = 2.813 MNT`; the cap then sets the 1-share **sell price equal to the entire pool.value**. The seller receives 90% of the whole pool for 1 of 3 shares; the original two holders (subject + referrer) are left with only the 1% pool fee (~0.028 MNT).

The corresponding buy is cheap because `_getSupply(2, 0.9949e18)` returns 3 and `getBuyPrice = getPrice(3,1) = 1.8 MNT`; buy fees make msg.value 1.98 MNT. Selling the same share — now with supply 3 and liquid 2.8129 MNT — yields `getSellPriceAfterFee = 2.53162 MNT`, a **0.55162 MNT profit**.

## Path and before/after state (pinned block 104,873,971)

Pool `0xd1ECf659...`:
- `supplyOf = 2`; `getPoolValue = 994,911,782,935,272,739` wei (0.994911782935272739 MNT); `getPoolInitialBuy = false` (bidding ended at 1,696,963,501); `getBuyPriceAfterFee(subject,1) = 1,980,000,000,000,000,000` wei (1.98 MNT).
- Step 1: attacker calls `buyShares{value: 1.98 MNT}(subject)`. After the call: `supplyOf = 3`, `getPoolValue = 2,812,911,782,935,272,739` wei, `getSellPrice(subject,1) = 2,812,911,782,935,272,739` wei (the **whole pool value**).
- Step 2: `sellShares(subject, 1)`. `getSellPriceAfterFee(subject,1) = 2,531,620,604,641,745,467` wei. Seller net = `2,531,620,604,641,745,467 - 1,980,000,000,000,000,000 = 551,620,604,641,745,467` wei = **0.551620604641745467 MNT**.
- Contract balance before/after: `42,088.351151466623480533` → `42,087.384368801517560521` MNT (contract pays out more than the buy in); remaining pool.value after sell is only ~`poolFee` (~0.018–0.028 MNT), i.e. incumbents lose ~0.967 MNT of pool backing.
- Second pool `0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38`: supply=2, value `988,974,965,981,579,548` wei; same buy(1.98 MNT)/sell(1) gives net **+546,277,469,383,421,595 wei = 0.546277469383421595 MNT**.
- Third pool `0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6`: supply=2, value `2,526,341,626,595,034,275` wei. Two buys cost 3.52 MNT then 5.50 MNT (supply 2→3→4, value `10,808,341,626,595,034,275` wei); `getSellPrice(subject,2)` equals the entire `pool.value`; `sellShares(subject,2)` leaves attacker net **+707,507,463,935,530,850 wei = 0.707507463935530850 MNT**.

### Economics (net of gas)

At pinned block gas base fee = 50 gwei:
- Per-pool attacker capital = 1.98 MNT (~$0.37 at MNT $0.187427).
- Pool 1 gross profit `0.5516206 MNT = $0.10339`; pool 2 gross `0.5462775 MNT = $0.10239`; pool 3 gross `0.7075075 MNT = $0.13262`; **combined 1.805405538 MNT = $0.33838**.
- Conservative 1,500,000 gas total at 50 gwei = `0.075 MNT = $0.01406`; all three pools net ≈ **$0.3243**. (Actual PoC test gas: 500,789 + 299,189 + 517,135 including test scaffolding.)
- Absolute profit is small because the three currently-vulnerable pools are small (MNT price $0.187); the bug is nevertheless a direct unprivileged value transfer, needs no oracle/timing/role, and is repeatable on any pool that reaches this supply/value configuration. A sweep of 7,441 observed subjects at the pinned block (sum of queried `pool.value` ≈ 40,837.58 MNT vs FanTech balance 42,088.35 MNT), searching 1-buy and multi-buy/sell sequences with exact wei math, found only these three pools with a positive round trip.

## PoC / reproduction

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_12/work/fan.tech/fuzz/test/FanTechExploit.t.sol` (`FanTechExploitTest`, 2/2 tests pass).
- Fuzz / invariant / positive-control evidence:
  - `.../fuzz/test/FanTechFuzz.t.sol`: 2×1,000-run fuzz round trips (exact and overpay) on four high-value live pools; unprivileged admin/initializer/replay calls all revert; invariant `5 runs × 200 depth = 1,000 calls` (`invariant_noProfit`, 522 buys / 478 sells, 0 reverts) on four sampled pools. Known-positive `VulnCurve` mock pays the whole balance and is detected by the same `RoundTrip` harness (+100 MNT).
  - `.../fuzz/test/GiftFuzz.t.sol`: 1,000-run Gift accounting fuzz (balance delta == creator liability delta == giver delta; tax 0); Gift solvency `balance 50,949.4 MNT >= liability 50,810.4 MNT` (surplus 139 MNT, no sweep path); invalid/expired signatures and all unprivileged admin paths revert; known-positive `VulnGift` (missing signature check) is detected (+100 MNT).
- Evidence logs: `.../work/fan.tech/fuzz/evidence/{poc_fan_tech.log,fuzz_fan_tech_1000.log,fuzz_gift_1000.log,invariant_fan_tech.log}`.
- Commands:
```
cd research/campaigns/remaining-defi-categories/waves/wave_12/work/fan.tech/fuzz
forge test --match-contract FanTechExploitTest --fork-url https://rpc.mantle.xyz --fork-block-number 104873971 -vv
forge test --match-contract FanTechFuzzTest --fuzz-runs 1000 --fork-url https://rpc.mantle.xyz --fork-block-number 104873971 -vv
forge test --match-contract GiftFuzzTest --fuzz-runs 1000 --fork-url https://rpc.mantle.xyz --fork-block-number 104873971 -vv
forge test --match-contract FanInvariantTest --fork-url https://rpc.mantle.xyz --fork-block-number 104873971 -vv
```

## Risks / limits

- Requires no role/allowlist: `buyShares`/`sellShares` are public; no `tx.origin` restriction. Capital is returned in the same call sequence and the round trip can be executed by an EOA or contract.
- The exact exploitable set at the pinned block is 2 of 7,441 observed subjects; a state change (new trades) can move other pools into/out of the vulnerable band. The PoC is pinned to block 104,873,971 and uses the deployed proxy/implementation code directly on a Mantle fork (no reimplementation).
- Gift contract was separately tested and is solvent/signature-gated; no Gift exploit found. Admin/owner/operator are EOAs (0xA6B6.../0x587441...), privileged paths excluded from the verdict.

## Falsifier

At block 104,873,971, a fork replay of `buyShares{value: getBuyPriceAfterFee(subject,1)}(0xd1ECf659e88d0195Dc59B5F888aFa375394642f4)` followed by `sellShares(0xd1ECf659e88d0195Dc59B5F888aFa375394642f4,1)` (or the 2-buy/2-sell sequence on 0x4B4B306A...) whose net MNT change (after gas) is ≤0; or a pinned read showing `getSellPrice` after the buy(s) is not capped at the full `pool.value` (e.g., ≤ the seller's pro-rata share). Any pinned state where `_getSupply`/`getSellPrice` returns a per-share value without the cap would also overturn the mechanism.
