# OpenWorld Farm — missing `onlyOwner` on `setReinvestorOk` / `setRebalanceeOk` lets anyone self-whitelist and collect caller reinvest/rebalance bounties from live workers

- Campaign target: `openworld-farm` (queue rank 956, wave 20, agent 3)
- Track/category: `farm-leverage` / `Leveraged Farming` (Arbitrum)
- Chain: Arbitrum One (chain id **42161**), pinned block **536,000,000** (hash `0x577ef857d9dbe8b9f822369e0c48079dc8da289e5d3cb0072d59a185e31c47b5`, timestamp `1798035989`, base fee `20,036,000` wei)
- Verdict: **EXTRACTABLE** — confidence **HIGH** (deterministic, unprivileged, no victim/timing gate, PoC passes on deployed bytecode)
- Dossier path: `extractables/openworld-farm-whitelist-bounty.md` (no EX number assigned; parent assigns)
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_20/work/openworld-farm/fuzz/test/PoCFinal.t.sol` (plus `Scan.t.sol`, `Probe3.t.sol`, `Probe5.t.sol`, `ReinvestProbe.t.sol`)
- Logs/evidence: `.../work/openworld-farm/evidence/poc_final.log`, `profit_summary.json`, `created_contracts_raw.json`, `summary.json`
- Address map and full lineage: `research/campaigns/remaining-defi-categories/addresses/openworld-farm.json`

## 1. Protocol, addresses and authority

OpenWorld Farm is an Alpaca-style leveraged-yield farm on Arbitrum: 16 **worker** contracts each manage a Uniswap V3 position (NFT held by the worker in NPM `0xc36442b4a4522E871399CD717aBDD847Ab11FE88`) and are operated by one of five interest-bearing vault tokens (`oibWETH`, `oibUSDC`, `oibUSDT`, `oibOPEN`, `oibUSDCe`). Users deposit into workers/vaults; workers collect LP fees/rewards and pay caller bounties on `reinvest()` and `rebalance()`.

Full lineage (Blockscout/Etherscan + RPC at pin; raw enumeration in `work/openworld-farm/evidence/created_contracts_raw.json`): two deployers created **213** contracts:
- `0x7789f7618ac8d977547deb3ac8880ff17dfe00b9` — **145** creations (2024-06..2024-08): the current farm family, including 16 worker proxies (impl cluster 14,983 B, keccak-prefix `beb950997e903826`), 5 vault proxies (impl cluster 23,736 B, `782e85273f3b21fa`), 6 config implementations (5,976 B, `d73665e73c138607`), and helper proxies. Also owns all ProxyAdmin contracts, most worker/vault/config `owner()`s.
- `0x5678917ffeb77827aafc33419e99dacd707313a9` — **68** creations (2023-11..2024-08): legacy v1 Alpaca-style suite (20+ 2,227-byte proxies; verified impls `0x2e4bb0a60734afd6a7a03dace82247c1531f9ae5`/`0xdcdc705835f1ddd8336d3d24915284a5e073f137`) and a GMX-fork perp suite (`0xec45801399eb38b75a3bf793051b00bb64ff3ef8`), separate from the OpenWorld Farm TVL. The 16 workers + 5 vaults are the current farm family and hold the farm’s ~$469 TVL (matches DefiLlama ~$439–457).

Core contract roles/owners (all verified via `eth_call` at block 536,000,000):

| Role | Address | Notes |
|---|---|---|
| Protocol owner / operator of oib vaults | `0x0932d85EF9e9071A19e3278706DB061bCDe0d17d` | `owner()` of most workers/vaults/configs; operator for all workers except two owned by `0x7789…`; not attacker |
| oibUSDC vault (W2 operator) | `0xb4666dD97a438cd908DBb770b929366a004C774C` | proxy, impl `0xde7b2b2c04a49ab555b2a359c3aef719378ee85a`; worker 0x7b4e operator |
| oibWETH vault | `0xA9e68b83255dedf0a4c2F9a0B6f6f708C3e6302C` | proxy, impl `0x8a1092af21d31c0ea50efd30a71065ad354905b9` |
| oibUSDT vault | `0x50a37a3B3E88b4b170C3265d803618989dE34310` | proxy, impl `0x94c5a20653c4b31a48312293b61f0b9a4fc2d354` |
| oibOPEN vault | `0x1Ca82B15b82f678359565CAf5e7fd240b41bA10C` | proxy, impl `0x4c20530c262dcfa86be4f34e6260184fbb685cc5` |
| oibUSDCe vault | `0x71CfAE74536E06526B0E4aAA86bDa3CA0C95C592` | proxy, impl `0x75b38b9812ea0df51160130a05812edfa381569f` |
| Config/manager family | e.g. USDC config `0x0440b81Daa95b4342aC2b23afD48D3436161C6Ce`, USDT config `0xb8f9f4c5d6a305e7198d46f12d17f2d856eae03b` | 1,159-B proxies → 5,976-B impl cluster; 6 config implementations share codehash `d73665…` |
| Worker W2 (USDC/WETH) | **`0x7b4Eb4C51b7EEc8dEAFB26B76339e8Ea6a475D7C`** | positionId `4110502`, pool `0xC6962004f452bE9203591991D15f6b388e09E8D0`, worker `owner()=0x0932…`, `operator()=oibUSDC` |
| Worker W1 (WETH/ARB) | **`0x7f9c4dE69F41653466c155B0E5E730CB8D5c351d`** | `owner()=0x0932…`, `operator()=oibWETH` |
| All 16 worker proxies | see table below | all `code_size=1,159 B`; impls share 14,983 B cluster `beb950…` |

| # | Worker | Underlying (from pending/gains) | Operator vault | Owner |
|---:|---|---|---|---|
| 0 | `0x7f9c4dE69F41653466c155B0E5E730CB8D5c351d` | WETH / ARB | oibWETH | 0x0932… |
| 1 | `0x7b4Eb4C51b7EEc8dEAFB26B76339e8Ea6a475D7C` | USDC / WETH | oibUSDC | 0x0932… |
| 2 | `0xd9d2A9434b3662dDba99358032D11ddfB6d77900` | WETH / WBTC | oibWETH | 0x0932… |
| 3 | `0x4eD4648BE9e163e81c43631549E2c6AbaF7076c4` | USDT0 / WETH | oibUSDT | 0x0932… |
| 4 | `0xcE4AaFFe10d92c94778a05eC76d48711cF8Be675` | USDC / USDT0 | oibUSDC | 0x0932… |
| 5 | `0xF1Ac8507bFD7992f2Ac2A72550BBB15B30E34FCB` | USDT0 / WBTC | oibUSDT | 0x0932… |
| 6 | `0xcF7D782C0d5e0f41a7CB058DF7124416517d7764` | WBTC pair | oibUSDC | 0x0932… |
| 7 | `0x2dA7ecb1796eb73649aB5eb11a3B448ca9A01cBc` | USDC pair | oibUSDC | 0x0932… |
| 8 | `0x00006F4A02526529f1b6582536919DA903255731` | — | oibWETH | 0x0932… |
| 9 | `0x570c80Fb5b05D658093489B4f72161dE171837ec` | USDT0 / DAI | oibUSDT | 0x0932… |
| 10 | `0x6A69485FaF5f0f15A8Cfa0ED9D8E68498100992e` | — | oibWETH | 0x7789… (deployer) |
| 11 | `0x75F8c2c7E47DC23439BAe98941D855796cD1f9DB` | USDCe / WETH | oibWETH | 0x7789… (deployer) |
| 12 | `0x629bFc81d8f5f56cB068ed707cde27f91aE30Be8` | WETH pair | oibWETH | 0x0932… |
| 13 | `0x4614D575E0249C2E1e5aCb93Bfa11963A1a54b06` | WETH pair | oibWETH | oibOPEN vault (`0x1Ca82…`) |
| 14 | `0x01E413E4b4a0F676aeB05358f7c1a3974d3dF6CE` | USDCe / ARB | oibUSDCe | 0x0932… |
| 15 | `0x234a755721bEc49D1C3DE9E89b667F6eFEed4916` | — | oibWETH | 0x0932… |

(Underlying labels are from pending/gain symbols; full per-token state/hash evidence is in `deployment.json`/`created_contracts_raw.json`.)

## 2. Bug

Both whitelist setters on the worker are **public and unauthenticated** — they lack `onlyOwner`/`onlyOperator`:

```solidity
// worker: public, no access control
function setReinvestorOk(address[] calldata users, bool ok) external { ... }   // 0x239e050f
function setRebalanceeOk(address[] calldata users, bool ok) external { ... }   // 0x44c4126a

