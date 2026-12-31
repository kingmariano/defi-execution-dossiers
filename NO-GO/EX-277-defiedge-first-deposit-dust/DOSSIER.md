# DefiEdge — legacy strategy first-depositor capture of stranded AUM

**Status:** EXTRACTABLE (parent assigns EX number; do not treat this filename as an EX ID)
**Target:** DefiEdge (`defiedge`, queue rank 1840, Liquidity Manager, wave 37 agent 21)
**Primary track:** farm-leverage
**Confidence:** HIGH (fork-proven against deployed bytecode at pinned blocks; nine live strategy instances; reproducible Foundry PoCs)
**Address set:** `research/campaigns/remaining-defi-categories/addresses/defiedge.json` (2,532 strategies on 13 readable chains; Astar zkEVM excluded as dead chain/TVL $0)
**PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_37/work/defiedge/dust_poc/`

---

## 1. Summary

DefiEdge's legacy Uniswap-V3 liquidity-manager strategies are ERC-20 share vaults with public `mint(...)` and `burn(...)` entry points. Several abandoned legacy strategies have **`totalSupply() == 0` while still holding non-zero AUM** (idle tokens and/or Uniswap V3 liquidity positions). Their deployed bytecode has **no effective locked minimum liquidity**, so when `totalSupply() == 0` a first depositor's `mint()` prices shares from the new deposit alone and the pre-existing AUM becomes attributable to the newly minted shares. The attacker immediately calls `burn()` for all minted shares and receives nearly all of the stranded AUM (leaving only rounding dust/1 wei).

No privileged role is required. The only cost is a tiny seed deposit (returned in the burn proceeds) plus gas.

The address discovery scan enumerated **2,532 DefiEdge strategy contracts** across 13 readable chains. Exactly **9 legacy strategies** across Polygon, Optimism and Arbitrum satisfy `totalSupply() == 0` with non-zero AUM:

- Polygon (1): `0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83`
- Optimism (1): `0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395`
- Arbitrum (7): `0x96daee2755cB2C22AB512c86235BdBaC65b68f50`, `0x12a49F8D6C2E0Db118e3d008a2c30267df820E85`, `0xa41aB045b4532a2509F35FB1Ac56Dac713A11915`, `0xbAbBe79fe3b788df917D1393c799eAB9303eEb3b`, `0xa041d84BfF81E74f8a0201a86dA2F515B66FC22B`, `0xfF3c220d9F487A850422375243Fce007860F6dB2`, `0x871BE605412eC23C5bAeF983eCb38325Ab65F6f9`

All nine are proven in Foundry fork tests against the deployed code. Economically, the Arbitrum and Optimism strategies are net-positive at low L2 gas; Polygon's stranded amount is too small to cover normal Polygon gas (see §6).

---

## 2. Protocol / deployment context

- **DefiEdge** built non-custodial Uniswap-V3 liquidity-management vaults ("strategies") for retail LPs across many EVM chains. Users deposit two pool tokens into a strategy; the strategy mints ERC-20 shares; an operator rebalances Uniswap V3 positions; users burn shares for a pro-rata claim on the strategy's tokens/positions and accrued fees.
- DefiLlama adapter `api.defiedge.io/graphql` is dead. Protocol TVL history shows last non-zero TVL on Arbitrum (~$199k), Polygon (~$294k), BSC (~$304k), Optimism (~$4k), Linea (~$69k), Base, Avalanche, Ethereum and others; Astar zkEVM, Moonbeam and Mantle are $0.
- The archived frontend bundle (`9046-d29cab1d70ddc353.js` recovered via Wayback) contains the per-chain/per-DEX factory map. Combined with the core deployer CREATE-address sweep (`work/defiedge/raw/create_factory_hits.json`) it identifies all factory contracts; `strategyByIndex(uint256)` (and the older selector `0xebad4a59`) enumerates every strategy.
- Full per-chain counts and every strategy row are in `addresses/defiedge.json`; raw scans are in `work/defiedge/raw/all_<chain>_strategies.json`.

### Chains and strategy coverage

| Chain | Chain ID | Factories (with strategies) | Strategies | Zero-supply + non-zero AUM |
|---|---:|---:|---:|---:|
| Arbitrum | 42161 | 44 (+2 manager factories, 3 zero-index) | 1,116 | 7 |
| Polygon | 137 | 20 (+1 zero-index) | 571 | 1 |
| Optimism | 10 | 11 | 246 | 1 |
| BSC | 56 | 20 | 331 | 0 |
| Base | 8453 | 8 | 121 | 0 |
| Ethereum | 1 | 6 | 48 | 0 |
| Linea | 59144 | 2 | 19 | 0 |
| Avalanche | 43114 | 2 | 14 | 0 |
| zkSync Era | 324 | 2 | 16 | 0 |
| Polygon zkEVM | 1101 | 3 (+1 zero-index) | 5 | 0 |
| Mantle | 5000 | 1 (+1 zero-index) | 17 | 0 |
| Moonbeam | 1284 | 4 | 18 | 0 |
| X Layer | 196 | 2 | 10 | 0 |
| **Total readable** | | **125 active strategy factories** | **2,532** | **9** |
| Astar zkEVM | 3776 | — | excluded dead chain | TVL $0 |

Additional discovery edge cases (recorded in `addresses/defiedge.json`):

- **3 Arbitrum manager wrappers** (`0x0d31...`, `0xea0e...`, `0x1d7d...`, factory selectors `0x0fba...`/`0x3a97...`) are not strategies; their `a8c62e76` link points to strategies already in the 1,116 scan (`0xb460...`, `0x42f2...`, `0xed1f...`), and manager token/native balances are 0.
- **5 BeaconProxy strategies** (Arbitrum `0x97b9...`, `0x10551...`; BSC `0x609a...`, `0x8110...`, `0x0230...`) use a 759-byte BeaconProxy (`runtime_code_hash 0xc3bdf2...`), do not expose an ERC-20 `totalSupply()` (call reverts), and their withdraw/swap/burn paths are role/allowlist gated (revert `"NO"`); beacons are owned by `0xe50952...`. They hold small residual AUM but are **not** part of this dust-share exploit. Their selector/role analysis is saved in `work/defiedge/raw/proof_code_hashes.json` and the address file.
- **Astar zkEVM** is excluded under the dead-chain rule: `https://rpc.startale.com/astar-zkevm` DNS NXDOMAIN; `https://astar-zkevm-rpc.publicnode.com` 404; `https://astar-zkevm.drpc.org` 404; `https://astar-zkevm-thirdweb.rpc.thirdweb.com` `{"code":-32001,"message":"Invalid chain"}`; `https://astar-zkevm.blockpi.network/v1/rpc/public` 404; `https://1rpc.io/astar-zkevm` 400; archived frontend config lists no Astar zkEVM factories; DefiLlama TVL history is $0.

