# Kassandra DAO — permissionless `ProxyInvest` residual sweep + live Staking `stakeFor` reward-debt inflation

**Campaign:** remaining-defi-categories — wave 19, agent 12, target B (queue rank 924)
**Verdict:** EXTRACTABLE — confidence HIGH
**Protocol:** Kassandra DAO (KassandraFinance) — Indexes / farm-leverage track
**Chains / deployments:** Polygon (137), Arbitrum (42161, discovered beyond DefiLlama), Avalanche (43114)
**Pinned fork blocks:** Polygon 99,551,500; Arbitrum One latest state at test (`foundry` block 26,693,531; RPC head 535,989,xxx); Avalanche 103,893,417. State reads in `waves/wave_19/work/kassandra-dao/fuzz/`.

## 1. Finding A (primary, live): `ProxyInvest.exitPoolExactTokenInWithSwap` lets anyone sweep every residual ERC20 balance

Affected deployed addresses (verified on-chain; all three chains expose the same function and were fork-tested):

| Chain | ProxyInvest proxy | Implementation | Residual value on fork |
|---|---|---|---:|
| Polygon | `0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a` | `0x193dab225ba8b8e1c3a29c31d3b50344250301ba` (Sourcify: ProxyInvest 0.7.1) | **~$0.648** (20 priced tokens; 101 token entries incl spam) |
| Arbitrum | `0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a` | `0xca3f379d99c39594b6447e1761fd02ed4f9a94c9` | **~$0.272** (19 priced tokens; 42 total) |
| Avalanche | `0xaE107b47f1565b8EF0c537E4322866d42095051a` | `0x71dc31b4601120cf089a74c260ba421f72c9bbc4` | **~$0.366** (5 tokens) |

ProxyInvest is the protocol's user-facing invest/exit router (`getProxyInvest()` on Kassandra's v2 factories; `proxyInvest` in `kassandra-application/src/constants/tokenAddresses.ts`), operated under Kassandra multisigs (`owner()` = `0xA3320e3ca492f3B788CFa8B0E6E90248E8B6fe74` on Polygon, Safe `0xFF56...` on Avalanche). It accumulates dust/residual tokens from users' joins/exits/swaps (Blockscout token list + direct `balanceOf` checks). The deployed implementation's `exitPoolExactTokenInWithSwap` (source in `work/kassandra-dao/source/repo_kassandra-v2-core_ProxyInvest.sol`, function lines ~100–145) does:

1. Takes a caller-supplied `controller`. It calls `IKassandraManagedPoolController(controller).pool()` and `IManagedPool(pool).getPoolId()` — **no `isPoolFromFactory` / registry check**.
2. Pulls `amountBptIn` of `pool` from `msg.sender` (can be **0**); a fake controller can return a fake `pool` contract whose `pool()`/`getPoolId()` return any real Balancer `poolId` and whose `transferFrom` returns true.
3. Calls `_vault.exitPool(poolId, address(this), payable(address(this)), request)` with caller-supplied `request.userData` (`ExitKind.EXACT_BPT_IN_FOR_TOKENS_OUT = 1`, `bptAmountIn = 0` is accepted by the Vault/WeightedPool — verified on fork).
4. For each non-`tokenOut` asset, calls `_swapProvider.call(datas[i])` with arbitrary caller calldata; `datas[i] = 0xd2c4b598` (`getTokenTransferProxy()` selector on Paraswap AugustusSwapper `0xDEF171...`) succeeds as a no-op. No output validation.
5. Sets `amountOut = tokenOut.balanceOf(address(this))` and `tokenOut.safeTransfer(recipient, amountOut)` — transferring **the entire residual balance** of any caller-chosen `tokenOut`, not just proceeds of the exit.

`joinPoolExactTokenInWithSwap` / `_joinPoolExactIn` have the same full-balance accounting (`tokens[i].balanceOf(address(this))` / `poolToken.balanceOf(address(this))`) and a fake `controller` is accepted there too (`isAllowedAddress` is an unverified external call), so residual BPT/token balances can also be swept into a caller-chosen Balancer pool and minted to the caller. `_joinPoolExactOut` returns the full `tokenIn.balanceOf(address(this))` to `recipient`.

### Reproduction (deployed code, fork)

Files:
- `waves/wave_19/work/kassandra-dao/fuzz/test/ProxyInvestSweep.t.sol` — Polygon fork at block **99,551,500**:
  - `test_sweep_WETH_with_zero_BPT`: ProxyInvest WETH `25,435,779,694,573` wei -> `0`; attacker `0xBEEF` receives all `25,435,779,694,573` wei. Gas 244,358.
  - `test_sweep_WBTC_with_zero_BPT`: ProxyInvest WBTC `484` sats -> `0`; attacker receives `484` sats. Gas 298,491.
