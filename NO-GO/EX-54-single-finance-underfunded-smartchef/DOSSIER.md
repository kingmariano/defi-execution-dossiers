# Single Finance — legacy SmartChef reward pool `SINGLE-SINGLE-Accelerator-0115-2027` is underfunded; withdraw pays rewards out of other stakers' principal

- **Target:** Single Finance (DefiLlama slug `single-finance`), Leveraged Farming, queue rank 556, wave 12 agent 3.
- **Chains:** Cronos (chain ID 25), Arbitrum (42161), Fantom (250). Exploit is on **Cronos**.
- **Pinned block:** Cronos **113,298,613** (Arbitrum 535,437,692; Fantom 124,481,500 used for cross-chain checks).
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM** (full fork PoC executes; economics are timing/capital-gated and currently small).
- **No EX number assigned here**; the parent assigns the campaign EX ID.

## Addresses (Cronos, chain ID 25)

| Role | Address | Evidence |
|---|---|---|
| Vulnerable SmartChef reward pool (p40, `SINGLE-SINGLE-Accelerator-0115-2027`) | `0xc3c0e4cd5aa51090bd73cc07e6ecc48aca6d8c68` | Listed in `api.singlefinance.io/api/protocol/contracts?chainid=25` `pools`; on-chain runtime code identical (15,670 B, codehash `0x185f1acc…`) to all 67 Cronos SmartChef pools; `SMART_CHEF_FACTORY()` = `0x79Fa79D8A0F00186aad7f6CBAAB51aFdCC174f5e` |
| Staked = reward token | `0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347` (SINGLE, 18 decimals) | `stakedToken()` = `rewardToken()` = SINGLE; price at pin `$0.00002164385564075508` (DefiLlama) |
| VVS USDC/SINGLE pair used for entry/exit | `0x0fbab8a90cac61b481530aad3a64fe17b322c25d` | VVS factory `getPair(SINGLE, USDC)`; reserves at pin `101,610,290.508716345008850500 SINGLE` / `2,183,464,049 USDC` (2,183.464049 USDC) |
| VVS router | `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` | frontend config `vvsRouter`; used in PoC swap USDC→SINGLE and SINGLE→USDC |
| Core Single Finance contracts (audited clean in this wave) | Bank `0x70f699f902628Af04dc5323C37CfA69e22140741`; ibSINGLE Vault `0x3710000815C45D715aF84F35919a6F2a901b7548`; WMasterChef `0xb6b2De849aC5F0eF8E0E9Fd4Ee2f007008Cc2950`; Worker `0x961545775776a949A4c82D8c1cE23749F77148b2`; PositionMonitor `0xF578e503b58f963c2ea632f6789A7aC2AD49C57E` | see `addresses/single-finance.json`; no unprivileged extraction found in leveraged-farming core |

## Bug

SmartChef pool `0xc3c0…` is a Sushi-style staking pool with `stakedToken == rewardToken == SINGLE`. At pinned block 113,298,613:

- `totalStaked()` = `25,817,185.389679556822926061 SINGLE` (`25817185389679556822926061` wei)
- `IERC20(SINGLE).balanceOf(pool)` = `25,817,185.389679556822926061 SINGLE` (`25817185389679556822926061` wei)

The pool has **zero surplus** over user principal, while `rewardPerBlock()` = `0.239463 SINGLE` and `bonusEndBlock()` = `118,192,000`, leaving **4,893,387 blocks** of scheduled emissions:

```
(118,192,000 - 113,298,613) * 0.239463e18 = 1,171,785.131181 SINGLE
```

`deposit()` updates `accTokenPerShare` and records per-user `rewardDebt`. `withdraw(amount)` pays `amount + pendingReward`, transferring SINGLE from the pool's own balance. Because `rewardToken == stakedToken` and the balance equals `totalStaked`, every SINGLE paid as a reward is taken from other stakers' principal. The pool is insolvent by the remaining scheduled emissions as they are paid. There is no `notifyRewardAmount` / reward-reserve check that requires `balance >= totalStaked + accrued liabilities`.

Core protocol contracts (Bank, Vault, WMasterChef, Worker/PositionMonitor, Stardom, BigBang, LendAssistant, oracles) were separately audited and fuzzed and did not yield an unprivileged path; this finding is in the legacy SmartChef staking family that is part of the protocol's advertised pools (DefiLlama `pools` and pool2 TVL).

## Path and before/after state (block 113,298,613 → roll to 118,192,001)

PoC: `test/SmartChefExploit.t.sol::test_exploit_underfunded_rewards`:

1. Attacker starts with `1,000 USDC`; swaps `746 USDC` via VVS router path `[USDC, SINGLE]` into `25,817,573.232911568079747115 SINGLE` (`25,817,573.232911568079747115e18`).
2. Calls `SmartChef.deposit(25,817,573.232911568079747115e18)`. `totalStaked` becomes `51,634,758.622591124902673176 SINGLE`.
3. PoC advances to `block.number = bonusEndBlock + 1 = 118,192,001` and warps `25 days` (remaining emission window is ~4,893,387 Cronos blocks at ~0.436 s/block, ≈24.7 days; pool is named `…0115-2027`).
4. `withdraw(amount)` transfers principal plus pending:
   - `pending_at_end` = `585,896.966392204218085519 SINGLE`
   - `SINGLE` received = `26,403,470.199303772297832634 SINGLE`
5. Attacker sells all `26,403,470.199303772297832634 SINGLE` back through the same VVS pair `[SINGLE, USDC]` for `1,009.172889 USDC`.
6. State check: pool SINGLE balance after = `25,231,288.423287352604840542 SINGLE`, while `totalStaked()` remains `25,817,185.389679556822926061 SINGLE` → **shortfall = 585,896.966392204218085519 SINGLE**, exactly the unfunded reward paid to the attacker. Later withdrawers cannot receive their full principal.