---

## 3. Exact vulnerable strategies and stranded AUM at proof blocks

Token units are raw smallest units. Profit raw values are from the successful Foundry logs (different from AUM only by 1 wei/rounding/seed effects). `AUM` is from `getAUMWithFees(false)` on the strategy.

| Chain | Strategy | Factory / index | Pool | Token0 / token1 | `totalSupply` | AUM before (raw) | Profit raw (attacker end − start) |
|---|---|---|---|---:|---|---|---|
| Polygon | `0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83` | `0x5bb95d1b...` / 1 | `0x45dda9cb...50608` | USDC.e / WETH | 0 | `5249` / `2985410454639` | `5248` / `2985410454638` |
| Optimism | `0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395` | `0x64054718...` / 18 | `0x100bdc14...b248` | USDC.e / DAI | 0 | `27507` / `20634882069051018` | `25955` / `19743760957210287` |
| Arbitrum | `0x96daee2755cB2C22AB512c86235BdBaC65b68f50` | `0x3f2186f1...` / 5 | `0xd37af656...d5e6` | DAI / USDC | 0 | `68627871198` / `0` | `68627871197` / `0` |
| Arbitrum | `0x12a49F8D6C2E0Db118e3d008a2c30267df820E85` | `0x3f2186f1...` / 6 | `0x6387b0d5...b4e4` | DAI / USDT | 0 | `0` / `33055` | `0` / `33054` |
| Arbitrum | `0xa41aB045b4532a2509F35FB1Ac56Dac713A11915` | `0x3f2186f1...` / 7 | `0xc31e54c7...fa443` | WETH / USDC | 0 | `43330812578494` / `119629` | `43330812578493` / `119629` |
| Arbitrum | `0xbAbBe79fe3b788df917D1393c799eAB9303eEb3b` | `0x3f2186f1...` / 11 | `0x149e36e7...a22d` | WBTC / WETH | 0 | `276` / `86591399270017` | `276` / `86591399270016` |
| Arbitrum | `0xa041d84BfF81E74f8a0201a86dA2F515B66FC22B` | `0xbae41647...` / 4 | `0xc31e54c7...fa443` | WETH / USDC | 0 | `46215556520146` / `82356` | `44753400954832` / `81532` |
| Arbitrum | `0xfF3c220d9F487A850422375243Fce007860F6dB2` | `0xbae41647...` / 116 | `0xc31e54c7...fa443` | WETH / USDC | 0 | `25135286308152` / `47387` | `25132772779521` / `47381` |
| Arbitrum | `0x871BE605412eC23C5bAeF983eCb38325Ab65F6f9` | `0xd578d562...` / 5 | `0xc31e54c7...fa443` | WETH / USDC | 0 | `27283907819864` / `42619` | `27283907819863` / `42618` |