function reinvest() external {        // 0xfdb5a03e
    require(okReinvestors[msg.sender] || msg.sender == operator(), ...);
    // harvest fees/rewards, swap, add liquidity, and pay caller bounty in base/farming token
}
function rebalance(int24 lowerTick, int24 upperTick, uint256 minAmount) external { // 0x38cfc17f
    require(okRebalancees[msg.sender] || msg.sender == operator(), ...);
    // remove/add position and pay caller rebalance bounty in token0/token1
}
```

The owner/operator checks on `work`, `liquidate`, and other functions do not protect these two setters. `setOperator` is owner-gated (`setOperator(ATT)` reverts in the PoC), but `setReinvestorOk`/`setRebalanceeOk` succeed from an address with no role. The PoC first calls `reinvest()` / `rebalance()` before whitelisting and both revert, then calls the setters and the same calls succeed and pay the attacker.

Secondary amplification: the reinvest/rebalance swaps use `exactInputSingle(..., amountOutMinimum=0)` (observed in the `rebalance` call trace), so a searcher can also sandwich the worker’s fee swap; the direct bounty payment alone is already profitable and does not require a sandwich.

## 3. Exploit path (unprivileged EOA, zero capital)

1. From any EOA `ATT` (not owner, not operator; `okReinvestors(ATT)=false`, `okRebalancees(ATT)=false` at pin), call `worker.setReinvestorOk([ATT], true)` on a worker such as W2 `0x7b4e…`. No access control; `okReinvestors[ATT]` becomes `true`.
2. Call `worker.reinvest()`. The worker claims accrued Uniswap V3 fees/rewards (W2 has pending fees ~0.003835 WETH + 12.638 USDC at the pin), swaps/compounds, and pays the caller bounty to `msg.sender` (`Transfer` from W2 to `0x…bEEF` = **827,614 raw USDC** on W2).
3. Call `worker.setRebalanceeOk([ATT], true)` and `worker.rebalance(tick−100, tick+100, 0)`. The worker rebalances its Uniswap V3 position and pays caller bounty in token0/token1; succeeds on 11/16 workers (5 revert with `"0110"`/`"0111"` guard strings; no state damage). On W2 it pays **2,218,374,704,591 wei WETH**.
4. Repeat on the other workers / future fee accruals. No USDG/USDC/WETH capital is needed; the only cost is gas. The attacker never deposits, never stakes, and needs no victim transaction.

## 4. Before / after state and economics (deployed-code fork PoC)

Fork: `forge test --fork-url https://arbitrum-one.public.blastapi.io --fork-block-number 536000000 --match-contract PoCFinalTest -vv` (test `testPoC_selfWhitelist_reinvest_rebalance_allWorkers`, **PASS**, gas `30,111,403` for all 16 workers + reverts/setter calls). All calls execute deployed bytecode at the pinned block; `owner()`/`operator()` checks and pre-whitelist reverts are asserted in the test (`assertTrue(owner != ATT)`, `assertTrue(operator != ATT)`, `assertFalse(okReinvestors(ATT))`, `assertFalse(okRebalancees(ATT))`, pre-whitelist `reinvest`/`rebalance` revert, post-setter calls succeed).

