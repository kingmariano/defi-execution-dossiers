# OnyxDAO — prelaunch OnyxVault public harvest captures cap-mint call fee

**Protocol:** OnyxDAO (Arbitrum)
**Target:** `onyxdao` (queue rank 855, wave 18 agent 3)
**Chain:** Arbitrum One (42161)
**Pinned block:** 535958500
**Severity:** LOW / economic dust (positive net only because ONYX2 has a tiny ApeSwap market)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_18/work/onyxdao/fuzz/test/OnyxNegative.t.sol::test_early_family_harvestDustAndL2Gas`

## Summary

Lineage discovery found a second, prelaunch OnyxDAO deployment family created by the developer EOA
`0xd8a8ca8883af165fc66ec75774a0b1c59326b0ad` (the same address used as `defaultOwner` in
`dr-pablo/OnyxContracts/migrations/2_deploy_pool_factory.js`):

- `ONYX2` token: `0x8605b705159646d86c003e8ebb171ef91b9b0b9b`
- `MasterChef2` (`MasterChefOnyx`): `0xd5630d19a5c44c6a40ecc8f0f5896cca78bf0318`
- `OnyxVault2`: `0xadf5863c964e78cebe93c201179923bc957317dd`
- `StakingPoolFactory2`: `0x7c90f448960a2a735580a766dd090f5e70dd81a6`

At block 535958500, `ONYX2.totalSupply()` is 8,253,139.017316018 (cap 10,000,000),
`MasterChef2.onyxPerSecond()` is 1e18, and pool 0 (`lastRewardTime` = 1679161395) has not been
updated since March 2023. The first `updatePool(0)` therefore enters the cap branch:

```solidity
if (onyx.totalSupply() + totalOnyx > onyx.cap()) {
    totalOnyx = onyx.cap() - onyx.totalSupply();   // entire remaining cap, NOT prorated by allocPoint
    ...
}
```

This mints the whole remaining cap of **1,746,860.9826839827 ONYX2** to pool 0's existing stakers.
`OnyxVault2` owns 153,586.1088424326 ONYX2 of pool 0's 167,261.900379 ONYX2, so its pending reward
jumps to **1,703,291.1649070277 ONYX2**. `OnyxVault2.harvest()` is permissionless (only `notContract`),
and pays a 0.25% `callFee` of `available()` to `msg.sender`:

```solidity
IMasterChef(masterchef).deposit(pid, 0);       // triggers cap mint + claims vault pending
uint256 bal = available();                     // 1,703,291.164907 ONYX2
token.safeTransfer(treasury, bal * 200 / 10000); // 34,065.8233 ONYX2
token.safeTransfer(msg.sender, bal * 25 / 10000); // 4,258.227912 ONYX2 to attacker
```

## Path

1. EOA calls `OnyxVault2.harvest()` (one tx). `MasterChef2.deposit(0,0)` -> `updatePool(0)` mints
   the remaining cap and credits pool 0; `safeOnyxTransfer(vault, pending)` sends 1,703,291.1649
   ONYX2 to the vault; `harvest()` pays the attacker **4,258.227912267569307960 ONYX2** and the
   treasury 34,065.82329814056 ONYX2, then `_earn()` restakes the remaining 1,664,967.1136966 ONYX2.
2. EOA transfers the 4,258.2279 ONYX2 to the ApeSwap ONYX/WETH pair
   `0x4d3fa63b65a3d2c38ac1606718e55f7819ea0e2a` (reserves at pin: 29,494,634,217,111 wei WETH /
   3,212.8941445035216 ONYX2).
3. EOA calls `pair.swap(16,788,986,057,969, 0, attacker, "")` and receives
   **16,788,986,057,969 wei WETH** (~$0.02556 at ETH $1522.17).

## Before / after state (pinned block 535958500)

| Item | Before | After |
|---|---:|---:|
| ONYX2 totalSupply | 8,253,139.017316018 | 10,000,000.0 (cap) |
| ONYX2 `onyxPerSecond` | 1e18 | 1e18 in same block; next-block `updatePool` sets 0 (cap - supply == 0) |
| MasterChef2 pool0 accOnyxPerShare | 46,198,243,904,468 | 55,597,723,886,778 |
| OnyxVault2 pending (ONYX2) | 259,661.6092816981 | 1,703,291.1649070277 |
| OnyxVault2 assets (ONYX2) | 153,586.1088424326 | 1,818,553.2225390521 |
| OnyxVault2 pps (ONYX2/share) | 131.8089633506 | 1,560.6985349611 |
| MasterChef2 pool0 totalStaked (ONYX2) | 167,261.9003789908 | 1,832,229.0140756103 |
| Attacker ONYX2 | 0 | 4,258.227912267569307960 (then sold) |
| Attacker WETH | 0 | 16,788,986,057,969 wei |

## Economics (net positive)

- Gross WETH out: `16,788,986,057,969 wei` = `0.000016788986057969 ETH` × $1522.17 = **$0.02556**
  (constant-product ApeSwap swap with 0.3% fee; reserves at pin above; no approval needed).
- Gas: 3 txs (harvest, ONYX2 transfer to pair, pair.swap) measured on a local Base/Arbitrum fork:
  `439,668 gas` incl. 3 × 21,000 intrinsic. At the pinned Arbitrum gas price of 20,102,000 wei:
  `8,838,206,136,000 wei` = `0.000008838206136 ETH` = **$0.01345**.
- Net before L1 poster fee: `7,950,779,921,969 wei` = `0.000007950779922 ETH` = **$0.01210**.
  Observed Arbitrum poster fee in the same block: tx `0xf1f67c80...` used 618 L1 gas and paid
  `poster_fee = 12,388,428,618 wei` (~$0.0000189). Even several times that is far below the
  `7.95e12 wei` net, leaving ~$0.012 net.

## Risks / limitations

- Liquidity is tiny: the ONYX/WETH ApeSwap pair holds only 0.00002949 WETH (~$0.045). The finding
  is only economically positive because it is a no-capital, 3-tx, permissionless call; a larger
  ONYX2 deposit-before-harvest share capture requires ONYX2 capital that cannot be sourced at scale
  (total ONYX2 pool depth across all pools is <$0.12) and would add gas.
- The mainnet OnyxDAO family (DefiLlama-listed: `0xf9c83ff6...`, `0x94d2d545...`, `0x586c7d0c...`,
  and 38 pools) is at cap with `onyxPerSecond = 0`, `OnyxVault` pending = 0, and all StakingPools
  ended; no extraction there.
- If the ONYX/WETH pair is drained/changed so that WETH out <= gas cost, the path becomes negative.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_18/work/onyxdao/fuzz
forge test --fork-url https://arbitrum-one.public.blastapi.io \
  --fork-block-number 535958500 \
  --fork-retries 20 --fork-retry-backoff 2000 \
  --match-test test_early_family_harvestDustAndL2Gas -vv
```

The test asserts:
`early harvest callFee ONYX2 wei: 4258227912267569307960`,
`early WETH out wei: 16788986057969`,
`early total gas (3 txs): 439668`,
`early L2 cost wei: 8838206136000`,
`early net wei before L1: 7950779921969`.
