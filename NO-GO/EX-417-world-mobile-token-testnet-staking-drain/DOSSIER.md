# World Mobile Token — unprivileged drain of legacy Base `WMTStakingContractTestnet` via public simulated-time advance

- **Protocol:** World Mobile Token (WMTX / WMT)
- **Wave / agent:** 66 / 6 · **Queue/audit rank:** 3260 · **DefiLlama id:** 2847
- **Track / categories:** `services-tools` / Services (DefiLlama chains claimed: Cardano|Base)
- **Verdict:** **EXTRACTABLE** · **Confidence:** HIGH
- **Chains:** **Base** (vulnerable contract); Cardano / Ethereum / BNB / Arbitrum / Solana token & staking ecosystem reviewed
- **Pinned Base block:** `77332816` (`0x5089ec2725a044411002d0cc4ab493d8ae2e750a905a70f3c499d57539df581a`, 2026-12-30); live state also re-checked at block `77348036`
- **Primary address (vulnerable):** `0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429` — legacy `WMTStakingContractTestnet`, Base mainnet (code size 8,651 B, runtime codehash `0xff935934b30ef2d2ef7b37f5642b681ad1026d8799bb5dfdf968e70b8a2d0622`)
- **PoC / evidence:** `research/campaigns/remaining-defi-categories/waves/wave_66/work/world-mobile-token/fuzz/test/TestnetExploit.t.sol`, log `.../work/world-mobile-token/evidence/local-testnet-poc.log`
- **Discovery/lineage record:** `research/campaigns/remaining-defi-categories/addresses/world-mobile-token.json`

## Summary

`0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429` is a legacy testnet version of the World Mobile Token staking contract that was deployed to Base mainnet by the World Mobile staking deployer `0x89D85c9d3b858f032D90350A706E5F967CBC4749` (CREATE nonce 8; the same deployer later deployed the live `WMTStakingContractMainnet` core staking contract at nonce 18). It is still live, unpaused (owner `0x28aE2a5840F78d5776B25459D23AB4C1A5Ebd7DF`), holds **5,492,368 WMTX base units (5.492368 WMTX)**, has `totalStake() == 0`, and accepts new stakes.

Unlike the mainnet contract, `WMTStakingContractTestnet` replaces the real clock with a mutable public timestamp:

```solidity
uint256 currentBlock = block.timestamp;                  // storage slot 0

function addSomeDays(uint256 _days) public {             // NO access control
    currentBlock += _days * 1 days;
}
function getCurrentTime() internal override view returns (uint256) {
    return currentBlock;
}
```

`WMTCoreStakingAbstract` also exposes the multiplier extension publicly:

```solidity
function extendMultipiers(uint256 months) public { ... } // NO access control
```

Because `addSomeDays` is permissionless, any attacker can stake WMTX, move the contract's simulated clock forward far enough to be credited with the maximum 99 complete months already present in `multipliers[0..99]` (constructor called `extendMultipiers(100)`), and immediately call `unstake()`. `unstake()` pays principal plus the calculated reward as long as the contract balance covers `totalStake + reward`; the pre-existing 5.492368 WMTX excess is therefore fully withdrawable by the attacker.

This is not a privileged path: the exploit uses only `stake`, `addSomeDays`, and `unstake` as an arbitrary external caller, with no owner/admin role, no signature, no oracle, and no victim action.

## Root cause (coupled state / accounting)

`WMTCoreStakingAbstract` couples three pieces of state:

- `stakes[user].{startTime, amount, rewardDebt}` / `totalStake`
- the contract's WMTX balance, checked by `checkRewardsAvailable`: `balanceOf(this) >= totalStake + reward`
- the time reference used by `calculateReward()` to derive `completeMonths` and choose `multipliers[completeMonths]`

In `WMTStakingContractTestnet`, the time reference is **not** an external chain fact: it is mutable storage (`currentBlock`) changed by an unauthenticated public function (`addSomeDays`). Every state mutation that lets a user claim rewards therefore has an unprivileged way to manufacture the time input that determines the reward. The mainnet contract overrides `getCurrentTime()` to `block.timestamp` and does not expose `addSomeDays`, so the same path is not available there.

Concrete reward math at the pin:

- `REWARD_RATE = 500` (5% annual), `PRECISION = 50`, monthly compounding factor `1 + 500/(12*10000) = 1.004166666...`
- `multipliers[99] ≈ 1.509` (99 complete months ≈ 50.9% simple growth over principal)
- Choose stake `A = 10,784,247` base units (10.784247 WMTX). At `completeMonths = 99`, integer reward computes to exactly **5,492,368** base units.
- `checkRewardsAvailable(5,492,368)`: after staking, `balanceOf(testnet) = 5,492,368 (pre-existing) + 10,784,247 (attacker principal) = 16,276,615`; `totalStake + reward = 10,784,247 + 5,492,368 = 16,276,615`. Check passes exactly.
- `unstake()` transfers `amount + reward = 16,276,615` to attacker and leaves the contract with **0**.

## Attack path

1. Attacker obtains/uses ~10.784247 WMTX (≈ $0.16 at the 2026-12-30 WMTX price; capital is recovered in the same unstake transaction, so a flash loan or own capital both work; no lockup).
2. `WMTX.approve(0x82cD..., 10,784,247)` (one-time ERC-20 allowance).
3. `testnet.stake(10,784,247)`: `startTime` is aligned to the next simulated month boundary based on `currentBlock = 1,788,178,397` → `startTime = 1,788,220,800` (2026-09-01 00:00:00Z).
4. `testnet.addSomeDays(2971)` (or `extendMultipiers` not needed): `currentBlock` advances by 2971 days to `2,044,872,797`, which is ≥ `startTime + 99 * 30 days` (`2,044,828,800`), so `completeMonths = 99`.
5. `testnet.unstake()`: reward = `5,492,368`; transfer `10,784,247 + 5,492,368 = 16,276,615` base units to attacker; contract balance goes from `16,276,615` (after stake) to `0`.

