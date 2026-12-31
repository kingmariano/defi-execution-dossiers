# ApplePie — 100%/day miner accrual + two-address self-referral cycle drains every live ApplePie miner pool

- **Protocol:** ApplePie (DefiLlama `Farm`, track `farm-leverage`, queue rank 1271, wave 26 agent 11)
- **Chain:** BNB Smart Chain (chain id 56), single chain, live
- **Pinned block / fork block:** `141129507` (timestamp `1798076067` = 2026-12-24 ~00:14 UTC)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/applepie/fuzz/test/ApplePieAudit.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/applepie/fuzz/evidence/forge_test.log` (7 tests PASS: 5 fork extraction tests at block 141129507, pinned state snapshot, 1,000-run fuzz)
- **Address set / lineage:** `addresses/applepie.json`

## Addresses (BSC, verified)

The DefiLlama adapter lists only `0xBc47…` (native), `0x4356…` (CAKE), `0x6E8e…` (USDT), `0x77F7…` (staking owner / Pie), Pie token `0x574f…` and pair `0xf11A…`. Deployer CREATE sweeps found the missing families created by the same two deployers (full lineage in `addresses/applepie.json`):

| Role | Address | Code / state at pin 141129507 | Balance at pin |
|---|---|---|---|
| **ApplePieBusd miner (old gen, primary USD pool)** | `0x80ba0231ef8264467b38a7858672ef17664e43ae` | verified ApplePieBusd solc 0.8.9, runtime 8,409 B, hash `0x209fa6…`; creator `0x4950…` nonce 2; `acceptingToken=BUSD 0xe9e7CEA3…`; owner/recAdd `0x4950…`; initialized=true; marketPie=2,536,046,382,810; `Pies_TO_Oven_1MINERS=86400`, devFee=4%, referral `/5` (20%) | **1,962,215,077,195,952,538 raw BUSD (1.962215077195952538 BUSD)** |
| ApplePieCake CAKE miner (current adapter) | `0x4356c2d63e9376024e7E953e18cfC7125e643eE5` | verified ApplePieCake solc 0.8.4, runtime 4,136 B, hash `0xfbd9f7…`; creator `0x9d4b…` nonce 1; acceptingToken=CAKE `0x0E09FaBB…`; owner/recAdd `0x9d4b…`; initialized=true; marketPie=27,446,211,308,818 | **1,053,939,970,173,686,363 raw CAKE (1.053939970173686363 CAKE)** |
| ApplePieCake USDT miner (current adapter) | `0x6E8e3F4C058C5e0422E971CE27B0fc91175F4018` | same runtime hash `0xfbd9f7…`; creator `0x9d4b…` nonce 2; acceptingToken=USDT `0x55d39832…`; initialized=true; marketPie=12,684,209,781,363,832 | **74,245,198,636,599,924 raw USDT (0.074245198636599924 USDT)** |
| ApplePieCake Pie miner (current adapter) | `0x77F7285d23ca4A9FdAe238d29a20a38482d9B4B7` | same runtime hash `0xfbd9f7…`; creator `0x9d4b…` nonce 3; acceptingToken=Pie `0x574f…`; initialized=true; marketPie=1,458,786,523,018,879,485,544,303,656,179,660,292,065,715,451 | **18,432,314,501,115,356,059,059 raw Pie (18,432.314501115356059059 Pie)** |
| ApplePie native miner (current adapter) | `0xBc4719D9F347EB1d9551d71862d2Cb4db99916f9` | verified ApplePie solc 0.8.4, runtime 2,620 B, hash `0xaf7811…`; creator `0x9d4b…` nonce 0; owner/recAdd `0x9d4b…`; initialized=true; PIES_TO=86400, devFee=3%, referral `/5` (20%); marketPies=464,759,155,223,188,467,405,669,014 | **323,752,896,762,320 wei (0.000323752896762320 BNB)** |
| **ApplePie old native miner (hidden lineage)** | `0xcb84b415bd61839d4af48f2926aa05d4039429c2` | verified ApplePie solc 0.8.9, runtime 5,663 B, hash `0x5d619c…`; creator `0x4950…` nonce 0; owner/recAdd `0x4950…`; initialized=true; **PIES_TO_OVEN_1MINERS=1080000** (8%/day), devFee=3%, **referral `/8` (12.5%)**; marketPies=1,377,224,518,338,390 | **17,242,141,039,563,796 wei (0.017242141039563796 BNB)** |
| ApplePieCake CAKE miner (old gen, hidden) | `0xe14cfe7b3a155ea27ed24a3301b1a061499c24c9` | verified ApplePieCake solc 0.8.9, runtime 8,409 B, hash `0xe6d9a4…`; creator `0x4950…` nonce 1; acceptingToken=CAKE; initialized=true; marketPie=1,567,404,809,592 | **358,693,318,884,247,157 raw CAKE (0.358693318884247157 CAKE)** |
| ApplePieCake Burger miner (hidden) | `0x28d131d4e7daf8a9b3914577489e7353a3f8ba9f` | runtime hash `0xfbd9f7…`; creator `0x9d4b…` nonce 40; acceptingToken=Burger `0x3b4c…`; owner/recAdd `0x9d4b…`; initialized=true; marketPie=90,063,877,102,455 | **1,912,849,988,574,598,827,754,955 raw Burger (1,912,849.988574598827754955 Burger)** — no DEX pair |
| Burger ERC20 (hidden collateral) | `0x3b4c831c4006bf4d441b1b5e19a5170884cec675` | verified Burger solc 0.8.4, runtime 3,638 B, hash `0xf24476…`; creator `0x9d4b…` nonce 39; supply 1e27; owner `0x9d4b…` holds 417,833,293.9176 Burger; dead 300,000,000 Burger; no WBNB/USDT pair (DexScreener 0 pairs) | — |
| Pie ERC20 | `0x574f75bc522CB42ec2365dc54485D471f2eFb4B6` | verified ApplePie ERC20 solc 0.7.5, runtime 4,320 B, hash `0x82e3a5…`; fixed supply 1e27; owner=0; creator `0x4950…` nonce 20 at block 29175045 tx `0x34fd09…` | — |
| Pie/WBNB PancakePair | `0xf11A3f0EdB8D7B2ef36A4acDCf50D9214eC23FD1` | PancakePair hash `0x60e4bc…`; factory `0xcA143Ce…` getPair(Pie,WBNB); reserves 1,256.854 Pie / 67,629,967,892,482 wei WBNB; no protocol-owned value | — |
| Old ApplePie tokens (dead, no pairs) | `0x7c3e427c60c5e833fe4e9c19034e66d660b13255`, `0xc6e4534bbfd4de9284fa2e40fc12bcfa9d8c3a89` | old ERC20s created by `0x4950…` nonces 12 and 19; owner `0x4950…` holds 100% of supply (1e24 / 1e27); Pancake V2 getPair(WBNB/USDT)=0; no value | — |

**Deployers (lineage):** `0x9d4b564b32057cDBD452750f4D4F08240d68357e` (EOA, nonce 81, 6 CREATEs: nonces 0-3,39,40) and `0x4950a22D37c076869d76f4dB32c7310b4Fdd249C` (EOA, nonce 56, 6 CREATEs: nonces 0,1,2,12,19,20). Every nonce address was computed as `keccak256(rlp(sender,nonce))[12:]` and checked with `eth_getCode`; the only CREATEs with code are listed above. **No other code-bearing family exists.**

## Bug / root cause

ApplePie is a BSC miner/Ponzi family with the same deployed logic in two compiler generations:

1. **Unbounded perpetual daily pie accrual (100%/day, or 8%/day in old native).** In `ApplePie` and `ApplePieCake`/`ApplePieBusd`, `buyPies`/`ovenPie` converts purchased pie credit `P` into `ovenryMiners[user] += P / PIES_TO_OVEN_1MINERS` and sets `lastOven = block.timestamp`. `getPieSinceLastOven(adr) = min(PIES_TO_OVEN_1MINERS, block.timestamp - lastOven[adr]) * ovenryMiners[adr]`. For all modern miners `PIES_TO_OVEN_1MINERS = 86400`, so after 86,400 s the user accrues `P` again **every day forever** (sellPies resets lastOven but leaves `ovenryMiners` untouched, so the same `P` accrues again each day; even without compounding). The old native miner `0xcb84…` uses `1080000` s = 8%/day of `P`, also perpetual. Liabilities are unbounded while each contract holds only a finite pool.
2. **Two-address self-referral (20%, or 12.5% old native).** `ovenPies`/`heatPie` only zeroes `ref` when `ref == msg.sender` (`if(ref == msg.sender) ref = address(0)`), then stores `referrals[msg.sender] = ref` and immediately credits `claimedPies[referrals[msg.sender]] += pieUsed/5` (modern) or `/8` (old native). Any attacker can pass a second address they control as `ref`; that address calls `sellPies()` immediately and receives 20% (12.5%) of the deposited pie value from the pool, while the attacker keeps the full miner stream.
3. **`ApplePieCake`/`ApplePieBusd.ovenPie` balance-input bug.** `calculatePieBuy(amount, acceptingToken.balanceOf(address(this)) - amount)` is evaluated **before** the tokens are transferred in, so `contractBalance` is understated by `amount` (uses `B - A` instead of prior `B`). The quote simplifies to `marketPie * A / B` instead of the native `marketPie * A / (B + A)` — up to 2× over-credit when `A` approaches `B` (`A > B` reverts in SafeMath). `transferFrom` return values are also unchecked, but the live accepting tokens (BUSD/USDT/CAKE/Pie) revert on failure so there is no silent-failure path with current tokens.

The constant-product `calculateTrade(rt,rs,bs) = bs*rt/(rs+rt)` is standard, but combined with unlimited daily accrual + self-referral it makes every deposit a claim on the existing pool balance. All eight miners are initialized and hold real value; all are exploitable by any public caller with no role.

## Path (deployed bytecode, fork block 141129507)

1. Attacker deposits `A` with a second controlled address as `ref`: `buyPies{value:A}(ref)` on a native miner, or `ovenPie(ref, A)` on a token miner after approving `A`.
2. `ref` immediately calls `sellPies()`; `claimedPies[ref]` is the 20% (or 12.5%) referral credit; the contract pays `97%`/`96%` of `calculatePieSell` to `ref` and sends the dev fee to `recAdd`.
3. Attacker calls `sellPies()` **once per day**: after 1 day `getPieSinceLastOven` returns `86400 * (P/86400) = P` (or `86400 * (P/1080000) = 0.08P` old native); `sellPies` sends the pool's `AcceptingToken`/BNB, resets `claimedPies=0/lastOven=now`, adds `hasPies` to `marketPie`, but leaves the miner stream alive. The same claim repeats every day until the pool is drained.
4. Repeating 7 days drains a large fraction of each pool; exact fork results are below.

## Before / after state (fork block 141129507)

| Pool | Before balance | Attacker deposit A | Profit after period | Pool after | Test gas |
|---|---:|---:|---:|---:|---:|
| **BUSD miner 0x80ba (hidden)** | `1,962,215,077,195,952,538` raw BUSD | `1,785,615,720,248,316,809` (`A=91%B`) | **+1,188,342,438,135,534,615 raw BUSD** (7 daily sells) | `578,533,086,984,491,445` raw | 1,266,228 |
| CAKE miner 0x4356 (current) | `1,053,939,970,173,686,363` raw CAKE | `959,085,372,858,054,590` (`A=91%B`) | **+638,279,467,098,202,613 raw CAKE** (7 daily sells) | `310,740,219,829,650,855` raw | 1,253,399 |
| CAKE miner 0xe14c (hidden old) | `358,693,318,884,247,157` raw CAKE | `326,410,920,184,664,912` (`A=91%B`) | **+217,229,241,615,528,800 raw CAKE** (7 daily sells) | `105,755,967,052,990,367` raw | 1,258,458 |
| Native miner 0xBc47 (current) | `323,752,896,762,320` wei BNB | `174,826,564,251,652` (`A=54%B`) | **+158,389,034,779,256 wei BNB** (7 daily sells) | `149,813,427,972,089` wei | 726,744 |
| Native miner 0xcb84 (hidden old, 8%/day) | `17,242,141,039,563,796` wei BNB | `5,689,906,543,056,052` (`A=33%B`) | **+2,413,101,481,131,960 wei BNB** (30 daily sells) | `14,407,733,866,546,797` wei | 2,334,866 |
| USDT miner 0x6E8e (current) | `74,245,198,636,599,924` raw USDT | `A=91%B` (simulated) | **+44,963,837,753,073,919 raw USDT** (7 daily sells) | `21,890,211,965,137,944` raw | not separately forked (same runtime) |
| Pie miner 0x77F7 (current) | `18,432,314,501,115,356,059,059` raw Pie | `A=91%B` (simulated) | +11,162,844,384,030,285,951,096 raw Pie (7 daily sells) | — | same code; Pie pair has only 1,256.85 Pie liquidity |
| Burger miner 0x28d1 (hidden) | `1,912,849,988,574,598,827,754,955` raw Burger | `A=91%B` (simulated) | +1,158,446,311,837,847,424,145,469 raw Burger (7 daily sells) | — | Burger has no DEX pair; economic value currently unrealized |

**Snapshot values at block 141129507:** native current BNB `323,752,896,762,320` wei, marketPies `464,759,155,223,188,467,405,669,014`; CAKE current `1,053,939,970,173,686,363` raw, marketPie `27,446,211,308,818`; USDT current `74,245,198,636,599,924` raw, marketPie `12,684,209,781,363,832`; Pie current `18,432,314,501,115,356,059,059` raw, marketPie `1,458,786,523,018,879,485,544,303,656,179,660,292,065,715,451`; Burger current `1,912,849,988,574,598,827,754,955` raw, marketPie `90,063,877,102,455`; native old `17,242,141,039,563,796` wei, marketPies `1,377,224,518,338,390`; CAKE old `358,693,318,884,247,157` raw, marketPie `1,567,404,809,592`; BUSD old `1,962,215,077,195,952,538` raw, marketPie `2,536,046,382,810`; initialized packed values all have low byte `0x01`.

## Economics (pinned-block prices)

DefiLlama coins prices at pin (2026-12-24): BNB `$452.4257`, BUSD `$1.002767`, CAKE `$1.448405`, USDT `$0.999172`; BSC gas price `50,000,000 wei` (0.05 gwei).

- **BUSD 7-day path:** deposit `1.785615720248316809 BUSD ≈ $1.7906`; profit `1.188342438135534615 BUSD ≈ $1.1916`; gas `1,266,228 × 50,000,000 wei = 6.33114e13 wei = 0.0000633114 BNB`; gas USD ≈ `$0.02864`; **net ≈ +$1.16**; principal is recovered by the daily sells (total output 2.973958158383851517 BUSD > deposit).
- **CAKE current 7-day path:** deposit `0.95908537285805459 CAKE ≈ $1.3891`; profit `0.638279467098202613 CAKE ≈ $0.9245`; gas `1,253,399 × 50,000,000 wei = 6.266995e13 wei ≈ $0.02835`; **net ≈ +$0.90**.
- **CAKE old 7-day path:** deposit `0.326410920184664912 CAKE ≈ $0.4730`; profit `0.2172292416155288 CAKE ≈ $0.3146`; gas `1,258,458 × 50,000,000 wei ≈ $0.02846`; **net ≈ +$0.29**.
- **Native current 7-day path:** deposit `0.000174826564251652 BNB ≈ $0.0791`; profit `0.000158389034779256 BNB ≈ $0.07166`; gas `726,744 × 50,000,000 wei = 3.63372e13 wei ≈ $0.01644`; **net ≈ +$0.055**.
- **Native old 30-day path:** deposit `0.005689906543056052 BNB ≈ $2.574`; profit `0.00241310148113196 BNB ≈ $1.0917`; gas `2,334,866 × 50,000,000 wei = 1.167433e14 wei ≈ $0.05281`; **net ≈ +$1.04** (8%/day × 30 days plus 12.5% referral).
- **Gate:** capital + wall-clock wait only; no role, allowlist, signature, oracle, flash loan, bridging or slippage required. Pool balance caps total extraction (~$11.6 liquid across all live pools at pin, plus illiquid Burger/Pie). Other sellers can race the same pool; the exploit is repeatable per day until the pool balance is exhausted. Trigger: anyone calls buyPies/ovenPie with a second address as `ref`, then sells daily.

## Why this is unprivileged

`buyPies(address)`, `ovenPie(address,uint256)`, `heatPie(address)`, `ovenPies(address)`, `sellPies()` are public on all miners with no access control. The `ref` is an ordinary second EOA/contract. Owners/recAdd (`0x9d4b…`, `0x4950…` EOAs) only receive dev fees and can call `seedMarket` (already initialized: marketPie nonzero, so `seedMarket` reverts) or `setAcceptingToken` (never needed). No privileged action is used. The contracts are insolvent Ponzi designs: liabilities (unbounded daily pie accrual + referrals) exceed pool assets.

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/applepie/fuzz
BSC_RPC=https://bsc-dataseed.binance.org forge test --fuzz-runs 1000 -vv
```