Runtime code-hash clusters for the proof strategies (`work/defiedge/raw/proof_code_hashes.json`):

- Arbitrum legacy family `0xb7ff06a8...` (4 strategies: `0x96da`, `0x12a4`, `0xa41a`, `0xbAbB`), 19,524 bytes.
- Arbitrum legacy family `0xcaaa9c2e...` (2 strategies: `0xa041`, `0xfF3c`), 20,355 bytes; `0x871B` is a distinct 20,573-byte cluster `0xa30d6ec8...`.
- Polygon `0x3FCA` is 20,386 bytes (`0x1aa1aa77...`); Optimism `0x4F2c` is 20,355 bytes (`0x4152660f...`).

All nine pass the same share-math exploit; the proof tests use the existing public ABI selectors:

- `mint(uint256,uint256,uint256,uint256,uint256)` selector `0xae3dfa28`
- `burn(uint256,uint256,uint256)` selector `0x05a10028`
- `totalSupply()` selector `0x18160ddd`
- `balanceOf(address)` selector `0x70a08231`
- Older strategies expose `getAUMWithFees()` selector `0xdb8a9431`; newer factories/strategies expose `getAUMWithFees(bool)` selector `0xbc191148`.

---

## 4. Root cause

The vulnerable contract is a legacy ERC-20 share strategy. In its `mint()` path it computes total AUM (tokens + Uniswap V3 positions/fees), pulls the caller's deposit, and calls the internal `issueShare`/share-calculation helper to determine how many shares to mint. The share price is supposed to be based on `AUM / totalSupply`. When `totalSupply() == 0`:

1. The share calculation falls back to pricing the new deposit alone (no `MINIMUM_LIQUIDITY` lock is effective in the deployed legacy bytecode: after an attacker's full burn the PoC observes `totalSupply() == 0` again).
2. Pre-existing AUM held by the strategy is therefore included in the denominator `AUM_after = AUM_before + deposit` while the new shares are issued only against `deposit`.
3. `burn(shares)` computes each token payout as `collect + (totalBalance - collect) * shares / totalSupply` for idle token balances (and burns the proportional Uniswap V3 liquidity), so the first minter receives `AUM_before + deposit` less rounding dust.

The current/verified later source snapshot in `work/defiedge/raw/strategy_poly_src.json` / `twap_strategy_poly_src.json` contains a mitigation attempt (`MINIMUM_LIQUIDITY = 1e12`, minted to `address(0)` when initial share supply is zero). However, the deployed legacy contracts tested above do **not** have an effective locked minimum: the proof logs show `totalSupply_after_mint == attacker balance` and `totalSupply_after_burn == 0`, and the attacker captures essentially all AUM. The mitigation therefore does not protect the live vulnerable addresses (likely older implementation bytecode or a version where the minimum-lock branch was absent; either way the fork tests are against the deployed addresses, not a model).

Why the stranded AUM exists: abandoned/deprecated strategies either had their last LP burn shares while leaving fees/dust/positions behind, or were never fully drained. `totalSupply == 0` is reachable naturally; any public caller can be the first depositor after that.

---

## 5. Exploit path

For each vulnerable strategy:

1. Attacker obtains tiny amounts of the strategy's two pool tokens (or uses a flash loan/own funds; amounts can be as small as ~1e-4 token / 10**decimals / 10000; the PoC uses `deal` on a fork only for deterministic funding, no mainnet funds are moved).
2. Approve the strategy for `token0` and `token1`.
3. Call `mint(amount0, amount1, 0, 0, 0)` (`0xae3dfa28`). Because the strategy's `totalSupply()` is 0, shares are minted from the tiny deposit only and become the entire share supply.
4. Call `burn(allMintedShares, 0, 0)` (`0x05a10028`). The strategy burns its Uniswap V3 liquidity and transfers out pro-rata token balances, including the pre-existing stranded AUM.
5. Attacker ends with `deposit + stranded AUM − rounding/1 wei` (and only 1 wei / tiny drift left in the strategy). No role, allowlist, signature, or admin call is needed. The public `mint`/`burn` functions are callable by any address (in the tested implementations there is no `isUserWhiteListed` restriction; the legacy manager's whitelist check is not present in the tested deployed code path).

### Before / after state (representative, Optimism)

Before (`block 160000000`):
- `totalSupply() = 0`
- AUM = `27,507` USDC.e (6 dec, $0.027507) + `20,634,882,069,051,018` DAI wei (~0.0206349 DAI)
- Strategy holds no shares owned by anyone; no minimum liquidity locked

After attacker `mint` + `burn`:
- `totalSupply() = 0`
- Attacker profit (end − start): `25,955` USDC.e (`$0.025955`) + `19,743,760,957,210,287` DAI wei (`0.019743760957210287 DAI`)
- Strategy left with `551` USDC.e wei units (0.000551 USDC.e) + `412,697,641,380,999` DAI wei (~0.0004127 DAI); i.e. only rounding dust remains.

Arbitrum all-7 test (`ArbitrumAllDustCapture.t.sol`) loops all seven targets; both token legs profit where non-zero (`positive_legs: 12`), with exact raw profits in the table above. The single-strategy `ArbitrumDustCapture.t.sol` also independently passes on `0xbAbBe...` (`276` WBTC sats + `86,591,399,270,016` WETH wei profit).

### PoC files and commands

- `work/defiedge/dust_poc/src/PolygonDustCapture.t.sol` — pinned Polygon fork at block **99,800,000**, RPC `https://polygon.drpc.org`.
- `work/defiedge/dust_poc/src/OptimismDustCapture.t.sol` — pinned Optimism fork at block **160,000,000**, RPC `https://mainnet.optimism.io`.
- `work/defiedge/dust_poc/src/ArbitrumAllDustCapture.t.sol` — Arbitrum fork via `https://arbitrum-one-rpc.publicnode.com` at fork block **26,726,941**; loops all 7 dust strategies.
- `work/defiedge/dust_poc/src/ArbitrumDustCapture.t.sol` — single-strategy secondary proof (`0xbAbBe...`).
- Local proof log: `work/defiedge/evidence/dust_poc_local.log` (all 4 test suites, 4 tests passed; gas figures below).

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_37/work/defiedge/dust_poc
forge test -vv
# or individually:
forge test --match-path src/PolygonDustCapture.t.sol -vv
forge test --match-path src/OptimismDustCapture.t.sol -vv
forge test --match-path src/ArbitrumAllDustCapture.t.sol -vv
forge test --match-path src/ArbitrumDustCapture.t.sol -vv
```

CI note: `ci/ci_heavy.sh --wave 37 --slug defiedge --job dust-poc --timeout 30` was attempted; the GitHub Actions job did not start because the account billing/spending limit blocked the runner (run `52228690627`; annotation: `The job was not started because recent account payments have failed or your spending limit needs to be increased...`). The local fallback above is the executed proof; the CI state file is at `work/defiedge/ci-artifacts/run-dust-poc-1798434243-1476688-6488.json`. No mainnet broadcast was sent.

---

## 6. Economics

Using ETH = **$3,000**, WBTC = **$60,000**, stablecoins = **$1** (and a sensitivity at ETH $1,500 shown below):

| Chain | Gross profit (all proven strategies) | Gas used in PoC | Gas cost assumption | Net |
|---|---:|---:|---:|---:|
| Arbitrum (7) | **$1.168648** (at ETH $3k) | 9,568,939 gas for all 7 | 0.020006 gwei = **$0.5743** | **+$0.5943** |
| Optimism (1) | **$0.045699** | 1,424,609 gas | ~0.001 gwei = ~$0.0043 | **+$0.0414** |
| Polygon (1) | $0.014204 | 2,120,925 gas | 30 gwei = $190.88 (not viable); at 0.005 gwei ~$0.0318, still above gross | negative at normal gas |

At ETH = $1,500 / WBTC = $60,000 (lower-bound sensitivity): Arbitrum gross $0.828009, gas at 0.020006 gwei $0.2872 → **net +$0.5408**; Optimism gross $0.045699, gas ~$0.0021 → **net +$0.0436**; Polygon gross $0.009726, gas at 30 gwei $95.44 → negative.

Break-even on Arbitrum is approximately gas price **< 0.058 gwei at ETH $1.5k** (or **< 0.041 gwei at ETH $3k**) for the 7-strategy batch; the observed 0.02 gwei environment at proof time was net positive. The exact profit is tiny in dollar terms — the finding is an **extraction of stranded residual AUM** (protocol is deprecated; last TVL ~$199k Arbitrum / $294k Polygon / etc.), not a whale-sized drain. The 9 proven strategies have combined stranded AUM around **$1.29 at ETH $3k** (~$0.95 at ETH $1.5k), of which the executable net-positive portion is Arbitrum + Optimism (~$1.21 / ~$0.87). Do not submit as a high-severity bounty without checking program scope/tiny-impact rules; it is a real unprivileged value-extraction bug with a reproducible PoC.

Capital/timing gates: none besides holding the tiny seed deposit during the same transaction and choosing a gas price below break-even. No flash loan required.

---

## 7. Why other strategies were not included (and residual risk)

- **2,523 other strategies** either have non-zero `totalSupply()` (normal share ownership; a new depositor gets pro-rata shares and cannot capture existing AUM), zero AUM, or are proxy strategies whose share/custody path is gated/not ERC-20 (see the 5 BeaconProxy cases above). Full per-strategy `totalSupply`/AUM data is in `work/defiedge/raw/all_<chain>_strategies.json`.
- **5 BeaconProxy strategies (2 Arbitrum + 3 BSC)** return `totalSupply == null` because their `totalSupply()` reverts (no ERC-20 read path); the BSC ones have small non-zero AUM, but their `mint/deposit`/withdraw/swap/burn paths are role/allowlist-gated and no unprivileged share-mint/burn primitive is exposed. They are documented, not included in the proven exploit.
- **3 manager wrappers** on Arbitrum are not strategy share tokens; their linked strategies are already in the scan and have non-zero share supply or zero AUM.
- **Astar zkEVM** unreadable/dead chain with $0 TVL; no factories/config entries. If a future RPC reveals a live contract there, re-run `scan_chain.py`; no address is guessed.

## 8. Falsifier (what would invalidate this finding)

A pinned-block call/transaction simulation showing that on one of the nine deployed addresses (e.g., Optimism `0x4F2c...` at block 160,000,000) a `mint` of positive amounts mints zero shares, reverts for an unprivileged caller, or that `burn` returns only the attacker's seed deposit (no gain from pre-existing AUM), OR that `totalSupply()` was non-zero at the proof block, OR that the strategy's `getAUMWithFees(false)` was zero so there was no stranded value. The Foundry fork logs in `work/defiedge/evidence/dust_poc_local.log` directly contradict each of those for all nine addresses. Any change in deployed code/beacon that adds a genuinely locked minimum liquidity / removes public mint-burn (as in later source revisions) would mitigate the issue going forward, but does not change the deployed historical state proven here.

## 9. Evidence index

- Address set: `research/campaigns/remaining-defi-categories/addresses/defiedge.json` (2,532 strategy rows, factories, lineage, code hashes, dead-chain record).
- Scans: `work/defiedge/raw/all_<chain>_strategies.json`, `all_factories.json`, `config_factories_live.json`, `create_factory_hits.json`, `scan_chain.py`, `scan_arb_fast.py`.
- Proofs: `work/defiedge/evidence/dust_poc_local.log`, `work/defiedge/dust_poc/src/*.t.sol`, `work/defiedge/raw/proof_code_hashes.json`.
- Discovery raw: `work/defiedge/raw/impl99a6_poly_sources.json`, `twap_strategy_poly_src.json`, `strategy_poly_src.json`, `twap_factory_poly_src.json`, `strategy_factory_arb_src.json`, `factory_poly_src.json`, `impl99a6_d` selector/role analysis, Snowtrace/Blockscout lookups.
- CI attempts: `work/defiedge/ci-artifacts/run-*` (failure due GitHub Actions billing; local fallback passed).