Steps 3–5 can be performed in the same transaction or separately (the public time advance is stateful). No approval or cooperation from any holder/owner is required.

## Before / after state (Base block 77332816)

| Item | Before attack (pin) | After attack |
|---|---:|---:|
| Vulnerable contract WMTX balance (`balanceOf(0x82cD...)`) | 5,492,368 (5.492368 WMTX) | 0 |
| `totalStake()` | 0 | 0 (stake added then removed) |
| `stakes(attacker).amount` | 0 | 0 |
| `currentBlock` / `getCurrentTimePublic()` | 1,788,178,397 | 2,044,872,797 (+2971 days) |
| Attacker WMTX balance (model-funded 12,000,000 base units at slot 0) | 12,000,000 before stake; 1,215,753 after stake | 17,492,368 (1,215,753 + 16,276,615) |
| Attacker net gain | — | **+5,492,368 base units = 5.492368 WMTX** |
| `totalStake` / `paused` / `owner` | 0 / false / `0x28aE...` | unchanged |

Current state re-checked at Base block `77348036` (2026-12-30): contract WMTX balance is still `5,492,368`, `totalStake() == 0`, `paused() == false`, `getCurrentTimePublic() == 1,788,178,397`.

## Economics

- Gross extractable value: **5.492368 WMTX**; WMTX price at 2026-12-30 19:46 UTC = $0.014896 (DefiLlama; CoinGecko $0.014903) → **$0.0818** gross.
- Required attacker capital: 10.784247 WMTX ≈ **$0.1606**, returned atomically (plus reward) in `unstake()`; not a loss.
- PoC gas (Base mainnet fork, `forge test`): **454,693 gas** for approve+stake+addSomeDays+unstake path as measured. At Base gas price 6,000,120 wei/gas (block ~77348036), gas cost ≈ 2.73e12 wei ≈ **0.00000273 ETH**; at ETH $1,556.94 (CoinGecko 2026-12-30) ≈ **$0.0043**.
- Net profit: **≈ +$0.0775** (gross $0.0818 − gas $0.0043). Positive net, fully permissionless. Absolute USD value is small (dust-sized), which is reported honestly; the invariant violation and path are live and executable now.

## Reproduction

Requires `forge` (Foundry 1.10.1) and a Base RPC (`BASE_RPC=https://base-mainnet.public.blastapi.io`):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_66/work/world-mobile-token/fuzz
BASE_RPC=https://base-mainnet.public.blastapi.io forge test --match-test test_testnet_drain -vv
```

Observed log (`evidence/local-testnet-poc.log`):

```
Ran 1 test for test/TestnetExploit.t.sol:TestnetExploitTest
[PASS] test_testnet_drain() (gas: 454693)
Logs:
  t0: 1788178397
  startTime: 1788220800
  daysToAdd: 2971
  reward: 5492368
  profit: 16276615
  contractBefore: 16276615
  contractAfter: 0
```

The test sources the attacker's 12 WMTX balance via `vm.store` on the WMTX balance mapping slot 0 (model funding only; in production the attacker supplies 10.784247 WMTX, recovered at unstake), pins the Base fork at block 77332816, and asserts `reward == 5,492,368` and full contract drain (`contractAfter == 0`).

## Scope, risks and limits

- **In scope / verified:** Base legacy `WMTStakingContractTestnet` `0x82cd...` is a World Mobile deployer-created contract holding WMTX; the exploit is an unprivileged external call path on live Base state. The mainnet `WMTStakingContractMainnet` (`0x1970...`), current Locked/Premier/WMTb/stats/CCIP contracts, and legacy contracts were inventoried and reviewed; no comparable unprivileged path was found there (mainnet `getCurrentTime()` uses `block.timestamp` and has no public `addSomeDays`).
- **Cardano:** locked staking validator (`addr1w9l52766...`, hash `7f457b5a...`, PlutusV3) was simulated with `aiken tx simulate` on real stake/unstake transactions (`8236019e...`, `8c7dcdd3...`) matching on-chain ex-units; adversarial datum/redeemer/reward/time/config-treasury mutations all rejected. Old staking script (`addr1w82u502...`, hash `d5ca3d...`) exposes a privileged `validateAdmin` admin-signature path only (not unprivileged). WMTX Cardano policy `e5a42a...` is PlutusV2; id.
- **Other chains:** WMTX ERC20 at `0xDBB5Cf12408a3Ac17d668037Ce289f9eA75439D7` on Ethereum/BSC/Arbitrum, Solana mint `WMTXyYKUMTG3VuZA5beXuHVRLpyTwwaoP7h2i8YpuRH`, and Ethereum `MigrationIntake` `0xfB66...` were enumerated from official supply API/Sourcify/deployer lineage; no extra exploit path audited on those chains beyond token/lineage checks.
- **Residual risk not claimed:** off-chain World Mobile web/API, wallet connector, DNS/CDN/npm supply chain and operators' keys are out of on-chain scope and not verified. `addresses/world-mobile-token.json` records 16 Base + 5 Cardano + other token deployments and the complete deployer/lineage/code-hash map.

## Suggested fix

Remove legacy testnet deployments from mainnet, or at minimum pause/renounce/withdraw the residual 5.492368 WMTX from `0x82cD...` and make `addSomeDays`/`extendMultipiers` owner-gated (or self-destruct the testnet contract). Any contract of this family deployed on a production chain must use `block.timestamp` (as `WMTStakingContractMainnet` does) and never expose a mutable clock or multiplier extension to arbitrary callers.
