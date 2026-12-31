# Robin — RobinLand spot-price oracle manipulation (discounted plot purchase)

- **Protocol:** Robin (`robin`, dotrobin.xyz) — ENS-standard naming layer on Robinhood Chain 4663 + the Forest (RobinLand plots, RobinForest perches/rewards, ROBIN token, controllers)
- **Campaign / queue:** remaining-defi-categories, wave 63, agent 7, rank 3112, track `services-tools` (Domains)
- **Verdict:** EXTRACTABLE / HIGH (no EX number assigned; parent assigns)
- **Chain:** Robinhood Chain, chainId 4663
- **Pinned block:** 149350000 (timestamp 1798580202; ETH/USD feed answer 153852030140 = $1,538.5203014/ETH, updatedAt 1798578558)

## Affected addresses (verified on-chain at block 149350000)

| Contract | Address | Notes |
|---|---|---|
| RobinLand (ERC-721 plots & sale) | `0xC492196998a04F716Fad2427cfCb58DD798f7385` | 15,995 B runtime; `0x8229435f321e93306060018160dc71243f167a26e01d31794bf9748f866600f9`; owner Safe `0xD0d82499Bfbbc5D92d31BDc46d31d1Fd3eA50a71`; holds 0 ROBIN/ETH at pin |
| RobinForest (perches/rewards) | `0x61011787860C7d06bBDb82F48261c2dcB28bb9EC` | 15,657 B; holds 66,358,145.698141025311614767 ROBIN + 0.01428970104206128 ETH at pin; owner Safe |
| ROBIN (current token) | `0x627869916E7a9DB463679cAb838A614D8F09cad1` | PonsV2LauncherToken, 1B fixed supply 18 dec; deployer immutable `0x0BC2...`; canonical per repo/site/docs; deployed via PonsV2LaunchFactory |
| ROBIN (old, DefiLlama record) | `0x4f3b422051a7d183a017898179961c9e9d50ac7c` | pre-relaunch token still in DL `address`; snapshot block 57003326 distributed new token 1:1; not used by current Land (uses 0x6278) |
| RobinQuote library | inlined into RobinLand/RobinForest | `RobinQuote.weiToRobin` reads `IStateView.getSlot0(poolId)` spot |
| Uniswap v4 PoolManager | `0x8366a39CC670B4001A1121B8F6A443A643e40951` | holds all v4 pool balances (17,898+ ETH at pin) |
| Uniswap v4 StateView | `0x0284Cb0bcbaa8B87A8AA409D0e41afA7a76355F2` | returns `sqrtPriceX96` |
| ETH/USD Chainlink feed | `0x78F3556b67E17Df817D51Ef5a990cDaF09E8d3A9` | 8 decimals, maxFeedAge 36h |
| PonsV2MemeHook | `0xE5e702641Ea86F4ae6cC3cDaeD2B886f976Be044` | pool hook for ETH/ROBIN pool |
| ETH/ROBIN v4 poolId | `0xeacaf4b5c3744dd99cf3dcde50051e0b7f9b3d3489cdf1dab9c347949808f34d` | `keccak256(abi.encode(PoolKey{currency0:0,currency1:0x6278...,fee:0,tickSpacing:200,hooks:0xE5e7...}))` verified |

Source of truth: `dotrobinxyz/robin` repo `contracts/contracts/robin/RobinLand.sol`, `RobinQuote.sol`, `RobinForest.sol`; deployment record `contracts/deployments/robin-robinhood.json`; on-chain Blockscout creator/creation records and RPC code/hash checks.

## Bug

`RobinLand.quote(plotId)` computes the ROBIN amount for a plot as:

```
usdCents -> USD wei via Chainlink ETH/USD feed (correct freshness/sign checks)
wei -> ROBIN via RobinQuote.weiToRobin:
  (uint160 sqrtPriceX96,,,) = stateView.getSlot0(poolId);
  q = weiAmount * sqrtPriceX96 / 2^96;
  robinAmount = q * sqrtPriceX96 / 2^96;   // (sqrtP/2^96)^2 = ROBIN per ETH
```

`RobinQuote` reads the **Uniswap v4 ETH/ROBIN spot price** from `StateView.getSlot0` with **no TWAP, no deviation bound, no independence from the same-transaction pool state**. `RobinLand.buy` calls `quote(plotId)` and pulls exactly that ROBIN amount from the buyer (`maxRobin` is only an upper bound chosen by the buyer). The same `RobinQuote.usdCentsToRobin` path is used by `RobinForest.quoteWater`/`water` (watering cost $2 in ROBIN).