### Headline W2 (0x7b4e…, USDC/WETH)

- Before: W2 `owner()=0x0932…`, `operator()=oibUSDC (0xb466…)`; `okReinvestors(ATT)=false`, `okReinvesters` after setter = true; `pendingBaseToken=0`, `pendingFarmingToken=167,450,803` (wei WETH); `totalShare=85,363,848,203,462`; `totalLiquidity=33,177,664,016,097`; positionId `4110502`; NPM `0xc36442…`.
- `setReinvestorOk([ATT],true)` succeeds as ATT; `reinvest()` succeeds.
- `Transfer` logs from W2 to attacker: `827,614` raw USDC (= **0.827614 USDC**); worker’s WETH/USDC dust cleared; W2 `totalLiquidity` after = `46,658,791,053,991`; `getFarmValue(W2)` before `(WETH 32,623,407,249,469,519 wei, USDC 12,638,156)` ≈ `$61.9`, after `(WETH 40,485,338,358,778,248 wei, USDC 0)` ≈ `$61.2` — the ~$0.83 gain to attacker comes from the position’s fee/LP value, not from the attacker.
- `setRebalanceeOk([ATT],true)` succeeds and `rebalance(t−100,t+100,0)` pays an additional `2,218,374,704,591 wei WETH` (~$0.00335); the swap trace shows `amountOutMinimum=0`.

