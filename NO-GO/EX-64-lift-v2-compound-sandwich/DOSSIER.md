# LIFT V2 — permissionless `LaunchHook.compound` sandwich drains creator fee pending value on BIRDIE pool

**Campaign verdict:** EXTRACTABLE (confidence HIGH)  
**Protocol:** LIFT V2 (`lift-v2`, queue rank 622, prediction-launchpad track)  
**Chain:** Arc (chain id 5042), primary pin block **37571719**; live Robinhood Chain (4663) V4 deployment also discovered and recorded  
**Primary pin:** Arc block `37571719`; pool BIRDIE `0x5EEAc08de1E49a049281DA67Eae4b90AeB9D0087`, poolId `0xe27e6335685d6751b6b1819b66b35032e9ae58599136c4bbaa5a226ab16e662b`

## Addresses

| Role | Address |
|---|---|
| LaunchpadFactoryV4 (Arc) | `0x1ca37B3C40e89aaD48b5ad3352269c2293CFD3DA` |
| LaunchHook / exploit target (Arc) | `0xca55CDde6578F6f8113dd339520E13418Abc2acC` |
| LpVaultV4 (verified view-only receiver) | `0x4af0b733f722bf0369bfd17f1936163a4ce0f020` |
| FeeDistributor implementation | `0xbe2c9ea1c527cecb066d230dff7d6fc1b28ef24e` |
| Uniswap V4 PoolManager (Arc) | `0x8366a39CC670B4001A1121B8F6A443A643e40951` |
| Uniswap V4 StateView | `0xf3334192d15450cdd385c8b70e03f9a6bd9e673b` |
| USDC (Arc native ERC20 precompile, 6dp) | `0x3600000000000000000000000000000000000000` |
| EURC (second enabled quote) | `0xbef5f6d51cb62b58e6a8f77868681825c6fe21c1` |
| BIRDIE launched token (18dp) | `0x5EEAc08de1E49a049281DA67Eae4b90AeB9D0087` |
| BIRDIE poolId | `0xe27e6335685d6751b6b1819b66b35032e9ae58599136c4bbaa5a226ab16e662b` |
| BIRDIE fee distributor clone | `0x86551549D9B88675551d56DFF171AfEDab36ce75` |
| BIRDIE creator | `0x909bf9a18b8020194d5b4e327e6388b15f1d4a06` |
| Robinhood Chain V4 factory | `0xC739229Dc490EE67f3472604f4ADdd57178489C6` |
| Robinhood Chain V4 hook | `0x2c668601193e4A081DD82604785e436AFf6a2aCC` |
| Robinhood Chain LpVaultV4 | `0x7BaaB0Acf4f27F719996E6c64151Bdd9007B8464` |
| Robinhood Chain quote USDG | `0x5fc5360d0400a0fd4f2af552add042d716f1d168` |

Deployed bytecode pinned by hash + size in the PoC: LaunchHook runtime codehash `0x4ab6ea2220eabb882838be7c877e0e9cf53791295c43f68e5c24c8e96fac7ac7` (22,832 bytes), factory `0xea66f55fcf33d914e8512a7743b55d37157bf5c90fae6df9b4c18e3890fbddf6` (23,963 bytes), LpVaultV4 `0x2d1d387dc9fd36d5aa8a2c75c5d65e4c88294282c65871c6a7dbf12f6c503689` (562 bytes). Arc hook/factory source is unverified on the explorer/Sourcify; behavior was recovered via Panoramix/Heimdall decompilation, selector/event mapping and direct fork execution at block 37571719.

## Bug

`LaunchHook.compound(PoolKey,uint256 liquidityDelta,uint256 burnTokenAmount,uint256 maxQuote)` selector `0x3ded483f` is **permissionless** (no access control) and uses the pool's accumulated creator/trading fee pending balances to buy the launched token on the open pool and burn it / add locked liquidity:

- `arg6` (`liquidityDelta`) spends pending from the low bucket (`field_1792` / `pendingOf` low) to add a second locked LP position.
- `arg7` (`burnTokenAmount`) spends pending from the high bucket (`field_1920` / `pendingOf` high) to buy that token amount from the pool and send it to `0x…dEaD`.
- `arg8` (`maxQuote`) only caps the computed quote requirement; it is caller-supplied and gives no protection to the pool/creator because the attacker chooses it.
- The hook's internal swap passes `zeroForOne=true` (quote → launched token) with `sqrtPriceLimitX96` at/near `MIN_SQRT_PRICE` (effectively no meaningful slippage bound) and has no oracle/TWAP/min-out guard against same-block price manipulation.

Because the attacker can trigger `compound` themselves in the same transaction, they can:

1. Buy BIRDIE with a small amount of USDC (front-run leg), pushing price up.
2. Call `hook.compound(BIRDIE pool, L, B, maxQuote)` with parameters that spend almost all pending low/high fee balances (the hook then buys BIRDIE at the manipulated higher price and burns/locks it).
3. Sell the BIRDIE bought in step 1 into the hook's buy-induced price rise (back-run leg).

The attacker captures part of the quote value that the hook spends from pending fees; the creator/treasury pending fees receive fewer tokens burned/locked value than they would without the sandwich. No privileged role is required: the attacker only calls public `PoolManager.unlock/swap`, public `LaunchHook.compound`, and public `PoolManager.take/settle` paths in one transaction.

## Path (single transaction)

`LiftAttacker.attack(token=BIRDIE, frontQuoteIn=100e6, L=3.6e16, B=2.8e25, maxQuote=1e12)`:

1. `PoolManager.unlock` → `swap(PoolKey(USDC,BIRDIE,0,200,hook), SwapParams(zeroForOne=true, amountSpecified=-100e6, sqrtPriceLimit=MIN_SQRT), "")`: pay exactly **100 USDC** (100,000,000 raw, 6dp) and receive BIRDIE; BIRDIE is taken from PoolManager to attacker.
2. `LaunchHook.compound(BIRDIE pool key, liquidityDelta=3.6e16, burnTokenAmount=2.8e25, maxQuote=1e12)`: spends BIRDIE pool pending fees (low/high buckets) to add locked liquidity and buy/burn 28,000,000 BIRDIE (2.8e25 raw, 18dp) at the manipulated price.
3. `PoolManager.unlock` → `swap(... zeroForOne=false, amountSpecified=-all BIRDIE, sqrtPriceLimit=MAX_SQRT ...)`: sell all BIRDIE received in step 1 for USDC and take USDC out.

All three steps occur atomically in one transaction; no flash loan is needed because the 100 USDC front-leg capital is returned plus profit in the same transaction.

## Before / after state (Arc block 37571719, deterministic PoC)

**Before:**

- Hook USDC balance: `385,075,048` raw (385.075048 USDC). This is also the exact sum of hook obligations across all pools at pin (`pendingOf` low+high + `grossOf` low+high = hook USDC balance; EURC separately equals 42,971,900 raw).
- BIRDIE pending low: `56,958,626` raw (56.958626 USDC) — hook's `pendingOf` bucket.
- BIRDIE pending high: `56,958,626` raw (56.958626 USDC) — hook's `pendingOf` bucket.
- Hook total BIRDIE-pool pending: `113,917,252` raw (113.917252 USDC).
- Attacker USDC balance: `1,000,000,000,000` raw (1,000,000 USDC test capital).

**After `attack`:**