### Before/after state delta (PoC output)

| Field | Before | After | Delta |
|---|---:|---:|---:|
| Pool SINGLE balance | 25,817,185.389679556822926061 | 25,231,288.423287352604840542 | −585,896.966392204218085519 SINGLE |
| Pool `totalStaked` | 25,817,185.389679556822926061 | 25,817,185.389679556822926061 | 0 |
| Pool surplus (`balance − totalStaked`) | 0 | −585,896.966392204218085519 SINGLE | −585,896.966392204218085519 SINGLE |
| Attacker USDC | 1,000.000000 | 1,009.172889 | **+9.172889 USDC** |
| Attacker SINGLE | 0 | 0 | 0 (all sold) |
| Other stakers' aggregate claim | 25,817,185.389679556822926061 SINGLE principal + pending | same claim, but pool balance 585,896.966392204218085519 SINGLE short | loss socialized to later withdrawers |

Control/probe (`SmartChefProbe.t.sol`) with a 1,000 SINGLE deposit: `pending = 45.386037534000000000 SINGLE`; after `withdraw`, pool balance is lower than `totalStaked` by exactly `45.386037534 SINGLE`. No double-claim: second `withdraw(0)` pays 0 (`AuditForkTest.testFuzz_smartchef_roundtrip_no_profit`).

## Economics

At pinned block 113,298,613:
- SINGLE price = `$0.00002164385564075508` (DefiLlama, confidence 0.99); WCRO = `$0.03235434`; Cronos gas price `378.75 gwei` (`0x582f425b80`).
- Total unfunded scheduled rewards remaining: `1,171,785.131181 SINGLE × $0.00002164385564 ≈ $25.36`.
- PoC round trip spends `746 USDC` and returns `1,009.172889 USDC` after both VVS swaps (0.3% pool fee included in router output) → **+$9.172889** gross.
- PoC test gas `957,188` (includes both swaps, approve, deposit, withdraw) → `957,188 × 378.75 gwei = 0.362535 CRO ≈ $0.0117` → **+$9.161 net of gas**.
- Capital is locked from deposit until `bonusEndBlock + 1` (~24.7 days). At a 5%/yr stablecoin opportunity cost on $746, 25-day capital cost ≈ `$2.55` → **≈ +$6.61 net of gas and capital cost**.
- Attack size can be scaled: profit = `remainingEmissions × X/(totalStaked + X)` minus entry/exit slippage; maximum total extraction is bounded by the remaining unfunded emissions (~$25.36 if X→∞; ~$12.68 at X = totalStaked). A smaller stake captures proportionally less (1,000 SINGLE → 45.386 SINGLE ≈ $0.001) and still profits in SINGLE terms but is below gas; the PoC chooses X = 25,817,573 SINGLE (≈ `746 USDC` input) to be net-positive after fees and slippage at current VVS USDC/SINGLE depth.
- **Gate:** timing + capital. Attacker must stake before `bonusEndBlock = 118,192,000` and withdraw at/after `118,193,001` (first-claimer advantage; if other stakers withdraw first, the pool may already be short). Net USD depends on SINGLE price and USDC/SINGLE DEX depth staying near pinned values; SINGLE price risk over ~25 days and any intervening DEX flow can reduce/erase the ~$9 margin. No flash loan can bypass the block-accrual requirement (deposit at `bonusEnd−1` earns only ~1 block of rewards).

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_12/work/single-finance/fuzz/test/SmartChefExploit.t.sol`
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_12/work/single-finance/fuzz
  forge test --match-contract SmartChefUnderfundedExploit -vv
  ```
- Result (executed, block 113,298,613):
  ```
  [PASS] test_exploit_underfunded_rewards() (gas: 957188)
  pool_balance_start: 25817185389679556822926061
  totalStaked_start: 25817185389679556822926061
  single_bought: 25817573232911568079747115
  pending_at_end: 585896966392204218085519
  single_after_withdraw: 26403470199303772297832634
  usdc_start: 1000000000
  usdc_end: 1009172889
  usdc_profit_6dec: 9172889
  pool_balance_after: 25231288423287352604840542
  totalStaked_after: 25817185389679556822926061
  ```
  Evidence log: `work/single-finance/evidence/exploit_smartchef.log`.

## Risks / notes

- The vulnerable pool is a legacy SmartChef staking pool, not the leveraged-farming Bank/Worker core. The core was fuzzed for 1,000 runs at pinned block plus 128 multi-chain runs and produced no unprivileged extraction; the underfunding exists because `rewardToken == stakedToken` and the pool balance was never kept above `totalStaked + remaining emissions`.
- Other 66 SmartChef pools were enumerated at pinned block: only p40 has `bonusEndBlock > 113,298,613` and `totalStaked > 0`. Several ended pools are also insolvent to late withdrawers (e.g., `0x4d8a065610d6ddd24d282ee11047cd86ed6a462a`: `totalStaked` 2,055,622.048687984721374819 vs balance 2,471.544348107302146820 SINGLE; ends 19,529,137), but because rewards no longer accrue and existing positions are non-transferable, no new unprivileged actor can acquire a claim to past emissions; they are not independently extractable now.
- `SmartChef.withdraw`/`withdrawAll`/`emergencyWithdraw` all require `block.number >= bonusEndBlock`; before then only `deposit`/`emergencyRewardWithdraw` (owner-only) are callable. This is why the trigger is block-timed.
- Owner `0x11c0…` can `emergencyRewardWithdraw` after bonusEnd if balance remains; privileged role, out of scope.
- No private keys, no mainnet transactions; all actions were executed in a Foundry fork.