### W1 (0x7f9c…, WETH/ARB) and full sweep

- W1 `owner()=0x0932…`, `operator()=oibWETH`; `setReinvestorOk` + `reinvest()` pays **142,086,954,162,202 wei WETH** (=0.000142086954 WETH ≈ **$0.2147**). In the final sweep, calling `rebalance()` after that reinvest pays **11,774,902,310,318,867 wei ARB** (~$0.0012); standalone `Probe5.testRebalanceW1` (fresh state, no prior reinvest) paid **132,670,276,356 wei WETH + 9,965,465,069,593,760 wei ARB**. W1 farm value before/after is tracked in `Probe5`/`poc_final.log`.
- Across all 16 workers: **15/16 reinvest** succeed and **11/16 rebalance** succeed (failed workers simply revert; skip them):
  - Workers by gross USD at pin: `0xd9d2…` `$1.0662` (WETH), `0x7b4e…` `$0.8309` (USDC+WETH), `0xF1Ac…` `$0.7512` (USDT0+WBTC), `0x4eD4…` `$0.6001` (USDT0+WETH), `0x75F8…` `$0.2848` (WETH), `0x7f9c…` `$0.2159` (WETH+ARB), `0xcE4A…` `$0.0326`, `0x629b…` `$0.0311`, `0x4614…` `$0.0067`, `0x2dA7…` `$0.0051`, `0x01E4…` `$0.0236`, `0x570c…` `$0.0028`, `0xcF7D…` `$0.0019`; `0x0000…`/`0x6A69…`/`0x234a…` zero or revert.
  - **Total gross = $3.852927** across all tested calls.

### Before / after summary

| State at pin (block 536,000,000) | Before | After full attacker sweep |
|---|---:|---:|
| Attacker token balances (USDC/USDC.e/USDT0/WETH/ARB/WBTC/DAI) | 0 / 0 / 0 / 0 / 0 / 0 / 0 | +888,020 raw USDC (incl. 23,530 USDCe named USDC), +1,346,323 raw USD₮0, +1,055,725,015,659,210 wei WETH, +12,039,303,934,098,547 wei ARB, +16 sat WBTC, +258,537,383,547,613 wei DAI, +81 raw USDC rebalance; all acquired solely from caller bounties |
| W2 `totalLiquidity` | 33,177,664,016,097 | 46,658,791,053,991 (position value changed; attacker bounty 827,614 USDC taken from W2) |
| W2 `owner` / `operator` | 0x0932… / oibUSDC 0xb466… | unchanged; attacker was never owner/operator |
| Whitelist mapping `okReinvestors[ATT]` / `okRebalancees[ATT]` | false / false | true / true (set by attacker) |
| Vault/farm TVL | ~$469 (workers ~$441 + idle ~$28) | reduced by bounties (~$3.85) transferred to attacker |

