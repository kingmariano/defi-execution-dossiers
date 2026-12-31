# GoldMiner — perpetual 100%/day miner accrual + two-address referral cycle drains native S and discovered USDC miner pools

- **Protocol:** GoldMiner (DefiLlama slug `goldminer`, category Ponzi, track `services-tools`, queue rank 1332, wave 27 agent 16)
- **Chain:** Sonic (chain id 146), single chain, live
- **Pinned block:** `84537462` (`0x509f076`, timestamp `1798078304` = 2026-12-24T02:11:44Z)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign-scoped IDs from EX-01)
- **Dossier path:** `extractables/goldminer-miner-referral-drain.md`
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/goldminer/fuzz/` (`test/GoldMinerAudit.t.sol`, `src/Controls.sol`, `evidence/matrix_run.log`, `evidence/fuzz_run.log`, `evidence/economics.json`)

## Addresses (Sonic, block 84537462; all verified)

| Role | Address | Evidence / state at pin |
|---|---|---|
| Native S miner (DefiLlama TVL owner) | `0x112ab27F55B30619AFc9Db89bEf89990627DeCd5` | Verified `GoldMiner` solc 0.8.9 (407 lines), runtime hash `0x67604763…fe24d803`, 5,673 B. Created nonce 0 tx `0xa0f487…` block 16091717 from `0x0a327c…391` (2025-03-26). Balance **3,825,486,287,321,771,063 wei = 3.825486287321771063 S**. `owner()=0x0a327c…`, `recAdd=0x0a327c…`, `initialized=true`, `marketGold=72,765,825,114,790,902,572` (`0x3f1d424697b4f3b2c`), `GOLD_TO_HATCH_1MINERS=86400`, `PSN=10000`, `PSNH=5000`, `devFeeVal=7`. |
| GoldMinerUSDC #1 (missing value family) | `0x463e7241a203D2e42c39f369ba13f7AE38c5c17c` | Runtime hash `0x1fc53e59…818724a`, 7,159 B — **identical runtime to verified `GoldMinerUSDC`** `0xbb14…`. Created nonce 38 tx `0xdb1946…` block 17407008 (2025-04-01). **USDC balance 8,398,868 raw = 8.398868 USDC**; native 0; `initialized=true`, `marketGold=151,081,005,984`, `usdcToken=USDC`. Not counted by DefiLlama TVL. |
| GoldMinerUSDC #2 | `0xbb140C0698F526d10fC7De31dCC4370E60C83F95` | Verified `GoldMinerUSDC` solc 0.8.9 at same runtime hash `0x1fc53e59…`; created nonce 46 tx `0xb13f5a…` block 17422049 (2025-04-01). **USDC balance 550,768 raw = 0.550768 USDC**; native 0; `initialized=true`, `marketGold=1,236,106,273,851,908,918`, `usdcToken=USDC`. Not counted by DefiLlama. |
| Uninitialized 4th miner | `0x280764974948f6f14386785bbf9ca2fe259a6cfe` | Created nonce 35 tx `0x9c74fe…` block 17398581, constructor arg USDC; code 7,143 B, runtime hash `0xcd3010bd…bcad6f`. Slot 5 `initialized=false`, marketGold 0, USDC balance 0, native 0. No value; owner-only `seedMarket` unbounded/uninitialized but no funds at risk. |
| Gold Miner Pickaxe NFT | `0x3be279043c5e1ddab14b0bd6d7f21b0c9cd44d14` | Created nonce 60 tx `0x5a5aa0…` block 18188106, code 18,380 B. ERC-721 `name()="Gold Miner Pickaxe"`, `symbol()="PICKAXE"`, `totalSupply()=837`, `owner()=0x0a327c…`; payable `mint(uint256)` selector `0xa0712d68`; native 0, USDC 0. Peripheral collection, no value at pin. |
| Deployer / owner / recAdd | `0x0a327c7c9dd7ea7a78914bacb400149157839391` | EOA (`eth_getCode=0`), 5 creations at nonces 0/35/38/46/60; one of those creations per code-hash cluster, no factory/CREATE2, no child creations (EIP-161 nonce 1). `recAdd` receives 7% fee. |
| USDC token | `0x29219dd400f2bf60e5a23d13be72b486d4038894` | `symbol()="USDC"`, `decimals()=6` (standard Sonic USDC). |

## Lineage discovery (missing value-holding family)
DefiLlama's adapter (`projects/GoldMiner/index.js` at commit `cda4525c`, later migrated to `registries/friend-tech.js`, removed `ca9a0728`) counts only native S at `0x112a…` (`sumTokens2({ tokens: [nullAddress], owner: 0x112a…, chain: 'sonic' })`). Full deployer sweep of `0x0a327c7c9dd7ea7a78914bacb400149157839391` (Etherscan V2 Sonic `txlist`, 221 txs/5 creation txs) found **four additional contracts** created by the same EOA at nonces 35/38/46/60: two initialized **GoldMinerUSDC** pools holding **8.949636 USDC** (8.398868 + 0.550768) and an uninitialized variant (0 value), plus the 837-supply Pickaxe NFT. All four are in `addresses/goldminer.json` and audited here. There is no factory/proxy; all runtime hashes accounted for. DefiLlama TVL (3.82549 S ≈ $0.09749) reconciles exactly to the native S pool, but omits the more valuable USDC pools.

## Bug / root cause

`GoldMiner.sol` (`GoldMinerUSDC.sol` identical logic with `IERC20 usdcToken`):
- `GOLD_TO_HATCH_1MINERS = 86400` and `getGoldSinceLastHatch(adr) = min(86400, block.timestamp - lastHatch[adr]) * hatcheryMiners[adr]`. `buyGold` converts purchase gold `G` into `hatcheryMiners += G/86400` and `sellGold` pays accrued gold without consuming `hatcheryMiners`. A miner therefore produces **100% of its purchased gold every 24h forever** (the deployed economics claim "up to 8% daily" — actual code accrues 12.5× that). Liabilities are unbounded while the pool is a finite S/USDC balance: insolvent by design (SVC-10).
- `hatchGold(ref)` only blocks self-referral: `if (ref == msg.sender) ref = address(0);` then `referrals[msg.sender] = ref` and `claimedGold[ref] += goldUsed * 15 / 100` (15%). A second attacker-controlled address receives 15% referral gold on every hatch and can immediately `sellGold()` it. Combined with perpetual accrual, the attacker plus second address recover the deposit plus pool funds over multiple daily sells.
- `buyGold`/`sellGold` charge a 7% dev fee to `recAdd` (owner EOA); no sweep/admin withdraw exists (admin can only renounce/transfer ownership or `seedMarket` once, already initialized).

## Path (deployed code on Sonic fork, block 84537462)

1. Deploy/fund two attacker EOAs `A` (`0xA110…0001`) and `B` (`0xA110…0002`). Use `A` as depositor and `B` as referral.
2. On native `0x112a` (any of the three initialized miners): `A.call buyGold{value: A}(B)` with `A = 10%` of the pool (382,548,628,732,177,106 wei = 0.382548628732177106 S). `buyGold` computes `goldBought = calculateGoldBuy(msg.value, balance-msg.value)`, takes 7% dev fee, credits `A`'s gold, calls `hatchGold(B)`: `A` gets `hatcheryMiners = goldBought/86400`, `B` gets `claimedGold = 15% * goldBought`.
3. `B.sellGold()` immediately: sells only the referral gold, receives its curve value minus 7% fee. `A`'s miners remain intact.
4. Every 24h for 14 days: warp timestamp + 86400 and call `A.sellGold()`. `getGoldSinceLastHatch(A) = min(86400, elapsed) * miners = goldBought` every day (the same principal accrues again and again; `sellGold` resets `lastHatch` but **does not reduce `hatcheryMiners`**). Each daily sell receives `calculateGoldSell(hasGold)` minus 7% fee and increases `marketGold` by `hasGold`; the curve price decays but the harmonic payout series is positive.
5. Repeat the same sequence on the two USDC miners by approving and calling `buyGold(B, amount)` after funding `A` with USDC from an existing holder (`0x98a529…` in tests).

### Before / after state (measured in Foundry at block 84537462)

| Pool | Before | 10% deposit | 14-day total attacker profit (net of deposit) | Pool after | Owner 7% fees |
|---|---:|---:|---:|---:|---:|
| Native S `0x112a` | `3,825,486,287,321,771,063` wei (3.825486 S) | `382,548,628,732,177,106` wei | **`1,719,348,120,620,036,598` wei = 1.719348120620036598 S** | `1,921,152,480,481,175,667` wei | `184,985,686,220,558,798` wei |
| USDC #1 `0x463e` | `8,398,868` raw (8.398868 USDC) | `839,886` raw | **`3,774,834` raw = 3.774834 USDC** | `4,217,903` raw | (7% of USDC gold value) |
| USDC #2 `0xbb14` | `550,768` raw (0.550768 USDC) | `55,076` raw | **`247,541` raw = 0.247541 USDC** | `276,602` raw | (7% of USDC gold value) |

- Also verified: 1-day single-address no-referral round trip loses `7,407,266,925,752,633` wei (14% fees + curve), showing normal round-trip conservation fails only through perpetual accrual/referral; `beanRewards` preview equals `sellGold` gross value and payout = preview − 7% fee (`testMatrixRow04`, `testMatrixRow05`); two-address referral credit on a 0.05 S buy = `130,962,093,821,977,519` gold units and `B`'s immediate sale pays owner additional fee (`testMatrixRow07`).
- Fuzz: `testFuzz_nativeMinerProfit`, `testFuzz_usdcMinerAProfit`, `testFuzz_usdcMinerBProfit` each **1,000 runs** over deposit sizes 1%–50% of the pool with 14 daily sells → 3,000/3,000 positive profit. Patched control `GoldMinerPatched` (consumes `hatcheryMiners` on sell, no referral) yields **`-84,068,554,721,806,512` wei** over the same sequence; `VulnOpenMiner` known-positive control drains 2 ether. All 23 tests pass.

## Economics (pinned-block prices)

- **S price:** `$0.0254843/S` (implied by DefiLlama GoldMiner TVL `$0.09749 / 3.82549 S`; SonicScan showed ~$0.0268 on 2026-12-23). **USDC:** `$1.00`. **Sonic gas price:** 50 gwei (observed tx `gasPrice = 50,000,100,000 wei`); Foundry test gas is a conservative upper bound for the 16-tx sequence.
- **Native S path:** dep `0.3825486 S` (`$0.00975`); gross profit `1.7193481 S` (`$0.04382`); gas `1,226,586` × 50 gwei = `0.0613293 S` (`$0.00156`); **net ≈ `$0.0423`** in 14 days from a `$0.91`-total family capital package (this leg alone `$0.0098`).
- **USDC #1 path:** dep `0.839886 USDC`; gross profit `3.774834 USDC`; gas `1,898,917` × 50 gwei = `0.09495 S` (`$0.00242`); **net ≈ `$3.7724`**.
- **USDC #2 path:** dep `0.055076 USDC`; gross profit `0.247541 USDC`; gas `1,898,879` × 50 gwei = `0.09494 S` (`$0.00242`); **net ≈ `$0.2451`**.
- **Combined 14-day family extraction:** capital ≈ **`$0.905`**; gross ≈ **`$4.0662`**; gas ≈ **`$0.0064`**; **net ≈ `$4.06`** (≈449% over 14 days). All deposits are withdrawn progressively from pre-existing pool balances (attacker's principal is recovered and exceeded). No flash loan, oracle, slippage, or privilege needed.
- **Gates:** capital (deposit + gas, small) and a **14-day wall-clock wait**; existing miners/other attackers can also sell from the finite pool; the pool balance caps total extraction (native `3.825 S`, USDC `8.949636 USDC`). Attacker can compound faster by calling `hatchGold` daily (miners double daily) but the simple daily-sell strategy already proves net positive. Tiny absolute TVL on the DefiLlama-counted native leg (`$0.097`) makes the meaningful economics the **discovered USDC siblings** (`$8.95`), and the native leg is still positive after gas.

## Why this is unprivileged
- `buyGold`, `sellGold`, `hatchGold` are public with no access control. `recAdd`/owner `0x0a327c…` is an EOA that only takes the 7% fee and can transfer ownership/renounce; no sweep, pause, oracle or allowlist exists in the source. `seedMarket` is already initialized on all three funded miners, and the only uninitialized variant (`0x2807…`) holds 0 S/USDC. The second referral address is a normal attacker-controlled EOA. No flash loan, role, signature, or off-chain trust is required.
- This matches services-tools class **SVC-10** (Ponzi/high-yield insolvency, referral math & admin rug) and universal U-02/U-03/U-04/U-05/U-07/U-11: liabilities (perpetual 100%/day accrual + 15% referral) exceed assets, and an unprivileged actor can withdraw pool assets.

## Risks / limitations
- **Wall-clock and competition:** 14-day wait; other miners / earlier sellers can drain the pool first; an attacker can start anytime while `initialized` pools retain balance. The 1-day no-referral round trip is a loss; the exploit depends on the perpetual (unconsumed) miner stream and referral.
- **Absolute size:** DefiLlama TVL is only `$0.097` on native S; the important value is the undiscovered USDC pools (`8.949636 USDC`). USDC price assumed $1; if USDC depegged/blacklisted, USDC extraction value changes (but blacklist would also affect the token generally).
- **Owner EOA trust:** owner can call `renounceOwnership`/`transferOwnership`, cannot sweep pool funds; owner's 7% fee is disclosed. `recAdd` cannot redirect user miners or withdraw directly.
- **Uninitialized variant** `0x2807…` is owner-only `seedMarket` and holds no value at pin; if owner seeds it with funds later, same exploit template applies (not counted in current extraction).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_27/work/goldminer/fuzz
# SONIC_RPC defaults to https://rpc.soniclabs.com; pinned block is in setUp() = 84537462
forge test -vv                         # 23/23 tests, ~3.2s
forge test --no-match-test testFuzz -vv # 20/20 matrix + PoCs + controls
forge test --match-test testFuzz -vv    # 3 properties x 1,000 runs = 3,000 fuzz runs
```

Key tests: `test_nativeMiner14DayExtraction`, `test_usdcMinerA14DayExtraction`, `test_usdcMinerB14DayExtraction`, `testFuzz_nativeMinerProfit`, `testFuzz_usdcMinerAProfit`, `testFuzz_usdcMinerBProfit`, `test_positiveControl_openDrainDetected`, `test_positiveControl_patchedMinerNoProfit`, `testMatrixRow01`…`testMatrixRow15`. Logs and economics: `work/goldminer/evidence/{matrix_run.log,fuzz_run.log,economics.json,pinned_state.json,deployer_creations.json}`. Source snapshots: `work/goldminer/source/{GoldMiner.sol,GoldMinerUSDC.sol}`.

**Fix direction:** consume `hatcheryMiners` on sell (or accrue only a bounded/paid emission schedule funded by deposits), remove or cap/verify referral rewards and block cycles; add solvency invariant `liabilities <= pool assets`, cap payout <= funded budget, and disclose admin/fee authority.

## Provenance
Addresses/lineage: `addresses/goldminer.json`. Result: `waves/wave_27/results/goldminer.json`. No EX number assigned.