Because the quote is computed from the live, manipulable spot price:
1. Attacker swaps ETH -> ROBIN through the v4 PoolManager (exact-input ETH; takes ROBIN out), pushing ROBIN's price up (ROBIN per ETH down).
2. In the same transaction, calls `RobinLand.buy(plotId, species, type(uint256).max)`. The plot's USD price is converted to ROBIN at the now-manipulated expensive-ROBIN spot, so the buyer pays far fewer ROBIN.
3. Attacker sells the remaining ROBIN back to the pool for ETH, recovering most of the capital. Net ETH cost is far below the Chainlink USD value of the purchased plots.

There is no role, allowlist, timelock or pause gate on `buy`; the attack is atomic and repeatable while plots are `available` (released and unsold; 226 released-unsold at pin, 5 Aurora + 28 Highland etc).

## Attack path (single transaction)

```
unlockCallback(ethIn, want):
  1. PoolManager.swap(ETH/ROBIN, zeroForOne=true, amountSpecified=-ethIn) -> receive ROBIN
  2. PoolManager.sync/settle ETH; take ROBIN
  3. for id in available plots (highest price first):
        (q,cents) = land.quote(id)        # uses manipulated spot
        robin.approve(land); land.buy(id, species, max)
        land pulls q ROBIN; burns q/2 to 0x...dEaD, sends q/2 to RobinForest.notifyReward
  4. PoolManager.swap(ETH/ROBIN, zeroForOne=false, amountSpecified=-remainingROBIN) -> receive ETH
  5. settle ROBIN; take ETH
```

## Before / after state (pinned block 149350000)

Initial land state (`regions()` at pin):
- released `[150, 60, 30, 10]`; sold `[16, 1, 2, 5]`; priceCents `[6600, 10200, 20800, 55000]` (Meadow/Grove/Highland/Aurora); sale open (`opensAt` satisfied); feed fresh; `quote(482)=207,118,316,088,694,852,704,944,724` ROBIN for 55,000 cents ($550) before manipulation.

### Scenario A (PoC `test_poc_5eth_20plots` — 5 ETH capital, 20 plots)

| Metric | Before | After / delta |
|---|---:|---:|
| Attacker ETH (contract balance) | 6 ETH (`deal(5+1)`) | `start - 0.366188488231393919 ETH` (net cost) |
| ETH in / out swaps | - | in 5.000000000000000000, out 4.633811511768606081 |
| Net ETH cost | - | **0.366188488231393919 ETH** ($563.39) |
| Plots acquired | 0 | **20 ERC-721** (ids 500,499,498,496,495,480,479,478,477,476,475,473,472,471,470,469,468,467,466,465) |
| Total plot list price | - | **639,000 cents = $6,390** |
| Oracle plot value in ETH | - | **4.153341359347239095 ETH** ($6,390) |
| Discount (oracle value - net ETH cost) | - | **3.787152871115845176 ETH = $5,826.61** |
| ROBIN received / spent plots / sold | - | 549,812,558.227855460772928141 / 92,126,466.017889356041274811 / 457,686,092.209966104731653330 |
| Gas (6,599,137 @ 20,044,000 wei) | - | 0.000132273102028 ETH ($0.2035) |
| Net USD after gas | - | **≈ $5,826.41** |

### Scenario B (PoC `test_poc_2eth_5plots` — 2 ETH capital, 5 Aurora plots)

| Metric | Value |
|---|---:|
| Plots acquired | ids 500,499,498,496,495 (5 Aurora) |
| Total cents / oracle value | 285,000 cents = $2,850 = **1.852429244779285042 ETH** |
| ETH in / out | 2.000000000000000000 / 1.574617326239153135 |
| Net ETH cost | **0.425382673760846865 ETH** ($654.46) |
| Discount | **1.427046571018438177 ETH = $2,195.54** |
| Gas (2,373,509 @ 20,044,000 wei) | 0.000047574000000 ETH ($0.0732) |
| Net USD after gas | **≈ $2,195.47** |
| ROBIN received / spent / sold | 425,058,688.622702506657342024 / 153,488,879.796063361370699294 / 271,569,808.826639145286642730 |

### Scenario C (non-optimal 2 ETH / 20 plots, fuzz lower bound)

Net cost 1.273332168111319675 ETH vs oracle value 4.153341359347239095 ETH → discount 2.880009191235919420 ETH ($4,430.95) (2 ETH is not enough to push spot far enough for 20 plots; compare Scenario A).

## Economics / viability