`forge_test.log` at fork block 141129507: **7/7 PASS**:
- `test_pinned_state_snapshot` — logs exact balances/marketPie/initialized at block 141129507 for all 8 miners.
- `test_busd_old_7day_extraction` — PASS, profit `1,188,342,438,135,534,615` raw BUSD; pool after `578,533,086,984,491,445`.
- `test_cake_current_7day_extraction` — PASS, profit `638,279,467,098,202,613` raw CAKE; pool after `310,740,219,829,650,855`.
- `test_cake_old_7day_extraction` — PASS, profit `217,229,241,615,528,800` raw CAKE.
- `test_native_current_7day_extraction` — PASS, profit `158,389,034,779,256` wei BNB.
- `test_native_old_30day_extraction` — PASS, profit `2,413,101,481,131,960` wei BNB.
- `testFuzz_native_current_dailyProfit(uint16 bps)` — **1,000 runs PASS**, bps in [100,900] of pool (100 runs earlier plus 1000 runs final), every run 7-day profit > 0 on the deployed native miner at fork block.

The fork uses the real deployed bytecode at mainnet addresses (no reimplementation). The Python cross-check `work/applepie` simulation (optional) matched `calculatePieSell` on-chain to the wei for all 8 miners.

## Risks / limitations

- **Tiny absolute TVL:** DefiLlama reports only $1.74 for the original adapter set; lineage adds hidden pools: liquid TVL at pin ≈ BUSD $1.97 + CAKE $2.05 + BNB $7.95 + USDT $0.07 ≈ **$12.0**, plus illiquid Pie/Burger. The BUSD/CAKE/native-old paths are net-positive after gas ($0.29–$1.16), but absolute profit is small.
- **Wall-clock / pool competition:** daily sells require waiting at least 1 day per sell; other miners can withdraw first; existing `ovenryMiners` from historical users may claim/sell and drain the same pool (our fork test starts from exact pinned state with no other action and confirms profit when attacker is first). Native old needs ~30 days for its 8%/day rate to overcome referral/fees/price impact; current-generation miners profit after 1 day (1%-frac already positive over 7 days).
- **Pie/Burger/old tokens:** Pie has a very thin pair (1,256.85 Pie / 0.0000676 WBNB; no DexScreener pairs), Burger has no pair, and old Pie tokens are 100% owner-held with no pairs; their miner payouts are illiquid/unrealizable today.
- **Owners:** `0x9d4b…` and `0x4950…` are EOAs and own/recAdd the miners; they cannot sweep the pool via owner functions (no sweep/withdraw exists), only receive dev fees via `recAdd` on each trade and can `setAcceptingToken` / transfer ownership. No admin path used.

## Fix direction

Replace perpetual miner accrual with a funded, decaying emission budget (`sum pending <= reward budget`); cap or remove referral bonuses and enforce `ref != msg.sender` at credit/claim; in ApplePieCake use pre-transfer balance (`acceptingToken.balanceOf(address(this))`) or measure post-transfer received, and require `A <= B`; check `transferFrom` return values (SafeERC20); add an explicit solvency invariant and a pause/exit migration for depositors.