- `waves/wave_19/work/kassandra-dao/fuzz/test/ProxyInvestMultiChain.t.sol`:
  - `test_sweep_avalanche_WETH` (fork block 103,893,417): sweeps Avalanche ProxyInvest WETH.e `88,718,166,414,347` wei with 0 BPT; PASS.
  - `test_sweep_arbitrum_GMX` (Arbitrum latest): sweeps Arbitrum ProxyInvest GMX `9,170,560,559,691,350` wei with 0 BPT; PASS.
- Command: `POLYGON_RPC=... forge test --match-contract ProxyInvestSweepTest -vv` and `AVALANCHE_RPC=... ARBITRUM_RPC=... forge test --match-contract ProxyInvestMultiChainTest -vv`.

### Before / after state (Polygon fork block 99,551,500, exact wei)

| Asset | ProxyInvest before | ProxyInvest after | Attacker gain | USD (Blockscout snapshot) |
|---|---:|---:|---:|---:|
| WETH `0x7ceB...` | 25,435,779,694,573 | 0 | 25,435,779,694,573 | $0.0388 |
| WBTC `0x1BFD...` | 484 sat | 0 | 484 sat | $0.2290 |
| MKR `0x6f7C...` | 115,002,387,972,178 | 0 | 115,002,387,972,178 | $0.1141 |
| AAVE `0xD6DF...` | 927,314,733,901,325 | 0 | same | $0.0845 |
| LINK `0x53E0...` | 5,951,190,566,480,193 | 0 | same | $0.0459 |
| WPOL `0x0d50...` | 620,456,102,595,870,691 | 0 | same | $0.0353 |
| CRV `0x1723...` | 134,778,990,213,746,266 | 0 | same | $0.0178 |
| remaining 13 priced tokens (LDO, SNX, STG, GRT, QUICK, GAINS, FLUID, BAL, FRAX, COMP, USDC.E, SAND, CULO) | varied | 0 | same | $0.0822 |
| **Total 20 tokens** | | | | **$0.6486** |

Arbitrum (Blockscout exchange rates, direct `balanceOf` checks): GMX 0.00917 ($0.0622), ARB 0.43145 ($0.0451), rETH 0.0000246 ($0.0436), PENDLE 0.0375 ($0.0344), UNI 0.00415 ($0.0176), COMP 0.00173 ($0.0170), SUSHI 0.0694 ($0.0090), LINK 0.000941 ($0.0072), plus 11 smaller = **$0.2715** total; fork test swept GMX exactly.
Avalanche (DefiLlama prices): sAVAX 0.007609 ($0.0565), WETH.e 0.0000887 ($0.1351), WBTC.e 368 sats ($0.1741), PNG 0.0183 ($0.00033), QI 0.209 ($0.00029) = **$0.3663**; fork test swept WETH.e exactly.

### Economics

Token values are small, but extraction requires **zero capital** (fake controller/pool contracts + `amountBptIn=0`; no flash loan, no BPT purchase, no victim approval). Using observed gas prices from the RPCs (Polygon 275 gwei, Arbitrum 0.020 gwei, Avalanche 20 gwei), ~260k gas per token call, and 2026-12-23 prices (POL $0.056, ETH $1505, AVAX $5.63):

- Polygon top-8 tokens: gross $0.579; gas 8×260k×275 gwei = 0.572 POL = $0.032; **net ≈ +$0.55**. All 20 priced tokens: gross $0.649; gas 1.43 POL = $0.080; **net ≈ +$0.57**.
- Arbitrum top-8: gross $0.236; gas 8×260k×0.02 gwei = 0.0000417 ETH = $0.063; **net ≈ +$0.17** (L1 data fee could reduce this; sweep only tokens whose value exceeds the per-call fee). All 19: gross $0.272; gas ≈ $0.15; net ≈ +$0.12.
- Avalanche top-3: gross $0.366; gas 3×260k×20 gwei = 0.0156 AVAX = $0.088; **net ≈ +$0.28**.
- Total top-token net ≈ **+$0.97** across three chains (or ~+$0.6 if only Polygon is run). This is a low-value but strictly net-positive, live, unprivileged extraction.

## 2. Finding B (secondary, live code; historical exploit confirmed): Staking `stake(pid, amount, stakeFor, delegatee)` updates caller reward state, not beneficiary