- **No gate besides temporary capital**: `buy` is permissionless; Chainlink ETH/USD feed freshness is satisfied (age 1,644 s < 36 h); spot pool is shallow enough that 2–5 ETH moves it materially. No role/allowlist/timelock/pause. Same-transaction atomic.
- **Net positive after gas**: gas at observed base fee 20,044,000 wei is $0.20 for 6.6M gas; profit $5,826.61. Even at 100× gas price or 0.05% flash fee on 5 ETH (~$3.85) profit remains >$5,800. Capital is only temporarily locked (net cost 0.366 ETH); starting 5 ETH is needed unless flash-funded.
- **Repeatable/scale**: at pin 226 released-unsold plots remain; the top 20 are shown. Higher plot USD price regions yield larger absolute discounts; attacker can scale with more capital or repeat after pools/plots move. Profit is realized as discounted ERC-721 plots (list value $6,390) plus ability to perch/water them for Forest Seeds/ETH reward share; secondary-market liquidity/floor for plots is not assumed for the core discount computation (value is protocol list price at Chainlink USD).
- **Side effect on rewards**: `RobinForest.water` uses the same `RobinQuote` spot quote, so the attacker can also water a newly bought plot cheaply under the same manipulation (burning fewer ROBIN for 5 days growth / doubling weight to `grown` for larger reward share). This is the same root-cause oracle bug, not a separate bug.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_63/work/robin/fuzz/test/RobinExploit.t.sol` (Foundry 1.10.1, solc 0.8.26, pinned fork block 149350000, `ROBIN_RPC=https://robinhood.drpc.org` default).
- Run:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_63/work/robin/fuzz
  ROBIN_RPC=https://robinhood.drpc.org forge test --match-path test/RobinExploit.t.sol --fuzz-runs 1000 -vv
  ```
- Result log: `research/campaigns/remaining-defi-categories/waves/wave_63/work/robin/evidence/local_forge_poc.log` — **6/6 tests PASS in 9.98s**:
  - `test_control_unmanipulated_quote` PASS
  - `test_poc_2eth_5plots` PASS / `test_poc_2eth_20plots` PASS / `test_poc_5eth_20plots` PASS
  - `testFuzz_poc_spotManipulationDiscount` PASS 1,000 runs (ethIn 2..5 ETH, 1..5 plots)
  - `test_admin_surface_reverts` PASS
- CI: `bash ci/ci_heavy.sh --wave 63 --slug robin --job poc` (run 52621331197) and `--job poc-retry1` (run 52621399537) both returned GitHub Actions `startup_failure` with no artifacts; local fallback executed under `flock /tmp/phase6-heavy-1.lock` (short <10s). CI state files under `work/robin/ci-artifacts/`; machine `prized-local-short-fallback`.
- Equivalence: fork executes exact deployed runtime at block 149350000 (not a model). Repo-compiled `RobinLand.sol` (solc 0.8.26, optimizer 1200, paris) runtime is 15,995 B matching deployed except 4 immutable value slots (ROBIN/feed/stateView/poolId) and metadata IPFS hash.

## Risks / caveats

- **Value realization**: the immediate measurable gain is acquisition of protocol-issued plots below protocol USD list price (discount $5,826.61 on 20 plots). Realizing cash requires selling/holding plots or using their Forest yield utility; no protocol buyback exists. The discount itself is funded by the protocol's mispricing and is a real economic loss to plot sale revenue/burn value.
- **Market impact**: manipulating the ETH/ROBIN pool large enough for 20 plots moves spot substantially (5 ETH trade); deeper liquidity or a larger attacker may change optimal size; still positively profitable on 2–5 ETH ranges fuzzed.
- **Token choice**: DefiLlama lists old pre-relaunch ROBIN `0x4f3b...`; current RobinLand/Forest/controller uses current ROBIN `0x6278...`. Both are mapped in `addresses/robin.json`; exploit uses current token/pool. Old token legacy contracts hold only dust ETH; no additional unprivileged drain found.
- **Frontend/indexer**: dotrobin.xyz / indexer API are off-chain trust boundaries; not needed for exploit and not claimed safe.
- **Fix direction**: replace spot `StateView.getSlot0` USD→ROBIN conversion with a manipulation-resistant source (ROBIN/USD oracle or sufficiently long TWAP with deviation cap), or require payment in ETH/USDG at oracle price / use exact-output swap with payer-specified min/max and independent USD valuation (as RobinTokenController does for name payments). Enforce a deviation bound against an external reference before accepting `quote` in `buy`/`water`.

## Provenance / files

- `waves/wave_63/results/robin.json` (EXTRACTABLE/HIGH)
- `waves/wave_63/work/robin/fuzz/test/RobinExploit.t.sol`, `fuzz/foundry.toml`
- `waves/wave_63/work/robin/evidence/local_forge_poc.log`, `contracts_pinned.json`
- `addresses/robin.json` (full lineage)
- `research/campaigns/remaining-defi-categories/waves/wave_63/work/robin/ci-artifacts/run-poc-*.json`
