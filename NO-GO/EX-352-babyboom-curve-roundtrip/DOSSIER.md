# BabyBoom — legacy pair linear bonding-curve round-trip drain

**Slug:** `babyboom` (queue rank 2267, Launchpad, prediction-launchpad track)
**Chain:** BounceBit mainnet (chain id 6001), pinned block **20697260** (hash `0x7090edc20d9393163919549f1391c792a11eea50a21097db477d2cdbcffe163b`)
**Verdict:** EXTRACTABLE — confidence HIGH
**CI PoC:** GitHub Actions run [52322182413](https://github.com/artsbykriss/web3-audit-defi-categories-snapshot/actions/runs/52322182413) (5/5 tests pass, 1,000 fuzz runs)

## Protocol
BabyBoom is the BounceBit Club meme-token launchpad (DefiLlama `babyboom`, deprecated 2026-09-15). Factory `0x0dB9ea3c097fC9fD709da54aA1eFcd6FFb3DdE2C` (TransparentUpgradeableProxy, current impl `0x7e2007DD5863Ff3A34D76C90F4Ae8EF4A4232339`) creates ERC20 memecoins and BeaconProxy bonding-curve pairs. 358 pairs exist: 18 legacy pairs use beacon `0x8E46A3348638555DE0D53beCB5e518977df31F80` -> impl **`0xAe5Eea92FbB3E6cc3a3cCa53D71eC34223318D63`** (live); 340 newer pairs use beacon `0x84E6b2F7D3f039B812379F0A10ebA20CEB0Fb5Cb` whose current impl `0xd5f2220E1c98e856546C91A1d92f91d612870094` is a shutdown implementation (`swap` selector 0x0a2eeb56 reverts `Forbidden`, `0xfcb509e0` sweeps balance only to fixed EOA `0x7081BBD9a65a60D3D89F8fbC7679235A120Ab99c`).

## Addresses
- Legacy pair impl: `0xAe5Eea92FbB3E6cc3a3cCa53D71eC34223318D63` (4,813 B runtime, keccak `0x01309522b98033260eec4d8ab6339e8e93afc969fd8ed52a77009100c4fc8b94`), beacon `0x8E46A3348638555DE0D53beCB5e518977df31F80` (owner `0xCDf40a96939014b1B14dE7A6aa395C3547294020`).
- Value-holding legacy pairs at pinned block (top 4; full list in `work/babyboom/evidence/state_pinned.json`):
  - `0x0EE6088C003c73cC072888aCdB9892B84a28664b`: **0.328601900185222503 BB** (token `0xe821e0367e02B09F146EF18D9F54F073ef409B75`, reserve1 10,659,559.125593213 tokens)
  - `0xA2d9876Cd7216bB350F8a2881a9B9Ad3250825Ae`: **0.0858588985581412 BB** (token `0x5Af2425B72F21DC9D25c4B2d4a00f353239e8E7A`, reserve1 10,711,283.751694571)
  - `0x030319245d557a4FF6B1128d7e07B7E93BC3Ef01`: **0.016 BB**
  - `0xa7dcddc1b07bb11bb31708cdf49074ded1c7756f`: **0.011 BB**
  - plus 14 other legacy pairs with dust -> total legacy **0.441470798743363703 BB**.
- Factory/beacons/tokens and all 358 pairs in `addresses/babyboom.json` and `work/babyboom/evidence/all_pairs_final.json`.

## Bug
`swap` on legacy impl 0xAe5E uses reserve0 initialized to a **virtual 50e18 BB** (`initialize` sets slot 0x37 = arg1 = 50e18 while the pair starts with 0 native balance; actual pair balance = net buys - sells). The buy branch computes:
```
outTokens = reserve1 * amountIn / reserve0;  reserve0 += amountIn; reserve1 -= outTokens;
```
The sell branch computes:
```
outBB = reserve0 * tokensIn / reserve1;     reserve1 += tokensIn; reserve0 -= outBB;
```
The denominator is `reserve0` instead of `reserve0 + amountIn`, and reserve0 includes the virtual 50e18 baseline. Hence the product `k = reserve0*reserve1` shrinks on each buy (`(R0+x)*(R0-x)/R0*R1 < R0*R1`), and a buy-then-sell round trip of `x` BB returns `x*(R0+x)/(R0-x) > x`. The contract pays the excess out of other users' net BB (its actual native balance B), so profit approaches the entire pair native balance B at optimal `x` solving `2x^2 + B*x - B*(R0) = 0` (R0 = 50e18 + B).

## Path (single atomic attacker call sequence)
1. Attacker calls legacy pair `swap(true, x, 0, type(uint256).max)` with `msg.value = x` BB (selector `0x59542ca9`, signature `swap(bool,uint256,uint256,uint256)`). Pair accepts x, mints/transfers `out = R1*x/R0` memecoin tokens to attacker, updates reserves.
2. Attacker calls `token.approve(pair, out)`.
3. Attacker calls `swap(false, out, 0, max)` with value 0. Pair pulls tokens via `transferFrom(caller, pair, out)`, pays `outBB = (R0+x)*out/(R1-out)` native BB to attacker, ending with `outBB - x ≈ B` and pair balance 0-1 wei.
All can be executed by an attacker contract in one transaction; no role, signature, oracle, or timing condition.

## Before / after state (pinned block 20697260)
- Pair `0x0ee6`: before native balance `328,601,900,185,222,503` wei BB, reserve0 `50.328601900185222503e18`, reserve1 `10,659,559.125593213e18` tokens; attacker capital `x = 2.794616079539513687 BB`; attacker `swap(true,x,...)` receives `591,897,533,578,720,742,327,643` token wei; sell returns `3,123,217,979,724,736,190` wei; profit `328,601,900,185,222,503` wei; pair balance after `0-1` wei.
- Pair `0xa2d9`: before `85,858,898,558,141,200` wei; `x = 1.445034192369335070 BB`; sell returns `1,530,893,090,927,476,270` wei; profit `85,858,898,558,141,200` wei; pair balance after 0-1 wei.
- Shutdown impl `0xd5f2` pairs (340, total `39,441,795,471,400,010` wei): swap reverts `Forbidden`; sweep `0xfcb509e0` sends only to fixed `0x7081...` EOA (no attacker profit).

## Economics
- Extractable: `441,470,798,743,363,703` wei = **0.441470798743363703 BB** across 18 live legacy pairs. At explorer BB price `$0.00313865` (block stats at pin) ≈ **$0.001386** total; top-4 pairs ≈ $0.001386.
- Capital: `x ≈ 2.7946 BB` for `0x0ee6` (or `1.4450 BB` for `0xa2d9`) upfront, returned atomically in same tx; no flash loan needed.
- Gas: BounceBit gas price ~`10.01 gwei` = `10.01e-9 BB/gas`; conservatively 500k gas => `0.005 BB` per pair, or ~`0.02 BB` for top-4 pairs. Profit `0.441 BB` minus gas ~`0.42 BB` remains positive. Net positive after gas, though absolute USD value is very small (~$0.0013).

## PoC
- `work/babyboom/fuzz/test/BabyBoom.t.sol` (exact runtime etched + hash asserted; `test_poc_old_pair_0ee6_drains_balance`, `test_poc_old_pair_a2d9_drains_balance`, `testFuzz_roundTrip_profitable` 1000 runs, `test_new_impl_shutdown_and_sweep`; `test_exact_runtime_hashes`).
- CI artifacts: `work/babyboom/ci-artifacts/run-52322182413/audit-ci-w46-babyboom-poc2/ci-run-poc2.log`.

## Risks / caveats
- Absolute value is tiny (~$0.0014), all legacy-pair tokens are test tokens (`TestToken2..18`/`EVNT`) with no external market; exploit targets native BB only.
- Newer 340 pairs are already shutdown (impl 0xd5f2); their `0.03944 BB` dust is only sweepable to fixed `0x7081...` EOA, not attacker.
- Team multisig `0x8B7590Af...` (4 owners threshold 1 at setup; holds 11,282.04 BB + Bitswap LP tokens) and EOA `0x7081...` (12,175.3348 BB) are privileged/off-chain; not part of unprivileged path.
- Beacon `0x8e46` is owner-upgradable by `0xCDf40a...`; if owner upgrades it to a fixed/shutdown impl, the legacy pairs stop being exploitable (falsifier).

## Reproduction
```bash
# from workspace root; CI job:
bash ci/ci_heavy.sh --wave 46 --slug babyboom --job poc2 --timeout 20 \
  --command 'set -o pipefail; cd fuzz && forge test --match-contract BabyBoomTest -vv | tee ../evidence/ci-babyboom-poc.log'
# local:
cd fuzz && forge test --match-contract BabyBoomTest -vv
```