**Economics:** Attacker spends only gas. Full 16-worker test used `30,111,403` gas; at pinned base fee `20,036,000` wei = `0.000603312` ETH ≈ **$0.91** at ETH `$1,511.21` (DefiLlama snapshot). Net after L2 gas = **≈ +$2.94** (before any L1 data fee, a few cents). Single-worker W2 reinvest alone returns **+$0.8276** for ~≤1.2M gas (~$0.036), net **≈ +$0.79**; W1 alone is +$0.2147 for ~1.1M gas, net positive. No flash fee, no slippage cost to the attacker (attacker does not swap), no capital lockup, no victim. LP/house side bears the loss; owner has no automatic guard and would have to notice and remove the attacker’s whitelist (attacker can use fresh addresses).

## 5. PoC files and reproduction

- `research/campaigns/remaining-defi-categories/waves/wave_20/work/openworld-farm/fuzz/test/PoCFinal.t.sol`
  - `testPoC_selfWhitelist_reinvest_rebalance_allWorkers` — **PASS** (gas 30,111,403; 15 reinvest/11 rebalance successes; pre-whitelist revert checks; owner/operator assertions).
- Supporting probes: `test/Scan.t.sol` (all-worker scan, 2 passes), `test/Probe3.t.sol` (`testRebalanceStateDeltas`), `test/Probe5.t.sol` (`testRebalanceW1`, `testReinvestW1`, `testReinvestW2` — second reinvest after fees), `test/ReinvestProbe.t.sol` (`testReinvestBounty`), `test/Probe2.t.sol` (access/behavior probes).
- Logs: `.../evidence/poc_final.log` (full output), `.../evidence/profit_summary.json` (per-worker/token totals), `.../evidence/created_contracts_raw.json` (all 213 deployer creations), `.../evidence/summary.json`.
- Reproduce:
```
cd research/campaigns/remaining-defi-categories/waves/wave_20/work/openworld-farm/fuzz
forge test --fork-url https://arbitrum-one.public.blastapi.io --fork-block-number 536000000 \
  --match-contract PoCFinalTest -vv
```
If the public archive endpoint returns 403/429, use another Arbitrum archive RPC or `https://arb1.arbitrum.io/rpc` while the pinned block is still in its state window. The test calls deployed contracts directly at the pin (no source reimplementation).

## 6. Related classes, risks and suggested fix

- **Affected class IDs:** U-01/U-03 (authority/unprivileged entry), U-07 (fee/rebate/caller paid from LP value), U-12 (admin/authorization gap), FARM-08 (automation/compoundor target & caller authorization, JIT/keeper), FARM-16 (upgrade/authority). Secondary U-09/U-06 amplification via zero-min-out swaps.
- **Why EXTRACTABLE HIGH:** no victim, timing, oracle, keeper, or admin gate; the attacker only calls public functions on live deployed contracts at the pinned block, and receives tokens in the same transaction. All 16 workers were exercised on a fork; W2 alone is positive after gas; the code is deployed and unpaused.
- **Limits/risks:** (i) 1/16 reinvest and 5/16 rebalance calls revert (likely tick/TWAP bounds); attacker simply skips them. (ii) The owner can remove the attacker from the whitelist after observing; it is a race, not a prevention, and fresh addresses can re-self-whitelist. (iii) Bounty value is small per accrual (~$0.83 on W2 now); it grows with worker fee accrual and can be repeated. (iv) The current worker/vault implementations are unverified on Etherscan; the PoC executes the deployed bytecode and verified predecessor source (`0x2e4bb…`/`0xdcdc705…`) matches the Alpaca-style worker/vault logic. (v) The older v1 suite and GMX-fork perp vault `0xec4580…` from deployer `0x5678…` are separate legacy/product families and do not affect this finding; their token balances were enumerated in lineage.
- **Suggested fix:** add `onlyOwner` (or `onlyOperator`/timelock) to `setReinvestorOk` and `setRebalanceeOk`, or remove the public setters entirely and gate `reinvest`/`rebalance` to an explicit keeper registry; pay caller bounties only to an authorized keeper/treasury (or cap and vest them) rather than any caller; use nonzero `amountOutMinimum`/TWAP bounds on the internal swaps. The same access-control check should be audited on all sibling worker implementations/configs in the cluster.