Affected contract: `Staking` runtime hash `0xa7c033bfa3655aeef6b0f8ab83fa9927a40e2a41725c25a68888e5b57a0129db` (15,453 bytes) on all three chains:
- Avalanche `0xfddc1956d88a34fcB0671508Fa3d5aaC73b2a031` (KACY native `0xf323...`)
- Polygon `0xd530f3ce79c9eb03e59dce89a7504dd41d4899bb` (KACY OFT `0x366e...`)
- Arbitrum `0xdcbdde53cfebae239b77b6ef896261da80531884` (KACY OFT `0x366e...`)

Bug (source `Staking.sol` lines 275–310): the `stake` modifier is `updateReward(pid, msg.sender)`, but when `stakeFor != msg.sender`, the function credits `userInfo[pid][stakeFor].amount` without updating `stakeFor`'s `rewardPerTokenPaid` / `pendingRewards`. A fresh beneficiary has `rewardPerTokenPaid = 0`, so its first later `earned()` computes `amount * (rewardPerToken(pid) - 0)` — capturing all historically accrued reward-per-token before its stake. `getReward` then pays this inflated `pendingRewards` from the contract's KACY balance (which also holds other users' staked KACY).

**Already exploited on Avalanche on 2026-09-19** (evidence: Avalanche receipts in `work/kassandra-dao/evidence/` from Snowtrace):
- tx `0x58c6926a546e8b8f059fe16aeaf7aec47bcd93edb1676143b829afc404103a7d`: fresh beneficiary `0x767b601e...` staked 2,596,935.517 KACY via `stakeFor` then received **RewardPaid 1,735,373.042 KACY** = `2,596,935.517e18 * 668,238,787,892,439,888 / 1e18` (exact `rewardPerTokenStored` for pid 2), and fresh `0xf59e50...` got **2,777,253.519 KACY** reward on 4,156,079.487 principal; net KACY outflow ~4.512M.
- tx `0xfb26ce927665...` and tx `0x69618c4a1b53...`: same pattern on fresh beneficiaries `0x0a1406...` (reward 135,378.797 on 202,590.450 principal) and `0xb8da90...` (reward 4,186.973 on 6,265.684 principal), total drain ≈ **4,652,192 KACY**.
- Current balances: Avalanche staking `1 wei` KACY; Polygon `263.714634489689554172 KACY` (~$0.0198 at CoinGecko $7.52e-5); Arbitrum `1.46367824623303767 KACY`; the bug remains live on all three deployments and any future KACY stake/reward can be drained the same way (remaining live direct value is only ~$0.02, hence not the primary economic claim).

Fix: in `stake`, when `stakeFor != msg.sender`, set `UserInfo storage beneficiary = userInfo[pid][stakeFor]; beneficiary.pendingRewards = earned(pid, stakeFor); beneficiary.rewardPerTokenPaid = pool.rewardPerTokenStored;` (or apply `updateReward(pid, stakeFor)` before mutating `amount`), and/or remove the arbitrary `stakeFor` path.

## 3. Risks / limits

- ProxyInvest residual token list is dynamic; values from Blockscout/USD oracle snapshots; token prices and gas vary. Some spam/rebasing/non-standard tokens may revert on transfer — call per token and skip failures.
- Residual is permissionless: any actor (including bots) can sweep it; do not leave it to a later block.
- Avalanche/Arbitrum net margins after gas/L1 data fees are thin; Polygon is unambiguously net positive (~+$0.55) at observed gas.
- The Staking bug's current live balance is tiny because the Avalanche contract was already drained; the historical exploit proves reachability and exact reward math. Future deposits/rewards are at risk until fixed.
- `AuthorizedManagers.canCreatePool` returns true for any address (permissionless v2 pool creation); this alone does not move existing funds but means anyone can register a pool/controller. The ProxyInvest issue does not need a registered controller at all because it accepts an unverified caller-supplied controller.

## 4. Recommended fixes

- `ProxyInvest.exitPoolExactTokenInWithSwap`: require `controller` to be a factory/controller-list-approved Kassandra controller and `controller.pool()` to be `isPoolFromFactory`; compute received amounts by balance deltas, never `balanceOf(address(this))`; require `tokenOut` to be an asset in `request.assets`; restrict `datas`/swap provider calls to validated tokens/amounts.
- `joinPoolExactTokenInWithSwap` / `_joinPoolExactIn` / `_joinPoolExactOut`: track pre-call balances and credit only the delta deposited in that call; validate controller via registry; refund only caller-supplied deltas.
- Staking: apply reward accounting to `stakeFor`, and add tests for `stakeFor != msg.sender` fresh beneficiary.