- Attacker USDC balance: `1,000,001,040,856` raw → **net profit `+1,040,856` raw = +1.040856 USDC** (gross, before gas).
- Attacker BIRDIE balance: `0` (all front-leg tokens sold).
- Hook USDC balance: `284,238,343` raw (down 100,836,705 raw net, because hook also collects swap fees from the attacker's two legs).
- BIRDIE pending low: `1,898,089` raw (spent 55,060,537 raw).
- BIRDIE pending high: `864,520` raw (spent 56,094,106 raw).
- Hook pending obligations decreased by `111,154,643` raw (111.154643 USDC); hook's USDC balance decreased by `100,836,705` raw. The difference is the swap fees paid by the attacker's legs into hook `grossOf`/pending accounting.
- The attacker's gain is financed by the fee-funded buyback/liquidity spend: pending creator fees lose 111.15 USDC of value while the attacker captures 1.04 USDC, and the hook pays the attacker's sell leg (plus fees) out of PoolManager liquidity.

## Economics

- **Gross profit:** `1,040,856` raw USDC = **1.040856 USDC** at 6 decimals, from 100 USDC front-leg capital (1.04% gross return per call).
- **Gas:** PoC internal `gasUsed = 371,351` (test attack call); add ~21,000 intrinsic transaction gas → ~392,351 gas. At pinned Arc block baseFee `20,000,000,000` wei (20 gwei) and historical priority ~`10,000,000,000` wei (30 gwei total) gas cost = 392,351 × 3e10 wei = `1.177053e16` wei = **0.01177 USDC** (18-dec native USDC gas token). At baseFee only, `7.847e15` wei = 0.00785 USDC. **Net profit after gas ≈ 1.029–1.033 USDC per call.**
- **Capital:** 100 USDC must be available for the duration of one transaction; returned atomically with profit; no lockup or flash-loan fee.
- **Bounds:** profit is bounded by pending fee balances in the target pool and pool liquidity. BIRDIE pending is 113.92 USDC; this single call consumes 111.15 USDC of pending and yields ~1.04 USDC. The hook has total USDC pending/gross obligations ~385.08 USDC and EURC ~42.97 EURC across 275 launched pools; 14 pools currently have non-zero pending in `poolStates` (top: CATTAX 182.12 USDC with 5%+5% creator tax, BIRDIE 113.92 USDC with 4%+4%, ARC 35.63 EURC with 2%+2%, UP/Up Only/UNCOOL/LIFT/JOAN/etc. smaller). A coarse grid on CATTAX (5%+5% tax) was negative in our sweep because its higher round-trip tax outweighed the larger pending; BIRDIE's lower 4%+4% tax is profitable at the tested grid. Other low-tax pools with enough pending (e.g. ARC/UP/LIFT/JOAN) are potential additional targets after re-optimizing parameters.
- **Cooldown:** compound records a 240-block cooldown per pool (`field_2368`) and reverts within it; an attacker can wait 240 blocks or target another pool, and can also call `settle`/`compound` after cooldown as pending accrues. The attack is still single-transaction atomic at any eligible block and does not need a victim transaction.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_13/work/lift-v2/poc/`

- `src/LiftAttacker.sol`: atomic attacker (`attack` + `unlockCallback`).
- `src/MockUSDC.sol`: local-fork stand-in for Arc USDC precompile (Arc's native USDC precompile cannot execute inside anvil/forge EVM). The test preserves the **exact pinned on-chain balances**: hook `385,075,048` raw USDC, PoolManager `2,448,687,895,055` raw USDC (from `eth_call balanceOf` on Arc at block 37571719). Hook/factory/PoolManager bytecode is untouched; hook codehash/size asserted in the test.
- `src/LiftExploit.t.sol`: `test_attack_Birdie()` runs the full sandwich, asserts hook codehash/size/distributor, profit `> 0`, exact gross `1,040,856` raw, no leftover token, pending buckets decreased, gas < 500k; `testFuzz_attackProfit(uint96)` fuzzes front-leg size 98–102 USDC with the same parameters (1,000 runs) and asserts profit `> 0` and zero leftover BIRDIE each run.

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/lift-v2/poc
FOUNDRY_FUZZ_RUNS=1000 forge test --use 0.8.28 --via-ir \
  --fork-url https://rpc.blockdaemon.mainnet.arc.io \
  --fork-block-number 37571719 -vv
```

Expected log (saved at `waves/wave_13/work/lift-v2/evidence/lift_poc.log`):

```
[PASS] testFuzz_attackProfit(uint96) (runs: 1000, μ: 1722910, ~: 1722605)
[PASS] test_attack_Birdie() (gas: 1826149)
Logs:
  attacker profit (raw USDC, 6dp) 1040856
  attacker gas 371351
  attacker USDC before 1000000000000
  attacker USDC after 1000001040856
  attacker BIRDIE after 0
  hook USDC before 385075048
  hook USDC after 284238343
  hook pending low before 56958626
  hook pending low after 1898089
  hook pending high before 56958626
  hook pending high after 864520
```

## Risks, limitations, and controls

- **Arc USDC precompile model change:** Arc's USDC at `0x3600…0000` is a chain-native precompile that cannot execute in a local fork (calls delegate to system contracts and revert/opcode-fail). The PoC replaces only that address with a standard ERC20 `MockUSDC` and seeds the exact pinned on-chain hook and PoolManager balances. All audited hook/factory/PoolManager/vault bytecode is deployed bytecode from Arc at block 37571719; the exploit path uses only standard ERC20 `balanceOf`/`transfer`/`sync`/`settle`/`take` semantics. This is a documented environment model change, not a model-only fuzz of formulas.
- **Unverified source:** LaunchHook/LaunchFactoryV4 are not verified on Arc explorer/Sourcify (metadata stripped). Selectors/functions were reconstructed from disassembly and Panoramix/Heimdall decompilation; the `compound` path was directly executed against deployed bytecode at the pin. `LpVaultV4` is verified view-only source.
- **Value size:** demonstrated net profit is ~1.03 USDC per call on BIRDIE, bounded by pending fees/liquidity; it is not a large protocol-TV L drain. The same hook holds ~385 USDC + 43 EURC of quote obligations across all pools; repeated calls on BIRDIE after cooldown or other low-tax pools could extract more. CATTAX's larger 182 USDC pending was not profitable in our coarse sweep because of its 5%+5% tax; a finer parameter search/larger capital could revisit it.
- **Cooldown and state:** BIRDIE `compound` has a 240-block cooldown; the PoC is at a block where `compound` is eligible. Pending fees may also be spent by a legitimate keeper before the attacker; attacker can trigger directly instead of relying on a victim, so mempool timing is not required. Any external actor can call `settle` first (permissionless) to move gross fees to pending if needed.
- **No privileged role:** launches/pause/owner/treasury roles are not used. The only requirement is paying gas and having 100 USDC front-leg capital for one transaction.
- **Other chains:** Robinhood Chain (4663) has a live V4 deployment with similar contract names but different bytecode hashes (factory 23,282 bytes, hook 23,315 bytes, LpVaultV4 562 bytes); the exploit was proven only on Arc. Arc is the DefiLlama-claimed chain.

## Discovery and lineage summary

- No prefetch address set existed. DefiLlama `projects/lift-v2/index.js` supplied Arc V4 factory/hook/LpVaultV4/distributorImplementation; frontend bundle `lift_config.js` supplied the Robinhood Chain V4 deployment; V1 prior generation (`lift-v1` adapter) supplied V1 factories/FeeLocker/LpVaultV3 and was accounted for in lineage.
- Arc factory created by EOA `0xe062...` at block 21077993; hook and distributor implementation created via Avalanche deterministic deployer `0x4e59...`; LpVaultV4 created by `0xe062...`; 12 distributor clones are 45-byte EIP-1167 proxies to `0xbe2c...`; 275 `TokenLaunchedV4` launches decoded (269 USDC, 6 EURC). Full lineage, codehash clusters and value-holding clusters are in `addresses/lift-v2.json`.
- Hook accounting at pin block 37571719 reconciled to the raw unit: sum of all pools' pending+gross obligations equals hook USDC balance 385,075,048 and hook EURC balance 42,971,900 exactly per quote token. Distributor Merkle/claim paths were also inspected; all 12 clones initialized; no separate direct-drain path found there.

**Suggested dossier path:** `extractables/lift-v2-compound-sandwich.md` (no EX number assigned; parent to assign).
